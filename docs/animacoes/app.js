// R6 animation viewer: poses the uploaded R6 dummy with the clips in clips.js.
import * as THREE from './three.module.min.js';
import { OrbitControls } from './OrbitControls.js';
import { build } from './clips.js';
import { FPS, PARTS, MESH, JOINT, LIMBS, poseNew, poseOld, retime, metrics, MAX_TURN } from './engine.js';

// ---------------------------------------------------------------- scene
const $ = id => document.getElementById(id);
const view = $('view');
const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
renderer.outputColorSpace = THREE.SRGBColorSpace;
view.prepend(renderer.domElement);
const scene = new THREE.Scene();
const camera = new THREE.PerspectiveCamera(38, 1, 0.1, 200);
const controls = new OrbitControls(camera, renderer.domElement);
controls.enableDamping = true;
controls.target.set(0, 3, 0);
controls.minDistance = 4;
controls.maxDistance = 40;

const hemi = new THREE.HemisphereLight(0xffffff, 0x6b6f73, 1.6);
scene.add(hemi);
const sun = new THREE.DirectionalLight(0xffffff, 2.2);
sun.position.set(-6, 14, -8);
sun.castShadow = true;
sun.shadow.mapSize.set(2048, 2048);
Object.assign(sun.shadow.camera, { left: -8, right: 8, top: 8, bottom: -8, near: 1, far: 40 });
scene.add(sun);
const ground = new THREE.Mesh(new THREE.PlaneGeometry(80, 80), new THREE.MeshStandardMaterial({ color: 0xb9bcbd, roughness: 1 }));
ground.rotation.x = -Math.PI / 2;
ground.receiveShadow = true;
scene.add(ground);
const grid = new THREE.GridHelper(24, 24, 0x9a9fa2, 0xa9aeb1);
grid.position.y = 0.002;
scene.add(grid);

function theme() {
	const dark = document.documentElement.dataset.theme === 'dark' || (!document.documentElement.dataset.theme && matchMedia('(prefers-color-scheme: dark)').matches);
	const bg = dark ? 0x1c2024 : 0xcfd5da;
	scene.background = new THREE.Color(bg);
	scene.fog = new THREE.Fog(bg, 22, 60);
	ground.material.color.set(dark ? 0x2a2f34 : 0xb9bcbd);
	grid.material.color?.set?.(dark ? 0x3a4046 : 0xa3a7a9);
}
theme();
new MutationObserver(theme).observe(document.documentElement, { attributes: true, attributeFilter: ['data-theme'] });
matchMedia('(prefers-color-scheme: dark)').addEventListener('change', theme);

function makeRig(geo, material) {
	const g = new THREE.Group();
	const meshes = {};
	for (const p of PARTS) {
		const m = new THREE.Mesh(geo[p], material);
		m.matrixAutoUpdate = false;
		m.castShadow = true;
		g.add(m);
		meshes[p] = m;
	}
	scene.add(g);
	return { group: g, meshes };
}
function setPose(rig, pose, x, air) {
	rig.group.position.set(x, 3 + air, 0);
	for (const p of PARTS) rig.meshes[p].matrix.copy(pose.parts[p]);
}

// sockets: where each limb's joint would be (dot) and the line to where its end really is
const socketGroup = new THREE.Group();
scene.add(socketGroup);
const dotGeo = new THREE.SphereGeometry(0.09, 12, 8);
const sockets = {};
for (const p of LIMBS) {
	const a = new THREE.Mesh(dotGeo, new THREE.MeshBasicMaterial({ color: 0xe8251a, depthTest: false }));
	const b = new THREE.Mesh(dotGeo, new THREE.MeshBasicMaterial({ color: 0xffffff, depthTest: false }));
	const line = new THREE.Line(new THREE.BufferGeometry().setFromPoints([new THREE.Vector3(), new THREE.Vector3()]), new THREE.LineBasicMaterial({ color: 0xe8251a, depthTest: false }));
	for (const o of [a, b, line]) (o.renderOrder = 10), socketGroup.add(o);
	sockets[p] = { a, b, line };
}
function setSockets(pose, x, air) {
	socketGroup.position.set(x, 3 + air, 0);
	for (const p of LIMBS) {
		const s = sockets[p];
		const end = new THREE.Vector3(...JOINT[p][1]).applyMatrix4(pose.parts[p]);
		s.a.position.copy(pose.socket[p]);
		s.b.position.copy(end);
		s.line.geometry.setFromPoints([pose.socket[p], end]);
	}
}

// ---------------------------------------------------------------- state and UI
const state = { clip: null, f: 0, playing: true, speed: 1, compare: false, sockets: true, cam: 'tres' };
let clips = [], rigNew, rigOld;
const HOLD = 24; // frames a one-shot rests in its last pose before it plays again

const HITSTOP = 4.5; // frames (75 ms) the body stops on contact when it plays, like the game's hit-stop
function clipLength(c) {
	return c.loop ? c.len : c.len + HOLD + (c.hit != null ? HITSTOP : 0);
}
// playback time -> clip frame: a one-shot freezes HITSTOP frames on its hit
function clipFrame(c, t) {
	if (c.loop) return t;
	if (c.hit != null && state.playing && state.speed >= 0.5) {
		if (t > c.hit + HITSTOP) t -= HITSTOP;
		else if (t > c.hit) t = c.hit;
	}
	return Math.min(t, c.len + 12); // trailing parts land
}
function slides(c) {
	let arm = 0, leg = 0;
	for (let f = 0; f <= c.len; f += 1) {
		const pose = poseNew(c, f);
		for (const p of LIMBS) {
			const end = new THREE.Vector3(...JOINT[p][1]).applyMatrix4(pose.parts[p]);
			const d = end.distanceTo(pose.socket[p]);
			if (p.endsWith('Arm')) arm = Math.max(arm, d); else leg = Math.max(leg, d);
		}
	}
	return { arm, leg };
}
const fmt = n => n.toFixed(2).replace('.', ',');

function select(id, fromHash) {
	const c = clips.find(x => x.id === id) || clips[0];
	state.clip = c;
	state.f = 0;
	for (const b of document.querySelectorAll('#list button')) b.setAttribute('aria-current', b.dataset.id === c.id ? 'true' : 'false');
	$('name').textContent = c.name;
	$('group').textContent = c.group;
	$('info').textContent = c.info;
	$('tip').textContent = c.tip || '';
	$('tip').hidden = !c.tip;
	const s = c._slides || (c._slides = slides(c));
	$('slideArm').textContent = fmt(s.arm);
	$('slideLeg').textContent = fmt(s.leg);
	$('slideArmBar').style.width = Math.min(100, (s.arm / 1.2) * 100) + '%';
	$('slideLegBar').style.width = Math.min(100, (s.leg / 1.8) * 100) + '%';
	const q = c._metrics || (c._metrics = metrics(c));
	$('speedInfo').textContent = `giro mais rápido: ${Math.round(q.peak)}° por quadro (limite ${MAX_TURN * 2})`;
	$('len').textContent = (c.len / FPS).toFixed(2).replace('.', ',') + ' s' + (c.loop ? ' · em loop' : '');
	$('hitInfo').textContent = c.hit != null ? `acerto no quadro ${c.hit} (${Math.round((c.hit / FPS) * 1000)} ms)` : '';
	const scrub = $('scrub');
	scrub.max = clipLength(c);
	const mark = $('hitMark');
	mark.hidden = c.hit == null;
	if (c.hit != null) mark.style.left = (c.hit / clipLength(c)) * 100 + '%';
	if (!fromHash && location.hash.slice(1) !== c.id) history.replaceState(null, '', '#' + c.id);
	setCamera(state.cam, true);
}

const CAMS = {
	tres: [6.5, 5.2, -8.5],
	frente: [0, 4.2, -10.5],
	lado: [11, 4, 0],
	costas: [0, 6.2, 9.5],
};
function setCamera(name, keep) {
	state.cam = name;
	for (const b of document.querySelectorAll('#cams button')) b.setAttribute('aria-pressed', b.dataset.cam === name ? 'true' : 'false');
	const air = state.clip?.air || 0;
	const wide = state.compare ? 1.45 : 1;
	const p = CAMS[name];
	if (keep && controls._userMoved) {
		controls.target.y = 3 + air;
		return;
	}
	controls.target.set(0, 2.9 + air, 0);
	camera.position.set(p[0] * wide, p[1] + air, p[2] * wide);
	controls._userMoved = false;
}
controls.addEventListener('start', () => (controls._userMoved = true));

function renderList() {
	const groups = [...new Set(clips.map(c => c.group))];
	$('list').innerHTML = groups.map(g => `<section><h3>${g}</h3>${clips.filter(c => c.group === g).map(c => `<button data-id="${c.id}" aria-current="false">${c.name}</button>`).join('')}</section>`).join('');
	$('list').addEventListener('click', e => {
		const b = e.target.closest('button[data-id]');
		if (b) select(b.dataset.id);
	});
}

function resize() {
	const r = view.getBoundingClientRect();
	renderer.setSize(r.width, r.height, false);
	renderer.domElement.style.width = r.width + 'px';
	renderer.domElement.style.height = r.height + 'px';
	camera.aspect = r.width / Math.max(r.height, 1);
	camera.updateProjectionMatrix();
}
const ro = new ResizeObserver(resize);
ro.observe(view);

const labelNew = $('labelNew'), labelOld = $('labelOld');
function placeLabel(el, x, y) {
	const v = new THREE.Vector3(x, y, 0).project(camera);
	const r = view.getBoundingClientRect();
	el.style.transform = `translate(${((v.x + 1) / 2) * r.width}px, ${((1 - v.y) / 2) * r.height}px) translate(-50%, -100%)`;
}

let last = performance.now();
function frame(now) {
	const dt = Math.min((now - last) / 1000, 0.1);
	last = now;
	const c = state.clip;
	if (c) {
		const total = clipLength(c);
		if (state.playing) state.f = (state.f + dt * FPS * state.speed) % total;
		const f = clipFrame(c, state.f);
		const xNew = state.compare ? 2.3 : 0;
		const pn = poseNew(c, f);
		setPose(rigNew, pn, xNew, c.air);
		socketGroup.visible = state.sockets;
		if (state.sockets) setSockets(pn, xNew, c.air);
		rigOld.group.visible = state.compare;
		if (state.compare) setPose(rigOld, poseOld(c, f), -2.3, c.air);
		labelNew.hidden = labelOld.hidden = !state.compare;
		if (state.compare) {
			placeLabel(labelNew, xNew, 3 + c.air + 3.1);
			placeLabel(labelOld, -2.3, 3 + c.air + 3.1);
		}
		$('scrub').value = state.f;
		$('frame').textContent = `${Math.floor(f)}/${c.len}`;
	}
	controls.update();
	renderer.render(scene, camera);
	requestAnimationFrame(frame);
}

function setPlaying(on) {
	state.playing = on;
	$('play').textContent = on ? 'Pausar' : 'Tocar';
	$('play').setAttribute('aria-pressed', on ? 'false' : 'true');
}

async function boot() {
	const [rigData, loco] = await Promise.all([fetch('rig.json').then(r => r.json()), fetch('loco.json').then(r => r.json())]);
	const tex = await new THREE.TextureLoader().loadAsync('boneco.png');
	tex.flipY = false;
	tex.colorSpace = THREE.SRGBColorSpace;
	tex.anisotropy = 4;
	const geo = {};
	for (const p of PARTS) {
		const d = rigData[MESH[p]];
		const g = new THREE.BufferGeometry();
		g.setAttribute('position', new THREE.Float32BufferAttribute(d.p, 3));
		g.setAttribute('normal', new THREE.Float32BufferAttribute(d.n, 3));
		g.setAttribute('uv', new THREE.Float32BufferAttribute(d.uv, 2));
		g.setIndex(d.i);
		g.computeVertexNormals();
		geo[p] = g;
	}
	rigNew = makeRig(geo, new THREE.MeshStandardMaterial({ map: tex, roughness: 0.75, alphaTest: 0.1 }));
	rigOld = makeRig(geo, new THREE.MeshStandardMaterial({ color: 0x8b9096, roughness: 0.85 }));
	clips = build(loco);
	for (const c of clips) retime(c);
	renderList();
	resize();
	select(location.hash.slice(1), true);
	$('status').hidden = true;
	requestAnimationFrame(frame);
}

$('play').addEventListener('click', () => setPlaying(!state.playing));
$('scrub').addEventListener('input', e => {
	setPlaying(false);
	state.f = +e.target.value;
});
$('speeds').addEventListener('click', e => {
	const b = e.target.closest('button[data-speed]');
	if (!b) return;
	state.speed = +b.dataset.speed;
	for (const x of document.querySelectorAll('#speeds button')) x.setAttribute('aria-pressed', x === b ? 'true' : 'false');
});
$('cams').addEventListener('click', e => {
	const b = e.target.closest('button[data-cam]');
	if (b) (controls._userMoved = false), setCamera(b.dataset.cam);
});
$('compare').addEventListener('change', e => {
	state.compare = e.target.checked;
	controls._userMoved = false;
	setCamera(state.cam);
});
$('sockets').addEventListener('change', e => (state.sockets = e.target.checked));
addEventListener('hashchange', () => select(location.hash.slice(1), true));
addEventListener('keydown', e => {
	if (e.target.closest('input,button') && e.key === ' ') return;
	if (e.key === ' ') e.preventDefault(), setPlaying(!state.playing);
	if (e.key === 'ArrowRight' || e.key === 'ArrowLeft') {
		setPlaying(false);
		state.f = Math.max(0, Math.min(clipLength(state.clip), Math.floor(state.f) + (e.key === 'ArrowRight' ? 1 : -1)));
	}
});

// for checking frames from outside (screenshots)
window.r6view = {
	show(id, f, opts = {}) {
		select(id, true);
		setPlaying(false);
		state.f = f;
		if ('compare' in opts) (state.compare = opts.compare), ($('compare').checked = opts.compare);
		if ('sockets' in opts) (state.sockets = opts.sockets), ($('sockets').checked = opts.sockets);
		controls._userMoved = false;
		setCamera(opts.cam || state.cam);
	},
	ids: () => clips.map(c => c.id),
	report: () => clips.map(c => ({ id: c.id, len: Math.round(c.len), hit: c.hit != null ? Math.round(c.hit) : null, ...(c._metrics || (c._metrics = metrics(c))) })),
};

boot().catch(err => {
	$('status').textContent = 'Não consegui carregar o boneco: ' + err.message;
});

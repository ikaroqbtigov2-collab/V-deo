// R6 animation viewer: poses the uploaded R6 dummy with the clips in clips.js.
import * as THREE from './three.module.min.js';
import { OrbitControls } from './OrbitControls.js';
import { build, OLD } from './clips.js';

const D = Math.PI / 180;
const FPS = 60;
const PARTS = ['Torso', 'Head', 'RightArm', 'LeftArm', 'RightLeg', 'LeftLeg'];
const MESH = { Torso: 'Torso', Head: 'Head', RightArm: 'Right Arm', LeftArm: 'Left Arm', RightLeg: 'Right Leg', LeftLeg: 'Left Leg' };
// joint position in the parent, joint position in the part (Roblox R6 Motor6D C0 / C1)
const JOINT = {
	Torso: [[0, 0, 0], [0, 0, 0]],
	Head: [[0, 1, 0], [0, -0.5, 0]],
	RightArm: [[1, 0.5, 0], [-0.5, 0.5, 0]],
	LeftArm: [[-1, 0.5, 0], [0.5, 0.5, 0]],
	RightLeg: [[1, -1, 0], [0.5, 1, 0]],
	LeftLeg: [[-1, -1, 0], [-0.5, 1, 0]],
};
const SIDE = { RightArm: 1, LeftArm: -1, RightLeg: 1, LeftLeg: -1 };
const LIMBS = ['RightArm', 'LeftArm', 'RightLeg', 'LeftLeg'];

const M = () => new THREE.Matrix4();
const T = (x, y, z) => M().makeTranslation(x, y, z);
const Tv = v => T(v[0], v[1], v[2]);
const Tn = v => T(-v[0], -v[1], -v[2]);

// ---------------------------------------------------------------- easing
function bezier(x1, y1, x2, y2) {
	const f = (a, b, t) => 3 * a * t * (1 - t) ** 2 + 3 * b * t * t * (1 - t) + t ** 3;
	return x => {
		let lo = 0, hi = 1;
		for (let i = 0; i < 24; i++) {
			const m = (lo + hi) / 2;
			if (f(x1, x2, m) < x) lo = m; else hi = m;
		}
		return f(y1, y2, (lo + hi) / 2);
	};
}
const inOutCubic = t => (t < 0.5 ? 4 * t ** 3 : 1 - (-2 * t + 2) ** 3 / 2);
const NAMED = {
	linear: t => t,
	sineInOut: t => -(Math.cos(Math.PI * t) - 1) / 2,
	quadIn: t => t * t,
	quadOut: t => 1 - (1 - t) ** 2,
	quadInOut: t => (t < 0.5 ? 2 * t * t : 1 - (-2 * t + 2) ** 2 / 2),
	snap: t => 1 - (1 - t) ** 3,
	heavyIn: bezier(0.65, 0, 0.85, 0.45),
};
function settle(o) {
	const d = -Math.log(o) / 0.4, w = 2 * Math.PI * 1.25;
	return t => (t >= 1 ? 1 : 1 - Math.exp(-d * t) * Math.cos(w * t));
}
const recover = o => t => (t >= 1 ? 1 : inOutCubic(t) + o * Math.sin(Math.PI * Math.max(0, (t - 0.5) * 2)));
const easeCache = new Map();
function ease(spec) {
	if (typeof spec === 'string') return NAMED[spec] || NAMED.sineInOut;
	if (!easeCache.has(spec)) easeCache.set(spec, spec.settle ? settle(spec.settle) : spec.recover ? recover(spec.recover) : NAMED.sineInOut);
	return easeCache.get(spec);
}

// ---------------------------------------------------------------- sampling the new clips
const ANG = ['lean', 'twist', 'tilt', 'nod', 'turn', 'raise', 'spread', 'swing'];
function lerpEntry(a = {}, b = {}, u) {
	const o = { pos: {} };
	for (const k of ANG) o[k] = (a[k] || 0) + ((b[k] || 0) - (a[k] || 0)) * u;
	for (const k of ['forward', 'up', 'right']) {
		const x = a.pos?.[k] || 0, y = b.pos?.[k] || 0;
		o.pos[k] = x + (y - x) * u;
	}
	const root = p => (p.space === 'root' ? 1 : 0), gr = p => (p.ground ? 1 : 0);
	o.rootW = root(a) + (root(b) - root(a)) * u;
	o.groundW = gr(a) + (gr(b) - gr(a)) * u;
	o.hips = (a.hips ?? 0.35) + ((b.hips ?? 0.35) - (a.hips ?? 0.35)) * u;
	return o;
}
function partAt(clip, part, f) {
	let t = f + (clip.leads[part] || 0);
	if (clip.loop) t = ((t % clip.len) + clip.len) % clip.len;
	else t = Math.min(Math.max(t, 0), clip.len);
	const ks = clip.keys;
	let i = 0;
	while (i < ks.length - 2 && ks[i + 1].f <= t) i++;
	const a = ks[i], b = ks[i + 1] || a;
	const span = b.f - a.f;
	const u = span > 0 ? ease(a.ease)(Math.min(Math.max((t - a.f) / span, 0), 1)) : 0;
	return lerpEntry(a.pose[part], b.pose[part], u);
}
function rot(part, a) {
	const m = M();
	if (part === 'Torso' || part === 'Head') {
		m.makeRotationY((part === 'Torso' ? a.twist : a.turn) * D);
		m.multiply(M().makeRotationX(-(part === 'Torso' ? a.lean : a.nod) * D));
		m.multiply(M().makeRotationZ(-a.tilt * D));
	} else {
		const s = SIDE[part];
		m.makeRotationY(a.swing * s * D);
		m.multiply(M().makeRotationX(a.raise * D));
		m.multiply(M().makeRotationZ(a.spread * s * D));
		m.multiply(M().makeRotationY(a.twist * s * D));
	}
	return m;
}
const off = a => T(a.pos.right, a.pos.up, -a.pos.forward);

// Part matrices in root space (HumanoidRootPart at the origin, floor at y = -3), plus the socket
// each limb hangs from, so the slide can be drawn.
function poseNew(clip, f) {
	const e = {};
	for (const p of PARTS) e[p] = partAt(clip, p, f);
	const out = {}, socket = {};
	const torso = off(e.Torso).multiply(rot('Torso', e.Torso));
	out.Torso = torso;
	for (const p of ['Head', 'RightArm', 'LeftArm']) {
		const [jp, jc] = JOINT[p];
		out[p] = torso.clone().multiply(Tv(jp)).multiply(off(e[p])).multiply(rot(p, e[p])).multiply(Tn(jc));
		socket[p] = new THREE.Vector3(...jp).applyMatrix4(torso);
	}
	const tPos = new THREE.Vector3(), tQ = new THREE.Quaternion(), tS = new THREE.Vector3();
	torso.decompose(tPos, tQ, tS);
	for (const p of ['RightLeg', 'LeftLeg']) {
		const a = e[p], [jp, jc] = JOINT[p];
		const local = torso.clone().multiply(Tv(jp)).multiply(off(a)).multiply(rot(p, a)).multiply(Tn(jc));
		let m = local;
		if (a.rootW > 0) {
			const pq = new THREE.Quaternion().slerp(tQ, a.hips);
			const pel = T(tPos.x, tPos.y, tPos.z).multiply(M().makeRotationFromQuaternion(pq));
			const rooted = off(a).multiply(pel).multiply(Tv(jp)).multiply(rot(p, a)).multiply(Tn(jc));
			m = blend(local, rooted, a.rootW);
		}
		if (a.groundW > 0) {
			const sole = new THREE.Vector3(0, -1, 0).applyMatrix4(m);
			m = T(0, (-3 - sole.y) * a.groundW, 0).multiply(m);
		}
		out[p] = m;
		socket[p] = new THREE.Vector3(...jp).applyMatrix4(torso);
	}
	return { parts: out, socket };
}
function blend(a, b, w) {
	if (w >= 1) return b;
	const pa = new THREE.Vector3(), qa = new THREE.Quaternion(), s = new THREE.Vector3();
	const pb = new THREE.Vector3(), qb = new THREE.Quaternion();
	a.decompose(pa, qa, s);
	b.decompose(pb, qb, s);
	return M().compose(pa.lerp(pb, w), qa.slerp(qb, w), new THREE.Vector3(1, 1, 1));
}

// ---------------------------------------------------------------- the game's current poses
const OLDJ = { Torso: 'root', Head: 'neck', RightArm: 'rs', LeftArm: 'ls', RightLeg: 'rh', LeftLeg: 'lh' };
const BASE_STANCE = new Set(['Combate', 'Defesa', 'Dash', 'Habilidades']);
function oldAngles(clip, f) {
	const t = f / FPS;
	const z = { root: [0, 0, 0], neck: [0, 0, 0], rs: [0, 0, 0], ls: [0, 0, 0], rh: [0, 0, 0], lh: [0, 0, 0] };
	if (clip.old === 'idle') {
		const b = Math.sin(t * 1.6) * 2;
		return { ...z, rs: [0, 0, 3 + b], ls: [0, 0, -3 - b] };
	}
	if (clip.old === 'walk' || clip.old === 'run') {
		const run = clip.old === 'run', speed = run ? 26 : 16;
		const ph = t * (run ? 6 + speed * 0.3 : 4 + speed * 0.42), s = Math.sin(ph);
		if (run) return { ...z, rs: [-62 * s + 8, 0, 6], ls: [62 * s + 8, 0, -6], rh: [58 * s, 0, 0], lh: [-58 * s, 0, 0], root: [-16, Math.cos(ph) * 6, 0], neck: [10, 0, 0] };
		const amp = Math.min(speed / 18, 1.3) * 38;
		return { ...z, rs: [-amp * s, 0, 4], ls: [amp * s, 0, -4], rh: [amp * s, 0, 0], lh: [-amp * s, 0, 0], root: [-speed * 0.35, 0, 0] };
	}
	if (clip.old === 'hover') {
		const h = OLD.FlyHover, bob = Math.sin(t * 2.4) * 4;
		return { ...z, ...h, rh: [h.rh[0] + bob, 0, 0], lh: [h.lh[0] - bob, 0, 0] };
	}
	const seq = clip.old;
	const base = BASE_STANCE.has(clip.group) && clip.id !== 'carregar' ? OLD.Stance : {};
	const at = name => {
		const p = OLD[name] || {};
		const o = {};
		for (const j of Object.keys(z)) o[j] = p[j] || base[j] || [0, 0, 0];
		return o;
	};
	let i = 0;
	while (i < seq.length - 2 && seq[i + 1][0] <= f) i++;
	const [fa, na] = seq[i], [fb, nb] = seq[i + 1] || seq[i];
	const u0 = fb > fa ? Math.min(Math.max((f - fa) / (fb - fa), 0), 1) : 0;
	const u = u0 * u0 * (3 - 2 * u0);
	const A = at(na), B = at(nb), o = {};
	for (const j of Object.keys(z)) o[j] = A[j].map((v, k) => v + (B[j][k] - v) * u);
	return o;
}
function poseOld(clip, f) {
	const a = oldAngles(clip, f);
	const R = v => M().makeRotationX(v[0] * D).multiply(M().makeRotationY(v[1] * D)).multiply(M().makeRotationZ(v[2] * D));
	const torso = R(a.root);
	const out = { Torso: torso };
	for (const p of PARTS.slice(1)) {
		const [jp, jc] = JOINT[p];
		out[p] = torso.clone().multiply(Tv(jp)).multiply(R(a[OLDJ[p]])).multiply(Tn(jc));
	}
	return { parts: out, socket: {} };
}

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

function clipLength(c) {
	return c.loop ? c.len : c.len + HOLD;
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
		const f = c.loop ? state.f : Math.min(state.f, c.len);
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
};

boot().catch(err => {
	$('status').textContent = 'Não consegui carregar o boneco: ' + err.message;
});

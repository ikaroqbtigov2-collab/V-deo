// The page of the cape: the Magnet of the game walks, runs and flies; capa.js moves his own cape. The two never talk to
// each other: the walk gives the body, the cape only sees where the body is.
import * as THREE from './three.module.min.js';
import { build } from './clips.js';
import { FPS, PARTS, poseNew, prepare } from './engine.js';
import { loadRig, body } from './elenco.js';
import { COLS, ROWS, makeCape, sew, wind } from './capa.js';

const $ = id => document.getElementById(id), clamp = (x, a, b) => Math.min(b, Math.max(a, x)), D = Math.PI / 180;
const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
$('stage').append(renderer.domElement);
const scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(36, 1, .1, 260);
scene.background = new THREE.Color(0xb7bfc0);
scene.fog = new THREE.Fog(0xb7bfc0, 40, 120);
scene.add(new THREE.HemisphereLight(0xf4f6f4, 0x7d8380, 1.9));
const sun = new THREE.DirectionalLight(0xfff4e2, 3);
sun.castShadow = true;
sun.shadow.mapSize.set(2048, 2048);
sun.shadow.radius = 4;
sun.shadow.bias = -.0006;
sun.shadow.normalBias = .03;
Object.assign(sun.shadow.camera, { left: -9, right: 9, top: 9, bottom: -9, near: 1, far: 50 });
const fill = new THREE.DirectionalLight(0xdfe8ee, 1.5); // from over the viewer's shoulder: black cloth keeps its folds in the shade
scene.add(sun, sun.target, fill, fill.target);

// a pavement of slabs that goes on under whoever walks
const SLAB = 4, WIDE = 17, slabs = new THREE.InstancedMesh(new THREE.BoxGeometry(SLAB - .07, .3, SLAB - .07), new THREE.MeshStandardMaterial({ roughness: .95 }), WIDE * WIDE);
slabs.receiveShadow = true;
slabs.frustumCulled = false;
const under = new THREE.Mesh(new THREE.PlaneGeometry(400, 400), new THREE.MeshStandardMaterial({ color: 0x687270, roughness: 1 }));
under.rotation.x = -Math.PI / 2;
under.receiveShadow = true;
scene.add(slabs, under);
let tile = '';
function pave(x, z) {
	const cx = Math.round(x / SLAB), cz = Math.round(z / SLAB);
	if (tile === `${cx},${cz}`) return;
	tile = `${cx},${cz}`;
	const m = new THREE.Matrix4(), c = new THREE.Color(), half = (WIDE - 1) / 2;
	for (let i = 0; i < WIDE; i++) for (let j = 0; j < WIDE; j++) {
		const a = cx + i - half, b = cz + j - half, r = Math.abs(Math.sin(a * 12.9 + b * 78.2) * 43758.5) % 1;
		slabs.setMatrixAt(i * WIDE + j, m.makeTranslation(a * SLAB, -.15, b * SLAB));
		slabs.setColorAt(i * WIDE + j, c.setHex(a % 6 === 0 || b % 6 === 0 ? 0x7d8784 : 0x949c99).offsetHSL(0, 0, (r - .5) * .025));
	}
	slabs.instanceMatrix.needsUpdate = slabs.instanceColor.needsUpdate = true;
	under.position.set(x, -.16, z);
}

// The model ----------------------------------------------------------------------------------------------------------
// His mantle and his cape are one mesh. The part behind the torso and below it is cloth; the rest stays as it is.
const isCloth = (x, y, z) => y < -.8 || (z > .6 && y < .2); // torso space, back = +z
function split(rig) {
	const n = rig.pieces.findIndex(p => p[2] === 'Item Torso'), [g, paint] = rig.pieces[n];
	const P = g.getAttribute('position').array, N = g.getAttribute('normal').array, U = g.getAttribute('uv').array, I = g.index.array;
	const V = [];
	for (let k = 0; k < P.length / 3; k++) V.push([-P[k * 3], P[k * 3 + 1] - 3, -P[k * 3 + 2], -N[k * 3], N[k * 3 + 1], -N[k * 3 + 2], U[k * 2], U[k * 2 + 1]]);
	const still = [], cloth = [];
	for (let k = 0; k < I.length; k += 3) {
		const t = [V[I[k]], V[I[k + 1]], V[I[k + 2]]];
		if (t.some(v => isCloth(...v))) cloth.push(t);
		else still.push(I[k], I[k + 1], I[k + 2]);
	}
	// the same shape in smaller triangles, so that it can bend between the points it has
	const far = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]) > .42, mid = (a, b) => a.map((q, k) => (q + b[k]) / 2);
	let now = cloth;
	for (let more = true; more;) {
		more = false;
		const next = [];
		for (const [a, b, c] of now) {
			const s = [far(a, b), far(b, c), far(c, a)], many = s.filter(Boolean).length;
			if (many === 0) { next.push([a, b, c]); continue; }
			more = true;
			const ab = mid(a, b), bc = mid(b, c), ca = mid(c, a);
			if (many === 3) next.push([a, ab, ca], [ab, b, bc], [ca, bc, c], [ab, bc, ca]);
			else if (many === 1) next.push(...(s[0] ? [[a, ab, c], [ab, b, c]] : s[1] ? [[a, b, bc], [a, bc, c]] : [[a, b, ca], [ca, b, c]]));
			else next.push(...(!s[0] ? [[a, b, bc], [a, bc, ca], [ca, bc, c]] : !s[1] ? [[a, ab, ca], [ab, b, c], [ab, c, ca]] : [[a, ab, c], [ab, bc, c], [ab, b, bc]]));
		}
		now = next;
	}
	const seen = new Map(), place = [], facing = [], uv = [], index = [];
	for (const t of now) for (const v of t) {
		const key = v.map(q => q.toFixed(4)).join();
		if (!seen.has(key)) { seen.set(key, place.length / 3); place.push(v[0], v[1], v[2]); facing.push(v[3], v[4], v[5]); uv.push(v[6], v[7]); }
		index.push(seen.get(key));
	}
	const rest = g.clone();
	rest.setIndex(still);
	const moving = new THREE.BufferGeometry();
	moving.setAttribute('position', new THREE.BufferAttribute(new Float32Array(place), 3).setUsage(THREE.DynamicDrawUsage));
	moving.setAttribute('normal', new THREE.BufferAttribute(new Float32Array(facing), 3).setUsage(THREE.DynamicDrawUsage));
	moving.setAttribute('uv', new THREE.BufferAttribute(new Float32Array(uv), 2));
	moving.setIndex(index);
	const pieces = rig.pieces.slice();
	pieces[n] = [rest, paint, 'Item Torso'];
	return { rig: { ...rig, pieces }, moving, paint, sewn: sew(place, facing), hard: { place: Float32Array.from(place), facing: Float32Array.from(facing) } };
}
function actor(rig) {
	const s = split(rig), who = body(s.rig), cloth = new THREE.Mesh(s.moving, s.paint), group = new THREE.Group();
	cloth.frustumCulled = false;
	cloth.castShadow = cloth.receiveShadow = true;
	cloth.matrixAutoUpdate = false;
	group.add(who.group, cloth);
	group.visible = false;
	scene.add(group);
	return { ...s, who, cloth, group, cape: makeCape() };
}

// The walk (nothing below knows of the cape) -------------------------------------------------------------------------
const clips = Object.fromEntries(build(await fetch('loco.json').then(r => r.json())).map(c => [c.id, prepare(c)]));
const _p = [new THREE.Vector3(), new THREE.Vector3()], _q = [new THREE.Quaternion(), new THREE.Quaternion()], _s = new THREE.Vector3(), ONE = new THREE.Vector3(1, 1, 1);
function blend(a, b, w) {
	if (w <= 0) return a;
	if (w >= 1) return b;
	const out = {};
	for (const p of PARTS) {
		a[p].decompose(_p[0], _q[0], _s);
		b[p].decompose(_p[1], _q[1], _s);
		out[p] = new THREE.Matrix4().compose(_p[0].lerp(_p[1], w), _q[0].slerp(_q[1], w), ONE);
	}
	return out;
}
const sample = (id, f) => poseNew(clips[id], f).parts;
const smooth = s => { const k = clamp(s, 0, 1); return k * k * (3 - 2 * k); };
const st = { mode: 'andar', wind: 1, toward: .5, slow: false, before: false, view: 'canto', who: 0, stick: null, jump: 0 };
const me = { x: 0, y: 0, z: 0, yaw: 0, speed: 0, vy: 0, phase: 0, t: 0, fly: 0, airAt: -9, hitAt: -9, lean: 0, roll: 0 };
const SPEED = { parado: 0, andar: 10, correr: 26, curvas: 20, voar: 52, pular: 10, lutar: 0 };
const turnTo = (a, b) => ((b - a + Math.PI) % (2 * Math.PI) + 2 * Math.PI) % (2 * Math.PI) - Math.PI;
function move(dt) {
	me.t += dt;
	let want = SPEED[st.mode], yaw = me.yaw;
	if (st.stick) {
		const [sx, sy] = st.stick, how = Math.min(Math.hypot(sx, sy), 1);
		want = st.mode === 'voar' ? 52 * how : how > .75 ? 26 : 10 * smooth(how / .4);
		if (how > .1) yaw = orb.yaw + Math.atan2(sx, sy);
	} else if (st.mode === 'curvas') yaw = me.yaw + dt * 2.1 * Math.sin(me.t * .9);
	else if (st.mode === 'voar') yaw = me.yaw + dt * .55 * Math.sin(me.t * .5);
	const turn = clamp(turnTo(me.yaw, yaw), -dt * 7, dt * 7);
	me.yaw += turn;
	const rate = want > me.speed ? 38 : 60;
	me.speed += clamp(want - me.speed, -rate * dt, rate * dt);
	const flying = st.mode === 'voar';
	me.fly += (Number(flying) - me.fly) * (1 - Math.exp(-dt * 4));
	if (flying) {
		me.vy += ((7 + Math.sin(me.t * .7) * 1.6 - me.y) * 2 - me.vy) * (1 - Math.exp(-dt * 3));
		me.y += me.vy * dt;
	} else {
		if (st.mode === 'pular' && me.y <= 0 && me.t - me.airAt > 1.5) { me.vy = 46; me.airAt = me.t; }
		if (st.jump) { st.jump = 0; if (me.y <= 0) { me.vy = 46; me.airAt = me.t; } }
		me.vy -= 98 * dt;
		me.y += me.vy * dt;
		if (me.y <= 0) { me.y = 0; me.vy = 0; }
	}
	me.x -= Math.sin(me.yaw) * me.speed * dt;
	me.z -= Math.cos(me.yaw) * me.speed * dt;
	me.roll += (clamp(turn / Math.max(dt, 1e-4), -3, 3) * me.speed * .0042 - me.roll) * (1 - Math.exp(-dt * 6));
}
let fight = 0;
function pose(dt) {
	const clock = me.t * FPS;
	let p = sample('parado', clock);
	const go = smooth(me.speed / 7), run = smooth((me.speed - 9) / 17), stride = 5.2 + 11 * clamp((me.speed - 6) / 20, 0, 1);
	me.phase = (me.phase + dt * Math.min(me.speed, 34) / stride) % 1;
	if (go > 0) p = blend(p, blend(sample('andar', ((me.phase + .5) % 1) * 50), sample('correr', me.phase * 38), run), go);
	if (st.mode === 'lutar') {
		const list = ['soco1', 'soco2', 'soco3', 'chute'].map(id => [id, clips[id].len]);
		fight = (fight + dt * FPS) % list.reduce((a, b) => a + b[1], 0);
		let f = fight, k = 0;
		while (f >= list[k][1]) f -= list[k++][1];
		p = sample(list[k][0], f);
	}
	const air = me.y > .05 ? clamp((me.t - me.airAt) * 6, 0, 1) : 0;
	if (me.fly < .02 && air > 0) p = blend(p, me.vy > -8 ? sample('pulo', Math.min((me.t - me.airAt) * FPS, 26)) : sample('queda', clock), air);
	if (me.fly > .02) p = blend(p, blend(sample('levitar', clock), sample('voar', clock), smooth(me.speed / 30)), me.fly);
	return p;
}

// Camera and light ---------------------------------------------------------------------------------------------------
const VIEWS = { costas: [0, .16], canto: [.75, .14], lado: [Math.PI / 2, .1], frente: [Math.PI - .5, .1] };
const orb = { yaw: .75, off: .75, pitch: .14, dist: 13, at: new THREE.Vector3(0, 3, 0) };
let free = false;
function look(dt) {
	const ease = 1 - Math.exp(-dt * 5);
	if (!free) {
		orb.off += (VIEWS[st.view][0] - orb.off) * ease;
		orb.pitch += (VIEWS[st.view][1] - orb.pitch) * ease;
	}
	const base = st.stick ? null : me.yaw;
	if (base !== null && !free) orb.yaw += turnTo(orb.yaw, base + orb.off) * (1 - Math.exp(-dt * 3));
	orb.at.set(me.x, me.y + 2.55 + me.fly * .3, me.z);
	const c = Math.cos(orb.pitch), d = orb.dist * (1 + me.fly * .12);
	camera.position.set(orb.at.x + Math.sin(orb.yaw) * c * d, Math.max(.4, orb.at.y + Math.sin(orb.pitch) * d), orb.at.z + Math.cos(orb.yaw) * c * d);
	camera.lookAt(orb.at);
	fill.target.position.copy(orb.at);
	fill.position.set(camera.position.x + Math.cos(orb.yaw) * 7, camera.position.y + 6, camera.position.z - Math.sin(orb.yaw) * 7);
	sun.target.position.copy(orb.at);
	sun.position.set(orb.at.x + 9, orb.at.y + 18, orb.at.z + 8);
}

// One frame ----------------------------------------------------------------------------------------------------------
const actors = [], HALF = { Torso: [1, 1, .5], RightArm: [.5, 1, .5], LeftArm: [.5, 1, .5], RightLeg: [.5, 1, .5], LeftLeg: [.5, 1, .5] };
const WIND = [0, 9, 24], world = new THREE.Matrix4(), blow = [0, 0, 0], tilt = new THREE.Matrix4();
let airClock = 0, cost = 0;
function step(dt) {
	const a = actors[st.who];
	move(dt);
	airClock += dt;
	const p = pose(dt);
	world.makeTranslation(me.x, me.y + 3, me.z).multiply(tilt.makeRotationY(me.yaw)).multiply(tilt.makeRotationZ(me.roll * (st.mode === 'voar' ? 1.6 : 1)));
	for (const k of PARTS) p[k] = p[k].clone().premultiply(world);
	a.who.set(p);
	const torso = a.who.parts.Torso.elements;
	wind(airClock, me.x, me.z, st.toward, WIND[st.wind], blow);
	const from = performance.now();
	a.cape.step(dt, torso, Object.keys(HALF).map(k => [a.who.parts[k].elements, HALF[k]]), blow, 0);
	const g = a.moving, place = g.attributes.position, facing = g.attributes.normal;
	if (st.before) {
		place.array.set(a.hard.place);
		facing.array.set(a.hard.facing);
		a.cloth.matrix.copy(a.who.parts.Torso);
	} else {
		a.sewn(a.cape.points, place.array, facing.array);
		a.cloth.matrix.identity();
	}
	a.cloth.matrixWorldNeedsUpdate = true;
	cost += (performance.now() - from - cost) * .05;
	place.needsUpdate = facing.needsUpdate = true;
	pave(me.x, me.z);
	look(dt);
}

// Buttons ------------------------------------------------------------------------------------------------------------
const NOTES = {
	parado: 'O corpo só respira. O que mexe a capa é o vento.', andar: 'O ar abre a capa para trás e as pernas empurram o pano por dentro.',
	correr: 'Mais velocidade, capa mais alta, com ondas descendo até a barra.', curvas: 'Ela atrasa na curva e joga para o lado de fora.',
	voar: 'Deitado no ar, a capa estica atrás dele e tremula.', pular: 'Sobe na queda e assenta no pouso.', lutar: 'O giro do tronco puxa a capa. Nenhum golpe tem capa animada.',
};
function mark(sel, on) {
	for (const e of document.querySelectorAll(sel)) {
		e.classList.toggle('on', on(e));
		e.setAttribute('aria-pressed', on(e));
	}
}
function refresh() {
	mark('[data-mode]', e => e.dataset.mode === st.mode);
	mark('[data-wind]', e => +e.dataset.wind === st.wind);
	mark('[data-view]', e => !free && e.dataset.view === st.view);
	mark('[data-who]', e => +e.dataset.who === st.who);
	mark('#before', () => st.before);
	mark('#slow', () => st.slow);
	$('now').textContent = document.querySelector(`[data-mode=${st.mode}]`).textContent;
	$('note').textContent = st.before ? 'Como está no jogo hoje: dura, colada no tronco.' : NOTES[st.mode];
	actors.forEach((a, n) => (a.group.visible = n === st.who));
}
document.addEventListener('click', e => {
	const b = e.target.closest('button');
	if (!b) return;
	const d = b.dataset;
	if (d.mode) st.mode = d.mode, fight = 0;
	if (d.wind) st.wind = +d.wind;
	if (d.view) st.view = d.view, free = false;
	if (d.who) st.who = +d.who;
	if (b.id === 'turn') { st.toward += Math.PI / 4; aim(); }
	if (b.id === 'before') st.before = !st.before;
	if (b.id === 'slow') st.slow = !st.slow;
	refresh();
});
function aim() { $('arrow').style.transform = `rotate(${(orb.yaw - st.toward) / D}deg)`; }

const keys = {};
function fromKeys() {
	const x = (keys.KeyD || keys.ArrowRight ? 1 : 0) - (keys.KeyA || keys.ArrowLeft ? 1 : 0), y = (keys.KeyW || keys.ArrowUp ? 1 : 0) - (keys.KeyS || keys.ArrowDown ? 1 : 0);
	drive(x || y ? [-x, y].map(q => q / Math.hypot(x, y) * (keys.ShiftLeft ? .4 : 1)) : null);
}
function drive(v) {
	if (v && !st.stick && st.mode !== 'voar') st.mode = 'parado', refresh();
	if (!v && st.stick) free = true;
	st.stick = v;
}
addEventListener('keydown', e => {
	if (e.target.matches?.('input')) return;
	if (e.code === 'Space') { e.preventDefault(); st.jump = 1; }
	if (/^(Key[WASD]|Arrow)/.test(e.code)) { e.preventDefault(); keys[e.code] = true; fromKeys(); }
	if (e.code === 'ShiftLeft') keys.ShiftLeft = true, fromKeys();
});
addEventListener('keyup', e => { if (keys[e.code]) { keys[e.code] = false; fromKeys(); } });
addEventListener('blur', () => { for (const k in keys) keys[k] = false; drive(null); });
const pad = $('pad'), knob = $('knob');
pad.addEventListener('pointerdown', e => { pad.setPointerCapture(e.pointerId); hold(e); });
pad.addEventListener('pointermove', e => pad.hasPointerCapture(e.pointerId) && hold(e));
for (const n of ['pointerup', 'pointercancel']) pad.addEventListener(n, () => { knob.style.transform = ''; drive(null); });
function hold(e) {
	const r = pad.getBoundingClientRect(), R = r.width / 2, x = (e.clientX - r.left - R) / R, y = (e.clientY - r.top - R) / R, l = Math.max(1, Math.hypot(x, y));
	knob.style.transform = `translate(${x / l * R * .6}px,${y / l * R * .6}px)`;
	drive([-x / l, -y / l]);
}

const cv = renderer.domElement, pts = new Map(), gap = () => { const [a, b] = [...pts.values()]; return Math.hypot(a[0] - b[0], a[1] - b[1]); };
cv.addEventListener('pointerdown', e => { pts.set(e.pointerId, [e.clientX, e.clientY]); cv.setPointerCapture(e.pointerId); });
cv.addEventListener('pointermove', e => {
	const p = pts.get(e.pointerId);
	if (!p) return;
	const was = pts.size === 2 ? gap() : 0;
	pts.set(e.pointerId, [e.clientX, e.clientY]);
	if (pts.size === 2) return void (orb.dist = clamp(orb.dist * was / Math.max(gap(), 1), 6, 40));
	if (!free) { free = true; refresh(); }
	orb.yaw -= (e.clientX - p[0]) * .007;
	orb.pitch = clamp(orb.pitch + (e.clientY - p[1]) * .006, -.2, 1.4);
});
for (const n of ['pointerup', 'pointercancel']) cv.addEventListener(n, e => pts.delete(e.pointerId));
cv.addEventListener('wheel', e => { e.preventDefault(); orb.dist = clamp(orb.dist * (1 + Math.sign(e.deltaY) * .09), 6, 40); }, { passive: false });

function size() {
	const w = innerWidth, h = innerHeight, bar = $('bar').getBoundingClientRect().top, narrow = w <= 760, top = narrow ? $('top').getBoundingClientRect().bottom : 0;
	renderer.setSize(w, h);
	camera.aspect = w / h;
	const tall = 2 * Math.tan(camera.fov * D / 2);
	orb.dist = Math.max(8.4 * h / ((bar - top) * tall), 7.6 * h / (w * tall));
	camera.setViewOffset(w, h, 0, h / 2 - (top + bar) / 2, w, h);
	camera.updateProjectionMatrix();
	$('hand').style.bottom = `${h - bar + 12}px`;
}

const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
try {
	for (const f of ['Ima', 'Ima_Charlie']) actors.push(actor(await loadRig(`elenco/${f}.glb`)));
	if (reduce) st.mode = 'parado', st.wind = 0;
	refresh();
	size();
	addEventListener('resize', size);
	let last = performance.now();
	renderer.setAnimationLoop(now => {
		if (window.__hold) return;
		const dt = Math.min((now - last) / 1000, .05);
		last = now;
		step(dt * (st.slow ? .25 : 1));
		aim();
		renderer.render(scene, camera);
	});
	window.__capa = { st, me, orb, actors, step, refresh, cost: () => cost, draw: () => renderer.render(scene, camera), look };
	$('load').remove();
} catch (e) {
	console.error(e);
	$('load').textContent = 'A cena não abriu. Atualize a página para tentar de novo.';
}

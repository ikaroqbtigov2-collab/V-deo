// The page of the mask: the Masked variant of the game moves with the game's own clips; mascara.js moves the cloth of his own
// mask. The two never talk to each other: the clips give the body, the cloth only sees where the body is.
import * as THREE from './three.module.min.js';
import { build } from './clips.js';
import { FPS, PARTS, poseNew, prepare } from './engine.js';
import { NAME, blocks, jointsAt } from './colorado.js';
import { CLIPS } from './briga_clips.js';
import { loadRig, body } from './elenco.js';
import { wind } from './capa.js';
import { TOP, makeMask, sew } from './mascara.js';
import { gameMask } from './mascara_jogo.js';

const $ = id => document.getElementById(id), clamp = (x, a, b) => Math.min(b, Math.max(a, x)), D = Math.PI / 180;
const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
$('stage').append(renderer.domElement);
const scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(32, 1, .1, 260);
scene.background = new THREE.Color(0xb7bfc0);
scene.fog = new THREE.Fog(0xb7bfc0, 40, 120);
scene.add(new THREE.HemisphereLight(0xf4f6f4, 0x7d8380, 1.9));
const sun = new THREE.DirectionalLight(0xfff4e2, 2.6);
sun.castShadow = true;
sun.shadow.mapSize.set(2048, 2048);
sun.shadow.radius = 3;
sun.shadow.bias = -.0004;
sun.shadow.normalBias = .02;
Object.assign(sun.shadow.camera, { left: -5, right: 5, top: 5, bottom: -5, near: 1, far: 50 });
const fill = new THREE.DirectionalLight(0xdfe8ee, .9);
scene.add(sun, sun.target, fill, fill.target);

// a pavement of slabs that goes on under whoever walks
const SLAB = 4, WIDE = 17, slabs = new THREE.InstancedMesh(new THREE.BoxGeometry(SLAB - .07, .3, SLAB - .07), new THREE.MeshStandardMaterial({ roughness: .95 }), WIDE * WIDE);
slabs.receiveShadow = true;
slabs.frustumCulled = false;
const under = new THREE.Mesh(new THREE.PlaneGeometry(400, 400), new THREE.MeshStandardMaterial({ color: 0x687270, roughness: 1 }));
under.rotation.x = -Math.PI / 2;
under.receiveShadow = true;
const ground = new THREE.Group();
ground.add(slabs, under);
scene.add(ground);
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
// His own mask, corner by corner, in head space. Its big triangles are cut in smaller ones on the very same planes, so
// that the cloth can fold between the corners it has; at rest it is the same picture.
function take(rig) {
	const n = rig.pieces.findIndex(p => p[2].includes('Shiesty')), [g, paint] = rig.pieces[n];
	const P = g.getAttribute('position').array, N = g.getAttribute('normal').array, U = g.getAttribute('uv').array, I = g.index.array, V = [];
	for (let k = 0; k < P.length / 3; k++) V.push([-P[k * 3], P[k * 3 + 1] - 4.5, -P[k * 3 + 2], -N[k * 3], N[k * 3 + 1], -N[k * 3 + 2], U[k * 2], U[k * 2 + 1]]);
	const mid = (a, b) => a.map((q, k) => (q + b[k]) / 2), far = (a, b) => Math.min(a[1], b[1]) < TOP && Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]) > .1;
	let now = [];
	for (let k = 0; k < I.length; k += 3) now.push([V[I[k]], V[I[k + 1]], V[I[k + 2]]]);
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
	const moving = new THREE.BufferGeometry();
	for (const [name, list, size] of [['position', place, 3], ['normal', facing, 3], ['uv', uv, 2]]) moving.setAttribute(name, new THREE.BufferAttribute(new Float32Array(list), size));
	moving.setIndex(index);
	const pieces = rig.pieces.filter((_, k) => k !== n);
	return { rig: { ...rig, pieces }, moving, paint, sewn: sew(place, facing), hard: { place: Float32Array.from(place), facing: Float32Array.from(facing) } };
}
let him;
function actor(rig) {
	const s = take(rig), who = body(s.rig), cloth = new THREE.Mesh(s.moving, s.paint);
	cloth.frustumCulled = false;
	cloth.castShadow = cloth.receiveShadow = true;
	cloth.matrixAutoUpdate = false;
	scene.add(who.group, cloth);
	return { ...s, who, cloth, mask: makeMask() };
}

// The body (nothing below knows of the cloth) ------------------------------------------------------------------------
const clips = Object.fromEntries(build(await fetch('loco.json').then(r => r.json())).map(c => [c.id, prepare(c)]));
const brawl = { ...await fetch('briga_base.json').then(r => r.json()), ...CLIPS };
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
const sample = (id, f) => poseNew(clips[id], f).parts, ROOT = { p: new THREE.Vector3(), q: new THREE.Quaternion() };
const fighting = (id, f) => Object.fromEntries(Object.entries(blocks(jointsAt(brawl[id], f), ROOT)).map(([k, m]) => [NAME[k], m]));
const smooth = s => { const k = clamp(s, 0, 1); return k * k * (3 - 2 * k); };
const st = { mode: 'parado', wind: 1, toward: 2.2, slow: false, before: false, ours: false, view: 'canto', alone: false };
const me = { x: 0, y: 0, z: 0, yaw: 0, speed: 0, vy: 0, phase: 0, t: 0, fly: 0, airAt: -9, roll: 0, turn: 0, fight: 0, was: null, since: 9 };
const SPEED = { andar: 10, correr: 26, curvas: 22, voar: 52, pular: 10 };
function move(dt) {
	me.t += dt;
	const want = SPEED[st.mode] ?? 0, flying = st.mode === 'voar', was = me.yaw;
	if (st.mode === 'curvas') me.yaw += dt * 2.6 * Math.sin(me.t * 1.1);
	else if (flying) me.yaw += dt * .6 * Math.sin(me.t * .6);
	const rate = want > me.speed ? 38 : 60;
	me.speed += clamp(want - me.speed, -rate * dt, rate * dt);
	me.fly += (Number(flying) - me.fly) * (1 - Math.exp(-dt * 4));
	if (flying) {
		me.vy += ((7 + Math.sin(me.t * .7) * 1.6 - me.y) * 2 - me.vy) * (1 - Math.exp(-dt * 3));
		me.y += me.vy * dt;
	} else {
		if (st.mode === 'pular' && me.y <= 0 && me.t - me.airAt > 1.5) { me.vy = 46; me.airAt = me.t; }
		me.vy -= 98 * dt;
		me.y += me.vy * dt;
		if (me.y <= 0) { me.y = 0; me.vy = 0; }
	}
	me.x -= Math.sin(me.yaw) * me.speed * dt;
	me.z -= Math.cos(me.yaw) * me.speed * dt;
	me.roll += (clamp((me.yaw - was) / Math.max(dt, 1e-4), -3, 3) * me.speed * .0042 - me.roll) * (1 - Math.exp(-dt * 6));
}
// a row of clips, over and over: [clip, frames of it, frames to pass into it]
const SERIES = {
	lutar: [['guarda', 20, 10], ['masc_baixo', 18, 5], ['masc_sola', 18, 5], ['masc_giro', 22, 5], ['masc_machado', 66, 6]],
	apanhar: [['guarda', 46, 14], ['golpeado', 34, 3], ['guarda', 40, 12], ['golpe_forte', 48, 3]],
};
function series(list, f) {
	const all = list.reduce((a, b) => a + b[1], 0);
	f %= all;
	let k = 0;
	while (f >= list[k][1]) f -= list[k++][1];
	const [id, , fade] = list[k], before = list[(k + list.length - 1) % list.length], p = fighting(id, f);
	return f < fade ? blend(fighting(before[0], before[1] + f), p, smooth(f / fade)) : p;
}
const nod = new THREE.Matrix4(), hinge = new THREE.Matrix4(), unhinge = new THREE.Matrix4(), euler = new THREE.Euler();
function pose(dt) {
	const clock = me.t * FPS;
	let p;
	if (SERIES[st.mode]) { me.fight += dt * FPS; p = series(SERIES[st.mode], me.fight); } else {
		p = sample('parado', clock);
		const go = smooth(me.speed / 7), run = smooth((me.speed - 9) / 17), stride = 5.2 + 11 * clamp((me.speed - 6) / 20, 0, 1);
		me.phase = (me.phase + dt * Math.min(me.speed, 34) / stride) % 1;
		if (go > 0) p = blend(p, blend(sample('andar', ((me.phase + .5) % 1) * 50), sample('correr', me.phase * 38), run), go);
		const air = me.y > .05 ? clamp((me.t - me.airAt) * 6, 0, 1) : 0;
		if (me.fly < .02 && air > 0) p = blend(p, me.vy > -8 ? sample('pulo', Math.min((me.t - me.airAt) * FPS, 26)) : sample('queda', clock), air);
		if (me.fly > .02) p = blend(p, blend(sample('levitar', clock), sample('voar', clock), smooth(me.speed / 30)), me.fly);
	}
	// "Olhar": the head goes to one side, to the other, down and up, round the neck
	me.turn += (Number(st.mode === 'olhar') - me.turn) * (1 - Math.exp(-dt * 6));
	if (me.turn > .01) {
		const c = (me.t % 6.4) / 6.4, at = (a, b) => smooth((c - a) / .055) * (1 - smooth((c - b) / .055));
		const yaw = (at(.04, .2) - at(.2, .4)) * 62, tilt = (at(.72, .86) - at(.5, .68) * .85) * 30;
		nod.makeRotationFromEuler(euler.set(tilt * D * me.turn, yaw * D * me.turn, 0, 'YXZ'));
		hinge.makeTranslation(0, -.5, 0); unhinge.makeTranslation(0, .5, 0);
		p = { ...p, Head: p.Head.clone().multiply(hinge).multiply(nod).multiply(unhinge) };
	}
	if (me.was && me.since < .25) { me.since += dt; p = blend(me.was, p, smooth(me.since / .25)); } // from one button to the next
	me.shown = p;
	return p;
}

// Camera and light ---------------------------------------------------------------------------------------------------
const VIEWS = { canto: [Math.PI - .62, .04, 1], frente: [Math.PI, .02, 1], lado: [Math.PI / 2 + .12, .02, 1], longe: [Math.PI - .7, .1, 2.1] };
const ROOM = { voar: 1.3, lutar: 1.5, pular: 1.35, apanhar: 1.3 }; // arms and legs that fly about need more of it
const orb = { yaw: VIEWS.canto[0], off: VIEWS.canto[0], pitch: .04, zoom: 1, size: 1, at: new THREE.Vector3(0, 4.2, 0), spot: new THREE.Vector3() };
let free = false, fit = 6;
function look(dt, head) {
	const ease = 1 - Math.exp(-dt * 5), v = VIEWS[st.view];
	if (!free) { orb.off += (v[0] - orb.off) * ease; orb.pitch += (v[1] - (st.mode === 'voar' && st.view !== 'longe' ? .34 : 0) - orb.pitch) * ease; orb.zoom += (1 - orb.zoom) * ease; }
	orb.size += (v[2] * (st.view === 'longe' || st.alone ? 1 : ROOM[st.mode] ?? 1) - orb.size) * ease;
	const far = smooth((orb.size - 1.55) / .55), m = head.elements;
	orb.yaw = me.yaw + orb.off;
	// near him it goes with the head, but lags: what the head does must still be seen
	const soft = 1 - Math.exp(-dt * 7), y = me.y;
	orb.spot.set(m[12] - me.x, m[13] - y, m[14] - me.z).lerp(_p[0].set(0, 2.7, 0), far);
	if (orb.first === undefined) orb.at.copy(orb.spot), orb.first = 1;
	orb.at.lerp(orb.spot, soft);
	const c = Math.cos(orb.pitch), d = fit * orb.size * orb.zoom * (1 + me.fly * .25), tx = me.x + orb.at.x, ty = y + orb.at.y - .28 * (1 - far), tz = me.z + orb.at.z;
	camera.position.set(tx + Math.sin(orb.yaw) * c * d, Math.max(.3, ty + Math.sin(orb.pitch) * d), tz + Math.cos(orb.yaw) * c * d);
	camera.lookAt(tx, ty, tz);
	fill.target.position.set(tx, ty, tz);
	fill.position.copy(camera.position).add(_p[0].set(0, 3, 0));
	sun.target.position.set(tx, ty, tz);
	const s = orb.yaw + .75; // the light stays over his shoulder of the camera, so that every fold has a shade
	sun.position.set(tx + Math.sin(s) * 12, ty + 15, tz + Math.cos(s) * 12);
}

// One frame ----------------------------------------------------------------------------------------------------------
const WIND = [0, 10, 26], world = new THREE.Matrix4(), blow = [0, 0, 0], tilt = new THREE.Matrix4();
let ours;
let airClock = 0, cost = 0;
function step(dt) {
	move(dt);
	airClock += dt;
	const p = { ...pose(dt) };
	world.makeTranslation(me.x, me.y + 3, me.z).multiply(tilt.makeRotationY(me.yaw)).multiply(tilt.makeRotationZ(me.roll * (st.mode === 'voar' ? 1.6 : 1)));
	for (const k of PARTS) p[k] = p[k].clone().premultiply(world);
	him.who.set(p);
	const b = him.who.parts;
	wind(airClock, me.x, me.z, st.toward, WIND[st.wind], blow);
	const from = performance.now();
	him.mask.step(dt, b.Head.elements, b.Torso.elements, st.alone ? [] : [b.RightArm.elements, b.LeftArm.elements], blow);
	const place = him.moving.attributes.position, facing = him.moving.attributes.normal;
	if (st.before) {
		place.array.set(him.hard.place);
		facing.array.set(him.hard.facing);
		him.cloth.matrix.copy(b.Head);
	} else {
		him.sewn(him.mask.points, b.Head.elements, place.array, facing.array);
		him.cloth.matrix.identity();
	}
	ours.mesh.visible = st.ours && !st.before;
	him.cloth.visible = !ours.mesh.visible;
	if (st.ours) ours.pose(him.mask.points, b.Head.elements);
	him.cloth.matrixWorldNeedsUpdate = true;
	place.needsUpdate = facing.needsUpdate = true;
	cost += (performance.now() - from - cost) * .05;
	pave(me.x, me.z);
	look(dt, b.Head);
}

// Buttons ------------------------------------------------------------------------------------------------------------
const NOTES = {
	parado: 'A faixa e os olhos ficam firmes. Só o pano da boca para baixo mexe, com o vento.', olhar: 'A cabeça vira e a ponta chega depois, encostando no peito.', andar: 'O ar encosta o pano no rosto e a ponta balança.',
	correr: 'O pano cola no queixo e a barra rasgada tremula.', curvas: 'Na curva ele joga para o lado de fora.', voar: 'Deitado no ar, o pano estica para trás, rente ao pescoço.',
	pular: 'Sobe na queda e assenta no pouso. No alto da queda ele fica na frente do rosto, abaixo dos olhos.', lutar: 'O combo dele. Cada chute puxa o pano.', apanhar: 'O golpe joga a cabeça, o pano levanta e mostra a boca dele.',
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
	mark('#before', () => st.before);
	mark('#ours', () => st.ours);
	mark('#slow', () => st.slow);
	mark('#alone', () => st.alone);
	$('now').textContent = document.querySelector(`[data-mode=${st.mode}]`).textContent;
	$('note').textContent = st.before ? 'Como está no jogo hoje: dura, colada na cabeça.' : st.ours ? 'A mesma máscara, movida por 45 ossos: é assim que ela fica no jogo.' : NOTES[st.mode];
	him.who.group.visible = ground.visible = !st.alone;
}
document.addEventListener('click', e => {
	const b = e.target.closest('button');
	if (!b) return;
	const d = b.dataset;
	if (d.mode && d.mode !== st.mode) st.mode = d.mode, me.fight = 0, me.was = me.shown, me.since = 0;
	if (d.wind) st.wind = +d.wind;
	if (d.view) st.view = d.view, free = false;
	if (b.id === 'turn') st.toward += Math.PI / 4;
	if (b.id === 'before') st.before = !st.before, st.ours = false;
	if (b.id === 'ours') st.ours = !st.ours, st.before = false;
	if (b.id === 'slow') st.slow = !st.slow;
	if (b.id === 'alone') st.alone = !st.alone;
	refresh();
});
const aim = () => { $('arrow').style.transform = `rotate(${(orb.yaw - st.toward) / D + 180}deg)`; };

const cv = renderer.domElement, pts = new Map(), gap = () => { const [a, b] = [...pts.values()]; return Math.hypot(a[0] - b[0], a[1] - b[1]); };
const nearer = k => { if (!free) { free = true; refresh(); } orb.zoom = clamp(orb.zoom * k, .4, 3); };
cv.addEventListener('pointerdown', e => { pts.set(e.pointerId, [e.clientX, e.clientY]); cv.setPointerCapture(e.pointerId); });
cv.addEventListener('pointermove', e => {
	const p = pts.get(e.pointerId);
	if (!p) return;
	const was = pts.size === 2 ? gap() : 0;
	pts.set(e.pointerId, [e.clientX, e.clientY]);
	if (pts.size === 2) return nearer(was / Math.max(gap(), 1));
	if (!free) { free = true; refresh(); }
	orb.off -= (e.clientX - p[0]) * .007;
	orb.pitch = clamp(orb.pitch + (e.clientY - p[1]) * .006, -.5, 1.3);
});
for (const n of ['pointerup', 'pointercancel']) cv.addEventListener(n, e => pts.delete(e.pointerId));
cv.addEventListener('wheel', e => { e.preventDefault(); nearer(1 + Math.sign(e.deltaY) * .09); }, { passive: false });

function size() {
	const w = innerWidth, h = innerHeight, bar = $('bar').getBoundingClientRect().top, narrow = w <= 760, top = narrow ? $('top').getBoundingClientRect().bottom : 0;
	renderer.setSize(w, h);
	camera.aspect = w / h;
	const tall = 2 * Math.tan(camera.fov * D / 2);
	fit = Math.max(3 * h / ((bar - top) * tall), 2.7 * h / (w * tall));
	camera.setViewOffset(w, h, 0, h / 2 - (top + bar) / 2, w, h);
	camera.updateProjectionMatrix();
}

const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
try {
	him = actor(await loadRig('elenco/Mascarado.glb'));
	ours = await gameMask('mascara_jogo.bin', him.paint);
	scene.add(ours.mesh);
	if (reduce) st.wind = 0;
	refresh();
	size();
	addEventListener('resize', size);
	document.fonts?.ready.then(size);
	let last = performance.now();
	renderer.setAnimationLoop(now => {
		if (window.__hold) return;
		const dt = Math.min((now - last) / 1000, .05);
		last = now;
		step(dt * (st.slow ? .25 : 1));
		aim();
		renderer.render(scene, camera);
	});
	window.__mask = { st, me, orb, him, step, refresh, cost: () => cost, draw: () => renderer.render(scene, camera) }; // for the checks
	$('load').remove();
} catch (e) {
	console.error(e);
	$('load').textContent = 'A cena não abriu. Atualize a página para tentar de novo.';
}

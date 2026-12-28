// The page of El Colorado's three new moves: the game's own bodies on a street, a timeline that can be dragged both ways,
// and the buttons. What happens is in colorado.js; what he holds and what flies is in colorado_props.js.
import * as THREE from './three.module.min.js';
import { loadRig, body } from './elenco.js';
import { CLIPS, FPS, NAME, PARTS, scenes } from './colorado.js';
import { effects, hornAt, inHands, newHammer, newHorn, overFloor } from './colorado_props.js';

const $ = id => document.getElementById(id), clamp = (x, a, b) => Math.min(b, Math.max(a, x)), D = Math.PI / 180, V = (x, y, z) => new THREE.Vector3(x, y, z);
const smooth = s => { const k = clamp(s, 0, 1); return k * k * (3 - 2 * k); };
const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
$('stage').append(renderer.domElement);
const scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(40, 1, .2, 420), SKY = 0xb3bcbe;
scene.background = new THREE.Color(SKY);
scene.fog = new THREE.Fog(SKY, 70, 260);
scene.add(new THREE.HemisphereLight(0xf2f5f4, 0x7c7f7a, 1.75));
const sun = new THREE.DirectionalLight(0xfff1dc, 2.9);
sun.castShadow = true;
sun.shadow.mapSize.set(2048, 2048);
sun.shadow.radius = 4;
sun.shadow.bias = -.0005;
sun.shadow.normalBias = .04;
Object.assign(sun.shadow.camera, { left: -26, right: 26, top: 26, bottom: -26, near: 1, far: 90 });
scene.add(sun, sun.target);

// The street: a road with its kerbs, a row of fronts on the left and at the end, an open square on the right -------------
{
	const list = [], add = (x0, x1, y0, y1, z0, z1, c) => list.push([(x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2, x1 - x0, y1 - y0, z1 - z0, c]);
	let seed = 5;
	const rnd = () => (seed = seed * 16807 % 2147483647) / 2147483647;
	const NEAR = 90, FAR = -170;
	for (let z = NEAR; z > FAR; z -= 10) for (let x = -14; x < 14; x += 7) add(x, x + 7, -.5, 0, z - 10, z, [0x5d6163, 0x5a5e60, 0x606466][Math.floor(rnd() * 3)]);
	for (let z = NEAR - 4; z > FAR; z -= 20) add(-.2, .2, 0, .025, z - 9, z, 0xb4b1a6);
	for (const s of [-1, 1]) {
		for (let z = NEAR; z > FAR; z -= 4) {
			add(s > 0 ? 14 : -14.6, s > 0 ? 14.6 : -14, -.5, .62, z - 3.94, z, 0xa6a49b);
			for (let k = 0; k < (s > 0 ? 9 : 2); k++) { const x = 14.6 + k * 4; add(s > 0 ? x : -x - 3.94, s > 0 ? x + 3.94 : -x, -.5, .6, z - 3.94, z, [0x8e908b, 0x92948f, 0x8a8c87][Math.floor(rnd() * 3)]); }
		}
		add(s > 0 ? 14.6 : -23, s > 0 ? 51 : -14.6, -.5, .57, FAR, NEAR, 0x6d706c);
	}
	const front = (along, at, side, wide, floors, wall) => { // side: which way it looks (+x or +z)
		const put = (a0, a1, y0, y1, d0, d1, c) => side === 'x' ? add(at + Math.min(d0, d1), at + Math.max(d0, d1), y0, y1, along + a0, along + a1, c) : add(along + a0, along + a1, y0, y1, at + Math.min(d0, d1), at + Math.max(d0, d1), c);
		const high = floors * 12 + 3, cols = Math.round(wide / 7.5), w = wide / cols, trim = 0x9d9a90, low = new THREE.Color(wall).multiplyScalar(.72).getHex();
		put(0, wide - .3, 0, high, 0, -26, wall);
		put(-.3, wide, high, high + 1.4, .7, -26, trim); put(0, wide - .3, high - 1.2, high - .8, .35, 0, trim);
		put(0, wide - .3, .6, 2, .3, 0, low); put(0, wide - .3, 11.4, 12.4, .55, 0, trim);
		for (let c = 0; c < cols; c++) {
			const a = c * w + 1.5, b = (c + 1) * w - 1.8, m = (a + b) / 2;
			for (let f = 1; f < floors; f++) {
				const y = f * 12 + 3.6;
				put(a, b, y, y + 5.8, .05, 0, rnd() < .18 ? 0x8b8a78 : 0x39444a);
				put(a - .35, b + .35, y - .55, y, .55, 0, trim); put(a - .35, b + .35, y + 5.8, y + 6.3, .35, 0, trim);
				put(m - .1, m + .1, y, y + 5.8, .2, 0, 0x6d6b64); put(a, b, y + 3.7, y + 3.9, .2, 0, 0x6d6b64);
			}
			if (c % 3 === 1) { put(m - 1.9, m + 1.9, .6, 9.6, .22, 0, 0x4a3b30); put(m - 1.5, m + 1.5, 5, 8.8, .3, 0, 0x5b4a3c); put(m - 1.5, m + 1.5, 1.4, 4.4, .3, 0, 0x5b4a3c); }
			else { put(a, b, 2.4, 9, .05, 0, 0x333d42); for (let q = 0; q < 6; q++) put(a - .4, b + .4, 9.9 - q * .3, 10.3 - q * .3, q * .5 + .5, q * .5, [0x6a4640, 0x4c5a50, 0x505a66][Math.floor((along + 900) / 30) % 3]); }
		}
	};
	const WALLS = [0x9a9288, 0x877a6e, 0x858c8c, 0x978776, 0x7d837d, 0xa29a90];
	for (let z = NEAR, i = 0; z > FAR; i++) { const w = [30, 37.5, 30, 45][i % 4]; z -= w; front(z, -23, 'x', w, 4 + Math.floor(rnd() * 5), WALLS[i % 6]); }
	for (let x = -30, i = 0; x < 120; i++) { const w = [37.5, 30, 45][i % 3]; front(x, -172, 'z', w, 5 + Math.floor(rnd() * 5), WALLS[(i + 2) % 6]); x += w; }
	for (let x = -40, i = 0; x < 120; i++) { const w = [30, 45, 37.5][i % 3]; const n = list.length; front(x, -92, 'z', w, 5 + Math.floor(rnd() * 4), WALLS[(i + 1) % 6]); for (const o of list.slice(n)) o[2] = -o[2]; x += w; }
	for (let z = NEAR, i = 0; z > FAR; i++) { const w = [37.5, 30, 45][i % 3]; z -= w; front(z, 118, 'x', w, 4 + Math.floor(rnd() * 5), WALLS[(i + 4) % 6]); }
	for (let z = 60; z > FAR; z -= 40) { // lamp posts
		const x = -15.8;
		add(x - .5, x + .5, .6, 2, z - .5, z + .5, 0x42474a); add(x - .22, x + .22, 2, 15.4, z - .22, z + .22, 0x4b5053);
		add(x - .2, x + 4.4, 15.2, 15.6, z - .2, z + .2, 0x4b5053); add(x + 2.4, x + 4.8, 14.9, 15.25, z - .5, z + .5, 0x35393b); add(x + 2.6, x + 4.6, 14.8, 14.92, z - .35, z + .35, 0xd9d3c0);
	}
	for (const [x, z] of [[-19, 26], [-19, -14], [-19, -54], [-19, -94], [21, -62], [21, -88], [21, -114], [21, -140], [60, -30], [64, 0], [58, -64]]) { add(x - 2.4, x + 2.4, .5, .72, z - 2.4, z + 2.4, 0x5a5046); add(x - .45, x + .45, .7, 7, z - .45, z + .45, 0x5c4b3d); for (let q = 0; q < 13; q++) { const a = q * 2.4, r = 1.1 + (q % 4) * .75, h = 7.4 + (q % 5) * 1.2, s = 1.5 + rnd() * 1.5; add(x + Math.cos(a) * r - s, x + Math.cos(a) * r + s, h - s * .7, h + s * .7, z + Math.sin(a) * r - s, z + Math.sin(a) * r + s, [0x56694a, 0x4d6043, 0x617353][q % 3]); } }
	const mesh = new THREE.InstancedMesh(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshStandardMaterial({ roughness: .95 }), list.length), m = new THREE.Matrix4(), q = new THREE.Quaternion(), c = new THREE.Color();
	list.forEach(([x, y, z, sx, sy, sz, hex], i) => { mesh.setMatrixAt(i, m.compose(V(x, y, z), q, V(sx, sy, sz))); mesh.setColorAt(i, c.set(hex)); });
	mesh.castShadow = mesh.receiveShadow = true;
	mesh.frustumCulled = false;
	scene.add(mesh);
}

// Who is there -----------------------------------------------------------------------------------------------------------
const st = { move: 'arremesso', other: { arremesso: false, salto: false, desvio: false }, f: 0, play: !reduce, speed: 1, view: 'cena', wait: 0 };
const OTHER = { arremesso: ['Alvo no ar', 'Alvo no chão'], salto: ['Vítima no chão', 'Vítima no ar'], desvio: ['Responde', 'Só desvia'] };
const SWITCH = { arremesso: v => !v, salto: v => v, desvio: v => !v };
let made, now, him, foe, hood, fx, hammer, horn, shown = -1;
const blocksOf = (p, out = {}) => { for (const k of PARTS) out[NAME[k]] = p[k]; return out; };

// the hood is one piece with the antennae: it shivers on the head when they feel something, as in the game
function hoodOf(actor, rig) {
	const n = rig.pieces.findIndex(p => p[2].startsWith('Item')), skinned = actor.group.children[n], bone = skinned.skeleton.bones[rig.joints.indexOf('Head')];
	const mesh = new THREE.Mesh(rig.pieces[n][0], rig.pieces[n][1]);
	skinned.visible = false;
	mesh.castShadow = mesh.receiveShadow = true; mesh.matrixAutoUpdate = false; mesh.frustumCulled = false;
	scene.add(mesh);
	const a = new THREE.Matrix4(), b = new THREE.Matrix4();
	return (t, want) => {
		a.makeRotationFromEuler(new THREE.Euler(Math.sin(t * 2.3) * .006 + Math.sin(t * 88) * .024 * want, 0, Math.sin(t * 1.7) * .007 + Math.sin(t * 97) * .028 * want));
		mesh.matrix.copy(actor.parts.Head).multiply(a).multiply(b.copy(actor.parts.Head).invert()).multiply(bone.matrixWorld);
		mesh.matrixWorldNeedsUpdate = true;
	};
}

// The hammer at a frame: in the hands, on its way, on its way back, or put away.
function hammerAt(f) {
	const h = now.hammer, tip = h.tip ?? 26, held = (g, two, t) => { const p = now.him.pose(g); return overFloor(inHands(p.RA, p.LA, two, 0, t), V(0, 0, -1)); };
	for (const [a, b] of h.show) if (f >= a && f < b) return held(f, !h.one, h.one ? tip + 26 * (1 - smooth((f - a) / 14)) * -.6 : tip);
	const w = h.fly;
	if (!w) return null;
	if (h.again && f >= h.again.from && f < h.again.to) return held(f, true, h.again.tip);
	if (f < w.go || f >= w.back) return null;
	w.start ??= held(w.go, false, tip); w.end ??= held(w.back, true, h.again.tip);
	const A = V().setFromMatrixPosition(w.start), C = V().setFromMatrixPosition(w.end), B = V(...w.chest).add(V(0, -.9, 1.1)), turn = (m, a) => new THREE.Matrix4().makeRotationX(a).multiply(new THREE.Matrix4().extractRotation(m)), TAU = Math.PI * 2;
	if (f < w.hit) { const s = (f - w.go) / (w.hit - w.go), p = A.clone().lerp(B, s); p.y += 4 * s * (1 - s) * 1.6; return turn(w.start, -TAU * 1.5 * s + s * .5).setPosition(p); }
	const s = (f - w.hit) / (w.back - w.hit), p = B.clone().lerp(C, s * (1.12 - .12 * s)); p.y += 4 * s * (1 - s) * (now.up ? 5.5 : 11);
	// from the way it hit to the way he catches it, turning back over itself
	const q0 = new THREE.Quaternion().setFromRotationMatrix(turn(w.start, -TAU * 1.5 + .5)), q1 = new THREE.Quaternion().setFromRotationMatrix(new THREE.Matrix4().extractRotation(w.end)), q = q0.slerp(q1, smooth(s));
	return new THREE.Matrix4().makeRotationX(TAU * 2 * (1 - (1 - s) ** 1.25)).multiply(new THREE.Matrix4().makeRotationFromQuaternion(q)).setPosition(p);
}
const middle = m => V(0, 1.4, 0).applyMatrix4(m);
function where(what, f) {
	if (Array.isArray(what)) return V(...what);
	const p = now.him.pose(f);
	if (what === 'hand') return V(0, -1, 0).applyMatrix4(p.RA);
	if (what === 'foot') return V(0, -.95, 0).applyMatrix4(p.RL);
	return V(0, 0, -1.6).applyMatrix4(hornAt(p.RA)); // the mouth of the horn
}

function put(f) {
	const a = now.him.pose(f), b = now.foe.pose(f), t = f / FPS;
	him.set(blocksOf(a)); foe.set(blocksOf(b));
	let want = 0;
	for (const [from, to, how] of now.buzz ?? []) want = Math.max(want, how * smooth((f - from) / 6) * smooth((to - f) / 10));
	if (now.horn) for (const q of now.horn.squeezes) want = Math.max(want, .6 * clamp(1 - (f - q) / 22, 0, 1) * (f >= q));
	hood(t, want);
	const m = hammerAt(f);
	hammer.visible = !!m;
	if (m) { hammer.matrix.copy(m); hammer.matrixWorldNeedsUpdate = true; }
	const h = now.horn, on = !!h && f >= h.from && f < h.to;
	let press = 0;
	if (on) for (const q of h.squeezes) { const e = (f - q) / FPS; if (e >= 0) press = e < .05 ? e / .05 : e < .24 ? 1 - (e - .05) / .19 : 0; }
	horn.set(on ? hornAt(a.RA) : hammer.matrix, press, on);
}
function air(f) {
	fx.begin(camera);
	now.fx.forEach(([at, kind, what, size], i) => { if (f >= at && f < at + 110) { now.spots[i] ??= where(what, at); fx.play(kind, now.spots[i], (f - at) / FPS, i * 17 + at, size ?? 1, V(0, now.up ? .55 : 0, -1).normalize()); } });
	const w = now.hammer.fly;
	if (w && f > w.go && f < w.back + 6) {
		const pts = [];
		for (let k = 0; k < 9; k++) {
			const g = f - k * .8, g2 = g - .8;
			if (g2 < w.go || g >= w.back || (f >= w.hit && g2 < w.hit)) continue;
			const p = middle(hammerAt(g)), q = middle(hammerAt(g2)), d = p.clone().sub(q), l = d.length(), o = d.transformDirection(camera.matrixWorldInverse);
			pts.push([p.add(q).multiplyScalar(.5), (1 - k / 9) * (f < w.hit ? 1 : .55), Math.atan2(o.y, o.x), l * 2.1]);
		}
		fx.streak(pts);
	}
	const z = now.frozen;
	if (z && f >= z.from && f < z.to) fx.hold(V(...z.at), (f - z.from) / FPS, z.kept.filter(k => k <= f).length, 1 - (f - z.from) / (z.to - z.from));
	fx.end();
}

// Camera -----------------------------------------------------------------------------------------------------------------
// yaw 0 = behind him, looking the way he looks (degrees, seen from above, to his left when it grows)
const orb = { yaw: 0, pitch: .15, dist: 14, at: V(0, 3, 0) };
let free = false, zoom = 1, turnBy = 0, tiltBy = 0, wide = 1;
function shot(f) { // where the camera of the view is at this frame
	const h = now.him.place(f), g = now.foe.place(f), y = Math.max(h.y, 0), gap = Math.hypot(g.x - h.x, g.z - h.z, Math.max(g.y, 0) - y);
	if (st.view === 'cena') {
		const k = now.camera;
		let i = 0;
		while (i < k.length - 2 && k[i + 1][0] <= f) i++;
		const a = k[i], b = k[i + 1], s = smooth((f - a[0]) / (b[0] - a[0])), v = a.map((q, n) => q + (b[n] - q) * s);
		return { yaw: -v[1] * D, pitch: v[2] * D, dist: v[3], at: V(v[4], v[5], v[6]) };
	}
	if (st.view === 'jogo') { // the player's: over the shoulder, turned to the target
		const to = Math.atan2(-(g.x - h.x), -(g.z - h.z)), near = gap < 7;
		return { yaw: near ? 0 : to * .5, pitch: 13 * D, dist: 13, at: V(h.x + 1.6, y + 5, h.z) };
	}
	const mid = V((h.x + g.x) / 2, (y + Math.max(g.y, 0)) / 2 + 3, (h.z + g.z) / 2);
	if (st.view === 'lado') return { yaw: Math.PI / 2, pitch: 5 * D, dist: Math.max(11, gap * 1.05 + 5), at: mid, span: true };
	if (st.view === 'frente') return { yaw: 152 * D, pitch: 7 * D, dist: 9.6, at: V(h.x, y + 3.2, h.z) };
	return { yaw: 62 * D, pitch: 6 * D, dist: 8.6, at: V(h.x, y + 3, h.z) };
}
let shake = 0;
function look(dt) {
	const s = shot(st.f), k = dt === 0 || st.jump ? 1 : 1 - Math.exp(-dt * (st.view === 'cena' ? 30 : 7));
	st.jump = false;
	const turn = ((s.yaw - orb.yaw + Math.PI) % (2 * Math.PI) + 2 * Math.PI) % (2 * Math.PI) - Math.PI;
	orb.yaw += turn * k; orb.pitch += (s.pitch - orb.pitch) * k; orb.dist += (s.dist * (s.span ? Math.max(1, wide * 1.12) : wide) - orb.dist) * k; orb.at.lerp(s.at, k);
	const yaw = orb.yaw + turnBy, pitch = clamp(orb.pitch + tiltBy, -.12, 1.45), d = orb.dist * zoom, c = Math.cos(pitch);
	camera.position.set(orb.at.x + Math.sin(yaw) * c * d, orb.at.y + Math.sin(pitch) * d, orb.at.z + Math.cos(yaw) * c * d);
	if (camera.position.y < .5) camera.position.y = .5;
	// the wall on the left is a wall for the camera too
	if (camera.position.x < -21) camera.position.x = -21;
	camera.lookAt(orb.at);
	shake = 0;
	if (!reduce) for (const [f, how] of now.shakes) { const e = (st.f - f) / FPS; if (e >= 0 && e < .5) shake += how * (1 - e / .5) ** 2; }
	if (shake) { const t = st.f / FPS; camera.position.x += Math.sin(t * 71) * shake; camera.position.y += Math.sin(t * 83 + 1) * shake; }
	sun.target.position.set(orb.at.x, 0, orb.at.z);
	sun.position.set(orb.at.x + 17, 34, orb.at.z + 15);
	camera.updateMatrixWorld();
}

// Buttons ----------------------------------------------------------------------------------------------------------------
function mark(sel, on) { for (const e of document.querySelectorAll(sel)) { e.classList.toggle('on', on(e)); e.setAttribute('aria-pressed', on(e)); } }
const time = s => s.toFixed(1).replace('.', ',');
function choose(move, other) {
	st.move = move;
	if (other !== undefined) st.other[move] = other;
	now = made[move](SWITCH[move](st.other[move]));
	now.spots = [];
	st.f = 0; st.wait = 0; st.jump = true; shown = -1;
	$('scrub').max = now.len;
	$('other').textContent = OTHER[move][+st.other[move]];
	$('other').setAttribute('aria-label', `Trocar: ${OTHER[move][+!st.other[move]]}`);
	$('parts').innerHTML = now.marks.map((m, i) => `<button data-part="${i}">${m[1]}</button>`).join('');
	mark('[data-move]', e => e.dataset.move === move);
}
function play(on) { st.play = on; $('play').textContent = on ? 'Pausar' : 'Tocar'; }
function view(v) { st.view = v; turnBy = tiltBy = 0; zoom = 1; free = false; st.jump = v === 'cena'; mark('[data-view]', e => e.dataset.view === v); }
function speed(v) { st.speed = v; mark('[data-speed]', e => +e.dataset.speed === v); }
document.addEventListener('click', e => {
	const b = e.target.closest('button');
	if (!b) return;
	const d = b.dataset;
	if (d.move) choose(d.move), play(true);
	if (b.id === 'other') choose(st.move, !st.other[st.move]), play(true);
	if (d.part) st.f = now.marks[d.part][0], st.jump = true, st.wait = 0;
	if (d.view) view(d.view);
	if (d.speed) speed(+d.speed);
	if (b.id === 'play') play(!st.play);
});
$('scrub').oninput = () => { st.f = +$('scrub').value; st.jump = true; play(false); };
addEventListener('keydown', e => {
	if (e.target !== document.body) return;
	if (e.code === 'Space') e.preventDefault(), play(!st.play);
	if (e.code === 'ArrowRight' || e.code === 'ArrowLeft') play(false), st.f = clamp(Math.round(st.f) + (e.code === 'ArrowRight' ? 1 : -1), 0, now.len), st.jump = true;
});
const cv = renderer.domElement, pts = new Map(), gap = () => { const [a, b] = [...pts.values()]; return Math.hypot(a[0] - b[0], a[1] - b[1]); };
cv.addEventListener('pointerdown', e => { pts.set(e.pointerId, [e.clientX, e.clientY]); cv.setPointerCapture(e.pointerId); });
cv.addEventListener('pointermove', e => {
	const p = pts.get(e.pointerId);
	if (!p) return;
	const was = pts.size === 2 ? gap() : 0;
	pts.set(e.pointerId, [e.clientX, e.clientY]);
	if (pts.size === 2) return void (zoom = clamp(zoom * was / Math.max(gap(), 1), .4, 3));
	turnBy -= (e.clientX - p[0]) * .007;
	tiltBy = clamp(tiltBy + (e.clientY - p[1]) * .006, -.8, 1.4);
});
for (const n of ['pointerup', 'pointercancel']) cv.addEventListener(n, e => pts.delete(e.pointerId));
cv.addEventListener('wheel', e => { e.preventDefault(); zoom = clamp(zoom * (1 + Math.sign(e.deltaY) * .09), .4, 3); }, { passive: false });

function words() {
	let i = now.marks.length - 1;
	while (i > 0 && now.marks[i][0] > st.f + .01) i--;
	if (i !== shown) {
		shown = i;
		$('now').textContent = now.marks[i][1];
		$('note').textContent = now.marks[i][2];
		mark('[data-part]', e => +e.dataset.part === i);
		const row = $('parts'), b = row.children[i];
		row.scrollTo({ left: b.offsetLeft - row.offsetLeft - row.clientWidth / 2 + b.offsetWidth / 2 });
	}
	$('scrub').value = st.f;
	$('clock').textContent = `${time(st.f / FPS)} / ${time(now.len / FPS)} s`;
}
function frame(dt) {
	if (st.play) {
		st.f += dt * FPS * st.speed;
		if (st.f >= now.len) st.f = 0, st.jump = true;
	}
	put(st.f); look(dt); air(st.f); words();
	renderer.render(scene, camera);
}
function size() {
	const w = innerWidth, h = innerHeight, narrow = w <= 760, bar = $('bar').getBoundingClientRect().top, top = narrow ? $('top').getBoundingClientRect().bottom : 0;
	renderer.setSize(w, h);
	// the free part of the window, beside the title and above the buttons, is where the action goes
	const left = narrow ? 0 : $('top').getBoundingClientRect().right, fw = w - left, fh = bar - top;
	camera.aspect = fw / fh;
	wide = Math.max(1.55, 1.75 / camera.aspect);
	camera.setViewOffset(fw, fh, -left, -top, w, h);
	camera.updateProjectionMatrix();
	st.jump = true;
}

try {
	const [clips, a, b] = await Promise.all([fetch('colorado_clips.json').then(r => r.json()), loadRig('elenco/El_Colorado.glb'), loadRig('elenco/Calvo.glb')]);
	made = scenes({ ...clips, ...CLIPS });
	him = body(a); foe = body(b);
	scene.add(him.group, foe.group);
	hood = hoodOf(him, a);
	hammer = newHammer(); horn = newHorn(); scene.add(hammer, ...horn.meshes);
	fx = await effects(scene);
	choose('arremesso'); view('cena'); speed(1); play(!reduce);
	size();
	addEventListener('resize', size);
	document.fonts?.ready.then(size);
	$('load').remove();
	let last = performance.now();
	const loop = t => { const dt = Math.min((t - last) / 1000, .1); last = t; if (!window.HOLD) frame(dt); requestAnimationFrame(loop); };
	requestAnimationFrame(loop);
	window.PAGE = { st, choose, view, frame, get now() { return now; }, turn(y, p, z) { turnBy = y; tiltBy = p; zoom = z; }, camera }; // for the checks
} catch (e) {
	console.error(e);
	$('load').textContent = 'A cena 3D não abriu neste aparelho.';
}

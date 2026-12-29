// The page of the fights: the game's own bodies on a street and over it, a timeline that can be dragged both ways, and the
// buttons. What happens is in briga.js, the blows in briga_clips.js.
import * as THREE from './three.module.min.js';
import { loadRig, body } from './elenco.js';
import { CLIPS as OLD, FPS, NAME, PARTS } from './colorado.js';
import { CLIPS } from './briga_clips.js';
import { effects } from './colorado_props.js';
import { street } from './rua.js';
// which fights: the page says (<body data-fights>), the variants' if it does not
const { LIST, scenes, EXTRA = {}, OLD: PAST, attach, MODES } = await import(document.body.dataset.fights ?? './briga.js');

const $ = id => document.getElementById(id), clamp = (x, a, b) => Math.min(b, Math.max(a, x)), D = Math.PI / 180, V = (x, y, z) => new THREE.Vector3(x, y, z);
const smooth = s => { const k = clamp(s, 0, 1); return k * k * (3 - 2 * k); };
const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
$('stage').append(renderer.domElement);
const scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(40, 1, .2, 520), SKY = 0xb3bcbe;
scene.background = new THREE.Color(SKY);
scene.fog = new THREE.Fog(SKY, 80, 300);
scene.add(new THREE.HemisphereLight(0xf2f5f4, 0x7c7f7a, 1.75));
const sun = new THREE.DirectionalLight(0xfff1dc, 2.9);
sun.castShadow = true;
sun.shadow.mapSize.set(2048, 2048);
sun.shadow.radius = 4;
sun.shadow.bias = -.0005;
sun.shadow.normalBias = .04;
Object.assign(sun.shadow.camera, { left: -30, right: 30, top: 30, bottom: -30, near: 1, far: 130 });
scene.add(sun, sun.target);
street(scene);
const more = attach?.(scene); // what a page draws besides the bodies

// What stays broken: a hole in a wall, a dent in the road ------------------------------------------------------------------
const rand = seed => { let s = seed * 48271 % 2147483647 || 1; for (let i = 0; i < 3; i++) s = s * 16807 % 2147483647; return (a = 0, b = 1) => a + (s = s * 16807 % 2147483647) / 2147483647 * (b - a); };
const broken = new THREE.InstancedMesh(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshStandardMaterial({ roughness: .96 }), 260);
broken.castShadow = broken.receiveShadow = true; broken.frustumCulled = false; broken.setColorAt(0, new THREE.Color()); scene.add(broken);
{
	const m = new THREE.Matrix4(), q = new THREE.Quaternion(), e = new THREE.Euler(), c = new THREE.Color();
	broken.draw = (props, f) => {
		let n = 0;
		const box = (p, s, r, hex) => { if (n >= 260) return; broken.setMatrixAt(n, m.compose(p, q.setFromEuler(e.set(...r)), s)); broken.setColorAt(n++, c.set(hex)); };
		for (const [at, kind, [x, y, z], size] of props) {
			if (f < at) continue;
			const r = rand(at + 7), k = smooth((f - at) / 3 + .3);
			if (kind === 'cratera') {
				for (let i = 0; i < 7; i++) { const a = i / 7 * 6.283 + r(-.3, .3), d = r(.2, .9) * size; box(V(x + Math.cos(a) * d, y + .015 + i * .002, z + Math.sin(a) * d), V(r(1.4, 2.6) * size, .03, r(1.2, 2.2) * size), [0, r(0, 3), 0], [0x3d3f40, 0x35373a, 0x444648][i % 3]); }
				for (let ring = 0; ring < 2; ring++) for (let i = 0; i < 11 + ring * 5; i++) { // plates of the road, up on their outer edge
					const a = i / (11 + ring * 5) * 6.283 + r(-.12, .12), d = (1.9 + ring * 1.25 + r(-.2, .3)) * size, w = r(.9, 1.5) * size * (1 - ring * .2), tip = r(.32, .62) * k * (1 - ring * .45);
					box(V(x + Math.cos(a) * d, y + .06 + Math.sin(tip) * w * .32, z + Math.sin(a) * d), V(w, .34 * size, r(.8, 1.3) * size), [0, -a, tip], [0x5d6163, 0x55595b, 0x64686a, 0x4a4d4f][Math.floor(r(0, 3.99))]);
				}
			} else { // a hole in the front of a building: the dark behind, bent rods, blocks round the edge
				for (const [dy, dz, h, w] of [[0, 0, 4.6, 3], [.2, .2, 3, 4.4], [-1.1, -.5, 2.2, 3.7], [1.2, -.3, 2, 2.9]]) box(V(x, y + dy * size, z + dz * size), V(.18, h * size * k, w * size * k), [r(-.1, .1), 0, 0], 0x25282a);
				for (let i = 0; i < 22; i++) { const a = i / 22 * 6.283 + r(-.12, .12), d = (2.25 + r(-.25, .35)) * size; box(V(x + r(.02, .2), y + Math.sin(a) * d * 1.05, z + Math.cos(a) * d), V(r(.4, .8), r(.5, 1.1) * size, r(.5, 1.1) * size), [r(-.5, .5), r(-.4, .4), r(-.3, .3)], [0x877a6e, 0x9a9288, 0x6f675e, 0xa89e8e][Math.floor(r(0, 3.99))]); }
				for (let i = 0; i < 5; i++) box(V(x + .3, y + (1.5 - i * .75) * size, z + r(-1.6, 1.6) * size), V(r(.5, 1), .09, .09), [r(-.4, .4), r(-.7, .7), r(-.6, .6)], 0x5a4236);
			}
		}
		broken.count = n; broken.visible = n > 0; broken.instanceMatrix.needsUpdate = true; broken.instanceColor.needsUpdate = true;
	};
}

// The blows' own kinds, with the dust, sparks and rubble the other page uses: no rings.
const kinds = ({ dust, sparks, flash, shine, chips, W, lerp, HAZE, cam }) => ({
	Golpe: (r, p, t, s, d) => {
		flash(r, p, t, 3.4 + 2.6 * s, .08 + .02 * s); shine(p, t, 3 + 2.4 * s, .12);
		sparks(r, p, t, Math.round(5 + 6 * s), .9 + .5 * s, 24 + 12 * s, .22 + .05 * s, d);
		dust(r, p, t, Math.round(3 + 3 * s), .5, 1.6 + 1.1 * s, 6 + 4 * s, .42, { alpha: .34 });
		// the air the blow pushes through him: pale streaks, one way
		for (let i = 0; i < 4 + 5 * s; i++) {
			const L = r(.16, .3), k = t / L, w = r(1.4, 3.2) * (.6 + .5 * s), v = r(34, 70) * (.6 + .4 * s), off = V(r(-1, 1), r(-1, 1), r(-1, 1)).multiplyScalar(.7 + .3 * s);
			if (k >= 1) continue;
			const at = V().copy(p).add(off).addScaledVector(d, v * (1 - Math.exp(-6 * t)) / 6 + .6), o = V().copy(d).transformDirection(cam().matrixWorldInverse);
			W.put(at, w * (.5 + k), .16 * (1 - k) + .05, Math.atan2(o.y, o.x), 0, HAZE, .55 * (1 - k));
		}
	},
	Parede: (r, p, t, s, d) => {
		flash(r, p, t, 7 * s, .09); dust(r, V().copy(p).addScaledVector(d, .8), t, Math.round(16 * s), 1.6, 4.6 * s, 20, 1.3, { alpha: .55 });
		for (let i = 0; i < 3; i++) chips(r, V().copy(p).addScaledVector(d, .8 + i * .4), t, Math.round(9 * s), .55, 17 * s, 1.75);
	},
});

// Who is there -----------------------------------------------------------------------------------------------------------
const st = { side: 'chao', move: '', f: 0, play: !reduce, speed: 1, view: 'cena', hold: 0 };
const made = {}, rigs = {};
let all, was, now, him, foe, fx, shown = -1, asked = 0;
const cast = name => (rigs[name] ??= loadRig(`elenco/${name}.glb`).then(r => { const b = body(r); b.group.visible = false; scene.add(b.group); return b; }));
const blocksOf = p => { const out = {}; for (const k of PARTS) out[NAME[k]] = p[k]; return out; };
const chest = (w, f) => { const p = w.place(f); return V(p.x, p.y + 3, p.z); };

function put(f) {
	him.set(blocksOf(now.him.pose(f))); foe.set(blocksOf(now.foe.pose(f)));
	broken.draw(now.props.filter(p => !now.cuts.some(c => p[0] < c && f >= c)), f);
}
function air(f) {
	fx.begin(camera);
	now.fx.forEach(([at, kind, what, size, d], i) => { if (f >= at && f < at + 108 && !now.cuts.some(c => at < c && f >= c)) fx.play(kind, V(...what), (f - at) / FPS, i * 17 + at, size ?? 1, d ? V(...d).normalize() : V(0, 0, -1)); });
	for (const [from, to] of now.trails) if (f > from && f < to + 8) { // the air closes behind whoever is thrown
		const pts = [];
		for (let k = 0; k < 11; k++) {
			const g = f - k * .9, h = g - .9;
			if (h < from || g > to) continue;
			const p = chest(now.foe, g), q = chest(now.foe, h), d = p.clone().sub(q), l = d.length(), o = d.transformDirection(camera.matrixWorldInverse);
			for (const s of [-.7, .5]) pts.push([p.clone().add(q).multiplyScalar(.5).add(V(0, s, s * .4)), 1 - k / 11, Math.atan2(o.y, o.x), l * 2.2]);
		}
		fx.streak(pts);
	}
	fx.end();
}

// Camera -----------------------------------------------------------------------------------------------------------------
const orb = { yaw: 0, pitch: .1, dist: 14, at: V(0, 3, 0) };
let zoom = 1, turnBy = 0, tiltBy = 0, wide = 1;
const inCut = (f, g) => { let a = -1e9, b = 1e9; for (const c of now.cuts) { if (c <= f) a = c; else b = Math.min(b, c - .02); } return clamp(g, a, b); };
// k: whom it follows, 0 = the one who hits, 1 = the one who is hit, .5 = both
const both = (f, k) => { const h = now.him.place(f), g = now.foe.place(f), y = Math.max(h.y, 0), w = Math.max(g.y, 0), at = (a, b) => a + (b - a) * k; return [at(h.x, g.x), at(y, w), at(h.z, g.z), Math.hypot(h.x - g.x, (y - w) * 1.5, h.z - g.z) * (1 - Math.abs(k - .5) * 1.8)]; };
function shot(f) {
	if (st.view === 'cena') {
		const c = now.camera;
		let i = 0;
		while (i < c.length - 2 && c[i + 1][0] <= f) i++;
		const a = c[i], b = c[i + 1], e = smooth((f - a[0]) / (b[0] - a[0])), v = [0, 1, 2, 3, 4].map(n => (a[n] ?? .5) + ((b[n] ?? .5) - (a[n] ?? .5)) * e);
		const m = [0, 0, 0, 0]; let sum = 0;
		for (let k = -4; k <= 4; k++) { const w = 5 - Math.abs(k), q = both(inCut(f, f + k * 4), v[4]); sum += w; q.forEach((o, n) => (m[n] += o * w)); }
		const [x, y, z, gap] = m.map(o => o / sum);
		return { yaw: v[1] * D, pitch: v[2] * D, dist: (7.4 + Math.max(0, gap - 3) * .74) * v[3], at: V(x, y + 3, z) };
	}
	const h = now.him.place(f), g = now.foe.place(f);
	if (st.view === 'jogo') { const side = h.yaw * D; return { yaw: side, pitch: (h.y > 3 ? 8 : 13) * D, dist: 12, at: V(h.x + Math.cos(side) * 1.6, Math.max(h.y, 0) + 5, h.z - Math.sin(side) * 1.6), fixed: true }; }
	// close: on the pair while they trade blows, and with the one who is thrown when they part
	const [, , , gap] = both(f, .5), k = .4 + .6 * smooth((gap - 5) / 7), hy = Math.max(h.y, 0), gy = Math.max(g.y, 0);
	return { yaw: h.yaw * D + 62 * D, pitch: 6 * D, dist: 6.4 + 3.2 * smooth((gap - 5) / 7), at: V(h.x + (g.x - h.x) * k, hy + (gy - hy) * k + 3, h.z + (g.z - h.z) * k) };
}
function look(dt) {
	const s = shot(st.f), k = dt === 0 || st.jump ? 1 : 1 - Math.exp(-dt * (st.view === 'cena' ? 30 : 8));
	st.jump = false;
	const turn = ((s.yaw - orb.yaw + Math.PI) % (2 * Math.PI) + 2 * Math.PI) % (2 * Math.PI) - Math.PI;
	orb.yaw += turn * k; orb.pitch += (s.pitch - orb.pitch) * k; orb.dist += (s.dist * wide - orb.dist) * k; orb.at.lerp(s.at, k);
	const yaw = orb.yaw + turnBy, pitch = clamp(orb.pitch + tiltBy, -.5, 1.45), d = orb.dist * zoom, c = Math.cos(pitch);
	camera.position.set(orb.at.x + Math.sin(yaw) * c * d, Math.max(.6, orb.at.y + Math.sin(pitch) * d), orb.at.z + Math.cos(yaw) * c * d);
	if (camera.position.x < -21.4) camera.position.x = -21.4; // the wall is a wall for the camera too
	camera.lookAt(orb.at);
	let shake = 0;
	if (!reduce) for (const [f, how] of now.shakes) { const e = (st.f - f) / FPS; if (e >= 0 && e < .5) shake += how * (1 - e / .5) ** 2; }
	if (shake) { const t = st.f / FPS, k = Math.max(1, orb.dist / 16); camera.position.x += Math.sin(t * 71) * shake * k; camera.position.y += Math.sin(t * 83 + 1) * shake * k; }
	sun.target.position.copy(orb.at); sun.position.set(orb.at.x + 25, orb.at.y + 50, orb.at.z + 22);
	camera.updateMatrixWorld();
}

// Buttons ----------------------------------------------------------------------------------------------------------------
function mark(sel, on) { for (const e of document.querySelectorAll(sel)) { e.classList.toggle('on', on(e)); e.setAttribute('aria-pressed', on(e)); } }
const time = s => s.toFixed(1).replace('.', ',');
async function choose(id) {
	const o = LIST.find(q => q.id === id), ask = ++asked;
	st.side = o.side; st.move = id;
	$('moves').innerHTML = LIST.filter(q => q.side === o.side).map(q => `<button data-move="${q.id}">${q.name}</button>`).join('');
	mark('[data-move]', e => e.dataset.move === id); { const row = $('row'), b = row.querySelector(`[data-move="${id}"]`); row.scrollTo({ left: b.offsetLeft - row.offsetLeft - row.clientWidth / 2 + b.offsetWidth / 2 }); } mark('[data-side]', e => e.dataset.side === o.side);
	const [a, b] = await Promise.all(o.cast.map(cast));
	if (ask !== asked) return;
	if (him) him.group.visible = foe.group.visible = false;
	him = a; foe = b; him.group.visible = foe.group.visible = true;
	const old = st.old && o.old;
	now = made[id + (old ? ' old' : '')] ??= scenes(old ? was : all)[id]();
	if ($('ver')) $('ver').hidden = !o.old;
	st.f = 0; st.hold = 0; st.jump = true; shown = -1;
	$('scrub').max = now.len;
	$('title').textContent = o.title;
	$('parts').innerHTML = now.marks.map((m, i) => `<button data-part="${i}">${m[1]}</button>`).join('');
	size();
}
function play(on) { st.play = on; $('play').textContent = on ? 'Pausar' : 'Tocar'; }
function view(v) { st.view = v; turnBy = tiltBy = 0; zoom = 1; st.jump = v === 'cena'; mark('[data-view]', e => e.dataset.view === v); }
function speed(v) { st.speed = v; mark('[data-speed]', e => +e.dataset.speed === v); }
document.addEventListener('click', e => {
	const b = e.target.closest('button');
	if (!b || !now) return;
	const d = b.dataset;
	if (d.side) choose(LIST.find(q => q.side === d.side).id), play(true);
	if (d.move) choose(d.move), play(true);
	if (d.part) st.f = now.marks[d.part][0], st.jump = true, st.hold = 0;
	if (d.view) view(d.view);
	if (d.speed) speed(+d.speed);
	if (d.ver) { const f = st.f; st.old = d.ver === 'antes'; mark('[data-ver]', e => (e.dataset.ver === 'antes') === st.old); choose(st.move).then(() => { st.f = Math.min(f, now.len); }); }
	if (b.id === 'play') play(!st.play);
});
$('scrub').oninput = () => { st.f = +$('scrub').value; st.jump = true; play(false); };
addEventListener('keydown', e => {
	if (e.target !== document.body || !now) return;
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
	if (!now) return;
	if (st.play) {
		if (st.hold > 0) st.hold -= dt * st.speed; // the blow bites: everything stops for an instant, as in the game
		else {
			const was = st.f;
			st.f += dt * FPS * st.speed;
			const bite = now.stops.find(([f]) => f > was && f <= st.f);
			if (bite) st.f = bite[0], st.hold = bite[1];
			if (now.cuts.some(c => was < c && st.f >= c)) st.jump = true;
			if (st.f >= now.len) st.f = 0, st.jump = true;
		}
	}
	put(st.f); look(dt); air(st.f); more?.(now, st.f, him, foe, camera); words();
	renderer.render(scene, camera);
}
function size() {
	const w = innerWidth, h = innerHeight, narrow = w <= 760, bar = $('bar').getBoundingClientRect().top, top = narrow ? $('top').getBoundingClientRect().bottom : 0;
	renderer.setSize(w, h);
	const left = narrow ? 0 : $('top').getBoundingClientRect().right, fw = w - left, fh = bar - top;
	camera.aspect = fw / fh;
	wide = Math.max(1.5, 1.75 / camera.aspect);
	camera.setViewOffset(fw, fh, -left, -top, w, h);
	camera.updateProjectionMatrix();
	st.jump = true;
}

try {
	all = { ...await fetch('briga_base.json').then(r => r.json()), ...OLD, ...CLIPS, ...EXTRA };
	if (PAST) { was = { ...all }; for (const k in PAST) was[k] = PAST[k] ?? all.guarda; mark('[data-ver]', e => e.dataset.ver === 'agora'); } // how it was before, one button away
	fx = await effects(scene, kinds);
	view('cena'); speed(1); play(!reduce);
	await choose(LIST[0].id);
	addEventListener('resize', size);
	document.fonts?.ready.then(size);
	$('load').remove();
	let last = performance.now();
	const loop = t => { const dt = Math.min((t - last) / 1000, .1); last = t; if (!window.HOLD) frame(dt); requestAnimationFrame(loop); };
	requestAnimationFrame(loop);
	window.PAGE = { st, choose, view, frame, get now() { return now; }, turn(y, p, z) { turnBy = y; tiltBy = p; zoom = z; }, camera, renderer, kinds, size, all, fx, foe: () => foe }; // for the checks
	for (const o of LIST) for (const n of o.cast) await cast(n); // the others while the first one plays
} catch (e) {
	console.error(e);
	$('load') && ($('load').textContent = 'A cena 3D não abriu neste aparelho.');
}

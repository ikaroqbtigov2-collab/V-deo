// The page "Animações refeitas": Unbreakable, Web-Man and Sinister, clip by clip, with somebody to hit, and how it was before.
import * as THREE from './three.module.min.js';
import { street } from './rua.js';
import { loadRig, body } from './elenco.js';
import { CLIPS as BASE, NAME } from './colorado.js';
import { CLIPS as FIGHT } from './briga_clips.js';
import { CAST, build } from './reanimacao_lista.js';
import { CLIPS as U } from './unbreakable_clips.js';
import { CLIPS as U1 } from './unbreakable_m1.js';
import { CLIPS as W } from './webman_clips.js';
import { CLIPS as S } from './sinister_clips.js';
import { CLIPS as u } from './antes/unbreakable_clips.js';
import { CLIPS as w } from './antes/webman_clips.js';
import { CLIPS as s } from './antes/sinister_clips.js';
import { makeCape, gameCape, wind } from './capa_jogo.js';
import { NET } from './sinister_net.js';

const $ = id => document.getElementById(id), clamp = (x, a, b) => Math.min(b, Math.max(a, x)), D = Math.PI / 180, SKY = 0xb3bcbe;
const base = await fetch('briga_base.json').then(r => r.json()), shared = { ...base, ...BASE, ...FIGHT };
const TABLE = { agora: { ...shared, ...U1, ...U, ...W, ...S }, antes: { ...shared, ...u, ...w, ...s } };

const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
renderer.setPixelRatio(Math.min(devicePixelRatio, 2)); renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFSoftShadowMap; renderer.setScissorTest(true);
$('stage').append(renderer.domElement);
const scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(34, 1, .2, 520);
scene.background = new THREE.Color(SKY); scene.fog = new THREE.Fog(SKY, 80, 300); scene.add(new THREE.HemisphereLight(0xf2f5f4, 0x7c7f7a, 1.75));
const sun = new THREE.DirectionalLight(0xfff1dc, 2.9); sun.castShadow = true; sun.shadow.mapSize.set(2048, 2048); sun.shadow.radius = 4; sun.shadow.bias = -.0005; sun.shadow.normalBias = .04;
Object.assign(sun.shadow.camera, { left: -16, right: 16, top: 16, bottom: -16, near: 1, far: 130 }); scene.add(sun, sun.target); street(scene);
const wall = new THREE.Mesh(new THREE.BoxGeometry(12, 9, 1.2), new THREE.MeshStandardMaterial({ color: 0x8b8379, roughness: .95 })); wall.castShadow = wall.receiveShadow = true; scene.add(wall);
const threads = [0, 1].map(() => { const m = new THREE.Mesh(new THREE.CylinderGeometry(.045, .045, 1, 6).rotateX(Math.PI / 2).translate(0, 0, .5), new THREE.MeshStandardMaterial({ color: 0xeef0ee, roughness: .6 })); m.castShadow = true; m.frustumCulled = false; scene.add(m); return m; });

// The bodies: each one is read when it is first asked for
const rigs = {}, get = name => rigs[name] ??= loadRig(`elenco/${name}.glb`).then(async rig => {
	const cape = rig.pieces.find(p => p[2].includes('Cape')); rig.pieces = rig.pieces.filter(p => p !== cape);
	const b = body(rig); b.group.visible = false; scene.add(b.group);
	if (cape) { cape[1].side = THREE.DoubleSide; b.cape = await gameCape('sinister_capa.bin', cape[1], NET); b.group.add(b.cape.mesh); b.nets = { agora: { sim: makeCape(NET), f: -1e9 }, antes: { sim: makeCape(NET), f: -1e9 } }; }
	return b;
});

const st = { who: 'unbreakable', id: 'combo', ver: 'agora', view: 'canto', speed: 1, play: !matchMedia('(prefers-reduced-motion: reduce)').matches, tour: false };
let scenes = {}, him = null, foe = null, now = 0, hold = 0, ready = false, turnBy = 0, tiltBy = 0, zoom = 1;
const VIEWS = { canto: [122, 9], jogo: [16, 17], frente: [172, 5], lado: [90, 5] };
const flat = who => CAST[who].groups.flatMap(g => g[1]), entry = () => flat(st.who).find(e => e[0] === st.id);
const named = m => Object.fromEntries(Object.entries(m).map(([k, v]) => [NAME[k], v]));

async function pick(who, id) {
	st.who = who; st.id = flat(who).some(e => e[0] === id) ? id : 'combo'; ready = false; panel();
	const c = CAST[who], [a, b] = await Promise.all([get(c.rig), get(c.foe)]);
	if (st.who !== who) return;
	if (him && him !== a) him.group.visible = false; if (foe && foe !== b) foe.group.visible = false;
	him = a; foe = b; scenes = Object.fromEntries(['agora', 'antes'].map(v => [v, build(TABLE[v], c, entry())]));
	for (const n of Object.values(him.nets ?? {})) n.f = -1e9;
	now = 0; hold = 0; ready = true; $('load').hidden = true; $('scrub').max = scenes.agora.len; panel();
}

// The cape is worked out, step by step, from where it was: a jump in time starts it again a little earlier
const LIMBS = [['Torso', [1, 1, .5]], ['RightArm', [.5, 1, .5]], ['LeftArm', [.5, 1, .5]], ['RightLeg', [.5, 1, .5]], ['LeftLeg', [.5, 1, .5]]];
function cloth(v, scn, f) {
	const net = him.nets[v], step = (g, dt) => { him.set(named(scn.him.pose(g))); const t = him.parts.Torso.elements; net.sim.step(dt, t, LIMBS.map(([n, h]) => [him.parts[n].elements, h]), wind(g / 60, t[12], t[14], 2.6, 5), .05); };
	if (f < net.f || f - net.f > 8) { net.sim.reset((him.set(named(scn.him.pose(Math.max(f - 30, -30)))), him.parts.Torso.elements)); for (let g = Math.max(f - 30, -30); g < f; g++) step(g, 1 / 60); step(f, 1 / 60); }
	else if (f > net.f) for (let g = Math.min(net.f + 1, f), was = net.f; ; g = Math.min(g + 1, f)) { step(g, (g - was) / 60); was = g; if (g >= f) break; }
	net.f = f; him.cape.pose(net.sim.points, him.parts.Torso.elements);
}

const eye = new THREE.Vector3(), aim = new THREE.Vector3(), a = new THREE.Vector3(), b = new THREE.Vector3();
function draw(v, [x, y, W, H], [fx, fy, FW, FH]) { // a rectangle of the screen, and the part of it that nothing covers
	const scn = scenes[v], f = now, side = scn.foe.place(f), me = scn.him.place(f);
	him.group.visible = true; him.set(named(scn.him.pose(f))); if (him.cape) cloth(v, scn, f); him.set(named(scn.him.pose(f)));
	foe.group.visible = side.y > -50; foe.set(named(scn.foe.pose(f)));
	wall.visible = scn.wall !== undefined; wall.position.set(-4.4, 4.5, (scn.wall ?? 0) - .6);
	threads.forEach((m, i) => {
		const l = scn.lines.filter(l => f >= l[0] && f <= l[1])[i]; m.visible = !!l && (l[4] === null || l[4] === undefined || ((f - l[4]) % 20 + 20) % 20 < 9); if (!m.visible) return;
		a.set(0, -1, -.3).applyMatrix4(him.parts[l[2] === 'R' ? 'RightArm' : 'LeftArm']); l[3] ? b.set(...l[3]) : b.set(0, .2, 0).applyMatrix4(foe.parts.Torso); b.sub(a);
		const d = b.length(), k = clamp((f - l[0]) / 5, .05, 1); m.position.copy(a); m.lookAt(b.add(a)); m.scale.set(1, 1, d * k);
	});
	const gone = Math.hypot(side.z - me.z, side.y - me.y), near = side.y > -50 ? clamp(1 - (gone - 9) / 9, 0, 1) : 0, wide = 7.6 + near * Math.max(1.8, gone - 2);
	aim.set(me.x * .8, me.y + 3.1 + .4 * (1 - near), me.z + clamp((side.z - me.z) / 2, -4.2, 2) * near);
	const [yaw, tilt] = VIEWS[st.view], q = (yaw + turnBy) * D, p = clamp(tilt + tiltBy, -8, 80) * D, t = Math.tan(camera.fov / 2 * D), far = Math.max(8.6 / FH, wide / FW) * H / (2 * t) * zoom;
	camera.position.copy(eye.set(Math.sin(q) * Math.cos(p), Math.sin(p), Math.cos(q) * Math.cos(p)).multiplyScalar(far).add(aim)); camera.position.y = Math.max(camera.position.y, .5); camera.lookAt(aim);
	camera.aspect = W / H; camera.setViewOffset(W, H, W / 2 - (fx + FW / 2 - x), H / 2 - (fy + FH / 2 - y), W, H); camera.updateProjectionMatrix();
	sun.position.set(aim.x + 26, aim.y + 60, aim.z - 34 * (st.view === 'jogo' ? -1 : 1)); sun.target.position.copy(aim);
	const all = innerHeight; renderer.setViewport(x, all - y - H, W, H); renderer.setScissor(x, all - y - H, W, H); renderer.render(scene, camera);
}
function frame() {
	const W = innerWidth, H = innerHeight, top = $('top').getBoundingClientRect(), bar = $('bar').getBoundingClientRect(), low = bar.top - 8, beside = W > 900 || W > H * 1.25;
	const from = beside ? 16 : top.bottom + 6, left = H < 520 ? W * .2 : 0;
	if (st.ver !== 'lado') draw(st.ver, [0, 0, W, H], [left, from, W - left, low - from]);
	else if (W > H * .9) { const m = Math.round(W / 2), f = beside ? 56 : from; draw('antes', [0, 0, m, H], [0, f, m, low - f]); draw('agora', [m, 0, W - m, H], [m, f, W - m, low - f]); }
	else { const m = Math.round((from + low) / 2); draw('antes', [0, 0, W, m], [0, from, W, m - from]); draw('agora', [0, m, W, H - m], [0, m + 4, W, low - m - 4]); }
	const two = st.ver === 'lado', row = W > H * .9;
	for (const [n, i] of [['tagA', 0], ['tagB', 1]]) { const e = $(n).style, m = Math.round((from + low) / 2); $(n).hidden = !two; if (row) { e.left = i ? `${W / 2 + 12}px` : 'auto'; e.right = i ? 'auto' : `${W / 2 + 12}px`; e.top = `${low - 44}px`; } else { e.left = 'auto'; e.right = '12px'; e.top = `${i ? m + 8 : from + 4}px`; } }
}

// The panel -------------------------------------------------------------------------------------------------------------
$('who').innerHTML = Object.entries(CAST).map(([k, c]) => `<button data-who="${k}">${c.name}</button>`).join('');
function panel() {
	const list = $('clip'), c = CAST[st.who];
	if (list.dataset.who !== st.who) { list.dataset.who = st.who; list.innerHTML = c.groups.map(([g, l]) => `<optgroup label="${g}">${l.map(e => `<option value="${e[0]}">${e[1]}</option>`).join('')}</optgroup>`).join(''); }
	list.value = st.id; const g = c.groups.find(g => g[1].some(e => e[0] === st.id)); $('group').textContent = g[0]; $('now').textContent = entry()[1];
	const l = flat(st.who); $('count').textContent = `${l.findIndex(e => e[0] === st.id) + 1} de ${l.length}`;
	for (const [k, key] of [['who', 'who'], ['ver', 'ver'], ['view', 'view'], ['speed', 'speed']]) document.querySelectorAll(`[data-${k}]:not(select)`).forEach(e => { const on = e.dataset[k] === String(st[key]); e.classList.toggle('on', on); e.setAttribute('aria-pressed', on); });
	$('play').textContent = st.play ? 'Pausar' : 'Tocar'; $('tour').classList.toggle('on', st.tour); $('tour').setAttribute('aria-pressed', st.tour);
}
const go = k => { const l = flat(st.who), i = l.findIndex(e => e[0] === st.id); pick(st.who, l[(i + k + l.length) % l.length][0]); };
document.addEventListener('click', e => {
	const t = e.target.closest('button'); if (!t) return; const d = t.dataset;
	if (d.who) pick(d.who, 'combo'); else if (d.ver) st.ver = d.ver; else if (d.view) { st.view = d.view; turnBy = tiltBy = 0; } else if (d.speed) st.speed = +d.speed;
	else if (t.id === 'play') st.play = !st.play; else if (t.id === 'prev') go(-1); else if (t.id === 'next') go(1); else if (t.id === 'tour') { st.tour = !st.tour; if (st.tour) st.play = true; }
	panel();
});
$('clip').addEventListener('change', e => pick(st.who, e.target.value));
$('scrub').addEventListener('input', e => { now = +e.target.value; st.play = false; panel(); });
addEventListener('keydown', e => { if (e.target.matches('input,select')) return; if (e.key === ' ') { if (e.target.matches('button')) return; e.preventDefault(); st.play = !st.play; panel(); } if (e.key === 'ArrowRight') go(1); if (e.key === 'ArrowLeft') go(-1); });
const cv = renderer.domElement, pts = new Map(), gap = () => { const [p, q] = [...pts.values()]; return Math.hypot(p[0] - q[0], p[1] - q[1]); };
cv.addEventListener('pointerdown', e => { cv.setPointerCapture(e.pointerId); pts.set(e.pointerId, [e.clientX, e.clientY]); });
cv.addEventListener('pointermove', e => { const p = pts.get(e.pointerId); if (!p) return; const g = pts.size > 1 ? gap() : 0; if (pts.size === 1) { turnBy -= (e.clientX - p[0]) * .4; tiltBy += (e.clientY - p[1]) * .3; tiltBy = clamp(tiltBy, -30, 70); } pts.set(e.pointerId, [e.clientX, e.clientY]); if (g) zoom = clamp(zoom * g / gap(), .5, 2.5); });
for (const n of ['pointerup', 'pointercancel']) cv.addEventListener(n, e => pts.delete(e.pointerId));
cv.addEventListener('wheel', e => { e.preventDefault(); zoom = clamp(zoom * Math.exp(e.deltaY * .001), .5, 2.5); }, { passive: false });

const fit = () => renderer.setSize(innerWidth, innerHeight); addEventListener('resize', fit); fit();
let last = performance.now();
function loop(t) {
	const dt = Math.min((t - last) / 1000, .05); last = t; requestAnimationFrame(loop);
	if (!ready) return;
	const c = scenes[st.ver === 'antes' ? 'antes' : 'agora'];
	if (st.play && !pts.size) {
		if (hold > 0) hold -= dt * st.speed;
		else { const was = now; now += dt * 60 * st.speed; for (const [f, h] of c.stops) if (was < f && now >= f) { now = f; hold = h; } }
		if (now >= c.len) { if (st.tour) return go(1); now = 0; }
	}
	$('scrub').value = now; $('clock').textContent = `${(now / 60).toFixed(2).replace('.', ',')} s`; frame();
}
window.PAGE = { st, pick, frame, panel, CAST, at(f) { now = f; st.play = false; frame(); }, get len() { return scenes.agora.len; }, get ready() { return ready; }, get scenes() { return scenes; }, him: (v, f) => (him.set(named(scenes[v].him.pose(f))), ['Torso', 'Head', 'RightArm', 'LeftArm', 'RightLeg', 'LeftLeg'].map(n => [...him.parts[n].elements])), view(q, p, z = 1) { turnBy = q; tiltBy = p; zoom = z; } }; // for the checks
pick(st.who, st.id); requestAnimationFrame(loop);

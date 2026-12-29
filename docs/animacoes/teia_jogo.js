// The swing in the player's hands: the same bodies and clips as the scenes, moved by teia.js. Keyboard and mouse, or touch.
import * as THREE from './three.module.min.js';
import { loadRig, body } from './elenco.js';
import { NAME, PARTS, jointsAt, blocks, mix, ease } from './colorado.js';
import { effects } from './colorado_props.js';
import { webs } from './teia_desenho.js';
import { city, PITCH } from './teia_cidade.js';
import * as W from './teia.js';

const $ = id => document.getElementById(id), clamp = (x, a, b) => Math.min(b, Math.max(a, x)), V = (x = 0, y = 0, z = 0) => new THREE.Vector3(x, y, z), D = Math.PI / 180, DT = 1 / 120;
const touch = matchMedia('(pointer: coarse)').matches, reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
document.body.classList.toggle('touch', touch);
const FOE = 'Mascarado', BLOWS = [['web_preso_soco', 7], ['web_preso_soco', 7], ['web_preso_lado', 12], ['web_preso_puxa', 14], ['web_preso_mortal', 18]], GROUND = ['web_jab', 'web_cruzado', 'web_giro', 'web_mortal'], AIRBLOW = ['web_ar_soco', 'web_ar_lado'];
let G = null, on = false;

// One body: clips that pass into one another, like the game's ClipPlayer ----------------------------------------------------
function puppet(all, shape) {
	const list = [];
	return {
		shape, get id() { return list.at(-1)?.id; }, get left() { const s = list.at(-1); return s ? (s.c.len - s.t) / 60 / s.speed : 0; }, parts: null, q: new THREE.Quaternion(),
		play(id, { from = 0, fade = 8, speed = 1, again = false } = {}) { const s = list.at(-1); if (s?.id === id && !again) { s.speed = speed; return; } list.push({ id, c: all[id], t: from, fade, age: 0, speed }); if (list.length > 5) list.shift(); },
		scrub(id, t, fade = 8) { this.play(id, { fade, speed: 0 }); list.at(-1).t = t; },
		step(dt) { for (const s of list) { s.age += dt * 60; s.t += dt * 60 * s.speed; if (!s.c.loop) s.t = Math.min(s.t, s.c.len); } while (list.length > 1 && list[1].age >= list[1].fade) list.shift(); },
		draw(p, q, arm) {
			let j = jointsAt(list[0].c, list[0].t); for (let i = 1; i < list.length; i++) j = mix(j, jointsAt(list[i].c, list[i].t), ease(list[i].age / list[i].fade));
			const m = blocks(j, { p, q });
			if (arm) { // the arm that holds the line points up it, whatever the clip says
				const s = V(arm.k === 'RA' ? -.5 : .5, .5, 0).applyMatrix4(m[arm.k]), now = V(0, -1, 0).transformDirection(m[arm.k]), to = V(...arm.at).sub(s).normalize();
				const turn = new THREE.Quaternion().slerp(new THREE.Quaternion().setFromUnitVectors(now, to), arm.w);
				m[arm.k].premultiply(new THREE.Matrix4().makeTranslation(-s.x, -s.y, -s.z)).premultiply(new THREE.Matrix4().makeRotationFromQuaternion(turn)).premultiply(new THREE.Matrix4().makeTranslation(s.x + to.x * .25 * arm.w, s.y + to.y * .25 * arm.w, s.z + to.z * .25 * arm.w));
			}
			const out = {}; for (const k of PARTS) out[NAME[k]] = m[k]; shape.set(out); this.parts = shape.parts ?? out; return this.parts;
		},
	};
}

async function build() {
	const P = window.PAGE, scene = new THREE.Scene(), SKY = 0xb3bcbe, camera = new THREE.PerspectiveCamera(66, 1, .3, 620);
	scene.background = new THREE.Color(SKY); scene.fog = new THREE.Fog(SKY, 150, 470); scene.add(new THREE.HemisphereLight(0xf2f5f4, 0x8a8d86, 2.15));
	const sun = new THREE.DirectionalLight(0xfff1dc, 2.9); sun.castShadow = true; sun.shadow.mapSize.set(2048, 2048); sun.shadow.radius = 3; sun.shadow.bias = -.0006; sun.shadow.normalBias = .08; Object.assign(sun.shadow.camera, { left: -95, right: 95, top: 95, bottom: -95, near: 1, far: 460 }); scene.add(sun, sun.target);
	const town = city(scene), silk = webs(scene), [a, b, fx] = await Promise.all([loadRig('elenco/Web_Man.glb').then(body), loadRig(`elenco/${FOE}.glb`).then(body), effects(scene, P.kinds)]);
	scene.add(a.group, b.group);
	const g = { P, scene, camera, sun, town, silk, fx, him: puppet(P.all, a), foe: puppet(P.all, b), yaw: 0, pitch: .12, dist: 15, at: V(), fov: 66, quiet: 9, clock: 0, stop: 0, shake: 0, bangs: [], old: [], acts: 0, held: false, go: {} };
	reset(g); return g;
}
const corner = (x, z, dx, dz, y) => [(Math.round(x / PITCH) + dx) * PITCH, y, (Math.round(z / PITCH) + dz) * PITCH];
function newFoe(g, near) {
	const [x, , z] = near, f = W.newFoe([corner(x, z, 0, -1, 82)], 42);
	f.p = [corner(x, z, 0, 0, 0)[0], 66, z - 95]; f.v = [0, 0, -30]; f.kick = [0, 0]; f.gone = 0; f.i = 0; g.f = f; g.foe.play('voar', { fade: 1, again: true }); g.foe.q.identity();
}
function reset(g) {
	const b = W.newBody([0, 3, 40]); g.b = b; g.yaw = 0; g.pitch = .1; g.town.around(0, 40); newFoe(g, b.p); g.him.play('web_guarda', { fade: 1 }); g.at.set(...b.p); g.busy = 0; g.face = 0; g.cycle = 0; g.kick = null; g.next = 0; g.fought = -9; g.solta = 0;
}

// What the hands do ---------------------------------------------------------------------------------------------------------
const keys = new Set(), stick = { id: null, x: 0, y: 0 }, drags = new Map();
const aim = g => { const c = Math.cos(g.pitch); return [-Math.sin(g.yaw) * c, -Math.sin(g.pitch) + .16, -Math.cos(g.yaw) * c]; };
function moving(g) {
	let x = (keys.has('KeyD') || keys.has('ArrowRight') ? 1 : 0) - (keys.has('KeyA') || keys.has('ArrowLeft') ? 1 : 0) + stick.x, y = (keys.has('KeyW') || keys.has('ArrowUp') ? 1 : 0) - (keys.has('KeyS') || keys.has('ArrowDown') ? 1 : 0) - stick.y;
	const l = Math.hypot(x, y); if (l > 1) { x /= l; y /= l; } const s = Math.sin(g.yaw), c = Math.cos(g.yaw);
	return [x * c - y * s, -x * s - y * c];
}
function throwWeb(g) { // aimed at somebody in the air: on them. Otherwise a wall
	const b = g.b, look = W.unit(aim(g)), who = W.mark(g.town.world, b.p, look, g.f.down ? [] : [g.f]);
	if (who) { if (W.shoot(b, { at: who.p, normal: [0, 1, 0] }, who)) { g.lineAge = 0; g.him.play('web_atira', { from: 4, fade: 4 }); g.shot = .16; } return; }
	const h = Math.hypot(b.v[0], b.v[2]), m = g.go.move, push = Math.hypot(...m), away = push > .2 ? m.map(x => x / push) : [-Math.sin(g.yaw), -Math.cos(g.yaw)], k = h > 24 ? .55 : 0;
	let to = [away[0] * (1 - k) + (h ? b.v[0] / h : 0) * k, away[1] * (1 - k) + (h ? b.v[2] / h : 0) * k]; const l = Math.hypot(...to) || 1; to = to.map(x => x / l);
	const hit = W.anchor(g.town.world, b.p, look, to, b.side); if (hit && W.shoot(b, hit, null, to)) { g.lineAge = 0; g.shot = .12; g.him.play(b.line.hand > 0 ? 'web_atira' : 'web_atira_e', { from: 4, fade: 4, again: true }); }
}
function loose(g, jump) {
	const l = g.b.line; if (l) g.old.push({ at: [...l.stuck], hand: l.hand, age: g.lineAge, gone: 0, who: l.who, normal: l.normal });
	const rising = g.b.v[1] > -6; W.letGo(g.b, jump && rising); g.solta = jump && rising ? .7 : 0; if (g.solta) g.him.play(l?.hand > 0 ? 'web_solta' : 'web_solta_e', { fade: 7, again: true });
}
function press(g) {
	g.held = true; g.since = 0; const b = g.b;
	if (b.on) { const back = W.unit([b.p[0] - b.on.p[0], 0, b.p[2] - b.on.p[2]], [0, 0, 1]); W.letGo(b); b.v = W.add(b.v, [back[0] * 34, 34, back[2] * 34]); g.solta = .7; g.him.play('web_solta', { fade: 6, again: true }); return; }
	if (b.line?.who) return loose(g, true);
	if (W.jump(b)) { g.him.play('web_queda', { fade: 7 }); return; }
	throwWeb(g);
}
function release(g) { g.held = false; if (g.b.line && !g.b.line.who) loose(g, true); }
const near = (g, far) => !g.f.down && W.size(W.add(g.f.p, g.b.p, -1)) < far;
function attack(g) {
	const b = g.b; if (g.busy > 0 || g.kick) return; g.fought = g.clock;
	if (b.on) { const [id, hurt] = BLOWS[g.cycle++ % 5], c = g.P.all[id]; g.him.play(id, { fade: 5, again: true }); g.busy = (c.hit + 15) / 60; g.wait = { t: c.hit / 60, hurt, high: id === 'web_preso_mortal' ? 1.8 : 1, last: g.cycle % 5 === 0 }; b.left = Math.max(b.left, g.busy + .3); return; }
	if (!b.ground && near(g, 75) && W.dot(W.unit(W.add(g.f.p, b.p, -1)), W.unit(aim(g))) > .2) { // the line pulls, the foot arrives first
		if (b.line) loose(g, false); b.line = null; g.kick = { t: 0, v: Math.max(95, W.size(b.v) + 25) }; g.old.push({ at: g.f.p, who: g.f, hand: 1, age: 0, gone: -.35, normal: [0, 1, 0] }); g.him.play('web_voadora', { fade: 6 }); return;
	}
	const id = b.ground ? GROUND[g.cycle++ % 4] : AIRBLOW[g.cycle++ % 2], c = g.P.all[id]; if (b.line) return; g.him.play(id, { fade: 5, again: true }); g.busy = b.ground && id === 'web_mortal' ? .8 : (c.hit + 12) / 60;
	if (near(g, 8)) g.wait = { t: c.hit / 60, hurt: 7, high: 0 };
}
function hurt(g, how, dir, size) {
	const f = g.f, p = W.add(f.p, dir, -.6); f.hp -= how; f.kick = [Math.random() < .5 ? 12 : -12, 10 * (Math.random() < .5 ? 1 : -1)]; g.bangs.push({ kind: 'Golpe', p: [p[0], p[1] + .6, p[2]], d: dir, size, t: 0, seed: ++g.acts }); g.stop = .035 + size * .025; if (!reduce) g.shake = .1 + .1 * size;
	if (f.hp <= 0 && !f.down) { f.hp = 0; f.down = true; f.v = W.add(W.unit(dir).map(x => x * 40), [0, 6, 0]); if (g.b.on === f || g.b.line?.who === f) press(g), g.held = false; g.foe.play('nocaute', { fade: 7 }); }
}

// A frame -------------------------------------------------------------------------------------------------------------------
let rest = 0;
function tick(g, dt) {
	const b = g.b, f = g.f; g.clock += dt; g.go = { move: moving(g), reel: keys.has('KeyF') || g.reel, pay: keys.has('KeyC') || g.pay };
	if (g.stop > 0) { g.stop -= dt; return; }
	g.since += dt; g.lineAge = (g.lineAge ?? 0) + dt; g.shot = Math.max(0, (g.shot ?? 0) - dt); g.busy = Math.max(0, g.busy - dt); g.solta = Math.max(0, g.solta - dt); f.kick = f.kick.map(x => x * Math.exp(-dt * 7));
	if (g.held && !b.line && !b.on && !b.ground && g.since > .2 && b.v[1] < 22 && !g.kick) throwWeb(g);
	if (g.wait) { g.wait.t -= dt; if (g.wait.t <= 0) { const w = g.wait; g.wait = null; if (b.on || near(g, 9)) hurt(g, w.hurt, b.on ? W.unit([-Math.sin(g.face) * .5, w.high > 1 ? -1 : -.1, -Math.cos(g.face)]) : W.unit(W.add(f.p, b.p, -1)), .55 + w.hurt / 20); if (w.last && b.on) { press(g); g.held = false; } } }
	rest += dt; let n = 0;
	while (rest >= DT && n++ < 14) {
		rest -= DT;
		if (!f.down && Math.hypot(f.points[0][0] - f.p[0], f.points[0][2] - f.p[2]) < 26) { // the next crossing, never far from him
			const opts = [[1, 0], [-1, 0], [0, 1], [0, -1]].map(([x, z]) => corner(f.points[0][0], f.points[0][2], x, z, 58 + Math.random() * 46)), score = o => Math.hypot(o[0] - b.p[0], o[2] - b.p[2]) + (Math.sign(o[0] - f.p[0]) * f.v[0] + Math.sign(o[2] - f.p[2]) * f.v[2] < -20 ? 400 : 0) + Math.random() * 190; f.points[0] = opts.sort((a, c) => score(a) - score(c))[0];
		}
		W.fly(f, b, DT);
		if (g.kick) {
			const d = W.add(f.p, b.p, -1), far = W.size(d), u = W.unit(d); g.kick.t += DT; b.v = W.add(u.map(x => x * g.kick.v), f.v, .6); b.p = W.add(b.p, b.v, DT); b.ground = false; b.wall = null;
			if (far < 4.6) { g.kick = null; hurt(g, 14 + Math.min(12, W.size(b.v) / 14), u, 2); f.v = W.add(f.v, u.map(x => x * 46)); b.v = W.add(u.map(x => x * -26), [0, 40, 0]); g.him.play('web_voadora_bate', { from: 4, fade: 3, again: true }); g.busy = .5; g.old.forEach(o => { if (o.gone < 0) o.gone = 0; }); }
			else if (g.kick.t > 1.4 || f.down) g.kick = null;
		} else W.step(b, g.go, g.town.world, DT);
	}
	g.town.around(b.p[0], b.p[2]);
	for (const s of b.said) {
		if (s === 'chao') { const fast = Math.hypot(b.v[0], b.v[2]), hard = -(g.fell ?? 0); if (hard > 30) { g.bangs.push({ kind: 'Land', p: [b.p[0], .15, b.p[2]], size: Math.min(1.1, hard / 110), t: 0, seed: ++g.acts, d: [0, 1, 0] }); g.him.play(fast > 30 ? 'web_rola' : 'web_pouso', { fade: 4, again: true }); g.busy = fast > 30 ? .5 : .42; g.kick = null; } }
		if (s === 'partiu') { g.solta = .01; g.said = 'A linha arrebentou'; g.saidT = 1.6; }
		if (s === 'jogado') { g.solta = .7; g.him.play('web_solta', { fade: 5, again: true }); g.said = 'Ele se soltou de você'; g.saidT = 1.6; }
		if (s === 'agarra') g.cycle = 0;
	}
	b.said.length = 0; g.fell = b.v[1]; g.saidT = (g.saidT ?? 0) - dt;
	if (f.down) { f.gone += dt; if (f.p[1] < 1 && !f.hitGround) { f.hitGround = true; g.bangs.push({ kind: 'Land', p: [f.p[0], .15, f.p[2]], size: 1.5, t: 0, seed: ++g.acts, d: [0, 1, 0] }); } if (f.gone > 5) newFoe(g, b.p); }

	// which clip
	const flat = Math.hypot(b.v[0], b.v[2]), him = g.him, line = b.line;
	if (g.busy <= 0 && !g.kick) {
		if (b.on) him.play('web_agarrado', { fade: 9 });
		else if (line && g.shot <= 0) {
			if (g.go.reel && line.long > 14) him.play('web_recolhe', { fade: 9 });
			else { const r = W.add(b.p, line.at, -1), h = [-Math.sin(g.face), -Math.cos(g.face)]; him.scrub(line.hand > 0 ? 'web_balanco' : 'web_balanco_e', 30 + 30 * clamp((r[0] * h[0] + r[2] * h[1]) / Math.max(W.size(r), 1) / .8, -1, 1), 10); }
		} else if (!line && b.ground) { if (flat > 3) him.play('correr', { fade: 8, speed: clamp(flat / 27, .7, 1.5) }); else him.play(g.clock - g.fought < 6 || g.clock < 3 ? 'web_guarda' : 'web_parado', { fade: 14 }); }
		else if (!line && g.solta <= 0) him.play(b.v[1] < -62 ? 'web_mergulho' : 'web_queda', { fade: 13 });
	}
	him.step(dt); g.foe.step(dt);
	for (const o of g.old) { o.age += dt; o.gone += dt * 3.2; } g.old = g.old.filter(o => o.gone < 1);
	for (const o of g.bangs) o.t += dt; g.bangs = g.bangs.filter(o => o.t < 1.8);
	g.shake *= Math.exp(-dt * 9);
}

const UP = V(0, 1, 0), basis = new THREE.Matrix4();
const turnTo = (from, to, k) => { const d = ((to - from + Math.PI) % (2 * Math.PI) + 2 * Math.PI) % (2 * Math.PI) - Math.PI; return from + d * k; };
const upright = (q, face, up, k) => { const z = V(Math.sin(face), 0, Math.cos(face)), y = up.clone().normalize(), x = V().crossVectors(y, z).normalize(); z.crossVectors(x, y); basis.makeBasis(x, y, z); q.slerp(new THREE.Quaternion().setFromRotationMatrix(basis), k); };
function draw(g, dt) {
	const { b, f, him, camera } = g, flat = Math.hypot(b.v[0], b.v[2]), line = b.line, k = r => 1 - Math.exp(-dt * r);
	// where he looks and which way is up for him
	const m = g.go.move ?? [0, 0]; let face = g.face; if (b.on) face = Math.atan2(-b.on.v[0], -b.on.v[2]); else if (g.kick || near(g, 9) && g.busy > 0) face = Math.atan2(b.p[0] - f.p[0], b.p[2] - f.p[2]); else if (b.ground ? Math.hypot(...m) > .1 : flat > 9) face = b.ground ? Math.atan2(-m[0], -m[1]) : Math.atan2(-b.v[0], -b.v[2]); else if (g.busy > 0 && b.ground) face = g.yaw;
	g.face = turnTo(g.face, face, k(b.ground ? 14 : 9));
	const up = V(0, 1, 0); if (line) { const n = W.unit(W.add(line.at, b.p, -1)); up.lerp(V(...n), .62); }
	upright(him.q, g.face, up, dt === 0 ? 1 : k(b.ground ? 16 : 11));
	const root = V(...b.p); if (b.on) { const h = [-Math.sin(g.face), -Math.cos(g.face)]; root.set(f.p[0] - h[0] * .9, f.p[1] + 1.5, f.p[2] - h[1] * .9); }
	const mine = him.draw(root, him.q, line ? { k: line.hand > 0 ? 'RA' : 'LA', at: line.at, w: Math.min(1, g.lineAge / .12) } : null);
	const speed = Math.hypot(f.v[0], f.v[2]); if (!f.down) f.face = speed > 4 ? turnTo(f.face ?? 0, Math.atan2(-f.v[0], -f.v[2]), k(5)) : f.face ?? 0;
	const lean = new THREE.Quaternion().setFromEuler(new THREE.Euler(-f.kick[0] * D + (f.down ? Math.min(1.45, f.gone * 2.6) : clamp(f.v[1] / 60, -.5, .5) * .6), f.face + f.kick[1] * D, 0, 'YXZ')); g.foe.q.slerp(lean, k(14));
	const theirs = g.foe.draw(V(f.p[0], Math.max(f.p[1], .7), f.p[2]), g.foe.q);

	// the camera
	g.quiet += dt; if (!b.ground && flat > 26 && g.quiet > 1.1) { g.yaw = turnTo(g.yaw, Math.atan2(-b.v[0], -b.v[2]), k(1.1)); g.pitch += (clamp(-b.v[1] / 420, -.12, .3) + .1 - g.pitch) * k(.9); }
	const fast = W.size(b.v), want = 13.5 + Math.min(6, fast * .045); g.dist += (want - g.dist) * k(3); g.fov += (64 + Math.min(20, Math.max(0, fast - 45) * .17) - g.fov) * k(4);
	g.at.lerp(V(root.x, root.y + 2.2, root.z), dt === 0 ? 1 : k(18 + fast * .25));
	const c = Math.cos(g.pitch), back = [Math.sin(g.yaw) * c, Math.sin(g.pitch), Math.cos(g.yaw) * c], wall = W.ray(g.town.world, [g.at.x, g.at.y, g.at.z], back, g.dist + 1.5), d = Math.max(2.5, (wall ? wall.far : g.dist + 1.5) - 1.5);
	camera.position.set(g.at.x + back[0] * d, Math.max(1.1, g.at.y + back[1] * d), g.at.z + back[2] * d); const s = g.shake; if (s > .004) { camera.position.x += Math.sin(g.clock * 71) * s; camera.position.y += Math.sin(g.clock * 83) * s; }
	camera.lookAt(g.at.x, g.at.y + (touch && innerWidth < innerHeight ? .5 : 1.4), g.at.z);
	if (Math.abs(camera.fov - g.fov) > .02) { camera.fov = g.fov; camera.updateProjectionMatrix(); } camera.updateMatrixWorld();
	g.sun.target.position.copy(g.at); g.sun.position.set(g.at.x + 95, g.at.y + 210, g.at.z + 80);

	// webs
	const silk = g.silk, hand = h => V(0, -1.02, 0).applyMatrix4(mine[h > 0 ? 'RightArm' : 'LeftArm']), stuck = (l, p) => l.who ? V(0, -.2, p.z > l.who.p[2] ? .3 : -.3).applyMatrix4(theirs.Torso) : V(...(l.stuck ?? l.at)); silk.begin(camera);
	if (line) { const from = hand(line.hand), to = stuck(line, from), far = from.distanceTo(to); silk.line(from, to, { age: g.lineAge, slack: clamp((line.long - W.size(W.add(b.p, line.at, -1))) / 14, 0, .5), seed: 3, speed: 760 }); if (!line.who) silk.splat(to, V(...line.normal), { age: g.lineAge - far / 760, size: 2.2, seed: Math.round(line.stuck[1] * 7 + line.stuck[2]) }); }
	for (const o of g.old) { const from = hand(o.hand), to = stuck(o, from); silk.line(from, to, { age: o.age, gone: Math.max(0, o.gone), seed: 3, speed: 760 }); if (!o.who) silk.splat(to, V(...o.normal), { age: o.age, size: 2.2, seed: Math.round(o.at[1] * 7 + o.at[2]) }); }
	silk.end();
	g.fx.begin(camera); for (const o of g.bangs) g.fx.play(o.kind, V(...o.p), o.t, o.seed * 17, o.size, V(...o.d).normalize()); g.fx.end();
	hud(g); g.P.renderer.render(g.scene, camera);
}

// What is written on the screen -----------------------------------------------------------------------------------------------
const text = (el, s) => { if (el.textContent !== s) el.textContent = s; };
function hud(g) {
	const { b, f, camera } = g, w = innerWidth, h = innerHeight, p = V(f.p[0], f.p[1] + 4.6, f.p[2]).project(camera), tag = $('foe'), seen = p.z < 1 && Math.abs(p.x) < 1.05 && Math.abs(p.y) < 1.05 && !f.down && W.size(W.add(f.p, b.p, -1)) < 330;
	tag.hidden = !seen; if (seen) { tag.style.transform = `translate(${((p.x + 1) / 2 * w).toFixed(1)}px,${((1 - p.y) / 2 * h).toFixed(1)}px) translate(-50%,-100%)`; $('hp').style.transform = `scaleX(${f.hp / 100})`; }
	const who = !b.line && !b.on && !f.down && W.mark(g.town.world, b.p, W.unit(aim(g)), [f]); tag.classList.toggle('aimed', !!who);
	text($('do-web'), b.on ? 'Pular fora' : b.line?.who ? 'Soltar' : b.ground ? 'Pular' : who ? 'Prender' : 'Teia'); const tied = !!b.line; $('do-reel').hidden = $('do-pay').hidden = touch && !tied;
	const left = b.on ? b.left / W.WEB.body : b.line?.who ? b.line.left / W.WEB.hold : 0; $('strain').hidden = !left; if (left) $('strain-fill').style.transform = `scaleX(${clamp(left, 0, 1)})`;
	text($('say'), g.saidT > 0 ? g.said : b.on ? (touch ? 'Bater repete: soco, chute, puxão, cambalhota' : 'Clique repete: soco, chute, puxão, cambalhota') : b.line?.who ? (touch ? 'Recolher leva até as costas dele' : 'F leva até as costas dele') : ''); $('say').hidden = !$('say').textContent;
	text($('fast'), String(Math.round(W.size(b.v))));
}

// Buttons, keys and fingers ---------------------------------------------------------------------------------------------------
const cv = () => window.PAGE.renderer.domElement;
function resize() { if (!G) return; G.P.renderer.setSize(innerWidth, innerHeight); G.camera.aspect = innerWidth / innerHeight; G.camera.updateProjectionMatrix(); }
const turn = (x, y) => { G.yaw -= x; G.pitch = clamp(G.pitch + y, -1.15, 1.25); G.quiet = 0; };
async function open() {
	if (on) return; $('load2').hidden = false; await new Promise(r => setTimeout(r, 30));
	try { G ??= await build(); } catch (e) { console.error(e); $('load2').textContent = 'O balanço não abriu neste aparelho.'; return; }
	$('load2').hidden = true; window.HOLD = on = true; window.JOGO = G; document.body.classList.add('swing'); resize(); last = performance.now(); if (!G.manual) requestAnimationFrame(loop);
}
function close() { on = false; window.HOLD = false; keys.clear(); document.exitPointerLock?.(); document.body.classList.remove('swing'); G.P.size(); }
let last = 0; const loop = t => { if (!on || G.manual) return; const dt = Math.min((t - last) / 1000, .05); last = t; tick(G, dt); draw(G, dt); requestAnimationFrame(loop); };
window.SWING = { open, close, tick: dt => tick(G, dt), draw: dt => draw(G, dt), press: () => press(G), release: () => release(G), attack: () => attack(G), stick, reset: () => reset(G), keys, turn }; // for the checks

$('swing').onclick = open; $('back').onclick = close; $('again').onclick = () => reset(G);
addEventListener('resize', () => { if (on) resize(); });
addEventListener('keydown', e => { if (!on) return; if (['Space', 'ArrowUp', 'ArrowDown'].includes(e.code)) e.preventDefault(); if (e.repeat) return; keys.add(e.code); if (e.code === 'Space') press(G); if (e.code === 'KeyE') attack(G); if (e.code === 'KeyR') reset(G); e.stopImmediatePropagation(); }, true);
addEventListener('keyup', e => { if (!on) return; keys.delete(e.code); if (e.code === 'Space') release(G); }, true);
addEventListener('blur', () => { if (on) { keys.clear(); if (G.held) release(G); } });
document.addEventListener('mousemove', e => { if (on && document.pointerLockElement) turn(e.movementX * .0026, e.movementY * .0022); });
addEventListener('pointerdown', e => {
	if (!on || e.target !== cv()) return; e.stopImmediatePropagation();
	if (e.pointerType === 'mouse') { if (document.pointerLockElement) return void attack(G); try { const p = cv().requestPointerLock?.(); p?.catch?.(() => {}); } catch { /* a frame that does not allow it: dragging still turns the camera */ } }
	if (e.pointerType !== 'mouse' && e.clientX < innerWidth * .42 && e.clientY > innerHeight * .4 && stick.id === null) { stick.id = e.pointerId; stick.x0 = e.clientX; stick.y0 = e.clientY; const s = $('stick'); s.style.left = e.clientX + 'px'; s.style.top = e.clientY + 'px'; s.classList.add('on'); return; }
	drags.set(e.pointerId, [e.clientX, e.clientY, e.clientX, e.clientY]);
}, true);
addEventListener('pointermove', e => {
	if (!on) return;
	if (e.pointerId === stick.id) { let x = (e.clientX - stick.x0) / 52, y = (e.clientY - stick.y0) / 52; const l = Math.hypot(x, y); if (l > 1) { x /= l; y /= l; } stick.x = x; stick.y = y; $('knob').style.transform = `translate(${x * 34}px,${y * 34}px)`; return; }
	const d = drags.get(e.pointerId); if (!d || document.pointerLockElement) return; turn((e.clientX - d[0]) * .0062, (e.clientY - d[1]) * .005); d[0] = e.clientX; d[1] = e.clientY;
}, true);
const up = e => { if (e.pointerId === stick.id) { stick.id = null; stick.x = stick.y = 0; $('knob').style.transform = ''; $('stick').classList.remove('on'); $('stick').style.left = $('stick').style.top = ''; } const d = drags.get(e.pointerId); if (d && on && e.pointerType === 'mouse' && !document.pointerLockElement && e.target === cv() && Math.hypot(e.clientX - d[2], e.clientY - d[3]) < 5) attack(G); drags.delete(e.pointerId); };
addEventListener('pointerup', up, true); addEventListener('pointercancel', up, true);
const hold = (id, down, end) => { const el = $(id); el.addEventListener('pointerdown', e => { e.preventDefault(); el.setPointerCapture(e.pointerId); el.classList.add('down'); drags.set(e.pointerId, [e.clientX, e.clientY, 0, 0]); down(); }); for (const n of ['pointerup', 'pointercancel']) el.addEventListener(n, () => { el.classList.remove('down'); end?.(); }); el.addEventListener('contextmenu', e => e.preventDefault()); };
hold('do-web', () => press(G), () => release(G)); hold('do-hit', () => attack(G)); hold('do-reel', () => (G.reel = true), () => (G.reel = false)); hold('do-pay', () => (G.pay = true), () => (G.pay = false));

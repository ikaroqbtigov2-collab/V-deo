// The web as physics: he hangs from a point and gravity does the rest. No drawing and no libraries, so the page and the
// checks (tools/teia_check.mjs) run the very same sums, and the game's module can be the same thing in Luau.
// Vectors are [x, y, z], y up, studs and seconds. The body is a point at the middle of the chest, feet 3 under it.
export const WEB = {
	gravity: 118, // in the air (the city's own 196 throws him about too fast to steer)
	range: 135, near: 12, other: 18, // how far a web reaches, and the least it is worth
	steer: 46, // studs/s² the stick gives along the swing: enough to turn it, not to climb it
	reel: 44, pay: 40, tidy: 26, // studs/s: pulling the line in, letting it out, taking up what hangs loose
	clear: 8, lift: 64, // the lowest point of a swing stays this far over the street; the line shortens this fast to manage it
	middle: .92, // how much of the sideways distance to a wall the turning point gives up, so a swing goes along the street and not into it
	pause: .16, // s between one web and the next
	top: 165, drag: .035, hop: 26, keep: 1.04, // letting go with a jump: a little up, a little more speed
	run: 34, jump: 58, air: 44, airTop: 62, fall: 140, // on foot, and falling without a web
	hold: 6.5, tug: 16, body: 4.2, // on a variant: seconds a line lasts, what each pull of theirs takes off it, seconds on their back
	cone: 13, // degrees round the aim in which the web goes for a variant instead of a wall
};
export const add = (a, b, k = 1) => [a[0] + b[0] * k, a[1] + b[1] * k, a[2] + b[2] * k], dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2], size = a => Math.hypot(a[0], a[1], a[2]);
export const unit = (a, or = [0, 1, 0]) => { const l = size(a); return l > 1e-6 ? [a[0] / l, a[1] / l, a[2] / l] : or; };
const clamp = (x, a, b) => Math.min(b, Math.max(a, x)), RAD = Math.PI / 180;

// world: { boxes: [[x0, y0, z0, x1, y1, z1]], floor }. The first thing a line meets: { at, far, normal } or null.
export function ray(world, from, dir, far) {
	let best = far, hit = null;
	for (const b of world.boxes) {
		let near = 0, out = best, axis = -1;
		for (let i = 0; i < 3 && near <= out; i++) {
			if (Math.abs(dir[i]) < 1e-9) { if (from[i] < b[i] || from[i] > b[i + 3]) near = Infinity; continue; }
			let a = (b[i] - from[i]) / dir[i], c = (b[i + 3] - from[i]) / dir[i];
			if (a > c) [a, c] = [c, a];
			if (a > near) { near = a; axis = i; }
			out = Math.min(out, c);
		}
		if (near <= out && axis >= 0 && near < best) { best = near; hit = [axis, -Math.sign(dir[axis])]; }
	}
	if (!hit) return null;
	const normal = [0, 0, 0];
	normal[hit[0]] = hit[1];
	return { at: add(from, dir, best), far: best, normal };
}

// Where the next web goes. What he points at comes first; otherwise the best corner ahead of him, one side and then the other.
export function anchor(world, p, aim, heading, side = 1, w = WEB) {
	const from = add(p, [0, 1.5, 0]), seen = ray(world, from, aim, w.range);
	let best = null, most = -Infinity;
	const look = (hit, more) => {
		if (!hit || hit.far < w.near || hit.at[1] - p[1] < 9) return;
		const d = add(hit.at, p, -1), ahead = d[0] * heading[0] + d[2] * heading[1], across = Math.abs(d[0] * -heading[1] + d[2] * heading[0]);
		const s = more + Math.min(d[1], 60) * .5 + clamp(ahead, -40, 60) * .8 - across * .45 - Math.abs(hit.far - 66) * .3;
		if (s > most) { most = s; best = hit; }
	};
	look(seen, 34);
	const yaw = Math.atan2(heading[0], heading[1]);
	for (const up of [64, 54, 44, 34, 24]) for (const turn of [6, 16, 28, 42, 60]) for (const k of [side, -side]) {
		const c = Math.cos(up * RAD), a = yaw + turn * k * RAD;
		look(ray(world, from, [Math.sin(a) * c, Math.sin(up * RAD), Math.cos(a) * c], w.range), k === side ? w.other : 0);
	}
	return best;
}
// The variant the aim is on, if a web reaches them and nothing is in the way.
export function mark(world, p, aim, foes, w = WEB) {
	let best = null, least = w.cone * RAD;
	for (const f of foes) {
		const d = add(f.p, p, -1), far = size(d);
		if (far > w.range || far < 4 || f.down) continue;
		const off = Math.acos(clamp(dot(unit(d), aim), -1, 1)) - Math.atan2(2.5, far);
		if (off < least && !ray(world, p, unit(d), far - 3)) { least = off; best = f; }
	}
	return best;
}

export const newBody = p => ({ p: [...p], v: [0, 0, 0], ground: true, wall: null, line: null, rest: 0, side: 1, on: null, said: [] });
export function shoot(b, hit, who = null, heading = null, w = WEB) { // who: a variant; then the point rides on them. heading: [x, z], where he is going
	if (b.rest > 0 || !hit) return false;
	let at = [...hit.at];
	if (heading && !who) { const k = ((at[0] - b.p[0]) * -heading[1] + (at[2] - b.p[2]) * heading[0]) * w.middle; at = add(at, [-heading[1] * k, 0, heading[0] * k], -1); }
	const far = size(add(b.p, at, -1));
	if (far > w.range + 10) return false;
	b.line = { at, stuck: [...hit.at], normal: hit.normal, who, long: far, age: 0, left: w.hold, hand: b.side };
	b.side = -b.side; b.ground = false; b.said.push(who ? 'prende' : 'teia');
	return true;
}
export function letGo(b, jump = false, w = WEB) { // what he was doing he goes on doing
	if (!b.line && !b.on) return;
	b.line = null; b.on = null; b.rest = w.pause; b.said.push('solta');
	if (jump) { b.v = add(b.v.map(x => x * w.keep), [0, w.hop, 0]); }
}

// Out of the walls: the least way out of every box he is in; what he was doing into it stops, the rest goes on.
function solid(b, world) {
	b.wall = null; let under = false;
	for (const q of world.boxes) {
		const lo = [q[0] - 1.3, q[1] - 2, q[2] - 1.3], hi = [q[3] + 1.3, q[4] + 3, q[5] + 1.3];
		if (b.p[0] <= lo[0] || b.p[0] >= hi[0] || b.p[1] <= lo[1] || b.p[1] >= hi[1] || b.p[2] <= lo[2] || b.p[2] >= hi[2]) continue;
		let axis = 0, way = 1, least = Infinity;
		for (let i = 0; i < 3; i++) { const a = b.p[i] - lo[i], c = hi[i] - b.p[i]; if (a < least) { least = a; axis = i; way = -1; } if (c < least) { least = c; axis = i; way = 1; } }
		// a kerb is a step, not a wall
		if (axis !== 1 && hi[1] - b.p[1] < 1.2) { axis = 1; way = 1; least = hi[1] - b.p[1]; }
		b.p[axis] += way * least;
		if (b.v[axis] * way < 0) b.v[axis] = 0;
		if (axis === 1 && way > 0) under = true; else if (axis !== 1) { b.wall = [0, 0, 0]; b.wall[axis] = way; }
	}
	const floor = (world.floor ?? 0) + 3;
	if (b.p[1] <= floor) { b.p[1] = floor; if (b.v[1] < 0) b.v[1] = 0; under = true; }
	return under;
}

// One small step (1/120 s). go: { move: [x, z] of length 0..1 in the world, reel, pay }.
export function step(b, go, world, dt, w = WEB) {
	b.rest = Math.max(0, b.rest - dt);
	const l = b.line, was = b.ground;
	if (b.on) { // on their back: goes where they go
		b.left -= dt; b.p = add(b.on.p, b.seat); b.v = [...b.on.v];
		if (b.left <= 0) { const away = unit(b.seat); letGo(b); b.v = add(b.v, add(away.map(x => x * 48), [0, 14, 0])); b.said.push('jogado'); }
		return;
	}
	if (b.ground) {
		const to = add([go.move[0] * w.run, 0, go.move[1] * w.run], b.v, -1), slip = Math.min(1, dt * (Math.hypot(b.v[0], b.v[2]) > w.run + 4 ? 2.2 : 11)); // what is left of a landing runs out slowly
		b.v[0] += to[0] * slip; b.v[2] += to[2] * slip; b.v[1] -= w.gravity * dt;
	} else {
		let push = [go.move[0], 0, go.move[1]];
		if (l) { const n = unit(add(b.p, l.at, -1)); push = add(push, n, -dot(push, n)).map(x => x * w.steer); }
		else { // no faster than a run and a half by himself, but nothing he brought with him is taken away
			const d = Math.hypot(push[0], push[2]), along = d > 0 ? (b.v[0] * push[0] + b.v[2] * push[2]) / d : 0;
			push = push.map(x => x * (along < w.airTop ? w.air : 0));
		}
		b.v = add(add(b.v, push, dt), [0, -w.gravity * dt, 0]);
		const fast = size(b.v), slow = Math.exp(-dt * (w.drag + Math.max(0, fast - w.top) * .06));
		b.v = b.v.map(x => x * slow);
		if (!l) b.v[1] = Math.max(b.v[1], -w.fall);
	}
	if (l) {
		l.age += dt;
		if (l.who) { l.at = l.stuck = [...l.who.p]; l.left -= dt; }
		const r = add(b.p, l.at, -1), far = size(r), n = unit(r), before = l.long, drift = l.who ? l.who.v : [0, 0, 0], lift = Math.max(w.lift, -b.v[1] * .9); // falling fast, the line takes him in faster
		if (go.reel) l.long -= w.reel * dt; else if (go.pay) l.long += w.pay * dt;
		else if (far < l.long - .5) l.long = Math.max(far, l.long - w.tidy * dt);
		const low = l.at[1] - (world.floor ?? 0) - 3 - w.clear;
		if (!l.who && l.long > low && low > w.near) l.long = Math.max(low, l.long - lift * dt);
		l.long = clamp(l.long, l.who ? 3.4 : w.near * .7, w.range);
		if (far >= l.long) { // taut: only the part of the speed along the line is touched, so the swing keeps what it has
			const out = dot(add(b.v, drift, -1), n), most = Math.max((l.long - before) / dt, -lift) + (l.long - far) * 9;
			if (out > most) { b.v = add(b.v, n, most - out); l.pull = Math.min(1, (out - most) / dt / 320); }
			if (l.who) b.v = add(drift, add(b.v, drift, -1).map(x => x * Math.exp(-dt * (go.reel ? 1.6 : .35)))); // close in he does not whirl round them for ever
		} else l.pull = 0;
	}
	b.p = add(b.p, b.v, dt);
	b.ground = solid(b, world) && b.v[1] <= .5;
	if (b.ground && !was) b.said.push('chao');
	if (l) {
		if (b.ground && !l.who) b.line = null;
		else if (l.who && l.left <= 0) { b.line = null; b.rest = .5; b.said.push('partiu'); }
		else if (l.who && size(add(b.p, l.at, -1)) < 5.8) { // hand over hand all the way: on their back
			b.on = l.who; b.line = null; b.left = w.body; b.seat = [0, 0, 0]; b.said.push('agarra');
		}
	}
}
export function jump(b, w = WEB) {
	if (b.ground) { b.v[1] = w.jump; b.ground = false; b.said.push('pulo'); return true; }
	if (b.wall) { b.v = add(b.v, b.wall, 42); b.v[1] = Math.max(b.v[1], 46); b.wall = null; b.said.push('pulo'); return true; }
	return false;
}

// A variant in the air: goes round its points, pulls when somebody hangs on it.
export const newFoe = (points, speed = 46) => ({ p: [...points[0]], v: [0, 0, 0], points, i: 1, speed, pull: 0, clock: 2.4, down: false, hp: 100 });
export function fly(f, b, dt, w = WEB) {
	if (f.down) { f.v[1] = Math.max(-w.fall, f.v[1] - w.gravity * dt); f.p = add(f.p, f.v, dt); if (f.p[1] < .6) { f.p[1] = .6; f.v = [0, 0, 0]; } return; }
	const held = b.line?.who === f || b.on === f, to = add(f.points[f.i], f.p, -1);
	if (size(to) < 16) f.i = (f.i + 1) % f.points.length;
	const goal = unit(to).map(x => x * f.speed * (held ? .84 : 1)), d = add(goal, f.v, -1), most = 70 * dt;
	f.v = add(f.v, d, Math.min(1, most / (size(d) || 1)));
	f.pull = Math.max(0, f.pull - dt);
	if (held && (f.clock -= dt) <= 0) { // still fights: a hard turn to one side, which wears the line
		f.clock = 2.1; f.pull = .5; const side = unit([f.v[2], 0, -f.v[0]]), k = f.i % 2 ? 1 : -1;
		f.v = add(f.v, add(side.map(x => x * 34 * k), [0, 16, 0])); if (b.line) b.line.left -= w.tug / 10; b.said.push('puxao');
	} else if (!held) f.clock = 1.6;
	f.p = add(f.p, f.v, dt);
}

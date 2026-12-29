// Puts a finished clip in plumb. A chest that leans while it is turned falls to a side, and a leg aimed at its hip from a
// near foot comes out of the back; here every frame is looked at as a body: the chest comes back over the feet, the head
// keeps looking where it looked, and each leg goes from its sole into the middle of the chest, with the sole where it was.
// What comes out is an ordinary clip of briga_clips.js, a key every few frames. Used by webman_clips.js; node runs it too.
import * as THREE from './three.module.min.js';
import { jointsAt } from './colorado.js';
const V = (x, y, z) => new THREE.Vector3(x, y, z), Q = () => new THREE.Quaternion(), D = Math.PI / 180, clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), soft = x => { const k = clamp(x); return k * k * (3 - 2 * k); };
const SIDE = { RA: 1, RL: 1, LA: -1, LL: -1 }, near = (a, b) => a + 360 * Math.round((b - a) / 360);
// the three angles of a turn, written next to the ones before
function euler(q, order, last, flip) {
	const e = new THREE.Euler().setFromQuaternion(q, order), a = [e.x / D, e.y / D, e.z / D], ways = [a, flip(a)].map(w => w.map((v, i) => near(v, last?.[i] ?? 0)));
	const off = w => w.reduce((s, v, i) => s + Math.abs(v - (last?.[i] ?? 0)), 0); return off(ways[1]) < off(ways[0]) - 1 ? ways[1] : ways[0];
}
const middle = a => [a[0] + 180, a[1] + 180, 180 - a[2]], first = a => [180 - a[0], a[1] + 180, a[2] + 180]; // the other way to write XZY, and YXZ
// A leg off the street: its top stays at the hip. Out along itself no more than a finger, and not through the back or the belly.
function hang(o, q, s, T) {
	const back = T.q.clone().invert(), down = V(0, -1, 0).applyQuaternion(q), top = () => V(-.5 * s, 0, 0).applyQuaternion(q).add(o).sub(T.p).applyQuaternion(back), hip = V(.5 * s, -1, 0), way = down.clone().applyQuaternion(back);
	const over = top().sub(hip), out = over.dot(way), most = .1; if (out > most) o.addScaledVector(down, most - out);
	const side = top().sub(hip); side.addScaledVector(way, -side.dot(way)); const far = side.length(); if (far > .45) o.sub(side.multiplyScalar(1 - .45 / far).applyQuaternion(T.q));
	const poke = () => Math.max(...[[.5, .5], [-.5, .5], [.5, -.5], [-.5, -.5]].map(([x, z]) => { const p = V(x - .5 * s, 0, z).applyQuaternion(q).add(o).sub(T.p).applyQuaternion(back); return Math.min(Math.hypot(Math.max(0, Math.abs(p.x) - 1), Math.max(0, Math.abs(p.z) - .5)), p.y + 1); }));
	for (let i = 0; i < 40 && poke() > .3; i++) o.addScaledVector(down, .02);
}
export function plumb(c, { straight = .8, legs = 1, step = 3, frames = null, reach = 1.2, attach = true } = {}) {
	const at = frames ?? [...new Set(Array.from({ length: Math.ceil(c.len / step) + 1 }, (_, i) => Math.min(i * step, c.len)).concat(c.keys.map(k => k.f)))].sort((a, b) => a - b), was = {}, keys = [];
	const angles = (k, q, order, flip) => (was[k] = euler(q, order, was[k], flip)), n = (v, d = 2) => +v.toFixed(d);
	for (const f of at) {
		const j = jointsAt(c, f), T = { p: j.T.p.clone(), q: j.T.q.clone() }, old = T.q.clone(), up = V(0, 1, 0).applyQuaternion(T.q), p = {};
		// how much of it is standing: a flip is left alone
		const stands = soft((up.y - .45) / .3), share = typeof straight === 'function' ? straight(f) : straight, fall = Math.atan2(up.x, up.y) * stands * share, turn = Q().setFromAxisAngle(V(0, 0, 1), fall), seat = V(0, -1, 0).applyQuaternion(T.q).add(T.p);
		T.q.premultiply(turn); T.p.copy(seat).sub(V(0, -1, 0).applyQuaternion(T.q));
		const back = T.q.clone().invert(), ta = angles('T', T.q, 'YXZ', first);
		p.T = { lean: n(-ta[0]), twist: n(ta[1]), tilt: n(-ta[2]), forward: n(-T.p.z, 3), up: n(T.p.y, 3), right: n(T.p.x, 3) };
		const h = back.clone().multiply(old).multiply(j.H.q), ha = angles('H', h, 'YXZ', first); p.H = { nod: n(-ha[0]), turn: n(ha[1]), tilt: n(-ha[2]) };
		const hs = j.H.p.clone().sub(V(0, 1, 0)); p.H.up = n(hs.y, 3); p.H.forward = n(-hs.z, 3); p.H.right = n(hs.x, 3);
		for (const k of ['RA', 'LA']) {
			const s = SIDE[k], a = j[k], fist = V(.5 * s, -1.5, 0).applyQuaternion(a.q).add(a.p).applyQuaternion(old).add(j.T.p), low = soft((-1.6 - fist.y) / .7), o = a.p.clone();
			let q = a.q.clone();
			if (low > 0) { const now = V(.5 * s, -1.5, 0).applyQuaternion(q).add(a.p), to = fist.clone().sub(T.p).applyQuaternion(back); q.slerp(back.clone().multiply(old).multiply(a.q), low); o.copy(to.sub(V(.5 * s, -1.5, 0).applyQuaternion(q))).lerp(a.p, 1 - low); } // a hand on the street stays there
			const e = angles(k, q, 'YXZ', first); p[k] = { raise: n(e[0]), swing: n(e[1] * s), spread: n(e[2] * s), right: n(o.x - s, 3), up: n(o.y - .5, 3), forward: n(-o.z, 3) };
		}
		for (const k of ['RL', 'LL']) {
			const s = SIDE[k], a = j[k], q = a.q.clone(), sole = V(-.5 * s, -2, 0).applyQuaternion(q).add(a.p), hip = V(.5 * s, -1, 0);
			const corner = r => Math.min(...[[.5, .5], [-.5, .5], [.5, -.5], [-.5, -.5]].map(([x, z]) => V(x, 0, z).applyQuaternion(r).y)), under = sole.y + corner(q) + 3; // the lowest corner over the street
			const w = legs * stands * soft((1.3 - under) / .9) * soft((V(0, 1, 0).applyQuaternion(q).y - .3) / .3), foot = sole.clone();
			// where the hip went when the chest was straightened, a leg in the air goes too
			const moved = hip.clone().applyQuaternion(T.q).add(T.p).sub(hip.clone().applyQuaternion(old).add(j.T.p)), free = a.p.clone().add(moved), r = q.clone();
			if (w > 0) {
				if (c.street !== false) foot.y -= Math.min(0, under) ; // out of the street
				// never further from under the hip than a leg goes without coming off
				const top = hip.clone().applyQuaternion(T.q).add(T.p), dx = foot.x - top.x, dz = foot.z - top.z, long = Math.hypot(dx, dz), most = Math.min(reach, Math.sqrt(Math.max(.2, 4.1 - (top.y - foot.y) ** 2)));
				if (long > most) { foot.x = top.x + dx * most / long; foot.z = top.z + dz * most / long; }
				for (let turn = 0; turn < 3; turn++) {
					// up the middle of the chest from the hip, the point that is a leg away from the sole
					const from = hip.clone().applyQuaternion(T.q).add(T.p).sub(foot), way = V(0, 1, 0).applyQuaternion(T.q), b = from.dot(way), d = b * b - from.lengthSq() + 4, t = clamp(-b + Math.sqrt(Math.max(0, d)), 0, 1.45);
					const aim = from.addScaledVector(way, t).normalize(), now = V(0, 1, 0).applyQuaternion(r); r.premultiply(Q().setFromUnitVectors(now, aim));
					if (c.street !== false && under < .12) foot.y = -3 - corner(r);
				}
			}
			const placed = foot.clone().sub(V(-.5 * s, -2, 0).applyQuaternion(r)); q.slerp(r, w); const o = free.lerp(placed, w); if (attach) hang(o, q, s, T);
			if (c.street !== false) { const low = V(-.5 * s, -2, 0).applyQuaternion(q).add(o).y + corner(q) + 3; if (low < -.2) o.y -= low + .2; } // a boot does not go into the asphalt
			const e = angles(k, q, 'XZY', middle); p[k] = { raise: n(e[0]), twist: n(e[1] * s), spread: n(e[2] * s), root: 1, hips: 0, right: n(o.x - T.p.x - s, 3), up: n(o.y - T.p.y + 1, 3), forward: n(T.p.z - o.z, 3) };
		}
		keys.push({ f, p });
	}
	if (c.loop) { const a = keys[0].p, b = structuredClone(a), z = keys.at(-1).p; for (const k in b) for (const m of ['twist', 'lean', 'tilt', 'raise', 'swing', 'spread', 'turn', 'nod']) if (m in b[k]) b[k][m] = near(a[k][m], z[k][m] ?? 0); keys.at(-1).p = b; }
	return { ...c, leads: {}, keys };
}

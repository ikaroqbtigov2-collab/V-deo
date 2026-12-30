// Clips whose hands and feet are placed where they touch: the fist on the target, the sole on the street. Poses are keyed
// a few times, everything between them is worked out here (the monotone cubic of the clips), and what comes out is an
// ordinary clip of briga_clips.js with a key every two or three frames. No drawing and no libraries: node runs it too.
// Space of the body: x right, y up, z back, the root at 0, the street at -3. Entries: degrees and studs, as in the clips.
const D = Math.PI / 180, PARTS = ['T', 'H', 'RA', 'LA'], NAMES = ['lean', 'twist', 'tilt', 'nod', 'turn', 'raise', 'spread', 'swing', 'forward', 'up', 'right'];
const mul = (a, b) => [0, 1, 2].map(i => [0, 1, 2].map(j => a[i][0] * b[0][j] + a[i][1] * b[1][j] + a[i][2] * b[2][j]));
const go = (m, v) => m.map(r => r[0] * v[0] + r[1] * v[1] + r[2] * v[2]), back = (m, v) => [0, 1, 2].map(j => m[0][j] * v[0] + m[1][j] * v[1] + m[2][j] * v[2]);
const X = a => { const c = Math.cos(a * D), s = Math.sin(a * D); return [[1, 0, 0], [0, c, -s], [0, s, c]]; };
const Y = a => { const c = Math.cos(a * D), s = Math.sin(a * D); return [[c, 0, s], [0, 1, 0], [-s, 0, c]]; };
const Z = a => { const c = Math.cos(a * D), s = Math.sin(a * D); return [[c, -s, 0], [s, c, 0], [0, 0, 1]]; };
const add = (a, b, k = 1) => a.map((v, i) => v + b[i] * k), size = v => Math.hypot(...v), unit = v => v.map(q => q / (size(v) || 1));
const chest = (T, share = 1) => mul(mul(Y((T.twist ?? 0) * share), X(-(T.lean ?? 0))), Z(-(T.tilt ?? 0))), middle = T => [T.right ?? 0, T.up ?? 0, -(T.forward ?? 0)];

// The arm that puts the fist at `p` (root space) with the chest at T: side 1 = right. It slides out of the shoulder to get there;
// `lift` raises where it comes from, for a blow that falls on somebody.
export function fist(T, side, p, lift = 0) {
	const t = back(chest(T), add(p, middle(T), -1)), a = unit(add(t, [1.5 * side, .5 + lift, 0], -1));
	const raise = Math.acos(-a[1]) / D, yaw = Math.atan2(-a[0], -a[2]) / D, r = mul(Y(yaw), X(raise)), j = add(add(t, go(r, [.5 * side, -1.5, 0]), -1), [side, .5, 0], -1);
	return { raise, swing: yaw * side, spread: 0, right: j[0], up: j[1], forward: -j[2] };
}
// A point said from the chest, in the root's space.
export const place = (T, p) => add(go(chest(T), p), middle(T));
// The whole forearm placed in the root's space: the fist at `end`, the elbow towards `from` (its other end, two studs away).
export function arm(T, side, end, from) {
	const m = chest(T), t = back(m, add(end, middle(T), -1)), a = unit(back(m, add(end, from, -1)));
	const raise = Math.acos(Math.max(-1, Math.min(1, -a[1]))) / D, yaw = Math.atan2(-a[0], -a[2]) / D, r = mul(mul(Y(yaw), X(raise)), Y(-yaw)), j = add(add(t, go(r, [.5 * side, -1.5, 0]), -1), [side, .5, 0], -1);
	return { raise, swing: yaw * side, twist: -yaw * side, spread: 0, right: j[0], up: j[1], forward: -j[2] };
}
// The same forearm said so that it is nearest to the key before: half a turn more of the swing with the raise backwards is the same thing.
export function near(e, last) {
	if (!last || e.twist === undefined && last.twist === undefined) return e;
	const base = { raise: 0, swing: 0, twist: 0, ...e }, ways = [base, { ...base, raise: -base.raise, swing: base.swing + 180, twist: base.twist - 180 }].map(q => { const t = 360 * Math.round(((last.swing ?? 0) - q.swing) / 360); return { ...q, swing: q.swing + t, twist: q.twist - t }; });
	const off = q => Math.abs(q.raise - (last.raise ?? 0)) + Math.abs(q.swing - (last.swing ?? 0));
	return off(ways[1]) < off(ways[0]) ? ways[1] : ways[0];
}
// The chest said by where it goes: `yaw` (+ = the right shoulder ahead), `into` = how far it leans at the target, `side` = to the right.
export function trunk({ yaw = 0, into = 0, side = 0, ...at }) {
	const c = Math.cos(yaw * D), s = Math.sin(yaw * D);
	return { twist: yaw, lean: into * c - side * s, tilt: into * s + side * c, ...at };
}
// The head that looks somewhere whatever the chest does: turned `yaw`, chin up `nod`, ear to the shoulder `tilt`.
export function look(T, yaw = 0, nod = 0, tilt = 0) {
	const m = chest(T), w = mul(mul(Y(yaw), X(nod)), Z(-tilt)), l = [0, 1, 2].map(i => [0, 1, 2].map(j => m[0][i] * w[0][j] + m[1][i] * w[1][j] + m[2][i] * w[2][j]));
	return { turn: Math.atan2(l[0][2], l[2][2]) / D, nod: Math.asin(l[1][2]) / D, tilt: -Math.atan2(l[1][0], l[1][1]) / D };
}
// Where the fist of an arm is, in the root's space.
export function hand(T, side, e) {
	const r = mul(mul(Y((e.swing ?? 0) * side), X(e.raise ?? 0)), Z((e.spread ?? 0) * side)), j = [side + (e.right ?? 0), .5 + (e.up ?? 0), -(e.forward ?? 0)];
	return add(go(chest(T), add(j, go(r, [.5 * side, -1.5, 0]))), middle(T));
}
// The leg whose sole is at { x, z }, `y` over the street, toes turned `yaw` out: straight from the hip to the foot, lowest corner down.
// `share`: how much of the chest's turn the hips take (1 in a spin); `knee`: studs the thigh goes ahead of the hip (a bent knee).
export function foot(T, side, { x, z, y = 0, yaw = 6, tip = 0, share = .55, knee = 0 }) {
	const hip = add(go(chest(T, share), [.5 * side, -1, -knee]), middle(T)), aim = unit(add([x, -3 + y, z], hip, -1)), far = size(add([x, -3 + y, z], hip, -1));
	const raise = Math.atan2(-aim[2], -aim[1]) / D + tip, spread = Math.asin(Math.max(-1, Math.min(1, aim[0]))) * side / D, twist = -yaw;
	const r = mul(mul(X(raise), Z(spread * side)), Y(twist * side));
	const low = Math.min(...[[.5, .5], [-.5, .5], [.5, -.5], [-.5, -.5]].map(([a, b]) => go(r, [a, 0, b])[1])); // of the sole's corners, from its middle
	const sole = [x, -3 + y - low, z], j = add(sole, go(r, [-.5 * side, -2, 0]), -1), m = middle(T); // the joint is on the outside of the leg
	return { twist, raise, spread, root: 1, hips: 0, right: j[0] - m[0] - side, up: j[1] - m[1] + 1, forward: -(j[2] - m[2]), far };
}
// The same leg can be written in more than one way (a turn more, or the other side of the pole): the one next to the key before,
// or a foot that goes over the hip would send the leg the long way round between two keys.
function follow(e, last) {
	if (!last) return e;
	const near = (a, b) => a + 360 * Math.round((b - a) / 360), ways = [[e.raise, e.spread, e.twist], [e.raise + 180, 180 - e.spread, e.twist + 180]].map(([r, s, t]) => [near(r, last.raise ?? 0), near(s, last.spread ?? 0), near(t, last.twist ?? 0)]);
	const off = ([r, s, t]) => Math.abs(r - (last.raise ?? 0)) + Math.abs(s - (last.spread ?? 0)) + Math.abs(t - (last.twist ?? 0)), [raise, spread, twist] = off(ways[1]) < off(ways[0]) - 1 ? ways[1] : ways[0];
	return { ...e, raise, spread, twist };
}
function line(fs, vs, loop, len) {
	const n = fs.length, m = vs.map((_, i) => {
		if (!loop && (i === 0 || i === n - 1)) return 0;
		const a = (i + n - 1) % n, b = (i + 1) % n, h0 = fs[i] - fs[a] + (i ? 0 : len), h1 = fs[b] - fs[i] + (i === n - 1 ? len : 0), p = (vs[i] - vs[a]) / h0, q = (vs[b] - vs[i]) / h1;
		return p * q > 0 ? (3 * h1 + 3 * h0) / ((2 * h1 + h0) / p + (h1 + 2 * h0) / q) : 0;
	});
	return f => {
		if (loop) f = ((f % len) + len) % len;
		else if (f <= fs[0]) return vs[0]; else if (f >= fs[n - 1]) return vs[n - 1];
		let i = n - 1;
		while (i > 0 && fs[i] > f) i--;
		const j = (i + 1) % n, h = fs[j] - fs[i] + (j ? 0 : len), s = ((f - fs[i] + (f < fs[i] ? len : 0))) / h, a = s * s, b = a * s;
		return (2 * b - 3 * a + 1) * vs[i] + (b - 2 * a + s) * h * m[i] + (3 * a - 2 * b) * vs[j] + (b - a) * h * m[j];
	};
}
// body: [[frame, { T, H, RA, LA }]]; feet: { R: [[frame, { x, z, y, yaw }]], L }. An arm may be a function of the chest (T => fist(...)).
// spin: [[frame, degrees]], the whole of him turned on the spot on top of the keys (feet too).
// late: frames a part trails behind the others. at: the frames that get a key; add(f, pose): something on top, before the feet are placed.
export function walked({ len, hit = null, hold = null, loop = false, late = {}, at, more, spin }, body, feet) {
	const ends = list => loop && list.at(-1)[0] === len ? list.slice(0, -1) : list, keys = ends(body).map(([f, p]) => [f, { ...p, RA: typeof p.RA === 'function' ? p.RA(p.T) : p.RA, LA: typeof p.LA === 'function' ? p.LA(p.T) : p.LA }]);
	const read = (list, of, names) => Object.fromEntries(names.map(n => [n, line(list.map(k => k[0]), list.map(k => of(k)[n] ?? 0), loop, len)]));
	const roads = Object.fromEntries(PARTS.map(k => [k, read(keys, q => q[1][k] ?? {}, NAMES)])), soles = { RL: read(ends(feet.R), q => ({ share: .55, ...q[1] }), ['x', 'z', 'y', 'yaw', 'tip', 'share', 'knee']), LL: read(ends(feet.L), q => ({ share: .55, ...q[1] }), ['x', 'z', 'y', 'yaw', 'tip', 'share', 'knee']) };
	const round = spin && line(spin.map(k => k[0]), spin.map(k => k[1]), false, len);
	const out = [], frames = at ?? Array.from({ length: Math.ceil(len / 3) + 1 }, (_, i) => Math.min(i * 3, len));
	for (const f of frames) {
		const p = {}, of = (r, g) => Object.fromEntries(Object.entries(r).map(([n, v]) => [n, v(g)]));
		for (const k of PARTS) p[k] = of(roads[k], f - (late[k] ?? 0));
		more?.(f, p);
		const a = round ? round(f) : 0, turn = Y(a);
		if (a) { const m = go(turn, middle(p.T)); p.T.twist += a; p.T.right = m[0]; p.T.forward = -m[2]; }
		for (const k of ['RL', 'LL']) {
			const s = of(soles[k], f), side = k === 'RL' ? 1 : -1;
			if (a) { const m = go(turn, [s.x, 0, s.z]); s.x = m[0]; s.z = m[2]; s.yaw -= side * a; }
			const { far, ...e } = foot(p.T, side, s); p[k] = follow(e, out.at(-1)?.p[k]);
		}
		for (const k in p) for (const n in p[k]) { p[k][n] = +p[k][n].toFixed(n === 'forward' || n === 'up' || n === 'right' ? 3 : 1); if (p[k][n] === 0 && n !== 'hips') delete p[k][n]; }
		out.push({ f, p });
	}
	return { len, hit, hold, loop, leads: {}, keys: out };
}

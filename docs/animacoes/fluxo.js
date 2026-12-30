// Movement that never stops dead. The keys say where the body has to pass; this works out how: the arms travel as points in
// the space of the chest (an arc, not three angles), every road is smoothed twice over so that speed has no corners, the chest
// leads, the striking arm follows, the head and the free arm come last, and a foot that changes place is lifted and set down.
// Out comes an ordinary clip of briga_clips.js. No drawing and no libraries: node runs it too.
import { arm, foot } from './passo.js';
const D = Math.PI / 180, clamp = (x, a, b) => Math.min(b, Math.max(a, x));
const mul = (a, b) => [0, 1, 2].map(i => [0, 1, 2].map(j => a[i][0] * b[0][j] + a[i][1] * b[1][j] + a[i][2] * b[2][j]));
const go = (m, v) => m.map(r => r[0] * v[0] + r[1] * v[1] + r[2] * v[2]), back = (m, v) => [0, 1, 2].map(j => m[0][j] * v[0] + m[1][j] * v[1] + m[2][j] * v[2]);
const X = a => { const c = Math.cos(a * D), s = Math.sin(a * D); return [[1, 0, 0], [0, c, -s], [0, s, c]]; }, Y = a => { const c = Math.cos(a * D), s = Math.sin(a * D); return [[c, 0, s], [0, 1, 0], [-s, 0, c]]; }, Z = a => { const c = Math.cos(a * D), s = Math.sin(a * D); return [[c, -s, 0], [s, c, 0], [0, 0, 1]]; };
const chest = T => mul(mul(Y(T.twist ?? 0), X(-(T.lean ?? 0))), Z(-(T.tilt ?? 0))), middle = T => [T.right ?? 0, T.up ?? 0, -(T.forward ?? 0)];
const plus = (a, b, k = 1) => a.map((v, i) => v + b[i] * k);

// The two ends of a forearm as the chest sees them
function ends(T, side, e) {
	const r = mul(mul(Y((e.swing ?? 0) * side), X(e.raise ?? 0)), mul(Z((e.spread ?? 0) * side), Y((e.twist ?? 0) * side))), j = [side + (e.right ?? 0), .5 + (e.up ?? 0), -(e.forward ?? 0)];
	return [plus(j, go(r, [.5 * side, -1.5, 0])), plus(j, go(r, [.5 * side, .5, 0]))];
}
const TN = ['twist', 'lean', 'tilt', 'up', 'forward', 'right'], HN = ['turn', 'nod', 'tilt'], FN = ['x', 'z', 'y', 'yaw', 'tip', 'share', 'knee'];
// A pose as one row of numbers: chest 0-5, head 6-8, right arm 9-14, left arm 15-20, right sole 21-27, left sole 28-34
export function row(p) {
	const T = TN.map(n => p.T[n] ?? 0), H = HN.map(n => p.H?.[n] ?? 0), A = [[1, p.RA], [-1, p.LA]].flatMap(([s, e]) => ends(p.T, s, e ?? {}).flat());
	return [...T, ...H, ...A, ...[p.R, p.L].flatMap(f => FN.map(n => f?.[n] ?? (n === 'share' ? 1 : 0)))];
}
// The monotone cubic through the keys, sampled each frame
function road(fs, vs, loop, len) {
	const n = fs.length, m = vs.map((_, i) => {
		if (!loop && (i === 0 || i === n - 1)) return 0;
		const a = (i + n - 1) % n, b = (i + 1) % n, h0 = fs[i] - fs[a] + (i ? 0 : len), h1 = fs[b] - fs[i] + (i === n - 1 ? len : 0), p = (vs[i] - vs[a]) / h0, q = (vs[b] - vs[i]) / h1;
		return p * q > 0 ? (3 * h1 + 3 * h0) / ((2 * h1 + h0) / p + (h1 + 2 * h0) / q) : 0;
	});
	return f => {
		if (loop) f = (f % len + len) % len; else if (f <= fs[0]) return vs[0]; else if (f >= fs[n - 1]) return vs[n - 1];
		let i = n - 1; while (i > 0 && fs[i] > f) i--;
		const j = (i + 1) % n, h = fs[j] - fs[i] + (j ? 0 : len), s = (f - fs[i]) / h, a = s * s, b = a * s;
		return (2 * b - 3 * a + 1) * vs[i] + (b - 2 * a + s) * h * m[i] + (3 * a - 2 * b) * vs[j] + (b - a) * h * m[j];
	};
}
const bell = s => { const n = Math.ceil(s * 3 * 4), w = []; for (let i = -n; i <= n; i++) w.push([i / 4, Math.exp(-((i / 4 / s) ** 2) / 2)]); const t = w.reduce((a, q) => a + q[1], 0); return w.map(([d, v]) => [d, v / t]); };

// The keys as one long movement: at(frame) = the row there. lag: frames each part comes behind; soft: how round each part's road is.
// A forearm that ends up pointing another way goes there round the shoulder's side, never end over end through itself.
function arcs(list, o, side) {
	const out = [], of = v => { const a = v.slice(o, o + 3), b = v.slice(o + 3, o + 6), d = plus(a, b, -1), s = Math.hypot(...d) || 1; return [plus(a, b).map(q => q / 2), d.map(q => q / s)]; };
	list.forEach(([f, v], i) => {
		out.push([f, v.slice(o, o + 6)]); if (i === list.length - 1) return;
		const [m0, d0] = of(v), [m1, d1] = of(list[i + 1][1]), g = list[i + 1][0], cos = clamp(d0[0] * d1[0] + d0[1] * d1[1] + d0[2] * d1[2], -1, 1), a = Math.acos(cos), n = Math.min(4, Math.floor(a / (50 * D)), g - f - 1);
		if (n < 1) return;
		let u = plus(d1, d0, -cos), s = Math.hypot(...u); // at right angles to where it points now, towards where it is going
		if (a > 150 * D) { const w = [side * .8, 0, -.6], e = w[0] * d0[0] + w[1] * d0[1] + w[2] * d0[2], q = plus(w, d0, -e), z = Math.hypot(...q) || 1, k = (a / D - 150) / 30; u = plus(u.map(x => x / (s || 1) * (1 - k)), q.map(x => x / z), k); s = Math.hypot(...u); }
		for (let k = 1; k <= n; k++) { const t = k / (n + 1), d = plus(d0.map(q => q * Math.cos(a * t)), u.map(q => q / (s || 1)), Math.sin(a * t)), z = Math.hypot(...d) || 1, m = plus(m0.map(q => q * (1 - t)), m1, t); out.push([f + (g - f) * t, [...plus(m, d, 1 / z), ...plus(m, d, -1 / z)]]); }
	});
	return out;
}
const PART = i => i < 6 ? 'T' : i < 9 ? 'H' : i < 15 ? 'RA' : i < 21 ? 'LA' : 'F';
export function flow(keys, { loop = false, len = keys.at(-1)[0], lag = {}, soft = {}, lift = .32 } = {}) {
	const list = keys.map(([f, p]) => [f, [...p]]), L = { T: 0, H: 2, RA: 0, LA: 0, F: 0, ...lag }, W = { T: 1.3, H: 2.2, RA: 1.3, LA: 1.3, F: 1, ...soft };
	// a sole that goes from one place to another is carried there, not dragged
	const cut = loop && list.at(-1)[0] === len ? list.slice(0, -1) : list, fs = cut.map(k => k[0]), n = cut[0][1].length, arms = { 9: arcs(list, 9, 1), 15: arcs(list, 15, -1) };
	const roads = Array.from({ length: n }, (_, i) => { if (i < 9 || i > 20) return road(fs, cut.map(k => k[1][i]), loop, len); const o = i < 15 ? 9 : 15, l = loop && arms[o].at(-1)[0] === len ? arms[o].slice(0, -1) : arms[o]; return road(l.map(k => k[0]), l.map(k => k[1][i - o]), loop, len); });
	const kernels = Object.fromEntries(Object.entries(W).map(([k, s]) => [k, s > 0 ? bell(s) : [[0, 1]]]));
	const read = (i, f) => { const p = PART(i), late = loop ? L[p] : L[p] * clamp(Math.min(f, len - f) / 6, 0, 1); let v = 0; for (const [d, w] of kernels[p]) v += w * roads[i](f - late + d); return v; };
	const steps = [21, 28].map(o => { const out = []; for (let i = 0; i < list.length - 1; i++) { const [a, p] = list[i], [b, q] = list[i + 1], far = Math.hypot(q[o] - p[o], q[o + 1] - p[o + 1]); if (far > .22 && p[o + 2] < .06 && q[o + 2] < .06) out.push([a, b, Math.min(lift, .1 + far * .22)]); } return out; });
	return f => {
		const v = roads.map((_, i) => read(i, f));
		[21, 28].forEach((o, k) => { for (const [a, b, h] of steps[k]) if (f > a && f < b) v[o + 2] += h * Math.sin(Math.PI * (f - a) / (b - a)) ** 2; });
		return v;
	};
}
// A row as a pose. extra(p): something on top of the chest and the arms before the feet are placed; round: degrees the whole of him is
// turned on the spot.
function solve(v, extra, round = 0) {
	const o = (names, i) => Object.fromEntries(names.map((n, k) => [n, v[i + k]])), T = o(TN, 0), H = o(HN, 6), p = { T, H }, m = chest(T), c = middle(T), out = q => plus(go(m, q), c);
	for (const [k, side, i] of [['RA', 1, 9], ['LA', -1, 15]]) { const e = v.slice(i, i + 3), t = v.slice(i + 3, i + 6), mid = plus(e, t).map(q => q / 2), d = plus(e, t, -1), s = Math.hypot(...d) || 1; p[k] = arm(T, side, out(plus(mid, d, 1 / s)), out(plus(mid, d, -1 / s))); }
	extra?.(p);
	const turn = Y(round); if (round) { const at = go(turn, middle(T)); T.twist += round; T.right = at[0]; T.forward = -at[2]; }
	for (const [k, side, i] of [['RL', 1, 21], ['LL', -1, 28]]) { const s = o(FN, i); if (round) { const at = go(turn, [s.x, 0, s.z]); s.x = at[0]; s.z = at[2]; s.yaw -= side * round; } p[k] = foot(T, side, s); }
	return p;
}
const ROLL = 8; // degrees a frame a forearm may turn on itself (a leg, twice that: the foot pivots)
// Between two frames of a limb: what to add to its turn on itself so that it does not spin more than `most`.
function settle(was, now, most) {
	const A = go(was, [0, 1, 0]), B = go(now, [0, 1, 0]), n = [A[1] * B[2] - A[2] * B[1], A[2] * B[0] - A[0] * B[2], A[0] * B[1] - A[1] * B[0]], cos = A[0] * B[0] + A[1] * B[1] + A[2] * B[2], q = go(was, [1, 0, 0]), k = (n[0] * q[0] + n[1] * q[1] + n[2] * q[2]) / Math.max(.02, 1 + cos);
	const moved = [q[0] * cos + n[1] * q[2] - n[2] * q[1] + n[0] * k, q[1] * cos + n[2] * q[0] - n[0] * q[2] + n[1] * k, q[2] * cos + n[0] * q[1] - n[1] * q[0] + n[2] * k], r = back(now, moved), off = Math.atan2(-r[2], r[0]) / D;
	return Math.sign(off) * Math.max(0, Math.abs(off) - most);
}
// A limb as a turn and where its middle is (an arm as the chest sees it, a leg on the street), and back to the angles of the clips.
const LIMBS = [['RA', 1], ['LA', -1], ['RL', 1], ['LL', -1]], turnOf = (k, s, e) => k[1] === 'A' ? mul(mul(Y((e.swing ?? 0) * s), X(e.raise ?? 0)), mul(Z((e.spread ?? 0) * s), Y((e.twist ?? 0) * s))) : mul(mul(X(e.raise ?? 0), Z((e.spread ?? 0) * s)), Y((e.twist ?? 0) * s));
const quat = m => { const t = m[0][0] + m[1][1] + m[2][2]; let q; if (t > 0) { const s = Math.sqrt(t + 1) * 2; q = [(m[2][1] - m[1][2]) / s, (m[0][2] - m[2][0]) / s, (m[1][0] - m[0][1]) / s, s / 4]; } else { const i = m[0][0] > m[1][1] && m[0][0] > m[2][2] ? 0 : m[1][1] > m[2][2] ? 1 : 2, j = (i + 1) % 3, k = (i + 2) % 3, s = Math.sqrt(Math.max(1e-9, 1 + m[i][i] - m[j][j] - m[k][k])) * 2; q = []; q[i] = s / 4; q[j] = (m[j][i] + m[i][j]) / s; q[k] = (m[k][i] + m[i][k]) / s; q[3] = (m[k][j] - m[j][k]) / s; } const n = Math.hypot(...q); return q.map(v => v / n); };
const matrix = ([x, y, z, w]) => [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]];
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2] + a[3] * b[3], like = (a, b) => dot(a, b) < 0 ? a.map(v => -v) : a, apart = (a, b) => 2 * Math.acos(Math.min(1, Math.abs(dot(a, b)))) / D;
function limb(k, s, e) {
	const m = turnOf(k, s, e), j = k[1] === 'A' ? [s + (e.right ?? 0), .5 + (e.up ?? 0), -(e.forward ?? 0)] : [s + (e.right ?? 0), -1 + (e.up ?? 0), -(e.forward ?? 0)];
	return { q: quat(m), c: plus(j, go(m, [k[1] === 'A' ? .5 * s : -.5 * s, k[1] === 'A' ? -.5 : -1, 0])) };
}
const near = (a, b) => a + 360 * Math.round((b - a) / 360);
function angles(k, s, { q, c }, l) {
	const m = matrix(q); let ways, e;
	if (k[1] === 'A') { // turn about up, raise, turn about itself
		const r = Math.acos(clamp(m[1][1], -1, 1)) / D, flat = Math.sin(r * D) < .02, a = flat ? (l?.swing ?? 0) * s : Math.atan2(m[0][1], m[2][1]) / D, r1 = mul(X(-r), mul(Y(-a), m)), t = Math.atan2(r1[0][2], r1[0][0]) / D;
		ways = [[r, a * s, t * s], [-r, a * s + 180, t * s - 180]]; const v = l ? [l.raise, l.swing, l.twist] : [90, 0, 0], w = ways.map(([r, a, t]) => [r, near(a, v[1]), near(t, v[2])]), far = w => w.reduce((n, x, i) => n + Math.abs(x - v[i]), 0), b = far(w[1]) < far(w[0]) ? w[1] : w[0];
		e = { raise: b[0], swing: b[1], twist: b[2], spread: 0 };
	} else {
		const z = Math.asin(clamp(-m[0][1], -1, 1)) / D, flat = Math.abs(m[0][1]) > .9995, x = flat ? l?.raise ?? 0 : Math.atan2(m[2][1], m[1][1]) / D, r1 = mul(Z(-z), mul(X(-x), m)), t = Math.atan2(r1[0][2], r1[0][0]) / D;
		ways = [[x, z * s, t * s], [x + 180, 180 - z * s, t * s + 180]]; const v = l ? [l.raise, l.spread, l.twist] : [0, 0, 0], w = ways.map(w => w.map((x, i) => near(x, v[i]))), far = w => w.reduce((n, x, i) => n + Math.abs(x - v[i]), 0), b = l && far(w[1]) < far(w[0]) - 1 ? w[1] : w[0];
		e = { twist: b[2], raise: b[0], spread: b[1], root: 1, hips: 0 };
	}
	const arm = k[1] === 'A', j = plus(c, go(m, [arm ? .5 * s : -.5 * s, arm ? -.5 : -1, 0]), -1);
	return { ...e, right: j[0] - s, up: j[1] - (arm ? .5 : -1), forward: -j[2] };
}
// No limb turns faster than this many degrees a frame. Where one does (a foot that goes over the hip, a forearm that is straight up and
// changes side), the turn is spread over the frames around it until it no longer does. Frames in `keep` stay as they are.
const FAST = 26, STRIKE = 40;
function calm(list, keep, loop, struck) {
	const n = list.length, most = i => struck(i) ? STRIKE : FAST, idx = i => loop ? (i % (n - 1) + n - 1) % (n - 1) : clamp(i, 0, n - 1);
	for (let i = 1; i < n; i++) list[i].q = like(list[i].q, list[i - 1].q);
	for (let pass = 0; pass < 60; pass++) {
		const hot = new Set(); for (let i = 1; i < n; i++) if (apart(list[i].q, list[i - 1].q) > most(i)) for (let d = -3; d < 3; d++) hot.add(idx(i + d));
		if (!hot.size) break;
		const next = new Map(); for (const i of hot) { if (keep.has(i)) continue; const a = list[idx(i - 1)], b = list[i], c = list[idx(i + 1)], q = like(a.q, b.q).map((v, k) => v / 4 + b.q[k] / 2 + like(c.q, b.q)[k] / 4), m = Math.hypot(...q); next.set(i, { q: q.map(v => v / m), c: b.c.map((v, k) => a.c[k] / 4 + v / 2 + c.c[k] / 4) }); }
		if (!next.size) break;
		for (const [i, v] of next) list[i] = v; if (loop) list[n - 1] = list[0];
	}
	return list;
}
// The way an arm or a leg is turned on itself goes on from the frame before, or a limb that passes the vertical would spin.
function steady(list, most, loop, struck) { for (let round = 0; round < (loop ? 4 : 1); round++) { if (round) list[0] = { ...list[0], q: list.at(-1).q }; for (let i = 1; i < list.length; i++) { const was = matrix(list[i - 1].q), now = matrix(list[i].q), t = settle(was, now, struck(i) ? most * 1.5 : most); if (t) list[i] = { ...list[i], q: quat(mul(now, Y(t))) }; } } return list; }
const tidy = p => { const o = {}; for (const k in p) { o[k] = {}; for (const n in p[k]) { const q = +p[k][n].toFixed(n === 'forward' || n === 'up' || n === 'right' ? 3 : 1); if (q || n === 'hips') o[k][n] = q; } } return o; };
// at(frame) -> a clip, with a key in each of the frames
export function clip(at, { len, hit = null, hold = null, loop = false, frames, more, round, hits = [] }) {
	const all = Array.from({ length: len + 1 }, (_, f) => solve(at(f), more && (p => more(f, p)), round?.(f) ?? 0)), keep = new Set([...(loop ? [] : [0, len]), ...(hit ? [hit] : [])]), want = new Set(frames), keys = [], struck = f => hits.some(h => f > h - 5 && f < h + 4);
	for (const [k, s] of LIMBS) {
		const list = calm(steady(all.map(p => limb(k, s, p[k])), k[1] === 'A' ? ROLL : 2 * ROLL, loop, struck), keep, loop, struck); let last;
		all.forEach((p, f) => { p[k] = last = angles(k, s, list[f], last); });
	}
	all.forEach((p, f) => { if (!frames || want.has(f)) keys.push({ f, p: tidy(p) }); });
	const out = { len, hit, hold, loop, leads: {}, keys }; let peak = 0, far = 0; // the most anything turns (degrees) and a leg goes (studs) in one frame
	const seen = (p, n) => quat(n === 'T' ? chest(p.T) : n === 'H' ? mul(chest(p.T), mul(mul(Y(p.H.turn ?? 0), X(p.H.nod ?? 0)), Z(-(p.H.tilt ?? 0)))) : n[1] === 'A' ? mul(chest(p.T), turnOf(n, n === 'RA' ? 1 : -1, p[n])) : turnOf(n, n === 'RL' ? 1 : -1, p[n]));
	for (let f = 1; f <= len; f++) for (const n of ['T', 'H', 'RA', 'LA', 'RL', 'LL']) peak = Math.max(peak, apart(seen(all[f - 1], n), seen(all[f], n)));
	for (let f = 1; f <= len; f++) for (const [k, s] of LIMBS.slice(2)) { const [a, b] = [all[f - 1][k], all[f][k]].map(e => { const m = turnOf(k, s, e), j = [s + (e.right ?? 0), -1 + (e.up ?? 0), -(e.forward ?? 0)]; return plus(j, go(m, [-.5 * s, 0, 0])); }); far = Math.max(far, Math.hypot(...plus(a, b, -1))); }
	return Object.defineProperties(out, { peak: { value: peak }, far: { value: far } });
}
// The time of a blow. The road says where he passes; this says when: he waits a moment longer on the load, goes out in three frames,
// stops against whoever he hit (never quite still) and hurries into what comes next. hits: frames of contact; k: how hard, 0 = even.
export function snap(hits, len, k = 1) {
	const p = [[0, 0]];
	hits.forEach((h, i) => {
		const a = i ? p.at(-1)[0] : Math.max(0, h - 11), c = i + 1 < hits.length ? Math.round((h + hits[i + 1]) / 2 + 1.5) : Math.min(len, h + 18), w = Math.min(1, (h - a) / 7), z = Math.min(1, (c - h) / 11);
		if (a > p.at(-1)[0]) p.push([a, a]);
		p.push([h - 3 * w, h - (3 + 1.7 * k) * w], [h, h], [h + 1.5 * z, h + (1.5 + 1.1 * k) * z], [h + 5 * z, h + (5 - .7 * k) * z]);
		p.push([c, c]);
	});
	if (p.at(-1)[0] < len) p.push([len, len]);
	return road(p.map(q => q[0]), p.map(q => q[1]), false, len);
}
const sum = (a, b, k = 1) => a.map((v, i) => v + b[i] * k), soft = u => { u = clamp(u, 0, 1); return u * u * u * (u * (6 * u - 15) + 10); };
export const mix = (a, b, w) => a.map((v, i) => v + (b[i] - v) * w);
// The same road with the row at certain frames made exact: [[frame, row]]. What is missing is spread over the frames around it.
export const through = (at, fixed, wide = 3) => { const off = fixed.map(([f, r]) => [f, sum(r, at(f), -1)]); return f => off.reduce((v, [g, d]) => Math.abs(f - g) < wide * 4 ? sum(v, d, Math.exp(-(((f - g) / wide) ** 2) / 2)) : v, at(f)); };
export const round = (keys, len, s = 1.2) => { const r = road(keys.map(k => k[0]), keys.map(k => k[1]), false, len), b = bell(s), a = f => b.reduce((v, [d, w]) => v + w * r(f + d), 0), a0 = a(0) - r(0), a1 = a(len) - r(len); return f => a(f) - a0 * Math.max(0, 1 - f / 6) - a1 * Math.max(0, 1 - (len - f) / 6); };
// From f0 on he goes on where he was going, slower and slower, and is home n frames later.
export const homeward = (at, f0, home, n, drift = 8) => f => f <= f0 ? at(f) : mix(at(f0 + drift * (1 - Math.exp(-(f - f0) / drift))), home, soft((f - f0) / n));

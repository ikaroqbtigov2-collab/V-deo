// Fighting animation for six blocks. The keys are poses; the movement between them is fluxo.js. What makes it a blow and not a
// robot: the chest starts it and the arm comes behind, it is fastest AT the target and goes through it, the feet stay where they
// are and turn on the ball or take a step, and the end of one blow is the beginning of the next.
import { arm, trunk, look, place } from './passo.js';
import { row, flow, clip, through, homeward, mix, round as turned, snap } from './fluxo.js';

// A pose. T: { yaw, into, side, up, forward, right }; H: where he looks [yaw, chin up, ear down]; RA/LA: [fist, elbow] in the space of
// the body (x right, y up, z back, street at -3), the same said from the chest as { c: [fist, elbow] }, or the plain angles; R/L: the soles { x, z, y, yaw, knee }.
export function pose({ T, H = [], RA, LA, R, L }) {
	const t = 'twist' in T || 'lean' in T ? T : trunk(T), a = (e, side) => e.c ? arm(t, side, ...e.c.map(v => place(t, v))) : Array.isArray(e) ? arm(t, side, ...e) : e;
	const sole = (f = {}, side) => { const { toes = .75, yaw = 6, ...at } = f; return { share: 1, ...at, yaw: yaw - side * toes * (T.yaw ?? t.twist ?? 0) }; }; // the toes go most of the way with the chest
	return { T: t, H: Array.isArray(H) ? look(t, ...H) : H, RA: a(RA, 1), LA: a(LA, -1), R: sole(R, 1), L: sole(L, -1) };
}
// The same pose with something changed. Entries of T, R and L are added to; H and the arms are replaced.
export const but = (p, more) => {
	const o = { ...p }, plus = (a = {}, b) => { const r = { ...a }; for (const n in b) r[n] = (r[n] ?? 0) + b[n]; return r; };
	for (const k in more) o[k] = 'TRL'.includes(k) ? plus(p[k], more[k]) : more[k];
	return o;
};
// A sole said from the chest, for whoever is in the air: x right, y up (standing it is at -3), z back.
export const under = (T, [x, y, z], more) => { const t = trunk(T), a = place(t, [x, y, z]); return { x: a[0], z: a[2], y: a[1] + 3, ...more }; };
// The same pose with nothing under the feet: chest and arms `lift` studs higher, the soles said from the chest.
export const air = (p, r = [.48, -2.9, .62], l = [-.46, -2.25, -.15], lift = 0, knees = [.1, .55]) => {
	const up = e => Array.isArray(e) ? e.map(([x, y, z]) => [x, y + lift, z]) : e, T = { ...p.T, up: (p.T.up ?? 0) + lift };
	return { ...p, T, RA: up(p.RA), LA: up(p.LA), R: under(T, r, { yaw: 4, knee: knees[0] }), L: under(T, l, { yaw: 4, knee: knees[1] }) };
};
export const other = p => { // left for right
	const v = ([x, y, z]) => [-x, y, z], a = e => e.c ? { c: e.c.map(v) } : Array.isArray(e) ? e.map(v) : e, s = e => ({ ...e, x: -e.x });
	return { T: { ...p.T, yaw: -(p.T.yaw ?? 0), side: -(p.T.side ?? 0), right: -(p.T.right ?? 0) }, H: (p.H ?? []).map((q, i) => i === 1 ? q : -q), RA: a(p.LA), LA: a(p.RA), R: s(p.L), L: s(p.R) };
};
// keys: [[frame, pose]]. The keys say where he passes; fluxo.js says how he moves between them. A blow (hit) is not a pose he
// stops in: he is at his fastest there, goes through it (`past`), and from then on he is already on his way somewhere else.
const PAST = [.16, .14, .14, .1, .16, .1], MOST = [11, 7, 6, .1, .16, .1], ARM = .08, REACH = .2;
function beyond(on, from) { // the pose a little further along the way he came
	const d = on.map((v, i) => v - from[i]), low = Math.min(on[10] + on[3], on[16] + on[3]) < -2.1; // a hand on the street does not go through it
	return on.map((v, i) => { if (i < 6) return low && i !== 0 ? v : v + Math.max(-MOST[i], Math.min(MOST[i], d[i] * PAST[i])); if (i < 9 || i > 20 || low) return v; return v + Math.max(-REACH, Math.min(REACH, d[i] * ARM)); });
}
export function move({ len, hit = null, hold = null, loop = false, late = {}, more, spin, fast = hit === null ? 0 : hit + 14, every = loop ? 3 : 2, soft, lag, still = false, sharp = 1 }, keys) {
	const posed = keys.map(([f, q]) => [f, row(pose(q))]), list = posed.map(([f, r]) => [f, [...r]]), at = [];
	const h = hit > 2 ? list.findIndex(k => k[0] === hit) : -1;
	if (h > 0 && h < list.length - 1) {
		const on = list[h][1], load = list[h - 1], next = list[h + 1], room = next[0] - hit;
		if (hit - load[0] === 4 && load[0] - (list[h - 2]?.[0] ?? 0) > 2) load[0] -= 1; // a little more way to pick up speed
		if (!still && room >= 7) { const far = beyond(on, load[1]); if (list[h + 2]) next[1] = mix(next[1], list[h + 2][1], .1); list.splice(h + 1, 0, [hit + Math.min(5, Math.round(room * .4)), far]); }
	}
	const wide = loop ? Math.min(7, len / 22) : 0, right = h > 0 && list[h][1][11] - list[h][1][4] < list[h][1][17] - list[h][1][4];
	const parts = loop ? Object.fromEntries(['T', 'H', 'RA', 'LA', 'F'].map(k => [k, Math.max(1, wide)])) : { T: 1.2, H: 2, RA: 1, LA: 1, F: 1 }, lags = loop || spin ? late : h > 0 ? { H: 1.5, RA: right ? .6 : 2, LA: right ? 2 : .6, F: -.8 } : { H: 1.5, RA: 1.2, LA: 1.8 };
	const road = flow(list, { loop, len, lag: { ...lags, ...lag }, soft: { ...parts, ...soft } }), fixed = loop ? [] : [posed[0], ...(h > 0 ? [posed.find(k => k[0] === hit)] : []), posed.at(-1)];
	for (let f = 0; f < len; f += f < fast ? 1 : every) at.push(f);
	at.push(len);
	const way = fixed.length ? through(road, fixed) : road, turn = spin && turned(spin, len), struck = h > 0 && !loop;
	const made = k => { const when = struck ? snap([hit], len, k) : f => f; return clip(f => way(when(f)), { len, hit, hold, loop, frames: at, more, round: turn && (f => turn(when(f))), hits: struck ? [hit] : [] }); };
	if (!struck) return made(0);
	// as hard as this blow can take: a turn on the spot or a long way round is quick already
	let best; for (const k of [1, .75, .5, .25, 0].filter(k => k <= sharp)) { const c = made(k); if (c.peak <= 44 && c.far <= 1) return c; if (!best || Math.max(c.peak / 44, c.far) < Math.max(best.peak / 44, best.far) - .02) best = c; }
	return best;
}
// A combo is ONE movement cut into its blows: where one goes through, the next is already being loaded. keys: [[frame, pose]] of the
// whole of it; blows: [{ id, at: frame of the contact, hit: the same in the clip, len, home }]. The game starts the next clip at the
// frame this one would go on with; whoever stops there goes home from wherever he is.
export function chain(out, keys, blows, o = {}) {
	const list = keys.map(([f, q]) => [f, row(pose(q))]), end = list.at(-1)[0], road = through(flow(list, { len: end, lag: { H: 1.5, RA: .5, LA: .5, F: -.5 }, soft: { T: 1.4, H: 3.5, RA: 1, LA: 1, F: 1 }, ...o }), [list[0], ...blows.map(b => list.find(k => k[0] === b.at)), list.at(-1)], 2.5), when = snap(blows.map(b => b.at), end, o.snap ?? 1);
	blows.forEach((b, i) => {
		const from = b.at - b.hit, n = blows[i + 1], cut = n && n.at - n.hit - from + 2, at = f => road(when(from + f)), frames = [];
		for (let f = 0; f <= b.len; f += f < b.hit + 14 ? 1 : 2) frames.push(f); if (frames.at(-1) !== b.len) frames.push(b.len);
		out[b.id] = clip(n ? homeward(at, cut, row(pose(b.home)), b.len - cut) : at, { len: b.len, hit: b.hit, hold: b.hold ?? b.hit + 10, frames, hits: [b.hit, ...(n ? [b.hit + n.at - b.at] : [])] });
	});
	return road;
}
// How a loop breathes: n breaths, the chest first, then the shoulders.
export const breath = (len, n, deep = 1) => (f, p) => {
	const b = lag => (1 - Math.cos((f - lag) / len * Math.PI * 2 * n)) / 2;
	p.T.up += .055 * deep * b(0); p.T.lean -= 1.5 * deep * b(0); p.H.nod += 1.2 * deep * b(6);
	for (const k of ['RA', 'LA']) p[k].up += .05 * deep * b(8);
};
export const hang = (raise = 3, spread = 4, more) => ({ raise, spread, swing: 0, up: -.04, ...more }); // an arm that hangs by the body

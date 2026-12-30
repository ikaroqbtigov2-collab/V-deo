// Fighting animation for six blocks, the way the good R6 packs do it (measured, not copied): there is no waist, so the feet turn
// with the chest and the foot under the striking shoulder is the one ahead; a blow is a pose reached in four frames and HELD,
// with the other fist thrown back behind the body; it starts from where the last one ended, and only then goes home.
import { walked, arm, trunk, look, near, place } from './passo.js';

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
// keys: [[frame, pose]]. The frames where everything moves get a key each, the rest one every three.
export function move({ len, hit = null, hold = null, loop = false, late = {}, more, spin, fast = hit === null ? 0 : hit + 4, every = 3 }, keys) {
	const list = keys.map(([f, q]) => [f, pose(q)]), at = [];
	for (let i = 1; i < list.length; i++) for (const k of ['RA', 'LA']) list[i][1][k] = near(list[i][1][k], list[i - 1][1][k]);
	for (let f = 0; f < len; f += f < fast ? 1 : every) at.push(f);
	at.push(len);
	return walked({ len, hit, hold, loop, late, at, more, spin }, list, { R: list.map(([f, q]) => [f, q.R]), L: list.map(([f, q]) => [f, q.L]) });
}
// A blow of a combo. from = the pose the one before ended in, load, contact, held (a little further on) and home.
export const blow = (id, out, { len = 48, hit = 8, from, load, on, held, home, back = {}, between = [] }) => {
	const w = hit * .5;
	out[id] = move({ len, hit, hold: hit + 10, late: { H: -1 } }, [[0, from], [Math.round(w), load], ...between, [hit, on], [hit + 11, held], [Math.round(hit + 11 + (len - hit - 11) * .45), but(home, back)], [len, home]]);
};
// How a loop breathes: n breaths, the chest first, then the shoulders.
export const breath = (len, n, deep = 1) => (f, p) => {
	const b = lag => (1 - Math.cos((f - lag) / len * Math.PI * 2 * n)) / 2;
	p.T.up += .055 * deep * b(0); p.T.lean -= 1.5 * deep * b(0); p.H.nod += 1.2 * deep * b(6);
	for (const k of ['RA', 'LA']) p[k].up += .05 * deep * b(8);
};
export const hang = (raise = 3, spread = 4, more) => ({ raise, spread, swing: 0, up: -.04, ...more }); // an arm that hangs by the body

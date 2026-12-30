// Sinister's moves (moveset "Variante 1", made his own): he runs straight at somebody and drags them by the face, tears a guard
// open, marks who is next and lands on them, and takes one up there to let them go. Format of briga_clips.js.
import { leg, off, clip as put } from './briga_clips.js';
import { fist, walked } from './passo.js';
import { CLIPS as M1, GUARD, FEET, R, L, over, every, strike } from './sinister_m1.js';
export const CLIPS = {};
Object.assign(CLIPS, M1);
const arms = p => ({ ...p, RA: typeof p.RA === 'function' ? p.RA(p.T) : p.RA, LA: typeof p.LA === 'function' ? p.LA(p.T) : p.LA });
const clip = (id, o, keys) => put(id, o, keys.map(([f, p]) => [f, arms(p)]), CLIPS);
const placed = (id, hit, len, body, feet, o = {}) => { CLIPS[id] = walked({ len, hit, hold: o.hold ?? hit + 4, at: every(hit, len), late: { H: -1 } }, body, feet); };
// in flight: nothing covered, the hands low
export const AFLOAT = arms({ T: { lean: 22, twist: -18 }, H: { nod: -12, turn: 15 }, RA: R([1.55, -.5, -.95]), LA: L([-1.2, .1, -1.85]), RL: off(-14, -36, 6, { up: .1 }), LL: off(-6, 12, 6, { up: .45 }) });
const home = [FEET.R, FEET.L];

// Investida brutal ---------------------------------------------------------------------------------------------------------
{
	const low = { T: { lean: 44, twist: -40, tilt: 6, up: -1.05, forward: -.25 }, H: { nod: -30, turn: 34, tilt: -4 }, RA: R([1.7, -.7, .65]), LA: L([-.7, -1.35, -2.1]) };
	const go = { T: { lean: 52, twist: 26, tilt: -3, up: -.78, forward: .6 }, H: { nod: -40, turn: -20, tilt: 2 }, RA: R([.55, .35, -3.1]), LA: L([-1.75, -.2, .6]) };
	placed('sin_bote', 12, 40, [[0, GUARD], [7, low], [9, over(low, { T: { up: -1.12, forward: -.32 } })], [12, go], [16, over(go, { T: { lean: 54, forward: .7 } })], [40, GUARD]],
		{ R: [[0, home[0]], [7, { x: .74, z: 1.2, yaw: 26 }], [9, { x: .74, z: 1.25, yaw: 26 }], [12, { x: .7, z: 1.75, yaw: 16, y: .15 }], [16, { x: .7, z: 1.7, yaw: 14, y: .5 }], [28, { x: .72, z: .9, yaw: 24, y: .2 }], [36, home[0]], [40, home[0]]],
			L: [[0, home[1]], [9, { x: -.62, z: -.85, yaw: 4 }], [16, { x: -.62, z: -.7, yaw: 4 }], [40, home[1]]] });
	// the run: bent double, one open hand ahead of everything
	const run = k => ({ T: { lean: 60, twist: 24 + k * 3, tilt: -3, up: -.95 - .06 * Math.abs(k), forward: .45 }, H: { nod: -48, turn: -20, tilt: 2 }, RA: R([.6, .15 + .05 * k, -3.05]), LA: L([-1.75, -.35, .75 - .25 * k]),
		RL: k > 0 ? leg(14, -60, 7) : off(14, 48, 7, { up: .5, forward: .15 }), LL: k > 0 ? off(8, 52, 7, { up: .5, forward: .15 }) : leg(8, -60, 7) });
	clip('sin_investida', { len: 18, loop: true, leads: {} }, [[0, run(1)], [5, over(run(1), { RL: { raise: -8 }, LL: { raise: 14, up: .98 } })], [9, run(-1)], [14, over(run(-1), { RL: { raise: 14, up: .98 }, LL: { raise: -6 } })], [18, run(1)]]);
	const fly = k => ({ T: { lean: 80 + k, twist: 22, tilt: -4, up: .1, forward: .3 }, H: { nod: -62, turn: -14 }, RA: R([.5, .3, -3.3]), LA: L([-1.6, -.1 + .04 * k, 1.0]), RL: off(6, -84 - k, 5, { up: .05 }), LL: off(2, -60 - k, 6, { up: .3 }) });
	clip('sin_investida_ar', { len: 24, loop: true, leads: {} }, [[0, fly(0)], [12, fly(4)], [24, fly(0)]]);
	// the face in the right hand, down there beside him and behind, and he does not slow down
	const drag = k => ({ T: { lean: 34, twist: 26 + k * 3, tilt: 11, up: -.98 - .06 * Math.abs(k), forward: .25 }, H: { nod: -24, turn: -22, tilt: -8 }, RA: R([1.75, -1.75, .15]), LA: L([-1.7, .1, -1 - .55 * k]),
		RL: k > 0 ? leg(12, -52, 8) : off(12, 44, 8, { up: .5, forward: .1 }), LL: k > 0 ? off(6, 48, 8, { up: .5, forward: .1 }) : leg(6, -52, 8) });
	clip('sin_arrasta', { len: 22, loop: true, leads: {} }, [[0, drag(1)], [6, over(drag(1), { RL: { raise: -8 }, LL: { raise: 12, up: 1.32 } })], [11, drag(-1)], [17, over(drag(-1), { RL: { raise: 12, up: 1.32 }, LL: { raise: -6 } })], [22, drag(1)]]);
	const tow = k => ({ T: { lean: 62 + k, twist: 26, tilt: 8, up: .05, forward: .3 }, H: { nod: -46, turn: -18, tilt: -4 }, RA: R([1.75, -1.3, -.2]), LA: L([-1.5, -.2, -2.1]), RL: off(6, -70 - k, 6, { up: .1 }), LL: off(2, -44 - k, 7, { up: .35 }) });
	clip('sin_arrasta_ar', { len: 24, loop: true, leads: {} }, [[0, tow(0)], [12, tow(4)], [24, tow(0)]]);
	// from behind him, along the ground and away: the whole arm like a sling
	const back = { T: { lean: 30, twist: 52, tilt: 12, up: -1.05, forward: .1 }, H: { nod: -18, turn: -42, tilt: -8 }, RA: R([1.8, -1.7, 1.0]), LA: L([-1.0, .2, -1.7]) };
	const mid = { T: { lean: 38, twist: 8, tilt: 6, up: -1.1, forward: .4 }, H: { nod: -24, turn: -6, tilt: -4 }, RA: R([2.0, -1.3, -1.7]), LA: L([-1.7, .3, -.7]) };
	const out = { T: { lean: 28, twist: -22, tilt: -3, up: -.72, forward: .8 }, H: { nod: -16, turn: 18, tilt: 2 }, RA: R([.35, .45, -3.1]), LA: L([-1.8, .3, .2]) };
	const over_ = { T: { lean: 24, twist: -44, tilt: -4, up: -.66, forward: .85 }, H: { nod: -14, turn: 38, tilt: 3 }, RA: R([-1.0, .9, -2.6]), LA: L([-1.75, .3, .5]) };
	const feet = { R: [[0, { x: .7, z: 1.1, yaw: 20 }], [4, { x: .7, z: 1.15, yaw: 22 }], [10, { x: .72, z: 1.4, yaw: 26 }], [14, { x: .72, z: 1.6, yaw: 26, y: .1 }], [30, { x: .72, z: 1.45, yaw: 26, y: .08 }], [44, { x: .73, z: 1, yaw: 28, y: .12 }], [54, home[0]], [60, home[0]]], L: [[0, { x: -.65, z: -1.0, yaw: 6 }], [30, { x: -.65, z: -1.0, yaw: 6 }], [42, { x: -.62, z: -.85, yaw: 4, y: .1 }], [50, home[1]], [60, home[1]]] };
	const sling = [[0, back], [4, over(back, { T: { twist: 58 } })], [9, mid], [14, out], [22, over_], [60, GUARD]];
	placed('sin_larga', 14, 60, sling, feet, { hold: 22 });
	const hang = p => over(arms(p), { T: { up: .05 }, RL: off(0, -40, 7, { up: .15 }), LL: off(0, 16, 7, { up: .55 }) });
	clip('sin_larga_ar', { hit: 14, len: 60, hold: 22, leads: { H: -1 } }, sling.map(([f, p]) => [f, f === 60 ? AFLOAT : hang(p)]));
	// or the head, first, into whatever was in the way
	const wall = { T: { lean: 24, twist: 46, tilt: -4, up: -.74, forward: .9 }, H: { nod: -14, turn: -36, tilt: 4 }, RA: R([.1, .9, -3.15]), LA: L([-1.8, .1, .5]) };
	placed('sin_parede', 6, 74, [[0, { T: { lean: 30, twist: 24, tilt: 8, up: -.95, forward: .3 }, H: { nod: -20, turn: -20, tilt: -6 }, RA: R([1.9, -.8, -1.3]), LA: L([-1.7, .1, -1]) }], [6, wall], [30, over(wall, { T: { lean: 27, up: -.8, forward: .95 }, H: { nod: -12, tilt: 12 } })], [74, GUARD]],
		{ R: [[0, { x: .7, z: .9, yaw: 18 }], [6, { x: .7, z: 1.5, yaw: 30 }], [34, { x: .7, z: 1.5, yaw: 30 }], [48, { x: .72, z: 1.1, yaw: 28, y: .12 }], [58, home[0]], [74, home[0]]], L: [[0, { x: -.62, z: -.6, yaw: 6 }], [6, { x: -.62, z: -1.35, yaw: 6 }], [44, { x: -.62, z: -1.35, yaw: 6 }], [54, { x: -.6, z: -1, yaw: 4, y: .1 }], [64, home[1]], [74, home[1]]] }, { hold: 30 });
}

// Quebra-defesa --------------------------------------------------------------------------------------------------------------
{
	const A = { x: .72, z: .95, yaw: 26 }, B = { x: -.6, z: -.8, yaw: 4 };
	// two fists that fall on the arms, one after the other, harder; what is left in front of him is a chest with nothing in the way
	const up1 = { T: { lean: -6, twist: -40, tilt: 7, up: -.2, forward: -.1 }, H: { nod: 6, turn: 34, tilt: -5 }, RA: R([1.45, 2.3, .15], .25), LA: L([-.9, .4, -1.7]) };
	const dn1 = { T: { lean: 34, twist: 34, tilt: -4, up: -.72, forward: .8 }, H: { nod: -22, turn: -28, tilt: 3 }, RA: R([-.1, -.15, -2.95], .2), LA: L([-1.75, .5, .25]) };
	const up2 = { T: { lean: -2, twist: 40, tilt: -7, up: -.22, forward: .15 }, H: { nod: 3, turn: -34, tilt: 5 }, RA: R([1.2, -.1, -1.5]), LA: L([-1.45, 2.35, .15], .25) };
	const dn2 = { T: { lean: 38, twist: -36, tilt: 4, up: -.82, forward: .95 }, H: { nod: -26, turn: 30, tilt: -3 }, RA: R([1.75, .5, .3]), LA: L([.1, -.35, -3.0], .2) };
	const load = { T: { lean: 20, twist: -58, tilt: 7, up: -.92, forward: -.05 }, H: { nod: -13, turn: 50, tilt: -5 }, RA: R([1.5, .1, 1.05]), LA: L([-.5, .5, -2.1]) };
	const hit = { T: { lean: 25, twist: 46, tilt: -5, up: -.72, forward: .95 }, H: { nod: -18, turn: -38, tilt: 5 }, RA: R([.05, .95, -3.6]), LA: L([-1.75, .1, .85]) };
	placed('sin_quebra1', 12, 46, [[0, GUARD], [7, up1], [9, over(up1, { T: { lean: -8 } })], [12, dn1], [16, over(dn1, { T: { lean: 38, twist: 38, up: -.8 }, RA: R([-.35, -.95, -2.7]) })], [46, GUARD]],
		{ R: [[0, home[0]], [8, A], [12, { x: .7, z: 1.2, yaw: 36 }], [30, { x: .72, z: 1.1, yaw: 32 }], [42, home[0]], [46, home[0]]], L: [[0, home[1]], [5, { x: -.6, z: -.75, yaw: 4, y: .12 }], [11, { x: -.6, z: -1.1, yaw: 4 }], [34, { x: -.6, z: -1.0, yaw: 4 }], [46, home[1]]] });
	placed('sin_quebra2', 10, 46, [[0, over(dn1, { T: { lean: 24, up: -.6 } })], [6, up2], [7, over(up2, { T: { lean: -4 } })], [10, dn2], [14, over(dn2, { T: { lean: 42, twist: -40, up: -.9 }, LA: L([.35, -1.15, -2.7]) })], [46, GUARD]],
		{ R: [[0, { x: .7, z: 1.2, yaw: 36 }], [4, { x: .66, z: .2, yaw: 14, y: .3 }], [9, { x: .62, z: -1.0, yaw: 4 }], [22, { x: .62, z: -.9, yaw: 4 }], [36, { x: .7, z: .4, yaw: 18, y: .16 }], [44, home[0]], [46, home[0]]], L: [[0, { x: -.6, z: -1.1, yaw: 4 }], [5, { x: -.64, z: .35, yaw: 16 }], [10, { x: -.66, z: 1.0, yaw: 34 }], [24, { x: -.66, z: 1.0, yaw: 34 }], [36, { x: -.62, z: -.2, yaw: 12, y: .16 }], [45, home[1]], [46, home[1]]] });
	placed('sin_quebra3', 14, 74, [[0, over(dn2, { T: { lean: 30, up: -.75 } })], [7, load], [10, over(load, { T: { twist: -64, up: -1.0, forward: -.12 }, RA: R([1.5, .05, 1.25]) })], [14, hit], [20, over(hit, { T: { lean: 27, twist: 51, forward: 1.0 }, H: { turn: -42 } })], [34, over(hit, { T: { lean: 26, twist: 48, up: -.76 }, RA: R([.15, .7, -3.4]) })], [74, GUARD]],
		{ R: [[0, { x: .62, z: -.9, yaw: 4 }], [4, { x: .7, z: .5, yaw: 16, y: .3 }], [8, { x: .72, z: 1.1, yaw: 26 }], [14, { x: .74, z: 1.35, yaw: 34 }], [36, { x: .74, z: 1.35, yaw: 34 }], [52, { x: .72, z: 1.1, yaw: 30, y: .14 }], [62, home[0]], [74, home[0]]], L: [[0, { x: -.66, z: 1, yaw: 34 }], [5, { x: -.62, z: -.2, yaw: 10, y: .3 }], [9, { x: -.6, z: -.8, yaw: 4, y: .16 }], [13, { x: -.64, z: -1.2, yaw: 4 }], [44, { x: -.64, z: -1.2, yaw: 4 }], [56, { x: -.6, z: -1, yaw: 3, y: .1 }], [66, home[1]], [74, home[1]]] }, { hold: 34 });
	const loose = p => over(arms(p), { T: { up: 0 }, RL: off(0, -42, 7, { up: .15 }), LL: off(0, 20, 7, { up: .55 }) });
	clip('sin_quebra1_ar', { hit: 12, len: 46, hold: 16, leads: { H: -1 } }, [[0, AFLOAT], [7, loose(up1)], [9, loose(over(up1, { T: { lean: -8 } }))], [12, loose(dn1)], [16, loose(over(dn1, { T: { lean: 38, twist: 38 } }))], [46, AFLOAT]]);
	clip('sin_quebra2_ar', { hit: 10, len: 46, hold: 14, leads: { H: -1 } }, [[0, loose(dn1)], [6, loose(up2)], [7, loose(over(up2, { T: { lean: -4 } }))], [10, loose(dn2)], [14, loose(over(dn2, { T: { lean: 42, twist: -40 } }))], [46, AFLOAT]]);
	clip('sin_quebra3_ar', { hit: 14, len: 74, hold: 34, leads: { H: -1 } }, [[0, loose(dn2)], [7, loose(load)], [10, loose(over(load, { T: { twist: -64 }, RA: R([1.5, .05, 1.25]) }))], [14, over(loose(hit), { RL: { raise: -58 } })], [20, over(loose(over(hit, { T: { twist: 52, forward: 1.0 } })), { RL: { raise: -60 } })], [34, loose(over(hit, { T: { lean: 27, twist: 48 } }))], [74, AFLOAT]]);
}

// Caçada -----------------------------------------------------------------------------------------------------------------------
{
	// the whole arm at somebody, and then the hand shuts
	const point = { T: { lean: 3, twist: 38, tilt: 0, up: -.16, forward: .1 }, H: { nod: 6, turn: -36, tilt: 4 }, RA: R([.55, 1.0, -2.95]), LA: { raise: 2, swing: 4, spread: 11 } };
	const shut = { T: { lean: 7, twist: 8, tilt: 2, up: -.24, forward: .1 }, H: { nod: 7, turn: -7, tilt: 8 }, RA: R([.95, .75, -1.7]), LA: { raise: 6, swing: 4, spread: 12 } };
	const body = [[0, GUARD], [10, over(point, { T: { twist: 26 }, RA: R([1.25, 1.0, -2.3]) })], [16, point], [24, over(point, { H: { tilt: 9 } })], [32, shut], [52, GUARD]];
	placed('sin_marca', 16, 52, body, { R: [[0, home[0]], [6, { x: .72, z: .3, yaw: 18, y: .14 }], [13, { x: .68, z: -.25, yaw: 8 }], [34, { x: .68, z: -.25, yaw: 8 }], [42, { x: .72, z: .4, yaw: 20, y: .12 }], [50, home[0]], [52, home[0]]], L: [[0, home[1]], [12, { x: -.62, z: .1, yaw: 14 }], [36, { x: -.62, z: .1, yaw: 14 }], [48, home[1]], [52, home[1]]] }, { hold: 24 });
	clip('sin_marca_ar', { hit: 16, len: 52, hold: 24, leads: {} }, body.map(([f, p]) => [f, f % 52 ? over(arms(p), { T: { up: 0 }, RL: off(4, -14, 6, { up: .05 }), LL: off(-2, 10, 6, { up: .4 }) }) : AFLOAT]));
	// the leap: hands and feet first, like something that has been waiting all day
	const spring = k => ({ T: { lean: 52 + k, twist: 4, tilt: 0, up: .1, forward: .2 }, H: { nod: -46, turn: -3 }, RA: R([1.35, .75 + .05 * k, -2.6], .25), LA: L([-1.35, .65 + .05 * k, -2.65], .25), RL: off(4, 22 + k, 10, { up: .95, forward: .1 }), LL: off(-2, -44 - k, 9, { up: .45 }) });
	clip('sin_salto', { len: 24, loop: true, leads: {} }, [[0, spring(0)], [12, spring(4)], [24, spring(0)]]);
	// on top of them: the left hand keeps the chest down, the right one goes up, and comes down
	const pin = { T: { lean: 44, twist: -24, tilt: 3, up: -1.35, forward: .7 }, H: { nod: -10, turn: 20, tilt: 0 }, RA: R([1.6, .5, -.2]), LA: L([-.35, -2.2, -2.55]) };
	const cock = { T: { lean: 26, twist: -52, tilt: 8, up: -1.15, forward: .55 }, H: { nod: 10, turn: 44, tilt: -4 }, RA: R([1.55, 1.6, .75], .15), LA: L([-.45, -1.95, -2.35]) };
	const down = { T: { lean: 56, twist: 24, tilt: -4, up: -1.55, forward: .85 }, H: { nod: -12, turn: -18, tilt: 3 }, RA: R([-.05, -2.35, -2.75]), LA: L([-1.55, -.7, -1.0]) };
	const kneel = { R: { x: .78, z: 1.45, yaw: 20, y: .08 }, L: { x: -.95, z: -1.35, yaw: 16 } };
	placed('sin_cai', 6, 84, [[0, over(pin, { T: { lean: 48, up: -.7 }, RA: R([1.4, .6, -1.9]), LA: L([-1.0, -.8, -2.6]) })], [6, pin], [14, over(pin, { T: { lean: 38, up: -1.28 } })], [21, cock], [26, over(cock, { T: { twist: -58, lean: 23 } })], [31, down], [36, over(down, { T: { lean: 58, up: -1.6 } })], [54, over(down, { T: { lean: 48, twist: 12, up: -1.4 }, H: { nod: -16, turn: -6, tilt: 10 } })], [84, GUARD]],
		{ R: [[0, { x: .75, z: .9, yaw: 20, y: .5 }], [6, kneel.R], [56, kneel.R], [70, { x: .74, z: 1.1, yaw: 26, y: .12 }], [80, home[0]], [84, home[0]]], L: [[0, { x: -.9, z: -.9, yaw: 16, y: .5 }], [6, kneel.L], [58, kneel.L], [70, { x: -.75, z: -1, yaw: 8, y: .12 }], [79, home[1]], [84, home[1]]] }, { hold: 40 });
	// up there: over them, and both heels between the shoulders
	const above = { T: { lean: -10, twist: -8, up: .35, forward: -.1 }, H: { nod: 26, turn: 6 }, RA: R([1.9, 1.5, -.7], .2), LA: L([-1.9, 1.5, -.7], .2), RL: off(0, 58, 6, { up: 1.35, forward: .1 }), LL: off(0, 62, 6, { up: 1.3, forward: .1 }) };
	const stamp = { T: { lean: -18, twist: -4, up: .1, forward: -.15 }, H: { nod: 32, turn: 3 }, RA: R([2.1, .9, .3]), LA: L([-2.1, .9, .3]), RL: off(0, 12, 4, { up: -.05, forward: .2 }), LL: off(0, 16, 4, { up: .05, forward: .2 }) };
	clip('sin_pisa_ar', { hit: 9, len: 58, hold: 18, leads: { H: -1 } }, [[0, over(above, { T: { lean: 14, up: .15 } })], [5, above], [6, over(above, { T: { up: .4 } })], [9, stamp], [18, over(stamp, { T: { lean: -14, up: 0 } })], [58, AFLOAT]]);
}

// Execução -----------------------------------------------------------------------------------------------------------------------
{
	// one hand on the throat; the other hangs: he does not need it
	const back = { T: { lean: 10, twist: -44, tilt: 5, up: -.5, forward: -.1 }, H: { nod: -4, turn: 38, tilt: -3 }, RA: R([1.75, .1, .3]), LA: L([-.8, .2, -1.7]) };
	const grip = { T: { lean: 17, twist: 40, tilt: -3, up: -.5, forward: .7 }, H: { nod: -10, turn: -34, tilt: 3 }, RA: R([.15, .95, -2.95]), LA: { raise: 0, swing: 4, spread: 14 } };
	const lift = { T: { lean: -7, twist: 30, tilt: -5, up: -.12, forward: .35 }, H: { nod: 2, turn: -26, tilt: 7 }, RA: R([.3, 2.05, -2.6], .3), LA: { raise: -4, swing: 0, spread: 12 } };
	placed('sin_agarra', 10, 60, [[0, GUARD], [5, back], [10, grip], [14, over(grip, { T: { lean: 18, up: -.6 } })], [30, lift], [44, over(lift, { H: { tilt: 11 } })], [60, over(lift, { T: { up: -.14 }, H: { tilt: 9 } })]],
		{ R: [[0, home[0]], [6, { x: .72, z: 1, yaw: 26 }], [10, { x: .7, z: 1.3, yaw: 34 }], [30, { x: .7, z: 1.0, yaw: 26 }], [60, { x: .7, z: 1.0, yaw: 26 }]], L: [[0, home[1]], [4, { x: -.6, z: -.7, yaw: 4, y: .12 }], [9, { x: -.6, z: -1.05, yaw: 4 }], [60, { x: -.6, z: -1.05, yaw: 4 }]] }, { hold: 60 });
	const hung = (p, k = 0) => over(arms(p), { T: { up: .05 }, RL: off(8, -10 - k, 5, { up: 0 }), LL: off(2, 22 - k, 6, { up: .5 }) });
	clip('sin_agarra_ar', { hit: 10, len: 60, hold: 60, leads: {} }, [[0, AFLOAT], [5, over(hung(back), { RL: { raise: -44 } })], [10, over(hung(grip), { RL: { raise: -50 } })], [30, hung(lift)], [60, hung(over(lift, { H: { tilt: 9 } }))]]);
	// straight up, looking at them all the way
	const rise = k => hung({ T: { lean: 4 + k * .5, twist: 28, tilt: -4 }, H: { nod: -6, turn: -24, tilt: 5 }, RA: R([.35, 2.1, -2.45], .3), LA: { raise: -10 - k, swing: 0, spread: 13 } }, k);
	clip('sin_subida', { len: 28, loop: true, leads: {} }, [[0, rise(0)], [14, rise(5)], [28, rise(0)]]);
	// over the head and down
	const over1 = { T: { lean: -26, twist: 10, tilt: -4, up: .1, forward: -.2 }, H: { nod: 10, turn: -8, tilt: 0 }, RA: R([1.0, 2.95, 1.1], .5), LA: L([-1.4, .9, -1.75]) };
	const cast = { T: { lean: 60, twist: 30, tilt: -4, up: -.1, forward: .75 }, H: { nod: -30, turn: -20 }, RA: R([.35, -1.9, -2.9]), LA: L([-1.7, .2, .7]) };
	const legs = (p, r, l, u) => over(arms(p), { RL: off(6, r, 7, { up: .15 }), LL: off(2, l, 7, { up: u }) });
	clip('sin_arremessa', { hit: 16, len: 64, hold: 26, leads: { H: -2 } }, [[0, rise(0)], [9, legs(over1, -40, 6, .4)], [12, legs(over(over1, { T: { lean: -32 } }), -44, 4, .4)], [16, legs(cast, 20, -36, .15)], [26, legs(over(cast, { T: { lean: 66, twist: 36 } }), 26, -44, .1)], [64, AFLOAT]]);
	// after them, feet first
	const fall = k => ({ T: { lean: -8 + k * .6, twist: -6, up: .1 }, H: { nod: 32, turn: 4 }, RA: R([2.15, 1.5 + .05 * k, .25], .2), LA: L([-2.15, 1.6 - .05 * k, .15], .2), RL: off(0, 6, 4, { up: 0, forward: .15 }), LL: off(0, 34 + k, 5, { up: .75, forward: .1 }) });
	clip('sin_mergulho', { len: 20, loop: true, leads: {} }, [[0, fall(0)], [10, fall(4)], [20, fall(0)]]);
	// and both of them are in the street
	const land = { T: { lean: 40, twist: 8, tilt: 0, up: -1.45, forward: .35 }, H: { nod: -6, turn: -6, tilt: 0 }, RA: R([1.9, -.2, .7]), LA: L([-.9, -1.9, -1.9]) };
	const stood = { T: { lean: 5, twist: -14, tilt: 1, up: -.16 }, H: { nod: 26, turn: 10, tilt: 7 }, RA: { raise: 3, swing: 0, spread: 11 }, LA: { raise: 8, swing: 4, spread: 11 } };
	const P = { R: { x: .85, z: .75, yaw: 22 }, L: { x: -.8, z: -.95, yaw: 10 } };
	placed('sin_pisa', 4, 128, [[0, over(land, { T: { lean: 12, up: -.35 }, RA: R([2.1, 1.0, .3]), LA: L([-1.9, .7, -.5]) })], [4, land], [9, over(land, { T: { lean: 46, up: -1.62 } })], [40, over(land, { T: { lean: 42, up: -1.5 }, H: { nod: -12, tilt: 5 } })], [78, stood], [104, over(stood, { H: { tilt: 10 } })], [128, GUARD]],
		{ R: [[0, { ...P.R, y: .3 }], [4, P.R], [104, P.R], [116, { x: .78, z: .8, yaw: 26, y: .08 }], [124, home[0]], [128, home[0]]], L: [[0, { ...P.L, y: .3 }], [4, P.L], [50, P.L], [64, { x: -.68, z: -.7, yaw: 6, y: .12 }], [74, { x: -.6, z: -.45, yaw: 3 }], [112, { x: -.6, z: -.5, yaw: 3 }], [124, home[1]], [128, home[1]]] }, { hold: 40 });
}

// Whoever he holds --------------------------------------------------------------------------------------------------------------
{
	// face down behind him: the arms trail, the legs still try
	const face = k => ({ T: { lean: 2, twist: 4 * k }, H: { nod: -14, turn: -10 }, RA: { raise: -8 + 6 * k, spread: 30, swing: 0 }, LA: { raise: -6 - 6 * k, spread: 26, swing: 0 }, RL: { raise: -6 + 10 * k, spread: 6 }, LL: { raise: -4 - 12 * k, spread: 7 } });
	clip('sin_arrastado', { len: 22, loop: true, leads: {} }, [[0, face(1)], [11, face(-1)], [22, face(1)]]);
	// by the throat: both hands on that arm, the feet looking for something
	const choke = k => ({ T: { lean: -4, twist: 3 * k }, H: { nod: -16, turn: 4 * k, tilt: 3 }, RA: { raise: 142, swing: 34, forward: .1, up: .15 }, LA: { raise: 138 + 4 * k, swing: 36, forward: .1, up: .15 }, RL: { raise: 14 + 18 * k, spread: 5, up: .1 + .15 * Math.max(k, 0) }, LL: { raise: 10 - 20 * k, spread: 5, up: .1 + .15 * Math.max(-k, 0) } });
	clip('sin_suspenso', { len: 40, loop: true, leads: {} }, [[0, choke(1)], [20, choke(-1)], [40, choke(1)]]);
}

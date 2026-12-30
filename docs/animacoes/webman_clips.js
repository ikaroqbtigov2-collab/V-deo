// Web-Man's moves: never square on, never in one place. Low, side-on, folded like a spring, and most of what he does leaves the
// floor. Made with golpe.js: a load, four frames, a pose that is held, and home. Standing, the guard and the combo on the street are
// in webman_m1.js. In a flip everything is said from the chest (`flip`), so it turns as one piece.
import { move, chain, but, breath, under, other, air } from './golpe.js';
import { trunk } from './passo.js';
import { mirror } from './briga_clips.js';
import { CLIPS as M1, GUARD, jab, jab2, cross, cross2 } from './webman_m1.js';
export const CLIPS = { ...M1 };
const clip = (id, o, keys) => { CLIPS[id] = move({ late: {}, ...o }, keys); };

// somewhere in a turn: `lean` degrees over, legs { r, l } and arms { RA, LA } from the chest
const HUG = { RA: { c: [[.78, -.95, -1.25], [1.5, .5, -.28]] }, LA: { c: [[-.78, -.95, -1.25], [-1.5, .5, -.28]] } }, WIDE = { RA: { c: [[2.35, -.15, -.45], [1.35, .95, .2]] }, LA: { c: [[-2.35, -.15, -.45], [-1.35, .95, .2]] } };
const TUCK = [[.46, -1.75, -1.1], .85], LONG = [[.42, -3, .1], 0];
const flip = (lean, up, forward, r, l, arms, nod = 8, more = {}) => { const S = { yaw: 0, into: lean, up, forward }; return { T: { twist: 0, lean, tilt: 0, up, forward }, H: { nod, turn: 0 }, ...arms, R: under(S, r[0], { yaw: 3, toes: 1, knee: r[1] }), L: under(S, [-l[0][0], l[0][1], l[0][2]], { yaw: 3, toes: 1, knee: l[1] }), ...more }; };
const turns = (p, k) => { const t = trunk(p.T); return { ...p, T: { ...t, lean: t.lean + 360 * k } }; }; // the same pose after k somersaults

// Off the floor and not swinging: small, one knee up, a hand where the next line goes.
const AIR = air({ T: { yaw: -24, into: 12, up: 0 }, H: [-2, -2, 0], RA: [[1.3, 1.12, -1.45], [1.55, .05, .18]], LA: [[-.8, -.28, -1.98], [-1.42, -.38, -.08]] }, [.55, -2.65, .95], [-.55, -1.9, -.6], 0, [.1, .75]);
clip('web_ar_guarda', { len: 60, loop: true, late: { H: 2, LA: 3 }, more: breath(60, 1, .8), every: 4 }, [[0, AIR], [30, but(AIR, { T: { yaw: 4, into: 3 }, RA: [[1.34, 1.02, -1.5], [1.56, -.05, .12]], LA: [[-.84, -.18, -1.98], [-1.44, -.32, -.1]], R: { z: .12, y: .06 }, L: { y: .14 } })], [60, AIR]]);

// The combo in the air ---------------------------------------------------------------------------------------------------
const fly = (p, k = .4) => air(p, [.52, -2.75, .85], [-.52, -2.0, -.55], k, [.08, .75]), flyR = (p, k = .4) => air(p, [.52, -2.0, -.55], [-.52, -2.75, .85], k, [.75, .08]);
// a leg straight out at them, the chest falling away from it: the right one
const side = (up, sole, stand) => ({ T: { yaw: 86, into: -36, up, forward: .75 }, H: [6, 2, 8], RA: [[.25, up - .75, -.55], [.62, up + .95, .42]], LA: [[-1.55, up + .15, .85], [-.35, up + .9, 2.3]], R: { x: .05, z: -3.55, y: sole, yaw: 84, toes: 1 }, L: stand });
const chamber = (up, stand) => ({ T: { yaw: 58, into: -8, up, forward: .15 }, H: [0, -2, 0], RA: [[.55, up + .35, -1.75], [1.15, up - .35, .0]], LA: [[-1.25, up + .5, -.7], [-1.05, up - .1, 1.15]], R: { x: .3, z: -1.35, y: 1.9 + up, yaw: 20, knee: 1.05 }, L: stand });
{
	const L = { x: -.45, z: .15, y: 1.05, yaw: 20, knee: .75 };
	// folds up and goes through under them; the hands catch a leg on the way
	const reach = { RA: { c: [[.95, 2.95, -.55], [1.4, 1.08, -.05]] }, LA: { c: [[-.95, 2.95, -.55], [-1.4, 1.08, -.05]] } };
	const heels = k => flip(188 + k, .75, .3, [[.4, -2.85, .05], 0], [[.4, -2.7, -.25], .1], { RA: { c: [[1.75, 1.95, .35], [1.3, .15, .6]] }, LA: { c: [[-1.75, 1.95, .35], [-1.3, .15, .6]] } }, -16);
	// one movement: the right hand, a leg straight out, under them head first, and from there, upside down, both heels up through the chin
	chain(CLIPS, [[0, AIR], [3, fly({ ...cross, T: { yaw: -54, into: 5, up: -.4, forward: .1 }, RA: [[1.35, .5, .1], [.85, .2, 1.95]], LA: [[-.4, .4, -2.05], [-.95, -.2, -.45]] })],
		[8, fly(but(cross, { T: { yaw: -30, forward: -.1 }, RA: [[.05, .62, -3.3], [.55, .5, -1.4]], LA: [[-1.35, .55, -.7], [-1.05, .1, 1.15]] }))], [12, fly(cross2)], [21, but(chamber(.05, L), { T: { yaw: 14 } })], [27, side(.05, 2.95, L)], [31, but(side(.05, 2.95, L), { T: { yaw: 6, into: -4, forward: .1 }, R: { z: -.12 } })],
		[38, flip(18, -.05, .1, TUCK, [[.46, -2.4, .2], .3], HUG)], [46, flip(82, -.5, .5, [[.5, -2.95, .35], 0], [[.45, -2.55, -.5], .3], reach, -40)], [51, flip(114, -.5, .5, [[.5, -2.95, .45], 0], [[.45, -2.4, -.6], .4], reach, -30)],
		[62, flip(150, -.35, .25, TUCK, TUCK, HUG, -10)], [71, heels(0)], [76, heels(16)], [85, flip(252, .5, .1, [[.44, -2.3, -.6], .4], [[.46, -2.1, -.7], .5], WIDE, 6)], [97, flip(318, .2, 0, TUCK, [[.46, -2.0, -.8], .7], HUG, 14)], [119, turns(AIR, 1)]],
		[{ id: 'web_ar_soco', at: 8, hit: 8, len: 40, hold: 18, home: AIR }, { id: 'web_ar_lado', at: 27, hit: 8, len: 42, hold: 18, home: AIR }, { id: 'web_ar_passa', at: 46, hit: 8, len: 46, hold: 12, home: turns(AIR, 1) }, { id: 'web_ar_sobe', at: 71, hit: 14, len: 62, hold: 24 }]);
}

// The heavy ones: once round and the sole goes through the guard; in the air the heel comes down from over the head.
{
	const L = { x: -.3, z: .2, yaw: 60, knee: .1, toes: .5 }, low = but(GUARD, { T: { up: -.35, yaw: -14 } });
	clip('web_quebra', { hit: 18, len: 72, hold: 32, fast: 24, late: {}, spin: [[0, 0], [3, -8], [18, 352], [24, 364], [72, 360]] }, [[0, GUARD], [5, low], [10, { ...low, T: { yaw: -10, into: 6, up: -.5, forward: .15 }, R: { x: .42, z: .4, y: .5, yaw: 6, knee: .4 }, L: { x: -.35, z: 0, yaw: 6, knee: .2 } }], [14, chamber(-.35, L)], [18, side(-.22, 2.85, L)], [32, but(side(-.22, 2.85, L), { T: { into: -4, forward: .06 }, R: { z: -.08 } })], [46, but(GUARD, { T: { yaw: 50, up: -.15 }, R: { z: -1.3 } })], [72, GUARD]]);
	const up = { T: { yaw: 16, into: -20, up: .15, forward: 0 }, H: [0, -10, 0], RA: [[2.05, .3, -.35], [1.35, .7, 1.5]], LA: [[-1.9, 1.05, -.75], [-1.4, .05, .85]], R: { x: .35, z: -1.35, y: 4.35, yaw: 2, knee: .1 }, L: { x: -.42, z: .55, y: .35, yaw: 6, knee: .1 } };
	const down = { T: { yaw: 26, into: 26, up: .02, forward: .5 }, H: [0, -26, 0], RA: [[1.95, .25, .5], [1.2, .55, -1.25]], LA: [[-1.75, .85, -1.1], [-1.35, .4, .82]], R: { x: .3, z: -2.35, y: .75, yaw: 2 }, L: { x: -.42, z: 1.15, y: .85, yaw: 6, knee: .2 } };
	clip('web_ar_desce', { hit: 16, len: 62, hold: 28 }, [[0, AIR], [6, { ...up, T: { yaw: 6, into: 4, up: .1 }, R: { x: .4, z: -1.35, y: 2.2, yaw: 3, knee: .8 } }], [11, up], [13, but(up, { T: { into: -4 }, R: { y: .1 } })], [16, down], [28, but(down, { T: { into: 4 }, R: { y: -.15, z: .15 } })], [62, AIR]]);
}

// Dança aracnídea --------------------------------------------------------------------------------------------------------
{
	// out of the line, low, and already in front of them
	clip('web_passo', { len: 26, fast: 26 }, [[0, GUARD], [8, { T: { yaw: -14, into: 26, side: 16, up: -1.02, right: .25, forward: .2 }, H: [-4, -2, 6], RA: [[1.45, -1.75, -.85], [1.62, -.55, .72]], LA: [[-.35, -.25, -2.1], [-.95, -.95, -.35]], R: { x: 1.15, z: -.1, yaw: 20, knee: .4 }, L: { x: -.55, z: .75, y: .12, yaw: 6, knee: .25 } }], [16, { T: { yaw: 22, into: 24, side: -6, up: -.9, forward: .3 }, H: [0, -2, -3], RA: [[.55, .0, -2.05], [1.15, -.75, -.25]], LA: [[-1.5, -1.0, -.35], [-1.35, -.3, 1.5]], R: { x: .45, z: -.7, yaw: 8, knee: .4 }, L: { x: -.45, z: .95, y: .05, yaw: 12, knee: .2 } }], [26, GUARD]]);
	// two to the ribs, one from each side
	const rib = { T: { yaw: -56, into: 20, up: -.66, forward: .5 }, H: [0, 2, 3], LA: [[.72, -.12, -2.65], [-1.05, -.2, -1.72]], RA: [[1.15, .5, -.35], [1.15, -.4, 1.42]], L: { x: -.34, z: -.95, yaw: 6, knee: .38 }, R: { x: .36, z: 1.0, yaw: 14, knee: .1 } }, rib2 = other(rib), wind = { ...but(rib2, { T: { yaw: -6, forward: -.2 } }), LA: [[-1.85, -.15, .1], [-.95, .05, 1.85]], RA: [[.85, .45, -1.75], [1.42, -.62, -.1]] };
	const two = (id, len, home, k) => clip(id, { hit: 5, len, hold: 20, fast: 18 }, [[0, k(wind, 1)], [2, k(but(wind, { T: { yaw: 4 } }), 1)], [5, k(rib, 0)], [8, k(but(rib, { T: { yaw: -4 }, RA: [[1.5, -.1, .35], [.95, .05, 2.0]] }), 0)], [12, k(rib2, 1)], [21, k(but(rib2, { T: { yaw: 5, forward: .06 } }), 1)], [len, home]]);
	two('web_dois', 38, GUARD, p => p); two('web_ar_dois', 36, AIR, (p, r) => r ? flyR(p, .7) : fly(p, .7));
	// one hand on the street and the rest of him goes over it: the foot comes round at head height
	const plant = { T: { yaw: 64, into: -46, up: -.95, forward: -.1 }, H: [0, 2, 10], LA: [[-.5, -2.95, 1.35], [-.75, -1.05, .75]], RA: [[.6, .1, -.65], [.95, .6, 1.25]], R: { x: .3, z: -1.35, y: 1.6, yaw: 20, knee: .9 }, L: { x: -.35, z: .1, yaw: 50, knee: .15 } };
	const wheel = { T: { yaw: 88, into: -98, up: -.62, forward: .25 }, H: [0, 0, 30], LA: [[-.1, -2.98, 1.15], [-.05, -1.0, 1.05]], RA: [[1.1, .95, .15], [.25, 1.15, 1.9]], R: { x: .05, z: -3.05, y: 4.35, yaw: 84, toes: 1 }, L: { x: -.1, z: -1.65, y: 1.35, yaw: 60, knee: .8 } };
	clip('web_mao', { soft: { T: 1.6, H: 5 }, sharp: 0, hit: 12, len: 46, hold: 22 }, [[0, GUARD], [6, plant], [12, wheel], [22, but(wheel, { T: { into: -4 }, R: { y: .12 } })], [33, { ...plant, R: { x: .45, z: -.35, yaw: 14, knee: .35 }, T: { yaw: 40, into: 4, up: -1.0 }, LA: [[-1.2, -2.0, .1], [-1.35, -.55, 1.45]] }], [46, GUARD]]);
	// off the street with the knee in front
	const crouch = but(GUARD, { T: { yaw: 6, into: 8, up: -.6 }, RA: [[1.5, -1.55, .55], [1.25, -.25, 2.05]], LA: [[-1.45, -1.75, .3], [-1.35, -.4, 1.75]] });
	const knee = { T: { yaw: 26, into: -14, up: .85, forward: .85 }, H: [0, -12, 0], RA: [[1.35, .55, -1.35], [1.5, .35, .62]], LA: [[-.75, 1.55, -2.35], [-1.3, .85, -.58]], R: { x: .28, z: -1.75, y: 2.2, yaw: 2, knee: 1.5 }, L: { x: -.35, z: .7, y: .75, yaw: 8 } };
	const grab = { T: { yaw: -20, into: 10, up: .1 }, H: [0, -4, 0], RA: [[.9, .85, -2.3], [1.48, .2, -.5]], LA: [[-.8, .95, -2.55], [-1.3, .25, -.75]] };
	const drop = but(GUARD, { T: { yaw: 30, up: -.45, into: 6 } });
	clip('web_joelho', { hit: 11, len: 52, hold: 22, fast: 16 }, [[0, GUARD], [5, crouch], [7, but(crouch, { T: { up: -.05 } })], [11, knee], [21, but(knee, { T: { into: -3, up: .08 } })], [33, drop], [52, GUARD]]);
	const flat = p => ({ ...p, T: { ...p.T, up: p.T.up - .75 }, RA: p.RA.map(([x, y, z]) => [x, y - .75, z]), LA: p.LA.map(([x, y, z]) => [x, y - .75, z]), R: { ...p.R, y: p.R.y - .75 }, L: { ...p.L, y: p.L.y - .7 } });
	clip('web_ar_joelho', { hit: 9, len: 42, hold: 20 }, [[0, AIR], [5, fly(grab, 0)], [9, flat(knee)], [19, flat(but(knee, { T: { into: -3 } }))], [42, AIR]]);
	// both soles on the chest, and away
	const kick = k => flip(-58 - k, .05, .7, [[.44, -3.05, -.1], 0], [[.44, -3.05, -.1], 0], { RA: { c: [[2.1, -.35, .75], [1.3, 1.05, .2]] }, LA: { c: [[-2.1, -.35, .75], [-1.3, 1.05, .2]] } }, 42);
	clip('web_ar_empurra', { hit: 11, len: 58, hold: 18, late: {}, fast: 42 }, [[0, AIR], [6, flip(-14, .1, .1, TUCK, TUCK, HUG, 14)], [8, flip(-24, .1, .1, TUCK, TUCK, HUG, 20)], [11, kick(0)], [17, kick(6)], [28, flip(-196, .35, 0, TUCK, TUCK, HUG, 14)], [40, flip(-318, .15, 0, [[.46, -2.4, .1], .4], TUCK, WIDE, 4)], [58, turns(AIR, -1)]]);
}

// Webs: out of both wrists, the yank, round them on the line, the one that sends them -------------------------------------
const up = (p, k = .6) => air(p, [.55, -2.65, .85], [-.55, -2.1, -.5], k, [.1, .65]);
const LOWS = { R: { x: .72, z: .85, yaw: 22, knee: .3 }, L: { x: -.55, z: -.95, yaw: 6, knee: .45 } }; // the wide low stance of the webs
const both = (home, rest, id, k, keys, len, o) => { clip(id, { len, ...o }, keys(GUARD, p => p)); clip(id + '_ar', { len, ...o }, keys(AIR, up)); };
{
	const load = { T: { yaw: -6, into: 20, up: -.8, forward: -.1 }, H: [0, -2, 0], RA: [[1.5, -.65, -.05], [1.35, .15, 1.75]], LA: [[-1.5, -.65, -.05], [-1.35, .15, 1.75]], ...LOWS }, shoot = { T: { yaw: 0, into: 14, up: -.66, forward: .45 }, H: [0, -2, 0], RA: [[.72, .42, -3.2], [1.28, .22, -1.3]], LA: [[-.72, .32, -3.2], [-1.28, .12, -1.3]], ...LOWS };
	both(0, 0, 'web_duas', 0, (home, k) => [[0, home], [4, k(load)], [5, k(but(load, { T: { up: -.05 } }))], [9, k(shoot)], [27, k(but(shoot, { T: { into: -8, forward: -.2 }, RA: [[.7, .4, -2.95], [1.3, .1, -1.08]], LA: [[-.7, .3, -2.95], [-1.3, 0, -1.08]] }))], [50, home]], 50, { hit: 9, hold: 27 });
	// round them on the line: the back to where he is going, both hands on it, the legs trailing outside
	const ride = k => ({ T: { twist: 14, lean: 52 + k, tilt: 22, up: .3, forward: 0 }, H: [22, -4, -6], RA: { c: [[.35, 2.15, -1.35], [1.25, .75, -.25]] }, LA: { c: [[-.35, 2.75, -1.2], [-1.25, 1.25, -.25]] }, R: under({ yaw: 14, into: 52 + k, side: 8, up: .3 }, [.5, -2.95, .55 + .03 * k], { yaw: 4 }), L: under({ yaw: 14, into: 52 + k, side: 8, up: .3 }, [-.55, -2.2, -.35], { yaw: 4, knee: .55 }) });
	clip('web_roda', { len: 24, loop: true, late: {} }, [[0, ride(0)], [12, ride(5)], [24, ride(0)]]);
	// out of the turn: the leg goes through
	const L = { x: -.3, z: .15, yaw: 60, knee: .1, toes: .5 };
	clip('web_longe', { hit: 10, len: 56, hold: 22 }, [[0, but(GUARD, { T: { yaw: 40 } })], [6, chamber(-.35, L)], [10, side(-.22, 2.95, L)], [21, but(side(-.22, 2.95, L), { T: { into: -4, forward: .08 }, R: { z: -.1 } })], [36, but(GUARD, { T: { yaw: 50, up: -.2 }, R: { z: -1.2 } })], [56, GUARD]]);
	// two in a row, one leg and then the other
	const F = { x: -.45, z: .15, y: 1.05, yaw: 20, knee: .75 }, one = side(.05, 2.95, F), two = other(one);
	clip('web_ar_chutes', { hit: 7, len: 50, hold: 27, fast: 24 }, [[0, AIR], [3, chamber(.05, F)], [7, one], [10, but(one, { T: { into: 3 } })], [14, other(but(chamber(.05, F), { T: { yaw: -30 } }))], [17, two], [28, but(two, { T: { into: -4, forward: .06 }, L: { z: -.08 } })], [50, AIR]]);
	// lets go of the line: one leg out in front of everything, the other one folded under it
	const lance = k => ({ T: { yaw: 24, into: -48 - k, up: .05, forward: .35 }, H: [4, 0, 0], RA: [[1.75, -.85, 1.35], [1.35, .35, .1]], LA: [[-2.35, .55, .25], [-1.1, .7, 1.75]], R: { x: .15, z: -3.45, y: 2.35, yaw: 4 }, L: { x: -.45, z: -1.35, y: 1.7, yaw: 6, knee: 1.05 } });
	clip('web_voadora', { len: 24, loop: true, late: {} }, [[0, lance(0)], [12, lance(4)], [24, lance(0)]]);
	const T = { T: { forward: .55 }, R: { z: -.55 }, L: { z: -.55 } };
	clip('web_voadora_bate', { hit: 4, len: 62, hold: 14, late: {}, fast: 46 }, [[0, lance(0)], [4, but(lance(0), T)], [14, but(but(lance(6), T), { T: { forward: -.15, up: -.05 }, R: { z: .1 } })], [27, flip(-176, .4, .1, TUCK, TUCK, HUG, 14)], [42, flip(-318, .15, 0, [[.46, -2.4, .1], .4], TUCK, WIDE, 4)], [62, turns(AIR, -1)]]);
	// knee to the face of somebody who is coming on the line
	const pull = { T: { yaw: -30, into: -4, up: -.6, forward: -.35 }, H: [0, -4, 0], RA: [[.75, -.55, -1.35], [1.5, -.7, .5]], LA: [[-.55, -.35, -1.75], [-1.35, -.65, .05]], R: { x: .62, z: .95, yaw: 18, knee: .15 }, L: { x: -.5, z: -.65, yaw: 6, knee: .35 } };
	const meet = { T: { yaw: 30, into: -6, up: -.08, forward: .8 }, H: [0, -12, 0], RA: [[.95, -.35, -2.2], [1.4, .3, -.45]], LA: [[-1.45, -.65, -.6], [-1.35, .35, 1.1]], R: { x: .28, z: -1.75, y: 1.6, yaw: 2, knee: 1.5 }, L: { x: -.32, z: -.05, yaw: 12, knee: .05 } };
	clip('web_joelhada', { hit: 7, len: 40, hold: 18 }, [[0, pull], [3, but(pull, { T: { forward: -.05 } })], [7, meet], [17, but(meet, { T: { into: -3, forward: .06 } })], [40, GUARD]]);
}
// Emboscada: one hand up, and the line takes him; over the top, the heel, the fist
{
	const aim = { T: { yaw: 30, into: -8, up: -.7 }, H: [0, 34, 0], RA: [[1.05, 2.3, -1.1], [1.35, .42, -.45]], LA: [[-1.6, -1.15, .4], [-1.35, .4, 1.55]], R: { x: .6, z: -.2, yaw: 10, knee: .3 }, L: { x: -.6, z: .75, yaw: 14, knee: .15 } };
	const risen = (y, k) => air({ T: { yaw: 14, into: 4 + k, up: y }, H: [0, 26, 0], RA: [[1.0, 2.95 + y, -.6], [1.32, 1.02 + y, -.15]], LA: [[-.9, 2.35 + y, -.75], [-1.32, .5 + y, -.1]] }, [.46, -3, .35], [-.5, -2.0, -.5], 0, [0, .65]);
	clip('web_cima', { hit: 7, len: 34, hold: 20 }, [[0, GUARD], [4, but(GUARD, { T: { yaw: 14, up: -.4 }, RA: [[1.5, -1.0, -.6], [1.5, -.2, 1.2]] })], [7, aim], [12, but(aim, { T: { up: -.12 } })], [20, risen(.2, 0)], [34, risen(.3, 3)]]);
	const ahead = air({ T: { yaw: 34, into: 6, up: 0 }, H: [0, 4, 0], RA: [[.5, 1.0, -3.0], [.95, .62, -1.08]], LA: [[-1.75, -.35, .95], [-1.0, .6, 2.2]] }, [.52, -2.75, .85], [-.52, -2.05, -.45], 0, [.05, .7]);
	const drawn = { T: { twist: 10, lean: 46, tilt: 0, up: 0, forward: .2 }, H: [0, 0, 0], RA: [[.55, .75, -3.35], [1.2, .5, -1.4]], LA: [[-.65, .35, -3.0], [-1.3, .1, -1.12]], R: under({ into: 46, forward: .2 }, [.46, -3, .2], { yaw: 3 }), L: under({ into: 46, forward: .2 }, [-.5, -2.35, -.2], { yaw: 3, knee: .5 }) };
	clip('web_lado', { hit: 7, len: 34, hold: 20 }, [[0, AIR], [4, but(AIR, { T: { yaw: -14 }, RA: [[1.65, .15, .15], [1.05, .45, 2.05]] })], [7, ahead], [13, ahead], [21, drawn], [34, but(drawn, { T: { into: 3 } })]]);
	const HEEL = [[.36, -.35, -2.25], .15]; // the leg already up for the heel that follows
	clip('web_sobre', { len: 30, hold: 24, late: {}, fast: 30 }, [[0, flip(16, .3, 0, [[.46, -2.9, .4], 0], TUCK, { RA: { c: [[1.0, 2.75, -.75], [1.35, .85, -.25]] }, LA: { c: [[-1.0, 2.35, -1.0], [-1.35, .55, -.2]] } }, -10)], [8, flip(104, .35, 0, TUCK, TUCK, HUG, 24)], [16, flip(218, .35, 0, TUCK, TUCK, HUG, 24)], [24, flip(322, .25, 0, [[.4, -1.1, -1.9], .6], [[.46, -2.4, -.2], .4], WIDE, 6)], [30, flip(348, .2, 0, HEEL, [[.46, -2.9, .1], .1], WIDE, 0)]]);
	const down = { T: { yaw: 14, into: 26, up: .02, forward: .5 }, H: [0, -24, 0], RA: [[2.0, .3, .35], [1.25, .55, -1.2]], LA: [[-1.95, .35, .2], [-1.25, .55, -1.25]], R: { x: .3, z: -2.25, y: .75, yaw: 2 }, L: { x: -.42, z: 1.1, y: .8, yaw: 6, knee: .2 } };
	const land = but(GUARD, { T: { yaw: 40, up: -.65, into: 14 }, RA: [[1.35, -2.0, -.6], [1.5, -.5, .72]], LA: [[-1.35, -1.6, -1.1], [-1.5, -.45, .45]] });
	clip('web_calcanhar', { hit: 8, len: 44, hold: 13 }, [[0, flip(-12, .2, 0, HEEL, [[.46, -2.9, .1], .1], WIDE, 0)], [4, flip(-20, .25, 0, [[.36, .1, -2.35], .1], [[.46, -2.9, .1], .1], WIDE, 0)], [8, down], [13, but(down, { T: { into: 4, up: -.1 }, R: { y: -.3, z: .1 } })], [22, land], [30, but(land, { T: { up: -.04 } })], [44, GUARD]]);
	// from far away: the whole body behind one fist
	const coil = { T: { yaw: -70, into: 10, up: -.95, forward: -.15 }, H: [0, -2, 0], RA: [[1.5, .05, .75], [.65, .0, 2.55]], LA: [[-.2, .35, -2.15], [-.8, -.5, -.42]], L: { x: -.42, z: -.75, yaw: 6, knee: .42 }, R: { x: .52, z: 1.25, yaw: 22, knee: .12 } };
	const far = but(cross, { T: { yaw: 6, into: 6, up: -.22, forward: .5 }, RA: [[-.05, .2, -4.0], [.32, .3, -2.03]], R: { z: -.45, knee: .15 }, L: { z: .55 } });
	clip('web_soco_longe', { hit: 11, len: 58, hold: 23 }, [[0, but(GUARD, { T: { up: -.4 } })], [6, coil], [8, but(coil, { T: { yaw: -4 } })], [11, far], [23, but(far, { T: { yaw: 4, forward: .08 } })], [58, GUARD]]);
}
// Teia sem fim ---------------------------------------------------------------------------------------------------------
{
	// one hand and then the other, as fast as they go
	const shot = { T: { yaw: 34, into: 14, up: -.7, forward: .35 }, H: [0, -2, 0], RA: [[.3, .45, -3.35], [.82, .22, -1.44]], LA: [[-1.0, -.25, -.95], [-1.3, -.35, 1.02]], ...LOWS }, shot2 = { ...other(shot), ...LOWS };
	const loop = (id, k) => clip(id, { len: 20, loop: true, late: {}, every: 1 }, [[0, k(shot)], [4, k(but(shot, { T: { yaw: 2 } }))], [10, k(shot2)], [14, k(but(shot2, { T: { yaw: -2 } }))], [20, k(shot)]]);
	loop('web_rajada', p => p); loop('web_rajada_ar', up);
	// everything at once, over the shoulder
	const hold = { T: { yaw: -30, into: 24, up: -.7, forward: .35 }, H: [0, -2, 0], RA: [[.45, -.1, -2.75], [1.25, -.5, -.95]], LA: [[-.2, .2, -3.2], [-.92, -.2, -1.38]], ...LOWS };
	const yank = { T: { yaw: 52, into: -18, up: -.75, forward: -.5 }, H: [0, -2, 0], RA: [[1.25, .15, -.9], [1.0, -.75, .82]], LA: [[-.3, -.65, -.95], [-1.45, -.1, .5]], L: { x: -.5, z: -1.05, yaw: 6, knee: .1 }, R: { x: .72, z: .6, yaw: 24, knee: .45 } };
	both(0, 0, 'web_puxao', 0, (home, k) => [[0, k(hold)], [8, k(but(hold, { T: { into: 5, forward: .08 } }))], [14, k(yank)], [25, k(but(yank, { T: { into: -3, yaw: 5 } }))], [46, home]], 46, { hit: 14, hold: 25 });
	// tying them up: the hands go round each other in front of the chest while he goes round them
	const wind = a => { const c = Math.cos(a), s = Math.sin(a); return { T: { yaw: 5 * c, into: 14, up: -.7, forward: .2 }, H: [0, -4, 0], RA: [[.35, .1 + .42 * s, -2.35 + .42 * c], [1.4, -.35, -.75]], LA: [[-.35, .1 - .42 * s, -2.35 - .42 * c], [-1.4, -.35, -.75]], ...LOWS }; }, q = [0, 1, 2, 3, 4, 5, 6, 7, 8];
	clip('web_enrola', { len: 16, loop: true, late: {}, every: 1 }, q.map(i => [2 * i, wind(i * Math.PI / 4)])); clip('web_enrola_ar', { len: 16, loop: true, late: {}, every: 1 }, q.map(i => [2 * i, up(wind(i * Math.PI / 4))]));
	// from as high as the line threw him, with the fist behind the ear
	const cock = air({ T: { yaw: -56, into: -10, up: .25 }, H: [0, -20, 0], RA: [[1.6, 2.45, .5], [1.1, .95, 1.72]], LA: [[-.3, .55, -2.3], [-.85, -.2, -.55]] }, [.5, -2.3, .95], [-.5, -1.85, -.6], 0, [.2, .8]);
	const fall = air({ T: { yaw: 46, into: 42, up: -.35, forward: .75 }, H: [0, -26, 0], RA: [[.2, -1.95, -3.0], [.55, -.35, -1.85]], LA: [[-1.75, .85, .6], [-.85, .6, 1.95]] }, [.46, -2.15, -.3], [-.46, -2.85, .75], 0, [.4, .05]);
	const road = { T: { yaw: 50, into: 48, up: -1.45, forward: .65 }, H: [0, -22, 0], RA: [[.28, -3.12, -2.55], [.62, -1.35, -1.7]], LA: [[-2.0, .35, .85], [-.9, -.2, -.55]], R: { x: .55, z: -1.0, yaw: 8, knee: .52 }, L: { x: -.6, z: 1.95, yaw: 14, y: .06 } };
	clip('web_martelo', { hit: 20, len: 122, hold: 62, fast: 28 }, [[0, flip(10, .2, 0, TUCK, TUCK, HUG, 0)], [10, cock], [15, but(cock, { T: { yaw: -5, into: -4 } })], [20, fall], [24, road], [62, but(road, { T: { up: .05 } })], [90, but(GUARD, { T: { yaw: 40, up: -.55, into: 8 }, RA: [[1.15, -1.75, -1.1], [1.45, -.55, .42]] })], [122, GUARD]]);
	// hangs under his own line, once round with them on the end of it, and lets go downwards
	const over = air({ T: { yaw: 0, into: -26, up: .15, forward: -.1 }, H: [0, -4, 0], RA: [[.75, 3.15, .25], [1.3, 1.25, .1]], LA: [[-.75, 3.15, .25], [-1.3, 1.25, .1]] }, [.5, -2.55, .8], [-.5, -2.0, -.35], 0, [.1, .7]);
	const slam = air({ T: { yaw: 0, into: 50, up: -.1, forward: .75 }, H: [0, -26, 0], RA: [[.7, -1.65, -2.75], [1.2, -.08, -1.6]], LA: [[-.7, -1.65, -2.75], [-1.2, -.08, -1.6]] }, [.5, -2.85, .35], [-.5, -2.2, -.3], 0, [0, .5]);
	clip('web_arremessa', { hit: 18, len: 72, hold: 30 }, [[0, up(hold)], [10, over], [14, but(over, { T: { into: -5 } })], [18, slam], [30, but(slam, { T: { into: 5 }, RA: [[.85, -1.95, -2.4], [1.24, -.22, -1.48]], LA: [[-.85, -1.95, -2.4], [-1.24, -.22, -1.48]] })], [72, AIR]]);
}
// Sentido aracnídeo: the head knows first; the blow goes by over his chest; the answer comes from down there -------------
{
	const back = { T: { yaw: 16, into: -58, up: -.95, forward: -.15 }, H: [0, 22, 0], RA: [[2.3, -.55, -.75], [1.35, .1, .92]], LA: [[-1.35, -2.95, 2.0], [-1.25, -1.12, 1.22]], R: { x: .72, z: -.55, yaw: 16, knee: .6 }, L: { x: -.62, z: -.45, yaw: 12, knee: .6 } };
	const low = { T: { yaw: 54, into: 26, up: -1.12, forward: .4 }, H: [0, 8, 0], RA: [[-.05, -.35, -3.3], [.38, -.55, -1.32]], LA: [[-1.45, -2.95, -.1], [-1.15, -1.1, .62]], R: { x: .55, z: -1.0, yaw: 8, knee: .5 }, L: { x: -.6, z: 1.35, yaw: 16, y: .05 } };
	clip('web_esquiva', { hit: 9, len: 44, hold: 24, late: { H: -2 } }, [[0, GUARD], [4, but(GUARD, { T: { yaw: 14, into: -20, up: -.2 } })], [9, back], [24, but(back, { T: { up: -.05, into: -2 } })], [44, GUARD]]);
	clip('web_contra', { hit: 8, len: 48, hold: 21 }, [[0, back], [4, but(low, { T: { yaw: -70, into: -10, forward: -.35 }, RA: [[1.6, -1.2, .4], [1.0, -.35, 2.0]] })], [8, low], [20, but(low, { T: { yaw: 6, forward: .1 }, RA: [[-.2, -.28, -3.36], [.32, -.5, -1.42]] })], [48, GUARD]]);
}
// Swinging: the body hangs along the line, so these are poses of somebody whose "up" is the line -----------------------------
{
	const line = (T, H, RA, LA, r, l, k) => air({ T, H, RA, LA }, r, l, 0, k);
	// goes in arched, legs behind; opens at the bottom; comes out with the legs ahead of him
	const a = line({ yaw: 22, into: -10, up: 0 }, [0, -2, 0], [[1.15, 2.85, -.55], [1.4, .9, -.25]], [[-1.95, -.6, 1.1], [-1.2, .75, .35]], [.5, -2.75, 1.1], [-.5, -2.4, .7], [0, .1]);
	const b = line({ yaw: 16, into: 2, up: 0 }, [0, -2, 0], [[1.0, 2.85, -.8], [1.35, .92, -.35]], [[-2.2, .05, .45], [-1.15, 1.0, -.95]], [.42, -3, .3], [-.44, -2.75, -.1], [0, .15]);
	const c = line({ yaw: 10, into: -20, up: .1, forward: .1 }, [0, 4, 0], [[.95, 2.7, -1.1], [1.35, .95, -.25]], [[-2.35, .25, -.35], [-1.3, .95, 1.0]], [.4, -1.75, -2.3], [-.44, -1.95, -1.25], [.1, .85]);
	clip('web_balanco', { len: 60, hold: 60, late: { H: 2 } }, [[0, a], [14, a], [32, b], [50, c], [60, but(c, { T: { into: -4 } })]]);
	const hold = line({ yaw: 16, into: 2, up: .1 }, [0, 14, 0], [[1.0, 2.9, -.75], [1.35, .97, -.3]], [[-.85, 2.3, -.85], [-1.32, .48, -.15]], [.46, -2.95, .4], [-.5, -2.05, -.5], [0, .65]);
	const aim = line({ yaw: 38, into: 0, up: .05 }, [0, 16, 0], [[.75, 2.1, -2.0], [1.1, .7, -.65]], [[-1.85, -.1, .75], [-.95, .75, 2.05]], [.52, -2.75, .8], [-.52, -2.0, -.5], [.05, .7]);
	clip('web_atira', { hit: 8, len: 16, hold: 16, late: {} }, [[0, but(AIR, { RA: [[1.6, -.35, -.35], [1.4, .35, 1.5]] })], [8, aim], [16, hold]]);
	// lets go: once round with the knees in, opens up again
	clip('web_solta', { len: 50, hold: 34, late: {}, fast: 40 }, [[0, c], [8, flip(-52, .2, 0, [[.46, -2.3, -1.2], .4], [[.46, -2.0, -1.0], .7], { RA: { c: [[1.5, 2.7, .1], [1.35, .75, .3]] }, LA: { c: [[-1.9, 1.9, .2], [-1.35, .3, -.3]] } }, 10)], [20, flip(-192, .2, 0, TUCK, TUCK, HUG, 22)], [34, flip(-322, .1, 0, [[.5, -2.7, .5], .2], TUCK, WIDE, 2)], [50, turns(AIR, -1)]]);
	// falling: open like a parachutist, and head first with the arms along the body
	const open = k => { const S = { yaw: 4, into: 56 + k }; return { T: { ...S, up: 0 }, H: [0, -10, 0], RA: { c: [[2.55, 1.35 + .03 * k, -.1], [1.35, -.05, .25]] }, LA: { c: [[-2.55, 1.2 - .03 * k, -.1], [-1.35, -.2, .25]] }, R: under(S, [.95, -2.55, .85], { yaw: 8, knee: .1 }), L: under(S, [-.85, -2.3, .35], { yaw: 8, knee: .4 }) }; };
	clip('web_queda', { len: 44, loop: true, late: { H: 3 } }, [[0, open(0)], [22, open(5)], [44, open(0)]]);
	const arrow = k => flip(144 + k, 0, 0, [[.36, -3.05, .15 + .02 * k], 0], [[.4, -2.6, -.25], .35], { RA: { c: [[1.62, -.95, .5 + .02 * k], [1.42, 1.0, .1]] }, LA: { c: [[-1.62, -.95, .5 + .02 * k], [-1.42, 1.0, .1]] } }, -34);
	clip('web_mergulho', { len: 40, loop: true, late: {} }, [[0, arrow(0)], [20, arrow(5)], [40, arrow(0)]]);
	// hand over hand on the line
	const haul = (a, b) => line({ yaw: 12 * b, into: 5, up: .1 }, [0, 22, 0], [[.55, 2.45 + .45 * a, -.95], [1.32, .72 + .25 * a, -.3]], [[-.55, 2.45 - .45 * a, -.95], [-1.32, .72 - .25 * a, -.3]], [.46, -2.45 - .3 * a, -.2 + .3 * a], [-.46, -2.45 + .3 * a, -.2 - .3 * a], [.35 - .25 * a, .35 + .25 * a]);
	clip('web_recolhe', { len: 24, loop: true, late: {}, every: 2 }, [[0, haul(1, 1)], [12, haul(-1, -1)], [24, haul(1, 1)]]);
	// three points on the street
	const three = { T: { yaw: 12, into: 34, up: -1.32, forward: .1 }, H: [0, -4, 0], RA: [[2.15, .15, 1.0], [1.45, -.5, -.65]], LA: [[-.55, -2.98, -1.7], [-1.05, -1.35, -.68]], R: { x: 1.0, z: -.5, yaw: 24, knee: .55 }, L: { x: -.75, z: 1.45, yaw: 14, y: .06 } };
	clip('web_pouso', { hit: 0, len: 46, hold: 18 }, [[0, but(three, { T: { up: .25 } })], [4, but(three, { T: { up: -.08 } })], [18, three], [46, GUARD]]);
	// goes over the shoulder and comes out of it running
	const run = { T: { yaw: 0, into: 26, up: -.35 }, H: [0, -4, 0], RA: [[1.35, -1.05, .75], [1.3, .25, 2.2]], LA: [[-1.0, .1, -1.7], [-1.45, -.45, .1]], R: { x: .42, z: -.95, yaw: 5, knee: .4 }, L: { x: -.42, z: 1.25, y: .25, yaw: 6 } };
	clip('web_rola', { len: 34, hold: 26, late: {}, fast: 34 }, [[0, { ...run, T: { yaw: 0, into: 40, up: -1.0 }, RA: [[.75, -2.3, -1.85], [1.35, -.85, -.6]], LA: [[-.75, -2.3, -1.85], [-1.35, -.85, -.6]] }], [8, flip(132, -1.5, .1, TUCK, TUCK, HUG, 44)], [18, flip(268, -1.45, .1, TUCK, TUCK, HUG, 44)], [26, { ...turns({ ...run, T: { yaw: 0, into: 0, up: -1.15 } }, 1), R: { x: .5, z: -.8, yaw: 6, knee: .5 }, L: { x: -.45, z: .5, yaw: 6, knee: .2 } }], [34, turns(run, 1)]]);
}
// On somebody's back, high up: one arm round the neck, the knees in the ribs, and whatever is left hits -----------------------
{
	const hug = (r, l) => ({ R: { x: .95, z: -1.25 + (r ?? 0), y: 1.25, yaw: 16, knee: .75 }, L: { x: -.95, z: -1.25 + (l ?? 0), y: 1.2, yaw: 16, knee: .75 } });
	const on = k => ({ T: { yaw: -10 + k, into: 15 + .5 * k, up: .1, forward: .1 }, H: [0, -4, 2], RA: [[1.0, .15, -1.75], [1.62, -.12, .22]], LA: [[.55, .75, -2.05], [-1.25, .52, -1.25]], ...hug() });
	const free = { LA: on(0).LA, ...hug() };
	clip('web_agarrado', { len: 48, loop: true, late: { H: 3 } }, [[0, on(0)], [24, on(5)], [48, on(0)]]);
	const load = { T: { yaw: -50, into: -4, up: .15, forward: .05 }, H: [0, -6, 0], RA: [[1.55, 1.6, .55], [.95, .8, 2.2]], ...free }, hit = { T: { yaw: 42, into: 20, up: .1, forward: .3 }, H: [0, -10, 0], RA: [[-.45, .72, -2.35], [1.2, .75, -1.25]], ...free, LA: [[-.35, .55, -2.2], [-1.6, .5, -.62]] };
	clip('web_preso_soco', { hit: 7, len: 28, hold: 14 }, [[0, on(0)], [4, load], [7, hit], [14, but(hit, { T: { yaw: 4 } })], [28, on(0)]]);
	// lets the legs go, comes round on one arm and brings the shin into the side
	const out = { T: { yaw: 24, into: -10, side: 22, up: .2, right: .75, forward: -.1 }, H: [0, -4, -6], RA: [[2.05, 1.0, .1], [1.75, .35, 1.95]], LA: [[.45, .85, -1.75], [-.45, .75, -.05]], R: { x: 2.35, z: .75, y: .9, yaw: 10, knee: .2 }, L: { x: .35, z: .6, y: .5, yaw: 8, knee: .2 } };
	const shin = { T: { yaw: 74, into: -26, up: .1, right: .7, forward: .1 }, H: [4, -8, 6], RA: [[1.6, .2, .15], [1.15, .85, 1.95]], LA: [[.25, .85, -1.6], [-.05, .75, .4]], R: { x: -.35, z: -2.6, y: 2.35, yaw: 50 }, L: { x: .25, z: -.55, y: .55, yaw: 30, knee: .4 } };
	clip('web_preso_lado', { hit: 10, len: 38, hold: 18 }, [[0, on(0)], [6, out], [10, shin], [18, but(shin, { T: { yaw: 5 } })], [38, on(0)]]);
	// the line round the neck, both feet between the shoulders, and the face comes back to meet the forehead
	const line = { RA: [[.62, .85, -1.95], [1.35, .2, -.2]], LA: [[-.62, .85, -1.95], [-1.35, .2, -.2]] }, feet = { R: { x: .45, z: -1.6, y: 1.6, yaw: 4, knee: .85 }, L: { x: -.45, z: -1.6, y: 1.6, yaw: 4, knee: .85 } };
	const brace = { T: { yaw: 0, into: -38, up: .15, forward: -.45 }, H: [0, 6, 0], RA: [[.6, .95, -1.75], [1.15, .45, .1]], LA: [[-.6, .95, -1.75], [-1.15, .45, .1]], ...feet }, butt = { T: { yaw: 0, into: 36, up: .3, forward: .65 }, H: [0, -34, 0], RA: [[1.0, .25, -2.15], [1.55, .1, -.22]], LA: [[-1.0, .25, -2.15], [-1.55, .1, -.22]], ...feet };
	clip('web_preso_puxa', { hit: 14, len: 42, hold: 21 }, [[0, on(0)], [7, { ...brace, T: { yaw: 0, into: -10, up: .15 }, ...line }], [11, brace], [14, butt], [21, but(butt, { T: { into: 4 } })], [42, on(0)]]);
	// over the head on the line, once round, both heels down on the shoulders
	const stomp = u => flip(366, u, .45, [[.6, -2.95, -.55], .1], [[.6, -2.95, -.55], .1], WIDE, 24);
	clip('web_preso_mortal', { hit: 18, len: 46, hold: 24, late: {}, fast: 30 }, [[0, on(0)], [6, flip(80, 1.4, .2, TUCK, TUCK, HUG, 10)], [12, flip(214, 2.2, .3, TUCK, TUCK, HUG, 20)], [18, stomp(1.7)], [24, stomp(1.55)], [46, turns(on(0), 1)]]);
}
// tied up: arms against the sides, legs together, only the shoulders still fight
{
	const tied = (a, b) => ({ T: { yaw: 7 * b, into: 6 + 3 * a, side: 4 * b, up: -.02 }, H: [-6 * b, -4 + 6 * a, 6 * b], RA: { raise: 2, spread: -3, swing: 0, up: .06 * a, forward: .05 * a }, LA: { raise: 2, spread: -3, swing: 0, up: -.06 * a, forward: -.05 * a }, R: { x: .5, z: .06, yaw: 3, knee: .06 }, L: { x: -.5, z: -.04, yaw: 3, knee: .1 } });
	clip('web_amarrado', { len: 36, loop: true, late: { H: 3 } }, [[0, tied(0, 1)], [9, tied(1, 0)], [18, tied(0, -1)], [27, tied(-1, 0)], [36, tied(0, 1)]]);
}

// On a wall: "up" is where his head points and the wall is 1.55 in front of his chest (Combat/WallRules turns the whole body to the
// way he goes). Hand over hand with the other leg, knees out, never both hands off; and still, looking back over the shoulder.
{
	const wall = (T, H, RA, LA, r, l, k) => air({ T: { up: 0, ...T }, H, RA, LA }, r, l, 0, k);
	const high = [[1.2, 2.3, -1.12], [1.46, .72, -.3]], low = [[1.82, .3, -1.18], [1.56, -.5, .32]], left = e => e.map(([x, y, z]) => [-x, y, z]);
	const go = wall({ yaw: -11, into: 3, side: -7, right: -.12 }, [0, 24, 0], high, left(low), [.62, -2.8, -.95], [-1.85, -1.55, -1.0], [.05, .55]);
	const pass = wall({ yaw: 0, into: 7, side: 0, forward: .06 }, [0, 24, 0], [[1.62, 1.3, -1.02], [1.62, -.08, .22]], [[-1.72, 1.5, -.72], [-1.62, .1, .42]], [1.05, -2.35, -.8], [-1.35, -2.15, -.98], [.45, .5]);
	clip('web_escala', { len: 32, loop: true, late: { H: 2 }, every: 1 }, [[0, go], [8, pass], [16, other(go)], [24, other(pass)], [32, go]]);
	const still = k => wall({ yaw: 13, into: 1 + .6 * k, side: 5, up: -.18 + .02 * k }, [-58 - 1.2 * k, 6, 0], [[1.62, 1.35, -1.15], [1.6, -.05, -.02]], [[-1.2, 2.05, -1.12], [-1.48, .5, -.24]], [1.9, -1.6, -1.0], [-1.05, -2.45, -1.0], [.55, .35]);
	clip('web_parede', { len: 72, loop: true, late: { H: 4 } }, [[0, still(0)], [36, still(5)], [72, still(0)]]);
	// over the edge: both hands on it, pushes himself up, knees in, and he is standing there
	const edge = wall({ yaw: 0, into: 4 }, [0, 26, 0], [[.95, 2.25, -1.2], [1.4, .65, -.4]], [[-.95, 2.25, -1.2], [-1.4, .65, -.4]], [.7, -2.6, -.9], [-1.1, -1.5, -1.0], [.1, .8]);
	const push = wall({ yaw: 8, into: 34, forward: .25 }, [0, -8, 0], [[1.15, -1.0, -1.05], [1.6, .55, -.05]], [[-1.15, -1.0, -1.05], [-1.6, .55, -.05]], [.62, -2.7, .55], [-.6, -1.7, -.9], [.1, .95]);
	const vault = wall({ yaw: -10, into: 26, forward: .1 }, [0, -4, 0], [[1.95, -.6, -.5], [1.62, .3, 1.05]], [[-1.2, -1.35, -1.0], [-1.55, .3, -.35]], [.58, -1.6, -1.05], [-.55, -1.9, -.6], [.95, .75]);
	clip('web_beirada', { len: 44, hold: 22, late: {}, fast: 24 }, [[0, edge], [7, push], [14, vault], [22, but(GUARD, { T: { up: -.5, into: 10 } })], [44, GUARD]]);
}

// the same with the line in the left hand
for (const id of ['web_balanco', 'web_atira', 'web_solta']) CLIPS[id + '_e'] = { ...CLIPS[id], keys: CLIPS[id].keys.map(k => ({ f: k.f, p: mirror(k.p) })) };

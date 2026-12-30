// Sinister's moves (moveset "Variante 1", made his own): he runs straight at somebody and drags them by the face, tears a guard
// open, marks who is next and lands on them, and takes one up there to let them go. Made with golpe.js; the hands go where GrabPaths
// puts whoever he holds.
import { move, but, under, other, air } from './golpe.js';
import { CLIPS as M1, GUARD, throat, throat2 } from './sinister_m1.js';
export const CLIPS = { ...M1 };
const VLEN = 174, VHOLD = 140;
const clip = (id, o, keys) => { CLIPS[id] = move({ late: { H: -1 }, ...o }, keys); };

// in flight: nothing covered, the hands low
const SKY = air({ T: { yaw: -20, into: 8, up: 0 }, H: [0, -8, 0], RA: [[1.75, -.55, -.35], [1.55, .72, 1.17]], LA: [[-1.42, -.35, -1.15], [-1.5, .55, .62]] }, [.48, -2.95, .55], [-.48, -2.7, -.1], 0, [.05, .3]);

// Investida brutal ---------------------------------------------------------------------------------------------------------
{
	const crouch = { T: { yaw: -44, into: 26, up: -.95, forward: -.05 }, H: [0, -8, 0], RA: [[1.85, -.75, .75], [1.2, .1, 2.35]], LA: [[-.6, -.35, -2.1], [-1.1, -1.2, -.4]], L: { x: -.42, z: -.75, yaw: 5, knee: .42 }, R: { x: .45, z: 1.3, yaw: 18, y: .05 } };
	const reach = { T: { yaw: 40, into: 38, up: -.72, forward: .8 }, H: [0, -8, 0], RA: [[.4, .62, -3.65], [.95, .02, -1.82]], LA: [[-1.85, -.6, .9], [-1.05, .1, -.75]], R: { x: .4, z: -1.35, y: .5, yaw: 4, knee: .55 }, L: { x: -.34, z: 2.0, y: .35, yaw: 8 } };
	clip('sin_bote', { hit: 12, len: 40, hold: 20 }, [[0, GUARD], [7, crouch], [9, but(crouch, { T: { up: -.06 } })], [12, reach], [22, but(reach, { T: { into: 3, forward: .08 } })], [40, GUARD]]);
	// the run: bent double, one open hand ahead of everything
	const FR = { z: -1.25, y: 0, knee: .5 }, MI = { z: .4, y: 0, knee: .05 }, BK = { z: 1.9, y: .25, knee: 0 }, SW = { z: .3, y: 1.05, knee: .65 };
	const run = (r, l, k, d) => ({ T: { yaw: 26 + 4 * k, into: 48, up: -.85 - d, forward: .35 }, H: [0, -8, 0], RA: [[.45, .3, -3.45], [1.05, -.28, -1.62]], LA: [[-1.95, -.55 - .1 * k, .95 - .2 * k], [-1.32, -.2, -.95]], R: { x: .42, yaw: 5, ...r }, L: { x: -.4, yaw: 5, ...l } });
	const gait = [run(FR, BK, -1, .1), run(MI, SW, 0, 0), run(BK, FR, 1, .1), run(SW, MI, 0, 0)], q = [0, 4.5, 9, 13.5, 18];
	clip('sin_investida', { len: 18, loop: true, late: {}, every: 1.5 }, q.map((f, i) => [f, gait[i % 4]]));
	const S = k => ({ into: 78 + k, up: .1, forward: .3 }), fly = (k, RA, LA) => ({ T: { twist: 0, lean: 78 + k, tilt: 0, up: .1, forward: .3 }, H: [0, -6, 0], RA, LA, R: under(S(k), [.42, -3, .1 + .03 * k], { yaw: 2 }), L: under(S(k), [-.42, -2.75, -.05 - .03 * k], { yaw: 2, knee: .28 }) });
	const lunge = k => fly(k, { c: [[.62, 3.45, -.42], [1.18, 1.55, -.18]] }, { c: [[-1.85, -.8, .45 + .04 * k], [-1.5, 1.1, .1]] });
	clip('sin_investida_ar', { len: 24, loop: true, late: {} }, [[0, lunge(0)], [12, lunge(4)], [24, lunge(0)]]);
	// the face in the right hand, down there behind him, and he does not slow down
	const drag = (r, l, k, d) => ({ T: { yaw: -34 + 4 * k, into: 30, up: -.98 - d, forward: .2 }, H: [0, -6, 0], RA: [[1.12, -2.1, 1.15], [1.3, -.82, -.38]], LA: [[-.75, -.15 + .1 * k, -2.55], [-1.25, -.65, -.68]], R: { x: .45, yaw: 8, ...r }, L: { x: -.42, yaw: 5, ...l } });
	const pull = [drag(FR, BK, -1, .1), drag(MI, SW, 0, 0), drag(BK, FR, 1, .1), drag(SW, MI, 0, 0)];
	clip('sin_arrasta', { len: 22, loop: true, late: {}, every: 2 }, [0, 5.5, 11, 16.5, 22].map((f, i) => [f, pull[i % 4]]));
	const tow = k => { const T = { into: 52 + k, up: .1, forward: .3 }; return { T: { twist: -14, lean: 52 + k, tilt: 0, up: .1, forward: .3 }, H: [0, -6, 0], RA: [[1.2, -1.55, 1.0], [1.45, .12, -.05]], LA: [[-.8, .3, -3.35], [-1.3, .1, -1.42]], R: under(T, [.42, -3, .15], { yaw: 3 }), L: under(T, [-.42, -2.6, -.05 - .03 * k], { yaw: 3, knee: .35 }) }; };
	clip('sin_arrasta_ar', { len: 24, loop: true, late: {} }, [[0, tow(0)], [12, tow(4)], [24, tow(0)]]);
	// from behind him, along the ground and away: the whole arm like a sling
	const heave = { T: { yaw: -66, into: 14, up: -1.0, forward: .1 }, H: [0, -6, 0], RA: [[1.05, -2.0, 1.75], [1.1, -.75, .2]], LA: [[-.35, .25, -2.2], [-.9, -.35, -.38]], L: { x: -.42, z: -.95, yaw: 5, knee: .42 }, R: { x: .5, z: 1.2, yaw: 24, knee: .1 } };
	const round = { T: { yaw: -8, into: 12, side: 10, up: -.85, forward: .3 }, H: [0, -6, 0], RA: [[3.15, -.95, -.55], [1.5, -.02, .1]], LA: [[-1.5, .35, -1.5], [-1.4, -.1, .42]], L: { x: -.45, z: -.85, yaw: 5, knee: .35 }, R: { x: .5, z: .8, yaw: 18, knee: .15 } };
	const away = { T: { yaw: 66, into: 22, up: -.6, forward: .85 }, H: [0, -8, 0], RA: [[.1, .55, -3.85], [.42, .25, -1.9]], LA: [[-1.9, .1, .6], [-.85, .25, 1.98]], R: { x: .32, z: -1.1, yaw: 4, knee: .42 }, L: { x: -.34, z: 1.55, yaw: 20, y: .04 } };
	const past = but(away, { T: { yaw: 7, into: 3, forward: .08 }, RA: [[-.55, .55, -3.72], [.22, .22, -1.92]] });
	clip('sin_larga', { hit: 14, len: 60, hold: 26 }, [[0, pull[0]], [5, heave], [9, round], [14, away], [26, past], [60, GUARD]]);
	const F = [.46, -2.85, .5], G = [-.44, -2.4, -.3], up = (p, k = .8) => air(p, F, G, k);
	clip('sin_larga_ar', { hit: 14, len: 60, hold: 26 }, [[0, tow(0)], [5, up(heave, 1)], [9, up(round, .9)], [14, up(away)], [26, up(past)], [60, SKY]]);
	// or the head, first, into whatever was in the way
	const wall = but(away, { T: { into: 4 }, RA: [[.1, .95, -3.8], [.5, .3, -1.95]], LA: [[-1.95, -.35, .65], [-.95, .1, 1.98]] }), press = but(wall, { T: { into: 4, forward: .1, up: -.06 }, RA: [[.08, .88, -3.85], [.48, .22, -2.0]] });
	clip('sin_parede', { hit: 6, len: 74, hold: 32 }, [[0, heave], [3, round], [6, wall], [12, press], [32, press], [52, but(GUARD, { T: { yaw: 24, up: -.15 } })], [74, GUARD]]);
}

// Quebra-defesa --------------------------------------------------------------------------------------------------------------
{
	// two fists that fall on the arms, one after the other, harder; what is left in front of him is a chest with nothing in the way
	const raise = { T: { yaw: -54, into: -10, up: -.12, forward: 0 }, H: [0, -6, 0], RA: [[1.45, 2.65, .35], [1.12, 1.0, 1.42]], LA: [[-.3, .65, -2.1], [-.85, -.3, -.4]], R: { x: .5, z: .85, yaw: 24, knee: .05 }, L: { x: -.4, z: -.72, yaw: 6, knee: .22 } };
	const fall = { T: { yaw: 54, into: 30, up: -.62, forward: .75 }, H: [0, -12, 0], RA: [[.0, -.2, -3.45], [.42, .75, -1.75]], LA: [[-1.7, .35, .4], [-.85, .3, 2.2]], R: { x: .35, z: -.98, yaw: 4, knee: .4 }, L: { x: -.34, z: 1.35, yaw: 20 } };
	const low = but(fall, { T: { yaw: 5, into: 5, up: -.06 }, RA: [[-.1, -.75, -3.3], [.4, .42, -1.72]] });
	const open = { T: { yaw: -58, into: -2, up: -.42, forward: .3 }, H: [0, -7, 0], RA: [[1.7, .4, .85], [.85, .5, 2.65]], LA: [[-.35, .75, -2.45], [-.9, .1, -.62]], L: { x: -.36, z: -.85, yaw: 5, knee: .3 }, R: { x: .42, z: 1.05, yaw: 22, knee: .06 } };
	const fist = but(throat, { T: { yaw: 5, into: 6, up: -.22, forward: .28 }, RA: [[-.12, .62, -4.0], [.32, .42, -2.05]], R: { z: -.2, knee: .1 }, L: { z: .3 } }), held = but(fist, { T: { yaw: 5, into: 3, forward: .1 }, RA: [[-.28, .52, -4.05], [.24, .36, -2.12]] });
	const all = (w, home, L, k) => {
		clip('sin_quebra1' + L, { hit: 12, len: 46, hold: 18 }, [[0, home], [6, k(raise)], [8, k(but(raise, { T: { into: -3, yaw: -4 } }))], [12, k(fall)], [16, k(low)], [24, k(low)], [46, home]]);
		clip('sin_quebra2' + L, { hit: 10, len: 46, hold: 16 }, [[0, k(low)], [5, k(other(raise))], [6, k(but(other(raise), { T: { into: -3 } }))], [10, k(other(fall))], [14, k(other(low))], [22, k(other(low))], [46, home]]);
		clip('sin_quebra3' + L, { hit: 14, len: 74, hold: 36 }, [[0, k(other(low))], [7, k(open)], [10, k(but(open, { T: { yaw: -7, forward: -.1 } }))], [14, k(fist)], [26, k(held)], [36, k(held)], [74, home]]);
	};
	all(0, GUARD, '', p => p);
	all(1, SKY, '_ar', p => air(p, p.T.yaw > 0 ? [.46, -2.3, -.4] : [.46, -2.9, .65], p.T.yaw > 0 ? [-.46, -2.9, .65] : [-.46, -2.3, -.4], .5, p.T.yaw > 0 ? [.5, .05] : [.05, .5]));
}

// Caçada -----------------------------------------------------------------------------------------------------------------------
{
	// the whole arm at somebody, and then the hand shuts
	const lift = { T: { yaw: 6, into: -4, up: -.16 }, H: [0, -8, 0], RA: [[.95, -.15, -2.05], [1.5, -.7, -.22]], LA: { raise: -8, spread: 7, swing: 0 }, R: { x: .56, z: -.25, yaw: 10, knee: .12 }, L: { x: -.5, z: .45, yaw: 14, knee: .04 } };
	const point = but(lift, { T: { yaw: 46, into: 2, up: .03 }, H: [0, -9, 0], RA: [[.12, 1.05, -3.35], [.55, .78, -1.45]] });
	const shut = but(point, { T: { yaw: -5, into: -2 }, H: [0, -12, -5], RA: [[.22, 1.2, -2.85], [.72, .62, -1.0]] });
	clip('sin_marca', { hit: 16, len: 52, hold: 28 }, [[0, GUARD], [8, lift], [16, point], [22, shut], [32, shut], [52, GUARD]]);
	const f = p => air(p, [.46, -2.95, .4], [-.46, -2.7, -.1], .1, [.05, .3]);
	clip('sin_marca_ar', { hit: 16, len: 52, hold: 28 }, [[0, SKY], [8, f(lift)], [16, f(point)], [22, f(shut)], [32, f(shut)], [52, SKY]]);
	// the leap: hands first, like something that has been waiting all day
	const leap = k => ({ T: { yaw: -8, into: 40 + k, up: .1, forward: .2 }, H: [0, -14, 0], RA: [[1.25, 1.35 + .03 * k, -2.55], [1.35, .95, -.6]], LA: [[-1.0, .45, -3.05], [-1.3, .2, -1.1]], R: { x: .5, z: 1.85, y: 1.15, yaw: 6 }, L: { x: -.45, z: -.1, y: .85, yaw: 4, knee: .75 } });
	clip('sin_salto', { len: 24, loop: true, late: {} }, [[0, leap(0)], [12, leap(4)], [24, leap(0)]]);
	// on top of them: the left hand keeps the chest down, the right one goes up, and comes down
	const pin = { T: { yaw: -30, into: 34, up: -1.45, forward: .55 }, H: [0, -34, 0], RA: [[1.75, .35, -.55], [1.6, .05, 1.42]], LA: [[-.15, -2.15, -2.55], [-.75, -1.05, -1.0]], L: { x: -.85, z: -1.15, yaw: 10, knee: .55 }, R: { x: .75, z: 1.45, yaw: 20, y: .1 } };
	const cock = but(pin, { T: { yaw: -22, into: -12, up: .12 }, H: [0, -30, 0], RA: [[1.55, 1.75, .35], [1.15, .4, 1.8]] });
	const smash = but(pin, { T: { yaw: 72, into: 16, up: -.08, forward: .15 }, H: [0, -36, 0], RA: [[.05, -2.3, -2.85], [.42, -.85, -1.52]], LA: [[-1.0, -2.2, -1.7], [-1.35, -.9, -.22]] });
	const rise = { T: { yaw: 6, into: 30, up: -1.05, forward: .3 }, H: [0, -20, 0], RA: [[.95, -1.5, -1.75], [1.3, -.55, -.05]], LA: [[-1.45, -1.5, -.95], [-1.55, -.3, .62]], L: { x: -.6, z: -.85, yaw: 8, knee: .45 }, R: { x: .6, z: 1.2, yaw: 20, y: .04 } };
	clip('sin_cai', { hit: 6, len: 84, hold: 46, fast: 36 }, [[0, leap(0)], [6, pin], [12, but(pin, { T: { up: -.04 } })], [21, cock], [27, but(cock, { T: { yaw: -5, up: .05 }, RA: [[1.6, 1.95, .55], [1.1, .55, 1.92]] })], [31, smash], [46, but(smash, { T: { into: 2, up: -.03 } })], [62, rise], [84, GUARD]]);
	// up there: over them, and both heels between the shoulders
	const tuck = { T: { yaw: -6, into: 14, up: .3 }, H: [0, -30, 0], RA: [[2.1, 1.25, -.55], [1.45, .35, .9]], LA: [[-2.1, 1.25, -.55], [-1.45, .35, .9]], R: { x: .45, z: -.75, y: 1.9, yaw: 4, knee: .95 }, L: { x: -.45, z: -.8, y: 1.9, yaw: 4, knee: .95 } };
	const stomp = { T: { yaw: -4, into: -12, up: .02, forward: -.1 }, H: [0, -28, 0], RA: [[2.45, 1.2, .1], [1.35, .3, .65]], LA: [[-2.45, 1.2, .1], [-1.35, .3, .65]], R: { x: .42, z: -.95, y: .05, yaw: 4 }, L: { x: -.42, z: -.95, y: .05, yaw: 4 } };
	clip('sin_pisa_ar', { hit: 9, len: 58, hold: 22 }, [[0, tuck], [5, but(tuck, { T: { up: .1 }, R: { y: .15 }, L: { y: .15 } })], [9, stomp], [22, but(stomp, { T: { up: -.06, into: 2 } })], [58, SKY]]);
}

// Execução -----------------------------------------------------------------------------------------------------------------------
{
	// one hand on the throat; the other hangs: he does not need it
	const load = { T: { yaw: -42, into: 2, up: -.35 }, H: [0, -8, 0], RA: [[1.75, -.05, .15], [1.05, .3, 1.98]], LA: [[-.75, -.25, -1.95], [-1.2, -.15, 0]], R: { x: .52, z: .85, yaw: 22, knee: .12 }, L: { x: -.42, z: -.65, yaw: 6, knee: .22 } };
	const hold = but(throat, { LA: { raise: -14, spread: 7, swing: 0 }, RA: [[.05, 1.0, -3.3], [.48, .52, -1.42]] });
	const high = { T: { yaw: 40, into: -9, up: -.04, forward: .25 }, H: [0, 8, 0], RA: [[.2, 2.1, -2.95], [.72, .85, -1.48]], LA: { raise: 4, spread: 6, swing: 0 }, R: { x: .42, z: -.55, yaw: 6, knee: .08 }, L: { x: -.42, z: .75, yaw: 18 } };
	clip('sin_agarra', { hit: 10, len: 60, hold: 60 }, [[0, GUARD], [5, load], [6, but(load, { T: { yaw: -3 } })], [10, hold], [16, but(hold, { T: { yaw: 3 } })], [36, high], [60, but(high, { T: { up: .03 } })]]);
	const f = p => air(p, [.46, -2.95, .3], [-.46, -2.55, -.1], 0, [.05, .35]), HIGH = f(but(high, { T: { up: .1 } }));
	clip('sin_agarra_ar', { hit: 10, len: 60, hold: 60 }, [[0, SKY], [5, f(but(load, { T: { up: .4 }, RA: [[1.75, .35, .15], [1.05, .7, 1.98]] }))], [10, f(but(hold, { T: { up: .2 } }))], [16, f(but(hold, { T: { up: .2, yaw: 3 } }))], [36, HIGH], [60, HIGH]]);
	// straight up, looking at them all the way
	const climb = k => air(but(high, { T: { up: .1, into: .5 * k } }), [.44, -3, .2 + .03 * k], [-.44, -2.65, -.05], 0, [0, .3]);
	clip('sin_subida', { len: 28, loop: true, late: {} }, [[0, climb(0)], [14, climb(4)], [28, climb(0)]]);
	// over the head and down
	const back = air({ T: { yaw: -46, into: -22, up: .15, forward: -.2 }, H: [0, -4, 0], RA: [[.95, 3.1, .85], [.95, 1.25, .1]], LA: [[-.55, .75, -2.25], [-1.05, .15, -.45]] }, [.46, -2.6, .7], [-.46, -2.55, -.1]);
	const hurl = air({ T: { yaw: 46, into: 52, up: -.1, forward: .8 }, H: [0, -30, 0], RA: [[.25, -1.95, -3.1], [.62, -.45, -1.82]], LA: [[-1.8, .75, .65], [-.95, .6, 1.2]] }, [.44, -2.45, -.1], [-.42, -2.95, .5]);
	clip('sin_arremessa', { hit: 16, len: 64, hold: 28 }, [[0, climb(0)], [9, back], [12, but(back, { T: { into: -5, yaw: -4 } })], [16, hurl], [28, but(hurl, { T: { into: 5, yaw: 4 }, RA: [[.05, -2.3, -2.85], [.55, -.72, -1.72]] })], [64, SKY]]);
	// after them, feet first
	const drop = k => ({ T: { yaw: -14, into: -10, up: .1 }, H: [0, -34, 0], RA: [[1.95, 1.85 + .03 * k, .55], [1.4, .35, -.65]], LA: [[-2.05, 1.6 - .03 * k, .5], [-1.4, .15, -.7]], R: { x: .44, z: -.75, y: -.05, yaw: 4 }, L: { x: -.44, z: -.95, y: 1.25, yaw: 4, knee: .75 } });
	clip('sin_mergulho', { len: 20, loop: true, late: {} }, [[0, drop(0)], [10, drop(4)], [20, drop(0)]]);
	// and both of them are in the street
	const crater = { T: { yaw: -10, into: 38, up: -1.5, forward: .1 }, H: [0, -36, 0], RA: [[2.05, .25, 1.15], [1.35, -.45, -.6]], LA: [[-.65, -2.95, -1.75], [-1.05, -1.4, -.55]], R: { x: .6, z: -.95, yaw: 10, knee: .55 }, L: { x: -.55, z: 1.45, yaw: 14, y: .06 } };
	const stand = { T: { yaw: -12, into: -4, up: -.1 }, H: [2, -10, 0], RA: { raise: -6, spread: 6, swing: 0 }, LA: { raise: 4, spread: 6, swing: 0 }, R: { x: .62, z: .1, yaw: 16, knee: .08 }, L: { x: -.58, z: .1, yaw: 12, knee: .06 } };
	clip('sin_pisa', { hit: 4, len: 128, hold: 44 }, [[0, drop(0)], [4, crater], [9, but(crater, { T: { up: -.08 } })], [44, but(crater, { T: { up: .04 } })], [74, stand], [102, but(stand, { T: { into: -2 } })], [128, GUARD]]);
}

// Whoever he holds --------------------------------------------------------------------------------------------------------------
{
	// face down behind him: the arms trail, the legs still try
	const trail = (a, b) => ({ T: { yaw: 3 * b, into: 2, up: 0 }, H: [4 * a, 6, 5 * b], RA: { raise: 12 + 8 * a, spread: 24, swing: 0 }, LA: { raise: 6 - 8 * a, spread: 22, swing: 0 }, R: { x: .58, z: .3 * a, y: .05 + .15 * Math.abs(a), yaw: 8, knee: .15 }, L: { x: -.58, z: .15 - .35 * a, y: .1, yaw: 8, knee: .1 } });
	clip('sin_arrastado', { len: 22, loop: true, late: { H: 2, RA: 2, LA: 3 }, every: 2 }, [[0, trail(0, 1)], [5.5, trail(1, 0)], [11, trail(0, -1)], [16.5, trail(-1, 0)], [22, trail(0, 1)]]);
	// by the throat: both hands on that arm, the feet looking for something
	const choke = (a, b) => ({ T: { yaw: 2 * b, into: -4, up: 0 }, H: [3 * a, 14, 4 * b], RA: [[.62, 1.25, -1.25], [1.5, -.02, -.02]], LA: [[-.62, 1.3, -1.2], [-1.5, 0, 0]], R: { x: .5, z: .1 - .55 * a, y: .15 + .1 * a, yaw: 6, knee: .1 + .15 * a }, L: { x: -.5, z: .15 + .5 * a, y: .15 - .1 * a, yaw: 6, knee: .1 - .1 * a } });
	clip('sin_suspenso', { len: 40, loop: true, late: { H: 3 } }, [[0, choke(0, 1)], [10, choke(1, 0)], [20, choke(0, -1)], [30, choke(-1, 0)], [40, choke(0, 1)]]);
}

// Won: does not celebrate. Looks at the hand, shuts it, and looks at whoever is watching.
{
	const st = (T, H, RA, LA = { raise: 4, spread: 6, swing: 0 }) => ({ T: { yaw: -16, into: -3, up: -.09, ...T }, H, RA, LA, R: { x: .64, z: .34, yaw: 20, knee: .05 }, L: { x: -.6, z: -.3, yaw: 6, knee: .12 } });
	const down = { raise: -6, spread: 6, swing: 0 }, palm = [[.95, .12, -1.35], [1.5, -.75, .3]], fist = [[.92, .28, -1.28], [1.5, -.62, .32]];
	clip('sin_vitoria', { len: VLEN, hold: VHOLD, late: { H: 2 } }, [[0, GUARD], [30, st({}, [0, -8, 0], down)], [56, st({ yaw: -6 }, [-14, -24, 4], palm)], [80, st({ yaw: -5 }, [-14, -24, 5], palm)], [88, st({ yaw: -5 }, [-13, -22, 4], fist)], [110, st({ yaw: -10 }, [10, -9, 0], down)], [VHOLD, st({ yaw: -12 }, [14, -10, -7], down)], [VLEN, st({ yaw: -13 }, [14, -9, -6], down)]]);
}

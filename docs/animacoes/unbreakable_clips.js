// Unbreakable's moves: he throws the whole body into everything. Made with golpe.js: a load, four frames, a pose that is held, and
// home. Standing, the guard and the combo on the ground are in unbreakable_m1.js. Whoever he holds goes where GrabPaths says, so the
// hands are placed there. `c`: said from the chest, for when he flies.
import { move, but, under, other, air } from './golpe.js';
import { CLIPS as M1, GUARD, straight, straight2, upper, upper2, hook, hook2 } from './unbreakable_m1.js';
export const CLIPS = { ...M1 };
const clip = (id, o, keys) => { CLIPS[id] = move({ late: { H: -1 }, ...o }, keys); };

// Waiting in the air: upright, one knee up, hands low and closed.
const AFLOAT = air({ T: { yaw: -26, into: 9, up: 0 }, H: [-2, -3, 0], RA: [[1.28, -.28, -.7], [1.62, -.62, 1.24]], LA: [[-.72, .42, -1.72], [-1.22, -.62, -.12]] });

// Quebra-órbita ------------------------------------------------------------------------------------------------------------
{
	// on the street: from the knees to over the head, and he hangs there with nothing to cover him
	const run = { T: { yaw: -26, into: 26, up: -.72 }, H: [0, -4, 0], RA: [[1.5, -.95, .4], [1.15, -.35, 2.2]], LA: [[-.35, .2, -2.05], [-.92, -.85, -.5]], L: { x: -.38, z: -.85, yaw: 5, knee: .3 }, R: { x: .42, z: 1.15, yaw: 14, y: .08 } };
	const dip = { T: { yaw: -62, into: 28, up: -1.12, forward: .05 }, H: [0, 2, 0], RA: [[1.3, -2.2, .1], [1.05, -.95, 1.65]], LA: [[-.22, .1, -2.05], [-.85, -.95, -.5]], L: { x: -.38, z: -.85, yaw: 5, knee: .42 }, R: { x: .45, z: 1.15, yaw: 24, knee: .1 } };
	const on = but(upper, { T: { into: -2, up: .1, forward: .08 }, RA: [[.06, 2.5, -2.15], [.4, .56, -1.75]] });
	const top = { T: { yaw: 66, into: -13, up: .78, forward: .7 }, H: [0, 14, 0], RA: [[-.02, 3.4, -1.45], [.35, 1.45, -1.72]], LA: [[-1.62, -.2, .3], [-.92, .6, 2.0]], R: { x: .3, z: -1.35, y: 1.5, yaw: 4, knee: .55 }, L: { x: -.22, z: .75, y: .62, yaw: 8 } };
	const land = { T: { yaw: 30, into: 24, up: -.92, forward: .4 }, H: [0, -4, 0], RA: [[.85, -.6, -1.95], [1.2, -.75, .02]], LA: [[-1.35, -.4, -.45], [-1.3, -.35, 1.55]], R: { x: .42, z: -.8, yaw: 6, knee: .38 }, L: { x: -.4, z: .95, yaw: 18, knee: .08 } };
	clip('unb_orbita', { hit: 17, len: 86, hold: 30, fast: 24 }, [[0, run], [8, dip], [12, but(dip, { T: { yaw: -4, up: -.05 } })], [17, on], [23, but(top, { T: { up: -.2 }, L: { y: -.15 }, R: { y: -.2 } })], [32, top], [40, but(top, { T: { up: -.06, yaw: 3 } })], [52, land], [60, but(land, { T: { up: .05 } })], [86, GUARD]]);
	// in the air: once round with the whole body, and the fist at the end of it
	const coil = air({ T: { yaw: -58, into: 10 }, H: [0, -2, 0], RA: [[1.55, .75, .5], [1.0, .5, 2.4]], LA: [[-.2, .7, -1.95], [-.72, -.42, -.42]] }, [.42, -2.35, .5], [-.42, -1.95, -.3]);
	const ball = air({ T: { yaw: -40, into: 14 }, H: [0, 0, 0], RA: [[.6, .75, -1.35], [1.55, -.1, .2]], LA: [[-.35, .6, -1.6], [-1.3, -.15, -.1]] }, [.42, -2.1, .1], [-.42, -1.8, -.35]);
	const fist = air({ T: { yaw: 70, into: 16, up: 0, forward: .85 }, H: [0, -4, 0], RA: [[-.05, .35, -3.85], [.32, .42, -1.88]], LA: [[-1.6, -.2, .1], [-.85, .35, 1.86]] }, [.42, -2.35, -.35], [-.42, -2.8, .55]);
	clip('unb_giro', { hit: 20, len: 76, hold: 32, spin: [[0, 0], [3, -8], [20, 354], [26, 365], [76, 360]], fast: 24, late: {} }, [[0, coil], [8, ball], [15, but(coil, { T: { yaw: 16 } })], [20, fist], [32, but(fist, { T: { yaw: 5, into: 2 }, RA: [[-.25, .22, -3.88], [.26, .36, -1.95]] })], [50, but(fist, { T: { yaw: -40, forward: -.4 }, RA: [[.75, -.1, -2.1], [1.3, -.45, -.25]], LA: [[-1.25, -.1, -.6], [-1.45, -.5, 1.3]] })], [76, AFLOAT]]);
}

// Perseguição: he goes low along the street, or straight as a post through the air --------------------------------------
const slide = (k = 0) => ({ T: { yaw: 24 + k, into: 42, up: -1.0 - .02 * k, forward: .2 }, H: [0, -6, 0], RA: [[.1, .1, -2.75], [1.15, -.7, -1.42]], LA: { c: [[-2.0, -.75, .95 + .05 * k], [-1.55, .95, .2]] }, R: { x: .4, z: -1.0, yaw: 4, knee: .5 }, L: { x: -.34, z: 1.95 + .05 * k, y: .3, yaw: 6, knee: 0 } });
{
	clip('unb_deslize', { len: 24, loop: true, late: {} }, [[0, slide(0)], [12, slide(3)], [24, slide(0)]]);
	const lift = { T: { yaw: 72, into: 20, up: -.42, forward: 1.35 }, H: [0, -4, 0], RA: [[-1.02, .5, -2.45], [.95, .38, -2.55]], LA: [[-1.6, -.45, .1], [-.75, .15, 1.8]], R: { x: .32, z: -1.75, yaw: 4, knee: .38 }, L: { x: -.32, z: .55, yaw: 20 } };
	clip('unb_desequilibra', { hit: 5, len: 50, hold: 16 }, [[0, slide(3)], [5, lift], [17, but(lift, { T: { yaw: 5, forward: .12, up: .06, into: -3 } })], [32, but(lift, { T: { yaw: -46, forward: -.75 }, RA: [[.35, .2, -2.1], [1.2, -.5, -.45]], LA: [[-1.05, .1, -1.2], [-1.4, -.6, .6]], R: { z: .55 } })], [50, GUARD]]);
	// one fist ahead and the rest of him behind it
	const spear = k => ({ T: { twist: 0, lean: 76 + k, tilt: 0, up: .1, forward: .3 }, H: [0, -2, 0], RA: { c: [[.95, 3.5, -.25 - .03 * k], [1.32, 1.55, -.05]] }, LA: { c: [[-1.62, -1.0, .1 + .04 * k], [-1.52, 1, .05]] }, R: under({ into: 76 + k, up: .1, forward: .3 }, [.42, -3, .1 + .03 * k], { yaw: 2 }), L: under({ into: 76 + k, up: .1, forward: .3 }, [-.42, -2.7, -.08 - .03 * k], { yaw: 2, knee: .3 }) });
	clip('unb_lanca', { len: 24, loop: true, late: {} }, [[0, spear(0)], [12, spear(4)], [24, spear(0)]]);
	const body = air({ ...lift, T: { yaw: 72, into: 26, up: .1, forward: 1.2 }, RA: [[-1.02, 1.0, -2.35], [.95, .88, -2.45]], LA: [[-1.6, .1, 0], [-.75, .75, 1.7]] }, [.44, -2.15, -.55], [-.42, -2.9, .7]);
	clip('unb_corpo', { hit: 5, len: 48, hold: 16 }, [[0, spear(4)], [5, body], [17, but(body, { T: { yaw: 5, forward: .1 } })], [48, AFLOAT]]);
	// one more, before the other knows where he is
	const near = { T: { yaw: 64, into: 6, up: -.4, forward: .5 }, H: [0, -4, -2], LA: [[-1.9, .55, .3], [-.8, .4, 1.95]], RA: [[-.25, .7, -2.0], [.72, -.5, -.85]], R: { x: .3, z: -.85, yaw: 5, knee: .3 }, L: { x: -.35, z: .95, yaw: 18, knee: .06 } };
	const snap = but(other(straight), { T: { forward: .25 }, L: { z: -.2 } }), snap2 = but(other(straight2), { T: { forward: .3 }, L: { z: -.2 } });
	clip('unb_extra', { hit: 7, len: 34, hold: 14 }, [[0, near], [3, but(near, { T: { yaw: 5 } })], [7, snap], [16, snap2], [34, GUARD]]);
	const up = p => air(p, [.44, -2.85, .55], [-.44, -2.15, -.5], .3);
	clip('unb_extra_ar', { hit: 7, len: 36, hold: 14 }, [[0, up(near)], [3, up(but(near, { T: { yaw: 5 } }))], [7, up(snap)], [16, up(snap2)], [36, AFLOAT]]);
	// nobody there: the heels dig in, one hand on the asphalt, and it takes a while to stop
	const skid = { T: { yaw: 58, into: 6, side: -8, up: -1.25, forward: -.25 }, H: [0, 0, 0], RA: [[.75, -2.95, -1.45], [.72, -1.02, -.92]], LA: [[-1.75, .3, 1.3], [-.62, .1, .0]], R: { x: .35, z: -1.75, yaw: 4, knee: .25 }, L: { x: -.45, z: 1.15, yaw: 26, knee: .3 } };
	clip('unb_derrapa', { len: 58, hit: 10, hold: 32 }, [[0, slide(3)], [10, skid], [32, but(skid, { T: { into: 4, up: .06 }, LA: [[-1.8, .05, 1.1], [-.68, .0, -.2]] })], [58, GUARD]]);
}

// Devolução expressa ---------------------------------------------------------------------------------------------------------
{
	// both arms wide before they shut: the moment to hit him
	const wide = { T: { yaw: -12, into: 4, up: -.5, forward: -.05 }, H: [0, -3, 0], RA: [[2.75, .25, -1.5], [1.75, .25, .2]], LA: [[-2.75, .3, -1.4], [-1.7, .25, .28]], R: { x: .52, z: .8, yaw: 20, knee: .1 }, L: { x: -.42, z: -.75, yaw: 5, knee: .28 } };
	const shut = { T: { yaw: -6, into: 24, up: -.62, forward: .62 }, H: [0, -4, 0], RA: [[.85, .05, -3.2], [1.42, -.35, -1.32]], LA: [[-.9, -.15, -3.1], [-1.45, -.4, -1.2]], R: { x: .46, z: .95, yaw: 16 }, L: { x: -.4, z: -1.15, yaw: 4, knee: .38 } };
	clip('unb_agarra', { hit: 14, len: 52, hold: 24 }, [[0, GUARD], [7, wide], [10, but(wide, { T: { into: -2 } })], [14, shut], [26, but(shut, { T: { into: 3, up: -.05 } })], [52, GUARD]]);
	const up = p => air(p, [.46, -2.9, .6], [-.44, -2.3, -.2], .5);
	clip('unb_agarra_ar', { hit: 14, len: 52, hold: 24 }, [[0, AFLOAT], [7, up(wide)], [10, up(but(wide, { T: { into: -2 } }))], [14, up(shut)], [26, up(but(shut, { T: { into: 3 } }))], [52, AFLOAT]]);
	// runs bent over him, one arm straight down on his chest, the other one working
	const FR = { z: -1.2, y: 0, knee: .45 }, MI = { z: .35, y: 0, knee: .05 }, BK = { z: 1.75, y: .2, knee: 0 }, SW = { z: .5, y: .68, knee: 0 };
	const run = (r, l, k, d) => ({ T: { yaw: 12 + 5 * k, into: 46, up: -.92 - d, forward: .3 }, H: [0, -4, 0], RA: [[.5, -1.95, -3.0], [1.12, -.85, -1.45]], LA: [[-1.75, -1.1 + .15 * k, .35 - .75 * k], [-1.62, -.2, -1.4 - .5 * k]], R: { x: .42, yaw: 5, ...r }, L: { x: -.4, yaw: 5, ...l } });
	const gait = [run(FR, BK, -1, .1), run(MI, SW, 0, 0), run(BK, FR, 1, .1), run(SW, MI, 0, 0)];
	clip('unb_arrasta', { len: 24, loop: true, late: {}, every: 2 }, [[0, gait[0]], [6, gait[1]], [12, gait[2]], [18, gait[3]], [24, gait[0]]]);
	// pulls him up off the street with one hand and the other fist sends him
	const yank = { T: { yaw: 44, into: 16, up: -.85, forward: .1 }, H: [0, -4, 0], RA: [[.5, -.1, -2.5], [1.15, -.55, -.7]], LA: [[-1.42, -1.85, .5], [-.95, -.55, 1.95]], R: { x: .42, z: -.8, yaw: 5, knee: .38 }, L: { x: -.42, z: 1.0, yaw: 20, knee: .1 } };
	const send = but(other(upper), { T: { forward: .1 } }), sent = but(other(upper2), { T: { forward: .1 } });
	clip('unb_devolve', { hit: 14, len: 66, hold: 26 }, [[0, gait[0]], [7, yank], [10, but(yank, { T: { yaw: 5, up: -.08 } })], [14, send], [26, sent], [44, but(sent, { T: { yaw: 22, up: -.2 }, LA: [[-.55, .8, -2.1], [-1.05, -.55, -.7]], RA: [[1.2, .1, -.4], [1.3, -.45, 1.42]] })], [66, GUARD]]);
	// in flight with him in both hands: leaning into the curve
	const bend = k => { const T = { twist: 4, lean: 58 + k, tilt: -16, up: .05, forward: .3 }, S = { yaw: 0, into: 58 + k, side: -14, up: .05, forward: .3 }; return { T, H: [0, -2, -8], RA: [[.85, -.5, -3.25], [1.45, .05, -1.4]], LA: [[-.95, -.95, -3.05], [-1.5, -.55, -1.2]], R: under(S, [.42, -2.95, .15], { yaw: 3 }), L: under(S, [-.42, -2.45, -.05 - .03 * k], { yaw: 3, knee: .4 }) }; };
	clip('unb_curva', { len: 24, loop: true, late: {} }, [[0, bend(0)], [12, bend(4)], [24, bend(0)]]);
	const back = air({ T: { yaw: 0, into: -26, up: .15, forward: -.2 }, H: [0, 2, 0], RA: [[.85, 3.1, .3], [1.3, 1.15, .1]], LA: [[-.85, 3.1, .3], [-1.3, 1.15, .1]] }, [.46, -2.6, .6], [-.46, -2.6, .3]);
	const hurl = air({ T: { yaw: 0, into: 52, up: -.1, forward: .75 }, H: [0, -8, 0], RA: [[.85, -1.55, -2.75], [1.22, -.02, -1.52]], LA: [[-.85, -1.55, -2.75], [-1.22, -.02, -1.52]] }, [.46, -2.85, .2], [-.46, -2.4, -.3]);
	clip('unb_arremessa', { hit: 16, len: 64, hold: 28 }, [[0, bend(0)], [9, back], [12, but(back, { T: { into: -4 } })], [16, hurl], [28, but(hurl, { T: { into: 6 }, RA: [[.95, -1.85, -2.4], [1.24, -.18, -1.42]], LA: [[-.95, -1.85, -2.4], [-1.24, -.18, -1.42]] })], [64, AFLOAT]]);
}

// Não vou parar! ---------------------------------------------------------------------------------------------------------------
{
	// roars? no: breathes in, and goes
	const breathe = { T: { yaw: -34, into: 24, up: -.95, forward: -.1 }, H: [0, -2, 0], RA: [[1.75, -.95, .95], [1.35, .05, 2.3]], LA: [[-.45, .05, -2.05], [-.98, -.95, -.5]], L: { x: -.4, z: -.7, yaw: 5, knee: .4 }, R: { x: .45, z: 1.3, yaw: 16, y: .05 } };
	const go = but(slide(), { T: { into: -4, up: .12, forward: .3 } });
	clip('unb_arranque', { hit: 14, len: 40, hold: 24 }, [[0, GUARD], [8, breathe], [10, but(breathe, { T: { up: -.05 } })], [14, go], [26, but(go, { T: { into: 2, forward: .08 } })], [40, GUARD]]);
	// once round with him at arm's length (the held one goes round with it: GrabPaths `spin`), and up he goes
	const spin = [[0, 0], [6, -26], [16, 150], [25, 322], [30, 372], [42, 376], [72, 360]];
	const grip = { T: { yaw: 0, into: 12, up: -.6, forward: .3 }, H: [0, -4, 0], RA: [[.9, -.1, -2.95], [1.4, -.35, -1.05]], LA: [[-.9, -.1, -2.95], [-1.4, -.35, -1.05]], R: { x: .75, z: .3, yaw: 14, knee: .15 }, L: { x: -.72, z: -.4, yaw: 10, knee: .3 } };
	const lean = but(grip, { T: { into: -28, up: -.1, forward: -.55 }, RA: [[.85, -.35, -2.95], [1.25, .1, -1.05]], LA: [[-.85, -.35, -2.95], [-1.25, .1, -1.05]], R: { z: -.75, knee: .1 }, L: { z: -.3 } });
	const send = { T: { yaw: 0, into: -12, up: -.02, forward: .2 }, H: [0, 14, 0], RA: [[.8, 2.75, -1.55], [1.22, .85, -1.1]], LA: [[-.8, 2.75, -1.55], [-1.22, .85, -1.1]], R: { x: .55, z: .55, yaw: 14 }, L: { x: -.55, z: -.6, yaw: 8, knee: .1 } };
	clip('unb_rodopio', { hit: 30, len: 72, hold: 42, late: {}, spin, fast: 34 }, [[0, grip], [6, but(grip, { T: { up: -.1 } })], [14, lean], [24, but(lean, { T: { up: -.12 } })], [30, send], [42, but(send, { T: { into: -2, up: .04 }, RA: [[.9, 2.8, -1.35], [1.26, .88, -.98]], LA: [[-.9, 2.8, -1.35], [-1.26, .88, -.98]] })], [58, but(GUARD, { T: { yaw: 20, up: .05 } })], [72, GUARD]]);
	// the same up there, but the hands come down at the end of it
	const down = [[0, 0], [6, -26], [16, 150], [24, 312], [30, 366], [42, 368], [72, 360]], F = [.46, -2.85, .3], G = [-.46, -2.4, -.1];
	const above = air({ T: { yaw: 0, into: -26, up: .15, forward: -.1 }, H: [0, 2, 0], RA: [[.85, 3.15, .1], [1.3, 1.2, .05]], LA: [[-.85, 3.15, .1], [-1.3, 1.2, .05]] }, F, G);
	const spike = air({ T: { yaw: 0, into: 50, up: -.1, forward: .7 }, H: [0, -8, 0], RA: [[.85, -1.55, -2.7], [1.22, 0, -1.48]], LA: [[-.85, -1.55, -2.7], [-1.22, 0, -1.48]] }, F, G);
	clip('unb_rodopio_ar', { hit: 30, len: 72, hold: 42, late: {}, spin: down, fast: 34 }, [[0, air(grip, F, G, .6)], [6, air(grip, F, G, .55)], [15, air(lean, F, G, .7)], [24, above], [26, but(above, { T: { into: -4 } })], [30, spike], [42, but(spike, { T: { into: 5 }, RA: [[.95, -1.85, -2.35], [1.24, -.16, -1.38]], LA: [[-.95, -1.85, -2.35], [-1.24, -.16, -1.38]] })], [72, AFLOAT]]);
	// from behind: both hands on the shoulders and the knee into the kidneys
	const reach = air({ T: { yaw: -30, into: 6, up: 0, forward: 0 }, H: [0, -2, 0], RA: [[.95, .8, -1.9], [1.5, .1, -.1]], LA: [[-.75, .9, -2.4], [-1.22, .2, -.6]] }, [.46, -2.9, .8], [-.46, -2.85, .3]);
	const knee = { T: { yaw: 26, into: -16, up: .15, forward: .75 }, H: [0, -8, 0], RA: [[.9, .75, -2.55], [1.35, .15, -.75]], LA: [[-.9, .75, -2.4], [-1.4, .2, -.58]], R: { x: .3, z: -1.5, y: 1.3, yaw: 2, knee: 1.5 }, L: { x: -.35, z: .75, y: .1, yaw: 8 } };
	clip('unb_costas', { hit: 9, len: 40, hold: 18, sharp: .25, soft: { F: 1.6 } }, [[0, reach], [5, but(reach, { T: { yaw: -6, into: 4 } })], [9, knee], [20, but(knee, { T: { into: -3, forward: .1 } })], [40, AFLOAT]]);
	// straight up with somebody by the collar
	const climb = k => air({ T: { yaw: 22, into: 4 + k * .5, up: .1, forward: .1 }, H: [0, 14, 0], RA: [[.6, 2.0, -2.25], [1.1, .5, -1.02]], LA: [[-1.55, -1.15 - .03 * k, .75], [-1.2, .78, .38]] }, [.4, -3, .25 + .03 * k], [-.42, -2.3, -.1]);
	clip('unb_subida', { len: 24, loop: true, late: {} }, [[0, climb(0)], [12, climb(4)], [24, climb(0)]]);
	// head first after him, fist after fist
	const dive = s => { const S = { into: 106, up: 0, forward: .4 }, a = [[.72 * s, 3.75, -.35], [1.2 * s, 1.82, -.1]], b = [[-1.4 * s, .75, -1.0], [-1.72 * s, -.85, .1]]; return { T: { twist: 9 * s, lean: 106, tilt: 0, up: 0, forward: .4 }, H: [0, -20, 0], RA: { c: s > 0 ? a : b }, LA: { c: s > 0 ? b : a }, R: under(S, [.42, -2.9, .2 - .2 * s], { yaw: 2, knee: .15 - .15 * s }), L: under(S, [-.42, -2.9, .2 + .2 * s], { yaw: 2, knee: .15 + .15 * s }) }; };
	clip('unb_mergulho', { len: 20, loop: true, late: {}, every: 1 }, [[0, dive(1)], [4, dive(1)], [10, dive(-1)], [14, dive(-1)], [20, dive(1)]]);
	// from above, with everything he has: comes in over the shoulder, ends with the arm in the road
	const above2 = air({ T: { yaw: -52, into: -16, up: .3, forward: -.15 }, H: [0, -10, 0], RA: [[1.55, 2.75, .35], [1.15, 1.2, 1.55]], LA: [[-.35, .85, -2.25], [-.85, -.1, -.6]] }, [.46, -2.5, .75], [-.46, -2.1, -.3]);
	const fall = air({ T: { yaw: 48, into: 44, up: -.3, forward: .8 }, H: [0, -14, 0], RA: [[.2, -1.95, -3.05], [.55, -.35, -1.9]], LA: [[-1.65, .9, .7], [-.8, .65, .95]] }, [.44, -2.4, .1], [-.42, -2.9, .7]);
	const road = { T: { yaw: 52, into: 52, up: -1.42, forward: .7 }, H: [0, -12, 0], RA: [[.3, -3.15, -2.65], [.65, -1.38, -1.8]], LA: [[-1.75, -.05, 1.25], [-.62, -.35, -.4]], R: { x: .42, z: -1.05, yaw: 6, knee: .5 }, L: { x: -.45, z: 2.05, yaw: 14, y: .08 } };
	const rise = { T: { yaw: 10, into: 26, up: -.9, forward: .35 }, H: [0, -6, 0], RA: [[1.15, -1.35, -1.7], [1.4, -.6, .15]], LA: [[-1.2, -1.3, -1.35], [-1.45, -.7, .5]], R: { x: .45, z: -.85, yaw: 6, knee: .4 }, L: { x: -.45, z: 1.25, yaw: 12, y: .04 } };
	clip('unb_final', { hit: 20, len: 116, hold: 60 }, [[0, AFLOAT], [11, above2], [15, but(above2, { T: { into: -4, yaw: -5 } })], [20, fall], [25, road], [60, but(road, { T: { into: -2, up: .04 } })], [84, rise], [116, GUARD]]);
}

// Won: drops the shoulders, wipes the face with the forearm, still looking for somebody else.
{
	const st = (T, H, RA, LA) => ({ T: { yaw: -8, up: -.2, ...T }, H, RA, LA, R: { x: .62, z: .24, yaw: 14, knee: .1 }, L: { x: -.56, z: -.34, yaw: 6, knee: .2 } });
	const low = { raise: 10, spread: 4, swing: 0, up: -.12 }, down = { raise: 4, spread: 5, swing: 0, up: -.02 };
	const tired = st({ into: 18, up: -.42 }, [0, -26, 0], low, low), wipe = [[-.42, 1.35, -1.05], [1.42, .72, -1.38]], wiped = [[.55, 1.25, -1.35], [2.0, -.1, -.92]];
	clip('unb_vitoria', { len: 168, hold: 132, late: { H: 2 } }, [[0, GUARD], [22, tired], [40, but(tired, { T: { up: -.04, into: 2 } })], [62, st({ yaw: 10, into: 4 }, [-6, -10, -3], wipe, low)], [80, st({ yaw: 14, into: 3 }, [14, -8, 3], wiped, low)], [108, st({ into: -3, up: -.14 }, [0, 6, 0], down, down)], [132, st({ into: -4, up: -.13 }, [18, 3, 2], down, down)], [168, st({ into: -2, up: -.15 }, [20, 1, 2], down, down)]]);
}

// Unbreakable, standing and hitting: how he waits, his guard and the four blows of the combo (see golpe.js for the way they are made).
import { move, chain, but, breath, hang } from './golpe.js';
export const CLIPS = {};

// Standing: chest up, weight on one leg, arms down. Now and then he looks at the fist he still does not know the strength of.
{
	const len = 540;
	const on = (k, H = [2, 1, 0]) => ({ T: { yaw: -9 + 2 * k, into: -2, side: 1.4 * k, up: -.13, right: .07 * k }, H, RA: hang(3, 4), LA: hang(7, 4), R: { x: .62 + .02 * k, z: .22, yaw: 14, knee: .07 }, L: { x: -.56, z: -.3, yaw: 5, knee: .21 } });
	const fist = (end, elbow, H, T = {}) => but(on(1), { T: { yaw: 5, into: 2, ...T }, H, RA: [end, elbow] });
	CLIPS.unb_parado = move({ len, loop: true, every: 9, late: { H: 4, LA: 3 }, more: breath(len, 4) }, [
		[0, on(1)], [90, on(1, [4, 1, 0])], [150, on(-1)], [196, on(-1, [24, 0, 2])], [262, on(-1, [26, 0, 2])], [306, on(0, [4, -4, 0])],
		[342, fist([1.02, -.08, -1.12], [1.5, -.95, .62], [-10, -17, 3])], [372, fist([.98, .1, -1.12], [1.46, -.75, .62], [-12, -18, 4], { up: .02 })], [414, fist([1, .06, -1.1], [1.48, -.79, .62], [-11, -17, 3])],
		[462, on(1, [0, 0, 0])], [len, on(1)]]);
}

// The guard: the left forearm up in front, the right fist loaded by the ribs. Light on his feet.
export const GUARD = { T: { yaw: -34, into: 9, up: -.3 }, H: [-4, -3, 0], RA: [[.95, .42, -.62], [1.5, -.35, 1.05]], LA: [[-.5, .8, -1.95], [-1.05, -.6, -.62]], R: { x: .55, z: .78, yaw: 22, knee: .10 }, L: { x: -.42, z: -.62, yaw: 6, knee: .26 } };
{
	const len = 96, p = (a, b) => but(GUARD, { T: { yaw: 3 * a, up: -.035 * Math.abs(b), right: .05 * b, forward: .05 * a }, RA: [[.95 + .05 * b, .42 + .04 * a, -.62 - .05 * a], [1.5 + .05 * b, -.35 + .03 * a, 1.05]], LA: [[-.5 + .05 * b, .8 - .05 * a, -1.95 - .06 * a], [-1.05 + .05 * b, -.6, -.62]] });
	CLIPS.unb_guarda = move({ len, loop: true, every: 6, late: { H: 3, LA: 4, RA: 2 }, more: breath(len, 2, .7) }, [[0, p(0, 1.9)], [24, p(1.9, 0)], [48, p(0, -1.9)], [72, p(-1.9, 0)], [len, p(0, 1.9)]]);
}

// Blows at full stretch, for the moves that end in one: a straight right with the whole back behind it,
export const straight = { T: { yaw: 66, into: 13, up: -.24, forward: .5 }, H: [0, -3, 0], RA: [[-.12, .72, -3.45], [.32, .56, -1.5]], LA: [[-1.5, -.35, .35], [-.7, .35, 1.98]], R: { x: .3, z: -.95, yaw: 4, knee: .26 }, L: { x: -.3, z: 1.12, yaw: 20 } };
export const straight2 = but(straight, { T: { yaw: 5, into: 2, forward: .1 }, RA: [[-.3, .66, -3.5], [.26, .54, -1.6]], LA: [[-1.55, -.42, .5], [-.62, .3, 2.05]] });
// the left hook, flat, through the jaw,
export const hook = { T: { yaw: -64, into: 9, up: -.28, forward: .4 }, H: [0, -3, 3], LA: [[.98, .82, -2.35], [-.95, .62, -1.88]], RA: [[1.35, -.3, .5], [.6, .3, 2.05]], L: { x: -.3, z: -.9, yaw: 4, knee: .26 }, R: { x: .28, z: 1.05, yaw: 20 } };
export const hook2 = but(hook, { T: { yaw: -7, into: 1, forward: .08 }, LA: [[1.2, .74, -2.1], [-.72, .56, -2.1]], RA: [[1.38, -.36, .62], [.52, .26, 2.1]] });
// and the uppercut, from the knees up under the chin.
export const upper = { T: { yaw: 56, into: -9, up: .02, forward: .52 }, H: [0, 9, 0], RA: [[.12, 2.15, -2.2], [.42, .22, -1.75]], LA: [[-1.45, -.5, .3], [-.8, .35, 1.9]], R: { x: .32, z: -.85, yaw: 4, knee: .06 }, L: { x: -.32, z: .92, yaw: 18, y: .06 } };
export const upper2 = but(upper, { T: { yaw: 6, up: .05, into: -2 }, RA: [[.02, 2.32, -1.95], [.38, .36, -1.8]], LA: [[-1.5, -.55, .42], [-.74, .32, 1.95]] });
// The combo, one movement: right straight, left hook, the uppercut from the knees, and he leaves the ground behind the last one.
// The left foot stays ahead and the right one drives; the chest swings from one side to the other and never stops.
{
	const R = (z, turn, more) => ({ x: .56, z, yaw: 22, toes: turn, knee: .1, ...more }), L = (z, more) => ({ x: -.44, z, yaw: 6, toes: .12, knee: .3, ...more });
	const keys = [
		[0, GUARD],
		[3, { T: { yaw: -50, into: 3, up: -.36, forward: -.06 }, H: [0, -3, 0], RA: [[1.42, .55, .2], [.95, .1, 2.02]], LA: [[-.35, .78, -2.02], [-.92, -.5, -.6]], R: R(.8, .3, { knee: .22 }), L: L(-.62) }],
		[8, { T: { yaw: 34, into: 16, up: -.34, forward: .5 }, H: [0, -4, -2], RA: [[.02, .74, -3.2], [.5, .5, -1.32]], LA: [[-1.1, .5, -1.0], [-1.25, -.55, .75]], R: R(.62, .5), L: L(-1.02) }],
		[12, { T: { yaw: 60, into: 20, up: -.32, forward: .66 }, H: [0, -4, -3], RA: [[-.3, .66, -3.55], [.28, .52, -1.66]], LA: [[-1.5, .1, -.1], [-1.05, -.05, 1.8]], R: R(.55, .62), L: L(-1.02) }],
		[18, { T: { yaw: 60, into: 9, up: -.46, forward: .4 }, H: [0, -4, 0], RA: [[.42, .8, -2.1], [1.1, -.42, -.55]], LA: [[-1.95, .5, .55], [-.85, .2, 1.95]], R: R(.55, .5), L: L(-1.02, { knee: .36 }) }],
		[27, { T: { yaw: -24, into: 13, up: -.36, forward: .52 }, H: [0, -4, 3], LA: [[.1, .86, -2.92], [-1.3, .72, -1.5]], RA: [[.72, .72, -1.2], [1.35, -.55, .35]], R: R(.62, .25, { knee: .2 }), L: L(-1.28) }],
		[31, { T: { yaw: -52, into: 14, up: -.36, forward: .56 }, H: [0, -3, 4], LA: [[1.12, .72, -2.35], [-.78, .62, -2.05]], RA: [[1.22, .15, -.15], [1.05, -.1, 1.78]], R: R(.66, .2, { knee: .25 }), L: L(-1.28) }],
		[38, { T: { yaw: -48, into: 23, up: -.82, forward: .28 }, H: [0, -3, 0], RA: [[1.35, -1.45, -.15], [1.15, -.35, 1.42]], LA: [[.0, .55, -2.0], [-.8, -.45, -.52]], R: R(.72, .2, { knee: .34 }), L: L(-1.2, { knee: .46 }) }],
		[46, { T: { yaw: 30, into: 4, up: -.2, forward: .55 }, H: [0, 4, 0], RA: [[.16, 1.5, -2.6], [.62, -.05, -1.35]], LA: [[-1.12, .25, -.95], [-1.3, -.55, .78]], R: R(.5, .55), L: L(-1.2) }],
		[51, { T: { yaw: 58, into: -8, up: .06, forward: .58 }, H: [0, 10, 0], RA: [[.04, 2.5, -1.95], [.44, .55, -1.7]], LA: [[-1.45, -.35, -.05], [-1.1, -.1, 1.75]], R: R(.42, .7, { y: .1 }), L: L(-1.2, { knee: .1 }) }],
		[60, { T: { yaw: -44, into: 16, up: -.78, forward: .15 }, H: [0, -3, 0], RA: [[1.6, .2, .45], [.95, .05, 2.2]], LA: [[-.15, .7, -2.1], [-.75, -.4, -.55]], R: R(.72, .25, { knee: .34 }), L: L(-.9, { knee: .46 }) }],
		[65, { T: { yaw: -30, into: 18, up: .1, forward: .42 }, H: [0, -4, 0], RA: [[1.7, 1.0, .25], [1.05, .65, 2.05]], LA: [[-.35, .9, -2.0], [-.95, -.35, -.55]], R: { x: .4, z: .85, y: .35, yaw: 12, knee: .2 }, L: { x: -.36, z: -.62, y: .3, yaw: 5, knee: .4 } }],
		[71, { T: { yaw: 44, into: 24, up: .42, forward: 1.0 }, H: [0, -6, 0], RA: [[.06, .5, -3.85], [.45, .72, -1.92]], LA: [[-1.35, .55, -.75], [-1.05, .2, 1.05]], R: { x: .3, z: -.2, y: .95, yaw: 3, knee: .4 }, L: { x: -.24, z: 1.4, y: .85, yaw: 6 } }],
		[75, { T: { yaw: 72, into: 29, up: .3, forward: 1.16 }, H: [0, -6, 0], RA: [[-.25, .22, -4.15], [.28, .6, -2.25]], LA: [[-1.6, .25, -.2], [-.9, .5, 1.75]], R: { x: .3, z: -.75, y: .75, yaw: 2, knee: .3 }, L: { x: -.2, z: 1.75, y: .9, yaw: 6 } }],
		[84, { T: { yaw: 50, into: 27, up: -.62, forward: .85 }, H: [0, -4, 0], RA: [[.2, -.45, -3.0], [.65, .1, -1.2]], LA: [[-1.6, .05, -.1], [-1.15, .2, 1.72]], R: { x: .36, z: -.85, yaw: 5, knee: .4 }, L: { x: -.34, z: 1.2, y: .1, yaw: 18 } }],
		[93, { T: { yaw: 26, into: 24, up: -.86, forward: .6 }, H: [0, -5, 0], RA: [[.7, -.55, -2.1], [1.15, -.45, -.25]], LA: [[-1.45, .1, -.75], [-1.45, -.35, 1.1]], R: { x: .36, z: -.85, yaw: 5, knee: .5 }, L: { x: -.36, z: 1.05, yaw: 18, knee: .1 } }],
		[111, { T: { yaw: -22, into: 12, up: -.4, forward: .14 }, H: [-3, -4, 0], RA: [[.98, .3, -.9], [1.5, -.42, .85]], LA: [[-.62, .72, -1.85], [-1.12, -.6, -.45]], R: R(.72, .75, { knee: .16 }), L: L(-.5, { toes: .75 }) }],
		[127, GUARD]];
	chain(CLIPS, keys, [{ id: 'unb_soco1', at: 8, hit: 8, len: 46, home: GUARD }, { id: 'unb_gancho', at: 27, hit: 8, len: 46, home: GUARD }, { id: 'unb_ombro', at: 46, hit: 8, len: 48, home: GUARD }, { id: 'unb_voador', at: 71, hit: 14, len: 70, hold: 24 }]);
}

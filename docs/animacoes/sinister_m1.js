// Sinister, standing and hitting: how he waits, his guard and the four blows of the combo (see golpe.js for the way they are made).
import { move, chain, but, breath, hang } from './golpe.js';
export const CLIPS = {};

// Standing: he does not move, and that is the threat. Chin down, one slow turn of the head, the fingers of one hand closing.
{
	const len = 540;
	const on = (H = [4, -6, 0], T = {}, more = {}) => ({ T: { yaw: -16, into: -3, up: -.09, ...T }, H, RA: hang(-6, 6, { swing: -4 }), LA: hang(4, 6), R: { x: .66, z: .34, yaw: 20, knee: .05 }, L: { x: -.6, z: -.3, yaw: 6, knee: .12 }, ...more });
	const claw = { RA: [[1.22, -.62, -1.02], [1.62, -.98, .92]] };
	CLIPS.sin_parado = move({ len, loop: true, every: 12, late: { H: 5, LA: 4 }, more: breath(len, 4, .8) }, [
		[0, on()], [100, on([5, -6, 0])], [150, on([6, -8, 12], { yaw: -14 })], [240, on([8, -8, 14], { yaw: -14 })], [290, on([2, -5, 0])],
		[340, on([-14, -10, 0], { yaw: -10, side: 1 }, claw)], [372, on([-15, -11, -2], { yaw: -9, side: 1 }, { RA: [[1.18, -.46, -1.04], [1.6, -.84, .88]] })], [420, on([-12, -8, 0], { yaw: -10, side: 1 }, claw)],
		[476, on()], [len, on()]]);
}

// The guard covers nothing: arms low and open, the chest offered, walking you down.
export const FEET = { R: { x: .58, z: .85, yaw: 24, knee: .09 }, L: { x: -.46, z: -.66, yaw: 6, knee: .28 } };
export const GUARD = { T: { yaw: -26, into: 13, up: -.36, forward: .05 }, H: [-2, -7, 0], RA: [[1.72, -.72, -.45], [1.55, .55, 1.08]], LA: [[-1.05, -.28, -1.92], [-1.42, .15, -.02]], ...FEET };
{
	const len = 108, p = (a, b) => but(GUARD, { T: { yaw: 2.5 * a, up: -.03 * Math.abs(b), right: .06 * b }, H: [-2, -7, 3 * b], RA: [[1.72 + .05 * b, -.72 + .06 * a, -.45 - .06 * a], [1.55 + .05 * b, .55, 1.08]], LA: [[-1.05 + .05 * b, -.28 - .06 * a, -1.92], [-1.42 + .05 * b, .15, -.02]] });
	CLIPS.sin_guarda = move({ len, loop: true, every: 6, late: { H: 4, LA: 4, RA: 2 }, more: breath(len, 2, .8) }, [[0, p(0, 1.7)], [27, p(1.7, 0)], [54, p(0, -1.7)], [81, p(-1.7, 0)], [len, p(0, 1.7)]]);
}

// The hand to the throat at full stretch, straight and high, for the moves that end in it.
export const throat = { T: { yaw: 64, into: 10, up: -.16, forward: .5 }, H: [0, -7, -3], RA: [[-.05, 1.08, -3.4], [.34, .58, -1.5]], LA: [[-1.75, -.55, .5], [-.95, .25, 1.92]], R: { x: .32, z: -.95, yaw: 4, knee: .22 }, L: { x: -.3, z: 1.1, yaw: 20 } };
export const throat2 = but(throat, { T: { yaw: 5, forward: .08, up: .04 }, RA: [[-.2, 1.24, -3.38], [.3, .64, -1.52]], LA: [[-1.78, -.6, .62], [-.9, .22, 1.98]] });
// The combo, one movement: the hand to the throat, the left shin across the knee, the elbow over the top as that foot comes down,
// and a hand on the face that takes the face into the street. He never hurries; the weight goes from one foot to the other.
{
	const R = (z, turn, more) => ({ x: .56, z, yaw: 22, toes: turn, knee: .12, ...more }), L = (z, turn, more) => ({ x: -.44, z, yaw: 6, toes: turn, knee: .26, ...more });
	const keys = [
		[0, GUARD],
		[3, { T: { yaw: -46, into: 6, up: -.36, forward: -.02 }, H: [0, -7, 0], RA: [[1.85, -.2, .15], [1.2, .5, 1.85]], LA: [[-.75, .0, -2.0], [-1.25, .1, -.1]], R: R(.88, .35, { knee: .2 }), L: L(-.66, .3) }],
		[8, { T: { yaw: 34, into: 12, up: -.28, forward: .44 }, H: [0, -7, -2], RA: [[.15, 1.0, -3.12], [.62, .52, -1.24]], LA: [[-1.35, -.1, -.95], [-1.3, .0, 1.0]], R: R(.62, .55), L: L(-1.0, .2) }],
		[13, { T: { yaw: 60, into: 13, up: -.2, forward: .58 }, H: [0, -8, -3], RA: [[-.18, 1.28, -3.4], [.34, .66, -1.54]], LA: [[-1.75, -.5, .15], [-1.1, .2, 1.86]], R: R(.52, .7, { knee: .05 }), L: L(-1.0, .3, { knee: .16 }) }],
		[19, { T: { yaw: 42, into: 4, up: -.24, forward: .36 }, H: [0, -7, 0], RA: [[.62, .85, -2.5], [1.0, .3, -.62]], LA: [[-1.9, -.2, -.3], [-1.35, .35, 1.5]], R: R(.45, .6), L: { x: -.72, z: -.25, y: .35, yaw: 20, toes: .3, knee: .45 } }],
		[23, { T: { yaw: 6, into: -6, side: 2, up: -.26, forward: .26 }, H: [0, -8, 0], RA: [[1.15, .6, -1.5], [1.15, .3, .5]], LA: [[-1.95, -.5, -.6], [-1.4, .35, 1.1]], R: R(.42, .5), L: { x: -1.15, z: -1.3, y: .95, yaw: 34, toes: .4, knee: .35 } }],
		[27, { T: { yaw: -36, into: -13, side: 4, up: -.28, forward: .22 }, H: [0, -8, 0], RA: [[1.45, .42, -.85], [1.1, .3, 1.1]], LA: [[-1.9, -1.05, -.2], [-1.35, .3, .85]], R: R(.42, .45), L: { x: -.05, z: -2.5, y: 1.02, yaw: 52, toes: .3 } }],
		[31, { T: { yaw: -58, into: -13, side: 5, up: -.27, forward: .24 }, H: [0, -8, 0], RA: [[1.6, .35, -.5], [1.02, .3, 1.38]], LA: [[-1.75, -1.3, .25], [-1.05, .2, 1.3]], R: R(.42, .5), L: { x: .72, z: -2.3, y: .95, yaw: 62, toes: .3 } }],
		[38, { T: { yaw: -52, into: 4, up: -.36, forward: .26 }, H: [0, -7, 0], RA: [[1.55, .85, .3], [1.55, .5, 2.2]], LA: [[-.75, .1, -1.75], [-1.2, -.2, .15]], R: R(.55, .3, { knee: .2 }), L: { x: -.36, z: -1.25, y: .12, yaw: 14, toes: .2, knee: .4 } }],
		[46, { T: { yaw: 40, into: 15, up: -.3, forward: .62 }, H: [0, -8, 0], RA: [[-.35, 1.12, -1.2], [.85, .82, -2.75]], LA: [[-1.2, .25, -1.15], [-1.42, -.2, .8]], R: R(.5, .6), L: L(-1.25, .2) }],
		[50, { T: { yaw: 78, into: 18, up: -.28, forward: .72 }, H: [4, -9, 0], RA: [[-1.1, .98, -1.55], [-.05, .68, -3.2]], LA: [[-1.6, .1, -.35], [-1.15, .0, 1.6]], R: R(.42, .7), L: L(-1.25, .3) }],
		[59, { T: { yaw: -20, into: -4, up: -.16, forward: .3 }, H: [0, -6, 0], RA: [[1.35, 1.9, -.9], [1.42, .55, .55]], LA: [[-.55, .75, -2.05], [-1.05, -.15, -.35]], R: R(.72, .4), L: L(-1.05, .2, { knee: .16 }) }],
		[65, { T: { yaw: -46, into: -15, up: -.08, forward: .16 }, H: [0, -5, 0], RA: [[1.4, 2.4, -.05], [1.3, .62, .82]], LA: [[-.25, .85, -2.25], [-.8, -.05, -.62]], R: R(.78, .3, { knee: .05 }), L: L(-1.0, .2, { knee: .14 }) }],
		[71, { T: { yaw: 40, into: 38, up: -.82, forward: .85 }, H: [0, -24, 0], RA: [[.15, -1.3, -3.25], [.5, .05, -1.8]], LA: [[-1.4, .4, -.5], [-1.15, .15, 1.2]], R: R(.45, .6, { knee: .3 }), L: L(-1.5, .2, { knee: .5 }) }],
		[76, { T: { yaw: 60, into: 50, up: -1.24, forward: .98 }, H: [0, -36, 0], RA: [[-.04, -2.66, -3.0], [.3, -1.05, -1.9]], LA: [[-1.5, .4, .1], [-1.0, .1, 1.4]], R: R(.55, .6, { knee: .3 }), L: L(-1.5, .2, { knee: .6 }) }],
		[90, { T: { yaw: 58, into: 47, up: -1.2, forward: .94 }, H: [0, -30, 0], RA: [[.0, -2.62, -2.96], [.34, -1.0, -1.88]], LA: [[-1.52, .2, .2], [-1.02, .05, 1.5]], R: R(.55, .6, { knee: .3 }), L: L(-1.5, .2, { knee: .6 }) }],
		[112, { T: { yaw: 8, into: 24, up: -.7, forward: .45 }, H: [0, -12, 0], RA: [[1.15, -1.25, -1.6], [1.25, .1, -.2]], LA: [[-1.4, -.2, -.95], [-1.45, .15, 1.0]], R: R(.75, .6, { knee: .22 }), L: L(-1.15, .5, { knee: .42 }) }],
		[141, GUARD]];
	chain(CLIPS, keys, [{ id: 'sin_garganta', at: 8, hit: 8, len: 42, home: GUARD }, { id: 'sin_canela', at: 27, hit: 8, len: 44, home: GUARD }, { id: 'sin_cotovelo', at: 46, hit: 8, len: 46, home: GUARD }, { id: 'sin_crava', at: 71, hit: 14, len: 84, hold: 32 }]);
}

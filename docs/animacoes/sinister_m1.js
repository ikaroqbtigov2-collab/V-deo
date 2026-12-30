// Sinister, standing and hitting: how he waits, his guard and the four blows of the combo (see golpe.js for the way they are made).
import { move, blow, but, breath, hang } from './golpe.js';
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
	CLIPS.sin_guarda = move({ len, loop: true, every: 6, late: { H: 4, LA: 4, RA: 2 }, more: breath(len, 2, .8) }, [[0, p(0, 1)], [27, p(1, 0)], [54, p(0, -1)], [81, p(-1, 0)], [len, p(0, 1)]]);
}

// The combo. 1: the hand to the throat, straight and high.
export const throat = { T: { yaw: 64, into: 10, up: -.16, forward: .5 }, H: [0, -7, -3], RA: [[-.05, 1.08, -3.4], [.34, .58, -1.5]], LA: [[-1.75, -.55, .5], [-.95, .25, 1.92]], R: { x: .32, z: -.95, yaw: 4, knee: .22 }, L: { x: -.3, z: 1.1, yaw: 20 } };
export const throat2 = but(throat, { T: { yaw: 5, forward: .08, up: .04 }, RA: [[-.2, 1.24, -3.38], [.3, .64, -1.52]], LA: [[-1.78, -.6, .62], [-.9, .22, 1.98]] });
blow('sin_garganta', CLIPS, { len: 42, home: GUARD, from: GUARD, on: throat, held: throat2,
	load: { T: { yaw: -56, into: -4, up: -.3, forward: -.12 }, H: [0, -6, 0], RA: [[1.95, .1, .65], [.95, .4, 2.35]], LA: [[-.5, .1, -2.05], [-1.02, .1, -.12]], R: { x: .52, z: .9, yaw: 24, knee: .19 }, L: { x: -.38, z: -.62, yaw: 6, knee: .15 } } });
// 2: the left shin across the knee: the leg goes round low, the chest falls away from it.
const shin = { T: { yaw: -58, into: -14, side: 4, up: -.3, forward: .2 }, H: [0, -8, 0], LA: [[-1.85, -1.3, .1], [-1.05, .2, -.9]], RA: [[1.6, .35, -.45], [1, .3, 1.45]], L: { x: .28, z: -2.55, y: 1.02, yaw: 60 }, R: { x: .3, z: .42, yaw: 38, knee: .06 } };
const shin2 = but(shin, { T: { yaw: -8, into: -2 }, L: { x: .4, z: .1, y: -.1 } });
blow('sin_canela', CLIPS, { len: 44, home: GUARD, from: throat2, on: shin, held: shin2, between: [[6, { ...shin, T: { yaw: 0, into: -8, up: -.32, forward: .22 }, LA: [[-1.95, -1.2, -1.0], [-1.25, .5, -.3]], L: { x: -1.2, z: -.85, y: .9, yaw: 20 } }]],
	load: { T: { yaw: 52, into: 6, up: -.36, forward: .3 }, H: [0, -7, 0], LA: [[-1.6, .25, -.1], [-1, .35, 1.8]], RA: [[-.1, .55, -2.3], [.55, .1, -.5]], R: { x: .34, z: -.2, yaw: 20, knee: .25 }, L: { x: -.55, z: 1.25, y: .3, yaw: 10 } } });
// 3: the elbow, folded against the chest and driven in with the shoulder.
const elbow = { T: { yaw: 80, into: 12, up: -.24, forward: .85 }, H: [0, -6, -4], RA: [[-.72, 1.05, -1.3], [.12, .78, -3.08]], LA: [[-1.55, -.2, .6], [-.55, .35, 1.98]], R: { x: .28, z: -1.02, yaw: 2, knee: .31 }, L: { x: -.24, z: 1.3, yaw: 20 } };
const elbow2 = but(elbow, { T: { yaw: 6, into: 3, forward: .1 }, RA: [[-.95, 1, -1.35], [-.12, .7, -3.15]] });
blow('sin_cotovelo', CLIPS, { len: 46, home: GUARD, from: shin2, on: elbow, held: elbow2,
	load: { T: { yaw: -52, into: 4, up: -.4, forward: .1 }, H: [0, -6, 0], RA: [[1.1, 1, .1], [2, .72, 1.75]], LA: [[-.35, .7, -2.05], [-.98, -.2, -.42]], L: { x: -.36, z: -.75, yaw: 6, knee: .28, y: 0 }, R: { x: .45, z: .9, yaw: 24, knee: .19 } } });
// 4: a hand on the face, and the face into the street.
{
	const load = { T: { yaw: -48, into: -16, up: -.12, forward: .1 }, H: [0, -4, 0], RA: [[1.35, 2.35, -.2], [1.28, .55, .68]], LA: [[-.25, .85, -2.25], [-.8, -.05, -.62]], L: { x: -.38, z: -.75, yaw: 5, knee: .19 }, R: { x: .45, z: .85, yaw: 24 } };
	const top = but(load, { T: { yaw: -8, into: -4, up: .1 }, RA: [[1.4, 2.55, .1], [1.25, .7, .85]] });
	const on = { T: { yaw: 62, into: 48, up: -1.2, forward: .95 }, H: [0, -34, 0], RA: [[-.02, -2.62, -3], [.3, -1, -1.88]], LA: [[-1.5, .45, .5], [-.95, .1, -1.35]], R: { x: .36, z: -.62, yaw: 5, knee: .38 }, L: { x: -.3, z: 1.75, yaw: 18 } };
	const held = but(on, { T: { yaw: 4, into: 4, up: -.08 }, RA: [[-.05, -2.72, -3.02], [.28, -1.1, -1.92]] });
	const rise = { ...GUARD, T: { yaw: 14, into: 22, up: -.62, forward: .4 }, H: [0, -12, 0], RA: [[1.1, -1.4, -1.5], [1.15, .1, -.2]] };
	CLIPS.sin_crava = move({ len: 84, hit: 14, hold: 32, late: { H: -1 }, fast: 20 }, [[0, elbow2], [7, load], [10, top], [14, on], [18, held], [34, but(held, { T: { up: -.02 } })], [58, rise], [84, GUARD]]);
}

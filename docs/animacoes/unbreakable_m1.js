// Unbreakable, standing and hitting: how he waits, his guard and the four blows of the combo (see golpe.js for the way they are made).
import { move, blow, but, breath, hang } from './golpe.js';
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
	CLIPS.unb_guarda = move({ len, loop: true, every: 6, late: { H: 3, LA: 4, RA: 2 }, more: breath(len, 2, .7) }, [[0, p(0, 1)], [24, p(1, 0)], [48, p(0, -1)], [72, p(-1, 0)], [len, p(0, 1)]]);
}

// The combo. 1: a straight right with the whole back behind it.
export const straight = { T: { yaw: 66, into: 13, up: -.24, forward: .5 }, H: [0, -3, 0], RA: [[-.12, .72, -3.45], [.32, .56, -1.5]], LA: [[-1.5, -.35, .35], [-.7, .35, 1.98]], R: { x: .3, z: -.95, yaw: 4, knee: .26 }, L: { x: -.3, z: 1.12, yaw: 20 } };
export const straight2 = but(straight, { T: { yaw: 5, into: 2, forward: .1 }, RA: [[-.3, .66, -3.5], [.26, .54, -1.6]], LA: [[-1.55, -.42, .5], [-.62, .3, 2.05]] });
blow('unb_soco1', CLIPS, { len: 46, home: GUARD, from: GUARD, on: straight, held: straight2,
	load: { T: { yaw: -58, into: -5, up: -.3, forward: -.15 }, H: [0, -2, 0], RA: [[1.45, .62, .5], [.75, .35, 2.32]], LA: [[-.25, .75, -2.1], [-.75, -.35, -.55]], R: { x: .55, z: .85, yaw: 26, knee: .19 }, L: { x: -.35, z: -.6, yaw: 6, knee: .12 } } });
// 2: the left hook, flat, through the jaw.
export const hook = { T: { yaw: -64, into: 9, up: -.28, forward: .4 }, H: [0, -3, 3], LA: [[.98, .82, -2.35], [-.95, .62, -1.88]], RA: [[1.35, -.3, .5], [.6, .3, 2.05]], L: { x: -.3, z: -.9, yaw: 4, knee: .26 }, R: { x: .28, z: 1.05, yaw: 20 } };
export const hook2 = but(hook, { T: { yaw: -7, into: 1, forward: .08 }, LA: [[1.2, .74, -2.1], [-.72, .56, -2.1]], RA: [[1.38, -.36, .62], [.52, .26, 2.1]] });
blow('unb_gancho', CLIPS, { len: 46, home: GUARD, from: straight2, on: hook, held: hook2,
	load: { T: { yaw: 70, into: 4, up: -.42, forward: .3 }, H: [0, -4, -2], LA: [[-2.35, .7, .1], [-.75, .5, 1.28]], RA: [[-.35, .7, -1.9], [.7, -.55, -.75]], R: { x: .3, z: -.72, yaw: 5, knee: .25 }, L: { x: -.35, z: .95, yaw: 18, knee: .06 } } });
// 3: the uppercut, from the knees up under the chin.
export const upper = { T: { yaw: 56, into: -9, up: .02, forward: .52 }, H: [0, 9, 0], RA: [[.12, 2.15, -2.2], [.42, .22, -1.75]], LA: [[-1.45, -.5, .3], [-.8, .35, 1.9]], R: { x: .32, z: -.85, yaw: 4, knee: .06 }, L: { x: -.32, z: .92, yaw: 18, y: .06 } };
export const upper2 = but(upper, { T: { yaw: 6, up: .05, into: -2 }, RA: [[.02, 2.32, -1.95], [.38, .36, -1.8]], LA: [[-1.5, -.55, .42], [-.74, .32, 1.95]] });
blow('unb_ombro', CLIPS, { len: 48, home: GUARD, from: hook2, on: upper, held: upper2,
	load: { T: { yaw: -58, into: 22, up: -.78, forward: .12 }, H: [0, -4, 0], RA: [[1.35, -1.75, -.2], [1.05, -.45, 1.3]], LA: [[-.2, .55, -1.95], [-.85, -.55, -.5]], L: { x: -.35, z: -.72, yaw: 5, knee: .31 }, R: { x: .42, z: .95, yaw: 22, knee: .12 } } });
// 4: he leaves the ground behind the last one.
{
	const load = { T: { yaw: -66, into: 12, up: -.72, forward: -.05 }, H: [0, -3, 0], RA: [[1.75, .35, .55], [.75, .1, 2.2]], LA: [[-.1, .75, -2.15], [-.72, -.35, -.6]], L: { x: -.34, z: -.7, yaw: 5, knee: .31 }, R: { x: .42, z: .85, yaw: 24, knee: .19 } };
	const leap = { T: { yaw: -30, into: 14, up: .42, forward: .4 }, H: [0, -3, 0], RA: [[1.75, 1.25, .1], [1.1, .85, 1.95]], LA: [[-.55, .95, -1.8], [-1.05, -.45, -.5]], L: { x: -.34, z: -.45, y: .35, yaw: 4, knee: .31 }, R: { x: .36, z: .95, y: .6, yaw: 12 } };
	const on = { T: { yaw: 74, into: 24, up: .3, forward: 1.05 }, H: [0, -6, 0], RA: [[-.05, .42, -4.05], [.3, .72, -2.12]], LA: [[-1.55, .2, -.2], [-.62, .75, 1.45]], R: { x: .26, z: -.75, y: .72, yaw: 2, knee: .19 }, L: { x: -.2, z: 1.7, y: .85, yaw: 6 } };
	const held = but(on, { T: { yaw: 4, into: 4, up: -.12, forward: .06 }, RA: [[-.22, .16, -4.1], [.26, .56, -2.2]], R: { z: .05, y: -.2 }, L: { y: -.25 } });
	const down = { T: { yaw: 52, into: 24, up: -.72, forward: .7 }, H: [0, -4, 0], RA: [[.15, -.75, -2.75], [.6, .05, -1.05]], LA: [[-1.6, -.1, .2], [-1, .35, 1.85]], R: { x: .34, z: -.85, yaw: 5, knee: .31 }, L: { x: -.32, z: 1.2, yaw: 20 } };
	CLIPS.unb_voador = move({ len: 70, hit: 14, hold: 24, late: { H: -1 }, fast: 30 }, [[0, upper2], [6, load], [10, leap], [14, on], [21, held], [28, down], [40, but(down, { T: { up: .12, yaw: -10 } })], [70, GUARD]]);
}

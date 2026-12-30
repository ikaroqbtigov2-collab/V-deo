// Web-Man, standing and hitting: how he waits, his guard and the four blows of the combo (see golpe.js for the way they are made).
import { move, blow, but, breath, under } from './golpe.js';
export const CLIPS = {};

// Standing: never quite straight, knees soft, hands loose in front of the thighs. His head is always somewhere else.
{
	const len = 420;
	const on = (k, H, more = {}) => ({ T: { yaw: -14 + 3 * k, into: 9, side: 1.5 * k, up: -.24, right: .08 * k }, H, RA: [[1.6 + .08 * k, -1.18, -.62], [1.5 + .08 * k, .5, .4]], LA: [[-1.42 + .08 * k, -1.12, -.98], [-1.48 + .08 * k, .52, .12]], R: { x: .62, z: .3, yaw: 16, knee: .3 }, L: { x: -.56, z: -.3, yaw: 8, knee: .36 }, ...more });
	const wrist = { LA: [[-.5, -.05, -1.72], [-1.45, -.78, .02]] };
	CLIPS.web_parado = move({ len, loop: true, every: 6, late: { H: 2, LA: 3 }, more: breath(len, 4, .8) }, [
		[0, on(1, [2, -3, 0])], [64, on(1, [3, -3, 0])], [76, on(1, [-38, 4, -8])], [134, on(1, [-42, 6, -8])], [150, on(-1, [10, -3, 4])], [206, on(-1, [12, -3, 5])],
		[232, on(-1, [18, -20, 4], wrist)], [262, on(-1, [18, -22, 9], { LA: [[-.46, .02, -1.7], [-1.44, -.7, .04]] })], [292, on(-1, [18, -20, 6], wrist)], [324, on(0, [30, 8, 6])], [366, on(0, [32, 9, 6])], [388, on(1, [2, -3, 0])], [len, on(1, [2, -3, 0])]]);
}

// The guard: low and open, one hand ahead, the other high by the head, always about to go somewhere.
export const GUARD = { T: { yaw: -36, into: 17, up: -.44, forward: .04 }, H: [-4, -2, 0], RA: [[.86, .82, -.92], [1.52, -.58, .36]], LA: [[-.62, .18, -2.12], [-1.12, -.72, -.44]], R: { x: .62, z: .9, yaw: 20, knee: .2 }, L: { x: -.46, z: -.68, yaw: 6, knee: .34 } };
{
	const len = 80, p = (a, b) => but(GUARD, { T: { yaw: 4 * a, up: -.05 * Math.abs(b), right: .07 * b, forward: .05 * a, side: 1.2 * b }, H: [-4, -2, 3 * b], RA: [[.86 + .07 * b, .82 + .05 * a, -.92], [1.52 + .07 * b, -.58, .36]], LA: [[-.62 + .07 * b, .18 - .08 * a, -2.12 - .06 * a], [-1.12 + .07 * b, -.72, -.44]] });
	CLIPS.web_guarda = move({ len, loop: true, every: 5, late: { H: 2, LA: 4, RA: 2 }, more: breath(len, 2, .6) }, [[0, p(0, 1)], [20, p(1, 0)], [40, p(0, -1)], [60, p(-1, 0)], [len, p(0, 1)]]);
}

// The combo. 1: the left, from where it is, with the shoulder thrown behind it.
export const jab = { T: { yaw: -68, into: 12, up: -.36, forward: .55 }, H: [0, -3, 4], LA: [[.1, .74, -3.5], [-.34, .5, -1.55]], RA: [[.72, .62, -.35], [1.05, -.5, 1.22]], L: { x: -.3, z: -1.02, yaw: 6, knee: .3 }, R: { x: .32, z: 1.15, yaw: 14 } };
export const jab2 = but(jab, { T: { yaw: -5, into: 1, forward: .08 }, LA: [[.24, .7, -3.52], [-.26, .5, -1.6]] });
blow('web_jab', CLIPS, { len: 42, home: GUARD, from: GUARD, on: jab, held: jab2,
	load: { T: { yaw: 6, into: 14, up: -.56, forward: .02 }, H: [0, -2, 0], LA: [[-1.3, .25, -.55], [-1.35, -.2, 1.4]], RA: [[.72, .86, -1.05], [1.38, -.5, .26]], R: { x: .6, z: .8, yaw: 16, knee: .3 }, L: { x: -.5, z: -.7, yaw: 6, knee: .34 } } });
// 2: the right goes through where the left was.
export const cross = { T: { yaw: 70, into: 16, up: -.34, forward: .62 }, H: [0, -3, -4], RA: [[-.12, .6, -3.55], [.32, .5, -1.6]], LA: [[-1.72, .5, .35], [-.72, .5, 2.05]], R: { x: .3, z: -1, yaw: 6, knee: .3 }, L: { x: -.32, z: 1.22, yaw: 14 } };
export const cross2 = but(cross, { T: { yaw: 6, into: 1, forward: .08 }, RA: [[-.28, .54, -3.58], [.26, .48, -1.68]], LA: [[-1.78, .5, .5], [-.64, .48, 2.1]] });
blow('web_cruzado', CLIPS, { len: 44, home: GUARD, from: jab2, on: cross, held: cross2,
	load: { T: { yaw: -76, into: 4, up: -.42, forward: .3 }, H: [0, -3, 2], RA: [[1.15, .55, .35], [.45, .35, 2.2]], LA: [[.1, .72, -2.5], [-.55, .3, -.75]], L: { x: -.3, z: -.8, yaw: 6, knee: .3 }, R: { x: .34, z: .95, yaw: 16, knee: .1 } } });
// 3: he goes on turning and the left heel comes out behind him.
const TURN = 360, heel = { T: { yaw: 186, into: -44, up: -.22, forward: .42 }, H: [262, 6, 0], LA: [[1.7, .05, .45], [.65, .62, 1.75]], RA: [[-1.35, -.9, .75], [-.95, .55, 1.95]], L: { x: .12, z: -3.05, y: 2.75, yaw: 0, toes: 1 }, R: { x: -.32, z: .42, yaw: 6, toes: 1 } };
const heel2 = but(heel, { T: { yaw: 8, into: -3, forward: .05 }, L: { x: .1, z: -.08, y: .06 } });
export const HOME = but(GUARD, { T: { yaw: TURN } });
blow('web_giro', CLIPS, { len: 48, home: HOME, from: cross2, on: heel, held: heel2, back: { T: { up: -.12 } },
	load: { T: { yaw: 138, into: -4, up: -.5, forward: .35 }, H: [215, -2, 0], RA: [[-1.55, .15, -.95], [-.62, .3, .78]], LA: [[.2, .3, 1.9], [-.85, .45, .22]], R: { x: -.1, z: -.05, yaw: 10, knee: .2 }, L: { x: .25, z: .85, y: .75, yaw: 0, knee: .35 } } });
// 4: down, and over backwards: the foot goes up through the chin and he comes round to stand where he was.
{
	const flip = (yaw, lean, up, forward, r, l, arms, nod = 0) => { const T = { yaw, into: lean, up, forward }; return { T: { twist: yaw, lean, tilt: 0, up, forward }, H: { nod, turn: 0 }, ...arms, R: under({ yaw, into: lean, up, forward }, r, { toes: 1, yaw: 0 }), L: under(T, l, { toes: 1, yaw: 0 }) }; };
	const low = { T: { yaw: 338, into: 22, up: -.95, forward: .1 }, H: [360, -4, 0], RA: [[1.75, -1.35, .55], [1.35, .2, 1.65]], LA: [[-1.55, -1.45, .1], [-1.4, .05, 1.3]], R: { x: .55, z: .45, yaw: 10, knee: .3, toes: 1 }, L: { x: -.55, z: -.45, yaw: 10, knee: .4, toes: 1 } };
	const up = { RA: { raise: 168, spread: 16, up: .2 }, LA: { raise: 176, spread: 16, up: .2 } }, tuck = { RA: { raise: 120, spread: 30 }, LA: { raise: 120, spread: 30 } }, out = { RA: { raise: 74, spread: 46 }, LA: { raise: 74, spread: 46 } };
	const land = { T: { twist: 330, lean: -336, up: -1, forward: -.15 }, H: { nod: -10, turn: 26 }, RA: { raise: 40, spread: 34 }, LA: { raise: 66, spread: 20 }, R: { x: .72, z: .7, yaw: 16, knee: .3, toes: 1 }, L: { x: -.55, z: -.6, yaw: 8, knee: .45, toes: 1 } };
	const g = GUARD.T, end = { ...HOME, T: { twist: 324, lean: -360 + 13.8, tilt: -10, up: g.up, forward: g.forward }, H: { nod: -6, turn: 32 } };
	CLIPS.web_mortal = move({ len: 66, hit: 14, hold: 18, fast: 36 }, [[0, heel2], [6, low], [10, flip(352, -26, .5, .1, [.5, -2.7, -.9], [-.5, -2.85, .4], up, 8)],
		[14, flip(358, -84, 1.15, .1, [.42, -3.05, -.75], [-.5, -2.4, .55], up, -6)], [19, flip(358, -168, 1.7, -.05, [.45, -2.7, -1.3], [-.5, -2.5, -.2], tuck, 14)], [25, flip(352, -262, 1.25, -.15, [.5, -2.35, -1.2], [-.5, -2.5, -.9], out, 14)],
		[31, land], [38, { ...land, T: { ...land.T, up: -1.08, lean: -333 } }], [66, end]]);
}

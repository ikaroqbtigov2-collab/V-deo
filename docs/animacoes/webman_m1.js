// Web-Man, standing and hitting: how he waits, his guard and the four blows of the combo (see golpe.js for the way they are made).
import { move, chain, but, breath, under } from './golpe.js';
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
	CLIPS.web_guarda = move({ len, loop: true, every: 5, late: { H: 2, LA: 4, RA: 2 }, more: breath(len, 2, .6) }, [[0, p(0, 2)], [20, p(2, 0)], [40, p(0, -2)], [60, p(-2, 0)], [len, p(0, 2)]]);
}

// Blows at full stretch, for the moves that end in one: the left, with the shoulder thrown behind it,
export const jab = { T: { yaw: -68, into: 12, up: -.36, forward: .55 }, H: [0, -3, 4], LA: [[.1, .74, -3.5], [-.34, .5, -1.55]], RA: [[.72, .62, -.35], [1.05, -.5, 1.22]], L: { x: -.3, z: -1.02, yaw: 6, knee: .3 }, R: { x: .32, z: 1.15, yaw: 14 } };
export const jab2 = but(jab, { T: { yaw: -5, into: 1, forward: .08 }, LA: [[.24, .7, -3.52], [-.26, .5, -1.6]] });
// and the right through where the left was.
export const cross = { T: { yaw: 70, into: 16, up: -.34, forward: .62 }, H: [0, -3, -4], RA: [[-.12, .6, -3.55], [.32, .5, -1.6]], LA: [[-1.72, .5, .35], [-.72, .5, 2.05]], R: { x: .3, z: -1, yaw: 6, knee: .3 }, L: { x: -.32, z: 1.22, yaw: 14 } };
export const cross2 = but(cross, { T: { yaw: 6, into: 1, forward: .08 }, RA: [[-.28, .54, -3.58], [.26, .48, -1.68]], LA: [[-1.78, .5, .5], [-.64, .48, 2.1]] });
// The combo, one movement that keeps turning the same way: left jab, right cross, the cross carries him round and the left heel
// comes out behind it, and what is left of the turn goes into a somersault with a foot through the chin.
const TURN = 360;
export const HOME = but(GUARD, { T: { yaw: TURN } });
{
	const R = (z, turn, more) => ({ x: .56, z, yaw: 20, toes: turn, knee: .22, ...more }), L = (z, turn, more) => ({ x: -.46, z, yaw: 6, toes: turn, knee: .36, ...more });
	const flip = (yaw, lean, up, forward, r, l, arms, nod = 0) => { const T = { yaw, into: lean, up, forward }; return { T: { twist: yaw, lean, tilt: 0, up, forward }, H: { nod, turn: 0 }, ...arms, R: under(T, r, { toes: 1, yaw: 0 }), L: under(T, l, { toes: 1, yaw: 0 }) }; };
	const up = { RA: { raise: 158, spread: 20, up: .2 }, LA: { raise: 164, spread: 20, up: .2 } }, tuck = { RA: { raise: 112, spread: 30 }, LA: { raise: 112, spread: 30 } }, out = { RA: { raise: 74, spread: 46 }, LA: { raise: 74, spread: 46 } };
	const land = { T: { twist: 330, lean: -336, up: -.98, forward: -.15 }, H: { nod: -10, turn: 26 }, RA: { raise: 40, spread: 34 }, LA: { raise: 66, spread: 20 }, R: { x: .72, z: .7, yaw: 16, knee: .3, toes: 1 }, L: { x: -.55, z: -.6, yaw: 8, knee: .45, toes: 1 } };
	const g = GUARD.T, end = { ...HOME, T: { twist: 324, lean: -360 + 13.8, tilt: -10, up: g.up, forward: g.forward }, H: { nod: -6, turn: 32 } };
	const keys = [
		[0, GUARD],
		[3, { T: { yaw: -14, into: 14, up: -.52, forward: .05 }, H: [-2, -2, 0], LA: [[-1.12, .28, -1.2], [-1.4, -.35, .7]], RA: [[.76, .82, -.98], [1.42, -.52, .32]], R: R(.88, .5), L: L(-.72, .5) }],
		[8, { T: { yaw: -44, into: 14, up: -.42, forward: .44 }, H: [0, -3, 4], LA: [[.0, .72, -3.2], [-.5, .45, -1.27]], RA: [[.7, .7, -.7], [1.22, -.52, .8]], R: R(.85, .3), L: L(-1.05, .3) }],
		[12, { T: { yaw: -64, into: 14, up: -.4, forward: .56 }, H: [0, -3, 5], LA: [[.26, .7, -3.48], [-.26, .5, -1.6]], RA: [[.9, .55, -.2], [.95, -.35, 1.5]], R: R(.82, .25), L: L(-1.05, .2) }],
		[18, { T: { yaw: -58, into: 8, up: -.52, forward: .36 }, H: [0, -3, 2], LA: [[-.2, .66, -2.3], [-1.05, -.3, -.75]], RA: [[1.35, .45, .15], [.72, .1, 2.02]], R: R(.8, .3, { knee: .34 }), L: L(-1.05, .2) }],
		[27, { T: { yaw: 36, into: 17, up: -.4, forward: .58 }, H: [0, -3, -4], RA: [[.0, .62, -3.32], [.55, .46, -1.42]], LA: [[-1.3, .6, -.75], [-1.05, .0, 1.12]], R: R(.55, .55), L: L(-1.25, .35) }],
		[31, { T: { yaw: 66, into: 18, up: -.38, forward: .7 }, H: [6, -3, -4], RA: [[-.34, .54, -3.55], [.26, .46, -1.64]], LA: [[-1.62, .5, .05], [-.88, .3, 1.88]], R: R(.42, .72), L: L(-1.25, .6) }],
		[38, { T: { yaw: 128, into: 4, up: -.52, forward: .5 }, H: [70, -3, 0], RA: [[-1.4, .2, -1.55], [-.72, .28, .33]], LA: [[-.3, .3, 1.75], [-1.15, .4, -.07]], R: { x: .1, z: -.3, yaw: 10, knee: .24, toes: .9 }, L: { x: -.1, z: .8, y: .5, yaw: 0, knee: .4, toes: .9 } }],
		[46, { T: { yaw: 178, into: -40, up: -.24, forward: .42 }, H: [255, 5, 0], LA: [[1.6, .0, .5], [.6, .5, 1.95]], RA: [[-1.35, -.7, .5], [-1.0, .55, 1.85]], L: { x: -.1, z: -3.0, y: 2.6, yaw: 0, toes: 1 }, R: { x: -.22, z: .3, yaw: 6, toes: 1 } }],
		[51, { T: { yaw: 214, into: -38, up: -.22, forward: .36 }, H: [286, 6, 0], LA: [[1.75, .05, -.35], [1.0, .6, 1.4]], RA: [[-1.0, -.8, 1.0], [-1.15, .5, 2.4]], L: { x: 1.15, z: -2.6, y: 2.45, yaw: 0, toes: 1 }, R: { x: -.22, z: .32, yaw: 6, toes: 1 } }],
		[59, { T: { yaw: 312, into: 8, up: -.72, forward: .16 }, H: [350, -2, 0], RA: [[1.35, -1.0, .75], [1.2, .25, 2.2]], LA: [[-1.1, -.7, -1.1], [-1.45, .1, .6]], R: { x: .5, z: .5, yaw: 10, knee: .3, toes: 1 }, L: { x: -.45, z: -.35, y: .5, yaw: 10, knee: .6, toes: 1 } }],
		[63, { T: { yaw: 342, into: 20, up: -.98, forward: .1 }, H: [360, -4, 0], RA: [[1.7, -1.3, .1], [1.4, .1, 1.45]], LA: [[-1.5, -1.35, -.35], [-1.45, .05, 1.1]], R: { x: .55, z: .45, yaw: 10, knee: .3, toes: 1 }, L: { x: -.55, z: -.45, yaw: 10, knee: .42, toes: 1 } }],
		[67, flip(353, -26, .35, .1, [.5, -2.7, -.9], [-.5, -2.85, .4], up, 8)], [71, flip(358, -80, 1.05, .1, [.42, -3.05, -.75], [-.5, -2.4, .55], up, -6)],
		[76, flip(359, -160, 1.65, -.05, [.45, -2.7, -1.3], [-.5, -2.5, -.2], tuck, 14)], [82, flip(352, -256, 1.25, -.15, [.5, -2.35, -1.2], [-.5, -2.5, -.9], out, 14)],
		[89, land], [97, { ...land, T: { ...land.T, up: -1.06, lean: -333 } }], [123, end]];
	chain(CLIPS, keys, [{ id: 'web_jab', at: 8, hit: 8, len: 42, home: GUARD }, { id: 'web_cruzado', at: 27, hit: 8, len: 44, home: GUARD }, { id: 'web_giro', at: 46, hit: 8, len: 48, home: HOME }, { id: 'web_mortal', at: 71, hit: 14, len: 66, hold: 18 }]);
}

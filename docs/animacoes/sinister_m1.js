// Sinister, standing and hitting. A hunter: he does not hurry, he does not look away, and every blow is for the place that
// hurts. As in unbreakable_m1.js, the end of a blow (frame 19) is already the load of the next one, and he walks into them.
import { walked, fist } from './passo.js';
export const CLIPS = {};
export const R = (p, lift) => T => fist(T, 1, p, lift), L = (p, lift) => T => fist(T, -1, p, lift);
export const over = (p, more) => { const out = { ...p }; for (const k in more) out[k] = typeof more[k] === 'function' ? more[k] : { ...p[k], ...more[k] }; return out; };
const TAU = Math.PI * 2;

// Standing: side on, the chin down, the eyes up. The weight hardly moves; what moves is the head, slowly, as if he were
// choosing. Once a loop the right hand comes up in front of him and shuts.
{
	const len = 540, on = side => ({ T: { lean: 2, twist: -20 + 2 * side, tilt: 2 * side, right: .07 * side, up: -.1 }, H: { nod: 9, turn: 18 - 2 * side, tilt: -1.5 * side }, RA: { raise: 3, swing: 0, spread: 10, up: -.05 }, LA: { raise: 12, swing: 6, spread: 11, up: -.05, forward: .05 } });
	const tilt = over(on(-1), { T: { twist: -15 }, H: { nod: 7, turn: 12, tilt: 17 } });
	const body = [
		[0, on(1)], [80, on(1)], [140, on(-1)], [196, tilt], [262, over(tilt, { H: { tilt: 14, turn: 15 } })], [310, over(on(-1), { H: { tilt: 0 } })],
		[352, { T: { lean: 3, twist: -4, tilt: -1, right: 0, up: -.12 }, H: { nod: 13, turn: 0, tilt: 2 }, RA: R([.95, .55, -1.55]), LA: { raise: 6, swing: 4, spread: 10, up: -.05 } }],
		[374, { T: { lean: 3.5, twist: -2, tilt: -1, right: 0, up: -.13 }, H: { nod: 16, turn: -4, tilt: 3 }, RA: R([.8, .75, -1.62]), LA: { raise: 5, swing: 4, spread: 10, up: -.05 } }],
		[396, { T: { lean: 4, twist: -4, tilt: -.5, right: .02, up: -.15 }, H: { nod: 17, turn: -4, tilt: 3 }, RA: R([.84, .52, -1.5]), LA: { raise: 5, swing: 4, spread: 11, up: -.06 } }],
		[424, { T: { lean: 3, twist: -8, tilt: 0, right: .04, up: -.13 }, H: { nod: 10, turn: 6, tilt: 1 }, RA: R([.9, .5, -1.48]), LA: { raise: 8, swing: 5, spread: 11, up: -.05 } }],
		[476, on(1)], [len, on(1)]];
	const feet = { R: [[0, { x: .74, z: .5, yaw: 26 }], [len, { x: .74, z: .5, yaw: 26 }]], L: [[0, { x: -.58, z: -.36, yaw: 3 }], [len, { x: -.58, z: -.36, yaw: 3 }]] };
	CLIPS.sin_parado = walked({ len, loop: true, at: Array.from({ length: len / 12 + 1 }, (_, i) => i * 12), late: { H: 5, LA: 4 }, more(f, p) {
		const b = lag => (1 - Math.cos((f - lag) / len * TAU * 4)) / 2; // slow, through the nose: the shoulders say it
		p.T.up += .045 * b(0); p.T.lean -= 1.6 * b(0); p.H.nod += 1.2 * b(8);
		for (const k of ['RA', 'LA']) { p[k].up += .055 * b(7); p[k].spread += 2 * b(12); }
	} }, body, feet);
}

// The guard covers nothing: low, both hands out in front and open, ready to take hold of something.
export const FEET = { R: { x: .74, z: .82, yaw: 28 }, L: { x: -.6, z: -.7, yaw: 3 } };
export const GUARD = { T: { lean: 19, twist: -26, tilt: 2, up: -.46, forward: .05 }, H: { nod: -9, turn: 22, tilt: -2 }, RA: R([1.5, -.35, -1.1]), LA: L([-1.05, .3, -2.05]) };
{
	const len = 108, p = (a, b) => over(GUARD, { T: { twist: -26 + 3 * a, right: .06 * b, tilt: 2 + 1.4 * b, forward: .05 + .05 * a, up: -.46 - .04 * Math.abs(b) }, H: { turn: 22 - 3 * a, tilt: -2 + 3 * b }, RA: R([1.5 + .1 * a, -.35 + .14 * b, -1.1 - .1 * a]), LA: L([-1.05 - .08 * b, .3 + .12 * a, -2.05 + .1 * b]) });
	CLIPS.sin_guarda = walked({ len, loop: true, at: Array.from({ length: 19 }, (_, i) => i * 6), late: { H: 6, LA: 5, RA: 3 }, more(f, q) { const b = (1 - Math.cos(f / len * TAU * 2)) / 2; q.T.up -= .04 * b; q.T.lean += 1.4 * b; } },
		[[0, p(0, 1)], [27, p(1, 0)], [54, p(0, -1)], [81, p(-1, 0)], [len, p(0, 1)]], { R: [[0, FEET.R], [len, FEET.R]], L: [[0, FEET.L], [len, FEET.L]] });
}

// The combo: the throat, the shin, the elbow, and the face into the street. 0 = the load, 8 = lands, 19 = the load of the next.
export const every = (hit, len) => [...new Set([0, 2, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19].map(f => f <= 8 ? Math.round(f * hit / 8) : f + hit - 8).concat(Array.from({ length: 40 }, (_, i) => hit + 14 + i * 4).filter(f => f < len), len))];
export const strike = (id, hit, len, keys, feet, hold = hit + 3) => { CLIPS[id] = walked({ len, hit, hold, at: every(hit, len), late: { H: -1 } }, [...keys, [len, GUARD]], { R: [...feet.R, [len, FEET.R]], L: [...feet.L, [len, FEET.L]] }); };
const COVER = R([1.05, .35, -.95]), COVERL = L([-1.05, .35, -.95]);
const loads = {
	throat: { T: { lean: 13, twist: 6, tilt: 3, up: -.42, forward: -.12 }, H: { nod: -4, turn: -4, tilt: 0 }, RA: R([1.35, .05, -.9]), LA: L([-1.35, .45, -.55]) },
	shin: { T: { lean: 6, twist: -52, tilt: 4, up: -.3, forward: .1 }, H: { nod: 2, turn: 44, tilt: -3 }, RA: R([1.75, .3, .35]), LA: L([-.9, .5, -1.6]) },
	elbow: { T: { lean: 16, twist: 48, tilt: 5, up: -.44, forward: .2 }, H: { nod: -9, turn: -40, tilt: -3 }, RA: R([.6, .45, -1.6]), LA: L([-1.95, .75, -.25]) },
	face: { T: { lean: 2, twist: -54, tilt: 8, up: -.3, forward: -.1 }, H: { nod: 0, turn: 46, tilt: -6 }, RA: R([1.7, 1.7, .55]), LA: L([-.55, .55, -1.75]) },
};
const steps = {
	throat: { R: { x: .72, z: .8, yaw: 26 }, L: { x: -.6, z: -.35, yaw: 4 } },
	shin: { R: { x: .72, z: 1.15, yaw: 30 }, L: { x: -.6, z: -.7, yaw: 8 } },
	elbow: { R: { x: .6, z: -.75, yaw: 6 }, L: { x: -.7, z: .7, yaw: 26 } },
	face: { R: { x: .7, z: .85, yaw: 24 }, L: { x: -.58, z: -.65, yaw: 4 } },
};
// Fingers straight to the throat: no turn to see coming, the whole arm's length in eight frames.
strike('sin_garganta', 8, 42, [[0, loads.throat], [2, over(loads.throat, { T: { twist: 11 }, LA: L([-1.4, .45, -.4]) })],
	[5, { T: { lean: 14, twist: -26, tilt: 0, up: -.4, forward: .3 }, H: { nod: -6, turn: 22, tilt: 1 }, RA: R([1.3, 0, -.75]), LA: L([-1.0, .95, -1.7]) }],
	[8, { T: { lean: 15, twist: -60, tilt: -4, up: -.4, forward: .74 }, H: { nod: -8, turn: 52, tilt: 4 }, RA: R([1.55, -.1, .15]), LA: L([-.02, 1.12, -3.25]) }],
	[11, { T: { lean: 16, twist: -64, tilt: -4, up: -.43, forward: .8 }, H: { nod: -9, turn: 55, tilt: 4 }, RA: R([1.62, -.05, .3]), LA: L([.05, 1.05, -3.22]) }],
	[15, { T: { lean: 11, twist: -58, tilt: 0, up: -.36, forward: .45 }, H: { nod: -3, turn: 49, tilt: 0 }, RA: R([1.72, .15, .35]), LA: L([-.5, .75, -2.4]) }], [19, loads.shin],
	[29, { T: { lean: 15, twist: -34, tilt: 2, up: -.4, forward: .06 }, H: { nod: -5, turn: 29, tilt: -2 }, RA: COVER, LA: L([-1, .4, -1.95]) }]],
{ R: [[0, steps.throat.R], [5, { x: .72, z: .95, yaw: 32 }], [9, { x: .72, z: 1.05, yaw: 36 }], [19, steps.shin.R], [27, { x: .74, z: 1.0, yaw: 28, y: .06 }], [34, FEET.R]],
	L: [[0, steps.throat.L], [3, { x: -.58, z: -.7, yaw: 2, y: .15 }], [6, { x: -.56, z: -1.1, yaw: 0 }], [10, { x: -.56, z: -1.05, yaw: 0 }], [19, steps.shin.L], [42, FEET.L]] });
// The shin into the side of the leg: low, flat, with the hip behind it. It comes down in front and is the next step.
strike('sin_canela', 8, 44, [[0, loads.shin], [2, over(loads.shin, { T: { twist: -58, up: -.34 } })],
	[5, { T: { lean: 0, twist: -14, tilt: 8, up: -.3, forward: .2 }, H: { nod: 6, turn: 14, tilt: -6 }, RA: R([1.75, .25, -.35]), LA: L([-1.15, .75, -1.3]) }],
	[8, { T: { lean: -7, twist: 32, tilt: 12, up: -.34, forward: .38 }, H: { nod: 12, turn: -26, tilt: -9 }, RA: R([1.95, .1, .55]), LA: L([-1.0, .95, -.75]) }],
	[11, { T: { lean: -5, twist: 50, tilt: 11, up: -.36, forward: .42 }, H: { nod: 11, turn: -42, tilt: -8 }, RA: R([1.75, .2, .55]), LA: L([-1.2, .9, -.35]) }],
	[15, { T: { lean: 9, twist: 52, tilt: 8, up: -.4, forward: .32 }, H: { nod: -3, turn: -44, tilt: -5 }, RA: R([1.1, .4, -.95]), LA: L([-1.75, .8, -.2]) }], [19, loads.elbow],
	[31, { T: { lean: 15, twist: 6, tilt: 3, up: -.42, forward: .1 }, H: { nod: -7, turn: -5, tilt: -2 }, RA: R([1.15, .1, -1.25]), LA: L([-1.25, .45, -1.2]) }]],
{ R: [[0, steps.shin.R], [2, { x: .72, z: 1.1, yaw: 30, y: .1 }], [5, { x: 1.05, z: -.5, yaw: 12, y: .8 }], [8, { x: .25, z: -2.35, yaw: 0, y: 1.0 }], [11, { x: -.35, z: -2.3, yaw: -8, y: .95 }], [15, { x: .3, z: -1.35, yaw: 0, y: .45 }], [18, { x: .6, z: -.8, yaw: 6 }], [19, steps.elbow.R], [28, { x: .66, z: .1, yaw: 14, y: .16 }], [37, FEET.R]],
	L: [[0, steps.shin.L], [5, { x: -.6, z: -.45, yaw: 22 }], [8, { x: -.6, z: -.35, yaw: 40 }], [11, { x: -.6, z: -.2, yaw: 42 }], [19, steps.elbow.L], [30, { x: -.66, z: .3, yaw: 18, y: .12 }], [39, FEET.L]] });
// The elbow, level with the jaw: the forearm shut, the hips round over the front foot.
strike('sin_cotovelo', 8, 46, [[0, loads.elbow], [2, over(loads.elbow, { T: { twist: 53, up: -.47 } })],
	[5, { T: { lean: 15, twist: 8, tilt: 1, up: -.42, forward: .56 }, H: { nod: -9, turn: -6, tilt: 0 }, RA: R([1.0, .5, -1.0]), LA: { raise: 92, swing: 34, spread: 0, forward: -.05, up: .35 } }],
	[8, { T: { lean: 14, twist: -46, tilt: -5, up: -.38, forward: 1.12 }, H: { nod: -9, turn: 40, tilt: 4 }, RA: R([1.45, .4, -.1]), LA: { raise: 94, swing: 66, spread: 0, forward: .3, up: .42, right: -.05 } }],
	[11, { T: { lean: 15, twist: -68, tilt: -5, up: -.42, forward: 1.16 }, H: { nod: -10, turn: 58, tilt: 4 }, RA: R([1.6, .5, .3]), LA: { raise: 93, swing: 74, spread: 0, forward: .3, up: .38, right: -.05 } }],
	[15, { T: { lean: 8, twist: -62, tilt: 3, up: -.34, forward: .5 }, H: { nod: -5, turn: 53, tilt: -2 }, RA: R([1.8, 1.1, .5]), LA: L([-.35, .6, -1.85]) }], [19, loads.face],
	[31, { T: { lean: 14, twist: -36, tilt: 3, up: -.4, forward: .02 }, H: { nod: -6, turn: 31, tilt: -2 }, RA: R([1.6, .3, -.5]), LA: L([-.9, .4, -1.95]) }]],
{ R: [[0, steps.elbow.R], [3, { x: .58, z: -1.0, yaw: 2, y: .1 }], [6, { x: .56, z: -1.2, yaw: 8 }], [10, { x: .56, z: -1.05, yaw: 14 }], [14, { x: .6, z: .1, yaw: 14, y: .3 }], [18, { x: .7, z: .85, yaw: 24 }], [19, steps.face.R], [46, FEET.R]],
	L: [[0, steps.elbow.L], [5, { x: -.68, z: .8, yaw: 42 }], [8, { x: -.66, z: .85, yaw: 52 }], [10, { x: -.64, z: .8, yaw: 40, y: .08 }], [14, { x: -.6, z: -.1, yaw: 12, y: .35 }], [18, { x: -.58, z: -.65, yaw: 4 }], [19, steps.face.L], [40, FEET.L]] });
// The open hand comes from above, shuts on the face and does not stop until the asphalt. He stays there a moment, looking.
strike('sin_crava', 14, 84, [[0, loads.face], [4, over(loads.face, { T: { lean: -7, twist: -62, up: -.22, forward: -.2 }, H: { nod: 9, turn: 52 }, RA: R([1.65, 2.15, .75], .2) })],
	[8, { T: { lean: -4, twist: -46, tilt: 5, up: -.16, forward: .1 }, H: { nod: 7, turn: 38, tilt: -4 }, RA: R([1.5, 2.6, -.35], .4), LA: L([-.8, .8, -1.55]) }],
	[11, { T: { lean: 16, twist: -4, tilt: 0, up: -.36, forward: .6 }, H: { nod: -6, turn: 4, tilt: 0 }, RA: R([.95, 2.0, -2.35], .55), LA: L([-1.45, .5, -.8]) }],
	[14, { T: { lean: 42, twist: 30, tilt: -5, up: -.82, forward: .95 }, H: { nod: -26, turn: -24, tilt: 4 }, RA: R([.12, .45, -3.1], .3), LA: L([-1.75, .35, .15]) }],
	[19, { T: { lean: 58, twist: 22, tilt: -3, up: -1.42, forward: .95 }, H: { nod: -26, turn: -14, tilt: 3 }, RA: R([.05, -2.35, -2.85]), LA: L([-1.75, .1, .5]) }],
	[24, { T: { lean: 61, twist: 22, tilt: -3, up: -1.52, forward: .92 }, H: { nod: -28, turn: -14, tilt: 3 }, RA: R([.05, -2.6, -2.8]), LA: L([-1.75, .05, .55]) }],
	[46, { T: { lean: 56, twist: 18, tilt: -2, up: -1.42, forward: .9 }, H: { nod: -30, turn: -8, tilt: 10 }, RA: R([.1, -2.55, -2.8]), LA: L([-1.7, .05, .4]) }],
	[66, { T: { lean: 32, twist: -4, tilt: 1, up: -.85, forward: .4 }, H: { nod: -15, turn: 6, tilt: 2 }, RA: R([1.2, -.9, -1.5]), LA: L([-1.35, .15, -1.1]) }]],
{ R: [[0, steps.face.R], [4, { x: .72, z: .95, yaw: 28 }], [8, { x: .7, z: 1.0, yaw: 26 }], [14, { x: .68, z: 1.6, yaw: 16, y: .1 }], [19, { x: .68, z: 1.95, yaw: 14, y: .12 }], [46, { x: .68, z: 1.95, yaw: 14, y: .12 }], [58, { x: .7, z: 1.5, yaw: 20, y: .1 }], [70, FEET.R]],
	L: [[0, steps.face.L], [4, { x: -.58, z: -.5, yaw: 4, y: .16 }], [9, { x: -.62, z: -1.1, yaw: 6, y: .25 }], [13, { x: -.68, z: -1.45, yaw: 8 }], [50, { x: -.68, z: -1.4, yaw: 8 }], [66, { x: -.62, z: -.95, yaw: 4, y: .1 }], [74, FEET.L]] }, 40);

// Won: he looks at what is left, runs a thumb across his own throat, and has already lost interest.
{
	const down = { T: { lean: 9, twist: -8, up: -.16 }, H: { nod: 24, turn: 6, tilt: 4 }, RA: { raise: 4, swing: 4, spread: 12 }, LA: { raise: 8, swing: 6, spread: 12 } };
	const from = { T: { lean: 1, twist: -14, tilt: 1, up: -.1 }, H: { nod: 2, turn: 13, tilt: 6 }, RA: R([-.75, 1.0, -.95], .1), LA: { raise: 5, swing: 4, spread: 11 } };
	const to = { T: { lean: -1, twist: 6, tilt: -1, up: -.08 }, H: { nod: -5, turn: -4, tilt: -3 }, RA: R([1.15, 1.12, -.95], .1), LA: { raise: 2, swing: 2, spread: 12 } };
	const end = { T: { lean: -2, twist: -20, up: -.07 }, H: { nod: 10, turn: 17, tilt: 0 }, RA: { raise: 2, swing: 0, spread: 11 }, LA: { raise: 10, swing: 6, spread: 11 } }, A = { x: .74, z: .5, yaw: 26 }, B = { x: -.58, z: -.36, yaw: 3 };
	CLIPS.sin_vitoria = walked({ len: 174, hold: 140, late: { H: 3 } }, [[0, GUARD], [26, down], [54, over(down, { H: { tilt: 10, nod: 26 } })], [80, from], [90, over(from, { T: { twist: -11 } })], [110, to], [122, over(to, { RA: R([1.45, .75, -1.05]) })], [146, end], [174, over(end, { T: { up: -.1 }, H: { nod: 11 } })]],
		{ R: [[0, FEET.R], [14, { x: .74, z: .65, yaw: 27, y: .12 }], [24, A], [174, A]], L: [[0, FEET.L], [26, FEET.L], [36, { x: -.58, z: -.5, yaw: 3, y: .1 }], [46, B], [174, B]] });
}

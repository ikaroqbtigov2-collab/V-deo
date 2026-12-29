// Unbreakable, standing and hitting: how he waits, his guard and the four blows of the combo. One line of movement: the end
// of a blow (frame 19, when the next one may start) is already the load of the next, and he steps forward with every one.
import { walked, fist } from './passo.js';
export const CLIPS = {};
const R = (p, lift) => T => fist(T, 1, p, lift), L = (p, lift) => T => fist(T, -1, p, lift), over = (p, more) => { const out = { ...p }; for (const k in more) out[k] = typeof more[k] === 'function' ? more[k] : { ...p[k], ...more[k] }; return out; };
const bell = (f, a, b, c, d) => { const s = x => { const k = Math.min(1, Math.max(0, x)); return k * k * (3 - 2 * k); }; return s((f - a) / (b - a)) * (1 - s((f - c) / (d - c))); }; // up from a to b, down from c to d

// Standing: a big man who cannot wait. Heavy on one leg, then the other; rolls a shoulder and cracks the neck; fist into the palm.
{
	const len = 540, TAU = Math.PI * 2;
	const on = side => ({ T: { lean: -1, twist: -10 + 4 * side, tilt: 3.2 * side, right: .1 * side, up: -.1 }, H: { nod: -7, turn: 10 - 3 * side, tilt: -2.4 * side }, RA: { raise: 7, swing: 6, spread: 13, up: -.04 }, LA: { raise: 15, swing: 8, spread: 12, up: -.04, forward: .06 } });
	const body = [
		[0, on(1)], [96, over(on(1), { T: { twist: -7 } })], [150, on(-1)],
		// the right shoulder goes up and round, the neck to the other side
		[196, over(on(-1), { H: { turn: 16 } })], [222, over(on(-1), { T: { lean: -3, twist: -8 }, H: { nod: 0, turn: 6, tilt: 15 }, RA: { up: .2, forward: .1, spread: 17 } })], [244, over(on(-1), { T: { lean: -5, twist: -22 }, H: { nod: 3, turn: 14, tilt: 17 }, RA: { up: .12, forward: -.2, spread: 20, raise: -4 } })],
		[272, over(on(-1), { T: { twist: -15 }, H: { nod: -6, turn: 12, tilt: -9 }, RA: { up: -.08, forward: -.06, spread: 15 } })], [300, over(on(-1), { H: { tilt: 0 } })],
		// the left hand waits in front of the chest, the right fist goes into it and leans
		[336, { T: { lean: 1, twist: -26, tilt: -1, right: 0, up: -.16 }, H: { nod: -10, turn: 24, tilt: 0 }, RA: R([1.5, -.1, -.5]), LA: L([-.55, .28, -1.62]) }],
		[352, { T: { lean: 0, twist: -30, tilt: 0, right: .02, up: -.17 }, H: { nod: -9, turn: 27, tilt: 0 }, RA: R([1.35, .3, -.45]), LA: L([-.3, .32, -1.7]) }],
		[362, { T: { lean: 6, twist: -2, tilt: 1, right: .04, up: -.24 }, H: { nod: -15, turn: 2, tilt: 2 }, RA: R([.12, .3, -1.62]), LA: L([-.3, .3, -1.72]) }],
		[372, { T: { lean: 7.5, twist: 4, tilt: 1.5, right: .05, up: -.27 }, H: { nod: -16, turn: -3, tilt: 3 }, RA: R([.02, .26, -1.6]), LA: L([-.42, .27, -1.66]) }],
		[404, { T: { lean: 6, twist: 1, tilt: 2, right: .06, up: -.23 }, H: { nod: -13, turn: 0, tilt: 4 }, RA: R([.04, .3, -1.58]), LA: L([-.4, .3, -1.64]) }],
		[446, over(on(1), { T: { lean: 1, twist: -6 }, H: { nod: -8 }, RA: { raise: 20, spread: 15 }, LA: { raise: 26, spread: 14 } })], [486, on(1)], [len, on(1)]];
	const feet = { R: [[0, { x: .72, z: .28, yaw: 13 }]], L: [[0, { x: -.66, z: -.3, yaw: 9 }]] };
	for (const s of 'RL') feet[s].push([len, feet[s][0][1]]);
	CLIPS.unb_parado = walked({ len, loop: true, at: Array.from({ length: len / 9 + 1 }, (_, i) => i * 9), late: { H: 5, LA: 3, RA: 2 }, more(f, p) {
		// breath: four to the loop, in the chest first, then the shoulders, the hands last
		const b = lag => (1 - Math.cos((f - lag) / len * TAU * 4)) / 2;
		p.T.up += .06 * b(0); p.T.lean -= 2.2 * b(0); p.H.nod += 1.6 * b(8);
		for (const k of ['RA', 'LA']) { p[k].up += .07 * b(7); p[k].spread += 3.2 * b(12) * (1 - bell(f, 320, 340, 404, 440)); }
	} }, body, feet);
}

// The guard: nothing covers him. One fist loaded by the ribs, the other forearm out in front, up on the balls of the feet.
const FEET = { R: { x: .7, z: .72, yaw: 24 }, L: { x: -.58, z: -.62, yaw: 4 } };
const GUARD = { T: { lean: 9, twist: -30, tilt: 2, up: -.26 }, H: { nod: -7, turn: 26, tilt: -2 }, RA: { raise: 62, swing: 10, spread: 12, forward: -.42, up: -.2 }, LA: { raise: 116, swing: 14, spread: 0, forward: .5, up: -.55 } };
{
	const len = 96, p = (a, b) => over(GUARD, { T: { twist: -30 + 4 * a, right: .07 * b, tilt: 2 + 1.6 * b, forward: .06 * a, up: -.26 - .045 * Math.abs(b) }, H: { turn: 26 - 4 * a }, RA: { up: -.2 + .05 * a, forward: -.42 - .06 * b }, LA: { raise: 116 + 6 * b, up: -.55 - .05 * a, forward: .5 + .07 * a } });
	CLIPS.unb_guarda = walked({ len, loop: true, at: Array.from({ length: 17 }, (_, i) => i * 6), late: { H: 4, LA: 6, RA: 3 }, more(f, q) { const b = (1 - Math.cos(f / len * Math.PI * 4)) / 2; q.T.up -= .05 * b; q.T.lean += 1.6 * b; q.RA.up += .05 * b; q.LA.up += .04 * b; } },
		[[0, p(0, 1)], [24, p(1, 0)], [48, p(0, -1)], [72, p(-1, 0)], [len, p(0, 1)]], { R: [[0, FEET.R], [len, FEET.R]], L: [[0, FEET.L], [len, FEET.L]] });
}

// The combo. f 0 = the load, 8 = lands, 11 = goes on through, 19 = the load of the next, then home if there is no next.
const CHIN = { raise: 138, swing: 44, forward: .3, up: -.3 }, RIBS = { raise: 58, swing: 14, spread: 10, forward: -.3, up: -.15 }; // where the hand that does not hit goes: with the chest
const HOME = len => [[len, GUARD]], every = (hit, len) => [...new Set([0, 2, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19].map(f => f <= 8 ? Math.round(f * hit / 8) : f + hit - 8).concat(Array.from({ length: 40 }, (_, i) => hit + 14 + i * 3).filter(f => f < len), len))];
const loads = {
	over: { T: { lean: -3, twist: -56, tilt: 9, up: -.24, forward: -.22 }, H: { nod: 0, turn: 48, tilt: -7 }, RA: R([1.62, 1.75, .95]), LA: L([-.35, .95, -1.95]) },
	hook: { T: { lean: 13, twist: 54, tilt: 9, up: -.46, forward: .22 }, H: { nod: -10, turn: -44, tilt: -4 }, RA: CHIN, LA: L([-2.05, .5, -.1]) },
	ram: { T: { lean: 24, twist: -34, tilt: 5, up: -.72, forward: .12 }, H: { nod: -20, turn: 30, tilt: -3 }, RA: { raise: 44, swing: 26, spread: 4, forward: .05, up: -.3 }, LA: { raise: 100, swing: 14, spread: 0, forward: .4, up: -.1 } },
	leap: { T: { lean: 26, twist: -46, tilt: 6, up: -.86, forward: -.1 }, H: { nod: -20, turn: 42, tilt: -4 }, RA: { raise: 60, swing: 6, spread: 18, forward: -.6, up: -.1 }, LA: L([-.35, .45, -1.75]) },
};
const steps = { // where the feet are at the load; the root moves on about a stud and a half after each blow, so a planted foot falls back
	over: { R: { x: .72, z: .8, yaw: 26 }, L: { x: -.55, z: -.55, yaw: 3 } },
	hook: { R: { x: .55, z: -.72, yaw: 4 }, L: { x: -.72, z: .62, yaw: 26 } },
	ram: { R: { x: .58, z: -.6, yaw: 4 }, L: { x: -.66, z: .82, yaw: 26 } },
	leap: { R: { x: .7, z: .75, yaw: 22 }, L: { x: -.56, z: -.6, yaw: 5 } },
};
const strike = (id, hit, len, keys, feet) => { CLIPS[id] = walked({ len, hit, hold: hit + 3, at: every(hit, len), late: { H: -1 } }, [...keys, ...HOME(len)], { R: [...feet.R, [len, FEET.R]], L: [...feet.L, [len, FEET.L]] }); };

// Overhand right: from behind the ear, over the top and down through the face. The left foot steps in, the right one drives.
{
	const hit = { T: { lean: 17, twist: 46, tilt: -7, up: -.4, forward: .72 }, H: { nod: -13, turn: -38, tilt: 6 }, RA: R([.12, 1, -3], .85), LA: L([-1.15, .1, -.55]) };
	const past = { T: { lean: 25, twist: 62, tilt: -9, up: -.52, forward: .82 }, H: { nod: -18, turn: -50, tilt: 7 }, RA: R([-.75, .05, -2.65], .6), LA: L([-1.5, .2, -.1]) };
	strike('unb_soco1', 8, 46, [[0, loads.over], [2, over(loads.over, { T: { twist: -60, lean: -5 }, RA: R([1.7, 1.75, 1.05]) })],
		[5, { T: { lean: 5, twist: -14, tilt: 2, up: -.3, forward: .22 }, H: { nod: -5, turn: 13, tilt: -2 }, RA: R([1.7, 2.1, -.95], .3), LA: L([-.75, .6, -1.35]) }], [8, hit], [11, past],
		[15, { T: { lean: 20, twist: 60, tilt: 0, up: -.52, forward: .55 }, H: { nod: -14, turn: -49, tilt: 0 }, RA: R([-.1, .35, -2.1]), LA: L([-1.85, .4, -.05]) }], [19, loads.hook],
		[30, { T: { lean: 13, twist: 8, tilt: 4, up: -.36, forward: .12 }, H: { nod: -9, turn: -6, tilt: -2 }, RA: { raise: 96, swing: 26, spread: 4, forward: .05, up: -.25 }, LA: L([-1.2, .4, -1.3]) }]],
	{ R: [[0, steps.over.R], [5, { x: .7, z: .95, yaw: 40 }], [8, { x: .66, z: 1.1, yaw: 48 }], [10, { x: .62, z: 1.2, yaw: 34, y: .05 }], [14, { x: .58, z: .15, yaw: 10, y: .42 }], [18, { x: .55, z: -.72, yaw: 4 }], [19, steps.hook.R], [30, { x: .62, z: .1, yaw: 14, y: .16 }], [38, FEET.R]],
		L: [[0, steps.over.L], [3, { x: -.54, z: -.8, yaw: 2, y: .2 }], [6, { x: -.54, z: -1.12, yaw: 0 }], [9, { x: -.54, z: -1.02, yaw: 0 }], [19, steps.hook.L], [26, { x: -.7, z: .5, yaw: 18 }], [34, { x: -.62, z: -.3, yaw: 8, y: .14 }], [41, FEET.L]] });
}
// Left hook: the hips turn over the right foot and the forearm goes round level with the jaw.
{
	const hit = { T: { lean: 12, twist: -42, tilt: -6, up: -.44, forward: .74 }, H: { nod: -9, turn: 36, tilt: 4 }, RA: CHIN, LA: L([-.15, 1.0, -2.75]) };
	const past = { T: { lean: 13, twist: -66, tilt: -4, up: -.5, forward: .8 }, H: { nod: -10, turn: 54, tilt: 3 }, RA: over({ RA: CHIN }, { RA: { raise: 126, swing: 36 } }).RA, LA: L([1.2, .85, -2.35]) };
	strike('unb_gancho', 8, 46, [[0, loads.hook], [2, over(loads.hook, { T: { twist: 59, up: -.5 }, LA: L([-2.2, .5, .1]) })],
		[5, { T: { lean: 13, twist: 12, tilt: 1, up: -.46, forward: .46 }, H: { nod: -10, turn: -10, tilt: 0 }, RA: CHIN, LA: L([-2.2, .85, -1.65]) }], [8, hit], [11, past],
		[15, { T: { lean: 18, twist: -56, tilt: 1, up: -.62, forward: .5 }, H: { nod: -15, turn: 47, tilt: 0 }, RA: { raise: 84, swing: 30, spread: 2, forward: .15, up: -.3 }, LA: L([.5, .7, -2.15]) }], [19, loads.ram],
		[30, { T: { lean: 14, twist: -32, tilt: 3, up: -.42, forward: .06 }, H: { nod: -11, turn: 28, tilt: -2 }, RA: { raise: 52, swing: 18, spread: 8, forward: -.15, up: -.25 }, LA: L([-.5, .5, -1.85]) }]],
	{ R: [[0, steps.hook.R], [3, { x: .55, z: -.95, yaw: 2, y: .1 }], [6, { x: .55, z: -1.1, yaw: 8 }], [9, { x: .55, z: -1, yaw: 12 }], [13, { x: .56, z: -.3, yaw: 8, y: .14 }], [17, { x: .58, z: -.62, yaw: 4 }], [19, steps.ram.R], [30, { x: .64, z: .15, yaw: 14, y: .16 }], [38, FEET.R]],
		L: [[0, steps.hook.L], [5, { x: -.7, z: .78, yaw: 44 }], [8, { x: -.68, z: .92, yaw: 56 }], [11, { x: -.68, z: 1.15, yaw: 58 }], [15, { x: -.66, z: 1, yaw: 38, y: .1 }], [19, steps.ram.L], [26, { x: -.66, z: .6, yaw: 20 }], [34, { x: -.62, z: -.25, yaw: 8, y: .14 }], [41, FEET.L]] });
}
// The shoulder: sinks, and the legs put it into the chest from below.
{
	const hit = { T: { lean: 17, twist: 56, tilt: -9, up: -.34, forward: 1.2 }, H: { nod: -12, turn: -48, tilt: 7 }, RA: { raise: 52, swing: 62, spread: -4, forward: .22, up: -.3 }, LA: { raise: -4, swing: 0, spread: 24, forward: -.12 } };
	const past = { T: { lean: 10, twist: 70, tilt: -11, up: -.18, forward: 1.34 }, H: { nod: -8, turn: -58, tilt: 8 }, RA: { raise: 58, swing: 66, spread: -4, forward: .28, up: -.26 }, LA: { raise: -32, swing: 0, spread: 28, forward: -.25 } };
	strike('unb_ombro', 8, 48, [[0, loads.ram], [2, over(loads.ram, { T: { twist: -37, up: -.8, lean: 27 } })],
		[5, { T: { lean: 25, twist: 14, tilt: -1, up: -.62, forward: .66 }, H: { nod: -19, turn: -10, tilt: 1 }, RA: { raise: 46, swing: 48, spread: 0, forward: .15, up: -.32 }, LA: { raise: 56, swing: 8, spread: 12, forward: .15 } }], [8, hit], [11, past],
		[15, { T: { lean: 16, twist: 24, tilt: -2, up: -.5, forward: .7 }, H: { nod: -13, turn: -18, tilt: 1 }, RA: { raise: 56, swing: 40, spread: 4, forward: -.05, up: -.22 }, LA: { raise: 30, swing: 6, spread: 18, forward: .05 } }], [19, loads.leap],
		[30, { T: { lean: 15, twist: -38, tilt: 3, up: -.44, forward: .02 }, H: { nod: -12, turn: 33, tilt: -2 }, RA: RIBS, LA: L([-.5, .5, -1.8]) }]],
	{ R: [[0, steps.ram.R], [3, { x: .54, z: -1, yaw: 2, y: .16 }], [6, { x: .5, z: -1.35, yaw: 0 }], [9, { x: .5, z: -1.25, yaw: 0 }], [19, steps.leap.R], [30, { x: .7, z: .8, yaw: 24 }]],
		L: [[0, steps.ram.L], [5, { x: -.64, z: 1.02, yaw: 34 }], [8, { x: -.62, z: 1.05, yaw: 38 }], [10, { x: -.6, z: 1.05, yaw: 24, y: .06 }], [14, { x: -.57, z: .2, yaw: 10, y: .42 }], [18, { x: -.56, z: -.6, yaw: 5 }], [19, steps.leap.L], [32, { x: -.57, z: -.62, yaw: 4 }]] });
}
// The last one: the right knee drives up, kicks back, and the whole body hangs behind the fist.
{
	const hit = { T: { lean: 34, twist: 48, tilt: -6, up: .52, forward: 1.05 }, H: { nod: -28, turn: -36, tilt: 5 }, RA: R([.08, 1.0, -3.2]), LA: { raise: -20, swing: 0, spread: 32, forward: -.2 } };
	const past = { T: { lean: 41, twist: 62, tilt: -7, up: .3, forward: 1.25 }, H: { nod: -32, turn: -44, tilt: 5 }, RA: R([-.35, .35, -3.2]), LA: { raise: -54, swing: 0, spread: 36, forward: -.3 } };
	strike('unb_voador', 14, 70, [[0, loads.leap], [3, over(loads.leap, { T: { lean: 30, twist: -52, up: -1.02 }, RA: { raise: 50, forward: -.75 } })],
		[8, { T: { lean: 6, twist: -56, tilt: 6, up: .3, forward: .3 }, H: { nod: -7, turn: 48, tilt: -4 }, RA: R([1.75, 1.1, .75]), LA: L([-.2, 1.35, -1.9]) }],
		[11, { T: { lean: 16, twist: -22, tilt: 1, up: .62, forward: .68 }, H: { nod: -14, turn: 20, tilt: -1 }, RA: R([1.6, 1.35, -1.15]), LA: { raise: 58, swing: 10, spread: 18, forward: .25 } }], [14, hit], [18, past],
		[24, { T: { lean: 38, twist: 56, tilt: -5, up: -.62, forward: 1.2 }, H: { nod: -28, turn: -40, tilt: 4 }, RA: R([-.35, -.75, -2.8]), LA: { raise: -36, swing: 0, spread: 38, forward: -.25 } }],
		[32, { T: { lean: 34, twist: 48, tilt: -3, up: -.8, forward: 1 }, H: { nod: -24, turn: -34, tilt: 2 }, RA: R([.1, -1.05, -2.25]), LA: { raise: -14, swing: 0, spread: 34, forward: -.15 } }],
		[50, { T: { lean: 18, twist: -4, tilt: 1, up: -.48, forward: .35 }, H: { nod: -13, turn: 4, tilt: 0 }, RA: { raise: 44, swing: 14, spread: 10, forward: -.1, up: -.15 }, LA: { raise: 66, swing: 10, spread: 12, forward: .25, up: -.25 } }]],
	{ R: [[0, steps.leap.R], [3, { x: .7, z: .78, yaw: 26 }], [5, { x: .66, z: .3, yaw: 14, y: .5 }], [8, { x: .6, z: -.75, yaw: 4, y: 1.1 }], [11, { x: .6, z: .5, yaw: 6, y: .95 }], [14, { x: .66, z: 1.5, yaw: 12, y: 1.5 }], [18, { x: .68, z: 1.55, yaw: 14, y: 1.35 }], [25, { x: .7, z: 1.05, yaw: 24, y: .1 }], [27, { x: .7, z: 1, yaw: 26 }], [38, { x: .7, z: .92, yaw: 26 }], [54, FEET.R]],
		L: [[0, steps.leap.L], [6, { x: -.56, z: -.2, yaw: 6 }], [9, { x: -.56, z: .5, yaw: 8, y: .3 }], [11, { x: -.56, z: .55, yaw: 8, y: .75 }], [14, { x: -.56, z: -.15, yaw: 6, y: .85 }], [18, { x: -.55, z: -1, yaw: 3, y: .5 }], [22, { x: -.55, z: -1.45, yaw: 0 }], [38, { x: -.55, z: -1.35, yaw: 0 }], [46, { x: -.56, z: -.95, yaw: 2, y: .14 }], [54, FEET.L]] });
}

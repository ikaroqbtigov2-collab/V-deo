// Web-Man: never square on, never in one place. Low and side-on, one blow runs into the next because the body is already
// turning, and most of them leave the floor. Format of briga_clips.js: named angles in degrees, slides in studs, 60 frames
// a second. On the street the hands and the soles are placed (passo.js); in a flip the legs hang from the chest (`tuck`).
import { off, over, mirror, clip as put } from './briga_clips.js';
import { walked, fist } from './passo.js';
import { plumb } from './prumo.js';
export const CLIPS = {};
const clip = (id, o, keys) => put(id, { leads: {}, ...o }, keys, CLIPS);
const R = (p, lift) => T => fist(T, 1, p, lift), L = (p, lift) => T => fist(T, -1, p, lift);
const tuck = (raise, spread, up = 0, more) => ({ twist: 0, raise, spread, up, root: 0, ...more }); // a leg that goes round with the chest
const mix = (p, more) => { const o = { ...p }; for (const k in more) o[k] = typeof more[k] === 'function' ? more[k] : { ...(typeof p[k] === 'function' ? {} : p[k]), ...more[k] }; return o; };
const pi = Math.PI, wave = (f, len, n = 1, lag = 0) => (1 - Math.cos((f - lag) / len * 2 * pi * n)) / 2;
const each = (len, step) => Array.from({ length: Math.ceil(len / step) + 1 }, (_, i) => Math.min(i * step, len));

// Off the floor and not swinging: small, one knee up, hands where the next line goes.
export const AIR = {
	T: { lean: 22, twist: -26 }, H: { nod: -14, turn: 22 }, RA: { raise: 96, swing: 34, spread: 26, forward: -.1 }, LA: { raise: 104, swing: 12, spread: 4, forward: .35 },
	RL: off(-20, -34, 9, { up: .25 }), LL: off(-6, 52, 9, { up: .75 }),
};
const FEET = { R: { x: .74, z: .88, yaw: 28 }, L: { x: -.6, z: -.66, yaw: 4 } };
export const GUARD = { T: { lean: 17, twist: -30, tilt: 0, up: -.42, forward: .04 }, H: { nod: -11, turn: 28, tilt: 0 }, RA: { raise: 126, swing: 44, spread: 0, forward: .12, up: -.1 }, LA: { raise: 82, swing: 24, spread: 0, forward: .4, up: -.18 } };

// Standing ---------------------------------------------------------------------------------------------------------------
// On both feet, loose, never quite still: the weight goes from one leg to the other, he looks down the street, tries the wrist
// that shoots, rolls the shoulders. The soles stay where they are; it is the hips that travel over them.
{
	const len = 420, S = { R: { x: .64, z: .3, yaw: 20 }, L: { x: -.58, z: -.24, yaw: 6 } };
	const on = (w, more) => mix({ T: { lean: 6, twist: -14 + 4 * w, tilt: 0, up: -.11, right: .06 * w, forward: .02 }, H: { nod: -4, turn: 13 - 4 * w, tilt: 0 }, RA: { raise: 14, swing: 14, spread: 9 - 2 * w, up: -.03 }, LA: { raise: 14, swing: 10, spread: 8 + 2 * w, forward: .03, up: -.03 } }, more ?? {});
	const wrist = on(.6, { T: { lean: 10, twist: -10 }, H: { nod: -24, turn: 2 }, RA: { raise: 84, swing: 40, spread: 0, forward: .1, up: -.12 }, LA: { raise: 72, swing: 52, spread: 0, forward: .3, up: -.28 } });
	CLIPS.web_parado = walked({ len, loop: true, at: each(len, 7), late: { H: 5, LA: 4, RA: 6 }, more(f, p) {
		const b = lag => wave(f, len, 5, lag); // breath
		p.T.up += .035 * b(0); p.T.lean -= 1.6 * b(0); p.H.nod += 1.2 * b(8); p.RA.up += .045 * b(6); p.LA.up += .045 * b(6);
	} }, [
		[0, on(-1)], [44, on(-1, { H: { turn: 30 } })], [84, on(1, { H: { turn: 26 } })], [126, on(1, { H: { turn: -22 } })], [158, on(.6, { H: { turn: -12, nod: -8 } })],
		[186, wrist], [204, mix(wrist, { RA: { raise: 90, swing: 44 }, H: { nod: -27 } })], [222, mix(wrist, { RA: { raise: 82, swing: 36, spread: 4 } })], [240, mix(wrist, { RA: { raise: 92, swing: 30 }, LA: { raise: 40, swing: 24, up: -.1, forward: .1 }, H: { nod: -12 } })],
		[272, on(.2)], [304, on(-.6, { T: { lean: 2 }, H: { nod: 5, turn: 8 }, RA: { raise: -6, spread: 14, up: .1, swing: 0 }, LA: { raise: 0, spread: 14, up: .1, swing: 0 } })], [336, on(-1, { T: { lean: 8 }, RA: { raise: 18 }, LA: { raise: 18 } })], [len, on(-1)]],
	{ R: [[0, S.R], [len, S.R]], L: [[0, S.L], [len, S.L]] });
}
// The guard: on the balls of the feet, a small bounce, the front hand always feeling for something.
{
	const len = 80, p = (a, b) => mix(GUARD, { T: { twist: -30 + 3 * a, right: .06 * b, forward: .04 + .05 * a }, H: { turn: 28 - 3 * a }, LA: { raise: 82 + 6 * b, up: -.18 - .05 * a, forward: .4 + .06 * a, swing: 24 - 5 * b }, RA: { raise: 126 - 4 * b, up: -.1 + .04 * a } });
	CLIPS.web_guarda = walked({ len, loop: true, at: each(len, 5), late: { H: 3, LA: 5, RA: 3 }, more(f, q) { const b = wave(f, len, 2); q.T.up += .08 * b; q.T.lean -= 2.5 * b; q.RA.up += .04 * b; } },
		[[0, p(0, 1)], [20, p(1, 0)], [40, p(0, -1)], [60, p(-1, 0)], [len, p(0, 1)]], { R: [[0, FEET.R], [len, FEET.R]], L: [[0, FEET.L], [len, FEET.L]] });
	clip('web_ar_guarda', { len: 60, loop: true }, [[0, AIR], [30, over(AIR, { T: { lean: 18, twist: -20 }, RA: { raise: 104, spread: 32 }, LA: { raise: 96 }, RL: { raise: -28, up: .3 }, LL: { raise: 46, up: .7 } })], [60, AIR]]);
}

// The combo on the street: 8 / 8 / 8 / 14. Frame 19 of each one is the load of the next.
const every = (hit, len) => [...new Set([0, 2, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19].map(f => f <= 8 ? Math.round(f * hit / 8) : f + hit - 8).concat(each(len, 3).filter(f => f > hit + 13), len))];
const ROUND = mix(GUARD, { T: { twist: 324 } }), RFEET = { R: { ...FEET.R, yaw: FEET.R.yaw - 360, share: 1 }, L: { ...FEET.L, yaw: FEET.L.yaw - 360, share: 1 } }; // the guard after a whole turn
const strike = (id, hit, len, keys, feet, late = { H: -1 }, home = GUARD, at = FEET) => { CLIPS[id] = walked({ len, hit, hold: hit + 3, at: every(hit, len), late }, [...keys, [len, home]], { R: [...feet.R, [len, at.R]], L: [...feet.L, [len, at.L]] }); };
const CHIN = { raise: 134, swing: 48, spread: 0, forward: .22, up: -.15 }, BACK = { raise: 40, swing: 26, spread: 16, forward: -.35, up: -.1 };
{
	const jab = { T: { lean: 24, twist: -14, tilt: 2, up: -.7, forward: -.12 }, H: { nod: -17, turn: 10 }, RA: { ...CHIN }, LA: { raise: 92, swing: 42, spread: 0, forward: -.1, up: -.1 } };
	const jabbed = { T: { lean: 16, twist: -62, tilt: 0, up: -.42, forward: .62 }, H: { nod: -11, turn: 58, tilt: 3 }, RA: { ...CHIN, forward: .05 }, LA: L([-.1, .95, -3.4]) };
	const cross = { T: { lean: 24, twist: -60, tilt: 4, up: -.66, forward: .1 }, H: { nod: -16, turn: 52 }, RA: { raise: 88, swing: 26, spread: 6, forward: -.45, up: -.05 }, LA: { raise: 116, swing: 24, spread: 0, forward: .3, up: -.1 } };
	strike('web_jab', 8, 42, [[0, jab], [4, mix(jab, { T: { twist: -8, forward: -.16, up: -.74 } })], [8, jabbed], [11, mix(jabbed, { T: { twist: -70, forward: .92 }, LA: L([.05, .92, -3.42]) })], [19, cross]],
		{ R: [[0, { x: .95, z: .85, yaw: 40 }], [8, { x: .8, z: .85, yaw: 40, tip: 6 }], [13, { x: .8, z: .85, yaw: 40 }], [19, { x: .85, z: .85, yaw: 40 }]], L: [[0, { x: -.72, z: -.35, y: .22, yaw: 4 }], [7, { x: -.66, z: -1.15, yaw: 2 }], [19, { x: -.66, z: -.7, yaw: 4 }]] });
	const crossed = { T: { lean: 21, twist: 52, tilt: 0, up: -.5, forward: .66 }, H: { nod: -18, turn: -50, tilt: 4 }, RA: R([.05, .85, -3.55]), LA: { ...CHIN, forward: .05 } };
	const wound = { T: { lean: 22, twist: 104, tilt: 4, up: -.62, forward: .3 }, H: { nod: -12, turn: -72 }, RA: { raise: 78, swing: 62, spread: 0, forward: .25, up: -.1 }, LA: { raise: 70, swing: 44, spread: 0, forward: .1, up: -.05 } };
	strike('web_cruzado', 8, 44, [[0, cross], [4, mix(cross, { T: { twist: -66, forward: .02 } })], [8, crossed], [11, mix(crossed, { T: { twist: 68, forward: 1 }, RA: R([-.25, .72, -3.45]) })], [19, wound]],
		{ R: [[0, { x: .8, z: .85, yaw: 36 }], [8, { x: .7, z: .5, yaw: 0, tip: 8 }], [13, { x: .62, z: .1, y: .2, yaw: -16 }], [19, { x: .56, z: -.5, yaw: -30 }]], L: [[0, { x: -.66, z: -.7, yaw: 4 }], [8, { x: -.66, z: -.7, yaw: -6 }], [19, { x: -.7, z: .75, yaw: -20 }]] });
	// goes on turning the way the cross took him: back to them, and the left heel comes round
	const facing = { T: { lean: 30, twist: 176, tilt: 10, up: -.55, forward: .35 }, H: { nod: -10, turn: 58 }, RA: { raise: 80, swing: 58, forward: .2 }, LA: { raise: 76, swing: 50, forward: .1 } };
	const heel = { T: { lean: 46, twist: 262, tilt: 26, up: -.34, forward: .62 }, H: { nod: -18, turn: 62, tilt: -12 }, RA: { raise: 40, swing: 10, spread: 62, forward: 0 }, LA: { raise: 24, swing: 0, spread: 46, forward: -.1 } };
	strike('web_giro', 8, 48, [[0, wound], [4, facing], [8, heel], [11, mix(heel, { T: { twist: 300, lean: 40, tilt: 18 }, H: { turn: 44 } })], [19, { T: { lean: 26, twist: 332, tilt: 4, up: -.8, forward: .1 }, H: { nod: -17, turn: 24 }, RA: { raise: 60, swing: 20, spread: 26, forward: -.3 }, LA: { raise: 66, swing: 20, spread: 14, forward: .2 } }]],
		{ R: [[0, { x: .5, z: -.7, yaw: -34, share: .8 }], [4, { x: .4, z: -.55, yaw: -110, share: .94 }], [8, { x: .3, z: -.3, yaw: -190, share: 1 }], [12, { x: .5, z: .2, yaw: -270, share: 1 }], [19, { x: .9, z: .8, yaw: -318, share: 1 }]], L: [[0, { x: -.7, z: .75, yaw: -20, share: .8 }], [4, { x: -.2, z: 1.7, y: 1.5, yaw: -150, share: .94 }], [6, { x: 1.5, z: -.6, y: 2.9, yaw: -210, share: 1 }], [8, { x: .1, z: -3.4, y: 3.7, yaw: -250, share: 1 }], [11, { x: -2.5, z: -1.6, y: 3, yaw: -290, share: 1 }], [15, { x: -1.5, z: -.8, y: .7, yaw: -330, share: 1 }], [19, { x: -.7, z: -.7, yaw: -354, share: 1 }]] }, {}, ROUND, RFEET);
}
// Over he goes, and both heels arrive at the end of it.
{
	const dip = { T: { lean: 38, twist: -20, up: -1.1, forward: .1 }, H: { nod: -24, turn: 14 }, RA: { raise: -30, spread: 22, forward: -.2 }, LA: { raise: -26, spread: 22, forward: -.2 }, RL: off(-24, -30, 10, { ground: 1 }), LL: off(-8, 38, 8, { ground: 1 }) };
	const ball = { T: { lean: 172, twist: -8, up: 1.35, forward: .75 }, H: { nod: -34, turn: 0 }, RA: { raise: 74, swing: 26, forward: .35 }, LA: { raise: 74, swing: 26, forward: .35 }, RL: tuck(108, 6, .75), LL: tuck(112, 6, .75) };
	const heels = { T: { lean: 296, twist: 4, up: .55, forward: 1.15 }, H: { nod: 26, turn: 0 }, RA: { raise: -16, spread: 44, swing: 0 }, LA: { raise: -10, spread: 50, swing: 0 }, RL: tuck(24, 5, -.35), LL: tuck(30, 7, -.3) };
	const land = { T: { lean: 396, twist: -26, up: -1.15, forward: .1 }, H: { nod: -28, turn: 22 }, RA: { raise: 40, spread: 30, swing: 0, forward: -.1 }, LA: { raise: 74, swing: 12, spread: 0, forward: .1, up: -.5 }, RL: off(-24, -40, 14, { ground: 1 }), LL: off(-8, 44, 10, { ground: 1 }) };
	const home = { T: { ...GUARD.T, lean: 360 + GUARD.T.lean }, H: GUARD.H, RA: GUARD.RA, LA: GUARD.LA, RL: off(-34, -28, 9, { ground: 1 }), LL: off(-8, 30, 6, { ground: 1 }) };
	clip('web_mortal', { hit: 14, len: 66, hold: 18, leads: { H: -1 } }, [[0, dip], [4, over(dip, { T: { lean: 62, up: -.5, forward: .3 }, RA: { raise: 30 }, LA: { raise: 30 } })], [9, ball], [14, heels], [18, over(heels, { T: { lean: 288, forward: 1.25, up: .5 } })], [28, over(heels, { T: { lean: 330, up: .3, forward: .5 }, RL: { raise: 40, up: .2 }, LL: { raise: 64, up: .4 } })], [38, land], [66, home]]);
}

// The combo in the air ---------------------------------------------------------------------------------------------------
{
	const cock = over(AIR, { T: { lean: 16, twist: -56, tilt: 4, forward: -.1 }, H: { nod: -10, turn: 50 }, RA: { raise: 92, swing: 20, spread: 8, forward: -.5 }, LA: { raise: 108, swing: 4, spread: 0, forward: .5 } });
	const hit = { T: { lean: 26, twist: 54, tilt: -6, up: .05, forward: 1 }, H: { nod: -16, turn: -46 }, RA: R([.1, .8, -3.6]), LA: { raise: 30, swing: 10, spread: 40, forward: -.2 }, RL: off(16, -50, 8, { up: .1 }), LL: off(4, 20, 10, { up: .6 }) };
	const at = p => { const o = { ...p }; for (const k of ['RA', 'LA']) if (typeof o[k] === 'function') { o[k] = o[k](o.T); } return o; };
	const side = { T: { lean: 6, twist: 110, tilt: -14, up: .05, forward: .3 }, H: { nod: -4, turn: -78 }, RA: { raise: 92, swing: 60, forward: .2 }, LA: { raise: 60, swing: 40, forward: 0 }, RL: off(60, 74, 8, { up: .8, hips: .8 }), LL: off(40, -10, 8, { up: .3, hips: .8 }) };
	clip('web_ar_soco', { hit: 8, len: 40, hold: 11, leads: { H: -1 } }, [[0, cock], [4, over(cock, { T: { twist: -64, forward: -.16 } })], [8, at(hit)], [11, at(mix(hit, { T: { twist: 66, forward: 1.06 }, RA: R([-.2, .7, -3.5]) }))], [19, side], [40, AIR]]);
	// side on, the whole leg through them
	const post = { T: { lean: -4, twist: 96, tilt: -62, up: .1, forward: .7 }, H: { nod: -4, turn: -70, tilt: 34 }, RA: { raise: 60, swing: 40, spread: 0, forward: .1 }, LA: { raise: 34, swing: 0, spread: 56 }, RL: { twist: 0, raise: 2, spread: 24, up: -.55, right: .05, root: 0 }, LL: { twist: 0, raise: 74, spread: -4, up: .65, root: 0 } };
	const coil = over(side, { RL: { twist: 0, raise: 84, spread: 26, up: .7, root: 0 }, LL: { twist: 0, raise: 40, spread: 0, up: .4, root: 0 } });
	const under0 = { T: { lean: 30, twist: 20, up: -.2, forward: .2 }, H: { nod: -18, turn: -14 }, RA: { raise: 60, swing: 20, forward: .1 }, LA: { raise: 60, swing: 20, forward: .1 }, RL: tuck(70, 6, .5), LL: tuck(50, 6, .4) };
	clip('web_ar_lado', { hit: 8, len: 42, hold: 11, leads: { H: -1 } }, [[0, coil], [4, over(coil, { T: { tilt: -34, twist: 104 }, RL: { raise: 70, up: .8 } })], [8, post], [11, over(post, { T: { tilt: -66, forward: .8 }, RL: { up: -.65 } })], [19, under0], [42, AIR]]);
	// folds up and goes through under them; the hands catch a leg on the way
	const under = { T: { lean: 98, twist: 0, up: -.5, forward: .5 }, H: { nod: -60, turn: 0 }, RA: { raise: 168, swing: 8, forward: .5, up: .2 }, LA: { raise: 164, swing: 8, forward: .5, up: .2 }, RL: tuck(-14, 5), LL: tuck(8, 7, .1) };
	const past = { T: { lean: 196, twist: 0, up: -.3, forward: .2 }, H: { nod: -30, turn: 0 }, RA: { raise: 120, swing: 20, forward: .3 }, LA: { raise: 120, swing: 20, forward: .3 }, RL: tuck(110, 6, .7), LL: tuck(100, 6, .6) };
	clip('web_ar_passa', { hit: 8, len: 46, hold: 11, leads: { H: -1 } }, [[0, under0], [4, over(under0, { T: { lean: 62 } })], [8, under], [12, over(under, { T: { lean: 128 }, RL: { raise: 40, up: .3 }, LL: { raise: 50, up: .3 } })], [19, past], [30, over(past, { T: { lean: 318, up: 0 }, RL: { raise: 96 }, LL: { raise: 80 } })], [46, { ...AIR, T: { ...AIR.T, lean: 360 + AIR.T.lean } }]]);
	// from under them, upside down, both heels straight up through the chin
	const deep = { T: { lean: 30, twist: -10, up: -.3, forward: 0 }, H: { nod: -10, turn: 0 }, RA: { raise: 40, spread: 20, forward: 0 }, LA: { raise: 40, spread: 20, forward: 0 }, RL: tuck(112, 6, .8), LL: tuck(104, 6, .7) };
	const up = { T: { lean: -168, twist: 6, up: .7, forward: .5 }, H: { nod: 24, turn: 0 }, RA: { raise: 20, spread: 48 }, LA: { raise: 16, spread: 52 }, RL: tuck(6, 3, -.6), LL: tuck(24, 6, -.1) };
	clip('web_ar_sobe', { hit: 14, len: 62, hold: 18, leads: { H: -1 } }, [[0, deep], [5, over(deep, { T: { lean: 22, up: -.5 } })], [10, over(deep, { T: { lean: -84, up: .05, forward: .2 }, RL: { raise: 92, up: .6 }, LL: { raise: 100, up: .7 } })], [14, up], [19, over(up, { T: { lean: -182, up: .95 } })], [36, over(deep, { T: { lean: -300, up: .3 }, RL: { raise: 70, up: .5 }, LL: { raise: 80, up: .5 } })], [62, { ...AIR, T: { ...AIR.T, lean: AIR.T.lean - 360 } }]]);
}
// The heavy ones: once round and the sole goes through the guard; in the air the heel comes down from over the head.
{
	const load = { T: { lean: 20, twist: 60, tilt: 0, up: -.85, forward: 0 }, H: { nod: -14, turn: -52 }, RA: { raise: 70, swing: 60, forward: .2 }, LA: { raise: 96, swing: 20, spread: 0, forward: .2 } };
	const kick = { T: { lean: -14, twist: 460, tilt: -26, up: -.2, forward: 1 }, H: { nod: 4, turn: -78, tilt: 12 }, RA: { raise: 30, swing: 0, spread: 44 }, LA: { raise: 70, swing: 40, forward: .1 } };
	const s = { share: 1 };
	CLIPS.web_quebra = walked({ len: 72, hit: 18, hold: 26, at: [...each(24, 2), ...each(72, 4).filter(f => f > 24)], late: {} }, [[0, GUARD], [5, load], [11, { T: { lean: 26, twist: 236, tilt: 6, up: -.5, forward: .3 }, H: { nod: -12, turn: 40 }, RA: { raise: 82, swing: 58, forward: .2 }, LA: { raise: 82, swing: 56, forward: .2 } }], [15, { T: { lean: 8, twist: 400, tilt: -14, up: -.3, forward: .6 }, H: { nod: -4, turn: -40 }, RA: { raise: 60, swing: 40, forward: 0 }, LA: { raise: 80, swing: 50, forward: .1 } }], [18, kick], [26, mix(kick, { T: { twist: 468, forward: 1.12, lean: -18 } })], [46, { T: { lean: 24, twist: 400, tilt: 2, up: -.75, forward: .4 }, H: { nod: -16, turn: -24 }, RA: { raise: 80, swing: 30, forward: .1 }, LA: { raise: 80, swing: 20, forward: .2 } }], [72, ROUND]],
		{ R: [[0, FEET.R], [5, { x: .7, z: .9, yaw: 20 }], [10, { x: .3, z: -1.4, y: .8, yaw: -170, ...s }], [14, { x: 1.2, z: -.2, y: 2.2, yaw: -350, ...s }], [18, { x: .1, z: -3.7, y: 2.7, yaw: -450, ...s }], [26, { x: .1, z: -3.85, y: 2.65, yaw: -455, ...s }], [38, { x: .3, z: -1.6, y: 1.1, yaw: -400, ...s }], [48, { x: .8, z: .4, yaw: -350, ...s }], [72, RFEET.R]], L: [[0, FEET.L], [7, { x: -.5, z: -.5, yaw: -80, ...s }], [12, { x: -.2, z: -.2, yaw: -200, ...s }], [18, { x: -.1, z: -.1, yaw: -300, ...s }], [44, { x: -.2, z: -.2, yaw: -330, ...s }], [56, { x: -.5, z: -.6, y: .25, yaw: -345, ...s }], [64, { ...FEET.L, yaw: -356, ...s }], [72, { ...FEET.L, yaw: -356, ...s }]] });
	const high = { T: { lean: -26, twist: 10, up: .3, forward: -.1 }, H: { nod: 6, turn: -8 }, RA: { raise: 60, spread: 60 }, LA: { raise: 60, spread: 60 }, RL: tuck(168, 4, .3), LL: tuck(10, 8, .1) };
	const chop = { T: { lean: 44, twist: 18, up: -.1, forward: .8 }, H: { nod: -26, turn: -14 }, RA: { raise: -40, spread: 40 }, LA: { raise: -34, spread: 44 }, RL: tuck(66, 3, -.55), LL: tuck(-36, 9, .1) };
	clip('web_ar_desce', { hit: 16, len: 62, hold: 27, leads: { H: -1 } }, [[0, AIR], [5, over(AIR, { T: { lean: 34, up: -.1 }, RL: { ...tuck(96, 6, .7) }, LL: { ...tuck(40, 6, .5) } })], [11, high], [13, over(high, { T: { lean: -32, up: .36 } })], [16, chop], [27, over(chop, { T: { lean: 66, forward: .9, up: -.3 }, RL: { raise: 40 } })], [62, AIR]]);
}

// Dança aracnídea --------------------------------------------------------------------------------------------------------
{
	// out of the line, low, and already in front of them
	const step = { T: { lean: 38, twist: 26, tilt: 20, up: -.98, forward: .2 }, H: { nod: -28, turn: -20, tilt: -14 }, RA: { raise: 30, spread: 34, forward: -.1 }, LA: { raise: 100, swing: 40, forward: .2 } };
	CLIPS.web_passo = walked({ len: 26, at: each(26, 2), late: { H: 1 } }, [[0, GUARD], [6, step], [14, mix(step, { T: { tilt: -16, twist: 44, lean: 34, up: -.92 }, H: { tilt: 10, turn: -34 }, LA: { raise: 84, swing: 34, forward: -.1 } })], [26, GUARD]],
		{ R: [[0, FEET.R], [6, { x: 1.7, z: -.1, y: .2, yaw: 20 }], [10, { x: 1.5, z: -.5, yaw: 10 }], [18, { x: .9, z: .6, yaw: 30 }], [26, FEET.R]], L: [[0, FEET.L], [5, { x: -.9, z: .5, yaw: 0, tip: 14 }], [11, { x: -.4, z: .2, y: .5, yaw: 0 }], [16, { x: -.7, z: -.9, yaw: 4 }], [26, FEET.L]] });
	// two to the ribs, one from each side
	const a = { T: { lean: 30, twist: 58, tilt: -8, up: -.95, forward: .1 }, H: { nod: -22, turn: -48 }, RA: { raise: 60, swing: 44, forward: 0 }, LA: L([-1.6, -.1, -.4]) };
	const one = { T: { lean: 32, twist: -46, tilt: 8, up: -.95, forward: .75 }, H: { nod: -22, turn: 40 }, RA: { raise: 58, swing: 30, spread: 8, forward: -.4 }, LA: L([.1, .1, -3.05]) };
	const two = { T: { lean: 34, twist: 56, tilt: -8, up: -1, forward: .85 }, H: { nod: -24, turn: -48 }, RA: R([-.05, .05, -3.15]), LA: { raise: 70, swing: 36, forward: -.1 } };
	CLIPS.web_dois = walked({ len: 38, hit: 5, hold: 15, at: [...each(18, 1), ...each(38, 3).filter(f => f > 18)], late: {} }, [[0, a], [5, one], [7, mix(one, { T: { twist: -54 } })], [12, two], [15, mix(two, { T: { twist: 66 } })], [38, GUARD]],
		{ R: [[0, { x: .7, z: .6, yaw: 10 }], [12, { x: .7, z: .75, yaw: -14, tip: 10 }], [20, { x: .8, z: .8, yaw: 20 }], [38, FEET.R]], L: [[0, { x: -.7, z: -.7, yaw: 4 }], [6, { x: -.7, z: -.95, yaw: 4 }], [38, FEET.L]] });
	// one hand on the street and the rest of him goes over it: the shin comes round at head height
	const s = { share: 1 };
	const down = { T: { lean: 66, twist: 40, tilt: 40, up: -1.15, forward: .3 }, H: { nod: -30, turn: -20 }, RA: R([1.7, -2.8, -.9]), LA: { raise: 40, spread: 60, swing: 0 } };
	const wheel = { T: { lean: 60, twist: 70, tilt: 104, up: -.75, forward: .3, right: .3 }, H: { nod: -10, turn: -30, tilt: -20 }, RA: R([1.45, -2.85, -.35]), LA: { raise: 30, spread: 84, swing: 0 } };
	CLIPS.web_mao = walked({ len: 46, hit: 12, hold: 17, at: [...each(20, 2), ...each(46, 3).filter(f => f > 20)], late: {} }, [[0, mix(GUARD, { T: { twist: 20 }, H: { turn: -14 } })], [6, down], [12, wheel], [17, mix(wheel, { T: { tilt: 88, twist: 96, lean: 56 }, RA: R([1.2, -2.8, .1]) })], [28, { T: { lean: 40, twist: 60, tilt: 20, up: -1.1, forward: .2 }, H: { nod: -26, turn: -30 }, RA: { raise: 40, spread: 30 }, LA: { raise: 70, swing: 30, spread: 20 } }], [46, GUARD]],
		{ R: [[0, FEET.R], [6, { x: .9, z: .9, y: .5, yaw: 20, share: .9 }], [9, { x: -.3, z: 2.4, y: 2, yaw: 30, ...s }], [12, { x: -1.2, z: 1.2, y: 2.7, yaw: 40, ...s }], [18, { x: -1, z: 1.1, y: 1.6, yaw: 40, ...s }], [26, { x: .8, z: .9, yaw: 30, ...s }], [46, FEET.R]], L: [[0, FEET.L], [6, { x: -1.6, z: .6, y: 1.4, yaw: 0, share: .9 }], [9, { x: -2.3, z: -1.2, y: 3.6, yaw: 0, ...s }], [12, { x: -.5, z: -3.2, y: 4.3, yaw: 0, ...s }], [16, { x: 1.4, z: -2.6, y: 2.6, yaw: 0, ...s }], [24, { x: -.3, z: -1.2, yaw: 0, ...s }], [46, FEET.L]] });
	// off the street with the knee in front
	const dip = { T: { lean: 34, twist: -16, up: -1.05, forward: 0 }, H: { nod: -24, turn: 12 }, RA: { raise: 100, swing: 16, forward: .4 }, LA: { raise: 100, swing: 16, forward: .4 }, RL: off(-20, -40, 9, { ground: 1 }), LL: off(-8, 38, 8, { ground: 1 }) };
	const knee = { T: { lean: -20, twist: 30, up: .75, forward: 1.1 }, H: { nod: 6, turn: -24 }, RA: { raise: 20, spread: 26, forward: -.25 }, LA: { raise: 74, swing: 24, forward: .4, up: -.35 }, RL: off(14, 98, 4, { up: 1.1, forward: .75 }), LL: off(6, -34, 6, { up: .1 }) };
	const drop = { T: { lean: 32, twist: -10, up: -.98, forward: .3 }, H: { nod: -24, turn: 8 }, RA: { raise: 50, spread: 26 }, LA: { raise: 70, spread: 12, swing: 10 }, RL: off(-18, -38, 10, { ground: 1 }), LL: off(-6, 42, 8, { ground: 1 }) };
	const G = { ...GUARD, RL: off(-34, -28, 9, { ground: 1 }), LL: off(-8, 30, 6, { ground: 1 }) };
	clip('web_joelho', { hit: 11, len: 52, hold: 16, leads: { H: -1 } }, [[0, over(G, { T: { up: -.8 } })], [5, dip], [11, knee], [16, over(knee, { T: { lean: -28, up: .95 } })], [30, drop], [52, G]]);
	clip('web_ar_joelho', { hit: 9, len: 42, hold: 14, leads: { H: -1 } }, [[0, AIR], [4, over(AIR, { T: { lean: 30, up: -.2 }, RA: { raise: 100, swing: 14, spread: 0, forward: .5 }, LA: { raise: 100, swing: 14, forward: .5 } })], [9, over(knee, { T: { up: .2 } })], [14, over(knee, { T: { up: .3, lean: -28 } })], [42, AIR]]);
	const A = q => over(AIR, q), box = A({ T: { lean: 24, twist: 50, forward: .1 }, H: { turn: -42 }, LA: { raise: 84, swing: 20, spread: 14, forward: -.35 }, RA: { raise: 74, swing: 40, spread: 0, forward: 0 } });
	const left = A({ T: { lean: 26, twist: -50, tilt: 6, forward: .8 }, H: { turn: 44 }, LA: { raise: 104, swing: 34, spread: 0, forward: .7 }, RA: { raise: 60, swing: 26, spread: 10, forward: -.4 } }), right = A({ T: { lean: 28, twist: 56, tilt: -6, forward: .9 }, H: { turn: -48 }, RA: { raise: 104, swing: 38, spread: 0, forward: .75 }, LA: { raise: 60, swing: 30, spread: 10, forward: -.3 } });
	clip('web_ar_dois', { hit: 5, len: 36, hold: 15 }, [[0, box], [5, left], [7, over(left, { T: { twist: -58 } })], [12, right], [15, over(right, { T: { twist: 66 } })], [36, AIR]]);
	// both soles on the chest, and away
	const fold = { T: { lean: 10, twist: 0, up: .1, forward: -.2 }, H: { nod: -8 }, RA: { raise: 60, spread: 30 }, LA: { raise: 60, spread: 30 }, RL: tuck(116, 5, 1, { forward: .1 }), LL: tuck(116, 5, 1, { forward: .1 }) };
	const shove = { T: { lean: -62, twist: 0, up: .15, forward: .75 }, H: { nod: 24 }, RA: { raise: -24, spread: 46 }, LA: { raise: -24, spread: 46 }, RL: tuck(26, 5, -.45), LL: tuck(26, 5, -.45) };
	clip('web_ar_empurra', { hit: 11, len: 58, hold: 15 }, [[0, AIR], [6, fold], [8, over(fold, { T: { lean: 18, forward: -.28 } })], [11, shove], [15, over(shove, { T: { forward: .85 }, RL: { up: -.55 }, LL: { up: -.55 } })], [36, { T: { lean: -250, twist: 0, up: .3 }, H: { nod: 10 }, RA: { raise: 60, spread: 30 }, LA: { raise: 60, spread: 30 }, RL: tuck(104, 6, .7), LL: tuck(96, 6, .6) }], [58, { ...AIR, T: { ...AIR.T, lean: AIR.T.lean - 360 } }]]);
}

// Webs: out of both wrists, the yank, round them on the line, the one that sends them -------------------------------------
{
	const G = { ...GUARD, RL: off(-34, -28, 9, { ground: 1 }), LL: off(-8, 30, 6, { ground: 1 }) };
	const aim = { T: { lean: 18, twist: -4, up: -.7, forward: -.2 }, H: { nod: -10, turn: 2 }, RA: { raise: 104, swing: 26, forward: -.3, up: -.1 }, LA: { raise: 104, swing: 26, forward: -.3, up: -.1 }, RL: off(-22, -30, 10, { ground: 1 }), LL: off(-6, 30, 8, { ground: 1 }) };
	const shot = { T: { lean: 20, twist: 6, up: -.7, forward: .45 }, H: { nod: -12, turn: -4 }, RA: { raise: 112, swing: 8, forward: .5 }, LA: { raise: 108, swing: 10, forward: .5 }, RL: off(-18, -38, 10, { ground: 1 }), LL: off(-6, 32, 8, { ground: 1 }) };
	const yank = { T: { lean: -18, twist: 30, tilt: 0, up: -.72, forward: -.55 }, H: { nod: 8, turn: -28 }, RA: { raise: 34, swing: 34, spread: 0, forward: -.3, up: -.1 }, LA: { raise: 50, swing: 44, spread: 0, forward: .1, up: -.2 }, RL: off(-10, -14, 12, { ground: 1 }), LL: off(-2, 36, 9, { ground: 1 }) };
	const loose = p => over(p, { T: { up: 0 }, RL: { ground: 0, up: .2 }, LL: { ground: 0, up: .6 } });
	clip('web_duas', { hit: 9, len: 50, hold: 27, leads: { H: -1 } }, [[0, G], [5, aim], [9, shot], [15, over(shot, { T: { forward: .5, lean: 24 } })], [22, yank], [27, over(yank, { T: { lean: -25, twist: 42, up: -1.06 } })], [50, G]]);
	clip('web_duas_ar', { hit: 9, len: 50, hold: 27, leads: { H: -1 } }, [[0, AIR], [5, loose(aim)], [9, loose(shot)], [15, loose(over(shot, { T: { forward: .5, lean: 26 } }))], [22, loose(over(yank, { T: { lean: 6 } }))], [27, loose(over(yank, { T: { lean: 2, twist: 42 } }))], [50, AIR]]);
	// round them: feet towards the outside, both hands on the line, the back to where he is going
	const ring = k => ({ T: { lean: 60 + k, twist: 16, tilt: 24, up: .3, forward: -.1 }, H: { nod: -44, turn: -10, tilt: -10 }, RA: { raise: 140, swing: 2, spread: 0, forward: .5, up: .3 }, LA: { raise: 134, swing: 14, spread: 0, forward: .55, up: .2 }, RL: tuck(-10 - k, 9, 0), LL: tuck(34 + k, 7, .35) });
	clip('web_roda', { len: 24, loop: true }, [[0, ring(0)], [12, ring(6)], [24, ring(0)]]);
	// out of the turn: the back leg goes through
	const chamber = { T: { lean: 12, twist: 118, tilt: -18, up: -.6, forward: .1 }, H: { nod: -6, turn: -78 }, RA: { raise: 88, swing: 56, forward: .2 }, LA: { raise: 70, swing: 40, forward: 0 }, RL: { twist: 0, raise: 92, spread: 26, up: .85, root: 0 }, LL: off(80, 0, 6, { ground: 1, hips: .8 }) };
	const thru = { T: { lean: -2, twist: 104, tilt: -58, up: -.28, forward: .9 }, H: { nod: -4, turn: -74, tilt: 32 }, RA: { raise: 60, swing: 44, forward: 0 }, LA: { raise: 40, spread: 50 }, RL: { twist: 0, raise: 2, spread: 26, up: -.38, root: 0 }, LL: off(90, -16, 8, { ground: 1, hips: .8 }) };
	clip('web_longe', { hit: 10, len: 56, hold: 16, leads: { H: -1 } }, [[0, over(G, { T: { twist: 40 }, H: { turn: -30 } })], [6, chamber], [10, thru], [16, over(thru, { T: { forward: 1.12, tilt: -62 }, RL: { up: -.45 } })], [32, over(chamber, { T: { twist: 60, tilt: -4, lean: 24, up: -.8 }, H: { turn: -40, nod: -16 }, RL: { raise: 60, spread: 10, up: .5 } })], [56, G]]);
	// two in a row, one leg and then the other, the body going round between them
	const k1 = { T: { lean: -8, twist: 62, tilt: -34, forward: .7 }, H: { nod: 0, turn: -50, tilt: 18 }, RA: { raise: 40, spread: 40 }, LA: { raise: 70, swing: 40 }, RL: { twist: 0, raise: 54, spread: 22, up: -.4, root: 0 }, LL: tuck(20, 4, .3) };
	clip('web_ar_chutes', { hit: 7, len: 50, hold: 20 }, [[0, over(AIR, { T: { twist: 0 }, H: { turn: 0 }, RL: tuck(80, 10, .6), LL: tuck(30, 6, .3) })], [7, k1], [12, { T: { lean: 20, twist: 190, tilt: 0, forward: .3 }, H: { nod: -10, turn: 40 }, RA: { raise: 80, swing: 50 }, LA: { raise: 80, swing: 50 }, RL: tuck(20, 6, .2), LL: tuck(70, 6, .5) }], [17, { T: { lean: -8, twist: 298, tilt: 34, forward: .8 }, H: { nod: 0, turn: 50, tilt: -18 }, RA: { raise: 70, swing: 40 }, LA: { raise: 40, spread: 40 }, RL: tuck(20, 4, .3), LL: { twist: 0, raise: 54, spread: 22, up: -.45, root: 0 } }], [21, { T: { lean: -10, twist: 312, tilt: 38, forward: .9 }, H: { nod: 0, turn: 42, tilt: -18 }, RA: { raise: 60, swing: 40 }, LA: { raise: 36, spread: 48 }, RL: tuck(26, 4, .3), LL: { twist: 0, raise: 50, spread: 22, up: -.5, root: 0 } }], [50, { ...AIR, T: { ...AIR.T, twist: 360 + AIR.T.twist } }]]);
	// lets go of the line: one leg out in front of everything, the other one folded under it
	const fly = k => ({ T: { lean: -56 + k, twist: 26, tilt: -6, up: 0, forward: .4 }, H: { nod: 26, turn: -20 }, RA: { raise: -20, spread: 38 }, LA: { raise: 34, spread: 40 }, RL: tuck(30, 3, -.35), LL: tuck(98, 5, .75) });
	clip('web_voadora', { len: 24, loop: true }, [[0, fly(0)], [12, fly(3)], [24, fly(0)]]);
	clip('web_voadora_bate', { hit: 4, len: 62, hold: 10 }, [[0, fly(0)], [4, over(fly(0), { T: { forward: 1, lean: -52 }, RL: { up: -.6 } })], [10, over(fly(0), { T: { forward: .9, lean: -60 }, RL: { up: -.4, raise: 40 } })], [34, { T: { lean: -240, twist: 0, up: .4 }, H: { nod: 10 }, RA: { raise: 60, spread: 30 }, LA: { raise: 60, spread: 30 }, RL: tuck(110, 6, .7), LL: tuck(104, 6, .7) }], [62, { ...AIR, T: { ...AIR.T, lean: AIR.T.lean - 360 } }]]);
	// knee to the face of somebody who is coming on the line
	const meet = { T: { lean: 10, twist: 34, up: -.18, forward: .75 }, H: { nod: -8, turn: -28 }, RA: { raise: 30, swing: 20, spread: 14, forward: -.35 }, LA: { raise: 40, swing: 40, spread: 0, forward: -.1 }, RL: off(14, 104, 4, { up: 1.2, forward: .7 }), LL: off(8, -26, 6, { ground: 1 }) };
	clip('web_joelhada', { hit: 7, len: 40, hold: 11, leads: { H: -1 } }, [[0, yank], [7, meet], [11, over(meet, { T: { lean: 2, up: -.1 }, RL: { raise: 112 } })], [40, G]]);

	// Emboscada: one hand up, and the line takes him; over the top, the heel, the fist
	const reach = { T: { lean: -10, twist: 24, up: -.85, forward: 0 }, H: { nod: 26, turn: -10 }, RA: { raise: 168, swing: 4, forward: .1, up: .4 }, LA: { raise: 20, spread: 26 }, RL: off(-6, -20, 10, { ground: 1 }), LL: off(4, 34, 8, { ground: 1 }) };
	const pulled = { T: { lean: -6, twist: 30, up: .3 }, H: { nod: 24, turn: -16 }, RA: { raise: 178, swing: 2, up: .6 }, LA: { raise: 150, swing: 14, up: .3, forward: .2 }, RL: tuck(-22, 5, 0), LL: tuck(58, 6, .5) };
	clip('web_cima', { hit: 7, len: 34, hold: 20, leads: { H: -2 } }, [[0, G], [7, reach], [11, over(reach, { T: { up: -1.05 } })], [18, pulled], [34, over(pulled, { T: { lean: 8 }, RL: { raise: -8 }, LL: { raise: 74 } })]]);
	clip('web_lado', { hit: 7, len: 34, hold: 20, leads: { H: -2 } }, [[0, AIR], [7, { T: { lean: 10, twist: 40, tilt: 10 }, H: { nod: 6, turn: 20 }, RA: { raise: 120, swing: -50, spread: 0, forward: .5, up: .2 }, LA: { raise: 50, spread: 30 }, RL: off(10, -30, 8, { up: .2 }), LL: off(8, 40, 8, { up: .6 }) }], [18, { T: { lean: 24, twist: 50, tilt: 34 }, H: { nod: 4, turn: 10, tilt: -14 }, RA: { raise: 150, swing: -40, forward: .5, up: .4 }, LA: { raise: 120, swing: 40, forward: .4 }, RL: tuck(-18, 8, 0), LL: tuck(60, 6, .5) }], [34, { T: { lean: 34, twist: 30, tilt: 20 }, H: { nod: -10, turn: -6 }, RA: { raise: 140, swing: -20, forward: .4, up: .3 }, LA: { raise: 100, swing: 30, forward: .3 }, RL: tuck(20, 8, .3), LL: tuck(70, 6, .6) }]]);
	const round = { T: { lean: 180, up: .2 }, H: { nod: -40 }, RA: { raise: 82, swing: 20, forward: .3 }, LA: { raise: 82, swing: 20, forward: .3 }, RL: tuck(112, 6, .8), LL: tuck(104, 6, .7) };
	clip('web_sobre', { len: 30, hold: 22 }, [[0, over(pulled, { T: { lean: 20, twist: 0 } })], [8, over(round, { T: { lean: 96 }, RL: { raise: 80 }, LL: { raise: 96 } })], [16, over(round, { T: { lean: 214 } })], [24, over(round, { T: { lean: 326 }, RL: { raise: 90 }, LL: { raise: 70 } })], [30, over(round, { T: { lean: 372 }, H: { nod: -14 }, RL: { raise: 130, up: .6 }, LL: { raise: 30, up: .3 } })]]);
	const heel = { T: { lean: 30, twist: 12, up: 0, forward: .8 }, H: { nod: -22, turn: -10 }, RA: { raise: -30, spread: 44 }, LA: { raise: -20, spread: 48 }, RL: tuck(78, 3, -.45), LL: tuck(-26, 8, .1) };
	clip('web_calcanhar', { hit: 8, len: 44, hold: 12, leads: { H: -1 } }, [[0, { T: { lean: 12, up: .1 }, H: { nod: -14 }, RA: { raise: 82, swing: 20, forward: .3 }, LA: { raise: 82, swing: 20, forward: .3 }, RL: tuck(130, 5, .6), LL: tuck(30, 6, .3) }], [4, { T: { lean: -14, up: .2, forward: .1 }, H: { nod: 0 }, RA: { raise: 40, spread: 50 }, LA: { raise: 40, spread: 50 }, RL: tuck(158, 4, .2), LL: tuck(6, 8, .1) }], [8, heel], [12, over(heel, { T: { lean: 42, forward: .9 }, RL: { raise: 56 } })], [26, over(G, { T: { up: -1.1, lean: 36, twist: -30 } })], [44, G]]);
	const wind = over(G, { T: { lean: 22, twist: -70, tilt: 6, up: -.95, forward: -.1 }, H: { nod: -14, turn: 62 }, RA: { raise: 70, swing: 6, spread: 14, forward: -.6 }, LA: { raise: 100, swing: 10, forward: .4 }, RL: { twist: -40, raise: -30, spread: 12 }, LL: { raise: 34 } });
	const burst = { T: { lean: 28, twist: 58, tilt: 0, up: -.58, forward: 1.1 }, H: { nod: -24, turn: -62 }, RA: { raise: 104, swing: 50, spread: 0, forward: .95, up: .1 }, LA: { raise: -30, spread: 30, forward: -.2 }, RL: off(20, -42, 8, { ground: 1 }), LL: off(8, 34, 8, { ground: 1 }) };
	clip('web_soco_longe', { hit: 11, len: 58, hold: 18, leads: { T: 1, H: -1 } }, [[0, over(G, { T: { up: -1 } })], [6, wind], [8, over(wind, { T: { twist: -76, up: -1 } })], [11, burst], [18, over(burst, { T: { twist: 68, forward: 1.2, lean: 31 } })], [58, G]]);

	// Teia sem fim ---------------------------------------------------------------------------------------------------------
	const sling = { T: { lean: 22, twist: 46, tilt: -4, up: -.75, forward: .4 }, H: { nod: -14, turn: -40 }, RA: { raise: 108, swing: 34, forward: .8 }, LA: { raise: 60, swing: 30, spread: 8, forward: -.35 }, RL: off(6, -34, 11, { ground: 1 }), LL: off(6, 30, 11, { ground: 1 }) };
	const both = (p, legs) => ({ ...p, RL: legs[0], LL: legs[1] });
	const planted = [off(-8, -34, 12, { ground: 1 }), off(4, 32, 12, { ground: 1 })], hung = [off(-14, -40, 9, { up: .25 }), off(-4, 46, 9, { up: .75 })];
	for (const [id, legs] of [['web_rajada', planted], ['web_rajada_ar', hung]]) { const a = both(over(sling, legs === hung ? { T: { up: 0 } } : {}), legs), b = both(mirror(a), legs); clip(id, { len: 20, loop: true }, [[0, a], [3, over(a, { T: { twist: 52 } })], [10, b], [13, over(b, { T: { twist: -52 } })], [20, a]]); }
	// everything at once, over the shoulder
	const gather = { T: { lean: 28, twist: -16, up: -.72, forward: .3 }, H: { nod: -18, turn: 14 }, RA: { raise: 98, swing: 12, forward: .8 }, LA: { raise: 100, swing: 16, forward: .8 }, RL: off(-18, -40, 10, { ground: 1 }), LL: off(-6, 36, 9, { ground: 1 }) };
	const heave = { T: { lean: -20, twist: 52, tilt: 0, up: -.72, forward: -.5 }, H: { nod: 8, turn: -50 }, RA: { raise: 40, swing: 50, spread: 0, forward: -.2 }, LA: { raise: 80, swing: 70, spread: 0, forward: .2 }, RL: off(14, -14, 10, { ground: 1 }), LL: off(6, 36, 9, { ground: 1 }) };
	clip('web_puxao', { hit: 14, len: 46, hold: 20, leads: { T: 1, H: -1 } }, [[0, gather], [8, over(gather, { T: { lean: 34, forward: .42, up: -.8 } })], [14, heave], [20, over(heave, { T: { lean: -25, twist: 62 } })], [46, G]]);
	clip('web_puxao_ar', { hit: 14, len: 46, hold: 20, leads: { T: 1, H: -1 } }, [[0, loose(gather)], [8, loose(over(gather, { T: { lean: 38, forward: .42 } }))], [14, loose(over(heave, { T: { lean: 0 } }))], [20, loose(over(heave, { T: { lean: -6, twist: 72 } }))], [46, AIR]]);
	// tying them up: the hands go round each other in front of the chest while he goes round them
	const reel = (a, legs, up) => { const c = Math.cos(a), s = Math.sin(a); return { T: { lean: 20, twist: 8 * c, tilt: 4 * s, up, forward: .1 }, H: { nod: -14, turn: -6 * c }, RA: { raise: 98 + 20 * s, swing: 14 + 10 * c, forward: .45 + .28 * c, up: .05 + .1 * s }, LA: { raise: 98 - 20 * s, swing: 14 - 10 * c, forward: .45 - .28 * c, up: .05 - .1 * s }, RL: legs[0], LL: legs[1] }; };
	for (const [id, legs, up] of [['web_enrola', planted, -.75], ['web_enrola_ar', hung, 0]]) clip(id, { len: 16, loop: true }, each(16, 2).map(f => [f, reel(f / 16 * 2 * pi, legs, up)]));
	// from as high as the line threw him, with the fist behind the ear
	const over1 = { T: { lean: -34, twist: -52, tilt: 8, up: .3, forward: -.2 }, H: { nod: -8, turn: 44 }, RA: { raise: 168, swing: 10, spread: 16, forward: -.4, up: .4 }, LA: { raise: 104, swing: 4, forward: .5 }, RL: tuck(-40, 6, .1), LL: tuck(70, 6, .6) };
	const slam = { T: { lean: 54, twist: 22, up: -.3, forward: .8 }, H: { nod: -34, turn: -34 }, RA: { raise: 74, swing: 26, forward: .95, up: -.4 }, LA: { raise: -40, spread: 34, forward: -.3 }, RL: off(16, -54, 8, { up: .15 }), LL: off(6, 40, 9, { up: .75 }) };
	const knelt = { T: { lean: 50, twist: 30, tilt: 0, up: -1.12, forward: .5 }, H: { nod: -40, turn: -30 }, RA: { raise: 50, swing: 8, forward: .55, up: -.9 }, LA: { raise: -50, spread: 40, forward: -.1 }, RL: off(14, -50, 9, { ground: 1 }), LL: off(6, 44, 9, { ground: 1 }) };
	clip('web_martelo', { hit: 20, len: 122, hold: 62, leads: { T: 1, H: -2 } }, [[0, over(round, { T: { lean: -10 }, H: { nod: -10 }, RL: { raise: 60 }, LL: { raise: 90 } })], [10, over1], [15, over(over1, { T: { lean: -40, twist: -58 } })], [20, slam], [25, knelt], [62, over(knelt, { T: { lean: 46, up: -1.05 }, H: { nod: -44 } })], [90, over(G, { T: { lean: 34, up: -.8, twist: 4 }, H: { turn: -4, nod: -26 } })], [122, G]]);
	// hangs under his own line, once round with them on the end of it, and lets go downwards
	const whirl = { T: { lean: -18, twist: -40, tilt: 6, up: .1 }, H: { nod: -4, turn: 30 }, RA: { raise: 176, swing: 6, up: .55, forward: -.1 }, LA: { raise: 168, swing: 10, up: .5 }, RL: off(-14, -50, 7, { up: .2 }), LL: off(-4, 26, 8, { up: .6 }) };
	const hurl = { T: { lean: 70, twist: 30, up: -.2, forward: .75 }, H: { nod: -42, turn: -18 }, RA: { raise: 62, swing: 8, forward: .95, up: -.35 }, LA: { raise: 56, swing: 12, forward: .85, up: -.35 }, RL: off(8, 34, 8, { up: .6 }), LL: off(4, -34, 8, { up: .15 }) };
	clip('web_arremessa', { hit: 18, len: 72, hold: 30, leads: { T: 1, H: -1 } }, [[0, loose(gather)], [10, whirl], [14, over(whirl, { T: { lean: -28, twist: -48 } })], [18, hurl], [30, over(hurl, { T: { lean: 84, twist: 40 }, RA: { raise: 40 }, LA: { raise: 36 } })], [72, AIR]]);

	// Sentido aracnídeo: the head knows first; the blow goes by over his chest; the answer comes from down there -------------
	const s = { share: .55 };
	const bent = { T: { lean: -66, twist: 22, tilt: 4, up: -1.0, forward: .35 }, H: { nod: 34, turn: -14 }, RA: { raise: 20, spread: 50, forward: -.1 }, LA: L([-1.5, -2.6, 1.7]) };
	const feet = { R: [[0, FEET.R], [9, { x: 1, z: -.55, yaw: 26 }], [20, { x: 1, z: -.55, yaw: 26 }]], L: [[0, FEET.L], [6, { x: -.8, z: -.7, yaw: 10 }], [20, { x: -.8, z: -.7, yaw: 10 }]] };
	CLIPS.web_esquiva = walked({ len: 44, hit: 9, hold: 20, at: each(44, 2), late: { H: -3 } }, [[0, GUARD], [3, mix(GUARD, { T: { lean: 14, up: -.8 }, H: { nod: -6, turn: 10, tilt: 12 } })], [9, bent], [20, mix(bent, { T: { lean: -72, twist: 30 } })], [32, { T: { lean: 20, twist: -10, up: -1.15, forward: .1 }, H: { nod: -16, turn: 8 }, RA: { raise: 50, spread: 30 }, LA: { raise: 40, spread: 30 } }], [44, GUARD]], { R: [...feet.R, [32, { x: 1, z: .2, y: .2, yaw: 30 }], [44, FEET.R]], L: [...feet.L, [44, FEET.L]] });
	CLIPS.web_contra = walked({ len: 48, hit: 8, hold: 20, at: each(48, 2), late: { H: -1 } }, [[0, bent], [8, { T: { lean: 34, twist: 30, tilt: 8, up: -1.25, forward: .1 }, H: { nod: -26, turn: -24 }, RA: { raise: 122, swing: 20, forward: .6, up: 0 }, LA: L([-1.2, -2.8, -.7]) }], [13, { T: { lean: 36, twist: 34, tilt: 8, up: -1.28, forward: .12 }, H: { nod: -26, turn: -28 }, RA: { raise: 122, swing: 22, forward: .66, up: 0 }, LA: L([-1.2, -2.8, -.7]) }], [20, { T: { lean: 4, twist: 60, tilt: -4, up: -1.05, forward: -.3 }, H: { nod: -4, turn: -50 }, RA: { raise: 44, swing: 50, forward: -.2 }, LA: { raise: 40, spread: 34 } }], [48, GUARD]], { R: [[0, { x: 1, z: -.55, yaw: 26 }], [8, { x: 1.9, z: .1, yaw: 40 }], [22, { x: 1.4, z: .6, yaw: 40 }], [48, FEET.R]], L: [[0, { x: -.8, z: -.7, yaw: 10 }], [8, { x: -.7, z: -.5, yaw: 10 }], [48, FEET.L]] });
}

// Swinging: the body hangs along the line, so these are poses of somebody whose "up" is the line -----------------------------
{
	const hold = { RA: { raise: 178, swing: 3, spread: 0, up: .6, forward: .05 } };
	const back = { T: { lean: -14, twist: 30, up: 0, forward: 0 }, H: { nod: -2, turn: -20 }, ...hold, LA: { raise: -26, spread: 34, swing: 0 }, RL: off(10, -46, 8, { up: .05 }), LL: off(6, -22, 8, { up: .1 }) };
	const low = { T: { lean: 4, twist: 26, up: .1 }, H: { nod: -8, turn: -18 }, ...hold, LA: { raise: 150, swing: 26, up: .2, forward: .2 }, RL: off(8, -8, 5, { up: 0 }), LL: off(4, 16, 6, { up: .15 }) };
	const front = { T: { lean: 26, twist: 18, up: .15, forward: .1 }, H: { nod: -18, turn: -12 }, ...hold, LA: { raise: 70, spread: 34, swing: 0, forward: .1 }, RL: off(6, 84, 8, { up: .75, forward: .2 }), LL: off(4, 66, 9, { up: .5, forward: .2 }) };
	clip('web_balanco', { len: 60, hold: 60 }, [[0, back], [30, low], [60, front]]); // not played: the frame is where the swing is (0 behind the anchor, 30 under it, 60 in front)
	clip('web_atira', { len: 16, hit: 8, hold: 16, leads: { H: -2 } }, [[0, over(AIR, { RA: { raise: 60, spread: 20 } })], [8, over(low, { T: { lean: 14, twist: 34 }, H: { nod: 12, turn: -22 }, RA: { raise: 158, forward: .45, up: .35 }, LA: { raise: 10, spread: 36, swing: 0 }, LL: { raise: 44, up: .5 }, RL: { raise: -30 } })], [16, over(low, { LL: { raise: 34, up: .4 } })]]);
	// lets go: once round with the knees in, opens up again
	clip('web_solta', { len: 50, hold: 34 }, [[0, front], [8, { T: { lean: -40, twist: 0, up: .1 }, H: { nod: 16 }, RA: { raise: 150, spread: 20, up: .2 }, LA: { raise: 140, spread: 26, up: .2 }, RL: tuck(60, 8, .3), LL: tuck(40, 8, .2) }], [20, { T: { lean: -190, up: .1 }, H: { nod: -20 }, RA: { raise: 78, swing: 20, forward: .3 }, LA: { raise: 78, swing: 20, forward: .3 }, RL: tuck(114, 6, .8), LL: tuck(108, 6, .8) }], [34, { T: { lean: -326, up: .05 }, H: { nod: -10 }, RA: { raise: 80, spread: 50 }, LA: { raise: 80, spread: 50 }, RL: tuck(40, 10, .3), LL: tuck(74, 8, .5) }], [50, { ...AIR, T: { ...AIR.T, lean: AIR.T.lean - 360 } }]]);
	const sky = k => ({ T: { lean: 58 + k, twist: 6, up: 0 }, H: { nod: -46, turn: -4 }, RA: { raise: 66, spread: 64 + k, swing: 0 }, LA: { raise: 74, spread: 60 - k, swing: 0 }, RL: off(4, -36 - k, 14, { up: .1 }), LL: off(4, 4 + k, 14, { up: .5 }) });
	clip('web_queda', { len: 44, loop: true }, [[0, sky(0)], [22, sky(6)], [44, sky(0)]]);
	const dive = k => ({ T: { lean: 142 + k, twist: 8 }, H: { nod: -30, turn: -4 }, RA: { raise: 8, spread: 14 + k }, LA: { raise: 4, spread: 12 }, RL: tuck(-4, 4, 0), LL: tuck(10 - k, 5, .1) });
	clip('web_mergulho', { len: 40, loop: true }, [[0, dive(0)], [20, dive(5)], [40, dive(0)]]);
	const pull = (a, b) => ({ T: { lean: 8, twist: 14 * a, up: .1 }, H: { nod: 14, turn: -8 * a }, RA: { raise: 176, swing: 6, up: .6 - .5 * b, forward: .05 + .25 * b }, LA: { raise: 176, swing: 6, up: .1 + .5 * b, forward: .3 - .25 * b }, RL: off(4, 30, 7, { up: .4 }), LL: off(4, 54, 8, { up: .6 }) });
	clip('web_recolhe', { len: 24, loop: true }, [[0, pull(1, 0)], [12, pull(-1, 1)], [24, pull(1, 0)]]);
	// three points on the street
	const three = { T: { lean: 40, twist: 10, tilt: 0, up: -1.02, forward: .14 }, H: { nod: -34, turn: -10 }, RA: { raise: -50, spread: 40 }, LA: L([-.5, -2.8, -1.4]) };
	CLIPS.web_pouso = walked({ len: 46, hit: 0, hold: 14, at: each(46, 2), late: { H: 2 } }, [[0, mix(three, { T: { up: -.7, lean: 28 } })], [5, three], [14, mix(three, { T: { up: -.97 } })], [46, GUARD]], { R: [[0, { x: .95, z: .95, yaw: 30 }], [18, { x: .95, z: .95, yaw: 30 }], [30, { x: .85, z: .92, y: .2, yaw: 29 }], [40, FEET.R], [46, FEET.R]], L: [[0, { x: -.7, z: 0, yaw: 14 }], [20, { x: -.7, z: 0, yaw: 14 }], [32, { x: -.7, z: -.5, y: .2, yaw: 8 }], [40, FEET.L], [46, FEET.L]] });
	const run = { T: { lean: 22, up: -.2 }, H: { nod: -14 }, RA: { raise: 40, swing: 20 }, LA: { raise: 40, swing: 20 } };
	clip('web_rola', { len: 34, hold: 26 }, [[0, { T: { lean: 40, up: -1 }, H: { nod: -20 }, RA: { raise: 100, swing: 10, forward: .3 }, LA: { raise: 100, swing: 10, forward: .3 }, RL: tuck(40, 6, .3), LL: tuck(80, 6, .6) }], [9, { T: { lean: 140, up: -1.55 }, H: { nod: -50 }, RA: { raise: 96, swing: 20, forward: .3 }, LA: { raise: 96, swing: 20, forward: .3 }, RL: tuck(112, 6, .8), LL: tuck(106, 6, .8) }], [20, { T: { lean: 288, up: -1.5 }, H: { nod: -40 }, RA: { raise: 84, swing: 20, forward: .3 }, LA: { raise: 84, swing: 20, forward: .3 }, RL: tuck(110, 6, .8), LL: tuck(94, 6, .7) }], [34, { ...run, T: { lean: 386, up: -.3 }, RL: off(0, -30, 6, { ground: 1 }), LL: off(0, 40, 6, { ground: 1 }) }]]);
}

// On somebody's back, high up: one arm round the neck, the knees in the ribs, and whatever is left hits -----------------------
{
	const on = k => ({ T: { lean: 18 + k, twist: -14, up: .1, forward: .1 }, H: { nod: -10, turn: 12 }, LA: { raise: 100, swing: 58, forward: .75, up: .15 }, RA: { raise: 84, swing: 24, forward: .35, up: 0 }, RL: off(-10, 58 + k, 16, { up: .7, forward: .15 }), LL: off(-4, 50 - k, 18, { up: .65, forward: .15 }) });
	clip('web_agarrado', { len: 48, loop: true }, [[0, on(0)], [24, on(5)], [48, on(0)]]);
	const cock = over(on(0), { T: { lean: 2, twist: -44 }, H: { turn: 38 }, RA: { raise: 120, swing: 6, spread: 26, forward: -.5, up: .1 } }), hit = over(on(0), { T: { lean: 30, twist: 34, forward: .35 }, H: { nod: -18, turn: -28 }, RA: { raise: 104, swing: 44, forward: .8, up: .1 } });
	clip('web_preso_soco', { hit: 7, len: 28, hold: 10 }, [[0, cock], [3, over(cock, { T: { twist: -50 } })], [7, hit], [10, over(hit, { T: { twist: 42 } })], [28, on(0)]]);
	// lets the legs go, comes round on one arm and brings the shin into the side
	const out = { T: { lean: -6, twist: 30, tilt: -30, right: .8 }, H: { nod: -4, turn: -20, tilt: 14 }, LA: { raise: 110, swing: 50, spread: 30, forward: .7, up: .3 }, RA: { raise: 40, spread: 50 }, RL: tuck(20, 34, 0), LL: tuck(50, 10, .4) };
	const shin = { T: { lean: 2, twist: 80, tilt: -48, right: .7, forward: .1 }, H: { nod: -4, turn: -58, tilt: 24 }, LA: { raise: 104, swing: 64, forward: .7, up: .3 }, RA: { raise: 30, spread: 60 }, RL: { twist: 0, raise: 64, spread: 14, up: -.3, root: 0 }, LL: tuck(30, 8, .3) };
	clip('web_preso_lado', { hit: 10, len: 38, hold: 14 }, [[0, on(0)], [6, out], [10, shin], [14, over(shin, { T: { twist: 92 } })], [38, on(0)]]);
	// the line round the neck, both feet between the shoulders, and the face comes back to meet the forehead
	const brace = { T: { lean: -44, twist: 0, forward: -.5, up: .1 }, H: { nod: 24 }, RA: { raise: 106, swing: 12, forward: .75, up: .2 }, LA: { raise: 106, swing: 12, forward: .75, up: .2 }, RL: tuck(74, 8, .3), LL: tuck(74, 8, .3) };
	const butt = { T: { lean: 34, twist: 0, forward: .8, up: .3 }, H: { nod: -30 }, RA: { raise: 60, swing: 20, forward: .1 }, LA: { raise: 60, swing: 20, forward: .1 }, RL: tuck(66, 10, .7), LL: tuck(66, 10, .7) };
	clip('web_preso_puxa', { hit: 14, len: 42, hold: 18, leads: { H: -1 } }, [[0, on(0)], [9, brace], [14, butt], [18, over(butt, { T: { lean: 40 } })], [42, on(0)]]);
	// over the head on the line, once round, both heels down on the shoulders
	clip('web_preso_mortal', { hit: 18, len: 46, hold: 22 }, [[0, on(0)], [7, { T: { lean: 96, up: 1.6, forward: .2 }, H: { nod: -30 }, RA: { raise: 110, swing: 10, forward: .5 }, LA: { raise: 110, swing: 10, forward: .5 }, RL: tuck(90, 6, .7), LL: tuck(90, 6, .7) }], [13, { T: { lean: 236, up: 2.2, forward: .3 }, H: { nod: -30 }, RA: { raise: 90, swing: 10, forward: .4 }, LA: { raise: 90, swing: 10, forward: .4 }, RL: tuck(110, 6, .8), LL: tuck(110, 6, .8) }], [18, { T: { lean: 372, up: 1.7, forward: .45 }, H: { nod: -24 }, RA: { raise: 20, spread: 50 }, LA: { raise: 20, spread: 50 }, RL: tuck(40, 8, -.3), LL: tuck(40, 8, -.3) }], [22, { T: { lean: 380, up: 1.4, forward: .4 }, H: { nod: -28 }, RA: { raise: 30, spread: 50 }, LA: { raise: 30, spread: 50 }, RL: tuck(56, 8, .1), LL: tuck(56, 8, .1) }], [46, { ...on(0), T: { ...on(0).T, lean: 378 } }]]);
	// tied up: arms against the sides, legs together, only the shoulders still fight
	const tied = k => ({ T: { lean: 8 + 4 * k, twist: 9 * k, tilt: 4 * k }, H: { nod: -4, turn: -10 * k, tilt: -5 * k }, RA: { raise: 6, swing: 8, spread: -3, right: -.12 }, LA: { raise: 6, swing: 8, spread: -3, right: .12 }, RL: off(0, 2, -1, { up: 0 }), LL: off(0, 6, -1, { up: .05 }) });
	clip('web_amarrado', { len: 36, loop: true }, [[0, tied(0)], [9, tied(1)], [18, tied(0)], [27, tied(-1)], [36, tied(0)]]);
}

// Every one of them in plumb (prumo.js). A kick leans away from its leg on purpose, so it is only half straightened.
{
	const air = /_ar|balanco|atira|solta|queda|mergulho|recolhe|agarrado|preso|voadora|sobre|lado|roda|amarrado|arremessa/, kicks = /giro|quebra|mao|chutes|web_longe|calcanhar|voadora|preso_lado|ar_lado|roda|lado$/, floats = /balanco|roda|amarrado|agarrado|queda|mergulho|recolhe/;
	for (const id in CLIPS) { const c = CLIPS[id]; if (floats.test(id)) continue; CLIPS[id] = plumb({ ...c, street: !air.test(id) }, { straight: kicks.test(id) ? .35 : .8, legs: air.test(id) ? 0 : 1, frames: c.loop ? each(c.len, 6) : [...each(Math.min(c.len, (c.hit ?? 8) + 12), 1), ...each(c.len, 3).filter(f => f > (c.hit ?? 8) + 13)] }); }
}

// the same with the line in the left hand
for (const id of ['web_balanco', 'web_atira', 'web_solta']) CLIPS[id + '_e'] = { ...CLIPS[id], keys: CLIPS[id].keys.map(k => ({ f: k.f, p: mirror(k.p) })) };

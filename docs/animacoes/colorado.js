// El Colorado's three new moves, as data: the clips (the very format of the game's ColoradoClips: named angles in
// degrees, limb slides in studs, 60 frames a second) and the scenes that show them (who stands where, when each thing
// happens). No drawing here: a scene is a sum of its frame, so it can be stopped, dragged and run backwards.
import * as THREE from './three.module.min.js';

const D = Math.PI / 180;
export const FPS = 60;
export const PARTS = ['T', 'H', 'RA', 'LA', 'RL', 'LL'];
export const NAME = { T: 'Torso', H: 'Head', RA: 'RightArm', LA: 'LeftArm', RL: 'RightLeg', LL: 'LeftLeg' };

// The clips ----------------------------------------------------------------------------------------------------------
const leg = (twist, raise, spread, more) => ({ twist, raise, spread, root: 1, ground: 1, ...more });
const air = (twist, raise, spread, more) => ({ twist, raise, spread, root: 1, ...more }); // off the floor
const GUARD = {
	T: { lean: 10, twist: -25, up: -.35 }, H: { nod: -2, turn: 12 },
	RA: { raise: 150, swing: 62, forward: .15, right: -.1 }, LA: { raise: 138, swing: 32, forward: .2 }, RL: leg(-25, -16, 6), LL: leg(-10, 14, 4),
};
// both hands on the handle, together in front of the chest wherever the arms point
const hold = (p, raise, forward, up, s = 0) => ({ ...p, RA: { raise, swing: s, spread: -30, forward, up, right: -.2 }, LA: { raise: raise - 3, swing: -s, spread: -30, forward, up, right: .2 } });
const clip = (len, hit, last, leads, keys) => ({ len, hit, hold: last, loop: false, leads, keys: keys.map(([f, p]) => ({ f, p })) });
export const CLIPS = {};

// 1. The throw: one hand, over the head. He takes aim with the left one, the weight pulls him back at the top, and once
// it is gone his own swing drags him ahead on one foot.
{
	const lift = { T: { lean: -2, twist: -36, up: -.22, forward: -.05 }, H: { nod: 0, turn: 32 }, RA: { raise: 168, spread: 12, swing: 6, up: .12 }, LA: { raise: 74, swing: 8, spread: 8, forward: .25 }, RL: leg(-30, -18, 8), LL: leg(-12, 16, 6) };
	const aim = { T: { lean: -12, twist: -46, tilt: 3, up: -.16, forward: -.25 }, H: { nod: 3, turn: 42, tilt: -5 }, RA: { raise: 192, spread: 16, swing: 4, up: .3, forward: -.1 }, LA: { raise: 100, swing: -42, spread: 4, forward: .5 }, RL: leg(-34, -14, 9), LL: leg(-14, 25, 6) };
	const load = { T: { lean: -21, twist: -52, tilt: 5, up: -.24, forward: -.46 }, H: { nod: 10, turn: 46, tilt: -7 }, RA: { raise: 204, spread: 18, swing: 2, up: .34, forward: -.16 }, LA: { raise: 104, swing: -48, spread: 4, forward: .56 }, RL: leg(-36, -7, 9), LL: air(-14, 40, 6, { up: .12, forward: .1 }) };
	const step = { T: { lean: 6, twist: -20, up: -.42, forward: .3 }, H: { nod: -4, turn: 18 }, RA: { raise: 178, spread: 14, swing: 6, up: .4, forward: .1 }, LA: { raise: 66, swing: 0, spread: 24, forward: .1 }, RL: leg(-22, -34, 7), LL: leg(-6, 34, 5) };
	const loose = { T: { lean: 27, twist: 20, up: -.62, forward: .8 }, H: { nod: -16, turn: -18 }, RA: { raise: 122, spread: 2, swing: 6, up: .1, forward: .72 }, LA: { raise: 6, swing: 0, spread: 40, forward: -.2 }, RL: leg(-6, -46, 7), LL: leg(2, 34, 5) };
	const past = { T: { lean: 44, twist: 46, tilt: -5, up: -.74, forward: 1.02 }, H: { nod: -30, turn: -38 }, RA: { raise: 44, spread: 0, swing: 40, forward: .5, up: -.12 }, LA: { raise: -34, swing: 0, spread: 46, forward: -.25 }, RL: air(8, -58, 8, { up: .34 }), LL: leg(12, 24, 5) };
	const hop = { T: { lean: 31, twist: 30, tilt: -11, up: -.3, forward: .85, right: -.12 }, H: { nod: -24, turn: -24, tilt: 8 }, RA: { raise: 36, spread: 72, swing: 10, right: .12 }, LA: { raise: 16, spread: 84, swing: 0, right: -.12 }, RL: air(8, -66, 12, { up: .5 }), LL: leg(12, 6, 4) };
	const teeter = { T: { lean: -7, twist: 6, tilt: 9, up: -.2, forward: .3, right: .1 }, H: { nod: 4, turn: -4, tilt: -9 }, RA: { raise: 58, spread: 62, swing: 14, right: .15 }, LA: { raise: 40, spread: 74, swing: 0, right: -.15 }, RL: leg(-8, -8, 12), LL: leg(10, 18, 10) };
	// a hand over the eyes: did it land?
	const look = { T: { lean: 7, twist: 12, up: -.12, forward: .1 }, H: { nod: 5, turn: -10, tilt: 5 }, RA: { raise: 158, spread: 20, swing: 38, up: .14, forward: .06 }, LA: { raise: -10, spread: -30, swing: 6, up: -.2, right: -.6 }, RL: leg(-10, -12, 9), LL: leg(10, 13, 8) };
	const look2 = { ...look, T: { lean: 10, twist: 14, up: -.16, forward: .16 }, H: { nod: 9, turn: -12, tilt: 7 } };
	CLIPS.colorado_arremesso = clip(98, 32, 39, { H: -2, LA: -1 }, [[0, GUARD], [9, lift], [17, aim], [24, load], [28, step], [32, loose], [39, past], [51, hop], [65, teeter], [80, look], [92, look2], [98, look2]]);

	// it comes back: arms up, he has it, and it has him
	const see = { T: { lean: -5, twist: 4, up: -.18, forward: 0 }, H: { nod: 17, turn: -3, tilt: 0 }, RA: { raise: 122, spread: 26, swing: 16, up: .06, right: .05 }, LA: { raise: 130, spread: 24, swing: 16, up: .06, right: -.05 }, RL: leg(-14, -14, 9), LL: leg(8, 13, 8) };
	const reach = hold({ T: { lean: -3, twist: 0, up: 0, forward: .14 }, H: { nod: 20 }, RL: leg(-12, -18, 8), LL: leg(6, 15, 7) }, 154, .22, .42);
	const caught = hold({ T: { lean: -15, twist: -8, up: -.34, forward: -.38 }, H: { nod: 5, turn: 6, tilt: -4 }, RL: leg(-20, -30, 9), LL: leg(2, 26, 8) }, 126, .1, .1, 4);
	const swept = hold({ T: { lean: -24, twist: -26, tilt: 8, up: -.52, forward: -.72 }, H: { nod: -4, turn: 22, tilt: -9 }, RL: leg(-32, -36, 11), LL: air(-10, 42, 9, { up: .22 }) }, 104, 0, -.12, 10);
	const save = hold({ T: { lean: 15, twist: -20, tilt: -7, up: -.52, forward: -.1 }, H: { nod: -14, turn: 14, tilt: 8 }, RL: leg(-26, -24, 11), LL: leg(-2, 24, 10) }, 78, .2, -.2, 6);
	const proud = hold({ T: { lean: -6, twist: -20, up: -.12 }, H: { nod: 9, turn: 16, tilt: 3 }, RL: leg(-24, -13, 9), LL: leg(-4, 12, 8) }, 98, .05, 0, 6);
	CLIPS.colorado_pegar = clip(98, 24, 32, { H: 1 }, [[0, look2], [10, see], [20, reach], [24, caught], [33, swept], [48, save], [64, proud], [78, proud], [98, GUARD]]);
}

// 2. The leap to who is caught by the horn: he runs the hammer up behind him and comes down with the whole body. In the
// air it is the same leap, and then he hangs on to the victim's shoulder with one hand and hits with whatever is left.
{
	const crouch = hold({ T: { lean: 36, twist: -16, up: -.98, forward: .16 }, H: { nod: -28, turn: 14 }, RL: leg(-20, -38, 8), LL: leg(-2, 34, 7) }, 10, -.12, -.22);
	const deep = hold({ T: { lean: 41, twist: -18, up: -1.08, forward: .22 }, H: { nod: -32, turn: 15 }, RL: leg(-20, -41, 8), LL: leg(-2, 36, 7) }, 2, -.16, -.26);
	const off = hold({ T: { lean: 17, twist: -8, up: .05, forward: .4 }, H: { nod: -4, turn: 6 }, RL: air(-14, -34, 6), LL: air(-4, 22, 6, { up: .2 }) }, 96, .2, .15);
	const rise = hold({ T: { lean: -8, twist: -8, tilt: 3, up: .12, forward: .1 }, H: { nod: -4, turn: 6, tilt: -3 }, RL: air(-10, -52, 9, { up: .25 }), LL: air(-4, 58, 8, { up: .55, forward: .2 }) }, 162, .05, .42);
	const peak = hold({ T: { lean: -20, twist: -10, tilt: 4, up: .1, forward: -.1 }, H: { nod: -2, turn: 8, tilt: -4 }, RL: air(-10, -62, 10, { up: .35 }), LL: air(-4, 66, 9, { up: .65, forward: .25 }) }, 186, -.16, .52);
	const down = hold({ T: { lean: 34, twist: 4, up: -.5, forward: .5 }, H: { nod: -16, turn: -2 }, RL: leg(-16, -40, 8), LL: leg(-2, 32, 7) }, 86, .6, -.15);
	const sunk = hold({ T: { lean: 42, twist: 6, up: -.96, forward: .62 }, H: { nod: -24, turn: -2 }, RL: leg(-18, -45, 8), LL: leg(-2, 36, 7) }, 58, .6, -.42);
	const up = { T: { lean: 16, twist: -14, up: -.52, forward: .2 }, H: { nod: -8, turn: 8 }, RA: { raise: 112, swing: 40, spread: 0, forward: .15 }, LA: { raise: 118, swing: 26, spread: 0, forward: .2 }, RL: leg(-24, -22, 7), LL: leg(-8, 20, 5) };
	const start = [[0, GUARD], [9, crouch], [15, deep], [21, off], [28, rise], [36, peak]];
	CLIPS.colorado_salto = clip(66, 42, 48, { H: -1 }, [...start, [42, down], [48, sunk], [58, up], [66, GUARD]]);

	const smack = hold({ T: { lean: 33, twist: 4, up: 0, forward: .45 }, H: { nod: -14, turn: -2 }, RL: air(-8, -30, 9), LL: air(0, 10, 8) }, 90, .6, -.1);
	const after = hold({ T: { lean: 38, twist: 10, tilt: 4, up: -.05, forward: .5 }, H: { nod: -18, turn: -6, tilt: -4 }, RL: air(0, -14, 10), LL: air(0, -26, 9) }, 56, .5, -.4);
	// the left hand has the shoulder and stays there; the legs run in the air
	const grab = { raise: 100, swing: 6, spread: 2, forward: .62, up: .05 };
	const cling = (k, twist, lean, more) => ({ T: { lean, twist, tilt: k * 5, right: k * .06 }, H: { nod: -lean * .5, turn: -twist * .75, tilt: -k * 4 }, LA: { ...grab, swing: 6 + twist * .75 }, RL: air(0, -20 + k * 34, 9, { up: .12 + k * .12 }), LL: air(0, -20 - k * 34, 9, { up: .12 - k * .12 }), ...more });
	const back = s => ({ RA: { raise: 74, swing: -16, spread: 34, forward: -.35 * s, up: .05 } }), fist = (raise, more) => ({ RA: { raise, swing: -26, spread: 0, forward: .95, up: .05, ...more } });
	const hang = cling(1, -10, 8, back(1));
	CLIPS.colorado_salto_ar = clip(66, 42, 48, { H: -1 }, [...start, [42, smack], [48, after], [58, cling(-.4, -18, 8, back(.8))], [66, hang]]);
	// The game plays each blow by its own key press: the four of the hang apart, and every one of them (and the leap) goes on
	// swinging from the shoulder until something else happens.
	const swing = (from, first = -.5) => [0, 1, 2, 3, 4].map(i => [from + 34 * (i + 1), cling(first * (i % 2 ? -1 : 1) * .9, -12, 6 + (i % 2) * 2, back(.8))]);
	CLIPS.colorado_salto_ar = clip(236, 42, 48, { H: -1 }, [...start, [42, smack], [48, after], [58, cling(-.4, -18, 8, back(.8))], [66, hang], ...swing(66)]);
	CLIPS.colorado_pendurado = clip(150, 13, 18, { H: -1, RL: 2, LL: 2 }, [
		[0, hang], [8, cling(-.6, -40, 2, back(1.3))], [13, cling(-1, 30, 17, fist(88))], [18, cling(-.9, 34, 19, fist(86))],
		[30, cling(1, -42, 0, { RA: { raise: 44, swing: -6, spread: 30, forward: -.4, up: 0 } })], [35, cling(.7, 26, 12, fist(112, { up: .2 }))], [40, cling(.3, 31, 11, fist(118, { up: .24 }))],
		[53, cling(-1, -46, -4, { RA: { raise: 150, swing: 6, spread: 34, forward: -.2, up: .3 } })], [60, cling(-.5, 34, 22, fist(70, { up: -.05 }))], [65, cling(0, 38, 25, fist(62, { up: -.1 }))],
		// the last one is with the head
		[80, { ...cling(.9, -6, -27, { RA: { raise: 96, swing: 6, spread: 6, forward: .4, up: .05 } }), H: { nod: 24, turn: 4, tilt: -4 } }],
		[87, { ...cling(.2, 0, 34, { RA: { raise: 84, swing: 6, spread: 6, forward: .3, up: .05 } }), T: { lean: 34, twist: 0, forward: .75, up: .15 }, H: { nod: -30, turn: 0, forward: .1 } }],
		[92, { ...cling(0, 2, 31, { RA: { raise: 86, swing: 6, spread: 6, forward: .3, up: .05 } }), T: { lean: 31, twist: 2, forward: .66, up: .12 }, H: { nod: -27, turn: -2 } }],
		// and it hurt him as well
		[110, { ...cling(-.8, -14, -6, { RA: { raise: 162, swing: 44, spread: 20, forward: .1, up: .16 } }), H: { nod: -10, turn: 16, tilt: 14 } }],
		[130, { ...cling(.6, -16, -3, { RA: { raise: 160, swing: 46, spread: 20, forward: .1, up: .16 } }), H: { nod: -6, turn: 12, tilt: -12 } }],
		[150, hang],
	]);
	const cut = (name, from, hit, last, keep) => {
		const keys = CLIPS.colorado_pendurado.keys.filter(k => k.f >= from && k.f <= keep).map(k => [k.f - from, k.p]), end = keep - from + 18;
		CLIPS[name] = clip(end + 170, hit - from, last - from, { H: -1, RL: 2, LL: 2 }, [...keys, [end, hang], ...swing(end)]);
	};
	cut('colorado_pendurado1', 0, 13, 18, 18);
	cut('colorado_pendurado2', 18, 35, 40, 40);
	cut('colorado_pendurado3', 40, 60, 65, 65);
	cut('colorado_pendurado4', 65, 87, 92, 130);
	// back on the floor from up there: all fours, one look at his own legs, chest out
	const legs = { T: { lean: 6, twist: 0, up: .1 }, H: { nod: -30 }, RA: { raise: 118, spread: 52, up: .2 }, LA: { raise: 112, spread: 58, up: .2 }, RL: air(0, 6, 10), LL: air(0, 22, 10, { up: .2 }) };
	const squat = { T: { lean: 46, twist: 8, up: -1.12, forward: .25 }, H: { nod: -28 }, RA: { raise: 74, spread: 30, swing: 0, forward: .2 }, LA: { raise: 66, spread: 36, swing: 0, forward: .2 }, RL: leg(-14, -40, 13), LL: leg(14, 38, 13) };
	const knees = { T: { lean: 34, twist: -6, tilt: -4, up: -.62, forward: .1 }, H: { nod: -34, turn: 4, tilt: 5 }, RA: { raise: 18, spread: 4, swing: 8, up: -.1 }, LA: { raise: 24, spread: 4, swing: 8, up: -.1 }, RL: leg(-12, -20, 12), LL: leg(12, 22, 12) };
	const chest = { T: { lean: -9, twist: -10, up: -.08 }, H: { nod: 12, turn: 10 }, RA: { raise: -14, spread: -34, swing: 6, up: -.2, right: .62 }, LA: { raise: -14, spread: -34, swing: 6, up: -.2, right: -.62 }, RL: leg(-20, -8, 11), LL: leg(12, 9, 11) };
	CLIPS.colorado_pouso = clip(84, 4, 10, { H: -2 }, [[0, legs], [5, squat], [12, { ...squat, T: { ...squat.T, up: -1.18, lean: 49 } }], [30, knees], [44, knees], [62, chest], [84, GUARD]]);
}

// 3. The antennae, shorter, and the blow they feel coming.
{
	const listen = (turn, tilt, hand) => ({
		T: { lean: 13, twist: turn * .3, tilt: tilt * .4, up: -.42, forward: .1 }, H: { nod: -4, turn, tilt },
		RA: { raise: 142 + hand * 10, spread: 34, swing: 42, forward: .05, up: .1, right: .12 }, LA: { raise: 142 - hand * 10, spread: 34, swing: 42, forward: .05, up: .1, right: -.12 }, RL: leg(-12, -24, 10), LL: leg(10, 20, 10),
	});
	const there = { T: { lean: -8, twist: 14, up: -.06, forward: -.1 }, H: { nod: 10, turn: -12, tilt: 3 }, RA: { raise: 92, spread: 8, swing: 6, forward: .5 }, LA: { raise: 150, spread: 40, swing: 36, up: .12, right: -.1 }, RL: leg(-12, -14, 9), LL: leg(12, 12, 9) };
	CLIPS.colorado_anteninhas_curta = clip(88, 60, 70, { T: 1, H: -1 }, [[0, GUARD], [10, listen(0, 0, 0)], [20, listen(44, 8, 1)], [28, listen(48, 9, 1)], [41, listen(-44, -8, -1)], [49, listen(-48, -9, -1)], [60, there], [70, { ...there, T: { ...there.T, lean: -10, up: -.02 } }], [88, GUARD]]);

	// The head knows first. Then a foot slips forward, the chest goes back and the blow passes over it; the foot he lost is
	// what the other one trips on. The arms bring him up again, half a turn later.
	const jerk = { T: { lean: 2, twist: -20, up: -.2, forward: -.05 }, H: { nod: 8, turn: 14, tilt: -9 }, RA: { raise: 128, swing: 34, spread: 14, forward: .1 }, LA: { raise: 120, swing: 22, spread: 16, forward: .1 }, RL: leg(-24, -12, 7), LL: leg(-10, 16, 5) };
	const slip = { T: { lean: -36, twist: -4, tilt: 5, up: -.72, forward: -.5 }, H: { nod: -10, turn: 0, tilt: -4 }, RA: { raise: 96, spread: 66, swing: 0, right: .15, up: .1 }, LA: { raise: 118, spread: 58, swing: 0, right: -.15, up: .1 }, RL: leg(-14, -10, 9), LL: air(-4, 58, 8, { up: .3, forward: .4 }) };
	const under = { T: { lean: -58, twist: 6, tilt: 7, up: -1.02, forward: -.74 }, H: { nod: -24, turn: -4, tilt: -6 }, RA: { raise: 132, spread: 64, swing: 0, right: .2, up: .16 }, LA: { raise: 92, spread: 76, swing: 0, right: -.2, up: .1 }, RL: leg(-10, -4, 10, { up: 0 }), LL: air(-2, 80, 8, { up: .5, forward: .55 }) };
	const under2 = { ...under, T: { lean: -61, twist: 9, tilt: 8, up: -1.08, forward: -.78 }, H: { nod: -26, turn: -10, tilt: -7 }, RA: { raise: 158, spread: 60, swing: 0, right: .2, up: .2 }, LA: { raise: 66, spread: 82, swing: 0, right: -.2, up: .08 }, LL: air(-2, 84, 8, { up: .52, forward: .55 }) };
	const swing = { T: { lean: 6, twist: 22, tilt: -10, up: -.56, forward: -.1, right: .1 }, H: { nod: -12, turn: -6, tilt: 10 }, RA: { raise: 30, spread: 82, swing: 0, right: .15 }, LA: { raise: 104, spread: 52, swing: 0, right: -.15 }, RL: leg(4, -28, 11), LL: leg(18, 26, 9) };
	const ready = { T: { lean: 20, twist: -12, tilt: 6, up: -.5, forward: .15 }, H: { nod: -12, turn: 8, tilt: -6 }, RA: { raise: 96, spread: 30, swing: 24, forward: .1 }, LA: { raise: 74, spread: 48, swing: 10 }, RL: leg(-18, -26, 9), LL: leg(0, 22, 8) };
	// two pats on the chest: all of him is still there
	const pat = k => ({ T: { lean: -3, twist: -8, up: -.12 }, H: { nod: -24 + k * 4, turn: 4, tilt: 4 }, RA: { raise: 78 + k * 7, spread: 4, swing: 74, forward: .42 - k * .07, up: -.22, right: .1 }, LA: { raise: 70 - k * 5, spread: 4, swing: 70, forward: .42 + k * .07, up: -.3, right: -.1 }, RL: leg(-20, -10, 8), LL: leg(-2, 10, 7) });
	const puff = { T: { lean: -9, twist: -14, up: -.04 }, H: { nod: 12, turn: 12, tilt: 2 }, RA: { raise: -14, spread: -34, swing: 6, up: -.2, right: .62 }, LA: { raise: -14, spread: -34, swing: 6, up: -.2, right: -.62 }, RL: leg(-22, -9, 10), LL: leg(4, 9, 9) };
	CLIPS.colorado_desvio = clip(128, 16, 40, { H: 1, RA: -1, LA: -2 }, [[0, GUARD], [6, jerk], [12, slip], [18, under], [24, under2], [34, swing], [44, ready], [60, pat(1)], [69, pat(-1)], [78, pat(1)], [94, puff], [108, puff], [128, GUARD]]);

	// Whoever hits the air (anybody's): caught on that foot, three steps after his own weight, open until he is up again.
	const over = { T: { lean: 42, twist: 34, up: -.35, forward: .9 }, H: { nod: -8, turn: -18 }, RA: { raise: 104, swing: 6, spread: 0, forward: .8 }, LA: { raise: 30, spread: 46, swing: 0 }, RL: air(0, -52, 6, { up: .3 }), LL: leg(4, 22, 5) };
	const trip = { T: { lean: 58, twist: 12, tilt: -6, up: -.72, forward: 1 }, H: { nod: -34, turn: -6, tilt: 6 }, RA: { raise: 122, spread: 46, swing: 0, up: .1, right: .1 }, LA: { raise: 92, spread: 62, swing: 0, up: .1, right: -.1 }, RL: leg(4, 38, 8), LL: air(2, -62, 8, { up: .3 }) };
	const trip2 = { T: { lean: 50, twist: -14, tilt: 7, up: -.8, forward: .8 }, H: { nod: -30, turn: 8, tilt: -7 }, RA: { raise: 60, spread: 74, swing: 0, right: .15 }, LA: { raise: 96, spread: 52, swing: 0, right: -.15 }, RL: leg(-6, -42, 9), LL: leg(-2, 36, 9) };
	const bent = { T: { lean: 38, twist: 6, tilt: -3, up: -.66, forward: .35 }, H: { nod: -24, turn: -8, tilt: 5 }, RA: { raise: 16, spread: 4, swing: 6, up: -.12 }, LA: { raise: 22, spread: 6, swing: 6, up: -.12 }, RL: leg(-14, -24, 10), LL: leg(10, 24, 10) };
	CLIPS.desviado = clip(82, null, null, { H: -2, RA: -1, LA: -2 }, [[0, over], [9, trip], [20, trip2], [34, bent], [54, { ...bent, T: { ...bent.T, lean: 34, up: -.58 }, H: { nod: -16, turn: 14, tilt: 2 } }], [82, GUARD]]);
}
// For the page only: on his back, and up again.
{
	const flat = { T: { lean: 0 }, H: { nod: -6, turn: 26, tilt: 4 }, RA: { raise: 20, spread: 74 }, LA: { raise: 6, spread: 82 }, RL: { raise: 8, spread: 16 }, LL: { raise: 22, spread: 10, up: .1 } };
	const sit = { T: { lean: 24, twist: -10, up: -.9 }, H: { nod: -20, turn: 6 }, RA: { raise: 30, spread: 26 }, LA: { raise: 52, spread: 14, swing: 20 }, RL: leg(-16, -36, 9), LL: leg(6, 36, 8) };
	CLIPS.tombo = clip(110, null, null, { H: -2 }, [[0, flat], [50, { ...flat, H: { nod: 6, turn: 10, tilt: 2 }, LL: { raise: 40, spread: 10, up: .3 } }], [78, sit], [110, GUARD]]);
}
// what tools/colorado_clips.mjs writes into the game
export const GAME = ['colorado_arremesso', 'colorado_pegar', 'colorado_salto', 'colorado_salto_ar', 'colorado_pendurado1', 'colorado_pendurado2', 'colorado_pendurado3', 'colorado_pendurado4', 'colorado_pouso', 'colorado_anteninhas_curta', 'colorado_desvio', 'desviado'];
export const OWN = ['colorado_arremesso', 'colorado_pegar', 'colorado_salto', 'colorado_salto_ar', 'colorado_pendurado', 'colorado_pouso', 'colorado_anteninhas_curta', 'colorado_desvio', 'desviado'];

// Clip -> pose: the sums of the game's ClipPlayer -----------------------------------------------------------------------
const CHANNELS = ['lean', 'twist', 'tilt', 'nod', 'turn', 'raise', 'spread', 'swing', 'forward', 'up', 'right', 'root', 'ground', 'hips'];
const SOCKET = { H: [0, 1, 0], RA: [1, .5, 0], LA: [-1, .5, 0], RL: [1, -1, 0], LL: [-1, -1, 0] };
const PIVOT = { H: [0, -.5, 0], RA: [-.5, .5, 0], LA: [.5, .5, 0], RL: [.5, 1, 0], LL: [-.5, 1, 0] };
const SIDE = { RA: 1, LA: -1, RL: 1, LL: -1 };
const get = (e, n) => e?.[n] ?? (n === 'hips' ? .35 : 0);
function slopes(fs, vs, loop, period) {
	const n = fs.length, ms = new Array(n).fill(0);
	for (let i = 0; i < n; i++) {
		if (!loop && (i === 0 || i === n - 1)) continue;
		const a = (i + n - 1) % n, b = (i + 1) % n, h0 = fs[i] - fs[a] + (i === 0 ? period : 0), h1 = fs[b] - fs[i] + (i === n - 1 ? period : 0);
		if (h0 <= 0 || h1 <= 0) continue;
		const d0 = (vs[i] - vs[a]) / h0, d1 = (vs[b] - vs[i]) / h1;
		if (d0 * d1 > 0) { const w1 = 2 * h1 + h0, w2 = h1 + 2 * h0; ms[i] = (w1 + w2) / (w1 / d0 + w2 / d1); }
	}
	return ms;
}
const hermite = (s, h, v0, v1, m0, m1) => { const a = s * s, b = a * s; return (2 * b - 3 * a + 1) * v0 + (b - 2 * a + s) * h * m0 + (3 * a - 2 * b) * v1 + (b - a) * h * m1; };
const rot = (y, x, z) => new THREE.Quaternion().setFromEuler(new THREE.Euler(x * D, y * D, z * D, 'YXZ'));
const J = (p, q) => ({ p, q });
const mul = (a, b) => J(b.p.clone().applyQuaternion(a.q).add(a.p), a.q.clone().multiply(b.q));
const at = v => J(new THREE.Vector3(...v), new THREE.Quaternion());
const slide = v => at([v.right, v.up, -v.forward]);
const limb = (k, v) => J(new THREE.Vector3(), rot(v.swing * SIDE[k], v.raise, v.spread * SIDE[k]).multiply(rot(v.twist * SIDE[k], 0, 0)));
const body = (yaw, pitch, tilt) => J(new THREE.Vector3(), rot(yaw, -pitch, -tilt));
function compose(e) { // joints: T and the legs in the root's space, H and the arms in the torso's
	const T = mul(slide(e.T), body(e.T.twist, e.T.lean, e.T.tilt)), out = { T };
	out.H = mul(mul(at(SOCKET.H), slide(e.H)), body(e.H.turn, e.H.nod, e.H.tilt));
	for (const k of ['RA', 'LA']) out[k] = mul(mul(at(SOCKET[k]), slide(e[k])), limb(k, e[k]));
	for (const k of ['RL', 'LL']) {
		const v = e[k], turn = limb(k, v), w = Math.min(1, Math.max(0, v.root)), g = Math.min(1, Math.max(0, v.ground));
		let l = mul(mul(mul(T, at(SOCKET[k])), slide(v)), turn);
		if (w > 0) {
			const pelvis = J(T.p.clone(), new THREE.Quaternion().slerp(T.q, v.hips)), r = mul(mul(mul(slide(v), pelvis), at(SOCKET[k])), turn);
			l = J(l.p.lerp(r.p, w), l.q.slerp(r.q, w));
		}
		if (g > 0) l.p.y += (-3 - new THREE.Vector3(-PIVOT[k][0], -2, 0).applyQuaternion(l.q).add(l.p).y) * g;
		out[k] = l;
	}
	return out;
}
const tracks = new WeakMap();
function track(c) {
	let t = tracks.get(c);
	if (t) return t;
	const keys = c.loop && c.keys.length > 1 && c.keys[c.keys.length - 1].f === c.len ? c.keys.slice(0, -1) : c.keys, fs = keys.map(k => k.f);
	t = { fs };
	for (const k of PARTS) t[k] = CHANNELS.map(n => { const vs = keys.map(q => get(q.p[k], n)); return { n, vs, ms: slopes(fs, vs, c.loop, c.len) }; });
	tracks.set(c, t);
	return t;
}
export function jointsAt(c, frame) {
	const t = track(c), { fs } = t, n = fs.length, e = {};
	for (const k of PARTS) {
		let f = frame + (c.leads?.[k] ?? 0), i = 0, j = 0, s = 0, h = 1;
		if (c.loop) {
			f = ((f % c.len) + c.len) % c.len; i = n - 1;
			while (i > 0 && fs[i] > f) i--;
			j = (i + 1) % n; h = fs[j] - fs[i] + (j === 0 ? c.len : 0); s = h > 0 ? (f - fs[i]) / h : 0;
		} else if (f >= fs[n - 1]) i = j = n - 1;
		else if (f > fs[0]) { while (i < n - 2 && fs[i + 1] <= f) i++; j = i + 1; h = fs[j] - fs[i]; s = (f - fs[i]) / h; }
		e[k] = {};
		for (const { n: name, vs, ms } of t[k]) e[k][name] = i === j ? vs[i] : hermite(s, h, vs[i], vs[j], ms[i], ms[j]);
	}
	return compose(e);
}
export const mix = (a, b, w) => Object.fromEntries(PARTS.map(k => [k, J(a[k].p.clone().lerp(b[k].p, w), a[k].q.clone().slerp(b[k].q, w))]));
export const ease = s => { const k = Math.min(1, Math.max(0, s)); return k * k * (3 - 2 * k); };
const centre = k => at(PIVOT[k].map(v => -v));
// joints + where the root is -> the six blocks, as matrices in the world
export function blocks(j, root) {
	const out = {}, T = mul(root, j.T), one = new THREE.Vector3(1, 1, 1);
	out.T = T;
	for (const k of ['H', 'RA', 'LA']) out[k] = mul(mul(T, j[k]), centre(k));
	for (const k of ['RL', 'LL']) out[k] = mul(mul(root, j[k]), centre(k));
	return Object.fromEntries(PARTS.map(k => [k, new THREE.Matrix4().compose(out[k].p, out[k].q, one)]));
}

// A part in a scene ----------------------------------------------------------------------------------------------------
// plays: [frame, clip, from which frame of the clip, frames to pass into it, speed]. path: { f, x, y, z, yaw, pitch } keys.
const AXES = ['x', 'y', 'z', 'yaw', 'pitch', 'roll'];
export function actor(all, plays, path) {
	const list = plays.map(([f, id, from = 0, fade = 7, speed = 1]) => { const c = all[id]; if (!c) throw new Error(`no clip ${id}`); return { f, c, id, from, fade, speed }; });
	const fs = path.map(k => k.f), full = [];
	path.forEach((k, i) => full.push({ ...Object.fromEntries(AXES.map(a => [a, 0])), ...full[i - 1], ...k }));
	const roads = Object.fromEntries(AXES.map(a => { const vs = full.map(k => k[a]); return [a, { vs, ms: slopes(fs, vs, false, 0) }]; }));
	const where = (a, f) => {
		const { vs, ms } = roads[a], n = fs.length;
		if (f <= fs[0] || n === 1) return vs[0];
		if (f >= fs[n - 1]) return vs[n - 1];
		let i = 0;
		while (fs[i + 1] <= f) i++;
		const h = fs[i + 1] - fs[i], s = (f - fs[i]) / h, way = path[i + 1].by;
		if (way === 'line') return vs[i] + (vs[i + 1] - vs[i]) * s; // a push: same speed all the way
		if (way === 'fall') return vs[i] + (vs[i + 1] - vs[i]) * (a === 'y' ? s * s : s);
		if (way === 'stop') return vs[i] + (vs[i + 1] - vs[i]) * (1 - (1 - s) ** 2);
		return hermite(s, h, vs[i], vs[i + 1], ms[i], ms[i + 1]);
	};
	const self = {
		place: f => Object.fromEntries(AXES.map(a => [a, where(a, f)])),
		root(f) { const p = self.place(f); return J(new THREE.Vector3(p.x, p.y + 3, p.z), rot(p.yaw, -p.pitch, -p.roll)); },
		clip(f) { let k = 0; while (k + 1 < list.length && list[k + 1].f <= f) k++; const s = list[k]; return { id: s.id, frame: s.from + (f - s.f) * s.speed }; },
		pose(f) {
			let k = 0;
			while (k + 1 < list.length && list[k + 1].f <= f) k++;
			const play = s => jointsAt(s.c, s.from + (f - s.f) * s.speed);
			let j = play(list[k]);
			// what was playing goes on underneath while it fades
			let a = k;
			while (a > 0 && list[a].fade > 0 && f - list[a].f < list[a].fade) a--;
			if (a < k) { let u = play(list[a]); for (let b = a + 1; b <= k; b++) u = mix(u, play(list[b]), ease((f - list[b].f) / list[b].fade)); j = u; }
			return blocks(j, self.root(f));
		},
	};
	return self;
}

// The scenes -----------------------------------------------------------------------------------------------------------
// He starts at the origin and looks to -z. x is his right. Marks are the moments of the timeline.
const JAB = { soco1: 13.224, soco2: 19.081, soco3: 30.713, chute: 26.058 };
export function scenes(all) {
	const out = {};
	// 1. the throw. up = the target flies.
	out.arremesso = up => {
		const FAR = 32, HIGH = up ? 13 : 0, go = 34, hit = go + 18, back = go + 62;
		const him = actor(all, [[-60, 'colorado_parado'], [2, 'colorado_arremesso', 0, 9], [back - 24, 'colorado_pegar', 0, 6], [back + 74, 'colorado_parado', 0, 24]],
			[{ f: 33 }, { f: 54, z: -2.1 }, { f: back }, { f: back + 14, z: -.4 }]);
		const foe = up
			? actor(all, [[-60, 'levitar'], [hit, 'golpe_forte', 0, 3], [hit + 8, 'nocaute', 0, 10], [hit + 28, 'tombo', 0, 12, .9], [hit + 146, 'guarda', 0, 14]],
				[{ f: 0, y: HIGH, z: -FAR, yaw: 180 }, { f: hit - 1 }, { f: hit + 3, y: HIGH + .3, z: -FAR - 1.4 }, { f: hit + 36, y: -1.5, z: -FAR - 7.5, pitch: -78, by: 'fall' }, { f: hit + 45, z: -FAR - 8.4, y: -2.5, pitch: -90 }, { f: hit + 80 }, { f: hit + 112, y: 0, pitch: 0 }])
			: actor(all, [[-60, 'guarda'], [hit, 'golpe_forte', 0, 3], [hit + 42, 'guarda', 0, 14]], [{ f: hit, z: -FAR, yaw: 180 }, { f: hit + 22, z: -FAR - 6, by: 'stop' }]);
		const chest = [0, HIGH + 3.3, -FAR + 1.3];
		return {
			len: back + 100, him, foe, target: [0, HIGH, -FAR], up,
			hammer: { show: [[6, go]], one: true, tip: 58, fly: { go, hit, back, chest }, again: { from: back, to: back + 66, tip: 30 } },
			marks: [[0, 'Mira', 'Aponta com a esquerda, e o peso da marreta puxa ele para trás.'], [go - 6, 'Arremessa', 'Uma mão só, por cima da cabeça.'], [hit, 'Acerta', up ? '14 de dano e quem voa cai. De 15 a 50 studs.' : '14 de dano e empurra. De 15 a 50 studs.'], [go + 6, 'Sem marreta', 'O golpe leva ele junto. Um segundo sem a marreta: já pode andar e dar soco.'], [back - 14, 'Pega de volta', 'Ela volta sozinha e quase derruba ele.']].sort((a, b) => a[0] - b[0]),
			fx: [[6, 'Pop', 'hand'], [go, 'Whoosh', 'hand'], [hit, 'Tap', chest], ...(up ? [[hit + 36, 'Land', [0, .1, -FAR - 7.5]]] : [[hit + 6, 'Scrape', [0, .1, -FAR - 2]]]), [back, 'Catch', 'hand'], [back + 9, 'Scrape', 'foot'], [back + 66, 'Pop', 'hand']],
			shakes: [[hit, .16], [back, .1], ...(up ? [[hit + 36, .3]] : [])],
			camera: [[0, -26, 6, up ? 14.5 : 12.5, 0, up ? 5.6 : 4.2, -5], [go - 4, -26, 5, up ? 14.5 : 12.5, 0, up ? 5.6 : 4.2, -5.6], [hit - 3, -26, 5, up ? 25 : 17.6, 0, 3.6 + HIGH * .3, -18], [hit + 22, -26, 6, up ? 24 : 17.6, 0, 3.4 + HIGH * .22, -19], [back - 18, -26, 9, 14.3, 0, 4.6, -7], [back - 2, -34, 8, 11.3, 0, 3.6, -1.6], [back + 40, -38, 8, 10.5, 0, 3.2, -1.2], [back + 100, -34, 10, 11.8, 0, 3.6, -3]],
		};
	};
	// 2. the horn and the leap. up = the victim is in the air.
	out.salto = up => {
		const FAR = 21, HIGH = up ? 12 : 0, blow = 16, stuck = 19, jump = 36, hit = jump + 42, end = stuck + 192, stand = -FAR + 3.5, reach = stand + 1.7;
		const punches = up ? [hit + 6 + 13, hit + 6 + 35, hit + 6 + 60, hit + 6 + 87] : [];
		const plays = [[-60, 'colorado_buzina', -20, 0], [jump, up ? 'colorado_salto_ar' : 'colorado_salto', 0, 8]];
		if (up) plays.push([hit + 6, 'colorado_pendurado', 0, 14]);
		else {
			let f = hit + 16;
			for (const [id, until] of [['soco1', 22], ['soco2', 29], ['soco3', 40], ['chute', 70]]) { plays.push([f, id, 0, 6]); punches.push(Math.round(f + JAB[id])); f += until; }
			plays.push([f, 'colorado_parado', 0, 24]);
		}
		plays[0] = [-44, 'colorado_buzina', 0, 0]; // its last squeeze (frame 56) is the one that catches
		const off = end + 10;
		if (up) plays.push([off + 4, 'colorado_nocaute', 0, 10], [off + 35, 'colorado_pouso', 0, 11, .8], [off + 124, 'colorado_parado', 0, 24]);
		const him = actor(all, plays, [{ f: jump + 17 }, { f: jump + 30, z: reach * .56, y: up ? HIGH * .72 + 1.5 : 4.6 }, { f: hit, z: reach, y: HIGH }, { f: hit + 6 }, { f: hit + (up ? 14 : 18), z: stand }, ...(up ? [{ f: off }, { f: off + 6, y: HIGH + .4, z: stand + .5 }, { f: off + 41, y: 0, z: stand + 3, by: 'fall' }] : [])]);
		const foe = actor(all, [[-60, up ? 'levitar' : 'guarda'], [stuck, 'paralisado', 0, 3], [end + 20, 'golpe_forte', 0, 3], [end + 28, 'nocaute', 0, 10], [end + 43, 'tombo', 0, 12, .9], [end + 160, 'guarda', 0, 14]],
			up ? [{ f: end + 20, y: HIGH, z: -FAR, yaw: 180 }, { f: end + 24, z: -FAR - 1.6, y: HIGH + .2 }, { f: end + 51, y: -1.5, z: -FAR - 9, pitch: -78, by: 'fall' }, { f: end + 60, y: -2.5, z: -FAR - 10, pitch: -90 }, { f: end + 94 }, { f: end + 126, y: 0, pitch: 0 }]
				: [{ f: end + 20, z: -FAR, yaw: 180 }, { f: end + 34, z: -FAR - 5, y: 1.2, pitch: -40 }, { f: end + 51, y: -1.6, z: -FAR - 10, pitch: -80 }, { f: end + 60, y: -2.5, z: -FAR - 11, pitch: -90 }, { f: end + 94 }, { f: end + 126, y: 0, pitch: 0 }]);
		const body = [0, HIGH + 3.4, -FAR + .7];
		const kept = [hit, ...punches];
		return {
			len: end + (up ? 190 : 165), him, foe, target: [0, HIGH, -FAR], up, horn: { from: -37, to: 32, squeezes: [-24, -6, 12] },
			hammer: { show: [[jump + 2, up ? hit + 12 : hit + 14]], tip: 26 },
			frozen: { from: stuck, to: end, at: [0, HIGH + 3, -FAR], kept },
			marks: [[0, 'Buzina', 'O último aperto prende uma variante por 3,2 s. A marreta recarrega na hora.'], [jump, 'Salta', up ? 'Q vira um salto até a vítima, no ar também. Alcance 36.' : 'Q vira um salto até a vítima. Alcance 36.'], [hit - 1, 'Marretada', '22 de dano, guardado para o fim da paralisia.'], [hit + 8, 'Socos', up ? 'Pendurado no ombro dela: três socos e uma cabeçada. Cada acerto tira 1 s da buzina, até 4 s.' : 'Quatro golpes antes de ela soltar. Cada acerto tira 1 s da buzina, até 4 s.'], [end - 2, 'Solta', 'Tudo que ficou guardado sai de uma vez.']],
			fx: [[12, 'Wave', 'mouth'], [stuck, 'Lock', [0, HIGH + 3, -FAR]], [jump + 2, 'Pop', 'hand'], [jump + 18, 'Scrape', [0, .1, .4]], [hit, 'Tap', body], ...punches.map((f, i) => [f, 'Kept', [(i % 2 ? .4 : -.4), body[1] + (i % 3) * .5 - .4, body[2]]]), ...(up ? [] : [[hit + 2, 'Scrape', [0, .1, reach + .4]]]),
				...kept.map((_, i) => [end + 2 + i * 3, 'Tap', [[-.8, .9, .3, -.5, .6][i], body[1] + [-1, .8, 1.4, -.3, .2][i], body[2]]]), [end + 20, 'Release', [0, body[1], -FAR]], [end + 51, 'Land', [0, .1, -FAR - 9]], ...(up ? [[off + 41, 'Land', [0, .1, stand + 3], .7]] : [])],
			shakes: [[12, .06], [hit, .2], ...punches.map(f => [f, .07]), [end + 20, .42], [end + 51, .25]],
			camera: [[0, -30, up ? 4 : 9, up ? 14 : 10.6, 0, 3.6 + HIGH * .3, -6], [20, -34, up ? 5 : 9, up ? 16.5 : 12.9, 0, 3.4 + HIGH * .4, up ? -9 : -11], [jump + 16, -40, 8, up ? 16.0 : 18, 0, up ? 8.6 : 7.8, -8], [hit - 5, -56, 6, up ? 11 : 15.5, 0, up ? 15.4 : 7.2, stand + (up ? .8 : 2.4)], [hit + 9, -60, 6, up ? 10.2 : 10, 0, up ? 15.6 : 3.6, stand + .4], [hit + 60, -72, 6, 8.7, 0, 3 + HIGH, stand - 1.4], [end - 10, -84, 7, 8.7, 0, 3 + HIGH, stand - 1.4], [end + 22, -66, 8, 12.2, 0, 3 + HIGH * .85, stand - 3.4], [end + 55, -56, 9, up ? 16.0 : 13.7, 0, 3 + HIGH * .1, stand - 3.6], [end + 160, -52, 9, 12.9, 0, 3, stand - 3]],
		};
	};
	// 3. the antennae and the dodge. reply = he takes the opening.
	out.desvio = reply => {
		const rush = 96, punch = 122, miss = punch + 8, slip = miss - 14, land = slip + 40, blow = land + 30, SIDE = 2.3;
		const him = actor(all, reply
			? [[-60, 'colorado_parado'], [2, 'colorado_anteninhas_curta', 0, 13], [86, 'colorado_parado', 0, 14], [slip, 'colorado_desvio', 0, 9], [land, 'colorado_marreta', 0, 11], [land + 82, 'colorado_parado', 0, 24]]
			: [[-60, 'colorado_parado'], [2, 'colorado_anteninhas_curta', 0, 13], [86, 'colorado_parado', 0, 14], [slip, 'colorado_desvio', 0, 9], [slip + 126, 'colorado_parado', 0, 24]],
			[{ f: slip + 4 }, { f: slip + 15, x: SIDE, z: .9 }, { f: slip + 24, x: SIDE + .1, z: 1, yaw: 0 }, { f: slip + 42, x: SIDE + .2, z: 1.2, yaw: 138 }, ...(reply ? [{ f: land + 14 }, { f: land + 30, x: 1, z: 4.1, yaw: 156 }] : [])]);
		const foe = actor(all, [[-60, 'guarda'], [rush, 'calvo_corrida', 24, 12], [punch, 'calvo_soco1', 0, 7], [miss + 2, 'desviado', 0, 8], ...(reply ? [[blow, 'golpe_forte', 0, 3], [blow + 9, 'nocaute', 0, 9], [blow + 29, 'tombo', 0, 12, .9], [blow + 146, 'guarda', 0, 14]] : [[miss + 84, 'guarda', 0, 14]])],
			[{ f: rush + 2, x: -.4, z: -25, yaw: 180 }, { f: punch + 2, x: -.7, z: -4.6 }, { f: miss, x: -1, z: -2.6 }, { f: miss + 11, x: -1.5, z: 2.6, yaw: 180 }, { f: miss + 34, x: -1.1, z: 8.6 },
				...(reply ? [{ f: blow, z: 8.8 }, { f: blow + 16, x: -2.4, z: 13.5, y: 1.1, pitch: 50 }, { f: blow + 37, x: -4, z: 18.5, y: -1.6, pitch: 80 }, { f: blow + 46, x: -4.3, z: 19.4, y: -2.5, pitch: 90 }, { f: blow + 80 }, { f: blow + 112, y: 0, pitch: 0 }] : [{ f: miss + 60, yaw: 200 }, { f: miss + 88, yaw: 350 }])]);
		return {
			len: reply ? blow + 150 : slip + 175, him, foe, target: [0, 0, -25], up: false,
			hammer: { show: reply ? [[land + 4, land + 70]] : [], tip: 26 }, buzz: [[14, 62, 1], [slip - 10, slip + 26, 1.6]],
			marks: [[0, 'Escuta', 'Um segundo parado em vez de 1,8. Continua marcando a variante para o time.'], [60, 'Avisa', 'Por 5 s, o próximo golpe é desviado sozinho. Agarrão não.'], [slip - 4, 'Desvia', 'A anteninha treme, o pé escorrega e o soco passa por cima.'], [miss + 8, 'Aberta', 'A variante tropeça no pé dele e fica aberta por 0,9 s.'], ...(reply ? [[land, 'Responde', 'Dá tempo de uma marretada ou de dois socos.']] : [[land + 12, 'Confere', 'Se você não fizer nada, ele confere se está inteiro.']])],
			fx: [[slip + 12, 'Scrape', [.6, .1, -.2]], [miss, 'Whiff', [-.2, 4.6, -1]], [miss + 11, 'Scrape', [-1.2, .1, 2.6]], [miss + 22, 'Scrape', [-1.2, .1, 6]], ...(reply ? [[land + 4, 'Pop', 'hand'], [blow, 'Tap', [-.6, 3.6, 7.7]], [blow + 37, 'Land', [-4, .1, 18.5]]] : [])],
			shakes: [[miss, .05], ...(reply ? [[blow, .24], [blow + 37, .2]] : [])],
			camera: [[0, -152, 8, 8.3, 0, 3.4, 0], [56, -146, 8, 8.3, 0, 3.4, 0], [rush - 6, -58, 9, 12.2, 0, 3.4, -5.5], [punch, -78, 7, 10.1, 0, 3.2, -2], [miss + 4, -88, 6, 9.0, .2, 3, .6], [land, -100, 8, 10.1, .2, 3, 3.6], ...(reply ? [[blow, -112, 8, 10.1, 0, 3.2, 5.4], [blow + 40, -124, 9, 13.7, -1, 3, 10], [blow + 150, -124, 9, 13.7, -1, 3, 10]] : [[slip + 175, -112, 8, 10.4, 0, 3.2, 4]])],
		};
	};
	return out;
}

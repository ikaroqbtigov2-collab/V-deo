// Unbreakable: he throws the whole body into everything and never stands still. Format of briga_clips.js: named angles in
// degrees, slides in studs, 60 frames a second. Slow into the load, fast into the blow, a long way out, nothing springs back.
import { GUARD, HOVER, CHIN, leg, off, over, mirror, clip as put, blow as hitting } from './briga_clips.js';
export const CLIPS = {};
const clip = (id, o, keys) => put(id, o, keys, CLIPS);
const blow = (id, hit, len, load, strike, past, home = GUARD, leads) => hitting(id, hit, len, load, strike, past, home, leads, CLIPS);

// His guard is no guard: chest forward, hands low and open, the weight already on the front foot.
const READY = {
	T: { lean: 16, twist: -20, up: -.42, forward: .1 }, H: { nod: -8, turn: 14 },
	RA: { raise: 62, swing: 22, spread: 14, forward: .1, up: -.15 }, LA: { raise: 78, swing: 26, spread: 8, forward: .25, up: -.1 }, RL: leg(-22, -24, 7), LL: leg(-8, 20, 6),
};
const AFLOAT = {
	T: { lean: 20, twist: -18 }, H: { nod: -14, turn: 12 }, RA: { raise: 52, swing: 18, spread: 18, forward: .05 }, LA: { raise: 70, swing: 24, spread: 10, forward: .2 },
	RL: off(-16, -34, 6, { up: .1 }), LL: off(-6, 14, 6, { up: .45 }),
};

// Standing: restless, the shoulders go before the feet do.
clip('unb_parado', { len: 104, loop: true, leads: {} }, [
	[0, { T: { lean: 7, twist: -10, up: -.16 }, H: { nod: -3, turn: 8 }, RA: { raise: 14, swing: 10, spread: 9, up: -.02 }, LA: { raise: 20, swing: 12, spread: 8, forward: .08 }, RL: leg(-10, -9, 7), LL: leg(-2, 9, 6) }],
	[30, { T: { lean: 9, twist: -4, up: -.23 }, H: { nod: -4, turn: 3 }, RA: { raise: 18, swing: 11, spread: 11, up: .03 }, LA: { raise: 16, swing: 10, spread: 10, forward: .05 }, RL: leg(-8, -11, 7), LL: leg(0, 11, 6) }],
	[60, { T: { lean: 6, twist: 2, up: -.15 }, H: { nod: -3, turn: -5 }, RA: { raise: 22, swing: 12, spread: 9, up: -.01 }, LA: { raise: 14, swing: 10, spread: 9, forward: .03 }, RL: leg(-6, -9, 7), LL: leg(2, 9, 6) }],
	[104, {}]]);
CLIPS.unb_parado.keys.at(-1).p = CLIPS.unb_parado.keys[0].p;

// The combo on the ground: three blows on the way forward and one with both feet off the street --------------------------
{
	// overhand right, over the top
	const cock = { T: { lean: 2, twist: -58, tilt: 14, up: -.45, forward: -.25 }, H: { nod: 0, turn: 46, tilt: -8 }, RA: { raise: 128, swing: 14, spread: 34, forward: -.45, up: .2 }, LA: { raise: 96, swing: 12, forward: .45 }, RL: leg(-34, -20, 8), LL: leg(-16, 34, 6) };
	const land = { T: { lean: 32, twist: 50, tilt: -12, up: -.7, forward: .95 }, H: { nod: -22, turn: -30, tilt: 8 }, RA: { raise: 100, swing: 18, spread: 0, forward: .95, up: .12 }, LA: { raise: -18, spread: 30, swing: 8, forward: -.3 }, RL: leg(26, -50, 7), LL: leg(10, 36, 7) };
	blow('unb_soco1', 8, 36, cock, land, over(land, { T: { lean: 40, twist: 66, forward: 1.05 }, H: { nod: -28, turn: -40 }, RA: { raise: 78, swing: 30, up: -.1 } }), READY);
	// the left comes round from outside while he is still going
	const wound = mirror(over(cock, { T: { lean: 18, twist: -54, tilt: 4, up: -.62, forward: .2 }, H: { nod: -10, turn: 42, tilt: 0 }, RA: { raise: 84, swing: -22, spread: 12, forward: -.15, right: .2, up: 0 }, LA: CHIN.L }));
	const round = mirror({ T: { lean: 16, twist: 58, tilt: 6, up: -.66, forward: .95 }, H: { nod: -10, turn: -36 }, RA: { raise: 96, swing: 58, spread: 6, forward: .8, up: .05 }, LA: { raise: 60, swing: 40, spread: 10, forward: -.1 }, RL: leg(30, -44, 8), LL: leg(12, 32, 7) });
	blow('unb_gancho', 8, 36, wound, round, over(round, { T: { twist: -78, forward: 1 }, H: { turn: 48 }, LA: { swing: 80 } }), READY);
	// chest to chest: the shoulder, from the legs up
	const low = { T: { lean: 34, twist: -30, tilt: 6, up: -1.05, forward: -.05 }, H: { nod: -24, turn: 24 }, RA: { raise: 40, swing: 48, spread: 0, forward: -.1, up: -.2 }, LA: { raise: 74, swing: 40, forward: .3 }, RL: leg(-24, -40, 8), LL: leg(-10, 40, 7) };
	const ram = { T: { lean: 24, twist: 62, tilt: -10, up: -.4, forward: 1.3 }, H: { nod: -16, turn: -46 }, RA: { raise: 58, swing: 82, spread: -4, forward: .45, up: -.2 }, LA: { raise: -30, spread: 28, swing: 4, forward: -.3 }, RL: leg(30, -46, 7), LL: leg(12, 30, 7) };
	blow('unb_ombro', 8, 38, low, ram, over(ram, { T: { lean: 18, twist: 72, up: -.3, forward: 1.45 }, H: { nod: -12, turn: -52 } }), READY);
	// both feet leave the ground behind one fist
	const sink = { T: { lean: 30, twist: -52, tilt: 8, up: -1, forward: -.3 }, H: { nod: -22, turn: 42 }, RA: { raise: 74, swing: 20, spread: 30, forward: -.6, up: -.1 }, LA: { raise: 104, swing: 14, forward: .4 }, RL: leg(-32, -42, 8), LL: leg(-14, 40, 7) };
	const leap = { T: { lean: 22, twist: -34, tilt: 4, up: .35, forward: .5 }, H: { nod: -16, turn: 28 }, RA: { raise: 112, swing: 18, spread: 26, forward: -.5, up: .2 }, LA: { raise: 112, swing: 10, forward: .6 }, RL: off(-10, 44, 7, { up: .7 }), LL: off(-4, -30, 6, { up: .1 }) };
	const fly = { T: { lean: 46, twist: 60, tilt: -8, up: .3, forward: 1.35 }, H: { nod: -32, turn: -38 }, RA: { raise: 112, swing: 6, forward: 1, up: .05 }, LA: { raise: -40, spread: 20, forward: -.35 }, RL: off(24, -66, 5, { up: .05 }), LL: off(10, 12, 7, { up: .55 }) };
	const down = { T: { lean: 44, twist: 66, tilt: -6, up: -.9, forward: 1.4 }, H: { nod: -30, turn: -42 }, RA: { raise: 74, swing: 30, forward: .8, up: -.15 }, LA: { raise: -30, spread: 34, forward: -.3 }, RL: leg(26, -56, 8), LL: leg(12, 46, 7) };
	clip('unb_voador', { hit: 14, len: 66, hold: 24, leads: { T: 1, H: -2 } }, [[0, sink], [4, over(sink, { T: { up: -1.06 } })], [9, leap], [14, fly], [24, down], [30, over(down, { T: { lean: 40, up: -.86 } })], [66, READY]]);
}

// Quebra-órbita ------------------------------------------------------------------------------------------------------------
{
	// on the street: from the knees to over the head, and he hangs there with nothing to cover him
	const dip = { T: { lean: 44, twist: -56, tilt: 12, up: -1.3, forward: -.05 }, H: { nod: -30, turn: 44 }, RA: { raise: 12, swing: 16, spread: 20, forward: -.35, up: -.4 }, LA: { raise: 100, swing: 30, forward: .3 }, RL: leg(-32, -48, 9), LL: leg(-14, 46, 7) };
	const rise = { T: { lean: -8, twist: 46, tilt: -6, up: -.3, forward: .75 }, H: { nod: 20, turn: -26 }, RA: { raise: 148, swing: 16, spread: -2, forward: .6, up: .55 }, LA: { raise: -34, spread: 24, forward: -.25 }, RL: leg(22, -34, 6), LL: leg(8, 22, 6) };
	const top = { T: { lean: -20, twist: 76, tilt: -8, up: .6, forward: .8 }, H: { nod: 32, turn: -44 }, RA: { raise: 176, swing: 10, spread: 0, forward: .15, up: .8 }, LA: { raise: -48, spread: 30, forward: -.2 }, RL: off(26, -22, 5, { up: .6, forward: .55 }), LL: off(10, 52, 6, { up: 1.2, forward: .5 }) };
	const open = { T: { lean: 30, twist: 40, tilt: 6, up: -.75, forward: .7 }, H: { nod: -20, turn: -24 }, RA: { raise: 40, spread: 40, swing: 0, forward: .1, up: -.2 }, LA: { raise: 6, spread: 40, swing: 0 }, RL: leg(14, -46, 9), LL: leg(4, 40, 8) };
	clip('unb_orbita', { hit: 17, len: 86, hold: 28, leads: { T: 1, H: -2 } }, [[0, over(dip, { T: { up: -.9, lean: 34 } })], [9, dip], [12, over(dip, { T: { twist: -62, up: -1.36 } })], [17, rise], [21, over(rise, { T: { lean: -14, twist: 60, up: -.02 }, H: { nod: 26, turn: -36 }, RA: { raise: 164, up: .7, forward: .4 }, RL: { raise: -28, up: .22, forward: .2 }, LL: { raise: 36, up: .5, forward: .2 } })], [28, top], [42, open], [58, over(open, { T: { lean: 34, up: -.8 }, H: { nod: -26 } })], [86, READY]]);
	// in the air: once round with the whole body, and the side of the fist at the end of it
	const coil = { T: { lean: 12, twist: -58, tilt: 6, forward: -.1 }, H: { nod: -8, turn: 44 }, RA: { raise: 104, swing: 70, forward: .1 }, LA: { raise: 104, swing: 64, forward: .15 }, RL: off(0, 34, 6, { up: .65, hips: 1 }), LL: off(0, 12, 5, { up: .4, hips: 1 }) };
	const half = { T: { lean: 26, twist: 150, tilt: 0, forward: .1 }, H: { nod: -10, turn: 30 }, RA: { raise: 100, swing: 60, forward: .1 }, LA: { raise: 100, swing: 60, forward: .1 }, RL: off(0, 14, 5, { up: .5, hips: 1 }), LL: off(0, 26, 5, { up: .5, hips: 1 }) };
	const side = { T: { lean: 22, twist: 372, tilt: -14, forward: .8 }, H: { nod: -12, turn: -10 }, RA: { raise: 94, swing: 0, spread: 6, forward: .95 }, LA: { raise: 20, spread: 56, swing: 0, forward: -.2 }, RL: off(0, -46, 6, { up: .1, hips: 1 }), LL: off(0, 22, 8, { up: .55, hips: 1 }) };
	clip('unb_giro', { hit: 20, len: 76, hold: 31, leads: { T: 1, H: 1 } }, [[0, coil], [6, over(coil, { T: { twist: -72 } })], [13, half], [20, side], [31, over(side, { T: { twist: 430, lean: 26 }, H: { turn: -40 }, RA: { swing: 40, raise: 88 } })], [48, over(side, { T: { twist: 408, lean: 34, tilt: 4, forward: .4 }, H: { nod: -20, turn: -30 }, RA: { raise: 50, spread: 34, swing: 0, forward: .2 }, RL: { raise: -20 } })], [76, over(AFLOAT, { T: { twist: 342 }, RL: { hips: 1 }, LL: { hips: 1 } })]]);
}

// Perseguição: he goes low along the street, or straight as a post through the air --------------------------------------
{
	const slide = k => ({ T: { lean: 40 + k, twist: 40, tilt: 8, up: -1.35 - k * .02, forward: .1 }, H: { nod: -30, turn: -30 }, RA: { raise: 64, swing: 70, spread: 0, forward: .35, up: -.15 }, LA: { raise: -34 - k * 2, spread: 40, swing: 0, forward: -.2, up: -.1 }, RL: leg(26, -58, 7, { forward: -.1 }), LL: leg(14, 62, 6, { forward: .15 }) });
	clip('unb_deslize', { len: 24, loop: true, leads: {} }, [[0, slide(0)], [12, slide(3)], [24, slide(0)]]);
	const lift = { T: { lean: 12, twist: 70, tilt: -14, up: -.25, forward: 1.45 }, H: { nod: -6, turn: -50 }, RA: { raise: 72, swing: 86, spread: -4, forward: .5, up: 0 }, LA: { raise: -44, spread: 34, forward: -.3 }, RL: leg(34, -44, 7), LL: leg(16, 28, 7) };
	clip('unb_desequilibra', { hit: 5, len: 50, hold: 16, leads: { H: -2 } }, [[0, slide(3)], [5, lift], [16, over(lift, { T: { lean: 4, up: -.12, forward: 1.55, twist: 78 }, H: { nod: 2 } })], [50, READY]]);
	const spear = k => ({ T: { lean: 74 + k, twist: 26, tilt: 4, up: .1, forward: .3 }, H: { nod: -62, turn: -16 }, RA: { raise: 122, swing: 52, spread: 0, forward: .5, up: .1 }, LA: { raise: -8 - k, spread: 14, swing: 0, forward: 0 }, RL: off(6, -78 - k, 5, { up: .05 }), LL: off(2, -52 - k, 6, { up: .3 }) });
	clip('unb_lanca', { len: 24, loop: true, leads: {} }, [[0, spear(0)], [12, spear(4)], [24, spear(0)]]);
	const body = { T: { lean: 30, twist: 76, tilt: -10, up: .1, forward: 1.2 }, H: { nod: -20, turn: -50 }, RA: { raise: 88, swing: 84, spread: 0, forward: .55 }, LA: { raise: -30, spread: 44, forward: -.2 }, RL: off(26, -36, 7, { up: .2 }), LL: off(10, 34, 8, { up: .7 }) };
	clip('unb_corpo', { hit: 5, len: 48, hold: 15, leads: { H: -2 } }, [[0, spear(4)], [5, body], [15, over(body, { T: { lean: 20, twist: 88, forward: 1.3 }, LL: { raise: 42 } })], [48, AFLOAT]]);
	// one more, before the other knows where he is
	const near = mirror({ T: { lean: 16, twist: -40, tilt: 6, up: -.6, forward: .35 }, H: { nod: -10, turn: 32 }, RA: { raise: 62, swing: 34, spread: 22, forward: -.35 }, LA: CHIN.L, RL: leg(-26, -32, 8), LL: leg(-10, 30, 7) });
	const snap = mirror({ T: { lean: 18, twist: 54, up: -.58, forward: 1.1 }, H: { nod: -10, turn: -34 }, RA: { raise: 116, swing: 44, forward: .8, up: .2 }, LA: CHIN.L, RL: leg(28, -44, 8), LL: leg(12, 32, 7) });
	blow('unb_extra', 7, 34, near, snap, over(snap, { T: { twist: -68 }, H: { turn: 42 }, LA: { raise: 128, swing: 60 } }), READY);
	const air = p => over(p, { T: { up: .05 }, RL: { ground: 0, up: .2 }, LL: { ground: 0, up: .5 } });
	blow('unb_extra_ar', 7, 36, air(near), air(snap), air(over(snap, { T: { twist: -68 }, H: { turn: 42 }, LA: { raise: 128, swing: 60 } })), AFLOAT);
	// nobody there: the heels dig in, one hand on the asphalt, and it takes a while to stop
	const skid = { T: { lean: 6, twist: 58, tilt: 16, up: -1.5, forward: -.3 }, H: { nod: -2, turn: -46 }, RA: { raise: 18, spread: 24, swing: 0, forward: .1, up: -.35 }, LA: { raise: 70, spread: 58, swing: 0 }, RL: leg(44, -56, 8), LL: leg(34, 64, 6, { forward: .1 }) };
	clip('unb_derrapa', { len: 58, hit: 10, hold: 30, leads: { H: -2 } }, [[0, slide(3)], [10, skid], [30, over(skid, { T: { lean: 12, up: -1.4 }, LA: { raise: 58 } })], [58, READY]]);
}

// Devolução expressa ---------------------------------------------------------------------------------------------------------
{
	// both arms wide before they shut: the moment to hit him
	const wide = { T: { lean: 20, twist: 4, up: -.7, forward: -.1 }, H: { nod: -14 }, RA: { raise: 86, spread: 46, swing: 0, forward: .1 }, LA: { raise: 86, spread: 46, swing: 0, forward: .1 }, RL: leg(-10, -38, 9), LL: leg(6, 34, 8) };
	const shut = { T: { lean: 30, twist: 10, up: -.72, forward: .7 }, H: { nod: -20, turn: -6 }, RA: { raise: 94, swing: 12, forward: .85 }, LA: { raise: 88, swing: 16, forward: .75 }, RL: leg(-4, -46, 8), LL: leg(8, 34, 8) };
	clip('unb_agarra', { hit: 14, len: 52, hold: 24, leads: { H: -1 } }, [[0, over(READY, { RA: { spread: 24 }, LA: { spread: 22 } })], [8, wide], [14, shut], [24, over(shut, { T: { lean: 32 } })], [52, READY]]);
	const loose = p => over(p, { T: { up: 0 }, RL: { ground: 0, up: .15, raise: -52 }, LL: { ground: 0, up: .5, raise: 10 } });
	clip('unb_agarra_ar', { hit: 14, len: 52, hold: 24, leads: { H: -1 } }, [[0, over(AFLOAT, { RA: { spread: 24 }, LA: { spread: 22 } })], [8, loose(wide)], [14, loose(shut)], [24, loose(over(shut, { T: { lean: 34 } }))], [52, AFLOAT]]);
	// runs bent over him, one arm straight down on his chest, the other one working
	const run = k => ({ T: { lean: 56, twist: 20 + k * 5, tilt: 6, up: -.95 - .08 * Math.abs(k), forward: .35 }, H: { nod: -42, turn: -14 }, RA: { raise: 64, swing: 12, spread: 0, forward: .65, up: -.55 }, LA: { raise: -26 + k * 26, spread: 14, swing: 0, forward: -.1 },
		RL: k > 0 ? leg(14, -56, 8) : off(14, 46, 8, { up: .5, forward: .1 }), LL: k > 0 ? off(6, 50, 8, { up: .5, forward: .1 }) : leg(6, -56, 8) });
	clip('unb_arrasta', { len: 24, loop: true, leads: {} }, [[0, run(1)], [6, over(run(1), { LA: { raise: -26 }, RL: { raise: -8 }, LL: { raise: 2, up: .1 } })], [12, run(-1)], [18, over(run(-1), { LA: { raise: -26 }, RL: { raise: 0, up: .1 }, LL: { raise: -6 } })], [24, run(1)]]);
	// pulls him up off the street with one hand and the other fist sends him
	const yank = { T: { lean: 30, twist: 40, tilt: 8, up: -1.1, forward: .2 }, H: { nod: -18, turn: -28 }, RA: { raise: 84, swing: 24, forward: .55, up: -.1 }, LA: { raise: 14, spread: 18, swing: 10, forward: -.35, up: -.35 }, RL: leg(28, -44, 9), LL: leg(12, 44, 8) };
	const send = mirror({ T: { lean: -6, twist: 52, tilt: -6, up: -.32, forward: .8 }, H: { nod: 16, turn: -30 }, RA: { raise: 138, swing: 14, forward: .75, up: .45 }, LA: { raise: 20, spread: 40, swing: 0, forward: -.25 }, RL: leg(26, -40, 7), LL: leg(10, 26, 7) });
	clip('unb_devolve', { hit: 14, len: 66, hold: 26, leads: { T: 1, H: -2 } }, [[0, run(1)], [8, yank], [10, over(yank, { T: { twist: 46, up: -1.16 } })], [14, send], [26, over(send, { T: { lean: -14, twist: -72, up: -.2 }, H: { nod: 26, turn: 42 }, LA: { raise: 162, up: .65 } })], [66, READY]]);
	// in flight with him in both hands: leaning into the curve
	const bend = k => ({ T: { lean: 62 + k, twist: 6, tilt: -20, up: .05, forward: .3 }, H: { nod: -50, tilt: 14 }, RA: { raise: 132, swing: 12, forward: .75 }, LA: { raise: 126, swing: 14, forward: .75 }, RL: off(4, -70 - k, 6, { up: .1 }), LL: off(0, -46 - k, 7, { up: .35 }) });
	clip('unb_curva', { len: 24, loop: true, leads: {} }, [[0, bend(0)], [12, bend(4)], [24, bend(0)]]);
	const back = { T: { lean: -34, twist: -30, tilt: 6, up: .15, forward: -.25 }, H: { nod: 10, turn: 18 }, RA: { raise: 178, swing: 6, forward: -.15, up: .55 }, LA: { raise: 170, swing: 10, forward: 0, up: .5 }, RL: off(-8, -46, 6, { up: .2 }), LL: off(-2, -20, 7, { up: .3 }) };
	const hurl = { T: { lean: 62, twist: 26, up: -.2, forward: .75 }, H: { nod: -36, turn: -14 }, RA: { raise: 70, swing: 8, forward: .95, up: -.35 }, LA: { raise: 62, swing: 12, forward: .8, up: -.35 }, RL: off(8, 28, 8, { up: .6 }), LL: off(4, -30, 7, { up: .15 }) };
	clip('unb_arremessa', { hit: 16, len: 64, hold: 28, leads: { T: 1, H: -3 } }, [[0, bend(0)], [9, back], [12, over(back, { T: { lean: -40 } })], [16, hurl], [28, over(hurl, { T: { lean: 72, twist: 34 }, RA: { raise: 50 }, LA: { raise: 44 } })], [64, AFLOAT]]);
}

// Não vou parar! ---------------------------------------------------------------------------------------------------------------
{
	// roars? no: breathes in, and goes
	clip('unb_arranque', { hit: 14, len: 40, hold: 22, leads: { H: -2 } }, [[0, READY], [8, { T: { lean: 38, twist: -34, up: -1.2, forward: -.2 }, H: { nod: -26, turn: 26 }, RA: { raise: -20, spread: 26, forward: -.3 }, LA: { raise: 40, swing: 20, forward: .2 }, RL: leg(-26, -52, 8), LL: leg(-10, 50, 7) }], [14, { T: { lean: 48, twist: 30, up: -.9, forward: .6 }, H: { nod: -36, turn: -20 }, RA: { raise: 60, swing: 64, forward: .3 }, LA: { raise: -40, spread: 20, forward: -.3 }, RL: leg(16, -66, 7), LL: leg(6, 40, 7) }], [22, { T: { lean: 50, twist: 32, up: -.88, forward: .66 }, H: { nod: -38, turn: -22 }, RA: { raise: 62, swing: 66, forward: .3 }, LA: { raise: -44, spread: 20, forward: -.3 }, RL: leg(16, -68, 7), LL: leg(6, 36, 7) }], [40, READY]]);
	// once round with him at arm's length (the held one goes round with it: GrabPaths `spin`), and up he goes
	const grip = { T: { lean: 16, twist: 0, up: -.75, forward: .3 }, H: { nod: -10 }, RA: { raise: 92, swing: 8, forward: .8 }, LA: { raise: 92, swing: 8, forward: .8 }, RL: leg(0, -26, 9, { hips: 1 }), LL: leg(0, 24, 9, { hips: 1 }) };
	const lean = { T: { lean: -14, up: -.7, forward: -.15 }, H: { nod: 6 } };
	const send = { T: { lean: -18, twist: 372, up: -.3, forward: .2 }, H: { nod: 26, turn: -6 }, RA: { raise: 164, swing: 4, forward: .4, up: .6 }, LA: { raise: 158, swing: 6, forward: .4, up: .55 }, RL: leg(0, -26, 9, { hips: 1 }), LL: leg(0, 20, 9, { hips: 1 }) };
	const spin = (id, k) => clip(id, { hit: 30, len: 72, hold: 40, leads: { H: 1 } }, [[0, k(grip)], [6, k(over(grip, { T: { twist: -26 } }))], [16, k(over(over(grip, lean), { T: { twist: 150 }, RL: { raise: -14 }, LL: { raise: 14 } }))], [25, k(over(over(grip, lean), { T: { twist: 322, up: -.85 } }))], [30, k(send)], [40, k(over(send, { T: { lean: -22, twist: 384, up: -.2 } }))], [72, over(k === ground ? READY : AFLOAT, { T: { twist: 340 }, RL: { hips: 1 }, LL: { hips: 1 } })]]);
	const ground = p => p, sky = p => over(p, { RL: { ground: 0, up: .15, raise: -30 }, LL: { ground: 0, up: .5 } });
	spin('unb_rodopio', ground);
	// the same up there, but the hands come down at the end of it
	const spike = { T: { lean: 58, twist: 366, up: -.1, forward: .7 }, H: { nod: -34, turn: -4 }, RA: { raise: 66, swing: 8, forward: .95, up: -.35 }, LA: { raise: 62, swing: 8, forward: .85, up: -.35 }, RL: off(0, 26, 8, { up: .6, hips: 1 }), LL: off(0, -28, 7, { up: .15, hips: 1 }) };
	const g = over(grip, { T: { up: 0 }, RL: { ground: 0, up: .15, raise: -34 }, LL: { ground: 0, up: .5 } });
	clip('unb_rodopio_ar', { hit: 30, len: 72, hold: 41, leads: { H: 1 } }, [[0, g], [6, over(g, { T: { twist: -26 } })], [16, over(g, { T: { lean: -10, twist: 150 } })], [24, over(g, { T: { lean: -28, twist: 312, up: .1 }, H: { nod: 12 }, RA: { raise: 166, up: .5, forward: .1 }, LA: { raise: 162, up: .5, forward: .1 } })], [30, spike], [41, over(spike, { T: { lean: 68, twist: 374 }, RA: { raise: 48 }, LA: { raise: 44 } })], [72, over(AFLOAT, { T: { twist: 342 }, RL: { hips: 1 }, LL: { hips: 1 } })]]);
	// from behind: the elbow comes back round into the kidneys
	const turn = { T: { lean: 10, twist: 66, up: 0, forward: .1 }, H: { nod: -6, turn: -50 }, RA: { raise: 88, swing: 70, forward: .3 }, LA: { raise: 104, swing: 50, forward: .1 }, RL: off(20, -20, 7, { up: .3 }), LL: off(8, 24, 7, { up: .6 }) };
	const chop = { T: { lean: 34, twist: -48, tilt: 10, up: -.1, forward: 1 }, H: { nod: -24, turn: 34 }, RA: { raise: 92, swing: -26, spread: 0, forward: .6, right: .1 }, LA: { raise: 108, swing: 30, forward: .7 }, RL: off(-22, -46, 6, { up: .1 }), LL: off(-8, 18, 7, { up: .5 }) };
	blow('unb_costas', 9, 40, turn, chop, over(chop, { T: { twist: -62, lean: 40 }, H: { turn: 42 } }), AFLOAT);
	// straight up with somebody by the collar
	const climb = k => ({ T: { lean: 8 + k, twist: 14, up: .1, forward: .1 }, H: { nod: 20, turn: -8 }, RA: { raise: 150, swing: 8, forward: .5, up: .5 }, LA: { raise: -16 - k, spread: 16, swing: 0 }, RL: off(6, -14 - k, 5, { up: 0 }), LL: off(2, 26 - k, 6, { up: .55 }) });
	clip('unb_subida', { len: 24, loop: true, leads: {} }, [[0, climb(0)], [12, climb(4)], [24, climb(0)]]);
	// head first after him, fist after fist
	const dive = { T: { lean: 104, twist: 46, up: 0, forward: .4 }, H: { nod: -66, turn: -28 }, RA: { raise: 122, swing: 6, forward: .95 }, LA: { raise: 100, swing: 34, spread: 14, forward: -.35 }, RL: off(10, -104, 6, { up: .1 }), LL: off(4, -78, 7, { up: .3 }) };
	clip('unb_mergulho', { len: 20, loop: true, leads: {} }, [[0, dive], [3, over(dive, { T: { twist: 52 } })], [10, mirror(dive)], [13, over(mirror(dive), { T: { twist: -52 } })], [20, dive]]);
	// from above, with everything he has: comes in over the shoulder, ends with the arm in the road
	const above = { T: { lean: -30, twist: -44, tilt: 8, up: .3, forward: -.2 }, H: { nod: -14, turn: 30 }, RA: { raise: 172, swing: 0, spread: 12, forward: -.4, up: .5 }, LA: { raise: 104, swing: 6, forward: .5 }, RL: off(-14, -58, 6, { up: .2 }), LL: off(-4, 30, 7, { up: .7 }) };
	const fall = { T: { lean: 62, twist: 40, up: -.3, forward: .75 }, H: { nod: -36, turn: -24 }, RA: { raise: 78, swing: 8, forward: .95, up: -.4 }, LA: { raise: -40, spread: 30, forward: -.3 }, RL: off(16, -50, 7, { up: .15 }), LL: off(6, 34, 8, { up: .75 }) };
	const road = { T: { lean: 66, twist: 40, tilt: -4, up: -1.7, forward: .65 }, H: { nod: -30, turn: -26 }, RA: { raise: 54, swing: 6, forward: .6, up: -.75 }, LA: { raise: -58, spread: 38, forward: -.2 }, RL: leg(24, -66, 10), LL: leg(10, 66, 9) };
	clip('unb_final', { hit: 20, len: 116, hold: 58, leads: { T: 1, H: -3 } }, [[0, AFLOAT], [11, above], [15, over(above, { T: { lean: -36, up: .36 } })], [20, fall], [26, road], [58, over(road, { T: { lean: 62, up: -1.62 }, H: { nod: -40 } })], [84, { T: { lean: 34, twist: 16, up: -1, forward: .3 }, H: { nod: -24, turn: -12 }, RA: { raise: 26, swing: 10, spread: 10 }, LA: { raise: 34, swing: 24, spread: 6 }, RL: leg(4, -46, 9), LL: leg(4, 42, 8) }], [116, READY]]);
}

// Won: drops the shoulders, wipes the face with the forearm, still looking for somebody else.
{
	const tired = { T: { lean: 18, twist: -8, up: -.35 }, H: { nod: -16, turn: 4 }, RA: { raise: 14, swing: 10, spread: 12 }, LA: { raise: 12, swing: 10, spread: 12 }, RL: leg(-8, -14, 9), LL: leg(4, 12, 8) };
	const wipe = { T: { lean: 6, twist: 14, up: -.24 }, H: { nod: -10, turn: 6, tilt: -6 }, RA: { raise: 138, swing: 74, spread: 0, forward: .2, up: .2 }, LA: { raise: 8, swing: 8, spread: 11 }, RL: leg(2, -11, 9), LL: leg(8, 11, 8) };
	const up = { T: { lean: -6, twist: -4, up: -.08 }, H: { nod: 4, turn: 6 }, RA: { raise: 16, swing: 6, spread: 18 }, LA: { raise: 14, swing: 6, spread: 18 }, RL: leg(-4, -7, 10), LL: leg(6, 7, 9) };
	clip('unb_vitoria', { len: 168, hold: 132, leads: { H: -4 } }, [[0, READY], [22, tired], [40, over(tired, { T: { lean: 22, up: -.4 } })], [62, wipe], [82, over(wipe, { H: { turn: -16 }, RA: { swing: 40, raise: 128 } })], [112, up], [132, over(up, { T: { lean: -8 }, H: { turn: -4 } })], [168, over(up, { T: { lean: -5 }, H: { turn: -8 } })]]);
}

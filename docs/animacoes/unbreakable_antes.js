// How he stood and hit until 28/12, for the button "Antes" of his page. Not in the game any more.
import { leg, off, over, mirror, CHIN, clip as put, blow as hitting } from './briga_clips.js';
export const BEFORE = {};
const clip = (id, o, keys) => put(id, o, keys, BEFORE);
const blow = (id, hit, len, load, strike, past, home, leads) => hitting(id, hit, len, load, strike, past, home, leads, BEFORE);
const READY = {
	T: { lean: 16, twist: -20, up: -.42, forward: .1 }, H: { nod: -8, turn: 14 },
	RA: { raise: 62, swing: 22, spread: 14, forward: .1, up: -.15 }, LA: { raise: 78, swing: 26, spread: 8, forward: .25, up: -.1 }, RL: leg(-22, -24, 7), LL: leg(-8, 20, 6),
};
// Standing: restless, the shoulders go before the feet do.
clip('unb_parado', { len: 104, loop: true, leads: {} }, [
	[0, { T: { lean: 7, twist: -10, up: -.16 }, H: { nod: -3, turn: 8 }, RA: { raise: 14, swing: 10, spread: 9, up: -.02 }, LA: { raise: 20, swing: 12, spread: 8, forward: .08 }, RL: leg(-10, -9, 7), LL: leg(-2, 9, 6) }],
	[30, { T: { lean: 9, twist: -4, up: -.23 }, H: { nod: -4, turn: 3 }, RA: { raise: 18, swing: 11, spread: 11, up: .03 }, LA: { raise: 16, swing: 10, spread: 10, forward: .05 }, RL: leg(-8, -11, 7), LL: leg(0, 11, 6) }],
	[60, { T: { lean: 6, twist: 2, up: -.15 }, H: { nod: -3, turn: -5 }, RA: { raise: 22, swing: 12, spread: 9, up: -.01 }, LA: { raise: 14, swing: 10, spread: 9, forward: .03 }, RL: leg(-6, -9, 7), LL: leg(2, 9, 6) }],
	[104, {}]]);
BEFORE.unb_parado.keys.at(-1).p = BEFORE.unb_parado.keys[0].p;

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

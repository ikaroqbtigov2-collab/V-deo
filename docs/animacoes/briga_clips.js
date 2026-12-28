// The blows of the fight on the ground and in the air, in the very format of the game's clips (named angles in degrees,
// limb slides in studs, 60 frames a second). raise 90 = straight ahead; twist + = right shoulder in front; hips 1 = the
// legs turn with the chest (the spins). Slow into the load, fast into the blow, a long way out. Nothing springs back.
export const leg = (twist, raise, spread, more) => ({ twist, raise, spread, root: 1, ground: 1, ...more });
export const off = (twist, raise, spread, more) => ({ twist, raise, spread, root: 1, ...more }); // off the floor
export const GUARD = {
	T: { lean: 10, twist: -25, up: -.35 }, H: { nod: -2, turn: 12 },
	RA: { raise: 150, swing: 62, forward: .15, right: -.1 }, LA: { raise: 138, swing: 32, forward: .2 }, RL: leg(-25, -16, 6), LL: leg(-10, 14, 4),
};
export const HOVER = { // the guard with nothing under the feet
	T: { lean: 12, twist: -25 }, H: { nod: -6, turn: 14 }, RA: { raise: 146, swing: 60, forward: .15, right: -.1 }, LA: { raise: 132, swing: 30, forward: .25 },
	RL: off(-20, -28, 6, { up: .1 }), LL: off(-8, 22, 6, { up: .45 }),
};
export const CHIN = { R: { raise: 152, swing: 64, forward: .1, right: -.12 }, L: { raise: 148, swing: 62, forward: .1, right: .12 } };
export const over = (p, more) => { const out = { ...p }; for (const k in more) out[k] = { ...p[k], ...more[k] }; return out; };
// the same blow with the other side of the body
export const mirror = p => {
	const flip = (e, list) => { const o = { ...e }; for (const n of list) if (o[n]) o[n] = -o[n]; return o; }, side = e => flip(e, ['right']);
	return { T: flip(p.T, ['twist', 'tilt', 'right']), H: flip(p.H, ['turn', 'tilt', 'right']), RA: side(p.LA), LA: side(p.RA), RL: side(p.LL), LL: side(p.RL) };
};
export const CLIPS = {};
export const clip = (id, o, keys, into = CLIPS) => { into[id] = { len: o.len, hit: o.hit ?? null, hold: o.hold ?? null, loop: !!o.loop, leads: o.leads ?? { T: 1, H: -2 }, keys: keys.map(([f, p]) => ({ f, p })) }; };
// load, a little more load, the blow, the way it goes on, home
export const blow = (id, hit, len, load, strike, past, home = GUARD, leads, into = CLIPS) => clip(id, { hit, len, hold: hit + Math.round(hit * .7), leads }, [
	[0, load], [Math.round(hit * .45), over(load, { T: { twist: (load.T.twist ?? 0) * 1.1, forward: (load.T.forward ?? 0) - .06 } })], [hit, strike], [hit + Math.round(hit * .7), past], [len, home]], into);

// Calvo: a boxer. Two straight ones and the round kick are already his; this one goes under the arms -----------------------
blow('calvo_corpo', 8, 36, mirror({
	T: { lean: 24, twist: -46, tilt: 12, up: -.95, forward: .05 }, H: { nod: -16, turn: 32 }, RA: { raise: 58, swing: 10, spread: 34, forward: -.4, up: -.15 }, LA: CHIN.L, RL: leg(-30, -34, 9), LL: leg(-12, 34, 7) }),
mirror({ T: { lean: 22, twist: 52, tilt: 6, up: -.8, forward: .72 }, H: { nod: -14, turn: -32 }, RA: { raise: 82, swing: 44, spread: 10, forward: .72, up: -.12 }, LA: CHIN.L, RL: leg(28, -40, 9), LL: leg(12, 32, 7) }),
mirror({ T: { lean: 16, twist: 68, tilt: 2, up: -.62, forward: .78 }, H: { nod: -10, turn: -42 }, RA: { raise: 104, swing: 62, spread: 6, forward: .72, up: 0 }, LA: CHIN.L, RL: leg(34, -38, 9), LL: leg(14, 28, 7) }));
// takes hold, lifts him over the head and puts him through the street
{
	const hold = { T: { lean: 12, up: -.45, forward: .3 }, H: { nod: -8 }, RA: { raise: 96, spread: -4, swing: 6, forward: .55 }, LA: { raise: 88, spread: -4, swing: 6, forward: .55 }, RL: leg(-14, -26, 9), LL: leg(6, 24, 8) };
	const sink = over(hold, { T: { lean: 28, up: -1.05, forward: .1 }, H: { nod: -20 }, RA: { raise: 70 }, LA: { raise: 62 }, RL: { raise: -40 }, LL: { raise: 38 } });
	const high = { T: { lean: -14, up: .02, forward: -.05 }, H: { nod: 16 }, RA: { raise: 172, spread: 12, swing: 0, up: .5 }, LA: { raise: 166, spread: 12, swing: 0, up: .5 }, RL: leg(-14, -18, 10), LL: leg(8, 18, 10) };
	const slam = { T: { lean: 60, up: -1.45, forward: .6 }, H: { nod: -32 }, RA: { raise: 48, spread: 6, swing: 6, forward: .7, up: -.7 }, LA: { raise: 48, spread: 6, swing: 6, forward: .7, up: -.7 }, RL: leg(-14, -60, 12), LL: leg(10, 48, 12) };
	clip('calvo_cravar', { len: 122, hit: 56, hold: 82, leads: { H: -2 } }, [[0, hold], [10, hold], [18, sink], [34, high], [46, over(high, { T: { lean: -20, up: .06, forward: -.16 }, H: { nod: 20 } })], [56, slam], [82, over(slam, { T: { lean: 56, up: -1.38 }, H: { nod: -42 } })], [122, GUARD]]);
}

// Prisioneiro: the whole arm like a beam, the whole weight behind it ---------------------------------------------------
{
	const wide = { T: { lean: 2, twist: -60, tilt: 6, up: -.62, forward: -.3 }, H: { nod: -2, turn: 48 }, RA: { raise: 92, swing: -34, spread: 0, forward: -.25, right: .25 }, LA: { raise: 104, swing: 20, forward: .3 }, RL: leg(-36, -24, 11), LL: leg(-18, 30, 9) };
	const meet = { T: { lean: 22, twist: 42, tilt: -4, up: -.76, forward: .7 }, H: { nod: -14, turn: -26 }, RA: { raise: 94, swing: 16, forward: .75 }, LA: { raise: -10, spread: 34, swing: 12, forward: -.3 }, RL: leg(24, -40, 10), LL: leg(10, 34, 9) };
	const past = over(meet, { T: { lean: 24, twist: 78, forward: .78 }, H: { turn: -48 }, RA: { raise: 90, swing: 58, forward: .7 } });
	blow('pris_braco', 11, 48, wide, meet, past);
	// the same arm comes back: the back of the fist
	const coiled = over(past, { T: { lean: 18, twist: 74, up: -.86, forward: .5 }, H: { turn: -46 }, RA: { raise: 96, swing: 88, forward: .5, up: .05 } });
	const back = { T: { lean: 8, twist: -12, tilt: 4, up: -.66, forward: .7 }, H: { nod: -4, turn: 6 }, RA: { raise: 98, swing: 2, spread: 4, forward: .85, up: .1 }, LA: { raise: 96, swing: 50, forward: .1 }, RL: leg(-10, -36, 10), LL: leg(-6, 34, 9) };
	const open = over(back, { T: { twist: -58, lean: 2, forward: .5 }, H: { turn: 42 }, RA: { raise: 96, swing: -44, forward: .5, right: .2 }, RL: { twist: -32 }, LL: { twist: -16 } });
	blow('pris_costas', 11, 50, coiled, back, open);
	// both hands on the shoulders, then the head
	const pull = { T: { lean: -20, twist: 0, up: -.4, forward: -.1 }, H: { nod: 12, turn: 0 }, RA: { raise: 104, spread: 6, swing: 0, forward: .8 }, LA: { raise: 104, spread: 6, swing: 0, forward: .8 }, RL: leg(-12, -28, 10), LL: leg(8, 28, 10) };
	const butt = { T: { lean: 40, twist: 0, up: -.62, forward: 1.15 }, H: { nod: -10, turn: 0 }, RA: { raise: 74, spread: 16, swing: 0, forward: .3 }, LA: { raise: 74, spread: 16, swing: 0, forward: .3 }, RL: leg(-12, -46, 10), LL: leg(8, 32, 10) };
	blow('pris_cabeca', 11, 50, pull, butt, over(butt, { T: { lean: 48, forward: 1.2 }, H: { nod: -4 }, RA: { raise: 58, spread: 22 }, LA: { raise: 58, spread: 22 } }));
	// two fists over the head, into the ground with him
	const high = { T: { lean: -24, up: -.02, forward: -.28 }, H: { nod: 2 }, RA: { raise: 180, spread: -10, swing: 16, forward: -.3, up: .55 }, LA: { raise: 180, spread: -10, swing: 16, forward: -.3, up: .55 }, RL: leg(-14, -18, 12), LL: leg(10, 18, 12) };
	const down = { T: { lean: 46, up: -1.1, forward: .85 }, H: { nod: -24 }, RA: { raise: 64, spread: -8, swing: 14, forward: .85, up: -.4 }, LA: { raise: 64, spread: -8, swing: 14, forward: .85, up: -.4 }, RL: leg(-14, -54, 12), LL: leg(10, 44, 12) };
	const floor = over(down, { T: { lean: 60, up: -1.5, forward: .8 }, H: { nod: -34 }, RA: { raise: 34, up: -.9, forward: .6 }, LA: { raise: 34, up: -.9, forward: .6 }, RL: { raise: -62 }, LL: { raise: 50 } });
	clip('pris_martelo', { len: 92, hit: 22, hold: 42, leads: { T: 1, H: -3 } }, [[0, GUARD], [11, high], [17, over(high, { T: { lean: -30, up: .02, forward: -.36 } })], [22, down], [27, floor], [44, over(floor, { T: { lean: 57, up: -1.44 }, H: { nod: -42 } })], [92, GUARD]]);
	// the charge: one shoulder ahead, that arm shut across the chest, four heavy steps a second
	const ram = (k, more) => ({ T: { lean: 38, twist: 44 + k * 5, tilt: -6, up: -.72 - .1 * Math.abs(k), forward: .5 }, H: { nod: -26, turn: -34 }, RA: { raise: 84, swing: 74, spread: 0, forward: .5, up: -.1 }, LA: { raise: -30 - k * 14, spread: 22, swing: 6, forward: -.25 },
		RL: k > 0 ? leg(20, -48, 8) : off(20, 38, 8, { up: .55, forward: .15 }), LL: k > 0 ? off(8, 44, 8, { up: .5, forward: .15 }) : leg(8, -48, 8), ...more });
	clip('pris_carga', { len: 30, loop: true, leads: { H: 0 } }, [[0, ram(1)], [8, over(ram(1), { RL: { raise: -10 }, LL: { raise: 6, up: .1 } })], [15, ram(-1)], [23, over(ram(-1), { RL: { raise: 0, up: .1 }, LL: { raise: -8 } })], [30, ram(1)]]);
	const hitWall = { T: { lean: 30, twist: 58, tilt: -8, up: -.85, forward: 1 }, H: { nod: -18, turn: -44 }, RA: { raise: 92, swing: 78, forward: .75 }, LA: { raise: -34, spread: 34, swing: 0, forward: -.3 }, RL: leg(30, -52, 9), LL: leg(12, 40, 9) };
	clip('pris_parede', { len: 86, hit: 4, hold: 34, leads: { H: -2 } }, [[0, ram(1)], [4, hitWall], [34, over(hitWall, { T: { lean: 34, up: -.95, forward: 1.06 } })], [86, GUARD]]);
}

// Mascarado: the legs. The hands only keep the balance -----------------------------------------------------------------
{
	const low = { T: { lean: 2, twist: -44, up: -.5, forward: -.05 }, H: { nod: -2, turn: 34 }, RA: { raise: 120, swing: 46 }, LA: { raise: 128, swing: 38, forward: .25 }, RL: off(-30, -30, 14, { up: .25 }), LL: leg(-20, 10, 6) };
	const cut = { T: { lean: -10, twist: 34, tilt: 8, up: -.55, forward: .35 }, H: { nod: -10, turn: -26 }, RA: { raise: -10, spread: 46, swing: 0, forward: -.2 }, LA: { raise: 124, swing: 56, forward: .15 }, RL: off(34, 52, 6, { swing: 10, forward: .6, up: -.05 }), LL: leg(20, -10, 8) };
	blow('masc_baixo', 7, 32, low, cut, over(cut, { T: { twist: 54 }, H: { turn: -40 }, RL: { swing: 40, raise: 50 } }), GUARD, { T: 1, LA: -2, H: -2 });
	// the sole into the belly, off the front leg
	const knee = { T: { lean: -4, twist: -14, up: -.2, forward: .05 }, H: { nod: 2, turn: 10 }, RA: CHIN.R, LA: { raise: 110, swing: 40, forward: .2 }, RL: leg(-20, -12, 7), LL: off(-6, 74, 4, { up: .85, forward: .1 }) };
	const push = { T: { lean: -26, twist: -34, up: -.18, forward: .5 }, H: { nod: 18, turn: 24 }, RA: { raise: 120, swing: 60, forward: .1 }, LA: { raise: -20, spread: 36, swing: 0, forward: -.2 }, RL: leg(-24, -20, 7), LL: off(-20, 96, 2, { forward: 1, up: .35 }) };
	blow('masc_sola', 7, 32, knee, push, over(push, { T: { lean: -28, forward: .6 }, LL: { raise: 94, forward: 1.12 } }), GUARD, { T: 1, H: -2 });
	// all the way round, and the heel comes out from behind
	const turned = twist => ({ T: { lean: 16, twist, up: -.4, forward: .2 }, H: { nod: -8, turn: -52 }, RA: { raise: 116, swing: 66, forward: .1 }, LA: { raise: 116, swing: 66, forward: .1 }, RL: off(0, 40, 6, { up: .7, hips: 1 }), LL: leg(0, -6, 6, { hips: 1 }) });
	const heel = { T: { lean: 34, twist: -186, up: -.36, forward: .75 }, H: { nod: -6, turn: -74 }, RA: { raise: 104, swing: 60, forward: .1 }, LA: { raise: 96, swing: 50, forward: .1 }, RL: off(0, -92, 4, { forward: -.75, up: .3, hips: 1 }), LL: leg(0, 16, 6, { hips: 1 }) };
	clip('masc_giro', { len: 44, hit: 10, hold: 16, leads: { H: 2 } }, [[0, over(GUARD, { T: { twist: -40, up: -.45 }, RL: { hips: 1 }, LL: { hips: 1 } })], [5, turned(-118)], [10, heel], [16, over(heel, { T: { twist: -204, forward: .8 }, RL: { raise: -90, forward: -.85 } })], [27, over(turned(-320), { H: { turn: 20 }, RL: { raise: 10, up: .25 } })], [44, over(GUARD, { T: { twist: -385 } })]]);
	// the heel goes up past the head and comes down on him
	const rise = { T: { lean: -16, twist: 10, up: .05, forward: .1 }, H: { nod: 14, turn: -8 }, RA: { raise: -30, spread: 30, swing: 0 }, LA: { raise: 60, spread: 44, swing: 0 }, RL: off(6, 158, 2, { up: .75, forward: .25 }), LL: leg(4, -14, 6) };
	const axe = { T: { lean: 14, twist: 26, up: -.3, forward: .75 }, H: { nod: -14, turn: -18 }, RA: { raise: -36, spread: 36, swing: 0, forward: -.2 }, LA: { raise: 88, spread: 40, swing: 0 }, RL: off(12, 98, 2, { up: .3, forward: .95 }), LL: leg(10, -28, 7) };
	const floor = { T: { lean: 40, twist: 34, up: -1, forward: .8 }, H: { nod: -30, turn: -24 }, RA: { raise: -40, spread: 40, swing: 0, forward: -.2 }, LA: { raise: 60, spread: 50, swing: 0 }, RL: leg(14, 52, 5), LL: leg(10, -54, 8) };
	clip('masc_machado', { len: 66, hit: 16, hold: 34, leads: { T: 1, H: -2 } }, [[0, low], [10, rise], [12, over(rise, { T: { lean: -20 }, RL: { raise: 166 } })], [16, axe], [20, floor], [34, over(floor, { T: { lean: 37, up: -.94 }, H: { nod: -36 } })], [66, GUARD]]);
	// under everything: on one hand and one hip, a leg like a scythe
	const slide = { T: { lean: -42, twist: 28, tilt: 12, up: -1.75, forward: -.1 }, H: { nod: 26, turn: -14 }, RA: { raise: 40, spread: 60, swing: 0 }, LA: { raise: -50, spread: 34, swing: 0, up: -.1 }, RL: off(20, 84, 4, { forward: .75, up: .15 }), LL: off(4, 62, 14, { up: .85, forward: -.1 }) };
	const reap = over(slide, { T: { twist: 62, lean: -36 }, H: { turn: -40 }, RL: { swing: 40, forward: .8 } });
	clip('masc_rasteira', { len: 84, hit: 20, hold: 28, leads: { H: -2 } }, [[0, GUARD], [6, { T: { lean: 34, twist: -10, up: -1, forward: .4 }, H: { nod: -24, turn: 6 }, RA: { raise: -40, spread: 16, forward: -.2 }, LA: { raise: 40, spread: 16 }, RL: leg(-10, -48, 7), LL: leg(4, 40, 7) }], [14, slide], [20, over(slide, { T: { twist: 38 } })], [28, reap], [46, { T: { lean: 34, twist: 20, up: -1.3, forward: .1 }, H: { nod: -24, turn: -16 }, RA: { raise: 40, spread: 30 }, LA: { raise: 30, spread: 20, up: -.4 }, RL: leg(10, 46, 9), LL: leg(4, -50, 9) }], [84, GUARD]]);
}

// Invasor: chest to chest, elbows and knees, no wasted movement ---------------------------------------------------------
{
	const cock = { T: { lean: 10, twist: -36, up: -.5, forward: .1 }, H: { nod: -4, turn: 28 }, RA: { raise: 96, swing: 50, spread: 30, forward: -.3, right: .15 }, LA: { raise: 116, swing: 40, forward: .4 }, RL: leg(-28, -26, 7), LL: leg(-10, 26, 6) };
	const elbow = { T: { lean: 18, twist: 56, up: -.56, forward: 1.15 }, H: { nod: -10, turn: -36 }, RA: { raise: 92, swing: 92, forward: .7, right: -.1, up: .05 }, LA: { raise: 84, swing: 30, forward: .1 }, RL: leg(30, -42, 7), LL: leg(12, 34, 6) };
	blow('inv_cotovelo', 8, 32, cock, elbow, over(elbow, { T: { twist: 74, forward: 1.2 }, H: { turn: -48 } }));
	// holds the back of the head and the knee goes up
	const hold = { T: { lean: 22, twist: -8, up: -.5, forward: .7 }, H: { nod: -14, turn: 6 }, RA: { raise: 122, spread: -4, swing: 10, forward: .7 }, LA: { raise: 122, spread: -4, swing: 10, forward: .7 }, RL: leg(-10, -44, 6), LL: leg(4, 28, 6) };
	const knee = { T: { lean: -4, twist: 20, up: -.05, forward: .95 }, H: { nod: -6, turn: -14 }, RA: { raise: 74, spread: 0, swing: 12, forward: .5 }, LA: { raise: 74, spread: 0, swing: 12, forward: .5 }, RL: off(10, 66, 2, { up: .85, forward: .75 }), LL: leg(8, -26, 6) };
	blow('inv_joelho', 8, 32, hold, knee, over(knee, { T: { lean: -8, forward: 1 }, RL: { raise: 72, up: .95 } }));
	blow('inv_cotovelo_alto', 8, 34, mirror(over(cock, { T: { up: -.9, lean: 20 }, RA: { raise: 60, swing: 40, spread: 16 } })), mirror(over(elbow, { T: { lean: 0, twist: 50, up: -.3 }, H: { nod: 4 }, RA: { raise: 142, swing: 60, forward: .55, up: .35 } })), mirror(over(elbow, { T: { lean: -8, twist: 62, up: -.22 }, H: { nod: 10 }, RA: { raise: 160, swing: 56, forward: .45, up: .5 } })));
	// sinks, and both palms push the air out of him
	const draw = { T: { lean: 14, twist: -12, up: -1, forward: -.2 }, H: { nod: -10, turn: 8 }, RA: { raise: 66, swing: 14, spread: 14, forward: -.6 }, LA: { raise: 66, swing: 14, spread: 14, forward: -.6 }, RL: leg(-18, -38, 10), LL: leg(-2, 36, 9) };
	const palm = { T: { lean: 26, twist: 0, up: -.85, forward: 1.15 }, H: { nod: -16 }, RA: { raise: 100, swing: 4, spread: 2, forward: .95 }, LA: { raise: 100, swing: 4, spread: 2, forward: .95 }, RL: leg(-8, -52, 9), LL: leg(6, 38, 8) };
	clip('inv_palmas', { len: 62, hit: 15, hold: 30, leads: { H: -2 } }, [[0, GUARD], [8, draw], [11, over(draw, { T: { forward: -.28, lean: 16 } })], [15, palm], [30, over(palm, { T: { lean: 28, forward: 1.22 }, RA: { forward: 1.02 }, LA: { forward: 1.02 } })], [62, GUARD]]);
	// takes the arm, turns his back and throws him over the shoulder (the body turns with the root)
	const take = { T: { lean: 16, twist: 6, up: -.6, forward: .5 }, H: { nod: -10 }, RA: { raise: 98, swing: 6, forward: .8 }, LA: { raise: 92, swing: 20, forward: .7 }, RL: leg(-6, -36, 7), LL: leg(8, 28, 7) };
	const load = { T: { lean: 30, twist: -10, up: -1.15, forward: -.1 }, H: { nod: -10, turn: -10 }, RA: { raise: 176, swing: 16, spread: 0, up: .25 }, LA: { raise: 150, swing: 34, up: .15 }, RL: leg(-8, -30, 9), LL: leg(4, 34, 9) };
	const cast = { T: { lean: 76, twist: 10, up: -.95, forward: .5 }, H: { nod: -30, turn: -4 }, RA: { raise: 92, swing: 12, forward: .7, up: -.1 }, LA: { raise: 84, swing: 18, forward: .6, up: -.1 }, RL: leg(-4, -30, 10), LL: leg(8, 22, 10) };
	clip('inv_captura', { len: 104, hit: 34, hold: 56, leads: { H: -2 } }, [[0, take], [6, take], [18, load], [26, over(load, { T: { lean: 52, up: -.9, forward: .2 }, RA: { raise: 140, forward: .3 }, LA: { raise: 124, forward: .3 } })], [34, cast], [56, over(cast, { T: { lean: 72, up: -.98 }, H: { nod: -38 } })], [104, GUARD]]);
}

// In the air: nothing to push against, so the whole body goes with the blow -----------------------------------------------
{
	const back = { T: { lean: 16, twist: -58, tilt: 8, forward: -.2 }, H: { nod: -8, turn: 46 }, RA: { raise: 88, swing: 26, spread: 28, forward: -.6 }, LA: { raise: 112, swing: 20, forward: .4 }, RL: off(-30, 34, 8, { up: .6 }), LL: off(-16, -36, 6, { up: .05 }) };
	const drive = { T: { lean: 48, twist: 64, tilt: -8, forward: .8 }, H: { nod: -34, turn: -40 }, RA: { raise: 112, swing: 4, forward: 1 }, LA: { raise: -34, spread: 24, forward: -.3 }, RL: off(24, -58, 5, { up: .05 }), LL: off(12, -24, 7, { up: .25 }) };
	blow('ar_ombro', 9, 40, back, drive, over(drive, { T: { lean: 52, twist: 74 }, RL: { raise: -64 } }), HOVER);
	const grip = { T: { lean: 30, twist: 14, up: -.1, forward: .55 }, H: { nod: -20, turn: -8 }, RA: { raise: 120, swing: 8, forward: .75 }, LA: { raise: 120, swing: 8, forward: .75 }, RL: off(6, 14, 6, { up: .2 }), LL: off(4, -52, 6, { up: .05 }) };
	const knee = { T: { lean: -8, twist: -22, up: .25, forward: .7 }, H: { nod: -4, turn: 16 }, RA: { raise: 58, spread: 4, swing: 14, forward: .3 }, LA: { raise: 58, spread: 4, swing: 14, forward: .3 }, RL: off(-14, -48, 6, { up: .02 }), LL: off(-8, 78, 2, { up: .85, forward: .85 }) };
	blow('ar_joelho', 8, 38, grip, knee, over(knee, { T: { lean: -14, up: .4 }, LL: { raise: 84, up: .95 } }), HOVER);
	const coil = { T: { lean: 6, twist: -74, tilt: 10, forward: -.1 }, H: { nod: -2, turn: 58 }, RA: { raise: 112, swing: 60 }, LA: { raise: 112, swing: 54, forward: .2 }, RL: off(-10, 30, 16, { up: .6, hips: 1 }), LL: off(-6, 14, 5, { up: .3, hips: 1 }) };
	const round = { T: { lean: -14, twist: 52, tilt: -34, forward: .3 }, H: { nod: 4, turn: -40, tilt: 18 }, RA: { raise: -30, spread: 40, forward: -.2 }, LA: { raise: 104, swing: 50 }, RL: off(0, 96, 4, { swing: 32, forward: .7, up: .1, hips: 1 }), LL: off(0, -26, 6, { up: .15, hips: 1 }) };
	clip('ar_chute', { len: 54, hit: 11, hold: 17, leads: { T: 1, LA: -2, H: 1 } }, [[0, coil], [5, over(coil, { T: { twist: -84 } })], [11, round], [17, over(round, { T: { twist: 112, tilt: -26 }, H: { turn: -50 } })], [32, over(coil, { T: { twist: 262, tilt: 0, lean: 14 }, H: { turn: 40 }, RL: { raise: -8, spread: 8 } })], [54, over(HOVER, { T: { twist: 335 }, RL: { hips: 1 }, LL: { hips: 1 } })]]);
	CLIPS.ar_ombro_esq = { ...CLIPS.ar_ombro, keys: CLIPS.ar_ombro.keys.map(k => ({ f: k.f, p: mirror(k.p) })) };
	// up: folded small, then all of him in one line behind the fist
	const small = { T: { lean: 44, twist: -40, tilt: 8, up: -.5, forward: .1 }, H: { nod: -30, turn: 30 }, RA: { raise: 30, swing: 14, spread: 6, forward: -.3, up: -.2 }, LA: { raise: 120, swing: 44, forward: .2 }, RL: off(-20, 48, 8, { up: .85 }), LL: off(-6, 62, 8, { up: .9 }) };
	const long = { T: { lean: -14, twist: 54, up: .45, forward: .5 }, H: { nod: 26, turn: -30 }, RA: { raise: 166, swing: 10, forward: .35, up: .7 }, LA: { raise: -26, spread: 14, forward: -.2 }, RL: off(20, -16, 4, { up: -.1 }), LL: off(8, 40, 6, { up: .6 }) };
	clip('ar_cima', { len: 60, hit: 16, hold: 28, leads: { T: 1, H: -2 } }, [[0, HOVER], [8, small], [11, over(small, { T: { lean: 48, up: -.6 } })], [16, long], [28, over(long, { T: { lean: -20, twist: 62, up: .55 }, H: { nod: 32 } })], [60, HOVER]]);
	// forward: knees to the chest and both soles
	const tuck = { T: { lean: 24, twist: 0, up: -.1, forward: -.3 }, H: { nod: -14 }, RA: { raise: 60, swing: 30, spread: 10 }, LA: { raise: 60, swing: 30, spread: 10 }, RL: off(0, 76, 3, { up: 1.05, forward: -.1 }), LL: off(0, 76, 3, { up: 1.05, forward: -.1 }) };
	const soles = { T: { lean: -66, twist: 0, up: -.1, forward: .1 }, H: { nod: 50 }, RA: { raise: 24, spread: 50, forward: -.1 }, LA: { raise: 24, spread: 50, forward: -.1 }, RL: off(0, 92, 2, { up: .7, forward: .45 }), LL: off(0, 92, 2, { up: .7, forward: .45 }) };
	clip('ar_frente', { len: 66, hit: 17, hold: 30, leads: { H: -2 } }, [[0, HOVER], [9, tuck], [12, over(tuck, { T: { lean: 30, forward: -.36 } })], [17, soles], [30, over(soles, { T: { lean: -58 }, RL: { raise: 80 }, LL: { raise: 74 } })], [66, HOVER]]);
	// down: both fists together
	const above = { T: { lean: -28, up: .1, forward: -.2 }, H: { nod: -4 }, RA: { raise: 180, spread: -14, swing: 14, forward: -.25, up: .5 }, LA: { raise: 180, spread: -14, swing: 14, forward: -.25, up: .5 }, RL: off(0, -50, 6, { up: .2 }), LL: off(0, -30, 7, { up: .2 }) };
	const down = { T: { lean: 48, up: -.2, forward: .6 }, H: { nod: -26 }, RA: { raise: 62, spread: -14, swing: 14, forward: .75, up: -.35 }, LA: { raise: 62, spread: -14, swing: 14, forward: .75, up: -.35 }, RL: off(0, 20, 7, { up: .4 }), LL: off(0, -24, 7, { up: .1 }) };
	clip('ar_baixo', { len: 62, hit: 17, hold: 29, leads: { T: 1, H: -3 } }, [[0, HOVER], [9, above], [12, over(above, { T: { lean: -33, forward: -.26 } })], [17, down], [29, over(down, { T: { lean: 56, up: -.26 } })], [62, HOVER]]);
	// fist against fist, one after the other as fast as they go
	const jab = { T: { lean: 30, twist: 50, forward: .45 }, H: { nod: -22, turn: -30 }, RA: { raise: 104, swing: 8, forward: .95 }, LA: { raise: 96, swing: 34, spread: 14, forward: -.35 }, RL: off(14, -44, 6, { up: .1 }), LL: off(6, 14, 7, { up: .4 }) };
	clip('ar_troca', { len: 20, loop: true, leads: {} }, [[0, jab], [3, over(jab, { T: { twist: 56 } })], [10, mirror(jab)], [13, over(mirror(jab), { T: { twist: -56 } })], [20, jab]]);
	// thrown, and stops himself in the air: arms and legs open against the way he goes
	const brake = { T: { lean: 34, twist: -10, tilt: 4, up: -.1 }, H: { nod: -22, turn: 6 }, RA: { raise: 48, spread: 54, forward: .1, right: .1 }, LA: { raise: 60, spread: 50, forward: .1, right: -.1 }, RL: off(-8, -12, 14, { up: .3 }), LL: off(4, 40, 12, { up: .6 }) };
	clip('ar_frear', { len: 64, hit: 12, hold: 28, leads: { H: -3, RL: 1 } }, [[0, { T: { lean: -42, forward: -.4 }, H: { nod: -20 }, RA: { raise: 95, spread: 50, up: .3 }, LA: { raise: 72, spread: 60, up: .25 }, RL: off(0, 64, 6, { up: .6 }), LL: off(0, 22, 6, { up: .25 }) }], [12, brake], [28, over(brake, { T: { lean: 28 }, RA: { raise: 40, spread: 44 }, LA: { raise: 52, spread: 40 } })], [64, HOVER]]);
	CLIPS.ar_guarda = { len: 120, hit: null, hold: null, loop: true, leads: {}, keys: [{ f: 0, p: HOVER }, { f: 60, p: over(HOVER, { T: { lean: 15, up: .06 }, RL: { raise: -22 }, LL: { raise: 28 } }) }, { f: 120, p: HOVER }] };
}

// Who is hit -------------------------------------------------------------------------------------------------------------
{
	const legs = (a, b, ground) => ({ RL: { twist: -10, raise: a, spread: 7, root: 1, ...(ground ? { ground: 1 } : { up: .4 }) }, LL: { twist: 0, raise: b, spread: 6, root: 1, ...(ground ? { ground: 1 } : { up: .3 }) } });
	for (const [id, floor, home] of [['', 1, GUARD], ['ar_', 0, HOVER]]) {
		// folded round a blow in the belly
		const fold = { T: { lean: 48, twist: -6, up: floor ? -.55 : .1, forward: -.75 }, H: { nod: -26, turn: 8 }, RA: { raise: 62, spread: 8, swing: 20, forward: .4 }, LA: { raise: 70, spread: 8, swing: 24, forward: .4 }, ...legs(floor ? -6 : 40, floor ? 34 : 56, floor) };
		clip(`${id}dobrar`, { len: 40, leads: { H: -2, RA: -2, LA: -1 } }, [[0, fold], [7, over(fold, { T: { lean: 58, forward: -.95 }, H: { nod: -34 } })], [20, over(fold, { T: { lean: 34, forward: -.5 }, H: { nod: -10 } })], [40, home]]);
		// the head goes with the kick and the rest follows it
		const spun = { T: { lean: -8, twist: 38, tilt: -16, up: floor ? -.5 : 0, forward: -.4 }, H: { nod: -8, turn: 40, tilt: -18 }, RA: { raise: 60, spread: 56, swing: 0 }, LA: { raise: 10, spread: 52, swing: 0 }, ...legs(floor ? -26 : 20, floor ? 24 : -20, floor) };
		clip(`${id}girar`, { len: 44, leads: { H: 2, RA: -3, LA: -3 } }, [[0, spun], [8, over(spun, { T: { twist: 66, tilt: -22, forward: -.6 }, H: { turn: 34 }, RA: { raise: 80 } })], [22, over(spun, { T: { twist: 20, tilt: -4, lean: 14 }, H: { nod: -4, turn: 4, tilt: 0 }, RA: { raise: 90, spread: 30 }, LA: { raise: 60, spread: 26 } })], [44, home]]);
		// the head snaps back
		const snap = { T: { lean: -22, twist: 6, up: floor ? -.42 : 0, forward: -.55 }, H: { nod: 24, turn: -10 }, RA: { raise: 92, spread: 34, swing: 20 }, LA: { raise: 84, spread: 38, swing: 16 }, ...legs(floor ? -28 : 34, floor ? 26 : 10, floor) };
		clip(`${id}recuar`, { len: 34, leads: { H: 2, RA: -2, LA: -2 } }, [[0, snap], [6, over(snap, { T: { lean: -27, forward: -.7 }, H: { nod: 28 } })], [18, over(snap, { T: { lean: 8, forward: -.2 }, H: { nod: -4 }, RA: { raise: 130, spread: 4, swing: 50 }, LA: { raise: 124, spread: 4, swing: 34 } })], [34, home]]);
	}
	const flat = { T: { lean: 0 }, H: { nod: -4, turn: 20 }, RA: { raise: 60, spread: 60 }, LA: { raise: 50, spread: 66 }, RL: { raise: 40, spread: 12, up: .2 }, LL: { raise: 54, spread: 10, up: .3 } };
	clip('erguido', { len: 80, loop: true, leads: {} }, [[0, flat], [40, over(flat, { RA: { raise: 74 }, LL: { raise: 40 }, H: { turn: 12 } })], [80, flat]]); // held flat over somebody's head
	const slung = { T: { lean: 62, forward: -.4 }, H: { nod: -20, turn: 10 }, RA: { raise: 74, spread: 20 }, LA: { raise: 88, spread: 16 }, RL: { raise: -4, spread: 9, up: .1 }, LL: { raise: 16, spread: 8, up: .15 } };
	clip('levado', { len: 24, loop: true, leads: {} }, [[0, slung], [12, over(slung, { T: { lean: 66 }, RA: { raise: 84 }, RL: { raise: 14 }, LL: { raise: -4 } })], [24, slung]]); // over a shoulder that runs
}

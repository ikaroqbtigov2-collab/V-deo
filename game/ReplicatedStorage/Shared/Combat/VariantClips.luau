--!strict
-- The variants' own R6 clips, in the format of Clips (named angles in degrees, limb slides in studs, 60 frames per
-- second); ClipPlayer adds them to the rest. The arm block reads as the forearm, the leg block as the shin.
-- raise 90 = straight ahead, 170 = overhead; twist + = right shoulder in front; nod about -lean keeps the eyes level.
-- Slow into the load, fast into the blow, a long way out. Nothing springs back.

local Clips = require(script.Parent.Clips)

type Entry = Clips.Entry
type Pose = { [string]: Entry }

local Own: { [string]: Clips.Clip } = {}

-- A planted leg: hangs from the hips and slides to the floor.
local function leg(twist: number, raise: number, spread: number, more: Entry?): Entry
	local e: Entry = { twist = twist, raise = raise, spread = spread, root = 1, ground = 1 }
	for k, v in more or {} :: Entry do
		e[k] = v
	end
	return e
end

-- A key: `p` over the pose `from`, part by part.
local function over(from: Pose, p: Pose): Pose
	local out = table.clone(from)
	for part, e in p do
		out[part] = e
	end
	return out
end

local GUARD: Pose = {
	T = { lean = 10, twist = -25, up = -0.35 }, H = { nod = -2, turn = 12 },
	RA = { raise = 150, swing = 62, forward = 0.15, right = -0.1 }, LA = { raise = 138, swing = 32, forward = 0.2 },
	RL = leg(-25, -16, 6), LL = leg(-10, 14, 4),
}

-- Fists by the face, as a guard keeps them while the other one works.
local CHIN_R: Entry = { raise = 152, swing = 64, forward = 0.1, right = -0.12 }
local CHIN_L: Entry = { raise = 148, swing = 62, forward = 0.1, right = 0.12 }

type Shape = { len: number, hit: number?, hold: number?, loop: boolean?, leads: Entry? }
local function clip(id: string, s: Shape, keys: { { any } })
	local list = {}
	for _, k in keys do
		table.insert(list, { f = k[1], p = k[2] })
	end
	Own[id] = { len = s.len, loop = s.loop == true, hit = s.hit, hold = s.hold, leads = s.leads or { T = 1, H = -2 }, keys = list }
end

-- Fast punches (Calvo) ---------------------------------------------------------------------------------------------
-- s = 1 the right one, -1 the left one. Each starts where the other ended.
do
	local function punch(s: number): (Pose, Pose, Pose)
		local hit: Entry = { raise = 100, swing = -14, forward = 0.95, right = -0.08 * s }
		local far: Entry = { raise = 102, swing = -16, forward = 1.02, right = -0.08 * s }
		local back: Entry = { raise = 116, swing = 40, forward = -0.42, up = -0.06 }
		local rest = if s > 0 then CHIN_L else CHIN_R
		local function pose(twist: number, forward: number, arm: Entry, other: Entry): Pose
			return {
				T = { lean = 20, twist = twist * s, up = -0.44, forward = forward }, H = { nod = -12, turn = -twist * s * 0.55 },
				RA = if s > 0 then arm else other, LA = if s > 0 then other else arm,
				RL = leg(twist * s * 0.5, if s > 0 then -30 else 20, 7), LL = leg(twist * s * 0.4, if s > 0 then 22 else -28, 7),
			}
		end
		return pose(-34, 0.05, back, rest), pose(48, 0.55, hit, rest), pose(54, 0.62, far, rest)
	end
	for i, s in { 1, -1 } do
		local load, hit, far = punch(s)
		clip(`calvo_soco{i}`, { len = 30, hit = 8, hold = 13 }, { { 0, load }, { 3, load }, { 8, hit }, { 13, far }, { 30, GUARD } })
	end
	-- the kick that closes it: round from the right, the whole hip behind it
	local coil: Pose = {
		T = { lean = 6, twist = -46, up = -0.5, forward = -0.1 }, H = { nod = -4, turn = 32 }, RA = { raise = 128, swing = 50, forward = -0.1 }, LA = { raise = 132, swing = 40, forward = 0.25 },
		RL = { twist = -30, raise = 34, spread = 14, up = 0.35 }, LL = leg(-22, 8, 6),
	}
	local kick: Pose = {
		T = { lean = -22, twist = 44, tilt = -12, up = -0.2, forward = 0.35 }, H = { nod = 12, turn = -32, tilt = 6 }, RA = { raise = -26, spread = 34, swing = 10, forward = -0.2 },
		LA = { raise = 118, swing = 56, forward = 0.15 }, RL = { twist = 44, raise = 100, spread = 6, forward = 0.7, up = 0.25 }, LL = leg(26, -8, 8),
	}
	clip("calvo_chute", { len = 62, hit = 17, hold = 27, leads = { T = 1, LA = -2, H = -2 } }, {
		{ 0, GUARD }, { 9, coil }, { 17, kick },
		{ 27, over(kick, { T = { lean = -24, twist = 58, tilt = -13, up = -0.2, forward = 0.4 }, RL = { twist = 58, raise = 103, spread = 7, forward = 0.72, up = 0.25 } }) },
		{ 44, over(GUARD, { T = { lean = 4, twist = 14, up = -0.4, forward = 0.3 }, RL = { twist = 6, raise = 40, spread = 8, up = 0.2 } }) }, { 62, GUARD },
	})
end

-- The counter ------------------------------------------------------------------------------------------------------
do
	-- open hand in front, the other fist waiting at the hip: the weight on the back leg
	local wait: Pose = {
		T = { lean = 4, twist = -38, up = -0.58, forward = -0.12 }, H = { nod = -4, turn = 34 },
		LA = { raise = 96, swing = 6, forward = 0.5, up = 0.02 }, RA = { raise = 40, swing = 34, spread = 8, forward = -0.42, up = -0.12 },
		RL = leg(-36, -26, 9), LL = leg(-14, 28, 6),
	}
	clip("calvo_espera", { len = 100, loop = true, leads = {} }, {
		{ 0, wait }, { 50, over(wait, { T = { lean = 5, twist = -36, up = -0.64, forward = -0.1 }, LA = { raise = 99, swing = 4, forward = 0.54, up = 0.02 } }) }, { 100, wait },
	})
	local slip: Pose = {
		T = { lean = 14, twist = -60, tilt = 8, up = -0.85, forward = 0.05 }, H = { nod = -10, turn = 44 }, LA = { raise = 134, swing = 58, forward = 0.3, up = 0.1 },
		RA = { raise = 34, swing = 30, spread = 6, forward = -0.5, up = -0.2 }, RL = leg(-40, -34, 9), LL = leg(-16, 34, 6),
	}
	local answer: Pose = {
		T = { lean = 24, twist = 58, up = -0.5, forward = 0.85 }, H = { nod = -14, turn = -32 }, RA = { raise = 104, swing = -16, forward = 1 }, LA = { raise = -28, spread = 20, swing = 24, forward = -0.35 },
		RL = leg(34, -42, 8), LL = leg(14, 32, 7),
	}
	clip("calvo_resposta", { len = 66, hit = 12, hold = 26 }, {
		{ 0, wait }, { 5, slip }, { 12, answer }, { 26, over(answer, { T = { lean = 25, twist = 64, up = -0.52, forward = 0.92 }, RA = { raise = 105, swing = -18, forward = 1.05 } }) }, { 66, GUARD },
	})
end

-- Catching, throwing up, striking down (Calvo, and the reach of the others) ---------------------------------------
do
	local open: Pose = {
		T = { lean = 34, twist = 10, up = -0.55, forward = 0.6 }, H = { nod = -28, turn = -6 }, RA = { raise = 104, spread = 10, swing = -4, forward = 0.6 }, LA = { raise = 98, spread = 14, swing = -4, forward = 0.45 },
		RL = { raise = -44, spread = 6, forward = -0.2, up = 0.08 }, LL = { raise = 30, spread = 6, forward = 0.2, up = 0.3 },
	}
	local gather: Pose = {
		T = { lean = 22, twist = -12, up = -0.75, forward = -0.1 }, H = { nod = -18, turn = 8 }, RA = { raise = 20, spread = 16, swing = 20, forward = -0.35 }, LA = { raise = 30, spread = 18, swing = 20, forward = -0.2 },
		RL = leg(-18, -34, 8), LL = leg(-4, 32, 7),
	}
	clip("variante_agarrar", { len = 54, hit = 10, hold = 30, leads = { T = 1, LA = -1, H = -2 } }, {
		{ 0, gather }, { 10, open }, { 30, over(open, { T = { lean = 36, twist = 12, up = -0.55, forward = 0.7 }, RA = { raise = 106, spread = 7, swing = 0, forward = 0.7 }, LA = { raise = 100, spread = 10, swing = 0, forward = 0.55 } }) }, { 54, GUARD },
	})
	-- before the specials: everything drawn in, then the head comes up
	local still: Pose = {
		T = { lean = 6, twist = -6, up = -0.28 }, H = { nod = 10, turn = 0 }, RA = { raise = 26, spread = 16, swing = 24, up = -0.05 }, LA = { raise = 26, spread = 16, swing = 24, up = -0.05 }, RL = leg(-14, -14, 9), LL = leg(8, 14, 9),
	}
	clip("variante_concentrar", { len = 52, hit = 18, hold = 28, leads = { H = 3 } }, {
		{ 0, GUARD }, { 9, still }, { 18, gather }, { 28, over(gather, { T = { lean = 25, twist = -13, up = -0.82, forward = -0.06 }, H = { nod = -22, turn = 8 } }) }, { 52, GUARD },
	})
	local held: Pose = { -- somebody in both hands
		T = { lean = 6, up = -0.3, forward = 0.1 }, H = { nod = -4 }, RA = { raise = 92, spread = -6, swing = 6, forward = 0.42 }, LA = { raise = 92, spread = -6, swing = 6, forward = 0.42 }, RL = leg(-14, -20, 8), LL = leg(6, 20, 8),
	}
	local low = over(held, { T = { lean = 26, up = -1, forward = 0.05 }, H = { nod = -20 }, RA = { raise = 62, spread = -4, swing = 8, forward = 0.42 }, LA = { raise = 62, spread = -4, swing = 8, forward = 0.42 }, RL = leg(-12, -40, 8), LL = leg(6, 38, 8) })
	local tossed: Pose = {
		T = { lean = -16, up = 0.08, forward = 0.2 }, H = { nod = 26 }, RA = { raise = 164, spread = 10, swing = 0, forward = 0.1, up = 0.5 }, LA = { raise = 164, spread = 10, swing = 0, forward = 0.1, up = 0.5 }, RL = leg(-12, -14, 8), LL = leg(6, 12, 8),
	}
	clip("calvo_lancar", { len = 60, hit = 13, hold = 24, leads = { H = -1 } }, { { 0, held }, { 6, low }, { 13, tossed }, { 24, over(tossed, { T = { lean = -19, up = 0.1, forward = 0.22 }, H = { nod = 30 } }) }, { 60, GUARD } })
	-- both fists together over the head and down: made for the air, the legs trail
	local above: Pose = {
		T = { lean = -26, up = 0.1, forward = -0.2 }, H = { nod = -6 }, RA = { raise = 178, spread = -16, swing = 14, forward = -0.25, up = 0.5 }, LA = { raise = 178, spread = -16, swing = 14, forward = -0.25, up = 0.5 },
		RL = { raise = -46, spread = 6, up = 0.2 }, LL = { raise = -30, spread = 7, up = 0.2 },
	}
	local down: Pose = {
		T = { lean = 46, up = -0.2, forward = 0.5 }, H = { nod = -26 }, RA = { raise = 62, spread = -16, swing = 14, forward = 0.7, up = -0.35 }, LA = { raise = 62, spread = -16, swing = 14, forward = 0.7, up = -0.35 },
		RL = { raise = 18, spread = 7, up = 0.4 }, LL = { raise = -22, spread = 7, up = 0.1 },
	}
	clip("calvo_martelo_aereo", { len = 66, hit = 24, hold = 36 }, { { 0, GUARD }, { 13, above }, { 18, over(above, { T = { lean = -30, up = 0.12, forward = -0.24 } }) }, { 24, down }, { 36, over(down, { T = { lean = 52, up = -0.24, forward = 0.52 } }) }, { 66, GUARD } })
	-- the run of the special: low, arms back
	local function run(k: number): Pose
		return {
			T = { lean = 48, twist = k * 8, up = -0.42, forward = 0.45 }, H = { nod = -34, turn = -k * 6 }, RA = { raise = -40 + k * 5, spread = 14, swing = 4, forward = -0.2 }, LA = { raise = -40 - k * 5, spread = 14, swing = 4, forward = -0.2 },
			RL = { raise = -40 - k * 34, spread = 5, up = 0.12, forward = -0.1 }, LL = { raise = -4 + k * 42, spread = 5, up = 0.25, forward = 0.1 },
		}
	end
	clip("calvo_corrida", { len = 70, hit = 6, hold = 54, leads = {} }, { { 0, gather }, { 6, run(1) }, { 18, run(-1) }, { 30, run(1) }, { 42, run(-1) }, { 54, run(1) }, { 70, GUARD } })
	-- blows in the air: a straight one and a hook, legs loose
	for i, s in { 1, -1 } do
		local function pose(twist: number, arm: Entry, forward: number, tilt: number): Pose
			local rest = if s > 0 then CHIN_L else CHIN_R
			return {
				T = { lean = 26, twist = twist * s, tilt = tilt * s, up = 0, forward = forward }, H = { nod = -18, turn = -twist * s * 0.5 }, RA = if s > 0 then arm else rest, LA = if s > 0 then rest else arm,
				RL = { twist = twist * s * 0.3, raise = if s > 0 then -46 else 26, spread = 7, up = if s > 0 then 0.1 else 0.4 }, LL = { twist = twist * s * 0.3, raise = if s > 0 then 26 else -46, spread = 7, up = if s > 0 then 0.4 else 0.1 },
			}
		end
		local load = pose(-44, { raise = 96, swing = 30, spread = 26, forward = -0.45 }, -0.1, 6)
		local hit = pose(56, { raise = 96, swing = 12, spread = 4, forward = 0.95 }, 0.5, -6)
		clip(`variante_aereo{i}`, { len = 32, hit = 9, hold = 14 }, { { 0, load }, { 3, load }, { 9, hit }, { 14, pose(66, { raise = 96, swing = 26, spread = 0, forward = 0.92 }, 0.55, -8) }, { 32, GUARD } })
	end
end

-- Going up, coming down, landing (everybody) -----------------------------------------------------------------------
do
	local crouch: Pose = {
		T = { lean = 30, up = -1, forward = 0.05 }, H = { nod = -20 }, RA = { raise = -24, spread = 18, swing = 6, forward = -0.2 }, LA = { raise = -24, spread = 18, swing = 6, forward = -0.2 }, RL = leg(-12, -38, 8), LL = leg(6, 38, 8),
	}
	local rise: Pose = {
		T = { lean = -6, twist = 6, up = 0.1 }, H = { nod = 18 }, RA = { raise = 172, spread = 6, swing = 4, forward = 0.05, up = 0.5 }, LA = { raise = -12, spread = 10, swing = 8 }, RL = { raise = -14, spread = 4 }, LL = { raise = 34, spread = 5, up = 0.45 },
	}
	clip("variante_subir", { len = 70, hit = 7, hold = 48, leads = { H = -2 } }, { { 0, crouch }, { 7, rise }, { 48, over(rise, { T = { lean = -9, twist = 8, up = 0.1 }, H = { nod = 22 } }) }, { 70, GUARD } })
	-- head first, one fist ahead of everything
	local tip: Pose = {
		T = { lean = 40, twist = 12, up = 0, forward = 0.2 }, H = { nod = -34, turn = -6 }, RA = { raise = 150, spread = 4, swing = 2, forward = 0.3, up = 0.35 }, LA = { raise = -20, spread = 14, swing = 6, forward = -0.1 }, RL = { raise = -34, spread = 4, up = 0.05 }, LL = { raise = -22, spread = 5, up = 0.12 },
	}
	clip("variante_mergulho", { len = 78, hit = 8, hold = 58, leads = {} }, { { 0, rise }, { 8, tip }, { 32, over(tip, { T = { lean = 43, twist = 14, up = 0, forward = 0.24 }, LL = { raise = -26, spread = 5, up = 0.12 } }) }, { 58, tip }, { 78, GUARD } })
	-- one fist and one knee on the ground
	local down: Pose = {
		T = { lean = 44, twist = 24, up = -1.3, forward = 0.25 }, H = { nod = -24, turn = -14 }, RA = { raise = 44, spread = 2, swing = 8, forward = 0.3, up = -0.6 }, LA = { raise = -30, spread = 46, swing = 0, forward = -0.1 }, RL = leg(14, -62, 8), LL = leg(0, 46, 9),
	}
	clip("variante_pouso", { len = 64, hit = 4, hold = 26, leads = { H = -3 } }, { { 0, tip }, { 4, down }, { 26, over(down, { T = { lean = 41, twist = 22, up = -1.24, forward = 0.24 }, H = { nod = -34, turn = -12 } }) }, { 64, GUARD } })
end

-- Prisioneiro: every blow carries the whole body -------------------------------------------------------------------
do
	local back: Pose = {
		T = { lean = -8, twist = -62, tilt = 6, up = -0.55, forward = -0.4 }, H = { nod = 4, turn = 52 }, RA = { raise = 74, swing = 26, spread = 34, forward = -0.75, up = 0.05 }, LA = { raise = 108, swing = 18, forward = 0.35 }, RL = leg(-38, -22, 10), LL = leg(-20, 32, 9),
	}
	local more = over(back, { T = { lean = -11, twist = -70, tilt = 8, up = -0.66, forward = -0.48 }, H = { nod = 6, turn = 58 }, RA = { raise = 70, swing = 24, spread = 38, forward = -0.85, up = 0.06 } })
	local hit: Pose = {
		T = { lean = 32, twist = 62, up = -0.85, forward = 1.05 }, H = { nod = -20, turn = -36 }, RA = { raise = 104, swing = -12, forward = 1.05 }, LA = { raise = -34, spread = 30, swing = 14, forward = -0.4 }, RL = leg(34, -54, 9), LL = leg(12, 40, 8),
	}
	clip("prisioneiro_demolidor", { len = 96, hit = 37, hold = 52, leads = { T = 1, H = -3 } }, {
		{ 0, GUARD }, { 16, back }, { 31, more }, { 37, hit }, { 52, over(hit, { T = { lean = 35, twist = 68, up = -0.9, forward = 1.12 }, RA = { raise = 105, swing = -14, forward = 1.1 } }) },
		{ 70, over(GUARD, { T = { lean = 20, twist = 20, up = -0.6, forward = 0.5 } }) }, { 96, GUARD },
	})
	-- rips it out with both hands (hit), over the head, throws it
	local dig: Pose = {
		T = { lean = 58, up = -1.35, forward = 0.4 }, H = { nod = -30 }, RA = { raise = 26, spread = 8, swing = 12, forward = 0.35, up = -0.7 }, LA = { raise = 26, spread = 8, swing = 12, forward = 0.35, up = -0.7 }, RL = leg(-14, -52, 12), LL = leg(10, 46, 12),
	}
	local pull = over(dig, { T = { lean = 44, up = -1.15, forward = 0.2 }, RA = { raise = 34, spread = 6, swing = 12, forward = 0.35, up = -0.5 }, LA = { raise = 34, spread = 6, swing = 12, forward = 0.35, up = -0.5 } })
	local high: Pose = {
		T = { lean = -16, up = -0.3, forward = -0.1 }, H = { nod = 4 }, RA = { raise = 170, spread = 16, swing = 2, forward = -0.1, up = 0.42 }, LA = { raise = 170, spread = 16, swing = 2, forward = -0.1, up = 0.42 }, RL = leg(-18, -24, 11), LL = leg(8, 24, 11),
	}
	local cast: Pose = {
		T = { lean = 38, up = -0.75, forward = 0.7 }, H = { nod = -24 }, RA = { raise = 92, spread = 6, swing = 0, forward = 0.8, up = 0 }, LA = { raise = 92, spread = 6, swing = 0, forward = 0.8, up = 0 }, RL = leg(-14, -48, 9), LL = leg(8, 36, 9),
	}
	clip("prisioneiro_destrocos", { len = 104, hit = 25, hold = 25, leads = { H = -2 } }, {
		{ 0, GUARD }, { 13, dig }, { 25, pull }, { 41, high }, { 50, over(high, { T = { lean = -21, up = -0.36, forward = -0.18 } }) }, { 59, cast }, { 70, over(cast, { T = { lean = 41, up = -0.8, forward = 0.75 } }) }, { 104, GUARD },
	})
	-- one fist after the other into the ground
	for i, s in { 1, -1 } do
		local function pose(lean: number, twist: number, up: number, forward: number, arm: Entry, nod: number): Pose
			local rest: Entry = { raise = -18, spread = 34, swing = 10, forward = -0.2 }
			return {
				T = { lean = lean, twist = twist * s, up = up, forward = forward }, H = { nod = nod, turn = -twist * s * 0.5 }, RA = if s > 0 then arm else rest, LA = if s > 0 then rest else arm,
				RL = leg(twist * s * 0.3 - 6, -40, 12), LL = leg(twist * s * 0.3 + 6, 38, 12),
			}
		end
		local up = pose(-10, -40, -0.3, -0.15, { raise = 168, swing = 10, spread = 20, forward = -0.3, up = 0.45 }, -2)
		local hit = pose(56, 38, -1.4, 0.45, { raise = 34, swing = 6, spread = 2, forward = 0.45, up = -0.85 }, -26)
		clip(`prisioneiro_chao{i}`, { len = 62, hit = 24, hold = 34 }, { { 0, GUARD }, { 13, up }, { 18, pose(-14, -46, -0.28, -0.2, { raise = 172, swing = 10, spread = 22, forward = -0.34, up = 0.48 }, -2) }, { 24, hit }, { 34, pose(58, 42, -1.44, 0.46, { raise = 33, swing = 6, spread = 2, forward = 0.45, up = -0.87 }, -30) }, { 62, GUARD } })
	end
	local both: Pose = {
		T = { lean = -24, up = 0.02, forward = -0.3 }, H = { nod = -2 }, RA = { raise = 178, spread = -8, swing = 16, forward = -0.3, up = 0.55 }, LA = { raise = 178, spread = -8, swing = 16, forward = -0.3, up = 0.55 }, RL = leg(-14, -16, 13), LL = leg(10, 16, 13),
	}
	local crash: Pose = {
		T = { lean = 62, up = -1.55, forward = 0.55 }, H = { nod = -30 }, RA = { raise = 32, spread = -6, swing = 14, forward = 0.55, up = -0.95 }, LA = { raise = 32, spread = -6, swing = 14, forward = 0.55, up = -0.95 }, RL = leg(-14, -64, 13), LL = leg(10, 50, 13),
	}
	clip("prisioneiro_chao_final", { len = 112, hit = 37, hold = 64, leads = { T = 1, H = -3 } }, {
		{ 0, GUARD }, { 18, both }, { 31, over(both, { T = { lean = -30, up = 0.05, forward = -0.36 } }) }, { 37, crash }, { 64, over(crash, { T = { lean = 58, up = -1.5, forward = 0.52 }, H = { nod = -40 } }) }, { 112, GUARD },
	})
end

-- Mascarado: a blade through the air -------------------------------------------------------------------------------
do
	-- one shoulder ahead, that forearm like a ram, the other arm trailing
	for i, s in { 1, -1 } do
		local function pose(k: number): Pose
			local ram: Entry = { raise = 112, swing = 58, forward = 0.5, up = 0.05 }
			local trail: Entry = { raise = -46 - k * 4, spread = 12, swing = 4, forward = -0.3 }
			return {
				T = { lean = 50, twist = (52 + k * 4) * s, tilt = -10 * s, up = -0.1, forward = 0.45 }, H = { nod = -32, turn = -38 * s }, RA = if s > 0 then ram else trail, LA = if s > 0 then trail else ram,
				RL = { raise = if s > 0 then -52 else -18, spread = 5, up = 0.1 }, LL = { raise = if s > 0 then -18 else -52, spread = 5, up = 0.1 },
			}
		end
		clip(`mascarado_zigue{i}`, { len = 44, hit = 5, hold = 18, leads = {} }, { { 0, over(pose(0), { T = { lean = 30, twist = 20 * s, up = -0.5, forward = 0 } }) }, { 5, pose(0) }, { 18, pose(1) }, { 44, GUARD } })
	end
	local carry: Pose = {
		T = { lean = 14, up = 0, forward = 0.1 }, H = { nod = -10 }, RA = { raise = 90, spread = -6, swing = 8, forward = 0.45 }, LA = { raise = 90, spread = -6, swing = 8, forward = 0.45 }, RL = { raise = -26, spread = 5, up = 0.05 }, LL = { raise = -12, spread = 6, up = 0.12 },
	}
	clip("mascarado_carregar", { len = 80, loop = true, leads = {} }, { { 0, carry }, { 40, over(carry, { T = { lean = 17, tilt = 2, up = 0, forward = 0.14 }, RL = { raise = -18, spread = 5, up = 0.1 }, LL = { raise = -22, spread = 6, up = 0.06 } }) }, { 80, carry } })
	-- a full turn of the shoulders and away
	local wind = over(carry, { T = { lean = 6, twist = -66, up = -0.1, forward = -0.1 }, H = { nod = 0, turn = 48 }, RA = { raise = 88, spread = 2, swing = 14, forward = 0.3 }, LA = { raise = 92, spread = -8, swing = 26, forward = 0.5 } })
	local loose: Pose = {
		T = { lean = 28, twist = 58, up = 0, forward = 0.6 }, H = { nod = -20, turn = -34 }, RA = { raise = 98, spread = 8, swing = -10, forward = 0.95 }, LA = { raise = 84, spread = 26, swing = 0, forward = 0.45 }, RL = { raise = -50, spread = 7, up = 0.08 }, LL = { raise = 24, spread = 7, up = 0.35 },
	}
	clip("variante_arremessar", { len = 56, hit = 12, hold = 22 }, { { 0, carry }, { 7, wind }, { 12, loose }, { 22, over(loose, { T = { lean = 31, twist = 66, up = 0, forward = 0.65 } }) }, { 56, GUARD } })
	-- the last one of the hunt: a heel that comes round and sends it off
	local coil: Pose = {
		T = { lean = 12, twist = -64, up = 0, forward = -0.2 }, H = { nod = -4, turn = 48 }, RA = { raise = 118, swing = 54, forward = 0 }, LA = { raise = 110, swing = 44, forward = 0.25 }, RL = { twist = -44, raise = 24, spread = 20, up = 0.45 }, LL = { twist = -20, raise = -16, spread = 5, up = 0.1 },
	}
	local heel: Pose = {
		T = { lean = -30, twist = 48, tilt = -16, up = 0, forward = 0.35 }, H = { nod = 20, turn = -30, tilt = 8 }, RA = { raise = -34, spread = 40, swing = 0, forward = -0.2 }, LA = { raise = 100, spread = 30, swing = 30, forward = 0.1 }, RL = { twist = 48, raise = 106, spread = 4, forward = 0.85, up = 0.2 }, LL = { twist = 24, raise = -34, spread = 8, up = 0.1 },
	}
	clip("mascarado_final", { len = 66, hit = 20, hold = 32, leads = { T = 1, LA = -2, H = -2 } }, { { 0, GUARD }, { 9, coil }, { 13, over(coil, { T = { lean = 14, twist = -72, up = 0, forward = -0.24 } }) }, { 20, heel }, { 32, over(heel, { T = { lean = -32, twist = 62, tilt = -17, up = 0, forward = 0.4 }, RL = { twist = 62, raise = 108, spread = 5, forward = 0.88, up = 0.2 } }) }, { 66, GUARD } })
end

-- Invasor: shows one thing and does another ------------------------------------------------------------------------
do
	-- the punch that never comes: the fist high where everybody sees it
	local lie: Pose = {
		T = { lean = 26, twist = -44, up = -0.5, forward = 0.3 }, H = { nod = -18, turn = 34 }, RA = { raise = 142, swing = 16, spread = 22, forward = -0.45, up = 0.25 }, LA = { raise = 98, swing = 0, forward = 0.5 }, RL = { raise = -46, spread = 6, up = 0.06 }, LL = { raise = 34, spread = 6, up = 0.3 },
	}
	clip("invasor_finta", { len = 60, hit = 10, hold = 36, leads = {} }, { { 0, GUARD }, { 10, lie }, { 23, over(lie, { RL = { raise = -20, spread = 6, up = 0.12 }, LL = { raise = 8, spread = 6, up = 0.2 } }) }, { 36, lie }, { 60, GUARD } })
	local slip: Pose = {
		T = { lean = 34, twist = 36, tilt = -24, up = -0.95, forward = 0.1, right = 0.1 }, H = { nod = -22, turn = -30, tilt = 12 }, RA = { raise = 60, swing = 40, spread = 0, forward = 0.1 }, LA = { raise = 20, spread = 44, swing = 0, forward = -0.1 }, RL = leg(20, 40, 16), LL = leg(10, -48, 14),
	}
	clip("invasor_desvio", { len = 40, hit = 6, hold = 14, leads = {} }, { { 0, lie }, { 6, slip }, { 14, over(slip, { T = { lean = 32, twist = 30, tilt = -20, up = -0.85, forward = 0.1, right = 0.1 } }) }, { 40, GUARD } })
	-- an elbow and the back of the fist, from behind
	local load: Pose = {
		T = { lean = 14, twist = 50, up = -0.6, forward = 0 }, H = { nod = -8, turn = -40 }, LA = { raise = 90, swing = 62, spread = 0, forward = 0.1 }, RA = { raise = 110, swing = 66, forward = 0.3, up = 0.05 }, RL = leg(26, -20, 8), LL = leg(10, 26, 7),
	}
	local blow: Pose = {
		T = { lean = 24, twist = -52, up = -0.45, forward = 0.7 }, H = { nod = -14, turn = 34 }, LA = { raise = 98, swing = -6, spread = 8, forward = 0.95 }, RA = { raise = 128, swing = 58, forward = 0.05 }, RL = leg(-34, -40, 8), LL = leg(-14, 30, 7),
	}
	clip("invasor_costas", { len = 60, hit = 18, hold = 30 }, { { 0, load }, { 12, over(load, { T = { lean = 13, twist = 58, up = -0.66, forward = -0.08 } }) }, { 18, blow }, { 30, over(blow, { T = { lean = 25, twist = -60, up = -0.46, forward = 0.76 } }) }, { 60, GUARD } })
	-- both palms on the ground, on one knee
	local raise: Pose = {
		T = { lean = -14, up = 0.05, forward = -0.2 }, H = { nod = 0 }, RA = { raise = 162, spread = 14, swing = 4, forward = -0.2, up = 0.45 }, LA = { raise = 162, spread = 14, swing = 4, forward = -0.2, up = 0.45 }, RL = leg(-10, -14, 9), LL = { raise = 48, spread = 6, up = 0.5 },
	}
	local palms: Pose = {
		T = { lean = 54, up = -1.45, forward = 0.45 }, H = { nod = -34 }, RA = { raise = 32, spread = 14, swing = 2, forward = 0.45, up = -0.8 }, LA = { raise = 32, spread = 14, swing = 2, forward = 0.45, up = -0.8 }, RL = leg(-8, -66, 9), LL = leg(4, 48, 9),
	}
	clip("invasor_sismico", { len = 82, hit = 25, hold = 44, leads = { T = 1, H = -3 } }, { { 0, GUARD }, { 14, raise }, { 19, over(raise, { T = { lean = -18, up = 0.08, forward = -0.25 } }) }, { 25, palms }, { 44, over(palms, { T = { lean = 51, up = -1.4, forward = 0.43 }, H = { nod = -44 } }) }, { 82, GUARD } })
	-- the end of the special: closed on itself, then open to every side
	local closed: Pose = {
		T = { lean = 34, up = 0, forward = 0.1 }, H = { nod = 4 }, RA = { raise = 104, swing = 74, forward = 0.35, up = -0.1 }, LA = { raise = 96, swing = 74, forward = 0.42, up = -0.2 }, RL = { raise = 40, spread = 4, up = 0.55 }, LL = { raise = 26, spread = 4, up = 0.5 },
	}
	local wide: Pose = {
		T = { lean = -20, up = 0.1, forward = 0.1 }, H = { nod = 12 }, RA = { raise = 34, spread = 86, swing = 0, right = 0.35, up = 0.1 }, LA = { raise = 34, spread = 86, swing = 0, right = -0.35, up = 0.1 }, RL = { raise = -22, spread = 16 }, LL = { raise = 6, spread = 16, up = 0.1 },
	}
	clip("invasor_dominio", { len = 74, hit = 21, hold = 36, leads = { H = -2 } }, { { 0, GUARD }, { 11, closed }, { 14, closed }, { 21, wide }, { 36, over(wide, { T = { lean = -23, up = 0.12, forward = 0.1 } }) }, { 74, GUARD } })
	-- somebody turned over the head and down
	local lifted: Pose = {
		T = { lean = -20, twist = 10, up = 0.05, forward = -0.15 }, H = { nod = 2 }, RA = { raise = 158, spread = 0, swing = 8, forward = 0, up = 0.4 }, LA = { raise = 158, spread = 0, swing = 8, forward = 0, up = 0.4 }, RL = { raise = -34, spread = 7, up = 0.1 }, LL = { raise = 14, spread = 7, up = 0.25 },
	}
	local dropped: Pose = {
		T = { lean = 50, twist = -6, up = -0.15, forward = 0.55 }, H = { nod = -26 }, RA = { raise = 54, spread = 2, swing = 4, forward = 0.75, up = -0.3 }, LA = { raise = 54, spread = 2, swing = 4, forward = 0.75, up = -0.3 }, RL = { raise = 14, spread = 7, up = 0.4 }, LL = { raise = -30, spread = 7, up = 0.1 },
	}
	clip("invasor_derrubar", { len = 60, hit = 16, hold = 28 }, { { 0, over(lifted, { T = { lean = 6, up = 0, forward = 0.1 }, RA = { raise = 92, spread = -4, swing = 8, forward = 0.42 }, LA = { raise = 92, spread = -4, swing = 8, forward = 0.42 } }) }, { 9, lifted }, { 16, dropped }, { 28, over(dropped, { T = { lean = 54, twist = -6, up = -0.18, forward = 0.58 } }) }, { 60, GUARD } })
end

-- Whoever is held: pulls at the hands on the chest, the legs look for the ground -----------------------------------
do
	local a: Pose = {
		T = { lean = -10, twist = 8, tilt = 3 }, H = { nod = -8, turn = 14, tilt = 6 }, RA = { raise = 98, swing = 54, forward = 0.2 }, LA = { raise = 90, swing = 56, forward = 0.24 }, RL = { raise = 26, spread = 8, up = 0.2 }, LL = { raise = -14, spread = 9 },
	}
	local b: Pose = {
		T = { lean = -13, twist = -8, tilt = -3 }, H = { nod = -12, turn = -12, tilt = -5 }, RA = { raise = 90, swing = 58, forward = 0.24 }, LA = { raise = 99, swing = 52, forward = 0.2 }, RL = { raise = -12, spread = 9 }, LL = { raise = 28, spread = 8, up = 0.2 },
	}
	clip("agarrado", { len = 56, loop = true, leads = {} }, { { 0, a }, { 28, b }, { 56, a } })
end

return Own

--!strict
-- El Colorado's own R6 clips, in the format of Clips (named angles in degrees, limb slides in studs, 60 frames per
-- second). ClipPlayer adds them to the rest; RigAnimator (STYLE) uses the "colorado_" ones for his idle, walk, run, hits
-- and defeat. He overdoes everything: big wind-ups, short pauses, off balance after each blow. Nothing springs back.
-- `frozen` is anybody's: the body caught by his horn.
-- The hammer and the horn are not here: ColoradoVfx puts them in the hands of whoever plays these clips.

local Clips = require(script.Parent.Clips)
local ColoradoMoveClips = require(script.Parent.ColoradoMoveClips)

type Entry = Clips.Entry
type Pose = { [string]: Entry }

local Own: { [string]: Clips.Clip } = {}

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

-- Both hands on the handle: together in front of the chest wherever the arms point.
local function grip(raise: number, forward: number, up: number, side: number?): (Entry, Entry)
	local s = side or 0
	return { raise = raise, swing = s, spread = -30, forward = forward, up = up, right = -0.2 },
		{ raise = raise - 3, swing = -s, spread = -30, forward = forward, up = up, right = 0.2 }
end

local function hold(p: Pose, raise: number, forward: number, up: number, side: number?): Pose
	p.RA, p.LA = grip(raise, forward, up, side)
	return p
end

-- Idle: fists on the hips, chest out, a nod to himself and a hand on the heart ------------------------------
do
	local fistR: Entry = { raise = -14, spread = -36, swing = 6, forward = 0.05, up = -0.22, right = 0.62 }
	local fistL: Entry = { raise = -14, spread = -36, swing = 6, forward = 0.05, up = -0.22, right = -0.62 }
	local A: Pose = {
		T = { lean = -7, twist = 5, up = -0.05 }, H = { nod = 8, turn = -8 }, RA = fistR, LA = fistL,
		RL = leg(-18, -6, 9), LL = leg(14, 5, 9),
	}
	local B = over(A, {
		T = { lean = -10, twist = 5, tilt = 1.5, up = 0 }, H = { nod = 13, turn = -14, tilt = -3 },
		RA = { raise = -14, spread = -34, swing = 6, forward = 0.05, up = -0.12, right = 0.66 },
		LA = { raise = -14, spread = -34, swing = 6, forward = 0.05, up = -0.12, right = -0.66 },
	})
	local C = over(A, { T = { lean = -6, twist = -4, tilt = -1.5, up = -0.06 }, H = { nod = 6, turn = 16, tilt = 3 } })
	local heart: Entry = { raise = 82, spread = 6, swing = 78, forward = 0.42, up = -0.28, right = 0.1 }
	local D = over(A, { T = { lean = -9, twist = 9, up = 0 }, H = { nod = 11, turn = -6, tilt = 4 }, RA = heart })
	local E = over(D, { T = { lean = -11, twist = 9, up = 0.02 }, H = { nod = 14, turn = -6, tilt = 4 }, RA = { raise = 86, spread = 6, swing = 80, forward = 0.36, up = -0.24, right = 0.08 } })
	Own.colorado_parado = { len = 420, loop = true, hit = nil, hold = nil, leads = { H = -5, LA = -3, RA = -3 }, keys = {
		{ f = 0, p = A }, { f = 62, p = B }, { f = 122, p = A }, { f = 176, p = C }, { f = 214, p = C }, { f = 262, p = A },
		{ f = 292, p = D }, { f = 312, p = E }, { f = 330, p = D }, { f = 366, p = E }, { f = 396, p = A }, { f = 420, p = A },
	} }
end

-- Walk and run: the usual ones with a puffed chest, loose wide arms and a head that lags behind --------------
local function clumsy(id: string, arms: number, sway: number, lean: number): Clips.Clip
	local from = Clips[id]
	local keys: { Clips.Key } = {}
	for _, k in from.keys do
		local p: Pose = {}
		for part, e in k.p do
			p[part] = table.clone(e)
		end
		local a = k.f / from.len * math.pi * 2
		local side, twice = math.sin(a), math.sin(a * 2)
		local T, H = p.T, p.H
		T.lean = (T.lean or 0) * 0.72 + lean + twice * 1.8
		T.tilt = (T.tilt or 0) + side * sway
		T.right = (T.right or 0) + side * sway * 0.014
		H.tilt = (H.tilt or 0) - side * sway * 1.3
		H.nod = (H.nod or 0) + 5 + twice * 3
		for part, s in { RA = 1, LA = -1 } do
			local e = p[part]
			e.spread = (e.spread or 0) + arms * (0.75 + 0.25 * side * s)
			e.raise = (e.raise or 0) * 1.12
			e.right = (e.right or 0) + 0.12 * s
		end
		table.insert(keys, { f = k.f, p = p })
	end
	return { len = from.len, loop = true, hit = nil, hold = nil, leads = from.leads, keys = keys }
end
Own.colorado_andar = clumsy("andar", 13, 5, -5)
Own.colorado_correr = clumsy("correr", 20, 7, 1)

-- Skill 1: up and back until he almost tips over, down with everything, then the hammer drags him ------------
do
	local up = hold({ T = { lean = -15, twist = -6, forward = -0.22, up = -0.12 }, H = { nod = -4, turn = 4 }, RL = leg(-18, -20, 6), LL = leg(-4, 17, 5) }, 166, -0.1, 0.42)
	local top = hold({ T = { lean = -23, twist = -8, forward = -0.34, up = -0.06 }, H = { nod = 6, turn = 5, tilt = -4 }, RL = leg(-18, -13, 6), LL = leg(-4, 26, 5) }, 178, -0.2, 0.52)
	local hit = hold({ T = { lean = 41, twist = 4, forward = 0.62, up = -0.92 }, H = { nod = -20, turn = -2 }, RL = leg(-20, -44, 7), LL = leg(-4, 34, 5) }, 62, 0.6, -0.4)
	local sunk = hold({ T = { lean = 45, twist = 5, forward = 0.7, up = -0.98 }, H = { nod = -24, turn = -2 }, RL = leg(-20, -46, 7), LL = leg(-4, 35, 5) }, 58, 0.62, -0.46)
	local drag = hold({ T = { lean = 27, twist = 25, tilt = 8, forward = 0.5, up = -0.55, right = 0.18 }, H = { nod = -8, turn = -20, tilt = -8 }, RL = leg(10, 16, 9), LL = leg(6, -26, 9) }, 44, 0.3, -0.35, 12)
	local sway = over(GUARD, {
		T = { lean = -6, twist = -10, tilt = -9, forward = 0.1, up = -0.16, right = -0.16 }, H = { nod = 10, turn = 8, tilt = 9 },
		RA = { raise = 48, spread = 58, swing = 12, right = 0.15 }, LA = { raise = 30, spread = 74, swing = 0, right = -0.15 }, RL = leg(-20, -18, 11), LL = leg(8, 20, 12),
	})
	Own.colorado_marreta = { len = 82, loop = false, hit = 30, hold = 37, leads = { T = 1, H = -2 }, keys = {
		{ f = 0, p = GUARD }, { f = 12, p = up }, { f = 21, p = top }, { f = 25, p = top }, { f = 30, p = hit }, { f = 37, p = sunk },
		{ f = 50, p = drag }, { f = 63, p = sway }, { f = 82, p = GUARD },
	} }
end

-- Skill 2: the horn out in front in the right hand, the left one squeezes the bulb; the whole body pushes ----
do
	local function squeeze(out: number): Pose -- 0 = about to, 1 = squeezed
		return {
			T = { lean = -8 + out * 24, twist = 16 - out * 5, tilt = out * 3, forward = -0.12 + out * 0.36, up = -0.16 - out * 0.16 },
			H = { nod = 4 - out * 18, turn = -14 + out * 4, tilt = -out * 5 },
			RA = { raise = 82 + out * 23, swing = 10, spread = 2, forward = 0.3 + out * 0.12, up = -0.02 },
			LA = { raise = 78 + out * 24, swing = 57 - out * 7, spread = 0, forward = 0.28 + out * 0.12, up = -0.06, right = 0.14 + out * 0.1 },
			RL = leg(6, -20 - out * 8, 8), LL = leg(20, 16 + out * 8, 8),
		}
	end
	local ready = over(squeeze(0), { LA = { raise = 74, swing = 40, spread = 24, forward = 0.1 } })
	Own.colorado_buzina = { len = 90, loop = false, hit = 20, hold = 20, leads = { H = -2 }, keys = {
		{ f = 0, p = GUARD }, { f = 13, p = ready }, { f = 20, p = squeeze(1) }, { f = 24, p = squeeze(0.92) }, { f = 31, p = squeeze(0) },
		{ f = 38, p = squeeze(1) }, { f = 42, p = squeeze(0.92) }, { f = 49, p = squeeze(-0.12) }, { f = 56, p = squeeze(1.12) }, { f = 64, p = squeeze(1.05) },
		{ f = 90, p = GUARD },
	} }
end

-- Skill 3: stops, listens to one side, to the other, squints... there! ---------------------------------------
do
	local function listen(turn: number, tilt: number, hand: number): Pose
		return {
			T = { lean = 13, twist = turn * 0.3, tilt = tilt * 0.4, up = -0.42, forward = 0.1 }, H = { nod = -4, turn = turn, tilt = tilt },
			RA = { raise = 142 + hand * 10, spread = 34, swing = 42, forward = 0.05, up = 0.1, right = 0.12 },
			LA = { raise = 142 - hand * 10, spread = 34, swing = 42, forward = 0.05, up = 0.1, right = -0.12 },
			RL = leg(-12, -24, 10), LL = leg(10, 20, 10),
		}
	end
	Own.colorado_anteninhas = { len = 108, loop = false, hit = 21, hold = 63, leads = { T = 1, H = -1 }, keys = {
		{ f = 0, p = GUARD }, { f = 12, p = listen(0, 0, 0) }, { f = 21, p = listen(46, 8, 1) }, { f = 31, p = listen(48, 9, 1) },
		{ f = 42, p = listen(-46, -8, -1) }, { f = 51, p = listen(-48, -9, -1) }, { f = 63, p = over(listen(0, 0, 0), { T = { lean = 19, up = -0.58, forward = 0.2 }, H = { nod = -12 } }) },
		{ f = 108, p = GUARD },
	} }
	local point: Pose = {
		T = { lean = 7, twist = 32, up = -0.3, forward = 0.4 }, H = { nod = 0, turn = -30, tilt = 3 },
		RA = { raise = 95, swing = -2, forward = 0.72 }, LA = { raise = -14, spread = -34, swing = 6, up = -0.22, right = -0.6 },
		RL = leg(2, 24, 7), LL = leg(18, -24, 8),
	}
	local proud = over(point, { T = { lean = -3, twist = 32, up = -0.2, forward = 0.32 }, H = { nod = 8, turn = -28, tilt = 5 }, RA = { raise = 100, swing = -2, forward = 0.66 } })
	Own.colorado_achei = { len = 58, loop = false, hit = 9, hold = 34, leads = { H = 2 }, keys = {
		{ f = 0, p = GUARD }, { f = 9, p = point }, { f = 20, p = proud }, { f = 34, p = proud }, { f = 58, p = GUARD },
	} }
end

-- The special ------------------------------------------------------------------------------------------------
do
	-- the pose: hammer straight up, the other fist on the hip
	local crouch: Pose = {
		T = { lean = 26, twist = -14, up = -0.8, forward = 0.1 }, H = { nod = -16, turn = 8 }, RA = { raise = 24, spread = 20, swing = 30, up = -0.1 },
		LA = { raise = 34, spread = 22, swing = 30 }, RL = leg(-20, -34, 8), LL = leg(6, 30, 8),
	}
	local hero: Pose = {
		T = { lean = -13, twist = 12, up = 0 }, H = { nod = 15, turn = -10 }, RA = { raise = 172, spread = 10, swing = 0, up = 0.42 },
		LA = { raise = -14, spread = -36, swing = 6, up = -0.18, right = -0.64 }, RL = leg(-20, -8, 13), LL = leg(18, 8, 13),
	}
	local held = over(hero, { T = { lean = -15, twist = 12, up = 0.03 }, H = { nod = 18, turn = -10, tilt = 2 }, RA = { raise = 174, spread = 8, swing = 0, up = 0.5 } })
	Own.colorado_heroico = { len = 66, loop = false, hit = 18, hold = 42, leads = { H = -2 }, keys = {
		{ f = 0, p = GUARD }, { f = 8, p = crouch }, { f = 18, p = hero }, { f = 42, p = held }, { f = 66, p = GUARD },
	} }

	-- the run: leaning far ahead, the hammer trailing behind the right hip
	local function dash(k: number): Pose
		return {
			T = { lean = 44, twist = -34 + k * 3, tilt = k * 4, up = -0.45, forward = 0.5 }, H = { nod = -30, turn = 26, tilt = -k * 3 },
			RA = { raise = -44 - k * 3, spread = 12, swing = 8, forward = -0.3 }, LA = { raise = -22 + k * 3, spread = -10, swing = 62, forward = 0.1, right = 0.35 },
			RL = { raise = -58 + k * 8, spread = 4, forward = -0.25, up = 0.1 }, LL = { raise = 42 + k * 8, spread = 4, forward = 0.35, up = 0.35 },
		}
	end
	Own.colorado_investida = { len = 72, loop = false, hit = 7, hold = 56, leads = {}, keys = {
		{ f = 0, p = GUARD }, { f = 7, p = dash(0) }, { f = 20, p = dash(1) }, { f = 38, p = dash(-1) }, { f = 56, p = dash(0.5) }, { f = 72, p = GUARD },
	} }

	-- the blows: from the right, back from the left, and one from below
	local function side(s: number, lean: number): (Pose, Pose, Pose)
		local a = hold({ T = { lean = lean, twist = -52 * s, tilt = 5 * s, up = -0.4, forward = 0.1 }, H = { nod = -6, turn = 44 * s }, RL = leg(-24 * s, -18, 8), LL = leg(-12 * s, 18, 8) }, 92, 0.05, 0.02, 14 * s)
		local b = hold({ T = { lean = lean + 8, twist = 34 * s, tilt = -4 * s, up = -0.45, forward = 0.5 }, H = { nod = -12, turn = -28 * s }, RL = leg(8 * s, -26, 8), LL = leg(4 * s, 26, 8) }, 82, 0.5, -0.1, -8 * s)
		local c = hold({ T = { lean = lean + 5, twist = 64 * s, tilt = -9 * s, up = -0.4, forward = 0.45 }, H = { nod = -8, turn = -44 * s, tilt = 5 * s }, RL = leg(18 * s, -26, 9), LL = leg(12 * s, 24, 9) }, 88, 0.3, -0.05, -14 * s)
		return a, b, c
	end
	for i, s in { 1, -1 } do
		local a, b, c = side(s, 9)
		Own[`colorado_combo{i}`] = { len = 32, loop = false, hit = 8, hold = 13, leads = { T = 1, H = -1 }, keys = {
			{ f = 0, p = a }, { f = 3, p = a }, { f = 8, p = b }, { f = 13, p = c }, { f = 32, p = GUARD },
		} }
	end
	local low = hold({ T = { lean = 34, twist = -22, up = -0.95, forward = 0.1 }, H = { nod = -26, turn = 18 }, RL = leg(-20, -36, 8), LL = leg(-4, 34, 7) }, 8, -0.1, -0.25)
	local high = hold({ T = { lean = -14, twist = 16, up = 0, forward = 0.5 }, H = { nod = 8, turn = -12 }, RL = leg(-6, -24, 7), LL = leg(4, 18, 7) }, 112, 0.35, 0.2)
	local over1 = hold({ T = { lean = -20, twist = 20, tilt = 5, up = 0.05, forward = 0.42 }, H = { nod = 12, turn = -14, tilt = -5 }, RL = leg(-6, -18, 8), LL = leg(4, 22, 8) }, 150, 0.05, 0.34)
	Own.colorado_combo3 = { len = 34, loop = false, hit = 8, hold = 14, leads = { T = 1, H = -1 }, keys = {
		{ f = 0, p = low }, { f = 3, p = low }, { f = 8, p = high }, { f = 14, p = over1 }, { f = 34, p = GUARD },
	} }

	-- the last one: spits on his hands, winds up all the way round and lets go
	local rub: Pose = {
		T = { lean = 6, twist = 4, up = -0.2 }, H = { nod = -14, turn = 0, tilt = 6 }, RA = { raise = 74, swing = 48, spread = 0, forward = 0.35, up = -0.1 },
		LA = { raise = 70, swing = 48, spread = 0, forward = 0.35, up = -0.1 }, RL = leg(-10, -12, 9), LL = leg(8, 12, 9),
	}
	local back = hold({ T = { lean = -9, twist = -74, tilt = 7, up = -0.35, forward = -0.35 }, H = { nod = 2, turn = 62, tilt = -4 }, RL = leg(-34, -14, 10), LL = leg(-22, 26, 10) }, 118, -0.1, 0.2, 16)
	local wait = hold({ T = { lean = -13, twist = -82, tilt = 9, up = -0.42, forward = -0.42 }, H = { nod = 4, turn = 66, tilt = -6 }, RL = leg(-36, -10, 10), LL = leg(-24, 31, 10) }, 124, -0.14, 0.24, 18)
	local smash = hold({ T = { lean = 26, twist = 38, up = -0.7, forward = 0.85 }, H = { nod = -16, turn = -30 }, RL = leg(8, -42, 8), LL = leg(6, 34, 8) }, 78, 0.65, -0.15, -8)
	local round1 = hold({ T = { lean = 14, twist = 88, tilt = -10, up = -0.5, forward = 0.7 }, H = { nod = -6, turn = -52, tilt = 6 }, RL = leg(26, -34, 9), LL = leg(20, 26, 9) }, 96, 0.35, 0.05, -16)
	local wobble = over(GUARD, {
		T = { lean = -8, twist = 30, tilt = -12, up = -0.12, forward = 0.35, right = 0.2 }, H = { nod = 8, turn = -18, tilt = 12 },
		RA = { raise = 40, spread = 68, swing = 0, right = 0.15 }, LA = { raise = 26, spread = 82, swing = 0, right = -0.15 }, RL = leg(10, -16, 13), LL = leg(12, 22, 13),
	})
	Own.colorado_final = { len = 92, loop = false, hit = 33, hold = 42, leads = { T = 1, H = -2 }, keys = {
		{ f = 0, p = rub }, { f = 7, p = rub }, { f = 18, p = back }, { f = 28, p = wait }, { f = 33, p = smash }, { f = 42, p = round1 },
		{ f = 58, p = wobble }, { f = 74, p = over(wobble, { T = { lean = -4, twist = 8, tilt = 6, up = -0.2, forward = 0.2 }, H = { nod = 4, turn = -4, tilt = -6 } }) }, { f = 92, p = GUARD },
	} }

	-- nobody there: the hammer takes him round, then he looks at it
	local spin = hold({ T = { lean = 18, twist = 96, tilt = -14, up = -0.5, forward = 0.3 }, H = { nod = -4, turn = -40 }, RL = leg(34, -26, 9), LL = leg(26, 22, 11) }, 90, 0.2, 0, -14)
	local look = over(GUARD, {
		T = { lean = 4, twist = 10, up = -0.12 }, H = { nod = -22, turn = 26, tilt = 10 }, RA = { raise = 58, swing = 20, spread = 6, forward = 0.2 },
		LA = { raise = 156, spread = 22, swing = 34, up = 0.12 }, RL = leg(-10, -8, 9), LL = leg(10, 8, 9),
	})
	Own.colorado_errou = { len = 60, loop = false, hit = 12, hold = 18, leads = { H = -2 }, keys = {
		{ f = 0, p = GUARD }, { f = 12, p = spin }, { f = 18, p = spin }, { f = 32, p = look }, { f = 44, p = look }, { f = 60, p = GUARD },
	} }
end

-- Being hit: arms everywhere, knees together ----------------------------------------------------------------
do
	local slap: Pose = {
		T = { lean = -17, twist = 27, tilt = 8, forward = -0.42, up = -0.25 }, H = { nod = -14, turn = 34, tilt = 16 },
		RA = { raise = 62, spread = 72, swing = 0, right = 0.15 }, LA = { raise = 84, spread = 52, swing = 0, right = -0.15 }, RL = leg(-18, -12, 2), LL = leg(6, 32, 3),
	}
	local dizzy: Pose = {
		T = { lean = 8, twist = -12, tilt = -7, up = -0.38 }, H = { nod = -6, turn = -14, tilt = -15 }, RA = { raise = 36, spread = 44, swing = 20 }, LA = { raise = 22, spread = 54, swing = 10 },
		RL = leg(10, -14, 2), LL = leg(-10, 14, 2),
	}
	Own.colorado_golpeado = { len = 28, loop = false, hit = nil, hold = nil, leads = { H = -2, RA = -2, LA = -3 }, keys = {
		{ f = 0, p = slap }, { f = 5, p = over(slap, { T = { lean = -20, twist = 30, tilt = 9, forward = -0.5, up = -0.27 } }) }, { f = 16, p = dizzy }, { f = 28, p = GUARD },
	} }
	local bow = {
		T = { lean = -36, twist = 16, tilt = 6, forward = -0.85, up = -0.4 }, H = { nod = -34, turn = -16, tilt = 10 },
		RA = { raise = 128, spread = 48, swing = 0, right = 0.2, up = 0.2 }, LA = { raise = 112, spread = 62, swing = 0, right = -0.2, up = 0.2 }, RL = leg(-20, -10, 4), LL = leg(-6, 42, 6),
	}
	local reel: Pose = {
		T = { lean = 22, twist = -26, tilt = -10, forward = 0.2, up = -0.6 }, H = { nod = 6, turn = 20, tilt = -16 }, RA = { raise = 20, spread = 70, swing = 0 }, LA = { raise = 64, spread = 40, swing = 30 },
		RL = leg(12, -34, 3), LL = leg(-14, 24, 4),
	}
	Own.colorado_golpe_forte = { len = 56, loop = false, hit = nil, hold = nil, leads = { H = -3, RA = -3, LA = -2 }, keys = {
		{ f = 0, p = bow }, { f = 7, p = over(bow, { T = { lean = -40, twist = 18, tilt = 7, forward = -0.95, up = -0.44 } }) }, { f = 20, p = reel },
		{ f = 34, p = over(reel, { T = { lean = 4, twist = 8, tilt = 9, up = -0.35 }, H = { nod = -4, turn = -10, tilt = 14 }, RA = { raise = 58, spread = 46, swing = 20 }, LA = { raise = 24, spread = 62, swing = 0 } }) },
		{ f = 56, p = GUARD },
	} }
	-- thrown: swims in the air
	local function swim(k: number): Pose
		return {
			T = { lean = -34 + k * 6, twist = k * 16, tilt = k * 6, forward = -0.3 }, H = { nod = -18, turn = -k * 18, tilt = k * 8 },
			RA = { raise = 118 + k * 52, spread = 40, swing = 0, up = 0.3, right = 0.1 }, LA = { raise = 118 - k * 52, spread = 40, swing = 0, up = 0.3, right = -0.1 },
			RL = { raise = 44 - k * 34, spread = 14, forward = 0.2, up = 0.4 }, LL = { raise = 44 + k * 34, spread = 14, forward = 0.2, up = 0.4 },
		}
	end
	Own.colorado_nocaute = { len = 34, loop = true, hit = nil, hold = nil, leads = { H = -2 }, keys = {
		{ f = 0, p = swim(1) }, { f = 17, p = swim(-1) }, { f = 34, p = swim(1) },
	} }
end

-- The end of a match: points at the sky, fists on the hips, one hop for himself -------------------------------
do
	local fistL: Entry = { raise = -14, spread = -36, swing = 6, up = -0.18, right = -0.64 }
	local fistR: Entry = { raise = -14, spread = -36, swing = 6, up = -0.18, right = 0.64 }
	local sky: Pose = {
		T = { lean = -14, twist = 16, tilt = -4, up = 0 }, H = { nod = 20, turn = -16 }, RA = { raise = 166, spread = 14, swing = 0, up = 0.45 }, LA = fistL,
		RL = leg(-22, -12, 13), LL = leg(20, 9, 14),
	}
	local proud: Pose = { T = { lean = -11, twist = 0, up = 0 }, H = { nod = 15, turn = 0 }, RA = fistR, LA = fistL, RL = leg(-20, -4, 14), LL = leg(20, 4, 14) }
	local bend: Pose = {
		T = { lean = 16, up = -0.7 }, H = { nod = -4 }, RA = { raise = 44, spread = 14, swing = 40 }, LA = { raise = 44, spread = 14, swing = 40 }, RL = leg(-20, -28, 13), LL = leg(20, 28, 13),
	}
	local hop: Pose = {
		T = { lean = -10, up = 0.95 }, H = { nod = 16, tilt = 6 }, RA = { raise = 160, spread = 30, swing = 0, up = 0.35 }, LA = { raise = 160, spread = 30, swing = 0, up = 0.35 },
		RL = { raise = -34, spread = 16, up = 0.35 }, LL = { raise = 26, spread = 16, up = 0.3 },
	}
	Own.colorado_vitoria = { len = 330, loop = true, hit = nil, hold = nil, leads = { H = -4 }, keys = {
		{ f = 0, p = sky }, { f = 70, p = over(sky, { T = { lean = -17, twist = 18, tilt = -5, up = 0.03 }, H = { nod = 24, turn = -18, tilt = 4 } }) }, { f = 104, p = proud },
		{ f = 150, p = over(proud, { H = { nod = 12, turn = 32, tilt = 5 } }) }, { f = 190, p = over(proud, { H = { nod = 12, turn = -32, tilt = -5 } }) }, { f = 216, p = proud },
		{ f = 234, p = bend }, { f = 247, p = hop }, { f = 262, p = bend }, { f = 284, p = proud }, { f = 306, p = sky }, { f = 330, p = sky },
	} }
	-- beaten: "who, me?", then he drops (the body itself falls over with the physics)
	local who: Pose = {
		T = { lean = -8, up = 0 }, H = { nod = -12, tilt = 14 }, RA = { raise = 80, spread = 4, swing = 74, forward = 0.35, up = -0.2 }, LA = { raise = 46, spread = 74, swing = 0, right = -0.1 },
		RL = { raise = -4, spread = 4 }, LL = { raise = 8, spread = 4 },
	}
	local fling: Pose = {
		T = { lean = -20, tilt = 6 }, H = { nod = 26, turn = 22, tilt = -14 }, RA = { raise = 150, spread = 52, swing = 0, up = 0.3 }, LA = { raise = 140, spread = 64, swing = 0, up = 0.3 },
		RL = { raise = 26, spread = 18 }, LL = { raise = -12, spread = 18 },
	}
	local flat: Pose = {
		T = { lean = 0 }, H = { nod = 4, turn = 34, tilt = 6 }, RA = { raise = 24, spread = 82, swing = 0 }, LA = { raise = 10, spread = 88, swing = 0 }, RL = { raise = 6, spread = 24 }, LL = { raise = -4, spread = 22 },
	}
	Own.colorado_derrota = { len = 100, loop = false, hit = nil, hold = nil, leads = { H = -3 }, keys = {
		{ f = 0, p = who }, { f = 14, p = who }, { f = 34, p = fling }, { f = 60, p = flat }, { f = 76, p = over(flat, { RL = { raise = 34, spread = 24 }, H = { nod = 10, turn = 30, tilt = 6 } }) }, { f = 92, p = flat }, { f = 100, p = flat },
	} }
end

-- Anybody caught by the horn: every muscle locked in the middle of the fright --------------------------------
do
	local stiff: Pose = {
		T = { lean = -9, twist = 6 }, H = { nod = -9, turn = -5 }, RA = { raise = 50, spread = 46, swing = 24, up = 0.12 }, LA = { raise = 34, spread = 54, swing = 18, up = 0.12 },
		RL = { raise = 12, spread = 11, up = 0.1 }, LL = { raise = -9, spread = 11, up = 0.05 },
	}
	Own.paralisado = { len = 60, loop = true, hit = nil, hold = nil, leads = {}, keys = { { f = 0, p = stiff }, { f = 30, p = stiff }, { f = 60, p = stiff } } }
end

-- The moves drawn on the page
for id, clip in ColoradoMoveClips :: any do
	Own[id] = clip
end

return Own

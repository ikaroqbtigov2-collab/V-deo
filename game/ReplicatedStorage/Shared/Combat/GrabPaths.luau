--!strict
-- The way a held body goes while somebody lifts it, seen from the root of whoever holds it. The server says which path
-- (attribute GrabPath on the victim); every client moves the weld along it, the server only knows where it ends.
-- Keys: t seconds, y up, z behind (-: in front), pitch degrees: 90 = on the back, -270 the same after going right over.
-- turn = degrees around whoever holds, together with the pose that spins (Unbreakable's).

local GrabPaths = {}

export type Key = { t: number, x: number?, y: number, z: number, pitch: number, turn: number? }
export type Path = { pose: string, keys: { Key } }

local F = 1 / 60

GrabPaths.PATHS = {
	-- up over the head and down on the back, right in front
	hoist = {
		pose = "erguido",
		keys = {
			{ t = 0, y = 0, z = -2.9, pitch = 0 },
			{ t = 14 * F, y = -0.4, z = -2.8, pitch = 6 },
			{ t = 24 * F, y = 1.9, z = -2.5, pitch = 56 },
			{ t = 35 * F, y = 3.35, z = -0.2, pitch = 88 },
			{ t = 47 * F, y = 3.4, z = 0.4, pitch = 92 },
			{ t = 56 * F, y = -2.5, z = -3.3, pitch = 90 },
		},
	},
	-- pulled by the arm, over the shoulder, down behind
	capture = {
		pose = "erguido",
		keys = {
			{ t = 0, y = 0, z = -3, pitch = 0 },
			{ t = 6 * F, y = 0.1, z = -2.6, pitch = 0 },
			{ t = 17 * F, y = 1.2, z = -1.8, pitch = -26 },
			{ t = 25 * F, y = 3.6, z = -0.2, pitch = -110 },
			{ t = 30 * F, y = 2.2, z = 2.4, pitch = -188 },
			{ t = 34 * F, y = -2.5, z = 3.6, pitch = -270 },
		},
	},
	-- on the shoulder of somebody who runs
	shoulder = {
		pose = "levado",
		keys = {
			{ t = 0, y = 0, z = -2.8, pitch = 0 },
			{ t = 9 * F, y = 1, z = -1.8, pitch = 0 },
		},
	},
	-- held by the chest, dragged along the street
	drag = {
		pose = "levado",
		keys = {
			{ t = 0, y = 0, z = -2.8, pitch = 0 },
			{ t = 9 * F, y = 0.3, z = -2.3, pitch = 24 },
		},
	},
	-- Unbreakable's. On the back, along the asphalt, under his arm
	scrape = {
		pose = "levado",
		keys = {
			{ t = 0, y = 0, z = -2.8, pitch = 0 },
			{ t = 6 * F, y = -1.5, z = -3.4, pitch = 52 },
			{ t = 11 * F, y = -2.4, z = -3.9, pitch = 84 },
		},
	},
	-- off the ground by the chest, into the fist
	yank = {
		pose = "levado",
		keys = {
			{ t = 0, y = -2.4, z = -3.9, pitch = 84 },
			{ t = 8 * F, y = -0.5, z = -3, pitch = 34 },
			{ t = 14 * F, y = 0.5, z = -3, pitch = 10 },
		},
	},
	-- once round at arm's length, the feet out, and up
	spin = {
		pose = "levado",
		keys = {
			{ t = 0, y = 0, z = -2.9, pitch = 0, turn = 0 },
			{ t = 6 * F, y = 0, z = -3.1, pitch = -10, turn = -26 },
			{ t = 16 * F, y = -0.2, z = -4, pitch = -58, turn = 150 },
			{ t = 25 * F, y = 0.2, z = -4, pitch = -52, turn = 322 },
			{ t = 30 * F, y = 2.6, z = -2.6, pitch = -16, turn = 372 },
		},
	},
	-- the same in the air, and down over the head
	spin_down = {
		pose = "levado",
		keys = {
			{ t = 0, y = 0.6, z = -2.9, pitch = 0, turn = 0 },
			{ t = 6 * F, y = 0.3, z = -3.1, pitch = -10, turn = -26 },
			{ t = 16 * F, y = 0.2, z = -4, pitch = -58, turn = 150 },
			{ t = 24 * F, y = 3.4, z = -1.6, pitch = -40, turn = 312 },
			{ t = 30 * F, y = -1.4, z = -3.7, pitch = 24, turn = 366 },
		},
	},
	-- in both hands, in flight
	clinch = {
		pose = "levado",
		keys = {
			{ t = 0, y = 0, z = -2.8, pitch = 0 },
			{ t = 9 * F, y = -0.5, z = -3.9, pitch = 46 },
		},
	},
	-- from there over the head and down at the street
	hurl = {
		pose = "levado",
		keys = {
			{ t = 0, y = -0.5, z = -3.9, pitch = 46 },
			{ t = 9 * F, y = 3.3, z = -0.4, pitch = 84 },
			{ t = 12 * F, y = 3.4, z = 0, pitch = 90 },
			{ t = 16 * F, y = -1, z = -3.7, pitch = 60 },
		},
	},
	-- by the collar, on the way up
	collar = {
		pose = "erguido",
		keys = {
			{ t = 0, y = 0, z = -2.8, pitch = 0 },
			{ t = 9 * F, y = 1.7, z = -2.3, pitch = -14 },
		},
	},
	-- Sinister's. The face in his right hand: round his side and down behind him, along the asphalt
	face = {
		pose = "sin_arrastado",
		keys = {
			{ t = 0, x = 0.4, y = -0.4, z = -3.4, pitch = 0, turn = 0 },
			{ t = 5 * F, x = -0.5, y = -0.9, z = -3.6, pitch = -34, turn = -58 },
			{ t = 13 * F, x = -1.75, y = -1.97, z = -2.24, pitch = -84, turn = -180 },
		},
	},
	-- the same in flight: they trail like a rag
	face_air = {
		pose = "sin_arrastado",
		keys = {
			{ t = 0, x = 0.4, y = -0.4, z = -3.4, pitch = 0, turn = 0 },
			{ t = 5 * F, x = -0.5, y = -0.9, z = -3.4, pitch = -30, turn = -58 },
			{ t = 13 * F, x = -1.75, y = -2, z = -1.8, pitch = -70, turn = -180 },
		},
	},
	-- from back there round to the front, feet out, and gone
	face_throw = {
		pose = "levado",
		keys = {
			{ t = 0, x = -1.75, y = -1.97, z = -2.4, pitch = -84, turn = -180 },
			{ t = 9 * F, x = -1.7, y = -1.65, z = -3.97, pitch = -80, turn = -90 },
			{ t = 14 * F, x = 0.35, y = -0.5, z = -4.7, pitch = -60, turn = 0 },
		},
	},
	-- or into what was in the way, the head first
	face_wall = {
		pose = "levado",
		keys = {
			{ t = 0, x = -1.75, y = -1.97, z = -2.4, pitch = -84, turn = -180 },
			{ t = 3 * F, x = -1.2, y = -1.4, z = -3.4, pitch = -50, turn = -80 },
			{ t = 6 * F, x = 0.1, y = -0.45, z = -4, pitch = -9, turn = 0 },
		},
	},
	-- by the throat, off the ground, at the end of one arm
	throat = {
		pose = "sin_suspenso",
		keys = {
			{ t = 0, x = 0.15, y = -0.05, z = -3.55, pitch = 0 },
			{ t = 20 * F, x = 0.32, y = 1.12, z = -3.36, pitch = -6 },
		},
	},
	-- from there over the head and down
	throat_down = {
		pose = "levado",
		keys = {
			{ t = 0, x = 0.35, y = 1.18, z = -3.26, pitch = -6 },
			{ t = 5 * F, x = 0.8, y = 3.1, z = -1.1, pitch = 34 },
			{ t = 9 * F, x = 1, y = 2.1, z = 1.8, pitch = 72 },
			{ t = 12 * F, x = 1, y = 2.34, z = 2.1, pitch = 92 },
			{ t = 16 * F, x = 0.35, y = -2.2, z = -2.2, pitch = 80 },
		},
	},
	-- under his knee: on the back, the chest beneath his fist
	pin = {
		pose = "levado",
		keys = {
			{ t = 0, y = 0, z = -2.9, pitch = 0 },
			{ t = 3 * F, y = -1.2, z = -2.6, pitch = 46 },
			{ t = 6 * F, y = -2.45, z = -1.9, pitch = 90 },
		},
	},
} :: { [string]: Path }

function GrabPaths.seconds(id: string): number
	local keys = GrabPaths.PATHS[id].keys
	return keys[#keys].t
end

-- Slope at a key: monotone, so nobody goes through the floor between two keys.
local function slope(a: number, b: number, c: number, ta: number, tb: number, tc: number): number
	local d0, d1 = (b - a) / (tb - ta), (c - b) / (tc - tb)
	if d0 * d1 <= 0 then
		return 0
	end
	return 2 * d0 * d1 / (d0 + d1)
end

-- Where the held body is, `t` seconds after it was taken.
function GrabPaths.at(id: string, t: number): CFrame
	local keys = GrabPaths.PATHS[id].keys
	local n = #keys
	t = math.clamp(t, 0, keys[n].t)
	local i = 1
	while i < n - 1 and t > keys[i + 1].t do
		i += 1
	end
	local a, b = keys[i], keys[i + 1]
	local before, after = keys[i - 1], keys[i + 2]
	local span = b.t - a.t
	local u = (t - a.t) / span
	local u2, u3 = u * u, u * u * u
	local function value(name: string): number
		local va, vb = (a :: any)[name] or 0, (b :: any)[name] or 0
		local ma = if before then slope((before :: any)[name] or 0, va, vb, before.t, a.t, b.t) else 0
		local mb = if after then slope(va, vb, (after :: any)[name] or 0, a.t, b.t, after.t) else (vb - va) / span -- lands at full speed
		return (2 * u3 - 3 * u2 + 1) * va + (u3 - 2 * u2 + u) * span * ma + (3 * u2 - 2 * u3) * vb + (u3 - u2) * span * mb
	end
	return CFrame.Angles(0, math.rad(value("turn")), 0) * CFrame.new(value("x"), value("y"), value("z")) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.rad(value("pitch")), 0, 0)
end

return GrabPaths

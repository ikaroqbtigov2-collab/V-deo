--!strict
-- The emote "Edit", as functions of the time alone: where the camera is, which picture is on its way in, what is in the
-- hands, the cloth in the wind and the hearts. A port of docs/animacoes/edit.js (EditSpec compares the two); the shots
-- themselves are data (EditShots). Lengths are studs, the dancer stands at 0 looking at -z. Nothing here makes instances.

local EditShots = require(script.Parent:WaitForChild("EditShots"))

local EditScript = {}

export type Camera = { a: number, up: number, d: number, roll: number, pan: number, p: Vector3 }
export type Next = { shot: number, kind: string, w: number }
export type Picture = { shot: number, zoom: number, pan: number, next: Next? }
export type Cloth = { hold: number, grow: number, away: number, far: number }
export type Bit = { kind: string, x: number, y: number, z: number, size: number, turn: number, color: number, long: number }

EditScript.SECONDS = EditShots.SECONDS
EditScript.FOV = EditShots.FOV
EditScript.SHOTS = EditShots.SHOTS
local SHOTS: { EditShots.Shot } = EditShots.SHOTS
local PROPS: { EditShots.Prop } = EditShots.PROPS
local LENGTH: number = EditShots.SECONDS
local IN, OUT = 0.26, 0.13 -- seconds a push or a whip takes to arrive and to leave

-- the pinks of the hearts, from the light one in the sparkle to the dark one of the outline
EditScript.PINK = { Color3.fromRGB(180, 58, 151), Color3.fromRGB(198, 90, 169), Color3.fromRGB(160, 44, 132), Color3.fromRGB(217, 140, 192), Color3.new(1, 1, 1) }

local function sec(beat: number, sixths: number?): number
	return EditShots.FIRST + (beat + (sixths or 0) / 6) * EditShots.BEAT
end
EditScript.sec = sec

local function mix(x: number, y: number, s: number): number
	return x + (y - x) * s
end

local function smooth(s: number): number
	local k = math.clamp(s, 0, 1)
	return k * k * (3 - 2 * k)
end

local function settle(s: number): number
	return 1 - (1 - math.clamp(s, 0, 1)) ^ 3
end

-- Seconds into the round, from seconds since the emote began.
function EditScript.round(elapsed: number): number
	return math.max(elapsed, 0) % LENGTH
end

-- Camera ---------------------------------------------------------------------------------------------

function EditScript.shotAt(t: number): number
	local i = #SHOTS
	while i > 1 and SHOTS[i].t > t + 1e-6 do
		i -= 1
	end
	return i
end

-- Where shot i puts the camera at t. `pan` = degrees it is turned off its point, sideways.
function EditScript.place(i: number, t: number): Camera
	local s, after = SHOTS[i], SHOTS[i + 1]
	local till = if after then after.t else LENGTH
	local w = math.clamp((t - s.t) / (till - s.t), 0, 1)
	local k = if s.ease then smooth(w) else w
	local c: Camera = {
		a = mix(s.from.a, s.to.a, k),
		up = mix(s.from.up, s.to.up, k),
		d = mix(s.from.d, s.to.d, k),
		roll = mix(s.from.roll, s.to.roll, k),
		pan = 0,
		p = s.from.p:Lerp(s.to.p, k),
	}
	local arrive = 1 - settle((t - s.t) / IN)
	local leave = math.clamp(1 - (till - t) / OUT, 0, 1) ^ 2
	if s.by == "push" then
		c.d *= 1 + s.y * arrive
	elseif s.by == "whip" then
		c.pan -= s.x * arrive
	end
	if after and after.by == "push" then
		c.d *= 1 - after.x * leave
	elseif after and after.by == "whip" then
		c.pan += after.x * leave
	end
	return c
end

-- What the screen shows at t. zoom and pan = how much the picture moves in a thirtieth of a second (blur); next = the
-- picture on its way in, w from 0 to 1.
function EditScript.picture(t: number): Picture
	local i = EditScript.shotAt(t)
	local after = SHOTS[i + 1]
	local before = EditScript.place(i, math.max(SHOTS[i].t, t - 1 / 60))
	local later = EditScript.place(i, math.min((if after then after.t else LENGTH) - 1e-4, t + 1 / 60))
	local zoom = later.d / before.d - 1
	local out: Picture = { shot = i, zoom = if math.abs(zoom) < 0.02 then 0 else zoom, pan = later.pan - before.pan, next = nil }
	if after and (after.by == "window" or after.by == "rise" or after.by == "sides") and t > after.t - after.x then
		out.next = { shot = i + 1, kind = after.by, w = smooth((t - after.t + after.x) / after.x) }
	end
	return out
end

-- In the hands ---------------------------------------------------------------------------------------

function EditScript.props(t: number): { EditShots.Prop }
	local out = {}
	for _, p in PROPS do
		if t >= p.from and t < p.to then
			table.insert(out, p)
		end
	end
	return out
end

-- The cloth: held by the two hands behind the head, blowing back; let go, it folds up and leaves.
-- hold = still in the hands; grow 0..1; away = seconds since it left; far = seconds of the last look at it (-1 before).
local TAKE, GO, GONE = sec(12, -1.4), sec(14, 2.4), sec(16, -0.4)

function EditScript.cloth(t: number): Cloth?
	if t < TAKE or t > GONE then
		return nil
	end
	return {
		hold = 1 - smooth((t - GO) / 0.12),
		grow = smooth((t - TAKE) / 0.26),
		away = math.max(0, t - GO),
		far = if t < sec(15) then -1 else t - sec(15),
	}
end

-- A point of it: u along (0 = at the hands), v across (0 = right hand, 1 = left hand).
function EditScript.clothPoint(c: Cloth, u: number, v: number, t: number, right: Vector3, left: Vector3): Vector3
	local sin = math.sin
	if c.far >= 0 then
		local x, y = u - 0.5, v - 0.5
		local s = 0.72 - c.far * 0.35
		local flap = sin(t * 15 + u * 4) * 0.45 * math.abs(x) * 2
		return Vector3.new(sin(t * 4) * 0.25 + y * 0.5 * s, 5.75 + c.far * 2.1 + sin(t * 6) * 0.12 + (flap + x * 0.5 - y * 0.7) * s, -3.9 - c.far * 2.6 + (x * 1.7 + y * 0.4) * s)
	end
	local long = 12.5 * c.grow * mix(0.55, 1, c.hold)
	local tall = (0.5 + 3.4 * math.sqrt(u) * (1 - 0.25 * u)) * c.grow
	local side = right:Lerp(left, v)
	local wave = sin(u * 7 - t * 11 + v * 1.4) * 0.85 * u + sin(u * 15 - t * 17 + v * 3) * 0.24 * u
	local fold = (sin(v * 15 + u * 5 - t * 6) * 0.34 + sin(v * 26 - u * 9) * 0.1) * math.min(1, u * 3)
	return Vector3.new(
		side.X * (1 - 0.8 * u) + wave * 0.8 + fold + (v - 0.5) * u * 0.8,
		side.Y + (0.5 - v) * tall + u * u * 2.2 * c.grow + wave * 0.55 + c.away * 5,
		side.Z + 0.35 + u * long + c.away * 15
	)
end

-- Hearts, dots and sparkles --------------------------------------------------------------------------
-- x across, y up, z toward the camera, seen from the shot's own side.

local function curve(a: number): (number, number)
	return math.sin(a) ^ 3, (13 * math.cos(a) - 5 * math.cos(2 * a) - 2 * math.cos(3 * a) - math.cos(4 * a)) / 16
end

local function rnd(i: number): number
	local s = math.sin(i * 127.1 + 11.7) * 43758.5453
	return s - math.floor(s)
end
EditScript.rnd = rnd

local RING = 40
local CHAINS = { { 0, 30, 0.95, -1.2 }, { 0.3, 26, 0.7, -2.2 }, { 0.58, 24, 0.6, -3 } } -- late, how many, size, depth
local PUFFS = { { sec(9, 1), 1.0, 3.85, 2.5, 6, 200, 0 }, { sec(15, 2.4), 0, 4.4, 0, 5, 260, 1.1 }, { sec(25, 3.4), 1.35, 4.75, 1.1, 8, 300, 0.25 } }

-- Fills `out` (reused from frame to frame) and says how many of them count. `share` (0 to 1) thins the crowd.
function EditScript.bits(t: number, out: { Bit }, share: number?): number
	local n = 0
	local keep = share or 1
	local function add(kind: string, x: number, y: number, z: number, size: number, turn: number, color: number, long: number)
		if size <= 0.01 then
			return
		end
		n += 1
		local b = out[n]
		if b == nil then
			b = {} :: any
			out[n] = b
		end
		b.kind, b.x, b.y, b.z, b.size, b.turn, b.color, b.long = kind, x, y, z, size, turn, color, long
	end

	-- drawn round the hands at the end of a turn and whole at the start of the next
	local first = sec(0)
	local draw = if t > LENGTH - 0.36 then smooth((t - LENGTH + 0.36) / 0.3) elseif t < first then 1 else 0
	for i = 0, math.ceil(RING * draw) - 1 do
		local x, y = curve(i / RING * math.pi * 2)
		local x2, y2 = curve((i + 1) / RING * math.pi * 2)
		local R = 1.02
		local turn = math.deg(math.atan2(y2 - y, x2 - x))
		local long = math.sqrt((x2 - x) ^ 2 + (y2 - y) ^ 2) * R
		add("dash", (x + x2) / 2 * R, 3.45 + (y + y2) / 2 * R, 2.7, 0.17, turn, 1, long + 0.09)
		add("dash", (x + x2) / 2 * R, 3.45 + (y + y2) / 2 * R, 2.72, 0.055, turn, 4, long + 0.03)
	end

	-- then it opens: a chain of hearts that keeps growing until it leaves the picture, and one more behind it
	local s = t - first
	if s > 0 and t < sec(2) then
		for c, chain in CHAINS do
			local w = s - chain[1]
			if w <= 0 or (c == 3 and keep < 0.6) then
				continue
			end
			local count = if keep < 1 then math.ceil(chain[2] * math.max(keep, 0.6) / 2) * 2 else chain[2]
			local R = mix(0.7, 2.75, settle(w / 0.3)) + math.max(0, w - 0.16) * 3.1
			local near = math.min(1, w / 0.12)
			for i = 0, count - 1 do
				local x, y = curve((i + 0.5) / count * math.pi * 2)
				local color = if c > 1 then 2 + (i + count) % 3 elseif i % 3 == 0 then 3 else i % 3
				add("heart", x * R, 3.35 + y * R, chain[4] - i % 2 * 0.05, chain[3] * near * mix(1, 1.25, math.min(1, w)) * (if i % 2 == 1 then 1 else 0.86), -x * 16, color, 0)
			end
		end
	end

	-- loose hearts and sparkles while it is open
	if t > 0.4 and t < sec(2) then
		for i = 0, 25 do
			local life = (t - 0.4 - rnd(i) * 0.25) / 0.95
			if life <= 0 or life >= 1 or (keep < 1 and i % 2 == 1) then
				continue
			end
			local x = (if i % 2 == 1 then 1 else -1) * (1.7 + rnd(i + 40) * 4.2)
			local y = 1.2 + rnd(i + 80) * 4.6 + life * 0.9
			if i < 14 then
				local big = math.sin(math.min(1, life * 1.25) * math.pi * 0.8)
				add("heart", x, y, -0.6 - rnd(i + 9) * 1.6, (0.34 + rnd(i + 3) * 0.4) * big, (if i % 2 == 1 then 12 else -12) + life * 10, i % 4 + 1, 0)
			else
				add("spark", x * 0.9, y, -0.4, (0.8 + rnd(i) * 1.1) * math.sin(life * math.pi), 0, 5, 0)
			end
		end
	end

	-- from the open hand, after the kiss, and from the wink
	for _, p in PUFFS do
		local from, x, y, z, count, seed, way = p[1], p[2], p[3], p[4], p[5], p[6], p[7]
		if t < from or t > from + 1.3 then
			continue
		end
		for i = 0, count - 1 do
			local life = (t - from - i * 0.045) / (0.62 + rnd(seed + i) * 0.2)
			if life <= 0 or life >= 1 then
				continue
			end
			local a = mix(-0.9, 0.9, (i + 0.5) / count) + way
			local far = settle(life) * (1.1 + rnd(seed + i + 30) * 0.9)
			add("heart", x + math.sin(a) * far, y + math.cos(a) * far * 0.9, z, (0.16 + rnd(seed + i + 60) * 0.14) * math.sin(math.min(1, life * 1.15) * math.pi * 0.87), math.sin(a) * 24, (seed + i) % 4 + 1, 0)
		end
	end
	return n
end

return EditScript

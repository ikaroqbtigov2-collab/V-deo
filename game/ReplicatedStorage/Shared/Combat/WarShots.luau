--!strict
-- The takes of "Guerra bot" (WarCamController): where the camera stands, what it looks at and with which lens, from where
-- the two fighters are. Pure; tested. Nothing is recorded or prepared: every frame is worked out from the fight as it is.
-- What makes it read like a film and not like a drone:
--   * the camera keeps to one side of the line between the two for as long as the fight lasts (nobody swaps sides on a cut)
--   * the same take never comes twice in a row, and what comes next follows from the fight (close, far, fast, just hit)
--   * inside a take it moves slowly and evenly, or stands and turns; only the cut is sudden
--
--   orbit     slow arc around the two            low       from the ground, looking up
--   shoulder  over one's shoulder at the other   long      far away, long lens, from one spot
--   wide      from above the roofs, closing in   close     one of them, chest up (after a hard blow)
--   chase     behind a flier                     flyby     waits on its way and turns as it goes past
--   hunt      ahead of one, seeing the face      fall      a building coming down
--   above     straight over them, when nothing else has a clear view

local WarShots = {}

export type Subject = { pos: Vector3, vel: Vector3, heading: Vector3 } -- heading: flat, where it goes or looks
export type Scene = {
	a: Subject,
	b: Subject?,
	line: Vector3, -- flat, from a to b, slow to turn
	aspect: number, -- width / height of the screen
}
export type Shot = {
	kind: string,
	seconds: number,
	side: number, -- 1 | -1: of the line
	lead: string, -- "a" | "b": the one it is about
	at: Vector3?, -- takes that stand still: where
	box: { min: Vector3, max: Vector3 }?, -- "fall"
}
export type View = {
	dist: number, -- between the two; math.huge alone
	speed: number, -- the faster one's
	hit: number, -- seconds since a hard blow
	last: string?,
	before: string?, -- the one before the last
}

local UP = Vector3.yAxis
local SECONDS: { [string]: { number } } = {
	orbit = { 4, 6 }, low = { 3, 4.4 }, shoulder = { 3, 4.6 }, long = { 3.4, 5 }, wide = { 3.4, 4.6 }, close = { 1.8, 2.5 },
	chase = { 3.4, 5 }, flyby = { 2.2, 2.8 }, hunt = { 2.6, 3.8 }, fall = { 4.4, 4.4 }, above = { 2.5, 3 },
}
WarShots.Seconds = SECONDS
WarShots.STILL = { long = true, flyby = true, fall = true } :: { [string]: boolean } -- the camera stands on one spot
WarShots.PAIR = { orbit = true, low = true, shoulder = true, long = true, wide = true, above = true } :: { [string]: boolean } -- both must be seen
WarShots.NEAR = 34
WarShots.FAR = 110 -- farther apart than this one of them is shown, not both
WarShots.FAST = 45

-- What fits this moment, best first. The order is drawn, with the better ones more likely.
function WarShots.deck(v: View, rng: Random): { string }
	local fast = v.speed > WarShots.FAST
	local w: { [string]: number }
	if v.dist < WarShots.NEAR then
		w = { orbit = 3, low = 3, shoulder = 2.4, long = 1.6, wide = 0.7, close = if v.hit < 1 then 5 else 0.8 }
	elseif v.dist < WarShots.FAR then
		w = { shoulder = 3, long = 3, wide = 1.6, low = 1, hunt = 0.8, chase = if fast then 3 else 0, flyby = if fast then 2.6 else 0 }
	else
		w = { hunt = 3, chase = if fast then 4 else 1, flyby = if fast then 3 else 0, close = 0.8 }
	end
	if v.last then
		w[v.last] = nil
	end
	if v.before and w[v.before] then
		w[v.before] *= 0.35
	end
	local out: { { any } } = {}
	for kind, weight in w do
		if weight > 0 then
			table.insert(out, { kind, 0, weight })
		end
	end
	table.sort(out, function(x, y) -- the same draw for the same seed
		return x[1] < y[1]
	end)
	for _, e in out do
		e[2] = rng:NextNumber() ^ (1 / e[3])
	end
	table.sort(out, function(x, y)
		return x[2] > y[2]
	end)
	local kinds = {}
	for _, e in out do
		table.insert(kinds, e[1])
	end
	return kinds
end

-- How far away both fit in the picture: `flat` studs apart across it and `tall` studs in height.
local function fit(flat: number, tall: number, fov: number, aspect: number): number
	local k = math.tan(math.rad(fov) / 2)
	return math.max((flat / 2 + 4) / (k * aspect), (tall / 2 + 4) / k)
end
WarShots.fit = fit

local function lens(flat: number, tall: number, dist: number, aspect: number, lo: number, hi: number): number
	local k = math.max((flat / 2 + 5) / (dist * aspect), (tall / 2 + 4.5) / dist)
	return math.clamp(math.deg(math.atan(k)) * 2, lo, hi)
end

local function flatten(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function pick(shot: Shot, s: Scene): (Subject, Subject)
	local b = s.b or { pos = s.a.pos + s.a.heading * 5, vel = s.a.vel, heading = s.a.heading }
	if shot.lead == "b" then
		return b, s.a
	end
	return s.a, b
end

local function dirOf(who: Subject): Vector3
	return if who.vel.Magnitude > 14 then who.vel.Unit else who.heading
end

-- A take of this kind that begins now.
function WarShots.new(kind: string, s: Scene, side: number, lead: string, rng: Random, box: { min: Vector3, max: Vector3 }?): Shot
	local range = SECONDS[kind]
	local shot: Shot = { kind = kind, seconds = rng:NextNumber(range[1], range[2]), side = side, lead = lead, at = nil, box = box }
	local one, other = pick(shot, s)
	local out = s.line:Cross(UP) * side
	local middle = (one.pos + other.pos) / 2
	if kind == "long" then
		local flat = flatten(other.pos - one.pos).Magnitude
		local far = math.max(1, (flat / 2 + 8) / (s.aspect * 0.4 * 66)) -- a phone standing sees less to the sides
		shot.at = middle + out * rng:NextNumber(66, 92) * far + s.line * rng:NextNumber(-22, 22) + Vector3.new(0, rng:NextNumber(4, 15), 0)
	elseif kind == "flyby" then
		local dir = dirOf(one)
		local across = flatten(dir):Cross(UP)
		across = if across.Magnitude > 0.05 then across.Unit else out
		if across:Dot(out) < 0 then
			across = -across
		end
		shot.at = one.pos + one.vel * rng:NextNumber(0.9, 1.2) + across * rng:NextNumber(9, 13) + Vector3.new(0, rng:NextNumber(-3, 4), 0)
	elseif kind == "fall" and box then
		local c, size = (box.min + box.max) / 2, box.max - box.min
		local to = flatten(middle - c)
		to = if to.Magnitude > 8 then to.Unit else out
		local from = math.max(size.X, size.Z) / 2 + 48 + size.Y * 0.35
		shot.at = Vector3.new(c.X, box.min.Y + math.min(6 + size.Y * 0.3, 34), c.Z) + to * from
	end
	return shot
end

-- The camera of a take, `t` seconds in: where it is, what it looks at, and the lens (vertical field of view).
function WarShots.frame(shot: Shot, s: Scene, t: number): (Vector3, Vector3, number)
	local one, other = pick(shot, s)
	local line, side = s.line, shot.side
	local out = line:Cross(UP) * side
	local middle = (one.pos + other.pos) / 2
	local gap = other.pos - one.pos
	local flat, tall = flatten(gap).Magnitude, math.abs(gap.Y)
	local kind = shot.kind
	if kind == "orbit" then
		local fov = 46
		local r = math.max(fit(flat, tall, fov, s.aspect) + flat * 0.34, 11) + 1.5 -- on the arc one of them comes closer
		local around = CFrame.fromAxisAngle(UP, side * (-0.5 + 0.2 * t))
		return middle + around:VectorToWorldSpace(out) * r + Vector3.new(0, 1.4 + r * 0.14, 0), middle + Vector3.new(0, 0.6, 0), fov
	elseif kind == "low" then
		local fov = 54
		local r = math.max(fit(flat, tall, fov, s.aspect) + tall * 0.6, 9) + 1
		local eye = middle + out * r + line * (t * 1.1 - 1.8)
		return Vector3.new(eye.X, math.min(one.pos.Y, other.pos.Y) - 1.9, eye.Z), middle + Vector3.new(0, 1.7, 0), fov
	elseif kind == "shoulder" then
		local narrow = math.clamp(s.aspect / 1.6, 0.42, 1)
		local to = if flat > 3 then gap.Unit else (if shot.lead == "b" then -line else line)
		local back = if flat > 60 then 8.5 else 6.5
		local eye = one.pos - to * (back + (1 - narrow) * 3) + out * (if flat < 16 then 4.4 else 2.7) * narrow + Vector3.new(0, 2.1 + (1 - narrow), 0)
		return eye + out * t * 0.12, one.pos:Lerp(other.pos, if flat < 16 then 0.6 else 0.8) + Vector3.new(0, 0.7, 0), if flat > 60 then 36 else 48
	elseif kind == "long" then
		local at = shot.at :: Vector3
		local r = (at - middle).Magnitude
		return at, middle + Vector3.new(0, 0.4, 0), lens(flat, tall, r, s.aspect, 8, 44)
	elseif kind == "wide" then
		local fov = 50
		local r = fit(flat, tall, fov, s.aspect) + 36 - t * 2.6
		return middle + out * r * 0.82 + line * 6 + Vector3.new(0, r * 0.57, 0), middle, fov
	elseif kind == "above" then
		return middle + Vector3.new(0, fit(flat, tall, 52, s.aspect) + 16, 0) + out * 12, middle, 52
	elseif kind == "close" then
		local fov = 38
		local k = math.tan(math.rad(fov) / 2)
		local r = math.max(2.9 / k, 2.5 / (k * s.aspect)) - t * 0.35
		local to = if shot.lead == "b" then -line else line
		local dir = (out + to * 0.42).Unit
		return one.pos + dir * r + Vector3.new(0, 0.9, 0), one.pos + Vector3.new(0, 0.8, 0), fov
	elseif kind == "chase" then
		local dir, speed = dirOf(one), one.vel.Magnitude
		local across = flatten(dir):Cross(UP)
		across = if across.Magnitude > 0.05 then across.Unit else out
		local eye = one.pos - dir * (11 + math.min(speed, 260) * 0.03) + across * 2.4 * side + Vector3.new(0, 3.3, 0)
		return eye, one.pos + dir * (16 + math.min(speed, 260) * 0.12), math.clamp(62 + speed * 0.09, 62, 82)
	elseif kind == "flyby" then
		local at = shot.at :: Vector3
		return at, one.pos + one.vel * 0.04, lens(6, 5, math.max((at - one.pos).Magnitude, 6), s.aspect, 26, 64)
	elseif kind == "hunt" then
		local dir = dirOf(one)
		local across = flatten(dir):Cross(UP)
		across = if across.Magnitude > 0.05 then across.Unit else out
		local wide = math.max(1, 1.2 / s.aspect)
		return one.pos + dir * (11.5 * wide - t * 0.4) + across * 4.2 * side + Vector3.new(0, 1.2, 0), one.pos + Vector3.new(0, 0.6, 0), 46
	end
	-- fall: the eyes come down with it
	local at, box = shot.at :: Vector3, shot.box :: { min: Vector3, max: Vector3 }
	local c, h = (box.min + box.max) / 2, box.max.Y - box.min.Y
	local x = math.clamp((t - 0.5) / 3, 0, 1)
	x = x * x * (3 - 2 * x)
	local r = (at - c).Magnitude
	return at, Vector3.new(c.X, box.min.Y + h * (0.62 - 0.34 * x), c.Z), lens(math.max(box.max.X - box.min.X, box.max.Z - box.min.Z), h, r, s.aspect, 30, 74)
end

-- Following somebody without lag and without jitter: the filtered place moves on by itself at the filtered speed, and is
-- drawn to the real one. (Critically damped: it never swings past.)
function WarShots.follow(s: Subject, pos: Vector3, look: Vector3, dt: number)
	if dt <= 0 then
		return
	end
	local guess = s.pos + s.vel * dt
	local miss = pos - guess
	if miss.Magnitude > 60 then -- a new body somewhere else
		s.pos, s.vel = pos, Vector3.zero
		return
	end
	local w = 11
	s.pos = guess + miss * (1 - math.exp(-2 * w * dt))
	s.vel += miss * w * w * dt
	local go = flatten(s.vel)
	local want = if go.Magnitude > 12 then go.Unit else flatten(look)
	if want.Magnitude > 0.1 then
		s.heading = WarShots.turn(s.heading, want.Unit, dt, 3.5)
	end
end

-- One flat direction towards another, the short way round.
function WarShots.turn(from: Vector3, to: Vector3, dt: number, rate: number): Vector3
	local angle = math.atan2(from:Cross(to).Y, from:Dot(to))
	return CFrame.fromAxisAngle(UP, angle * (1 - math.exp(-rate * dt))):VectorToWorldSpace(from).Unit
end

return WarShots

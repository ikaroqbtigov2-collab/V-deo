--!strict
-- The web as physics: he hangs from a point and gravity does the rest (docs/animacoes/teia.js, the page he tried it on).
-- Pure sums, no Instances: WebController brings the rays and moves the own body, WebLine (server) reads the limits, the
-- tests swing a body of their own. Studs and seconds; the body is a point at the middle of the chest, feet 3 under it.

local WebRules = {}

WebRules.WEB = {
	gravity = 118, -- in the air (the city's own 196 throws him about too fast to steer)
	range = 135, near = 12, other = 18, -- how far a web reaches, the least it is worth, and what the other hand's side is worth
	steer = 46, -- studs/s² the stick gives along the swing: enough to turn it, not to climb it
	reel = 44, pay = 40, tidy = 26, -- studs/s: pulling the line in, letting it out, taking up what hangs loose
	clear = 8, lift = 64, -- the lowest point of a swing stays this far over the street; the line shortens this fast to manage it
	middle = 0.92, -- how much of the sideways distance to a wall the turning point gives up: a swing goes along the street, not into it
	pause = 0.16, -- s between one web and the next
	top = 165, drag = 0.035, hop = 26, keep = 1.04, -- letting go: a little up, a little more speed
	air = 44, airTop = 62, fall = 140, -- without a web
	turn = 2.9, brake = 95, -- rad/s his way bends towards the stick with no line (the speed stays), studs/s² pulling back takes off
	cone = 13, -- degrees round the aim in which the web goes for a body instead of a wall
	least = 9, -- a point must be this much higher than he is
}

-- On a variant. hold = seconds a line lasts; tug = what each dash of theirs takes off it, blow = each punch they throw, hurt = each one that
-- lands on him; body = seconds on their back; close = studs from which he holds on with the hands; pause = until the next one
WebRules.TIE = { hold = 6.5, tug = 1.6, blow = 0.35, hurt = 1.1, body = 4.2, close = 6.4, lose = 9, pause = 1.6, slack = 25, breakKnock = 40 }

-- His five blows from there (page: twice the fist, the shin, both webs on the neck, the somersault), then he jumps off.
WebRules.HANG = {
	{ pose = "WebHang1", contact = 0.117, wait = 0.367, damage = 5 },
	{ pose = "WebHang2", contact = 0.117, wait = 0.367, damage = 5 },
	{ pose = "WebHang3", contact = 0.167, wait = 0.417, damage = 7 },
	{ pose = "WebHang4", contact = 0.233, wait = 0.483, damage = 8 },
	{ pose = "WebHang5", contact = 0.3, wait = 0.55, damage = 12 },
}
WebRules.JUMP = { out = 34, up = 34 } -- off their back

-- The flying kick out of a swing: the line pulls, the foot arrives first.
WebRules.KICK = { range = 75, cone = 0.55, least = 95, more = 25, most = 170, seconds = 1.1, reach = 5.6, damage = 13, bySpeed = 7, stun = 0.95, knock = 88, lift = 10, back = 26, up = 40, again = 3.2, after = 1.2 }

export type Hit = { at: Vector3, normal: Vector3, far: number }
export type Ray = (from: Vector3, dir: Vector3, far: number) -> Hit?
export type Line = { at: Vector3, stuck: Vector3, normal: Vector3, long: number, age: number, hand: number, tied: boolean, drift: Vector3, pull: number }
export type Body = { p: Vector3, v: Vector3, line: Line?, rest: number, side: number }
export type Go = { move: Vector3, reel: boolean?, pay: boolean? }

local W = WebRules.WEB
local UPS, TURNS = { 64, 54, 44, 34, 24 }, { 6, 16, 28, 42, 60 }

function WebRules.body(p: Vector3): Body
	return { p = p, v = Vector3.zero, line = nil, rest = 0, side = 1 }
end

-- Which way he is going: the stick, and at speed also what he already has.
function WebRules.heading(move: Vector3, v: Vector3, look: Vector3): Vector3
	local flat, speed = Vector3.new(v.X, 0, v.Z), Vector3.new(v.X, 0, v.Z).Magnitude
	local away = if move.Magnitude > 0.2 then move.Unit else Vector3.new(look.X, 0, look.Z)
	away = if away.Magnitude > 1e-3 then away.Unit else Vector3.zAxis
	if speed > 24 then
		away = away * 0.45 + flat / speed * 0.55
	end
	return if away.Magnitude > 1e-3 then away.Unit else flat / math.max(speed, 1)
end

-- Where the next web goes. What he points at comes first; otherwise the best corner ahead of him, one side and then the other.
function WebRules.anchor(ray: Ray, p: Vector3, aim: Vector3, heading: Vector3, side: number): Hit?
	local from = p + Vector3.new(0, 1.5, 0)
	local best: Hit?, most = nil, -math.huge
	local function look(hit: Hit?, more: number)
		if hit == nil or hit.far < W.near or hit.at.Y - p.Y < W.least then
			return
		end
		local d = hit.at - p
		local ahead = d.X * heading.X + d.Z * heading.Z
		local across = math.abs(d.X * -heading.Z + d.Z * heading.X)
		local s = more + math.min(d.Y, 60) * 0.5 + math.clamp(ahead, -40, 60) * 0.8 - across * 0.45 - math.abs(hit.far - 66) * 0.3
		if s > most then
			most, best = s, hit
		end
	end
	look(ray(from, aim, W.range), 34)
	for _, up in UPS do
		local rise = math.rad(up)
		for _, turn in TURNS do
			for _, k in { side, -side } do
				local a = math.rad(turn) * k
				local c, s = math.cos(a), math.sin(a)
				local way = Vector3.new(heading.X * c + heading.Z * s, 0, heading.Z * c - heading.X * s)
				look(ray(from, way * math.cos(rise) + Vector3.new(0, math.sin(rise), 0), W.range), if k == side then W.other else 0)
			end
		end
	end
	return best
end

-- Is this body on the aim? Returns how many radians off (nil: not within the cone or the range).
function WebRules.off(p: Vector3, aim: Vector3, at: Vector3): number?
	local d = at - p
	local far = d.Magnitude
	if far > W.range or far < 4 then
		return nil
	end
	local off = math.acos(math.clamp(d.Unit:Dot(aim), -1, 1)) - math.atan2(2.5, far)
	return if off < math.rad(W.cone) then off else nil
end

-- heading: where he is going (nil on a body: the point rides on them).
function WebRules.shoot(b: Body, hit: Hit, heading: Vector3?): boolean
	if b.rest > 0 then
		return false
	end
	local at = hit.at
	if heading then
		local across = ((at.X - b.p.X) * -heading.Z + (at.Z - b.p.Z) * heading.X) * W.middle
		at -= Vector3.new(-heading.Z, 0, heading.X) * across
	end
	local far = (b.p - at).Magnitude
	if far > W.range + 10 then
		return false
	end
	b.line = { at = at, stuck = hit.at, normal = hit.normal, long = far, age = 0, hand = b.side, tied = heading == nil, drift = Vector3.zero, pull = 0 }
	b.side = -b.side
	return true
end

-- What he was doing he goes on doing.
function WebRules.letGo(b: Body, hop: boolean?)
	if b.line == nil then
		return
	end
	b.line = nil
	b.rest = W.pause
	if hop then
		b.v = b.v * W.keep + Vector3.new(0, W.hop, 0)
	end
end

-- Falling with no line he curves: the way he goes turns to where the stick points, whatever the speed. Pulled right back, he slows down too.
function WebRules.bend(v: Vector3, to: Vector3, how: number, dt: number): Vector3
	local speed = math.sqrt(v.X * v.X + v.Z * v.Z)
	if speed < 1 then
		return v
	end
	local off = math.atan2(v.Z * to.X - v.X * to.Z, v.X * to.X + v.Z * to.Z)
	local back = math.clamp((math.abs(off) - 1.7) / 1.1, 0, 1)
	local now = math.max(speed - W.brake * back * how * dt, math.min(speed, 12))
	local a = math.sign(off) * math.min(math.abs(off), W.turn * how * dt)
	local c, s, k = math.cos(a), math.sin(a), now / speed
	return Vector3.new((v.X * c + v.Z * s) * k, v.Y, (v.Z * c - v.X * s) * k)
end

-- One small step (WebRules.advance cuts a frame into these). floor = the height of the street under him.
function WebRules.step(b: Body, go: Go, floor: number, dt: number)
	b.rest = math.max(0, b.rest - dt)
	local l = b.line
	local push = Vector3.new(go.move.X, 0, go.move.Z)
	if l then
		local r = b.p - l.at
		local n = if r.Magnitude > 1e-3 then r.Unit else -Vector3.yAxis
		push = (push - n * push:Dot(n)) * W.steer
	else -- no faster than a run and a half by himself, but nothing he brought with him is taken away: it only bends
		local d = push.Magnitude
		if d > 0.1 then
			b.v = WebRules.bend(b.v, push, math.min(d, 1), dt)
		end
		local along = if d > 0 then b.v:Dot(push) / d else 0
		push *= if along < W.airTop then W.air else 0
	end
	b.v += (push - Vector3.new(0, W.gravity, 0)) * dt
	b.v *= math.exp(-dt * (W.drag + math.max(0, b.v.Magnitude - W.top) * 0.06))
	if l == nil then
		b.v = Vector3.new(b.v.X, math.max(b.v.Y, -W.fall), b.v.Z)
	else
		l.age += dt
		local r = b.p - l.at
		local far = r.Magnitude
		local n = if far > 1e-3 then r.Unit else -Vector3.yAxis
		local before = l.long
		local lift = math.max(W.lift, -b.v.Y * 0.9) -- falling fast, the line takes him in faster
		if go.reel then
			l.long -= W.reel * dt
		elseif go.pay then
			l.long += W.pay * dt
		elseif far < l.long - 0.5 then
			l.long = math.max(far, l.long - W.tidy * dt)
		end
		local low = l.at.Y - floor - 3 - W.clear
		if not l.tied and l.long > low and low > W.near then
			l.long = math.max(low, l.long - lift * dt)
		end
		l.long = math.clamp(l.long, if l.tied then 3.4 else W.near * 0.7, W.range)
		l.pull = 0
		if far >= l.long then -- taut: only the part of the speed along the line is touched, so the swing keeps what it has
			local out = (b.v - l.drift):Dot(n)
			local most = math.max((l.long - before) / dt, -lift) + (l.long - far) * 9
			if out > most then
				b.v += n * (most - out)
				l.pull = math.min(1, (out - most) / dt / 320)
			end
			if l.tied then -- close in he does not whirl round them for ever
				b.v = l.drift + (b.v - l.drift) * math.exp(-dt * (if go.reel then 1.6 else 0.35))
			end
		end
	end
	b.p += b.v * dt
end

local STEP = 1 / 120
function WebRules.advance(b: Body, go: Go, floor: number, dt: number)
	local n = math.clamp(math.ceil(dt / STEP), 1, 12)
	for _ = 1, n do
		WebRules.step(b, go, floor, dt / n)
	end
end

-- The frame of the swing clip (60 long, 30 = straight under the point): how far along the arc he is.
function WebRules.frame(p: Vector3, at: Vector3, look: Vector3): number
	local r = p - at
	return 30 + 30 * math.clamp((r.X * look.X + r.Z * look.Z) / math.max(r.Magnitude, 1) / 0.8, -1, 1)
end

function WebRules.kickSpeed(speed: number): number
	return math.clamp(speed + WebRules.KICK.more, WebRules.KICK.least, WebRules.KICK.most)
end
-- The faster he comes the more it hurts.
function WebRules.kickDamage(speed: number): number
	local K = WebRules.KICK
	return K.damage + K.bySpeed * math.clamp((speed - K.least) / (K.most - K.least), 0, 1)
end

return WebRules

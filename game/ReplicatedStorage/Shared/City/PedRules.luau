--!strict
-- Where every person of the city is and what they are doing, pure and the same on every machine.
--
-- Their routine: each one walks a loop of their own (once around the block, or across the street and around the next one
-- too), with stops (a shop window, the phone, a chat with whoever they walk with), crossing only while that street's
-- traffic is on red. Position = a lookup by Workspace:GetServerTimeNow(), like TrafficRules, so it costs no network.
--
-- What the clock cannot know is a State the server decides and sends (PedMind thinks, PedestrianService sends): a plan,
-- which is a list of steps (startled, runs there, hides, peeks, walks back), or a dead body. A plan costs one message,
-- however long it is; when it ends they are back in their routine. An Extra is a person outside the loops: the driver
-- thrown out of a car, or the civilian a variant threw off a rooftop.

local CityLayout = require(script.Parent.CityLayout)
local PedKit = require(script.Parent.PedKit)
local TrafficRules = require(script.Parent.TrafficRules)
local DrivePose = require(script.Parent.Parent:WaitForChild("Combat"):WaitForChild("DrivePose"))
local CityConfig = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("CityConfig"))

local CFG = CityConfig.Pedestrians

local PedRules = {}

export type Key = { t: number, s: number, pose: string, turn: number }
export type Route = {
	points: { Vector3 }, sums: { number }, length: number, -- the loop, studs
	crossings: { { from: number, to: number, axis: string } }, -- in studs along it
	keys: { Key }, period: number, phase: number,
	look: PedKit.Look, off: number, -- 0..1: their own rhythm
	inner: number, -- studs away from the kerb: those who go one way leave room for those who come the other
	behind: number, -- studs behind the friend they walk with
}
-- One thing they do. `points`: they go through them (a "hit" is thrown to its only one); without, they stay and face `yaw`.
export type Step = { act: string, seconds: number, yaw: number, points: { Vector3 } }
export type State = {
	kind: string, -- "plan" | "down" (dead) | "back"
	at: number,
	pos: Vector3, -- the root when it began
	shift: number, -- the clock of their routine from then on
	life: number, -- how many times somebody else took this place (another look)
	bones: number, -- what is broken (BONES), added up
	stay: boolean, -- the last step goes on until the server says something else
	steps: { Step },
	push: Vector3, far: number, drop: number, -- the way they are thrown
}
-- `pull`: the car a thief drags them out of (DrivePose.pulled), before the first step of their own.
-- `kind`: of the vehicle they come out of; nil = a car. `state`: what happened to them after that. `gone`: when they fade.
export type Extra = { look: PedKit.Look, at: number, points: { Vector3 }, state: State?, pull: CFrame?, kind: string?, gone: number? }

PedRules.BONES = { LeftArm = 1, RightArm = 2, LeftLeg = 4, RightLeg = 8, Ribs = 16, Head = 32 }
-- What a step can be, in the order it travels in; and how fast the ones that go somewhere are.
PedRules.ACTS = {
	"walk", "hurry", "run", "limp", "crawl", "sneak", "hit", "lie", "writhe", "rise", "sit", "look", "startle", "hide", "peek", "cower", "film",
	"help", "call", "stand", "phone", "talk",
}
PedRules.SPEED = { walk = CFG.WalkSpeed, hurry = 8, run = CFG.RunSpeed, limp = 2.7, crawl = 1.6, sneak = 3.4 } :: { [string]: number }
PedRules.EXTRAS = 100000 -- their ids start here
PedRules.FADE = 0.8
local ID = 64
local ACROSS = 12 -- of a block's people, how many walk two blocks (three for each side)
local PAIRS = 18 -- of the others, those up to this number walk two by two
local N = CityLayout.N
local COLS = 2 * N + 1
local SIDES = { Vector3.new(1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1) }

local function inside(i: number, j: number): boolean
	return math.abs(i) <= N and math.abs(j) <= N
end

function PedRules.idOf(i: number, j: number, n: number): number
	return ((j + N) * COLS + i + N) * ID + n
end

local function homeOf(id: number): (number, number, number)
	local cell = math.floor(id / ID)
	return cell % COLS - N, math.floor(cell / COLS) - N, id % ID
end

-- The crosswalks cars turn into: whoever crosses there has the light, and so does the car. Nobody's loop uses them.
local turned: { [string]: boolean }? = nil
local function carsTurnInto(at: Vector3): boolean
	local known = turned
	if known == nil then
		known = {}
		for _, route in CityLayout.Routes do
			local corners = CityLayout.routeCorners(route)
			for k, c in corners do
				local out = (corners[k % #corners + 1] - c).Unit
				known[`{math.floor((c.X + out.X * 17) / 8 + 0.5)},{math.floor((c.Z + out.Z * 17) / 8 + 0.5)}`] = true
			end
		end
		turned = known
	end
	return (known :: any)[`{math.floor(at.X / 8 + 0.5)},{math.floor(at.Z / 8 + 0.5)}`] == true
end

-- The block a person also visits, when they are one of those who cross.
local function visits(i: number, j: number, n: number): Vector3?
	local side = SIDES[(n - 1) % 4 + 1]
	if n > ACROSS or not inside(i + side.X, j + side.Z) then
		return nil
	end
	local street = CityLayout.blockCenter(i, j) + side * (CityLayout.BLOCK / 2)
	local along = Vector3.new(-side.Z, 0, side.X) * (CityLayout.BLOCK / 2 - 17)
	return if carsTurnInto(street + along) or carsTurnInto(street - along) then nil else side
end

function PedRules.groundY(pos: Vector3): number
	local i, j = CityLayout.blockAt(pos)
	local c = CityLayout.blockCenter(i, j)
	local edge = (CityLayout.BLOCK - CityLayout.STREET) / 2
	return if math.abs(pos.X - c.X) <= edge and math.abs(pos.Z - c.Z) <= edge then CityLayout.SIDEWALK_TOP else CityLayout.ROAD_TOP
end

local function loopOf(i: number, j: number, n: number, rng: Random): ({ Vector3 }, string?, number)
	local c = CityLayout.blockCenter(i, j)
	local half = CityLayout.SIDEWALK_LINE + rng:NextNumber(-0.4, 0.2) -- between the benches and the lamp posts
	local flip = if rng:NextNumber() < 0.5 then 1 else -1
	local side = visits(i, j, n)
	local u = side or SIDES[rng:NextInteger(1, 4)]
	local v = Vector3.new(-u.Z, 0, u.X) * flip
	local points = { c + (u - v) * half, c + (-u - v) * half, c + (-u + v) * half, c + (u + v) * half }
	if side == nil then
		return points, nil, if flip == 1 then 1.6 else 0
	end
	local far = c + u * CityLayout.BLOCK
	for _, corner in { v - u, u + v, u - v, -u - v } do
		table.insert(points, far + corner * half)
	end
	return points, if u.X ~= 0 then "NS" else "EW", if flip == 1 then 1.6 else 0
end

local routes: { [number]: Route } = {}

function PedRules.route(id: number): Route
	local known = routes[id]
	if known then
		return known
	end
	local i, j, n = homeOf(id)
	local rng = Random.new(CityLayout.seed(i, j) * ID + n)
	if n > ACROSS and n <= PAIRS and n % 2 == 0 then -- with a friend: the same walk, a step behind and to the side
		local friend = PedRules.route(id - 1)
		local keys = {}
		for k, key in friend.keys do
			keys[k] = { t = key.t, s = key.s, pose = key.pose, turn = if key.pose == "talk" then 0.35 else key.turn }
		end
		local with = table.clone(friend)
		with.keys, with.look, with.off, with.behind = keys, PedKit.randomLook(rng), rng:NextNumber(), 2.7
		with.inner = friend.inner + (if friend.inner > 0 then -1.5 else 1.5)
		routes[id] = with
		return with
	end
	local friends = n > ACROSS and n <= PAIRS
	local points, axis, inner = loopOf(i, j, n, rng)
	local speed = CFG.WalkSpeed * rng:NextNumber(0.88, 1.12)
	local sums, length = { 0 }, 0
	for k = 1, #points do
		length += (points[k % #points + 1] - points[k]).Magnitude
		sums[k + 1] = length
	end
	local crossings = {}
	if axis then
		table.insert(crossings, { from = sums[4], to = sums[5], axis = axis })
		table.insert(crossings, { from = sums[8], to = sums[9], axis = axis })
	end
	-- what interrupts the walk, in order
	type Halt = { s: number, seconds: number, pose: string, turn: number, crossing: any }
	local halts: { Halt } = {}
	for _, c in crossings do -- waiting for the light, one behind the other
		table.insert(halts, { s = c.from - 1 - 2.3 * rng:NextInteger(0, 2), seconds = 0, pose = "stand", turn = 0, crossing = c })
	end
	for _ = 1, rng:NextInteger(2, if axis then 5 else 4) do
		local k = rng:NextInteger(1, #points)
		local s = sums[k] + rng:NextNumber(12, 200)
		local free = s < sums[k + 1] - 12 and (axis == nil or k % 4 ~= 0) -- never in the middle of the street
		for _, h in halts do
			free = free and math.abs(h.s - s) > 6
		end
		if free then
			table.insert(halts, {
				s = s, seconds = rng:NextNumber(CFG.PauseSeconds[1], CFG.PauseSeconds[2]) * 2, turn = rng:NextInteger(-1, 1) * 1.4,
				pose = "", crossing = nil,
			})
			local h, mood = halts[#halts], rng:NextNumber()
			h.pose = if friends then "talk" elseif mood < 0.3 then "phone" elseif mood < 0.6 then "window" elseif mood < 0.8 then "look" else "stand"
			if friends then
				h.seconds *= 2.5
				h.turn = 2.75 -- back to the one who walks with them
			end
		end
	end
	table.sort(halts, function(a, b)
		return a.s < b.s
	end)
	local keys: { Key } = { { t = 0, s = 0, pose = "walk", turn = 0 } }
	local t, s = 0, 0
	for _, h in halts do
		t += (h.s - s) / speed
		s = h.s
		local seconds = h.seconds
		if h.crossing then
			local need = (h.crossing.to - s) / speed + 1
			while TrafficRules.light(axis :: string, t + seconds) ~= "Red" or TrafficRules.waitForGreen(axis :: string, t + seconds) < need do
				seconds += 0.25
			end
		end
		if seconds > 0 then
			table.insert(keys, { t = t, s = s, pose = h.pose, turn = h.turn })
			t += seconds
			table.insert(keys, { t = t, s = s, pose = "walk", turn = 0 })
		end
	end
	t += (length - s) / speed
	local period = t
	if axis then -- the lights have to be the same on every lap
		period = math.ceil((t + 0.1) / TrafficRules.CYCLE) * TrafficRules.CYCLE
		table.insert(keys, { t = t, s = length, pose = "phone", turn = 0 })
	end
	table.insert(keys, { t = period, s = length, pose = "walk", turn = 0 })
	local route: Route = {
		points = points, sums = sums, length = length, crossings = crossings, keys = keys, period = period,
		phase = if axis then rng:NextInteger(0, 40) * TrafficRules.CYCLE else rng:NextNumber(0, period),
		look = PedKit.randomLook(rng), off = rng:NextNumber(), inner = inner, behind = 0,
	}
	routes[id] = route
	return route
end

-- From 0 to `length` in `span` seconds, gathering speed for `up` of them and slowing down for the last `down`.
local function ease(t: number, span: number, length: number, up: number, down: number): number
	local v = length / math.max(span - (up + down) / 2, 1e-6)
	if t < up then
		return v * t * t / (2 * up)
	elseif t > span - down then
		return length - v * (span - t) * (span - t) / (2 * down)
	end
	return v * (t - up / 2)
end
local GATHER = 0.5 -- seconds to walk at full pace

-- Along the loop at a moment of its clock: studs, pose and which way they turn while standing.
local function sample(r: Route, clock: number): (number, string, number)
	local u = clock % r.period
	local keys = r.keys
	local lo, hi = 1, #keys
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if keys[mid].t <= u then
			lo = mid
		else
			hi = mid
		end
	end
	local a, b = keys[lo], keys[hi]
	local span = b.t - a.t
	if b.s == a.s or span <= 0 then
		return a.s, a.pose, a.turn
	end
	local up = if lo > 1 then math.min(GATHER, span / 2) else 0 -- the first key is the end of the last lap
	local down = if b.pose ~= "walk" then math.min(GATHER, span / 2) else 0
	return a.s + ease(u - a.t, span, b.s - a.s, up, down), a.pose, a.turn
end

-- The clock's moment at which they walk past `s`.
local function clockAt(r: Route, s: number): number
	s %= r.length
	for k = 1, #r.keys - 1 do
		local a, b = r.keys[k], r.keys[k + 1]
		if b.s > a.s and s <= b.s then
			local lo, hi = a.t, b.t
			for _ = 1, 22 do
				local mid = (lo + hi) / 2
				if sample(r, mid) < s and mid < r.period then
					lo = mid
				else
					hi = mid
				end
			end
			return math.min(hi, r.period - 1e-6)
		end
	end
	return 0
end

local function pointAt(r: Route, s: number): Vector3
	s %= r.length
	for k, p in r.points do
		local from, to = r.sums[k], r.sums[k + 1]
		if s < to then
			return p:Lerp(r.points[k % #r.points + 1], (s - from) / (to - from))
		end
	end
	return r.points[1]
end

-- Bus stops take the kerb half of the sidewalk: people pass between their back and the building.
local BEHIND = 106.1 -- from the middle of the block
local stopsOf: { [string]: { Vector3 } }? = nil

local function pastStops(mid: Vector3, i: number, j: number): Vector3
	local known = stopsOf
	if known == nil then
		known = {}
		for _, s in TrafficRules.busStops() do
			local si, sj = CityLayout.blockAt(s.pos)
			local key = `{si},{sj}`
			known[key] = known[key] or {}
			table.insert(known[key], s.pos)
		end
		stopsOf = known
	end
	for _, p in known[`{i},{j}`] or {} do
		local c = CityLayout.blockCenter(i, j)
		local out = p - c
		local side = if math.abs(out.X) > math.abs(out.Z) then Vector3.new(math.sign(out.X), 0, 0) else Vector3.new(0, 0, math.sign(out.Z))
		local lateral = (mid - c):Dot(side)
		local off = (mid - p) * Vector3.new(1, 0, 1)
		local k = math.clamp((14 - (off - side * off:Dot(side)).Magnitude) / 7, 0, 1)
		if k > 0 and lateral > BEHIND then
			mid -= side * ((lateral - BEHIND) * k * k * (3 - 2 * k))
		end
	end
	return mid
end

-- Root position and facing at `s`: corners are rounded, the kerb is a step and not a jump, and nobody walks along a ruler.
function PedRules.place(r: Route, s: number, way: number): (Vector3, Vector3)
	s -= r.behind
	local a, b = pointAt(r, s - 2), pointAt(r, s + 2)
	local y = (PedRules.groundY(pointAt(r, s - 0.6)) + PedRules.groundY(pointAt(r, s + 0.6))) / 2 + PedKit.FEET
	local mid, dir = (a + b) / 2, (b - a) * way
	dir = Vector3.new(dir.X, 0, dir.Z)
	local i, j = CityLayout.blockAt(mid)
	local x, z = mid.X - i * CityLayout.BLOCK, mid.Z - j * CityLayout.BLOCK
	local along = math.min(math.abs(x), math.abs(z))
	local k = math.clamp((72 - along) / 14, 0, 1) -- the benches and newsstands are near the corners
	if k > 0 and math.max(math.abs(x), math.abs(z)) < CityLayout.SIDEWALK_LINE + 2 then
		local drift = 0.5 * math.sin(s / 17 + r.off * 6.3) + 0.3 * math.sin(s / 7.3 + r.off * 19)
		local shift = (math.max(r.inner, 0) + drift) * k * k * (3 - 2 * k)
		mid -= if math.abs(x) > math.abs(z) then Vector3.new(math.sign(x) * shift, 0, 0) else Vector3.new(0, 0, math.sign(z) * shift)
	end
	mid = pastStops(mid, i, j)
	return Vector3.new(mid.X, y, mid.Z), if dir.Magnitude > 0.01 then dir.Unit else Vector3.zAxis
end

-- Plans ---------------------------------------------------------------------------------------------------

local function facing(yaw: number): Vector3
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

function PedRules.yawTo(from: Vector3, to: Vector3): number
	return math.atan2(from.X - to.X, from.Z - to.Z)
end

local function standing(at: Vector3): Vector3
	return Vector3.new(at.X, PedRules.groundY(at) + PedKit.FEET, at.Z)
end
PedRules.standing = standing

local RAMP = 0.4

-- Going from `from` through `points`: how long it takes.
function PedRules.go(act: string, from: Vector3, points: { Vector3 }, pace: number?): Step
	local length, last = 0, from
	for _, p in points do
		length += ((p - last) * Vector3.new(1, 0, 1)).Magnitude
		last = p
	end
	return { act = act, seconds = length / (PedRules.SPEED[act] * (pace or 1)) + RAMP, yaw = 0, points = points }
end

function PedRules.stop(act: string, seconds: number, yaw: number): Step
	return { act = act, seconds = seconds, yaw = yaw, points = {} }
end

-- The place `d` studs along the way from `from` through `points`.
local function through(from: Vector3, points: { Vector3 }, d: number): Vector3
	local last = from
	for _, p in points do
		local leg = (p - last) * Vector3.new(1, 0, 1)
		local length = leg.Magnitude
		if d <= length then
			return if length > 1e-4 then last + leg * (d / length) else last
		end
		d -= length
		last = p
	end
	return last
end

function PedRules.seconds(st: State): number
	local all = 0
	for _, step in st.steps do
		all += step.seconds
	end
	return all
end

-- Where a plan has them: root, facing, act, studs along the way (or 0), seconds of this step. nil: it is over.
function PedRules.planAt(st: State, now: number): (Vector3?, Vector3, string, number, number)
	local t = math.max(now - st.at, 0)
	local at = st.pos
	local look = Vector3.zAxis
	for k, step in st.steps do
		local moves = PedRules.SPEED[step.act] ~= nil and #step.points > 0
		if t < step.seconds or (st.stay and k == #st.steps) then
			if not moves then
				return at, facing(step.yaw), step.act, 0, t
			end
			local length, last = 0, at
			for _, p in step.points do
				length += ((p - last) * Vector3.new(1, 0, 1)).Magnitude
				last = p
			end
			local ramp = math.min(RAMP, step.seconds / 2)
			local d = ease(math.min(t, step.seconds), step.seconds, length, ramp, ramp)
			local soft = math.min(1.6, d, length - d) -- round corners
			local a, b = through(at, step.points, d - soft), through(at, step.points, d + soft)
			local ahead = through(at, step.points, math.min(d + 0.8, length)) - through(at, step.points, math.max(d - 0.8, 0))
			local mid = (a + b) / 2
			local i, j = CityLayout.blockAt(mid)
			if soft > 0.8 then
				mid = pastStops(mid, i, j)
			end
			local y = (PedRules.groundY(a) + PedRules.groundY(b)) / 2 + PedKit.FEET
			ahead = Vector3.new(ahead.X, 0, ahead.Z)
			return Vector3.new(mid.X, y, mid.Z), if ahead.Magnitude > 0.01 then ahead.Unit else look, step.act, d, t
		end
		t -= step.seconds
		if #step.points > 0 then
			at = standing(step.points[#step.points])
		end
		look = facing(step.yaw)
	end
	return nil, look, "", 0, t
end

-- Where a person is. Returns the root position, the facing, what they do (a pose of the routine, one of ACTS, "down" or
-- "gone"), studs along their way and seconds since that began.
function PedRules.where(id: number, st: State?, now: number): (Vector3, Vector3, string, number, number)
	local since = if st then now - st.at else 0
	if st and st.kind == "down" then
		return st.pos, -st.push, if since < PedRules.lasts(st.drop) then "down" else "gone", 0, since
	elseif st and st.kind == "plan" then
		local pos, dir, act, along, t = PedRules.planAt(st, now)
		if pos then
			return pos, dir, act, along, t
		end
	end
	local r = PedRules.route(id)
	local s, pose, turn = sample(r, now + (if st then st.shift else r.phase))
	local pos, dir = PedRules.place(r, s, 1)
	if pose == "window" then -- the building is beside the sidewalk
		local i, j = CityLayout.blockAt(pos)
		local c = CityLayout.blockCenter(i, j) - pos
		dir = if math.abs(c.X) > math.abs(c.Z) then Vector3.new(math.sign(c.X), 0, 0) else Vector3.new(0, 0, math.sign(c.Z))
	elseif turn ~= 0 then
		dir = CFrame.fromAxisAngle(Vector3.yAxis, turn):VectorToWorldSpace(dir)
	end
	return pos, dir, pose, s, since
end

-- In their routine right now (no plan, or it is over)?
function PedRules.free(st: State?, now: number): boolean
	return st == nil or st.kind == "back" or (st.kind == "plan" and not st.stay and now - st.at > PedRules.seconds(st))
end

-- Seconds from the blow until the body is gone.
function PedRules.lasts(drop: number): number
	return PedKit.air(drop) - PedKit.AIR + CFG.LieSeconds + PedRules.FADE
end

function PedRules.lookOf(id: number, st: State?): PedKit.Look
	local life = if st then st.life else 0
	return if life == 0 then PedRules.route(id).look else PedKit.lookOf(`{id}-{life}`)
end

-- The closest place of their own loop on the block `pos` is on. nil: their loop does not go there.
function PedRules.nearest(id: number, pos: Vector3): number?
	local r = PedRules.route(id)
	local i, j = CityLayout.blockAt(pos)
	local best, s = math.huge, nil
	for k, p in r.points do
		local q = r.points[k % #r.points + 1]
		local way = q - p
		local length = way.Magnitude
		local d = math.clamp((pos - p):Dot(way) / length, 2.5, length - 2.5)
		local at = p + way * (d / length)
		local ai, aj = CityLayout.blockAt(at)
		local gap = ((at - pos) * Vector3.new(1, 0, 1)).Magnitude
		if gap < best and ai == i and aj == j then
			local crossing = false
			for _, c in r.crossings do
				crossing = crossing or (r.sums[k] + d > c.from - 6 and r.sums[k] + d < c.to + 6)
			end
			if not crossing then
				best, s = gap, r.sums[k] + d
			end
		end
	end
	return s
end

-- Ends a plan at `s` of their loop: adds the wait that makes their clock meet the lights again.
function PedRules.resume(id: number, st: State, s: number)
	local r = PedRules.route(id)
	local over = st.at + PedRules.seconds(st)
	local clock = clockAt(r, s)
	if #r.crossings > 0 then
		local wait = (clock - over) % TrafficRules.CYCLE
		local _, dir = PedRules.place(r, s, 1)
		table.insert(st.steps, PedRules.stop(if r.off < 0.5 then "phone" else "look", wait, math.atan2(-dir.X, -dir.Z)))
		over += wait
	end
	st.stay = false
	st.shift = (clock - over) % r.period
end

-- Dead where they stand (or fly).
function PedRules.fall(id: number, st: State?, now: number, push: Vector3, far: number, drop: number): State?
	local pos, _, mode = PedRules.where(id, st, now)
	if mode == "down" or mode == "gone" then
		return nil
	end
	return {
		kind = "down", at = now, pos = pos, shift = if st then st.shift else PedRules.route(id).phase, life = if st then st.life else 0,
		bones = 0, stay = false, steps = {}, push = push, far = far, drop = drop,
	}
end

-- Somebody else, on the same loop.
function PedRules.replace(st: State, now: number): State
	return {
		kind = "back", at = now, pos = Vector3.zero, shift = st.shift, life = st.life + 1, bones = 0, stay = false, steps = {},
		push = Vector3.zAxis, far = 0, drop = 0,
	}
end

-- The ids of everyone whose loop comes within `radius` of `center`.
function PedRules.ids(center: Vector3, radius: number): { number }
	local B = CityLayout.BLOCK
	local list: { number } = {}
	local seen: { [number]: boolean } = {}
	local function add(id: number)
		if not seen[id] then
			seen[id] = true
			table.insert(list, id)
		end
	end
	for i = math.floor((center.X - radius) / B + 0.5), math.floor((center.X + radius) / B + 0.5) do
		for j = math.floor((center.Z - radius) / B + 0.5), math.floor((center.Z + radius) / B + 0.5) do
			if not inside(i, j) then
				continue
			end
			for n = 1, CFG.PerBlock do
				add(PedRules.idOf(i, j, n))
			end
			for k, side in SIDES do -- the neighbours' people who walk around here too
				local hi, hj = i - side.X, j - side.Z
				if inside(hi, hj) then
					for n = k, math.min(ACROSS, CFG.PerBlock), 4 do
						add(PedRules.idOf(hi, hj, n))
					end
				end
			end
		end
	end
	return list
end

-- Everyone within `radius` of `center` (flat) right now. fn(id, pos, mode).
function PedRules.each(states: { [number]: State }, center: Vector3, radius: number, now: number, fn: (number, Vector3, string) -> ())
	for _, id in PedRules.ids(center, radius) do
		local pos, _, mode = PedRules.where(id, states[id], now)
		local dx, dz = pos.X - center.X, pos.Z - center.Z
		if dx * dx + dz * dz <= radius * radius then
			fn(id, pos, mode)
		end
	end
end

-- Extras ------------------------------------------------------------------------------------------------

local OUT = 0.42 -- seconds from the seat to the street

-- The driver leaves the car at `car` by the door on `side`, runs to the sidewalk and away along it. `pulled`: a thief at
-- the driver's door drags them out.
function PedRules.driver(look: PedKit.Look, car: CFrame, side: number, now: number, pulled: boolean?, kind: string?): Extra
	local function ground(at: Vector3): Vector3
		return Vector3.new(at.X, PedRules.groundY(at) + PedKit.FEET, at.Z)
	end
	local seat = DrivePose.of(kind)
	local big = seat ~= DrivePose.of("car")
	local door = seat.spot(side).Position
	local beside = if pulled then car * seat.SEAT * seat.pulled(seat.PULLED).T.Position else car * (if big then Vector3.new(door.X, 0, door.Z) else Vector3.new(side * 5.2, 0, 1.2))
	local from = if big then Vector3.new(side * 2.4, 0.8, seat.SEAT.Z) else Vector3.new(side * 1.2, 0.6, -0.4)
	local toward = beside + car.RightVector * side * 4
	local i, j = CityLayout.blockAt(toward)
	i, j = math.clamp(i, -N, N), math.clamp(j, -N, N)
	local c, line = CityLayout.blockCenter(i, j), CityLayout.SIDEWALK_LINE
	local dx, dz = toward.X - c.X, toward.Z - c.Z
	local goal, along
	if math.abs(dx) > math.abs(dz) then -- the closest side of the block
		goal = c + Vector3.new(math.sign(dx) * line, 0, math.clamp(dz, -line, line))
		along = Vector3.new(0, 0, if goal.Z > c.Z then -1 else 1) -- to the middle of the block: never into the next street
	else
		goal = c + Vector3.new(math.clamp(dx, -line, line), 0, math.sign(dz) * line)
		along = Vector3.new(if goal.X > c.X then -1 else 1, 0, 0)
	end
	return { look = look, at = now, pull = if pulled then car else nil, kind = kind, points = { car * from, ground(beside), ground(goal), ground(goal + along * 90) } }
end

local function outBy(ex: Extra): number
	return if ex.pull then DrivePose.of(ex.kind).PULLED else OUT
end

local function extraEnd(ex: Extra): number
	if ex.gone then
		return ex.gone
	end
	local st = ex.state
	if st then
		return if st.kind == "down" then st.at + PedRules.lasts(st.drop) elseif st.stay then math.huge else st.at + PedRules.seconds(st)
	end
	local length = 0
	for k = 2, #ex.points - 1 do
		length += (ex.points[k + 1] - ex.points[k]).Magnitude
	end
	return ex.at + outBy(ex) + length / CFG.RunSpeed
end
PedRules.extraEnd = extraEnd

-- Same answer as `where`; also "pull", while a thief has hold of them.
function PedRules.extraWhere(ex: Extra, now: number): (Vector3, Vector3, string, number, number)
	local st = ex.state
	if st then
		local over = now >= extraEnd(ex)
		if st.kind == "down" then
			return st.pos, -st.push, if over then "gone" else "down", 0, now - st.at
		end
		local pos, dir, act, along, t = PedRules.planAt(st, now)
		return pos or st.pos, dir, if over or pos == nil then "gone" else act, along, t
	end
	local t = math.max(now - ex.at, 0)
	local p = ex.points
	local out = outBy(ex)
	if ex.pull and t < out then
		local seat = DrivePose.of(ex.kind)
		local torso = ex.pull * seat.SEAT * seat.pulled(t).T
		local at, dir = torso.Position, Vector3.new(torso.LookVector.X, 0, torso.LookVector.Z)
		return Vector3.new(at.X, PedRules.groundY(at) + PedKit.FEET, at.Z), dir.Unit, "pull", 0, t
	end
	if t < out then
		local k = t / OUT
		local way = p[2] - p[1]
		return p[1]:Lerp(p[2], k * (2 - k)), Vector3.new(way.X, 0, way.Z).Unit, "run", 0, t
	end
	local s = (t - out) * CFG.RunSpeed
	local left = s
	for k = 2, #p - 1 do
		local way = p[k + 1] - p[k]
		if left <= way.Magnitude then
			local pos = p[k] + way.Unit * left
			local flat = Vector3.new(way.X, 0, way.Z)
			return Vector3.new(pos.X, PedRules.groundY(pos) + PedKit.FEET, pos.Z), if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis, "run", s, t
		end
		left -= way.Magnitude
	end
	return p[#p], Vector3.zAxis, "gone", s, t
end

-- On the wire: one buffer for everyone who changed.
local KINDS = { "plan", "down", "back" }

function PedRules.pack(list: { { id: number, st: State } }): buffer
	local size = 0
	for _, e in list do
		size += 53
		for _, step in e.st.steps do
			size += 10 + 8 * #step.points
		end
	end
	local b = buffer.create(size)
	local at = 0
	local function u8(v: number)
		buffer.writeu8(b, at, v)
		at += 1
	end
	local function f32(v: number)
		buffer.writef32(b, at, v)
		at += 4
	end
	for _, e in list do
		local st = e.st
		buffer.writeu32(b, at, e.id)
		buffer.writef64(b, at + 4, st.at)
		at += 12
		u8(table.find(KINDS, st.kind) :: number)
		u8(st.life % 256)
		u8(st.bones)
		u8(if st.stay then 1 else 0)
		for _, v in { st.pos.X, st.pos.Y, st.pos.Z, st.push.X, st.push.Z, st.far, st.drop } do
			f32(v)
		end
		buffer.writef64(b, at, st.shift)
		at += 8
		u8(#st.steps)
		for _, step in st.steps do
			u8(table.find(PedRules.ACTS, step.act) :: number)
			f32(step.seconds)
			f32(step.yaw)
			u8(#step.points)
			for _, p in step.points do
				f32(p.X)
				f32(p.Z)
			end
		end
	end
	return b
end

function PedRules.unpack(b: buffer, fn: (number, State) -> ())
	local at, size = 0, buffer.len(b)
	local function u8(): number
		at += 1
		return buffer.readu8(b, at - 1)
	end
	local function f32(): number
		at += 4
		return buffer.readf32(b, at - 4)
	end
	while at < size do
		local id, began = buffer.readu32(b, at), buffer.readf64(b, at + 4)
		at += 12
		local kind, life, bones, stay = KINDS[u8()], u8(), u8(), u8() == 1
		local pos = Vector3.new(f32(), f32(), f32())
		local push = Vector3.new(f32(), 0, f32())
		local far, drop = f32(), f32()
		local shift = buffer.readf64(b, at)
		at += 8
		local steps: { Step } = {}
		for k = 1, u8() do
			local step: Step = { act = PedRules.ACTS[u8()], seconds = f32(), yaw = f32(), points = {} }
			for n = 1, u8() do
				step.points[n] = Vector3.new(f32(), 0, f32())
			end
			steps[k] = step
		end
		fn(id, { kind = kind, at = began, pos = pos, shift = shift, life = life, bones = bones, stay = stay, steps = steps, push = push, far = far, drop = drop })
	end
end

return PedRules

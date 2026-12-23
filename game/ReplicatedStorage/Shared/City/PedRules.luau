--!strict
-- Where every person of the city is, pure and the same on every machine: each one walks a loop of their own (once
-- around the block, or across the street and around the next one too), with stops, crossing only while that street's
-- traffic is on red. Position = a lookup by Workspace:GetServerTimeNow(), like TrafficRules, so it costs no network.
--
-- What the clock cannot know is a State the server decides and sends (PedestrianService): somebody ran away from there
-- to here, or was struck down. An Extra is a person outside the loops: the driver thrown out of a car, or the civilian
-- a variant threw off a rooftop.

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
}
export type State = {
	kind: string, -- "run" | "down" | "back"
	at: number,
	s: number, -- studs along the loop when it began
	run: number, -- studs they run, negative = back the way they came
	rest: number, -- seconds they catch their breath after it
	shift: number, -- their clock from then on
	life: number, -- how many times somebody else took this place (another look)
	x: number, z: number, -- down: the way they are thrown
	far: number, drop: number,
}
export type Down = { at: number, x: number, z: number, far: number, drop: number, pos: Vector3 }
-- `pull`: the car a thief drags them out of (DrivePose.pulled), before the first step of their own.
-- `kind`: of the vehicle they come out of; nil = a car.
export type Extra = { look: PedKit.Look, at: number, points: { Vector3 }, down: Down?, pull: CFrame?, kind: string? }

PedRules.EXTRAS = 100000 -- their ids start here
PedRules.FADE = 0.8
local ID = 64
local ACROSS = 12 -- of a block's people, how many walk two blocks (three for each side)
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

-- The block a person also visits, when they are one of those who cross.
local function visits(i: number, j: number, n: number): Vector3?
	local side = SIDES[(n - 1) % 4 + 1]
	return if n <= ACROSS and inside(i + side.X, j + side.Z) then side else nil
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
		local free = s < sums[k + 1] - 12
		for _, h in halts do
			free = free and math.abs(h.s - s) > 6
		end
		if free then
			table.insert(halts, {
				s = s, seconds = rng:NextNumber(CFG.PauseSeconds[1], CFG.PauseSeconds[2]) * 2, turn = rng:NextInteger(-1, 1) * 1.4,
				pose = if rng:NextNumber() < 0.45 then "phone" else "stand", crossing = nil,
			})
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
		look = PedKit.randomLook(rng), off = rng:NextNumber(), inner = inner,
	}
	routes[id] = route
	return route
end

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
	return a.s + (b.s - a.s) * (if span > 0 then (u - a.t) / span else 0), a.pose, a.turn
end

-- The clock's moment at which they walk past `s`.
local function clockAt(r: Route, s: number): number
	s %= r.length
	for k = 1, #r.keys - 1 do
		local a, b = r.keys[k], r.keys[k + 1]
		if b.s > a.s and s <= b.s then
			return a.t + (b.t - a.t) * (s - a.s) / (b.s - a.s)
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

-- Root position and facing at `s`: corners are rounded and the kerb is a step, not a jump.
function PedRules.place(r: Route, s: number, way: number): (Vector3, Vector3)
	local a, b = pointAt(r, s - 0.9), pointAt(r, s + 0.9)
	local y = (PedRules.groundY(a) + PedRules.groundY(b)) / 2 + PedKit.FEET
	local mid, dir = (a + b) / 2, (b - a) * way
	dir = Vector3.new(dir.X, 0, dir.Z)
	local i, j = CityLayout.blockAt(mid)
	if r.inner > 0 then
		local x, z = mid.X - i * CityLayout.BLOCK, mid.Z - j * CityLayout.BLOCK
		local along = math.min(math.abs(x), math.abs(z))
		local k = math.clamp((72 - along) / 14, 0, 1) -- the benches and newsstands are near the corners
		if k > 0 and math.max(math.abs(x), math.abs(z)) < CityLayout.SIDEWALK_LINE + 2 then
			local shift = r.inner * k * k * (3 - 2 * k)
			mid -= if math.abs(x) > math.abs(z) then Vector3.new(math.sign(x) * shift, 0, 0) else Vector3.new(0, 0, math.sign(z) * shift)
		end
	end
	mid = pastStops(mid, i, j)
	return Vector3.new(mid.X, y, mid.Z), if dir.Magnitude > 0.01 then dir.Unit else Vector3.zAxis
end

-- Where a person is. Returns the root position, the facing, what they do ("walk", "stand", "phone", "run", "down",
-- "gone"), studs along the loop and seconds since the State began.
function PedRules.where(id: number, st: State?, now: number): (Vector3, Vector3, string, number, number)
	local r = PedRules.route(id)
	local shift = if st then st.shift else r.phase
	local since = if st then now - st.at else 0
	if st and st.kind == "down" then
		local pos = PedRules.place(r, st.s, 1)
		return pos, Vector3.new(-st.x, 0, -st.z), if since < PedRules.lasts(st.drop) then "down" else "gone", st.s, since
	elseif st and st.kind == "run" then
		local way = math.sign(st.run)
		local seconds = math.abs(st.run) / CFG.RunSpeed
		if since < seconds then
			local s = st.s + way * math.max(since, 0) * CFG.RunSpeed
			local pos, dir = PedRules.place(r, s, way)
			return pos, dir, "run", s * way, since
		elseif since < seconds + st.rest then
			local pos, dir = PedRules.place(r, st.s + st.run, way)
			return pos, dir, "stand", st.s + st.run, since
		end
	end
	local s, pose, turn = sample(r, now + shift)
	local pos, dir = PedRules.place(r, s, 1)
	if turn ~= 0 then
		dir = CFrame.fromAxisAngle(Vector3.yAxis, turn):VectorToWorldSpace(dir)
	end
	return pos, dir, pose, s, since
end

-- Seconds from the blow until the body is gone.
function PedRules.lasts(drop: number): number
	return PedKit.air(drop) - PedKit.AIR + CFG.LieSeconds + PedRules.FADE
end

function PedRules.lookOf(id: number, st: State?): PedKit.Look
	local life = if st then st.life else 0
	return if life == 0 then PedRules.route(id).look else PedKit.lookOf(`{id}-{life}`)
end

-- They run from `from`: along their loop, to the side that ends farther away. nil when they cannot (already running,
-- or on the ground).
function PedRules.flee(id: number, st: State?, now: number, from: Vector3): State?
	local _, _, mode, s = PedRules.where(id, st, now)
	if mode == "run" or mode == "down" or mode == "gone" then
		return nil
	end
	local r = PedRules.route(id)
	local length = CFG.RunSpeed * CFG.FleeSeconds * (0.75 + 0.5 * r.off)
	local best, way = -1, 1
	for _, side in { 1, -1 } do
		local d = math.min((pointAt(r, s + side * 25) - from).Magnitude, (pointAt(r, s + side * length) - from).Magnitude)
		if d > best then
			best, way = d, side
		end
	end
	local stop = (s + way * length) % r.length
	for _, c in r.crossings do -- nobody catches their breath in the middle of the street
		if stop > c.from - 3 and stop < c.to + 3 then
			length += if way == 1 then c.to + 3 - stop else stop - c.from + 3
		end
	end
	local rest = 2.5 + 4 * r.off
	local resume = now + length / CFG.RunSpeed + rest
	local clock = clockAt(r, s + way * length)
	if #r.crossings > 0 then -- their clock has to meet the lights again
		local wait = (clock - resume) % TrafficRules.CYCLE
		rest += wait
		resume += wait
	end
	return {
		kind = "run", at = now, s = s, run = way * length, rest = rest, shift = (clock - resume) % r.period, life = if st then st.life else 0,
		x = 0, z = 0, far = 0, drop = 0,
	}
end

function PedRules.fall(id: number, st: State?, now: number, push: Vector3, far: number, drop: number): State?
	local _, _, mode, s = PedRules.where(id, st, now)
	if mode == "down" or mode == "gone" then
		return nil
	end
	local r = PedRules.route(id)
	return {
		kind = "down", at = now, s = (if mode == "run" and st then s * math.sign(st.run) else s) % r.length, run = 0, rest = 0,
		shift = if st then st.shift else r.phase, life = if st then st.life else 0, x = push.X, z = push.Z, far = far, drop = drop,
	}
end

-- Somebody else, on the same loop.
function PedRules.replace(st: State, now: number): State
	return { kind = "back", at = now, s = 0, run = 0, rest = 0, shift = st.shift, life = st.life + 1, x = 0, z = 0, far = 0, drop = 0 }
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
	local down = ex.down
	if down then
		return down.at + PedRules.lasts(down.drop)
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
	local down = ex.down
	if down then
		return down.pos, Vector3.new(-down.x, 0, -down.z), if now < extraEnd(ex) then "down" else "gone", 0, now - down.at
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

-- On the wire: one flat list of numbers for each person.
local FIELDS = { "at", "s", "run", "rest", "shift", "life", "x", "z", "far", "drop" }
local KINDS = { "run", "down", "back" }

function PedRules.pack(id: number, st: State, out: { number })
	table.insert(out, id)
	table.insert(out, table.find(KINDS, st.kind) :: number)
	for _, name in FIELDS do
		table.insert(out, (st :: any)[name])
	end
end

function PedRules.unpack(list: { number }, fn: (number, State) -> ())
	for i = 1, #list - #FIELDS - 1, #FIELDS + 2 do
		local st: any = { kind = KINDS[list[i + 1]] }
		for k, name in FIELDS do
			st[name] = list[i + 1 + k]
		end
		fn(list[i], st)
	end
end

return PedRules

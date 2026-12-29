--!strict
-- Pure traffic timing. Every client and the server compute the same vehicle positions from
-- Workspace:GetServerTimeNow(), so traffic costs no network.
--
-- Lights: one synchronized 28 s cycle for the whole city.
--   NS (streets running north-south): green [0,12) yellow [12,14) red [14,28)
--   EW (streets running east-west):   red [0,14) green [14,26) yellow [26,28)
-- A vehicle reaching a stop line on anything but green waits for the next green.
-- A route is a line with round corners (`path`), and a timeline says how far along it a vehicle is: it pulls away, brakes
-- for a red light, slows down into a corner and speeds up out of it.
-- Each loop ends with a dwell (a bus stop) so its length is a multiple of the cycle: the timeline
-- then repeats exactly, and positionAt is a lookup, not a simulation.

local CityLayout = require(script.Parent.CityLayout)

local TrafficRules = {}

TrafficRules.CYCLE = 28
TrafficRules.STOP_BEFORE = 30 -- stop line distance before an intersection centre (the bumper stays off the crosswalk)
TrafficRules.SPEED = { car = 46, taxi = 50, bus = 34, van = 40, truck = 38 }
-- from the middle of a vehicle to its axles: it is on the lane there, so a long one turns a corner over its own length
local AXLES = { car = 5, taxi = 5, van = 5, truck = 7, bus = 9 } :: { [string]: number }

-- how hard they pull away and brake (studs/s2), and how fast they go through a corner to the right and to the left
type Pace = { pull: number, brake: number, right: number, left: number }
local PACE: { [string]: Pace } = {
	car = { pull = 17, brake = 24, right = 15, left = 21 },
	taxi = { pull = 20, brake = 27, right = 16, left = 23 },
	van = { pull = 13, brake = 20, right = 13, left = 18 },
	truck = { pull = 10, brake = 17, right = 11, left = 16 },
	bus = { pull = 9, brake = 16, right = 10, left = 15 },
}
-- a long one swings out before a corner to the right, so that its side does not climb the sidewalk
local SWING = { truck = 1.2, bus = 2.6 } :: { [string]: number }
local SWING_FROM = 30 -- studs before and after the corner
TrafficRules.RADIUS = { right = 10, left = 21 } -- of the corners, on the lane

type Piece = { from: number, length: number, pos: Vector3, dir: Vector3, turn: number } -- turn: radius, + = to the right, 0 = straight
type Bend = { from: number, to: number, right: boolean }
export type Path = { pieces: { Piece }, length: number, bends: { Bend } }
-- From a key to the next one the speed changes evenly. `pos`, `dir`: where that is.
export type Key = { t: number, s: number, v: number, pos: Vector3, dir: Vector3 }
export type Timeline = { period: number, keys: { Key }, route: string, kind: string, path: Path }

function TrafficRules.light(axis: string, t: number): string
	local u = t % TrafficRules.CYCLE
	if axis == "NS" then
		if u < 12 then
			return "Green"
		elseif u < 14 then
			return "Yellow"
		end
		return "Red"
	end
	if u >= 14 and u < 26 then
		return "Green"
	elseif u >= 26 then
		return "Yellow"
	end
	return "Red"
end

-- Seconds from t until `axis` is green (0 if green now).
function TrafficRules.waitForGreen(axis: string, t: number): number
	if TrafficRules.light(axis, t) == "Green" then
		return 0
	end
	local u = t % TrafficRules.CYCLE
	local start = if axis == "NS" then TrafficRules.CYCLE else 14
	local w = start - u
	if w <= 0 then
		w += TrafficRules.CYCLE
	end
	return w
end

local function rightOf(dir: Vector3): Vector3
	return Vector3.new(-dir.Z, 0, dir.X)
end

-- Where the lane is `s` studs from its start, and which way it goes there.
function TrafficRules.at(path: Path, s: number): (Vector3, Vector3)
	s %= path.length
	local list = path.pieces
	local lo, hi = 1, #list
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if list[mid].from <= s then
			lo = mid
		else
			hi = mid - 1
		end
	end
	local p = list[lo]
	local d = s - p.from
	if p.turn == 0 then
		return p.pos + p.dir * d, p.dir
	end
	local a = d / math.abs(p.turn)
	local side = rightOf(p.dir) * math.sign(p.turn)
	local radius = math.abs(p.turn)
	return p.pos + p.dir * (math.sin(a) * radius) + side * ((1 - math.cos(a)) * radius), p.dir * math.cos(a) + side * math.sin(a)
end

-- The lane of a route: it starts half a block after corner 1 (always mid-block, never inside an intersection).
-- Second: the stop lines, in order; third: the corners.
type Line = { s: number, axis: string }
local function laneOf(route: CityLayout.Route): (Path, { Line }, { Bend })
	local corners = CityLayout.routeCorners(route)
	local n = #corners
	local lane, ins, outs = {}, {}, {}
	for k = 1, n do
		local dIn = (corners[k] - corners[(k - 2) % n + 1]).Unit
		local dOut = (corners[k % n + 1] - corners[k]).Unit
		lane[k] = corners[k] + (rightOf(dIn) + rightOf(dOut)) * CityLayout.LANE_OFFSET + Vector3.new(0, CityLayout.ROAD_TOP, 0)
		ins[k], outs[k] = dIn, dOut
	end
	local pieces: { Piece }, lines: { Line }, bends: { Bend } = {}, {}, {}
	local pos = lane[1] + outs[1] * (CityLayout.BLOCK / 2)
	local first, s = pos, 0
	local function straight(to: Vector3, dir: Vector3)
		local axis = if math.abs(dir.X) > 0.5 then "EW" else "NS"
		-- the stop lines on the way: one before each crossing street
		local a = if dir.X ~= 0 then pos.X * dir.X else pos.Z * dir.Z
		local length = (to - pos).Magnitude
		for k = math.floor(a / CityLayout.BLOCK) - 1, math.ceil((a + length) / CityLayout.BLOCK) + 1 do
			local d = (k + 0.5) * CityLayout.BLOCK - TrafficRules.STOP_BEFORE - a
			if d > 0 and d <= length then
				table.insert(lines, { s = s + d, axis = axis })
			end
		end
		table.insert(pieces, { from = s, length = length, pos = pos, dir = dir, turn = 0 })
		s += length
		pos = to
	end
	for step = 1, n do
		local k = step % n + 1
		local right = rightOf(ins[k]):Dot(outs[k]) > 0
		local radius = if right then TrafficRules.RADIUS.right else TrafficRules.RADIUS.left
		straight(lane[k] - ins[k] * radius, ins[k])
		local length = radius * math.pi / 2
		table.insert(pieces, { from = s, length = length, pos = pos, dir = ins[k], turn = if right then radius else -radius })
		table.insert(bends, { from = s, to = s + length, right = right })
		s += length
		pos = lane[k] + outs[k] * radius
	end
	straight(first, outs[1])
	return { pieces = pieces, length = s, bends = bends }, lines, bends
end

type Mark = { s: number, v: number } -- a place and the speed there
type Move = { t: number, s: number, v: number }

-- From mark to mark: up to `top` and back down where there is room.
local function drive(marks: { Mark }, t: number, top: number, pace: Pace): { Move }
	local out: { Move } = { { t = t, s = marks[1].s, v = marks[1].v } }
	for k = 1, #marks - 1 do
		local a, b = marks[k], marks[k + 1]
		local d = b.s - a.s
		if d < 1e-6 then
			continue
		end
		local peak = math.sqrt((2 * pace.pull * pace.brake * d + pace.brake * a.v * a.v + pace.pull * b.v * b.v) / (pace.pull + pace.brake))
		peak = math.max(math.min(top, peak), a.v, b.v)
		local up, down = (peak * peak - a.v * a.v) / (2 * pace.pull), (peak * peak - b.v * b.v) / (2 * pace.brake)
		local s = a.s
		local v = a.v
		for _, leg in { { up, peak }, { d - up - down, peak }, { down, b.v } } do
			if leg[1] > 1e-6 then
				t += 2 * leg[1] / (v + leg[2])
				s += leg[1]
				v = leg[2]
				table.insert(out, { t = t, s = s, v = v })
			end
		end
	end
	return out
end

local function timeAt(moves: { Move }, s: number): number
	for k = 1, #moves - 1 do
		local a, b = moves[k], moves[k + 1]
		if s <= b.s then
			local acc = (b.v * b.v - a.v * a.v) / (2 * (b.s - a.s))
			local v = math.sqrt(math.max(a.v * a.v + 2 * acc * (s - a.s), 0))
			return a.t + 2 * (s - a.s) / math.max(a.v + v, 1e-6)
		end
	end
	return moves[#moves].t
end

-- Builds the repeating timeline for one route. `phase` = global time (mod CYCLE) at loop start.
function TrafficRules.buildTimeline(route: CityLayout.Route, phase: number): Timeline
	local top = (TrafficRules.SPEED :: any)[route.kind] or TrafficRules.SPEED.car
	local pace = PACE[route.kind] or PACE.car
	local path, lines, bends = laneOf(route)
	local keys: { Key } = {}
	local function push(m: Move)
		local pos, dir = TrafficRules.at(path, math.min(m.s, path.length - 1e-6))
		table.insert(keys, { t = m.t, s = m.s, v = m.v, pos = pos, dir = dir })
	end
	local from, t = 0, 0 -- the last place it stood
	-- the way from there to `s`: through every corner on it, `slow` at the end
	local function way(s: number, slow: boolean): { Move }
		local marks: { Mark } = { { s = from, v = 0 } }
		for _, b in bends do
			if b.from > from and b.to <= s then
				local v = if b.right then pace.right else pace.left
				table.insert(marks, { s = b.from, v = v })
				table.insert(marks, { s = b.to, v = v })
			end
		end
		table.insert(marks, { s = s, v = if slow then 0 else top })
		return drive(marks, t, top, pace)
	end
	for k, line in lines do
		local ahead = if lines[k + 1] then lines[k + 1].s else path.length
		local pass = timeAt(way(ahead, false), line.s)
		if TrafficRules.light(line.axis, phase + pass) ~= "Green" then
			local moves = way(line.s, true)
			for _, m in moves do
				push(m)
			end
			from = line.s
			t = moves[#moves].t
			t += TrafficRules.waitForGreen(line.axis, phase + t)
		end
	end
	for _, m in way(path.length, true) do
		push(m)
		t = m.t
	end
	-- dwell so the loop is a whole number of cycles
	local period = math.ceil((t + 2) / TrafficRules.CYCLE) * TrafficRules.CYCLE
	push({ t = period, s = path.length, v = 0 })
	return { period = period, keys = keys, route = route.id, kind = route.kind, path = path }
end

-- How far along its lane at loop-local time u (0 <= u < period), how fast, and how the speed changes (studs/s2).
function TrafficRules.progress(tl: Timeline, u: number): (number, number, number)
	local keys = tl.keys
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
	if span <= 0 or b.s == a.s then
		return a.s, 0, 0
	end
	local d = math.clamp(u - a.t, 0, span)
	local acc = (b.v - a.v) / span
	return a.s + a.v * d + acc * d * d / 2, a.v + acc * d, acc
end

-- Position and heading at loop-local time u.
function TrafficRules.sample(tl: Timeline, u: number): (Vector3, Vector3)
	return TrafficRules.at(tl.path, (TrafficRules.progress(tl, u)))
end

-- Vehicles: each route gets a few vehicles spaced whole cycles apart (never queue on each other).
-- `spot` = a parked one: it stays there, empty, and has no route.
export type Vehicle = { id: string, route: number, offset: number, kind: string, colorIndex: number, spot: { pos: Vector3, dir: Vector3 }? }

function TrafficRules.vehicles(timelines: { Timeline }): { Vehicle }
	local out = {}
	for r, tl in timelines do
		-- the loop ends with a dwell at the start point: two vehicles must never dwell together
		local lastDrive = tl.keys[#tl.keys - 1].t
		local dwell = tl.period - lastDrive
		local minStride = math.max(math.ceil((dwell + 6) / TrafficRules.CYCLE), CityLayout.Routes[r].every or 1) * TrafficRules.CYCLE
		local count = math.max(1, math.min(5, tl.period // minStride))
		local stride = tl.period // count
		stride -= stride % TrafficRules.CYCLE
		stride = math.max(stride, minStride)
		for v = 0, count - 1 do
			local mix = CityLayout.Routes[r].mix
			local kind = if mix then mix[v % #mix + 1] else tl.kind
			table.insert(out, { id = `{tl.route}_{v}`, route = r, offset = v * stride, kind = kind, colorIndex = (r * 3 + v) % 8 + 1 })
		end
	end
	return out
end

-- Where the bus stops stand: on the sidewalk beside a lane buses run on, facing it. First the place where each bus
-- route rests at the end of a lap (its bus waits right there), then others along the way, `BLOCKS_APART` or more.
TrafficRules.BUS_STOPS = 11
local BLOCKS_APART = 3

function TrafficRules.busStops(): { { pos: Vector3, yaw: number } }
	local out: { { pos: Vector3, yaw: number } } = {}
	local function add(onLane: Vector3, dir: Vector3, apart: number)
		local right = rightOf(dir)
		local pos = onLane + right * (CityLayout.STREET / 2 + 1.8 - CityLayout.LANE_OFFSET)
		for _, o in out do
			if (o.pos - pos).Magnitude < apart then
				return
			end
		end
		if #out < TrafficRules.BUS_STOPS then
			-- the front of a prop is -Z: it looks back at the road
			table.insert(out, { pos = Vector3.new(pos.X, 0, pos.Z), yaw = math.deg(math.atan2(right.X, right.Z)) })
		end
	end
	local withBus = {}
	for _, r in CityLayout.Routes do
		if r.kind == "bus" or (r.mix and table.find(r.mix, "bus")) then
			table.insert(withBus, r)
		end
	end
	for _, r in withBus do
		local keys = TrafficRules.buildTimeline(r, 0).keys
		local rest = keys[#keys]
		add(rest.pos + rest.dir * 7, rest.dir, 20) -- beside the front door
	end
	for _, r in withBus do
		local corners = CityLayout.routeCorners(r)
		for k, a in corners do
			local b = corners[k % #corners + 1]
			local dir = (b - a).Unit
			-- a little past the middle of the block: clear of the lamps, the trees and the awnings
			for s = 0.5, (b - a).Magnitude / CityLayout.BLOCK do
				add(a + dir * (s * CityLayout.BLOCK + 17) + rightOf(dir) * CityLayout.LANE_OFFSET, dir, BLOCKS_APART * CityLayout.BLOCK)
			end
		end
	end
	return out
end

-- Builds every route's timeline (phase 0 = all loops start on a cycle boundary).
function TrafficRules.allTimelines(): { Timeline }
	local out = {}
	for _, route in CityLayout.Routes do
		table.insert(out, TrafficRules.buildTimeline(route, 0))
	end
	return out
end

-- Lanes no route uses have cars parked at the kerb: anyone can take one. The same ones on every machine.
local KERB = CityLayout.STREET / 2 - 3.2 -- the centre of a parked car, from the middle of the street
local PLACES = { -74, -52, -30, 30, 52, 74 } -- along the block, away from the corners and the crosswalks

function TrafficRules.parked(): { Vehicle }
	local busy: { [string]: boolean } = {}
	for _, r in CityLayout.Routes do
		local east = if r.cw then 1 else -1 -- the way the north side is driven; the other sides follow
		for x = r.x1 + 1, r.x2 do
			busy[`x{x},{r.z1},{east}`], busy[`x{x},{r.z2},{-east}`] = true, true
		end
		for z = r.z1 + 1, r.z2 do
			busy[`z{r.x2},{z},{east}`], busy[`z{r.x1},{z},{-east}`] = true, true
		end
	end
	local out: { Vehicle } = {}
	local y = Vector3.new(0, CityLayout.ROAD_TOP, 0)
	-- street k, along block b: `x` = the street runs east-west, `z` = north-south
	for _, axis in { "x", "z" } do
		for k = -CityLayout.N, CityLayout.N - 1 do -- not the streets at the edge of the city
			for b = -CityLayout.N, CityLayout.N do
				local rng = Random.new(CityLayout.seed(b, k) + (if axis == "x" then 1 else 2))
				local along = if axis == "x" then Vector3.xAxis else Vector3.zAxis
				local mid = if axis == "x" then Vector3.new(b * CityLayout.BLOCK, 0, CityLayout.streetCoord(k)) else Vector3.new(CityLayout.streetCoord(k), 0, b * CityLayout.BLOCK)
				for n, place in PLACES do
					for _, sign in { 1, -1 } do
						local dir = along * sign
						local lane = if axis == "x" then `x{b},{k},{sign}` else `z{k},{b},{sign}`
						if rng:NextNumber() < 0.3 and not busy[lane] then
							table.insert(out, {
								id = `P{axis}{k}_{b}_{n}{if sign == 1 then "a" else "b"}`,
								route = 0,
								offset = 0,
								kind = "car",
								colorIndex = rng:NextInteger(1, 8),
								spot = { pos = mid + along * (place + rng:NextNumber(-2, 2)) + rightOf(dir) * KERB + y, dir = dir },
							})
						end
					end
				end
			end
		end
	end
	return out
end

-- Everything on the streets: the vehicles on their routes, then the parked ones.
function TrafficRules.all(timelines: { Timeline }): { Vehicle }
	local out = TrafficRules.vehicles(timelines)
	for _, v in TrafficRules.parked() do
		table.insert(out, v)
	end
	return out
end

-- Someone sits at the wheel of everything on a route and gets out when it is taken (the passengers of a bus stay: Riders).
function TrafficRules.driven(v: Vehicle): boolean
	return v.spot == nil
end

function TrafficRules.vehicleAt(v: Vehicle, timelines: { Timeline }, now: number): (Vector3, Vector3)
	if v.spot then
		return v.spot.pos, v.spot.dir
	end
	local tl = timelines[v.route]
	local u = (now - v.offset) % tl.period
	return TrafficRules.sample(tl, u)
end

local function swung(path: Path, s: number, most: number): Vector3
	local pos, dir = TrafficRules.at(path, s)
	if most == 0 then
		return pos
	end
	s %= path.length
	for _, b in path.bends do
		if b.right and s > b.from - SWING_FROM and s < b.to + SWING_FROM then
			local k = 1 - math.max(b.from - s, s - b.to, 0) / SWING_FROM
			return pos - rightOf(dir) * (most * k * k * (3 - 2 * k))
		end
	end
	return pos
end

-- Where a vehicle is drawn, and where it looks: both axles on the lane, so corners are driven, not jumped.
function TrafficRules.place(v: Vehicle, timelines: { Timeline }, now: number): (Vector3, Vector3)
	if v.spot then
		return v.spot.pos, v.spot.dir
	end
	local tl = timelines[v.route]
	local u = (now - v.offset) % tl.period
	local reach = AXLES[v.kind] or AXLES.car
	local s = TrafficRules.progress(tl, u)
	local most = SWING[v.kind] or 0
	local front, back = swung(tl.path, s + reach, most), swung(tl.path, s - reach, most)
	return (front + back) / 2, (front - back).Unit
end

-- How fast it goes, and whether its brake lights are on.
function TrafficRules.pace(v: Vehicle, timelines: { Timeline }, now: number): (number, boolean)
	if v.spot then
		return 0, false
	end
	local tl = timelines[v.route]
	local _, speed, acc = TrafficRules.progress(tl, (now - v.offset) % tl.period)
	return speed, speed < 0.05 or acc < -0.5
end

-- Which lap of its route a vehicle is on: a bus takes other passengers on each (Riders).
function TrafficRules.lap(v: Vehicle, timelines: { Timeline }, now: number): number
	return if v.spot then 0 else math.floor((now - v.offset) / timelines[v.route].period)
end

return TrafficRules

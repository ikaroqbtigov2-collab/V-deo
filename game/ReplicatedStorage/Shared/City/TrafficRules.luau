--!strict
-- Pure traffic timing. Every client and the server compute the same vehicle positions from
-- Workspace:GetServerTimeNow(), so traffic costs no network.
--
-- Lights: one synchronized 28 s cycle for the whole city.
--   NS (streets running north-south): green [0,12) yellow [12,14) red [14,28)
--   EW (streets running east-west):   red [0,14) green [14,26) yellow [26,28)
-- A vehicle reaching a stop line on anything but green waits for the next green.
-- Each loop ends with a dwell (a bus stop) so its length is a multiple of the cycle: the timeline
-- then repeats exactly, and positionAt is a lookup, not a simulation.

local CityLayout = require(script.Parent.CityLayout)

local TrafficRules = {}

TrafficRules.CYCLE = 28
TrafficRules.STOP_BEFORE = 30 -- stop line distance before an intersection centre (the bumper stays off the crosswalk)
TrafficRules.SPEED = { car = 46, taxi = 50, bus = 34, van = 40, truck = 38 }
-- from the middle of a vehicle to its axles: it is on the lane there, so a long one turns a corner over its own length
local AXLES = { car = 5, taxi = 5, van = 5, truck = 7, bus = 9 } :: { [string]: number }

export type Key = { t: number, pos: Vector3, dir: Vector3 }
export type Timeline = { period: number, keys: { Key }, route: string, kind: string }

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

-- Builds the repeating timeline for one route. `phase` = global time (mod CYCLE) at loop start.
function TrafficRules.buildTimeline(route: CityLayout.Route, phase: number): Timeline
	local speed = (TrafficRules.SPEED :: any)[route.kind] or TrafficRules.SPEED.car
	local corners = CityLayout.routeCorners(route)
	local laneY = CityLayout.ROAD_TOP
	local keys: { Key } = {}
	local t = 0
	local n = #corners

	-- lane-offset corner points
	local lanePts = {}
	for k = 1, n do
		local prev = corners[(k - 2) % n + 1]
		local cur = corners[k]
		local nxt = corners[k % n + 1]
		local dIn = (cur - prev).Unit
		local dOut = (nxt - cur).Unit
		lanePts[k] = cur + (rightOf(dIn) + rightOf(dOut)) * CityLayout.LANE_OFFSET + Vector3.new(0, laneY, 0)
	end

	-- start half a block after corner 1 (always mid-block, never inside an intersection)
	local startPos = lanePts[1] + (corners[2] - corners[1]).Unit * (CityLayout.BLOCK / 2)
	local pos = startPos
	local function push(dir: Vector3)
		table.insert(keys, { t = t, pos = pos, dir = dir })
	end

	for side = 1, n do
		local a = corners[side]
		local b = corners[side % n + 1]
		local dir = (b - a).Unit
		local axis = if math.abs(dir.X) > 0.5 then "EW" else "NS"
		local sideEnd = lanePts[side % n + 1]
		-- intersections along this side (street crossings), measured from the side's start corner
		local crossings = {}
		local length = (b - a).Magnitude
		local steps = math.floor(length / CityLayout.BLOCK + 0.5)
		for s = 1, steps do -- s = steps is the corner we turn at
			table.insert(crossings, a + dir * (s * CityLayout.BLOCK))
		end
		-- on side 1 we start mid-side: skip crossings behind the start
		for _, crossing in crossings do
			local centre = Vector3.new(crossing.X, laneY, crossing.Z) + rightOf(dir) * CityLayout.LANE_OFFSET
			local along = (centre - pos):Dot(dir)
			if along > TrafficRules.STOP_BEFORE then
				local stopPos = centre - dir * TrafficRules.STOP_BEFORE
				push(dir)
				t += (stopPos - pos).Magnitude / speed
				pos = stopPos
				local wait = TrafficRules.waitForGreen(axis, phase + t)
				if wait > 0 then
					push(dir)
					t += wait
					pos = stopPos
				end
			end
		end
		-- drive to the turn point (or, on the last side, back to the start)
		push(dir)
		local target = if side == n then nil else sideEnd
		if target then
			t += (target - pos).Magnitude / speed
			pos = target
		end
		if side == n then
			-- side n ends at corner 1; then the first half of side 1 to the start point
			t += (lanePts[1] - pos).Magnitude / speed
			pos = lanePts[1]
			local dir1 = (corners[2] - corners[1]).Unit
			push(dir1)
			t += (startPos - pos).Magnitude / speed
			pos = startPos
		end
	end
	-- dwell so the loop is a whole number of cycles
	local period = math.ceil((t + 2) / TrafficRules.CYCLE) * TrafficRules.CYCLE
	local firstDir = (corners[2] - corners[1]).Unit
	push(firstDir)
	table.insert(keys, { t = period, pos = startPos, dir = firstDir })
	return { period = period, keys = keys, route = route.id, kind = route.kind }
end

-- Position and heading at loop-local time u (0 <= u < period).
function TrafficRules.sample(tl: Timeline, u: number): (Vector3, Vector3)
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
	local alpha = if span > 0 then math.clamp((u - a.t) / span, 0, 1) else 0
	local pos = a.pos:Lerp(b.pos, alpha)
	local delta = b.pos - a.pos
	local dir = if delta.Magnitude > 0.01 then delta.Unit else a.dir
	return pos, dir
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
		local minStride = math.ceil((dwell + 6) / TrafficRules.CYCLE) * TrafficRules.CYCLE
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

-- Someone sits at the wheel of every car on a route and gets out when it is taken (those of a van, a truck or a bus
-- stay inside: Riders).
function TrafficRules.driven(v: Vehicle): boolean
	return v.spot == nil and (v.kind == "car" or v.kind == "taxi")
end

function TrafficRules.vehicleAt(v: Vehicle, timelines: { Timeline }, now: number): (Vector3, Vector3)
	if v.spot then
		return v.spot.pos, v.spot.dir
	end
	local tl = timelines[v.route]
	local u = (now - v.offset) % tl.period
	return TrafficRules.sample(tl, u)
end

-- The point `ahead` studs further along the way (behind when negative) from loop-local time u.
local function along(tl: Timeline, u: number, ahead: number): Vector3
	local keys = tl.keys
	local pos = TrafficRules.sample(tl, u)
	local step = if ahead > 0 then 1 else -1
	local left = math.abs(ahead)
	local k = 1
	while k < #keys and keys[k + 1].t <= u do
		k += 1
	end
	if step == 1 then
		k += 1
	end
	for _ = 1, 12 do -- the keys of a wait share one place
		if k > #keys then
			k = 2 -- the last key is the first place again
		elseif k < 1 then
			k = #keys - 1
		end
		local d = keys[k].pos - pos
		if d.Magnitude >= left then
			return if d.Magnitude > 1e-3 then pos + d.Unit * left else pos
		end
		left -= d.Magnitude
		pos = keys[k].pos
		k += step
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
	local front, back = along(tl, u, reach), along(tl, u, -reach)
	return (front + back) / 2, (front - back).Unit
end

-- Which lap of its route a vehicle is on: a bus takes other passengers on each (Riders).
function TrafficRules.lap(v: Vehicle, timelines: { Timeline }, now: number): number
	return if v.spot then 0 else math.floor((now - v.offset) / timelines[v.route].period)
end

return TrafficRules

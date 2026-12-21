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
TrafficRules.SPEED = { car = 46, taxi = 50, bus = 34, van = 40 }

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
export type Vehicle = { id: string, route: number, offset: number, kind: string, colorIndex: number }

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
			local kind = tl.kind
			if kind == "bus" and v % 2 == 1 then
				kind = "car" -- mix cars into the bus ring
			end
			table.insert(out, { id = `{tl.route}_{v}`, route = r, offset = v * stride, kind = kind, colorIndex = (r * 3 + v) % 8 + 1 })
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

function TrafficRules.vehicleAt(v: Vehicle, timelines: { Timeline }, now: number): (Vector3, Vector3)
	local tl = timelines[v.route]
	local u = (now - v.offset) % tl.period
	return TrafficRules.sample(tl, u)
end

return TrafficRules

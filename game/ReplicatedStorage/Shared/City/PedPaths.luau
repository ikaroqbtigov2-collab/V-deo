--!strict
-- The sidewalk around a block as somebody afraid sees it: how to get from one place to another along it, and where a
-- danger cannot see them. Pure. Every place is on the sidewalk line, or against the building (WALL).

local CityLayout = require(script.Parent.CityLayout)

local PedPaths = {}

local LINE = CityLayout.SIDEWALK_LINE -- 108, from the middle of the block
local WALL = 106.3 -- close to the building
local KERB = 110.3
local SIDE = 2 * LINE
local AROUND = 4 * SIDE
local FLAT = Vector3.new(1, 0, 1)
PedPaths.WALL = WALL

-- One thing to hide behind: a car at the kerb, a bus stop, a tree... `size`: X and Z of its box, `good` 0..1.
export type Cover = { key: string, at: CFrame, size: Vector3, good: number }
export type Spot = { pos: Vector3, key: string, good: number, cover: Cover? }

local function center(pos: Vector3): Vector3
	local i, j = CityLayout.blockAt(pos)
	return CityLayout.blockCenter(i, j)
end
PedPaths.center = center

-- How far around the block `pos` is, clockwise from the north-west corner.
local function around(c: Vector3, pos: Vector3): number
	local x, z = pos.X - c.X, pos.Z - c.Z
	local a = math.clamp(x, -LINE, LINE) + LINE
	local b = math.clamp(z, -LINE, LINE) + LINE
	if math.abs(x) > math.abs(z) then
		return if x > 0 then SIDE + b else 3 * SIDE + (SIDE - b)
	end
	return if z < 0 then a else 2 * SIDE + (SIDE - a)
end

local function point(c: Vector3, q: number, line: number): Vector3
	q %= AROUND
	local side, d = q // SIDE, q % SIDE - LINE
	if side == 0 then
		return c + Vector3.new(d, 0, -line)
	elseif side == 1 then
		return c + Vector3.new(line, 0, d)
	elseif side == 2 then
		return c + Vector3.new(-d, 0, line)
	end
	return c + Vector3.new(-line, 0, -d)
end

-- The closest place on the sidewalk, `line` studs from the middle of the block.
function PedPaths.onto(pos: Vector3, line: number?): Vector3
	local c = center(pos)
	return point(c, around(c, pos), line or LINE)
end

-- From `from` to `to` (same block) along the sidewalk. `avoid`: they will not run past it if there is another way.
-- Returns the points and what it costs: studs, more when it goes near the danger.
function PedPaths.walk(from: Vector3, to: Vector3, avoid: Vector3?): ({ Vector3 }, number)
	local c = center(from)
	local a, b = around(c, from), around(c, to)
	local best: { Vector3 }, cost = {}, math.huge
	for _, way in { 1, -1 } do
		local length = ((b - a) * way) % AROUND
		local points: { Vector3 } = {}
		local lat = math.max(math.abs(from.X - c.X), math.abs(from.Z - c.Z))
		if lat > KERB + 1 then -- off the street first
			table.insert(points, point(c, a, LINE))
		end
		local first = if way == 1 then math.floor(a / SIDE) + 1 else math.ceil(a / SIDE) - 1
		for k = 0, 3 do
			local corner = (first + k * way) * SIDE
			if (corner - a) * way >= length then
				break
			end
			table.insert(points, point(c, corner, LINE))
		end
		table.insert(points, to)
		local price, last = 0, from
		for _, p in points do
			local leg = (p - last) * FLAT
			price += leg.Magnitude
			if avoid and leg.Magnitude > 0.1 then
				local k = math.clamp(((avoid - last) * FLAT):Dot(leg) / leg:Dot(leg), 0, 1)
				local gap = ((avoid - last - leg * k) * FLAT).Magnitude
				price += math.max(26 - gap, 0) * 9 * (if k > 0.02 then 1 else 0.3)
			end
			last = p
		end
		if price < cost then
			best, cost = points, price
		end
	end
	return best, cost
end

-- Is the building of this block between the two places?
function PedPaths.walled(a: Vector3, b: Vector3): boolean
	local c = center(b)
	local half = CityLayout.LOT / 2 - 2
	local p, d = (a - c) * FLAT, (b - a) * FLAT
	local lo, hi = 0, 1
	for _, axis in { "X", "Z" } do
		local from, way = (p :: any)[axis], (d :: any)[axis]
		if math.abs(way) < 1e-6 then
			if math.abs(from) > half then
				return false
			end
		else
			local t1, t2 = (-half - from) / way, (half - from) / way
			lo, hi = math.max(lo, math.min(t1, t2)), math.min(hi, math.max(t1, t2))
		end
	end
	return hi - lo > 0.02
end

-- The place right behind `cover`, seen from `danger`. nil: it would not be on the sidewalk, or not behind anything.
function PedPaths.behind(cover: Cover, danger: Vector3): Vector3?
	local middle = cover.at.Position
	local away = (middle - danger) * FLAT
	if away.Magnitude < 1 then
		return nil
	end
	away = away.Unit
	local own = cover.at:VectorToObjectSpace(away)
	local reach = math.min(cover.size.X / 2 / math.max(math.abs(own.X), 1e-3), cover.size.Z / 2 / math.max(math.abs(own.Z), 1e-3))
	local pos = middle + away * (reach + 1.5)
	local c = center(pos)
	local x, z = pos.X - c.X, pos.Z - c.Z
	if math.abs(x) > math.abs(z) then
		x = math.sign(x) * math.clamp(math.abs(x), WALL, KERB)
	else
		z = math.sign(z) * math.clamp(math.abs(z), WALL, KERB)
	end
	pos = Vector3.new(c.X + x, 0, c.Z + z)
	-- still behind it, and not inside it
	local out = (pos - middle) * FLAT
	local inside = cover.at:VectorToObjectSpace(out)
	if out.Magnitude < 0.5 or out.Unit:Dot(away) < 0.55 or (math.abs(inside.X) < cover.size.X / 2 + 0.7 and math.abs(inside.Z) < cover.size.Z / 2 + 0.7) then
		return nil
	end
	return pos
end

-- Is there room for somebody at `pos`, `room` studs from everything that stands there?
function PedPaths.open(pos: Vector3, covers: { Cover }, room: number): boolean
	for _, cover in covers do
		local own = cover.at:PointToObjectSpace(pos)
		if math.abs(own.X) < cover.size.X / 2 + room and math.abs(own.Z) < cover.size.Z / 2 + room then
			return false
		end
	end
	return true
end

-- The closest place to `pos` along the sidewalk that `fits`. `pos` itself when there is none.
function PedPaths.slide(pos: Vector3, fits: (Vector3) -> boolean): Vector3
	local c = center(pos)
	local along = if math.abs(pos.X - c.X) > math.abs(pos.Z - c.Z) then Vector3.zAxis else Vector3.xAxis
	for step = 0, 14 do
		for _, way in { 1, -1 } do
			local at = pos + along * (way * step * 1.5)
			if math.max(math.abs(at.X - c.X), math.abs(at.Z - c.Z)) <= KERB and math.min(math.abs((at - c):Dot(along)), LINE) < LINE and fits(at) then
				return at
			end
		end
	end
	return pos
end

-- Everywhere on this block somebody could hide from `danger`: behind things, and around the corner.
function PedPaths.spots(from: Vector3, danger: Vector3, covers: { Cover }): { Spot }
	local out: { Spot } = {}
	local c = center(from)
	for _, cover in covers do
		local pos = PedPaths.behind(cover, danger)
		if pos and center(pos) == c then
			table.insert(out, { pos = pos, key = cover.key, good = cover.good, cover = cover })
		end
	end
	for k = 0, 3 do
		for _, d in { 9, SIDE - 9, 60, SIDE - 60 } do
			local pos = point(c, k * SIDE + d, WALL)
			if PedPaths.walled(danger, pos) then
				table.insert(out, { pos = pos, key = `{c.X},{c.Z},{k},{d}`, good = if d < 20 or d > SIDE - 20 then 0.8 else 0.6, cover = nil })
			end
		end
	end
	return out
end

-- As far as the block lets them go.
function PedPaths.farthest(from: Vector3, danger: Vector3): Vector3
	local c = center(from)
	local best, pos = -math.huge, from
	for k = 0, 7 do
		local p = point(c, k * LINE + 14, LINE - 1)
		local _, cost = PedPaths.walk(from, p, danger)
		local score = ((p - danger) * FLAT).Magnitude * 1.5 - cost
		if score > best then
			best, pos = score, p
		end
	end
	return pos
end

return PedPaths

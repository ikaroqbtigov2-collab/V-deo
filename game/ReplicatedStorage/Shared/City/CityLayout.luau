--!strict
-- Pure city layout: the single source of truth for blocks, streets, regions, traffic routes and the
-- sidewalk graph. Used by the builder (edit mode), server services and client controllers.
--
-- Grid: blocks (i, j) with i, j in [-N, N]; block centre = (i * BLOCK, 0, j * BLOCK).
-- Streets run between blocks at coordinate (k + 0.5) * BLOCK for k in [-N-1, N].
-- +X is east, +Z is south (Roblox default camera looks towards -Z = north).

local CityLayout = {}

CityLayout.BLOCK = 250
CityLayout.N = 5
CityLayout.STREET = 28 -- two lanes of 14
CityLayout.LANE_OFFSET = 7 -- lane centre from street centre
CityLayout.SIDEWALK = 6
CityLayout.LOT = CityLayout.BLOCK - CityLayout.STREET - 2 * CityLayout.SIDEWALK -- 210
CityLayout.SIDEWALK_LINE = (CityLayout.BLOCK - CityLayout.STREET) / 2 - CityLayout.SIDEWALK / 2 -- 108
CityLayout.EXTENT = (CityLayout.N + 0.5) * CityLayout.BLOCK + CityLayout.STREET / 2 -- 1389
CityLayout.GROUND_Y = 0
CityLayout.SIDEWALK_TOP = 1.0
CityLayout.ROAD_TOP = 0.4

export type RegionDef = {
	id: string,
	name: string, -- player-facing
	ground: Color3,
	accent: Color3,
	map: Color3, -- minimap colour (distinct per region; red is reserved for alerts)
	landmark: string,
}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

CityLayout.Regions = {
	Praca = { id = "Praca", name = "Praça da Prefeitura", ground = rgb(150, 146, 138), accent = rgb(196, 176, 124), map = rgb(196, 184, 150), landmark = "Prefeitura com colunata" },
	Centro = { id = "Centro", name = "Centro", ground = rgb(140, 138, 134), accent = rgb(96, 122, 150), map = rgb(84, 112, 150), landmark = "Torres gêmeas com passarela" },
	Comercial = { id = "Comercial", name = "Zona Comercial", ground = rgb(146, 140, 132), accent = rgb(150, 112, 70), map = rgb(150, 116, 84), landmark = "Galeria Central" },
	Hoteis = { id = "Hoteis", name = "Avenida dos Hotéis", ground = rgb(150, 144, 134), accent = rgb(196, 168, 110), map = rgb(176, 150, 96), landmark = "Grande Hotel" },
	Hospital = { id = "Hospital", name = "Hospital", ground = rgb(150, 150, 146), accent = rgb(140, 36, 40), map = rgb(196, 198, 196), landmark = "Hospital com heliponto" },
	Escola = { id = "Escola", name = "Escola", ground = rgb(144, 140, 132), accent = rgb(124, 70, 56), map = rgb(128, 100, 140), landmark = "Escola com quadra" },
	Parque = { id = "Parque", name = "Parque do Lago", ground = rgb(96, 118, 80), accent = rgb(52, 74, 82), map = rgb(86, 122, 76), landmark = "Lago com coreto" },
	Casas = { id = "Casas", name = "Bairro Residencial", ground = rgb(146, 142, 134), accent = rgb(124, 70, 56), map = rgb(140, 92, 72), landmark = "Prédios de tijolo" },
	Industrial = { id = "Industrial", name = "Zona Industrial", ground = rgb(98, 98, 96), accent = rgb(150, 112, 50), map = rgb(110, 110, 112), landmark = "Fábrica com chaminés" },
	Porto = { id = "Porto", name = "Porto", ground = rgb(96, 96, 96), accent = rgb(150, 62, 42), map = rgb(62, 110, 120), landmark = "Guindastes do cais" },
	Cemiterio = { id = "Cemiterio", name = "Cemitério", ground = rgb(86, 104, 74), accent = rgb(126, 126, 124), map = rgb(60, 84, 64), landmark = "Capela do cemitério" },
} :: { [string]: RegionDef }

CityLayout.RegionOrder = { "Praca", "Centro", "Comercial", "Hoteis", "Hospital", "Escola", "Parque", "Casas", "Industrial", "Porto", "Cemiterio" }

function CityLayout.regionOf(i: number, j: number): string
	if i == 0 and j == 0 then
		return "Praca"
	elseif i == -5 and j == -5 then
		return "Cemiterio"
	elseif i >= 4 and j <= 1 then
		return "Porto"
	elseif j >= 3 then
		return "Casas"
	elseif j == 2 then
		return "Hoteis"
	elseif i >= -1 and i <= 1 and j >= -2 and j <= 1 then
		return "Centro"
	elseif i <= -4 and j >= -2 then
		return "Parque"
	elseif (i == -3 or i == -2) and (j == -2 or j == -1) then
		return "Hospital"
	elseif (i == -3 or i == -2) and (j == 0 or j == 1) then
		return "Escola"
	elseif j <= -3 and i <= 0 then
		return "Industrial"
	else
		return "Comercial"
	end
end

function CityLayout.inCity(i: number, j: number): boolean
	return math.abs(i) <= CityLayout.N and math.abs(j) <= CityLayout.N
end

function CityLayout.blockCenter(i: number, j: number): Vector3
	return Vector3.new(i * CityLayout.BLOCK, 0, j * CityLayout.BLOCK)
end

function CityLayout.blockAt(pos: Vector3): (number, number)
	local i = math.floor(pos.X / CityLayout.BLOCK + 0.5)
	local j = math.floor(pos.Z / CityLayout.BLOCK + 0.5)
	return math.clamp(i, -CityLayout.N, CityLayout.N), math.clamp(j, -CityLayout.N, CityLayout.N)
end

function CityLayout.regionAt(pos: Vector3): string
	local i, j = CityLayout.blockAt(pos)
	return CityLayout.regionOf(i, j)
end

function CityLayout.streetCoord(k: number): number
	return (k + 0.5) * CityLayout.BLOCK
end

-- All blocks in a stable order.
function CityLayout.blocks(): { { i: number, j: number, region: string } }
	local out = {}
	for j = -CityLayout.N, CityLayout.N do
		for i = -CityLayout.N, CityLayout.N do
			table.insert(out, { i = i, j = j, region = CityLayout.regionOf(i, j) })
		end
	end
	return out
end

-- True if the point is inside a building lot (not street, not sidewalk).
function CityLayout.inLot(pos: Vector3): boolean
	local half = CityLayout.LOT / 2
	local i, j = CityLayout.blockAt(pos)
	local c = CityLayout.blockCenter(i, j)
	return math.abs(pos.X - c.X) < half and math.abs(pos.Z - c.Z) < half
end

-- True if the point is on a street carriageway.
function CityLayout.onStreet(pos: Vector3): boolean
	local half = CityLayout.STREET / 2
	local function near(v: number): boolean
		local k = math.floor(v / CityLayout.BLOCK - 0.5 + 0.5)
		return math.abs(v - CityLayout.streetCoord(k)) <= half
	end
	return near(pos.X) or near(pos.Z)
end

-- Traffic routes --------------------------------------------------------------------------------
-- Each route is a rectangle of street indices, driven clockwise (cw = true) or counter-clockwise.
-- `every`: at least this many cycles between its vehicles. HotelAvenue and Houses share a lane: 9 and 15 cycles long,
-- both every 3, they never reach a light together.
-- `kind` sets the pace; `mix` = the vehicles that follow each other on it (only `kind` when there is none).
export type Route = { id: string, x1: number, x2: number, z1: number, z2: number, cw: boolean, kind: string, mix: { string }?, every: number? }

CityLayout.Routes = {
	{ id = "PlazaRing", x1 = -1, x2 = 0, z1 = -1, z2 = 0, cw = true, kind = "car" },
	{ id = "CentreLoop", x1 = -2, x2 = 1, z1 = -3, z2 = 1, cw = false, kind = "taxi", mix = { "taxi", "bus", "taxi", "van" } },
	{ id = "BigRing", x1 = -5, x2 = 4, z1 = -5, z2 = 4, cw = true, kind = "bus", mix = { "bus", "car", "truck", "bus", "car" } },
	{ id = "HotelAvenue", x1 = -4, x2 = 4, z1 = 1, z2 = 2, cw = false, kind = "car", mix = { "car", "bus", "van" }, every = 3 },
	{ id = "PortRun", x1 = 3, x2 = 5, z1 = -6, z2 = 1, cw = true, kind = "van", mix = { "truck", "van" } },
	{ id = "Industry", x1 = -6, x2 = 0, z1 = -6, z2 = -3, cw = false, kind = "van", mix = { "van", "truck" } },
	{ id = "Houses", x1 = -6, x2 = 5, z1 = 2, z2 = 5, cw = true, kind = "car" },
	{ id = "HousesInner", x1 = -3, x2 = 2, z1 = 3, z2 = 4, cw = false, kind = "car" },
	{ id = "WestSide", x1 = -4, x2 = -1, z1 = -2, z2 = 0, cw = true, kind = "taxi" },
	{ id = "Commerce", x1 = 1, x2 = 4, z1 = -5, z2 = 0, cw = false, kind = "car", mix = { "car", "truck", "car" } },
	{ id = "ParkLoop", x1 = -6, x2 = -3, z1 = -3, z2 = 1, cw = false, kind = "car" },
	{ id = "EastCross", x1 = 0, x2 = 3, z1 = -2, z2 = 2, cw = true, kind = "taxi", mix = { "taxi", "bus" } },
} :: { Route }

-- Corner points of a route (street intersections), in driving order.
function CityLayout.routeCorners(route: Route): { Vector3 }
	local sc = CityLayout.streetCoord
	local nw = Vector3.new(sc(route.x1), 0, sc(route.z1))
	local ne = Vector3.new(sc(route.x2), 0, sc(route.z1))
	local se = Vector3.new(sc(route.x2), 0, sc(route.z2))
	local sw = Vector3.new(sc(route.x1), 0, sc(route.z2))
	if route.cw then
		return { nw, ne, se, sw } -- north side driven east, then south, west, north
	end
	return { nw, sw, se, ne }
end

-- Sidewalk graph ----------------------------------------------------------------------------------
-- Node per block corner on the sidewalk centre line. Edges: around the block (sidewalk) and
-- crosswalks to the facing corner of the neighbouring block.
export type PedNode = { id: number, pos: Vector3, i: number, j: number, corner: number }
export type PedEdge = { a: number, b: number, crosswalk: boolean, axis: string? } -- axis: street direction crossed

local CORNERS = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } -- NW, NE, SE, SW

function CityLayout.pedGraph(): ({ PedNode }, { PedEdge })
	local nodes: { PedNode } = {}
	local index: { [string]: number } = {}
	local edges: { PedEdge } = {}
	local s = CityLayout.SIDEWALK_LINE
	for j = -CityLayout.N, CityLayout.N do
		for i = -CityLayout.N, CityLayout.N do
			local c = CityLayout.blockCenter(i, j)
			for k, corner in CORNERS do
				local node = { id = #nodes + 1, pos = c + Vector3.new(corner[1] * s, CityLayout.SIDEWALK_TOP, corner[2] * s), i = i, j = j, corner = k }
				table.insert(nodes, node)
				index[`{i},{j},{k}`] = node.id
			end
			for k = 1, 4 do
				table.insert(edges, { a = index[`{i},{j},{k}`], b = index[`{i},{j},{k % 4 + 1}`], crosswalk = false })
			end
		end
	end
	-- crosswalks: east neighbour (cross a N-S street) and south neighbour (cross an E-W street)
	for j = -CityLayout.N, CityLayout.N do
		for i = -CityLayout.N, CityLayout.N do
			if i < CityLayout.N then
				table.insert(edges, { a = index[`{i},{j},2`], b = index[`{i + 1},{j},1`], crosswalk = true, axis = "NS" })
				table.insert(edges, { a = index[`{i},{j},3`], b = index[`{i + 1},{j},4`], crosswalk = true, axis = "NS" })
			end
			if j < CityLayout.N then
				table.insert(edges, { a = index[`{i},{j},4`], b = index[`{i},{j + 1},1`], crosswalk = true, axis = "EW" })
				table.insert(edges, { a = index[`{i},{j},3`], b = index[`{i},{j + 1},2`], crosswalk = true, axis = "EW" })
			end
		end
	end
	return nodes, edges
end

-- Intersections (for traffic lights).
function CityLayout.intersections(): { Vector3 }
	local out = {}
	for kz = -CityLayout.N - 1, CityLayout.N do
		for kx = -CityLayout.N - 1, CityLayout.N do
			table.insert(out, Vector3.new(CityLayout.streetCoord(kx), 0, CityLayout.streetCoord(kz)))
		end
	end
	return out
end

-- Stable per-block random seed.
function CityLayout.seed(i: number, j: number): number
	return (i + 50) * 7919 + (j + 50) * 104729
end

return CityLayout

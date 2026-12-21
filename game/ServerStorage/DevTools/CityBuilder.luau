--!strict
-- Edit-mode city builder. Call one block at a time (keeps each run_luau under ~400 parts):
--   CityBuilder.buildGround(); CityBuilder.buildStreets(); CityBuilder.buildBlock(i, j) for every block.
-- Everything goes under Workspace.City (Ground, Streets, Regions/<Region>/Block_i_j).
-- Deterministic: the same (i, j) always gives the same block.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CityLayout = require(ReplicatedStorage.Shared.City.CityLayout)
local Kit = require(script.Parent.CityKit)

local rgb = Kit.rgb
local CityBuilder = {}

local BODY = { rgb(170, 205, 240), rgb(165, 225, 200), rgb(200, 180, 235), rgb(250, 185, 205), rgb(250, 225, 140), rgb(215, 218, 225), rgb(240, 200, 170) }
local TRIM = { rgb(245, 245, 240), rgb(60, 70, 92), rgb(205, 205, 210) }
local GLASS = { rgb(110, 170, 220), rgb(90, 140, 190), rgb(140, 200, 230) }
local LEAF = { rgb(80, 185, 80), rgb(60, 160, 75), rgb(110, 200, 70) }
local CONTAINER = { rgb(220, 70, 50), rgb(40, 120, 200), rgb(250, 190, 40), rgb(60, 160, 90), rgb(240, 120, 40), rgb(130, 90, 170) }

local SHOPS = { "PADARIA", "FARMÁCIA", "MERCADO", "LIVRARIA", "SAPATARIA", "PIZZARIA", "LANCHONETE", "ÓTICA", "PET SHOP", "BRINQUEDOS", "ELETRÔNICOS", "CAFÉ", "SORVETERIA", "FLORICULTURA", "BANCO", "ACADEMIA", "SALÃO", "PAPELARIA", "MODA", "RELOJOARIA" }
local OFFICES = { "SEGUROS", "ESCRITÓRIOS", "TORRE NORTE", "EDIFÍCIO CENTRAL", "JORNAL DA CIDADE", "RÁDIO 98", "TECNOLOGIA", "ADVOCACIA", "CONSULTÓRIOS", "BANCO DO POVO" }
local HOTELS = { "HOTEL AURORA", "HOTEL MIRANTE", "HOTEL ESTRELA", "HOTEL BRISA", "HOTEL PALMEIRAS", "HOTEL ATLÂNTICO", "POUSADA DO SOL", "HOTEL PRIMAVERA", "HOTEL CENTRAL", "HOTEL DO PORTO", "HOTEL COLINA" }

-- Blocks whose first building gets a walk-in ground floor (about 10 in the whole city).
local INTERIOR_BLOCKS: { [string]: boolean } = {
	["2,-1"] = true, -- Shopping Galeria
	["-2,-2"] = true, -- Hospital
	["-2,1"] = true, -- Escola
	["2,-3"] = true,
	["3,0"] = true,
	["1,-4"] = true,
	["-1,1"] = true,
	["1,1"] = true,
	["-3,-1"] = true,
	["0,2"] = true, -- Grande Hotel
}

local function pick<T>(list: { T }, rng: Random): T
	return list[rng:NextInteger(1, #list)]
end

local function root(): Folder
	local city = Workspace:FindFirstChild("City")
	if city == nil then
		city = Instance.new("Folder")
		city.Name = "City"
		city.Parent = Workspace
	end
	return city :: Folder
end

local function sub(parent: Instance, name: string, class: string?): Instance
	local f = parent:FindFirstChild(name)
	if f == nil then
		f = Instance.new(class or "Folder")
		f.Name = name
		f.Parent = parent
	end
	return f :: Instance
end

local function darker(c: Color3, k: number): Color3
	return c:Lerp(Color3.new(0, 0, 0), k)
end

-- Quadrant helpers: qx, qz in {-1, 1}. Returns building centre and its two outer faces.
local function quadrant(c: Vector3, qx: number, qz: number, w: number, d: number): (number, number, { string })
	local half = CityLayout.LOT / 2
	local x = c.X + qx * (half - 1 - w / 2)
	local z = c.Z + qz * (half - 1 - d / 2)
	local faceZ = if qz < 0 then "N" else "S"
	local faceX = if qx < 0 then "W" else "E"
	return x, z, { faceZ, faceX }
end

-- Sidewalk props around a block ------------------------------------------------------------
local function sidewalkProps(parent: Instance, i: number, j: number, region: string, rng: Random)
	local c = CityLayout.blockCenter(i, j)
	local edge = (CityLayout.BLOCK - CityLayout.STREET) / 2 - 1.2 -- curb side of the sidewalk
	local sides = {
		{ n = Vector3.new(0, 0, -1), a = Vector3.new(1, 0, 0) },
		{ n = Vector3.new(0, 0, 1), a = Vector3.new(1, 0, 0) },
		{ n = Vector3.new(1, 0, 0), a = Vector3.new(0, 0, 1) },
		{ n = Vector3.new(-1, 0, 0), a = Vector3.new(0, 0, 1) },
	}
	local lamps = {}
	local leafy = region == "Casas" or region == "Parque" or region == "Cemiterio"
	for s, side in sides do
		local base = c + side.n * edge
		local lampAt = base + side.a * (if s % 2 == 0 then 30 else -30)
		local lamp = Kit.lamp(parent, lampAt.X, lampAt.Z, side.n)
		table.insert(lamps, lamp)
		local treeOffsets = if leafy then { -70, 70 } else { if s % 2 == 0 then -60 else 60 }
		for _, off in treeOffsets do
			local tp = base + side.a * off
			Kit.tree(parent, tp.X, tp.Z, pick(LEAF, rng), 1 + rng:NextNumber() * 0.25)
		end
	end
	-- region extras (each block gets two, rotating through the list so neighbours differ)
	local extras = {}
	if region == "Centro" or region == "Hoteis" then
		extras = { "busStop", "bin", "newsstand", "hydrant", "bench" }
	elseif region == "Comercial" then
		extras = { "newsstand", "bin", "bench", "hydrant", "busStop" }
	elseif region == "Casas" then
		extras = { "hydrant", "bench", "bin" }
	elseif region == "Industrial" or region == "Porto" then
		extras = { "hydrant", "bin" }
	else
		extras = { "bench", "bin", "hydrant" }
	end
	for k = 1, 2 do
		local kind = extras[((i * 3 + j * 5 + k) % #extras) + 1]
		local side = sides[((i + j + k) % 4) + 1]
		local p = c + side.n * (edge + 0.4) + side.a * (if k == 1 then 85 else -85) -- curb side, clear of the walking line
		local yaw = math.deg(math.atan2(side.n.X, side.n.Z))
		if kind == "busStop" then
			local q = c + side.n * (edge - 0.6) + side.a * (if k == 1 then 85 else -85)
			Kit.busStop(parent, q.X, q.Z, yaw)
		elseif kind == "newsstand" then
			local q = c + side.n * (edge - 4.4) + side.a * (if k == 1 then 85 else -85)
			Kit.newsstand(parent, q.X, q.Z, yaw + 180, pick(BODY, rng))
		elseif kind == "bench" then
			local q = c + side.n * (edge - 4) + side.a * (if k == 1 then 85 else -85)
			Kit.bench(parent, q.X, q.Z, yaw + 180)
		elseif kind == "hydrant" then
			Kit.hydrant(parent, p.X, p.Z)
		else
			Kit.bin(parent, p.X, p.Z)
		end
	end
	-- overhead wires between the four lamps in the houses and industrial zones
	if region == "Casas" or region == "Industrial" then
		for k = 1, #lamps do
			local a = lamps[k]:FindFirstChild("Wire", true) :: Attachment
			local b = lamps[k % #lamps + 1]:FindFirstChild("Wire", true) :: Attachment
			local beam = Instance.new("Beam")
			beam.Name = "Wire"
			beam.Attachment0 = a
			beam.Attachment1 = b
			beam.Width0 = 0.15
			beam.Width1 = 0.15
			beam.Color = ColorSequence.new(rgb(40, 40, 45))
			beam.CurveSize0 = 3
			beam.CurveSize1 = -3
			beam.FaceCamera = true
			beam.Parent = a.Parent
		end
	end
end

local function blockBase(parent: Instance, i: number, j: number, ground: Color3, grass: boolean)
	local c = CityLayout.blockCenter(i, j)
	local inner = CityLayout.BLOCK - CityLayout.STREET
	Kit.part(parent, "Sidewalk", Vector3.new(inner, 1, inner), CFrame.new(c.X, 0.5, c.Z), rgb(222, 220, 214), "wall", { top = "floor" })
	Kit.part(parent, "Lot", Vector3.new(CityLayout.LOT, 0.2, CityLayout.LOT), CFrame.new(c.X, 1.1, c.Z), ground, if grass then "floor" else "wall", { top = "floor" })
end

-- Region recipes ---------------------------------------------------------------------------------

local function officeBlock(parent: Instance, i: number, j: number, rng: Random, style: string)
	local c = CityLayout.blockCenter(i, j)
	local layout = (i + 2 * j) % 3
	local interiorLeft = INTERIOR_BLOCKS[`{i},{j}`] == true
	local function one(name: string, x: number, z: number, w: number, d: number, fronts: { string }, floors: number)
		local body = pick(BODY, rng)
		local sign: string? = nil
		if style == "hotel" then
			sign = HOTELS[((i + 7) * 3 + (j + 7) + #parent:GetChildren()) % #HOTELS + 1]
		elseif rng:NextNumber() < 0.6 then
			sign = pick(OFFICES, rng)
		end
		Kit.building(parent, {
			name = name, x = x, z = z, w = w, d = d, floors = floors,
			body = body, trim = pick(TRIM, rng), glass = pick(GLASS, rng), roofColor = darker(body, 0.25),
			fronts = fronts, style = style, sign = sign, signColor = darker(body, 0.45),
			interior = interiorLeft, roof = if rng:NextNumber() < 0.45 then "stepped" else "flat",
		})
		interiorLeft = false
	end
	local minF, maxF = if style == "hotel" then 7 else 6, if style == "hotel" then 12 else 13
	if layout == 0 then
		for _, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			local w, d = rng:NextInteger(70, 90), rng:NextInteger(70, 90)
			local x, z, fronts = quadrant(c, q[1], q[2], w, d)
			one(`Building_{q[1]}_{q[2]}`, x, z, w, d, fronts, rng:NextInteger(minF, maxF))
		end
	elseif layout == 1 then
		-- one wide slab on the north half, two towers south
		local w, d = 200, rng:NextInteger(70, 85)
		one("Building_N", c.X, c.Z - (CityLayout.LOT / 2 - 1 - d / 2), w, d, { "N", "E", "W", "S" }, rng:NextInteger(minF - 2, minF + 2))
		for _, qx in { -1, 1 } do
			local bw, bd = rng:NextInteger(70, 88), rng:NextInteger(70, 88)
			local x, z, fronts = quadrant(c, qx, 1, bw, bd)
			one(`Building_S{qx}`, x, z, bw, bd, fronts, rng:NextInteger(minF, maxF))
		end
	else
		-- three towers and a small square with trees in one corner
		local open = { (i + j) % 2 == 0 and -1 or 1, -1 }
		for _, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			if q[1] == open[1] and q[2] == open[2] then
				local x, z = c.X + q[1] * 52, c.Z + q[2] * 52
				Kit.part(parent, "MiniSquare", Vector3.new(90, 0.4, 90), CFrame.new(x, 1.4, z), rgb(236, 226, 205), "floor", { decor = true })
				for k = 0, 3 do
					Kit.tree(parent, x + (k % 2 - 0.5) * 50, z + (k // 2 - 0.5) * 50, pick(LEAF, rng), 1.3)
				end
				Kit.bench(parent, x, z + 10, 0)
				Kit.bench(parent, x, z - 10, 180)
			else
				local w, d = rng:NextInteger(72, 90), rng:NextInteger(72, 90)
				local x, z, fronts = quadrant(c, q[1], q[2], w, d)
				one(`Building_{q[1]}_{q[2]}`, x, z, w, d, fronts, rng:NextInteger(minF, maxF))
			end
		end
	end
end

local function twinTowers(parent: Instance, i: number, j: number)
	local c = CityLayout.blockCenter(i, j)
	local function tower(name: string, x: number)
		Kit.building(parent, {
			name = name, x = x, z = c.Z, w = 64, d = 64, floors = 22,
			body = rgb(170, 205, 240), trim = rgb(245, 245, 240), glass = rgb(90, 150, 210), roofColor = rgb(120, 150, 190),
			fronts = { "S", "N", if x < c.X then "W" else "E" }, style = "office", sign = if x < c.X then "TORRE OESTE" else "TORRE LESTE",
			signColor = rgb(60, 90, 140), roof = "stepped",
		})
	end
	tower("TwinTowerWest", c.X - 55)
	tower("TwinTowerEast", c.X + 55)
	local bridge = Kit.model(parent, "SkyBridge")
	local y = 1 + 14 * 12
	Kit.part(bridge, "Deck", Vector3.new(48, 1.2, 14), CFrame.new(c.X, y, c.Z), rgb(245, 245, 240), "floor")
	Kit.part(bridge, "Glass", Vector3.new(46, 7, 12), CFrame.new(c.X, y + 4.2, c.Z), rgb(160, 210, 240), "glass", { transparency = 0.35, tags = { "WindowGlass" }, breakKind = "Glass" })
	Kit.part(bridge, "Roof", Vector3.new(48, 1, 14), CFrame.new(c.X, y + 8.2, c.Z), rgb(245, 245, 240), "trim")
	for k = -1, 1, 2 do
		Kit.part(bridge, "Plaza", Vector3.new(60, 0.4, 40), CFrame.new(c.X + k * 55, 1.4, c.Z + k * 70), rgb(236, 226, 205), "floor", { decor = true })
	end
	Kit.tree(parent, c.X, c.Z - 75, LEAF[1], 1.5)
	Kit.tree(parent, c.X, c.Z + 75, LEAF[2], 1.5)
end

local function shopBlock(parent: Instance, i: number, j: number, rng: Random)
	local c = CityLayout.blockCenter(i, j)
	local interiorLeft = INTERIOR_BLOCKS[`{i},{j}`] == true
	local layout = (i + 2 * j) % 3
	local n = 0
	for _, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local skipBack = layout == 2 and q[2] == 1 and q[1] == 1
		if skipBack then
			-- parking corner
			local x, z = c.X + 52, c.Z + 52
			Kit.part(parent, "Parking", Vector3.new(96, 0.3, 96), CFrame.new(x, 1.35, z), rgb(80, 82, 90), "floor")
			for k = -2, 2 do
				Kit.part(parent, "ParkingLine", Vector3.new(0.5, 0.1, 18), CFrame.new(x + k * 16, 1.55, z - 20), rgb(240, 240, 235), "plain", { decor = true, collide = false })
			end
			continue
		end
		-- two narrow shops per quadrant, side by side along the N/S street
		for k = 0, 1 do
			n += 1
			local w, d = 46, rng:NextInteger(44, 70)
			local half = CityLayout.LOT / 2
			local x = c.X + q[1] * (half - 1 - w / 2 - k * (w + 2))
			local z = c.Z + q[2] * (half - 1 - d / 2)
			local fronts = { if q[2] < 0 then "N" else "S" }
			if k == 0 then
				table.insert(fronts, if q[1] < 0 then "W" else "E")
			end
			local body = BODY[((i * 5 + j * 3 + n) % #BODY) + 1]
			Kit.building(parent, {
				name = `Shop_{n}`, x = x, z = z, w = w, d = d, floors = if layout == 1 then rng:NextInteger(3, 5) else rng:NextInteger(2, 4),
				body = body, trim = pick(TRIM, rng), glass = pick(GLASS, rng), roofColor = darker(body, 0.25),
				fronts = fronts, style = if k == 0 then "shop" else "apartment", sign = SHOPS[((i * 7 + j * 11 + n) % #SHOPS) + 1],
				signColor = darker(body, 0.5), interior = interiorLeft, roof = if n % 3 == 0 then "stepped" else "flat",
			})
			interiorLeft = false
		end
	end
end

local function mallBlock(parent: Instance, i: number, j: number)
	local c = CityLayout.blockCenter(i, j)
	Kit.building(parent, {
		name = "ShoppingGaleria", x = c.X, z = c.Z, w = 196, d = 150, floors = 4, floorH = 13,
		body = rgb(250, 185, 205), trim = rgb(245, 245, 240), glass = rgb(140, 200, 230), roofColor = rgb(200, 120, 150),
		fronts = { "N", "W", "E", "S" }, style = "mall", sign = "SHOPPING GALERIA", signColor = rgb(200, 60, 120),
		interior = true, roof = "flat",
	})
	local m = parent:FindFirstChild("ShoppingGaleria") :: Model
	Kit.part(m, "Skylight", Vector3.new(60, 4, 40), CFrame.new(c.X, 1 + 52 + 3.5, c.Z), rgb(160, 210, 240), "glass", { transparency = 0.25, tags = { "WindowGlass" }, breakKind = "Glass" })
end

local function hospitalBlock(parent: Instance, i: number, j: number, rng: Random)
	local c = CityLayout.blockCenter(i, j)
	if i == -2 and j == -2 then
		Kit.building(parent, {
			name = "Hospital", x = c.X, z = c.Z + 20, w = 190, d = 120, floors = 7,
			body = rgb(245, 248, 250), trim = rgb(120, 200, 180), glass = rgb(120, 190, 220), roofColor = rgb(190, 215, 210),
			fronts = { "N", "E", "W", "S" }, style = "office", sign = "HOSPITAL MUNICIPAL", signColor = rgb(220, 50, 60), interior = true, roof = "flat",
		})
		local m = parent:FindFirstChild("Hospital") :: Model
		local top = 1 + 7 * 12
		-- red cross on the facade, helipad on the roof, ambulance canopy
		Kit.part(m, "CrossV", Vector3.new(6, 18, 1), CFrame.new(c.X + 60, 60, c.Z + 20 - 60 - 1.2), rgb(225, 45, 55), "trim")
		Kit.part(m, "CrossH", Vector3.new(18, 6, 1), CFrame.new(c.X + 60, 60, c.Z + 20 - 60 - 1.2), rgb(225, 45, 55), "trim")
		Kit.part(m, "Helipad", Vector3.new(44, 1, 44), CFrame.new(c.X, top + 2.2, c.Z + 20), rgb(70, 75, 85), "floor")
		Kit.part(m, "HeliH1", Vector3.new(3, 0.2, 18), CFrame.new(c.X - 6, top + 2.8, c.Z + 20), rgb(245, 245, 245), "plain", { decor = true })
		Kit.part(m, "HeliH2", Vector3.new(3, 0.2, 18), CFrame.new(c.X + 6, top + 2.8, c.Z + 20), rgb(245, 245, 245), "plain", { decor = true })
		Kit.part(m, "HeliH3", Vector3.new(12, 0.2, 3), CFrame.new(c.X, top + 2.8, c.Z + 20), rgb(245, 245, 245), "plain", { decor = true })
		Kit.part(m, "Canopy", Vector3.new(40, 1, 14), CFrame.new(c.X - 50, 11, c.Z + 20 - 60 - 7), rgb(120, 200, 180), "roof")
		for k = -1, 1, 2 do
			Kit.part(m, "CanopyPost", Vector3.new(1, 10, 1), CFrame.new(c.X - 50 + k * 18, 6, c.Z + 20 - 60 - 13), rgb(245, 245, 245), "trim", { decor = true })
		end
	else
		officeBlock(parent, i, j, rng, if (i + j) % 2 == 0 then "apartment" else "office")
	end
end

local function schoolBlock(parent: Instance, i: number, j: number, rng: Random)
	local c = CityLayout.blockCenter(i, j)
	if i == -2 and j == 1 then
		Kit.building(parent, {
			name = "Escola", x = c.X, z = c.Z - 60, w = 190, d = 80, floors = 3,
			body = rgb(250, 225, 140), trim = rgb(90, 170, 240), glass = rgb(140, 200, 230), roofColor = rgb(230, 120, 90),
			fronts = { "N", "W", "E", "S" }, style = "school", sign = "ESCOLA MUNICIPAL", signColor = rgb(60, 130, 210), interior = true, roof = "stepped",
		})
		-- quadra (sports court) with lines, hoops and a low fence
		local cz = c.Z + 55
		Kit.part(parent, "Court", Vector3.new(120, 0.4, 70), CFrame.new(c.X, 1.4, cz), rgb(70, 150, 200), "floor")
		Kit.part(parent, "CourtInner", Vector3.new(100, 0.1, 54), CFrame.new(c.X, 1.65, cz), rgb(80, 175, 110), "plain", { decor = true, collide = false })
		Kit.part(parent, "CourtLine", Vector3.new(0.6, 0.12, 54), CFrame.new(c.X, 1.72, cz), rgb(245, 245, 245), "plain", { decor = true, collide = false })
		for k = -1, 1, 2 do
			Kit.part(parent, "HoopPole", Vector3.new(0.8, 12, 0.8), CFrame.new(c.X + k * 52, 7.6, cz), rgb(60, 60, 70), "trim")
			Kit.part(parent, "HoopBoard", Vector3.new(0.4, 4, 6), CFrame.new(c.X + k * 51, 12.6, cz), rgb(245, 245, 245), "trim", { decor = true })
			Kit.part(parent, "FenceLong", Vector3.new(124, 4, 0.4), CFrame.new(c.X, 3.6, cz + k * 37), rgb(90, 170, 240), "trim", { transparency = 0.2 })
		end
	elseif i == -3 and j == 1 then
		-- playground and trees
		local x, z = c.X, c.Z
		Kit.part(parent, "Sand", Vector3.new(80, 0.4, 60), CFrame.new(x, 1.4, z), rgb(240, 220, 160), "floor")
		Kit.part(parent, "SlideTower", Vector3.new(8, 10, 8), CFrame.new(x - 20, 6.6, z), rgb(240, 90, 80), "wall", { top = "roof" })
		Kit.part(parent, "Slide", Vector3.new(4, 10, 16), CFrame.new(x - 20, 6.6, z + 12) * CFrame.Angles(0, math.rad(180), 0), rgb(255, 210, 60), "trim", { wedge = true })
		for k = -1, 1, 2 do
			Kit.part(parent, "SwingPost", Vector3.new(1, 12, 1), CFrame.new(x + 15 + k * 8, 7.4, z - 10), rgb(90, 170, 240), "trim")
		end
		Kit.part(parent, "SwingBar", Vector3.new(18, 1, 1), CFrame.new(x + 15, 13.4, z - 10), rgb(90, 170, 240), "trim")
		for k = 0, 5 do
			Kit.tree(parent, x - 80 + k * 32, z + 70, pick(LEAF, rng), 1.2)
			Kit.tree(parent, x - 80 + k * 32, z - 70, pick(LEAF, rng), 1.2)
		end
	else
		officeBlock(parent, i, j, rng, "apartment")
	end
end

local function parkBlock(parent: Instance, i: number, j: number, rng: Random)
	local c = CityLayout.blockCenter(i, j)
	-- crossing paths
	Kit.part(parent, "PathNS", Vector3.new(12, 0.3, CityLayout.LOT), CFrame.new(c.X, 1.35, c.Z), rgb(236, 210, 160), "floor", { decor = true })
	Kit.part(parent, "PathEW", Vector3.new(CityLayout.LOT, 0.32, 12), CFrame.new(c.X, 1.36, c.Z), rgb(236, 210, 160), "floor", { decor = true })
	if i == -4 and j == -1 then
		-- the lake, with a stone rim and a little pier
		Kit.part(parent, "LakeBed", Vector3.new(160, 0.4, 140), CFrame.new(c.X + 0, 1.3, c.Z + 0), rgb(70, 130, 170), "plain")
		Kit.part(parent, "Water", Vector3.new(156, 1.2, 136), CFrame.new(c.X, 1.9, c.Z), rgb(90, 180, 230), "plain", { transparency = 0.25, collide = false, decor = true })
		for _, s in { { 0, -71, 164, 3 }, { 0, 71, 164, 3 }, { -81, 0, 3, 140 }, { 81, 0, 3, 140 } } do
			Kit.part(parent, "Rim", Vector3.new(s[3], 2, s[4]), CFrame.new(c.X + s[1], 2.2, c.Z + s[2]), rgb(205, 205, 210), "trim")
		end
		Kit.part(parent, "Pier", Vector3.new(10, 1, 40), CFrame.new(c.X + 40, 2.6, c.Z + 50), rgb(170, 115, 70), "floor")
		for k = 0, 2 do
			Kit.part(parent, "LilyPad", Vector3.new(4, 0.2, 4), CFrame.new(c.X - 40 + k * 12, 2.55, c.Z - 30 + k * 7), rgb(80, 170, 80), "plain", { decor = true, collide = false })
		end
	elseif i == -4 and j == 0 then
		-- coreto (bandstand), the park landmark
		local m = Kit.model(parent, "Coreto")
		Kit.part(m, "Base", Vector3.new(36, 3, 36), CFrame.new(c.X, 2.5, c.Z), rgb(245, 245, 240), "trim", { top = "floor" })
		Kit.part(m, "Step", Vector3.new(14, 1.5, 4), CFrame.new(c.X, 1.75, c.Z + 20), rgb(245, 245, 240), "trim")
		for _, s in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			Kit.part(m, "Column", Vector3.new(2, 12, 2), CFrame.new(c.X + s[1] * 15, 10, c.Z + s[2] * 15), rgb(250, 250, 250), "trim")
		end
		Kit.part(m, "Roof1", Vector3.new(40, 2, 40), CFrame.new(c.X, 17, c.Z), rgb(230, 90, 90), "wall", { top = "roof" })
		Kit.part(m, "Roof2", Vector3.new(28, 2.4, 28), CFrame.new(c.X, 19.2, c.Z), rgb(210, 75, 75), "wall", { top = "roof" })
		Kit.part(m, "Roof3", Vector3.new(16, 2.4, 16), CFrame.new(c.X, 21.6, c.Z), rgb(190, 60, 60), "wall", { top = "roof" })
		Kit.part(m, "Finial", Vector3.new(3, 3, 3), CFrame.new(c.X, 24.3, c.Z) * CFrame.Angles(0, math.rad(45), 0), rgb(240, 190, 60), "trim")
	end
	-- trees in the four lawns
	for _, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local count = if (i == -4 and j == -1) then 1 else 3
		for k = 1, count do
			local x = c.X + q[1] * rng:NextInteger(25, 90)
			local z = c.Z + q[2] * rng:NextInteger(25, 90)
			Kit.tree(parent, x, z, pick(LEAF, rng), 1.2 + rng:NextNumber() * 0.5)
		end
		Kit.bench(parent, c.X + q[1] * 12, c.Z + q[2] * 40, if q[1] < 0 then 90 else -90)
	end
end

local ROOFS = { rgb(200, 90, 80), rgb(90, 110, 160), rgb(120, 90, 70), rgb(80, 140, 110), rgb(170, 110, 190) }

local function houseBlock(parent: Instance, i: number, j: number, rng: Random)
	local c = CityLayout.blockCenter(i, j)
	local n = 0
	local half = CityLayout.LOT / 2
	local function home(x: number, z: number, face: string)
		n += 1
		local body = BODY[((i * 3 + j * 7 + n) % #BODY) + 1]
		local roof = ROOFS[((n + i * 2 + j) % #ROOFS) + 1]
		local w = rng:NextInteger(30, 38)
		Kit.house(parent, `House_{n}`, x, z, face, body, roof, if rng:NextNumber() < 0.5 then 2 else 1, w, rng:NextInteger(26, 30))
	end
	-- four houses on the north and south streets, one in the middle of the east and west streets
	local count = 4
	for _, face in { "N", "S" } do
		local zs = if face == "N" then -1 else 1
		for k = 1, count do
			local x = c.X - half + (k - 0.5) * (2 * half / count) + rng:NextInteger(-3, 3)
			home(x, c.Z + zs * (half - 1 - 15 - 9), face)
		end
	end
	for _, face in { "W", "E" } do
		local xs = if face == "W" then -1 else 1
		home(c.X + xs * (half - 1 - 15 - 9), c.Z, face)
	end
	-- back gardens: trees, and a pool or a playhouse (alternating so neighbours differ)
	for k = 0, 3 do
		Kit.tree(parent, c.X - 60 + k * 40, c.Z + (if k % 2 == 0 then -18 else 18), pick(LEAF, rng), 1.2 + rng:NextNumber() * 0.4)
	end
	if (i + j) % 2 == 0 then
		Kit.part(parent, "PoolRim", Vector3.new(30, 1.2, 18), CFrame.new(c.X, 1.8, c.Z), rgb(245, 245, 240), "trim", { top = "floor" })
		Kit.part(parent, "Pool", Vector3.new(26, 0.4, 14), CFrame.new(c.X, 2.3, c.Z), rgb(90, 200, 235), "plain", { decor = true, collide = false, transparency = 0.1 })
	else
		Kit.part(parent, "Shed", Vector3.new(12, 8, 10), CFrame.new(c.X, 5.2, c.Z), rgb(190, 140, 100), "wall")
		Kit.part(parent, "ShedRoof", Vector3.new(14, 1.4, 12), CFrame.new(c.X, 9.9, c.Z), rgb(120, 80, 60), "trim", { top = "roof" })
	end
end

local function industrialBlock(parent: Instance, i: number, j: number, rng: Random)
	local c = CityLayout.blockCenter(i, j)
	local factory = (i == -2 and j == -4) or (i == -4 and j == -3)
	local body = ({ rgb(200, 200, 195), rgb(215, 210, 190), rgb(185, 195, 205) })[((i + j) % 3) + 1]
	local accent = ({ rgb(250, 190, 40), rgb(240, 120, 40), rgb(60, 140, 200) })[((i * 2 + j) % 3) + 1]
	Kit.warehouse(parent, "WarehouseN", c.X, c.Z - 55, 190, 80, "N", body, accent, factory, if factory then "FÁBRICA" else ("GALPÃO " .. tostring(((i + 6) * 11 + j + 6) % 90 + 10)))
	if (i + j) % 2 == 0 then
		Kit.warehouse(parent, "WarehouseS", c.X, c.Z + 60, 150, 70, "S", darker(body, 0.08), accent, false, nil)
	else
		for k = 0, 5 do
			Kit.container(parent, c.X - 75 + (k % 3) * 30, 1.2 + (k // 3) * 8.6, c.Z + 55, true, pick(CONTAINER, rng))
		end
		Kit.part(parent, "Yard", Vector3.new(190, 0.3, 80), CFrame.new(c.X, 1.35, c.Z + 55), rgb(150, 150, 150), "floor", { decor = true })
		-- fuel tanks with a ladder band, on the east side of the yard
		for k = 0, 1 do
			local tx, tz = c.X + 50 + k * 26, c.Z + 55
			Kit.part(parent, "TankBase", Vector3.new(20, 1.2, 20), CFrame.new(tx, 2, tz), rgb(120, 120, 125), "trim")
			Kit.part(parent, "Tank", Vector3.new(18, 18, 18), CFrame.new(tx, 11.6, tz) * CFrame.Angles(0, 0, math.rad(90)), rgb(235, 235, 230), "wall", { shape = Enum.PartType.Cylinder, breakKind = "Panel" })
			Kit.part(parent, "TankBand", Vector3.new(2, 18.6, 18.6), CFrame.new(tx, 16, tz) * CFrame.Angles(0, 0, math.rad(90)), accent, "trim", { shape = Enum.PartType.Cylinder, decor = true })
		end
	end
	-- pallets and barrels along the front of the big shed
	for k = -2, 2 do
		local px = c.X + k * 34 + 10
		local pz = c.Z - 6
		Kit.part(parent, "Pallet", Vector3.new(6, 1, 6), CFrame.new(px, 1.7, pz), rgb(180, 130, 80), "floor", { decor = true })
		Kit.part(parent, "Crate", Vector3.new(5, 4, 5), CFrame.new(px, 4.2, pz), rgb(200, 155, 95), "wall", { breakKind = "Prop", top = "floor" })
		Kit.part(parent, "Barrel", Vector3.new(4, 3, 3), CFrame.new(px + 6, 3, pz) * CFrame.Angles(0, 0, math.rad(90)), pick(CONTAINER, rng), "trim", { shape = Enum.PartType.Cylinder, breakKind = "Prop" })
	end
end

local function portBlock(parent: Instance, i: number, j: number, rng: Random)
	local c = CityLayout.blockCenter(i, j)
	if i == 5 then
		-- quay: containers inland, crane at the water's edge, bollards along the edge
		for k = 0, 7 do
			local x = c.X - 70 + (k % 4) * 24
			local z = c.Z - 50 + (k // 4) * 60
			local stack = rng:NextInteger(1, 3)
			for s = 0, stack - 1 do
				Kit.container(parent, x, 1.2 + s * 8.6, z, false, pick(CONTAINER, rng))
			end
		end
		if j % 2 == 0 then
			Kit.crane(parent, c.X + 70, c.Z, ({ rgb(240, 120, 40), rgb(250, 190, 40), rgb(60, 140, 200) })[((j + 6) % 3) + 1])
		end
		for k = -3, 3 do
			Kit.part(parent, "Bollard", Vector3.new(1.6, 2, 1.6), CFrame.new(c.X + 102, 2.2, c.Z + k * 30), rgb(60, 60, 65), "trim", { decor = true })
		end
	else
		Kit.warehouse(parent, "PortWarehouse", c.X, c.Z, 180, 120, if j % 2 == 0 then "W" else "E", rgb(185, 195, 205), rgb(240, 120, 40), false, "ARMAZÉM " .. tostring(j + 6))
	end
end

local function cemeteryBlock(parent: Instance, i: number, j: number, rng: Random)
	local c = CityLayout.blockCenter(i, j)
	local half = CityLayout.LOT / 2 - 2
	-- low wall with a gate on the east side (towards the city)
	for _, s in { { 0, -half, 2 * half, 1 }, { 0, half, 2 * half, 1 }, { -half, 0, 1, 2 * half } } do
		Kit.part(parent, "Wall", Vector3.new(s[3], 4, s[4]), CFrame.new(c.X + s[1], 3, c.Z + s[2]), rgb(220, 215, 205), "wall", { top = "roof" })
	end
	for k = -1, 1, 2 do
		Kit.part(parent, "Wall", Vector3.new(1, 4, half - 10), CFrame.new(c.X + half, 3, c.Z + k * (half / 2 + 5)), rgb(220, 215, 205), "wall", { top = "roof" })
		Kit.part(parent, "GatePost", Vector3.new(2.4, 10, 2.4), CFrame.new(c.X + half, 6, c.Z + k * 10), rgb(200, 195, 185), "trim")
	end
	Kit.part(parent, "GateArch", Vector3.new(2.4, 2, 22), CFrame.new(c.X + half, 11.5, c.Z), rgb(200, 195, 185), "trim")
	Kit.part(parent, "Path", Vector3.new(2 * half - 4, 0.3, 10), CFrame.new(c.X, 1.35, c.Z), rgb(225, 215, 195), "floor", { decor = true })
	-- chapel at the far end
	local chapel = Kit.model(parent, "Capela")
	local cx = c.X - 70
	Kit.part(chapel, "Body", Vector3.new(30, 18, 24), CFrame.new(cx, 10, c.Z), rgb(245, 240, 230), "wall")
	Kit.part(chapel, "Roof1", Vector3.new(34, 3, 28), CFrame.new(cx, 20.5, c.Z), rgb(150, 90, 70), "wall", { top = "roof" })
	Kit.part(chapel, "Roof2", Vector3.new(26, 3, 18), CFrame.new(cx, 23.5, c.Z), rgb(130, 75, 60), "wall", { top = "roof" })
	Kit.part(chapel, "Tower", Vector3.new(8, 14, 8), CFrame.new(cx + 13, 31, c.Z), rgb(245, 240, 230), "wall")
	Kit.part(chapel, "TowerTop", Vector3.new(10, 2, 10), CFrame.new(cx + 13, 39, c.Z), rgb(150, 90, 70), "trim")
	Kit.part(chapel, "CrossV", Vector3.new(1, 6, 1), CFrame.new(cx + 13, 43, c.Z), rgb(240, 200, 80), "trim", { decor = true })
	Kit.part(chapel, "CrossH", Vector3.new(1, 1, 4), CFrame.new(cx + 13, 44, c.Z), rgb(240, 200, 80), "trim", { decor = true })
	Kit.part(chapel, "Door", Vector3.new(0.4, 9, 6), CFrame.new(cx + 15.2, 5.5, c.Z), rgb(130, 85, 55), "plain")
	-- neat rows of graves with flowers
	for row = -2, 2 do
		for col = 0, 4 do
			if row ~= 0 then
				local x = c.X - 20 + col * 22
				local z = c.Z + row * 34
				Kit.part(parent, "Grave", Vector3.new(2, 4, 5), CFrame.new(x, 3, z), rgb(200, 200, 210), "trim")
				Kit.part(parent, "Flowers", Vector3.new(4, 0.6, 4), CFrame.new(x + 3.4, 1.5, z), ({ rgb(240, 120, 150), rgb(250, 220, 80), rgb(180, 140, 240) })[((row + col + 5) % 3) + 1], "floor", { decor = true, collide = false })
			end
		end
	end
	for k = 0, 3 do
		Kit.tree(parent, c.X - 90 + k * 60, c.Z - 90, LEAF[2], 1.4)
		Kit.tree(parent, c.X - 90 + k * 60, c.Z + 90, LEAF[2], 1.4)
	end
end

-- Public -----------------------------------------------------------------------------------------

function CityBuilder.buildBlock(i: number, j: number): number
	local region = CityLayout.regionOf(i, j)
	local before = Kit.partCount
	local regions = sub(root(), "Regions")
	local regionFolder = sub(regions, region)
	local name = `Block_{i}_{j}`
	local old = regionFolder:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local block = Kit.model(regionFolder, name)
	block:SetAttribute("Region", region)
	block:SetAttribute("I", i)
	block:SetAttribute("J", j)
	local rng = Random.new(CityLayout.seed(i, j))
	if region == "Praca" then
		sidewalkProps(block, i, j, region, rng)
		return Kit.partCount - before
	end
	local def = CityLayout.Regions[region]
	local grass = region == "Parque" or region == "Casas" or region == "Cemiterio"
	blockBase(block, i, j, def.ground, grass)
	if region == "Centro" then
		if i == 0 and j == -1 then
			twinTowers(block, i, j)
		else
			officeBlock(block, i, j, rng, if (i + j) % 2 == 0 then "office" else "apartment")
		end
	elseif region == "Comercial" then
		if i == 2 and j == -1 then
			mallBlock(block, i, j)
		else
			shopBlock(block, i, j, rng)
		end
	elseif region == "Hoteis" then
		officeBlock(block, i, j, rng, "hotel")
		if i == 0 then
			-- Grande Hotel crown: a tall sign on the roof of the first building
			local first = block:FindFirstChildWhichIsA("Model")
			if first then
				local cf, size = first:GetBoundingBox()
				local sp = Kit.part(first, "RoofSign", Vector3.new(40, 8, 1), CFrame.new(cf.X, cf.Y + size.Y / 2 + 5, cf.Z - 10), rgb(240, 190, 80), "trim", { breakKind = "Panel" })
				Kit.sign(sp, Enum.NormalId.Front, "GRANDE HOTEL", rgb(90, 50, 20))
			end
		end
	elseif region == "Hospital" then
		hospitalBlock(block, i, j, rng)
	elseif region == "Escola" then
		schoolBlock(block, i, j, rng)
	elseif region == "Parque" then
		parkBlock(block, i, j, rng)
	elseif region == "Casas" then
		houseBlock(block, i, j, rng)
	elseif region == "Industrial" then
		industrialBlock(block, i, j, rng)
	elseif region == "Porto" then
		portBlock(block, i, j, rng)
	elseif region == "Cemiterio" then
		cemeteryBlock(block, i, j, rng)
	end
	sidewalkProps(block, i, j, region, rng)
	return Kit.partCount - before
end

function CityBuilder.buildGround(): number
	local before = Kit.partCount
	local city = root()
	local old = city:FindFirstChild("Ground")
	if old then
		old:Destroy()
	end
	local g = sub(city, "Ground")
	local base = Workspace:FindFirstChild("Baseplate") :: BasePart?
	if base then
		base.Size = Vector3.new(3600, 16, 3600)
		base.CFrame = CFrame.new(-300, -8, 0)
		base.Color = rgb(120, 190, 95)
		base.TopSurface = Enum.SurfaceType.Studs
	end
	-- sea to the east of the port
	local ext = CityLayout.EXTENT
	Kit.part(g, "SeaFloor", Vector3.new(900, 1, 3600), CFrame.new(ext + 460, -6, 0), rgb(60, 110, 150), "plain")
	Kit.part(g, "Sea", Vector3.new(900, 1, 3600), CFrame.new(ext + 460, -0.6, 0), rgb(80, 165, 220), "plain", { transparency = 0.2, collide = false })
	Kit.part(g, "QuayWall", Vector3.new(6, 10, 2 * ext), CFrame.new(ext + 3, -4, 0), rgb(150, 150, 155), "wall", { top = "floor" })
	-- a strip of grass hills around the city edge so the world does not end flat
	for _, s in { { 0, -ext - 70 }, { 0, ext + 70 } } do
		Kit.part(g, "Hill", Vector3.new(2 * ext, 10, 60), CFrame.new(s[1], 5, s[2]), rgb(100, 175, 85), "wall", { top = "floor" })
		Kit.part(g, "HillTop", Vector3.new(2 * ext - 80, 8, 30), CFrame.new(s[1], 14, s[2]), rgb(90, 165, 80), "wall", { top = "floor" })
	end
	Kit.part(g, "Hill", Vector3.new(60, 10, 2 * ext), CFrame.new(-ext - 70, 5, 0), rgb(100, 175, 85), "wall", { top = "floor" })
	Kit.part(g, "HillTop", Vector3.new(30, 8, 2 * ext - 80), CFrame.new(-ext - 70, 14, 0), rgb(90, 165, 80), "wall", { top = "floor" })
	return Kit.partCount - before
end

function CityBuilder.buildStreets(): number
	local before = Kit.partCount
	local city = root()
	local old = city:FindFirstChild("Streets")
	if old then
		old:Destroy()
	end
	local s = sub(city, "Streets")
	local ext = CityLayout.EXTENT
	local N = CityLayout.N
	local asphalt = rgb(52, 54, 62)
	for k = -N - 1, N do
		local v = CityLayout.streetCoord(k)
		Kit.part(s, "RoadNS", Vector3.new(CityLayout.STREET, 0.4, 2 * ext), CFrame.new(v, 0.2, 0), asphalt, "wall")
		Kit.part(s, "RoadEW", Vector3.new(2 * ext, 0.42, CityLayout.STREET), CFrame.new(0, 0.21, v), asphalt, "wall")
	end
	-- centre lines between intersections
	local seg = CityLayout.BLOCK - CityLayout.STREET - 2 * 22
	for k = -N - 1, N do
		local v = CityLayout.streetCoord(k)
		for b = -N, N do
			local m = b * CityLayout.BLOCK
			Kit.part(s, "LineNS", Vector3.new(0.6, 0.1, seg), CFrame.new(v, 0.45, m), rgb(250, 205, 60), "plain", { decor = true, collide = false })
			Kit.part(s, "LineEW", Vector3.new(seg, 0.1, 0.6), CFrame.new(m, 0.47, v), rgb(250, 205, 60), "plain", { decor = true, collide = false })
		end
	end
	return Kit.partCount - before
end

local STREET_NAMES_EW = {
	"R. DAS FLORES", "AV. DO PORTO", "R. DO SOL", "AV. CENTRAL", "R. DA PAZ", "AV. DOS HERÓIS",
	"R. DA ESCOLA", "AV. DO PARQUE", "R. DAS PALMEIRAS", "AV. DA LUZ", "R. DO MERCADO", "AV. DO MAR",
}

-- Crosswalks, traffic lights and street signs for one row of intersections (kz): small calls.
function CityBuilder.buildIntersectionsRow(kz: number): number
	local before = Kit.partCount
	local s = sub(root(), "Intersections")
	local rowName = `Row_{kz}`
	local old = s:FindFirstChild(rowName)
	if old then
		old:Destroy()
	end
	local row = Kit.model(s, rowName)
	local N = CityLayout.N
	local white = rgb(245, 245, 240)
	local z = CityLayout.streetCoord(kz)
	for kx = -N - 1, N do
		local x = CityLayout.streetCoord(kx)
		-- crosswalks on the four sides of the intersection
		for _, side in { -1, 1 } do
			for _, off in { -9, 0, 9 } do
				Kit.part(row, "Zebra", Vector3.new(4, 0.1, 6), CFrame.new(x + off, 0.48, z + side * 17), white, "plain", { decor = true, collide = false })
				Kit.part(row, "Zebra", Vector3.new(6, 0.1, 4), CFrame.new(x + side * 17, 0.5, z + off), white, "plain", { decor = true, collide = false })
			end
		end
		-- traffic light on the north-west curb corner (arm over the road), street name sign on the
		-- south-east curb corner; both off the pedestrians' corner point (17, 17)
		Kit.trafficLight(row, x - 14.6, z - 14.6, Vector3.new(1, 0, 0))
		Kit.streetSign(row, x + 14.6, z + 14.6, STREET_NAMES_EW[(kz + N + 1) % #STREET_NAMES_EW + 1])
	end
	return Kit.partCount - before
end

-- Moves the lobby's own road ring out of the way (the city streets replace it).
function CityBuilder.trimLobby(): number
	local lobby = Workspace:FindFirstChild("Lobby")
	local removed = 0
	if lobby then
		local plaza = lobby:FindFirstChild("Plaza")
		if plaza then
			for _, p in plaza:GetChildren() do
				if p.Name == "RoadRing" or p.Name == "LaneDash" or p.Name == "Crosswalk" then
					p:Destroy()
					removed += 1
				elseif p.Name == "Curb" and p:IsA("BasePart") then
					p.Size = Vector3.new(222, 1, 222)
				end
			end
		end
	end
	return removed
end

-- Real match spawns spread through the city (replaces the Slice 1 placeholder ring).
function CityBuilder.buildMatchSpawns(): number
	local old = Workspace:FindFirstChild("MatchSpawns")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "MatchSpawns"
	folder.Parent = Workspace
	local heroes = sub(folder, "Hero")
	local variants = sub(folder, "Variant")
	local n = 0
	-- heroes on sidewalk corners around the centre; variants on sidewalk corners in far districts
	for _, b in { { -1, -1 }, { 0, -1 }, { -1, 0 }, { 0, 0 }, { -2, 0 }, { 1, 0 }, { -1, 1 }, { 1, -2 } } do
		n += 1
		local x, z = CityLayout.streetCoord(b[1]), CityLayout.streetCoord(b[2])
		Kit.part(heroes, `HeroSpawn{n}`, Vector3.new(8, 0.2, 8), CFrame.new(x - 16.5, 1.1, z + 16.5), rgb(45, 130, 235), "plain", { decor = true, collide = false, transparency = 1 })
	end
	n = 0
	for _, b in { { 3, -4 }, { -5, -4 }, { 3, 3 }, { -4, 3 }, { 4, 0 }, { -5, 0 }, { 0, 4 }, { 0, -5 } } do
		n += 1
		local x, z = CityLayout.streetCoord(b[1]), CityLayout.streetCoord(b[2])
		Kit.part(variants, `VariantSpawn{n}`, Vector3.new(8, 0.2, 8), CFrame.new(x + 16.5, 1.1, z - 16.5), rgb(220, 40, 45), "plain", { decor = true, collide = false, transparency = 1 })
	end
	return n
end

return CityBuilder

--!strict
-- Edit-mode city builder. Call one block at a time (keeps each run_luau under ~400 parts):
--   CityBuilder.buildGround(); CityBuilder.buildStreets(); CityBuilder.buildIntersectionsRow(k);
--   CityBuilder.buildBlock(i, j) for every block; CityBuilder.buildMatchSpawns().
-- Everything goes under Workspace.City (Ground, Streets, Intersections, Regions/<Region>/Block_i_j).
-- Deterministic: the same (i, j) always gives the same block.
--
-- Look: serious and cohesive. Muted stone, brick and tinted glass; no Roblox material textures
-- (see CityKit). Every building is a hollow shell that can be broken and crossed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CityLayout = require(ReplicatedStorage.Shared.City.CityLayout)
local TrafficRules = require(ReplicatedStorage.Shared.City.TrafficRules)
local Kit = require(script.Parent.CityKit)

local rgb = Kit.rgb
local P = Kit.Palettes
local CityBuilder = {}

-- Shared colours ------------------------------------------------------------------------------
local LEAF = { rgb(66, 96, 58), rgb(78, 108, 64), rgb(58, 84, 54) }
local GRASS = rgb(96, 118, 80)
local SIDEWALK = rgb(160, 158, 152)
local CURB = rgb(132, 130, 126)
local PAVING = rgb(150, 146, 138)
local ASPHALT = rgb(78, 79, 82)
local ASPHALT_WORN = rgb(71, 72, 75) -- where the tyres run
local ASPHALT_PATCH = rgb(65, 66, 69) -- repairs
local LINE_WHITE = rgb(220, 215, 200)
local LINE_YELLOW = rgb(200, 160, 60)
local STONE = rgb(176, 172, 164)
local DARK_METAL = rgb(44, 46, 50)
local CONTAINER = { rgb(130, 60, 44), rgb(44, 62, 92), rgb(86, 92, 60), rgb(110, 112, 116), rgb(40, 82, 86), rgb(150, 112, 50) }

local GLASS_TOWERS = { P.blueglass, P.greenglass, P.darkglass, P.bronzeglass }
local STONE_TOWERS = { P.limestone, P.greystone, P.sandstone, P.charcoal }
local MASONRY = { P.redbrick, P.brownstone, P.sandstone, P.limestone, P.greystone, P.charcoal }
local RESIDENTIAL = { P.redbrick, P.brownstone, P.sandstone, P.greystone, P.redbrick, P.limestone }

local SHOPS = { "PADARIA", "FARMÁCIA", "MERCADO", "LIVRARIA", "SAPATARIA", "RESTAURANTE", "CAFÉ", "ÓTICA", "BANCO", "PAPELARIA", "RELOJOARIA", "ALFAIATARIA", "FLORICULTURA", "ANTIQUÁRIO", "CORREIOS", "CARTÓRIO", "LOTÉRICA", "CONSULTÓRIO" }
local OFFICES = { "SEGUROS", "EDIFÍCIO CENTRAL", "JORNAL DA CIDADE", "RÁDIO 98", "ADVOCACIA", "BANCO NACIONAL", "TORRE NORTE", "COMPANHIA ELÉTRICA", "EDIFÍCIO ATLAS", "BOLSA" }
local HOTELS = { "HOTEL AURORA", "HOTEL MIRANTE", "HOTEL ESTRELA", "HOTEL ATLÂNTICO", "HOTEL CENTRAL", "HOTEL IMPERIAL", "HOTEL DO PORTO", "HOTEL COLINA", "HOTEL MAJESTIC", "HOTEL RIVIERA", "HOTEL BELVEDERE" }

-- Blocks whose first building gets a reception desk and columns on the ground floor.
local LOBBY_BLOCKS: { [string]: boolean } = {
	["2,-1"] = true, -- Galeria Central
	["-2,-2"] = true, -- Hospital
	["-2,1"] = true, -- Escola
	["2,-3"] = true,
	["3,0"] = true,
	["1,-2"] = true,
	["-1,1"] = true,
	["1,1"] = true,
	["-1,-1"] = true,
	["0,2"] = true, -- Grande Hotel
	["0,0"] = true, -- Prefeitura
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

-- Quadrant helper: qx, qz in {-1, 1}. Returns building centre and its two street faces.
local function quadrant(c: Vector3, qx: number, qz: number, w: number, d: number): (number, number, { string })
	local half = CityLayout.LOT / 2
	local x = c.X + qx * (half - 1 - w / 2)
	local z = c.Z + qz * (half - 1 - d / 2)
	local faceZ = if qz < 0 then "N" else "S"
	local faceX = if qx < 0 then "W" else "E"
	return x, z, { faceZ, faceX }
end

-- Sidewalk props around a block -----------------------------------------------------------------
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
	local leafy = region == "Parque" or region == "Cemiterio" or region == "Praca"
	for s, side in sides do
		local base = c + side.n * edge
		local lampAt = base + side.a * (if s % 2 == 0 then 30 else -30)
		table.insert(lamps, Kit.lamp(parent, lampAt.X, lampAt.Z, side.n))
		if leafy or region == "Hoteis" or s % 2 == 0 then
			local tp = base + side.a * (if s % 2 == 0 then -60 else 60)
			Kit.tree(parent, tp.X, tp.Z, pick(LEAF, rng), 1 + rng:NextNumber() * 0.2)
		end
	end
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
		local along = if k == 1 then 85 else -85
		local yaw = math.deg(math.atan2(side.n.X, side.n.Z))
		-- "busStop": an empty place; the stops stand where buses run, below
		if kind == "newsstand" then
			local q = c + side.n * (edge - 4.55) + side.a * along
			Kit.newsstand(parent, q.X, q.Z, yaw + 180, rgb(40, 44, 46))
		elseif kind == "bench" then
			local q = c + side.n * (edge - 4) + side.a * along
			Kit.bench(parent, q.X, q.Z, yaw + 180)
		else
			local p = c + side.n * (edge + 0.4) + side.a * along -- curb side, clear of the walking line
			if kind == "hydrant" then
				Kit.hydrant(parent, p.X, p.Z)
			else
				Kit.bin(parent, p.X, p.Z)
			end
		end
	end
	-- overhead wires between the lamps in the residential and industrial zones
	if region == "Casas" or region == "Industrial" then
		for k = 1, #lamps do
			local a = lamps[k]:FindFirstChild("Wire", true) :: Attachment
			local b = lamps[k % #lamps + 1]:FindFirstChild("Wire", true) :: Attachment
			local beam = Instance.new("Beam")
			beam.Name = "Wire"
			beam.Attachment0 = a
			beam.Attachment1 = b
			beam.Width0 = 0.12
			beam.Width1 = 0.12
			beam.Color = ColorSequence.new(rgb(28, 28, 30))
			beam.CurveSize0 = 3
			beam.CurveSize1 = -3
			beam.FaceCamera = true
			beam.Parent = a.Parent
		end
	end
end

local function blockBase(parent: Instance, i: number, j: number, ground: Color3, groundRole: string)
	local c = CityLayout.blockCenter(i, j)
	local inner = CityLayout.BLOCK - CityLayout.STREET
	Kit.part(parent, "Sidewalk", Vector3.new(inner, 1, inner), CFrame.new(c.X, 0.5, c.Z), CURB, "base", { top = "trim" })
	Kit.part(parent, "Pavement", Vector3.new(inner - 1.2, 0.1, inner - 1.2), CFrame.new(c.X, 1.05, c.Z), SIDEWALK, "trim", { decor = true, collide = false })
	Kit.part(parent, "Lot", Vector3.new(CityLayout.LOT, 0.2, CityLayout.LOT), CFrame.new(c.X, 1.1, c.Z), ground, groundRole)
end

local function plaza(parent: Instance, x: number, z: number, w: number, d: number, rng: Random, trees: number)
	Kit.part(parent, "Plaza", Vector3.new(w, 0.3, d), CFrame.new(x, 1.35, z), PAVING, "trim", { decor = true })
	Kit.part(parent, "Lawn", Vector3.new(w * 0.5, 0.4, d * 0.5), CFrame.new(x, 1.45, z), GRASS, "floor", { decor = true })
	for k = 1, trees do
		local a = (k / trees) * math.pi * 2 + 0.4
		Kit.tree(parent, x + math.cos(a) * w * 0.15, z + math.sin(a) * d * 0.15, pick(LEAF, rng), 1.2 + rng:NextNumber() * 0.3)
	end
	Kit.bench(parent, x, z + d * 0.33, 0)
	Kit.bench(parent, x, z - d * 0.33, 180)
end

-- Region recipes ---------------------------------------------------------------------------------

local function takeLobby(i: number, j: number, used: { boolean }): boolean
	if used[1] then
		return false
	end
	if LOBBY_BLOCKS[`{i},{j}`] then
		used[1] = true
		return true
	end
	return false
end

local function downtownBlock(parent: Instance, i: number, j: number, rng: Random)
	local c = CityLayout.blockCenter(i, j)
	local used = { false }
	local layout = (i * 2 + j) % 3
	local function tower(name: string, x: number, z: number, w: number, d: number, fronts: { string }, floors: number)
		local glass = rng:NextNumber() < 0.6
		Kit.building(parent, {
			name = name, x = x, z = z, w = w, d = d, floors = floors,
			style = if glass then "glass" else "classic",
			palette = if glass then pick(GLASS_TOWERS, rng) else pick(STONE_TOWERS, rng),
			fronts = fronts, sign = if rng:NextNumber() < 0.5 then pick(OFFICES, rng) else nil,
			crown = if glass then (if rng:NextNumber() < 0.4 then "antenna" else "ac") else (if rng:NextNumber() < 0.5 then "steps" else "tank"),
			lobby = takeLobby(i, j, used),
		})
	end
	if layout == 0 then
		for _, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			local w, d = rng:NextInteger(72, 88), rng:NextInteger(72, 88)
			local x, z, fronts = quadrant(c, q[1], q[2], w, d)
			tower(`Tower_{q[1]}_{q[2]}`, x, z, w, d, fronts, rng:NextInteger(14, 26))
		end
	elseif layout == 1 then
		-- one wide slab building on the north half, two towers south
		local d = rng:NextInteger(72, 84)
		tower("Tower_N", c.X, c.Z - (CityLayout.LOT / 2 - 1 - d / 2), 200, d, { "N", "E", "W", "S" }, rng:NextInteger(10, 15))
		for _, qx in { -1, 1 } do
			local bw, bd = rng:NextInteger(72, 88), rng:NextInteger(72, 88)
			local x, z, fronts = quadrant(c, qx, 1, bw, bd)
			tower(`Tower_S{qx}`, x, z, bw, bd, fronts, rng:NextInteger(18, 30))
		end
	else
		-- three towers and a paved square in one corner
		local open = if (i + j) % 2 == 0 then -1 else 1
		for _, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			if q[1] == open and q[2] == -1 then
				plaza(parent, c.X + q[1] * 52, c.Z - 52, 96, 96, rng, 3)
			else
				local w, d = rng:NextInteger(74, 90), rng:NextInteger(74, 90)
				local x, z, fronts = quadrant(c, q[1], q[2], w, d)
				tower(`Tower_{q[1]}_{q[2]}`, x, z, w, d, fronts, rng:NextInteger(16, 28))
			end
		end
	end
end

local function twinTowers(parent: Instance, i: number, j: number)
	local c = CityLayout.blockCenter(i, j)
	for _, side in { { "TwinTowerWest", -1, "TORRE OESTE" }, { "TwinTowerEast", 1, "TORRE LESTE" } } do
		local sx = side[2] :: number
		Kit.building(parent, {
			name = side[1] :: string, x = c.X + sx * 52, z = c.Z, w = 66, d = 66, floors = 30,
			style = "glass", palette = P.darkglass, fronts = { "S", "N", if sx < 0 then "W" else "E" },
			sign = side[3] :: string, crown = "antenna", lobby = sx < 0,
		})
	end
	local bridge = Kit.model(parent, "SkyBridge")
	local y = 1.2 + 16 * 12
	Kit.part(bridge, "Deck", Vector3.new(40, 1.4, 14), CFrame.new(c.X, y, c.Z), rgb(40, 42, 46), "floor")
	Kit.part(bridge, "Glass", Vector3.new(38, 8, 12), CFrame.new(c.X, y + 4.7, c.Z), P.darkglass.glass, "glass", { transparency = 0.3, tags = { "WindowGlass" }, breakKind = "Glass" })
	Kit.part(bridge, "Roof", Vector3.new(40, 1.2, 14), CFrame.new(c.X, y + 9.3, c.Z), rgb(30, 32, 36), "trim")
	plaza(parent, c.X, c.Z - 86, 30, 34, Random.new(7), 0)
	plaza(parent, c.X, c.Z + 86, 30, 34, Random.new(8), 0)
end

local function shopBlock(parent: Instance, i: number, j: number, rng: Random)
	local c = CityLayout.blockCenter(i, j)
	local used = { false }
	local half = CityLayout.LOT / 2
	local n = 0
	local function shop(name: string, x: number, z: number, w: number, d: number, fronts: { string })
		n += 1
		Kit.building(parent, {
			name = name, x = x, z = z, w = w, d = d, floors = rng:NextInteger(5, 9),
			style = "masonry", palette = MASONRY[((i * 5 + j * 3 + n) % #MASONRY) + 1],
			fronts = fronts, sign = SHOPS[((i * 7 + j * 11 + n) % #SHOPS) + 1], signFont = Enum.Font.Garamond,
			awning = n % 2 == 0, crown = if n % 3 == 0 then "tank" else "ac", lobby = takeLobby(i, j, used),
		})
	end
	-- three buildings: two on the north street (corners), one long on the south street
	local wn = rng:NextInteger(90, 100)
	local dn = rng:NextInteger(70, 90)
	shop("Shop_NW", c.X - (half - 1 - wn / 2), c.Z - (half - 1 - dn / 2), wn, dn, { "N", "W" })
	local we = 200 - wn - 6
	shop("Shop_NE", c.X + (half - 1 - we / 2), c.Z - (half - 1 - dn / 2), we, dn, { "N", "E" })
	local ds = rng:NextInteger(64, 80)
	if (i + j) % 2 == 0 then
		shop("Shop_S", c.X, c.Z + (half - 1 - ds / 2), 206, ds, { "S", "E", "W" })
	else
		-- parking lot behind
		shop("Shop_SW", c.X - (half - 1 - 50), c.Z + (half - 1 - ds / 2), 100, ds, { "S", "W" })
		local x, z = c.X + 52, c.Z + 52
		Kit.part(parent, "Parking", Vector3.new(96, 0.3, 96), CFrame.new(x, 1.35, z), rgb(58, 60, 64), "plain")
		for k = -2, 2 do
			Kit.part(parent, "ParkingLine", Vector3.new(0.5, 0.1, 18), CFrame.new(x + k * 16, 1.55, z - 20), LINE_WHITE, "plain", { decor = true, collide = false })
		end
	end
end

local function mallBlock(parent: Instance, i: number, j: number)
	local c = CityLayout.blockCenter(i, j)
	local m = Kit.building(parent, {
		name = "ShoppingGaleria", x = c.X, z = c.Z, w = 196, d = 150, floors = 4, floorH = 14,
		style = "classic", palette = P.limestone, fronts = { "N", "W", "E", "S" },
		sign = "GALERIA CENTRAL", signFont = Enum.Font.Garamond, crown = "none", lobby = true, bay = 16,
	})
	Kit.part(m, "Skylight", Vector3.new(60, 5, 40), CFrame.new(c.X, 1.2 + 56 + 2.5, c.Z), P.limestone.glass, "glass", { tags = { "WindowGlass" }, breakKind = "Glass" })
	Kit.part(m, "SkylightFrame", Vector3.new(62, 1, 42), CFrame.new(c.X, 1.2 + 56 + 5.5, c.Z), DARK_METAL, "plain", { smooth = true, decor = true })
end

local function hospitalBlock(parent: Instance, i: number, j: number, rng: Random)
	local c = CityLayout.blockCenter(i, j)
	if i == -2 and j == -2 then
		local m = Kit.building(parent, {
			name = "Hospital", x = c.X, z = c.Z + 20, w = 190, d = 120, floors = 8,
			style = "masonry", palette = P.whitestone, fronts = { "N", "E", "W", "S" },
			sign = "HOSPITAL MUNICIPAL", crown = "helipad", lobby = true, bay = 18,
		})
		local front = c.Z + 20 - 60 - 1.2
		Kit.part(m, "CrossV", Vector3.new(5, 16, 0.8), CFrame.new(c.X + 62, 70, front), P.whitestone.accent, "trim")
		Kit.part(m, "CrossH", Vector3.new(16, 5, 0.8), CFrame.new(c.X + 62, 70, front), P.whitestone.accent, "trim")
		Kit.part(m, "Canopy", Vector3.new(40, 1, 14), CFrame.new(c.X - 50, 11, front - 7), rgb(60, 62, 66), "roof")
		for k = -1, 1, 2 do
			Kit.part(m, "CanopyPost", Vector3.new(1, 10, 1), CFrame.new(c.X - 50 + k * 18, 6, front - 13), DARK_METAL, "plain", { smooth = true, decor = true })
		end
	else
		downtownBlock(parent, i, j, rng)
	end
end

local function residentialBlock(parent: Instance, i: number, j: number, rng: Random)
	local c = CityLayout.blockCenter(i, j)
	local half = CityLayout.LOT / 2
	local used = { false }
	local n = 0
	local function flat(x: number, z: number, w: number, d: number, fronts: { string })
		n += 1
		Kit.building(parent, {
			name = `Apartments_{n}`, x = x, z = z, w = w, d = d, floors = rng:NextInteger(4, 5),
			style = "masonry", palette = RESIDENTIAL[((i * 3 + j * 7 + n) % #RESIDENTIAL) + 1],
			fronts = fronts, storefront = n % 2 == 1, sign = if n % 2 == 1 then pick(SHOPS, rng) else nil,
			signFont = Enum.Font.Garamond, awning = n % 2 == 1, crown = if n % 2 == 0 then "tank" else "ac",
			bay = 18, lobby = takeLobby(i, j, used),
		})
	end
	-- two segments on the north and south streets; courtyard garden between them
	local d = 58
	for _, zs in { -1, 1 } do
		local face = if zs < 0 then "N" else "S"
		local w1 = rng:NextInteger(96, 110)
		local w2 = 206 - w1 - 2
		flat(c.X - half + 1 + w1 / 2, c.Z + zs * (half - 1 - d / 2), w1, d, { face, "W" })
		flat(c.X + half - 1 - w2 / 2, c.Z + zs * (half - 1 - d / 2), w2, d, { face, "E" })
	end
	Kit.part(parent, "Courtyard", Vector3.new(190, 0.3, 70), CFrame.new(c.X, 1.35, c.Z), PAVING, "trim", { decor = true })
	Kit.part(parent, "Garden", Vector3.new(120, 0.4, 40), CFrame.new(c.X, 1.45, c.Z), GRASS, "floor", { decor = true })
	for k = -1, 1, 2 do
		Kit.tree(parent, c.X + k * 30, c.Z, pick(LEAF, rng), 1.2 + rng:NextNumber() * 0.3)
	end
	Kit.bench(parent, c.X - 20, c.Z + 26, 0)
	Kit.bench(parent, c.X + 20, c.Z - 26, 180)
end

local function hotelBlock(parent: Instance, i: number, j: number, rng: Random)
	local c = CityLayout.blockCenter(i, j)
	local used = { false }
	local function hotel(name: string, x: number, z: number, w: number, d: number, fronts: { string }, sign: string, grand: boolean)
		local pal = if grand then P.sandstone else pick({ P.limestone, P.sandstone, P.greystone, P.brownstone }, rng)
		local baseFloors = rng:NextInteger(4, 6)
		local m = Kit.building(parent, {
			name = name, x = x, z = z, w = w, d = d, floors = baseFloors, style = "classic", palette = pal,
			fronts = fronts, sign = sign, signFont = Enum.Font.Garamond, crown = "none", awning = true,
			lobby = takeLobby(i, j, used),
		})
		-- setback tower on top of the base
		local tw, td = w - 20, d - 20
		local top = Kit.building(m, {
			name = "Tower", x = x, z = z, w = tw, d = td, floors = if grand then 14 else rng:NextInteger(7, 11),
			style = "classic", palette = pal, fronts = fronts, storefront = false,
			baseY = 1.2 + baseFloors * 12, crown = if grand then "steps" else "tank",
		})
		top:SetAttribute("Hollow", nil)
		if grand then
			local roofY = 1.2 + (baseFloors + 14) * 12
			local sp = Kit.part(m, "RoofSign", Vector3.new(44, 8, 1), CFrame.new(x, roofY + 6, z - td / 2 + 4), rgb(36, 34, 32), "trim", { breakKind = "Panel" })
			Kit.sign(sp, Enum.NormalId.Front, "GRANDE HOTEL", rgb(214, 186, 120), Enum.Font.Garamond)
		end
	end
	local name1 = HOTELS[((i + 7) * 3) % #HOTELS + 1]
	if i == 0 then
		hotel("GrandeHotel", c.X, c.Z - 10, 150, 130, { "N", "E", "W" }, "GRANDE HOTEL", true)
		plaza(parent, c.X, c.Z + 82, 120, 34, rng, 0)
	elseif i % 2 == 0 then
		hotel("Hotel_1", c.X, c.Z, 140, 120, { "N", "S", "E", "W" }, name1, false)
	else
		hotel("Hotel_W", c.X - 54, c.Z, 96, 140, { "N", "W", "S" }, name1, false)
		hotel("Hotel_E", c.X + 54, c.Z, 96, 140, { "N", "E", "S" }, HOTELS[((i + 7) * 3 + 5) % #HOTELS + 1], false)
	end
end

local function schoolBlock(parent: Instance, i: number, j: number, rng: Random)
	local c = CityLayout.blockCenter(i, j)
	if i == -2 and j == 1 then
		Kit.building(parent, {
			name = "Escola", x = c.X, z = c.Z - 60, w = 190, d = 80, floors = 3, floorH = 13,
			style = "masonry", palette = P.redbrick, fronts = { "N", "W", "E", "S" },
			sign = "ESCOLA MUNICIPAL", signFont = Enum.Font.Garamond, crown = "none", lobby = true, bay = 14,
		})
		-- sports court with lines, posts and a fence
		local cz = c.Z + 55
		Kit.part(parent, "Court", Vector3.new(120, 0.4, 70), CFrame.new(c.X, 1.4, cz), rgb(70, 92, 86), "plain")
		Kit.part(parent, "CourtInner", Vector3.new(100, 0.1, 54), CFrame.new(c.X, 1.65, cz), rgb(122, 76, 60), "plain", { decor = true, collide = false })
		Kit.part(parent, "CourtLine", Vector3.new(0.6, 0.12, 54), CFrame.new(c.X, 1.72, cz), LINE_WHITE, "plain", { decor = true, collide = false })
		for k = -1, 1, 2 do
			Kit.part(parent, "HoopPole", Vector3.new(0.8, 12, 0.8), CFrame.new(c.X + k * 52, 7.6, cz), DARK_METAL, "plain", { smooth = true })
			Kit.part(parent, "HoopBoard", Vector3.new(0.4, 4, 6), CFrame.new(c.X + k * 51, 12.6, cz), rgb(210, 208, 200), "trim", { decor = true })
			Kit.part(parent, "FenceLong", Vector3.new(124, 6, 0.3), CFrame.new(c.X, 4.6, cz + k * 37), rgb(50, 54, 56), "plain", { transparency = 0.55 })
		end
	elseif i == -3 and j == 1 then
		plaza(parent, c.X, c.Z, 150, 150, rng, 5)
		for k = 0, 4 do
			Kit.tree(parent, c.X - 80 + k * 40, c.Z + 88, pick(LEAF, rng), 1.2)
			Kit.tree(parent, c.X - 80 + k * 40, c.Z - 88, pick(LEAF, rng), 1.2)
		end
	else
		residentialBlock(parent, i, j, rng)
	end
end

local function parkBlock(parent: Instance, i: number, j: number, rng: Random)
	local c = CityLayout.blockCenter(i, j)
	local path = rgb(140, 132, 118)
	Kit.part(parent, "PathNS", Vector3.new(12, 0.3, CityLayout.LOT), CFrame.new(c.X, 1.35, c.Z), path, "trim", { decor = true })
	Kit.part(parent, "PathEW", Vector3.new(CityLayout.LOT, 0.32, 12), CFrame.new(c.X, 1.36, c.Z), path, "trim", { decor = true })
	if i == -4 and j == -1 then
		-- the lake, with a stone rim and a jetty
		Kit.part(parent, "LakeBed", Vector3.new(160, 0.4, 140), CFrame.new(c.X, 1.3, c.Z), rgb(34, 44, 48), "plain")
		Kit.part(parent, "Water", Vector3.new(156, 1.2, 136), CFrame.new(c.X, 1.9, c.Z), rgb(52, 74, 82), "plain", { transparency = 0.2, collide = false, decor = true, reflectance = 0.15 })
		for _, s in { { 0, -71, 164, 3 }, { 0, 71, 164, 3 }, { -81, 0, 3, 140 }, { 81, 0, 3, 140 } } do
			Kit.part(parent, "Rim", Vector3.new(s[3], 2, s[4]), CFrame.new(c.X + s[1], 2.2, c.Z + s[2]), STONE, "trim")
		end
		Kit.part(parent, "Pier", Vector3.new(10, 1, 40), CFrame.new(c.X + 40, 2.6, c.Z + 50), rgb(92, 72, 56), "floor")
	elseif i == -4 and j == 0 then
		-- coreto (bandstand), the park landmark, in dark stone and metal
		local m = Kit.model(parent, "Coreto")
		Kit.part(m, "Base", Vector3.new(36, 3, 36), CFrame.new(c.X, 2.5, c.Z), STONE, "base", { top = "trim" })
		Kit.part(m, "Step", Vector3.new(14, 1.5, 4), CFrame.new(c.X, 1.75, c.Z + 20), STONE, "trim")
		for _, s in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			Kit.part(m, "Column", Vector3.new(1.6, 12, 1.6), CFrame.new(c.X + s[1] * 15, 10, c.Z + s[2] * 15), DARK_METAL, "plain", { smooth = true })
		end
		Kit.part(m, "Roof1", Vector3.new(40, 1.6, 40), CFrame.new(c.X, 16.8, c.Z), rgb(52, 70, 62), "trim", { top = "roof" })
		Kit.part(m, "Roof2", Vector3.new(28, 2.4, 28), CFrame.new(c.X, 18.8, c.Z), rgb(58, 78, 68), "wall", { top = "roof" })
		Kit.part(m, "Roof3", Vector3.new(14, 2.4, 14), CFrame.new(c.X, 21.2, c.Z), rgb(64, 86, 74), "wall", { top = "roof" })
		Kit.part(m, "Finial", Vector3.new(1, 5, 1), CFrame.new(c.X, 24.9, c.Z), rgb(160, 130, 76), "plain", { smooth = true, decor = true })
	end
	for _, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local count = if i == -4 and j == -1 then 1 else 3
		for _ = 1, count do
			local x = c.X + q[1] * rng:NextInteger(25, 90)
			local z = c.Z + q[2] * rng:NextInteger(25, 90)
			Kit.tree(parent, x, z, pick(LEAF, rng), 1.3 + rng:NextNumber() * 0.5)
		end
		Kit.bench(parent, c.X + q[1] * 12, c.Z + q[2] * 40, if q[1] < 0 then 90 else -90)
	end
end

local function industrialBlock(parent: Instance, i: number, j: number, rng: Random)
	local c = CityLayout.blockCenter(i, j)
	local factory = (i == -2 and j == -4) or (i == -4 and j == -3)
	local pal = ({ P.redbrick, P.brownstone, P.greystone })[((i + j) % 3) + 1]
	Kit.warehouse(parent, "WarehouseN", c.X, c.Z - 55, 190, 80, "N", pal, factory, if factory then "FÁBRICA" else ("GALPÃO " .. tostring(((i + 6) * 11 + j + 6) % 90 + 10)))
	Kit.part(parent, "Yard", Vector3.new(206, 0.3, 110), CFrame.new(c.X, 1.35, c.Z + 48), rgb(78, 78, 78), "plain", { decor = true })
	if (i + j) % 2 == 0 then
		Kit.warehouse(parent, "WarehouseS", c.X, c.Z + 60, 150, 70, "S", if pal == P.redbrick then P.greystone else P.redbrick, false, nil)
	else
		for k = 0, 5 do
			Kit.container(parent, c.X - 75 + (k % 3) * 30, 1.5 + (k // 3) * 8.6, c.Z + 55, true, pick(CONTAINER, rng))
		end
		for k = 0, 1 do
			local tx, tz = c.X + 50 + k * 26, c.Z + 55
			Kit.part(parent, "TankBase", Vector3.new(20, 1.2, 20), CFrame.new(tx, 2, tz), rgb(92, 92, 94), "base")
			Kit.part(parent, "Tank", Vector3.new(18, 18, 18), CFrame.new(tx, 11.6, tz) * CFrame.Angles(0, 0, math.rad(90)), rgb(176, 174, 168), "wall", { shape = Enum.PartType.Cylinder, breakKind = "Panel" })
			Kit.part(parent, "TankBand", Vector3.new(2, 18.6, 18.6), CFrame.new(tx, 16, tz) * CFrame.Angles(0, 0, math.rad(90)), rgb(70, 70, 72), "trim", { shape = Enum.PartType.Cylinder, decor = true })
		end
	end
	for k = -2, 2 do
		local px = c.X + k * 34 + 10
		local pz = c.Z - 6
		Kit.part(parent, "Pallet", Vector3.new(6, 1, 6), CFrame.new(px, 1.7, pz), rgb(110, 86, 62), "floor", { decor = true })
		Kit.part(parent, "Crate", Vector3.new(5, 4, 5), CFrame.new(px, 4.2, pz), rgb(124, 98, 70), "trim", { breakKind = "Prop" })
	end
end

local function portBlock(parent: Instance, i: number, j: number, rng: Random)
	local c = CityLayout.blockCenter(i, j)
	if i == 5 then
		Kit.part(parent, "Quay", Vector3.new(206, 0.3, 206), CFrame.new(c.X, 1.35, c.Z), rgb(86, 86, 86), "plain", { decor = true })
		for k = 0, 7 do
			local x = c.X - 70 + (k % 4) * 24
			local z = c.Z - 50 + (k // 4) * 60
			for s = 0, rng:NextInteger(1, 3) - 1 do
				Kit.container(parent, x, 1.5 + s * 8.6, z, false, pick(CONTAINER, rng))
			end
		end
		if j % 2 == 0 then
			Kit.crane(parent, c.X + 70, c.Z, rgb(150, 62, 42))
		end
		for k = -3, 3 do
			Kit.part(parent, "Bollard", Vector3.new(1.6, 2, 1.6), CFrame.new(c.X + 102, 2.2, c.Z + k * 30), DARK_METAL, "base", { decor = true })
		end
	else
		Kit.warehouse(parent, "PortWarehouse", c.X, c.Z, 180, 120, if j % 2 == 0 then "W" else "E", P.greystone, false, "ARMAZÉM " .. tostring(j + 6))
	end
end

local function cemeteryBlock(parent: Instance, i: number, j: number, rng: Random)
	local c = CityLayout.blockCenter(i, j)
	local half = CityLayout.LOT / 2 - 2
	local wall = rgb(120, 118, 112)
	for _, s in { { 0, -half, 2 * half, 1.2 }, { 0, half, 2 * half, 1.2 }, { -half, 0, 1.2, 2 * half } } do
		Kit.part(parent, "Wall", Vector3.new(s[3], 5, s[4]), CFrame.new(c.X + s[1], 3.5, c.Z + s[2]), wall, "wall", { top = "trim" })
	end
	for k = -1, 1, 2 do
		Kit.part(parent, "Wall", Vector3.new(1.2, 5, half - 10), CFrame.new(c.X + half, 3.5, c.Z + k * (half / 2 + 5)), wall, "wall", { top = "trim" })
		Kit.part(parent, "GatePost", Vector3.new(2.6, 11, 2.6), CFrame.new(c.X + half, 6.5, c.Z + k * 10), rgb(100, 98, 94), "trim")
	end
	Kit.part(parent, "GateArch", Vector3.new(2.6, 2, 22), CFrame.new(c.X + half, 12.5, c.Z), rgb(100, 98, 94), "trim")
	Kit.part(parent, "Path", Vector3.new(2 * half - 4, 0.3, 10), CFrame.new(c.X, 1.35, c.Z), rgb(130, 126, 118), "trim", { decor = true })
	local chapel = Kit.model(parent, "Capela")
	local cx = c.X - 70
	local stone = rgb(150, 146, 138)
	Kit.part(chapel, "Body", Vector3.new(30, 18, 24), CFrame.new(cx, 10, c.Z), stone, "wall")
	Kit.part(chapel, "Plinth", Vector3.new(31, 2, 25), CFrame.new(cx, 2.2, c.Z), rgb(110, 108, 102), "base")
	for k = -1, 1, 2 do
		Kit.part(chapel, "Roof", Vector3.new(34, 2, 15), CFrame.new(cx, 23, c.Z + k * 6.4) * CFrame.Angles(math.rad(k * 32), 0, 0), rgb(56, 54, 54), "roof")
	end
	Kit.part(chapel, "Tower", Vector3.new(8, 16, 8), CFrame.new(cx + 13, 32, c.Z), stone, "wall")
	Kit.part(chapel, "TowerTop", Vector3.new(10, 1.6, 10), CFrame.new(cx + 13, 40.8, c.Z), rgb(110, 108, 102), "trim")
	Kit.part(chapel, "CrossV", Vector3.new(0.8, 6, 0.8), CFrame.new(cx + 13, 44.6, c.Z), DARK_METAL, "plain", { decor = true, smooth = true })
	Kit.part(chapel, "CrossH", Vector3.new(0.8, 0.8, 3.6), CFrame.new(cx + 13, 45.6, c.Z), DARK_METAL, "plain", { decor = true, smooth = true })
	Kit.part(chapel, "Door", Vector3.new(0.4, 9, 6), CFrame.new(cx + 15.2, 5.5, c.Z), rgb(66, 48, 36), "plain")
	for row = -2, 2 do
		for col = 0, 4 do
			if row ~= 0 then
				local x = c.X - 20 + col * 22
				local z = c.Z + row * 34
				Kit.part(parent, "Grave", Vector3.new(1.6, 4, 4.4), CFrame.new(x, 3.2, z), rgb(126, 126, 124), "trim")
				Kit.part(parent, "GraveBase", Vector3.new(3, 0.6, 6), CFrame.new(x + 0.4, 1.5, z), rgb(104, 104, 102), "base", { decor = true })
			end
		end
	end
	for k = 0, 3 do
		Kit.bareTree(parent, c.X - 90 + k * 60, c.Z - 90, 1.3)
		Kit.bareTree(parent, c.X - 90 + k * 60, c.Z + 90, 1.3)
	end
end

-- Praça (0, 0): city hall with a colonnade, steps and a lawn.
local function cityHallBlock(parent: Instance, i: number, j: number, rng: Random)
	local c = CityLayout.blockCenter(i, j)
	local L = P.limestone
	local bz = c.Z - 50
	local m = Kit.building(parent, {
		name = "Prefeitura", x = c.X, z = bz, w = 160, d = 80, floors = 3, floorH = 14,
		style = "classic", palette = L, fronts = { "S", "E", "W" }, storefront = true,
		crown = "none", lobby = true, bay = 12,
	})
	local front = bz + 40
	-- portico: steps, eight columns, entablature and pediment
	for k = 0, 2 do
		Kit.part(m, "Step", Vector3.new(84 - k * 4, 0.8, 18 - k * 4), CFrame.new(c.X, 1.6 + k * 0.8, front + 9 - k * 2), L.trim, "trim", { top = "floor" })
	end
	local colTop = 1.2 + 2.4 + 36
	for k = 0, 7 do
		local x = c.X - 35 + k * 10
		Kit.part(m, "ColumnBase", Vector3.new(3.6, 1.2, 3.6), CFrame.new(x, 3.6 + 0.6, front + 8), L.trim, "trim")
		Kit.part(m, "Column", Vector3.new(2.6, 34, 2.6), CFrame.new(x, 3.6 + 1.2 + 17, front + 8), L.trim, "wall")
		Kit.part(m, "Capital", Vector3.new(3.8, 1.2, 3.8), CFrame.new(x, colTop - 0.6, front + 8), L.trim, "trim")
	end
	Kit.part(m, "Entablature", Vector3.new(80, 3, 16), CFrame.new(c.X, colTop + 1.5, front + 6), L.trim, "trim")
	local plaque = Kit.part(m, "Frieze", Vector3.new(60, 2, 0.4), CFrame.new(c.X, colTop + 1.5, front + 14.2), L.wall, "plain", { decor = true })
	Kit.sign(plaque, Enum.NormalId.Back, "PREFEITURA MUNICIPAL", rgb(70, 64, 56), Enum.Font.Garamond)
	for k = -1, 1, 2 do
		Kit.part(m, "Pediment", Vector3.new(16, 10, 40), CFrame.new(c.X + k * 20, colTop + 8, front + 6) * CFrame.Angles(0, math.rad(-k * 90), 0), L.wall, "wall", { wedge = true })
	end
	Kit.part(m, "Dome", Vector3.new(30, 10, 30), CFrame.new(c.X, 1.2 + 42 + 5, bz), rgb(70, 82, 78), "roof")
	Kit.part(m, "DomeTop", Vector3.new(16, 6, 16), CFrame.new(c.X, 1.2 + 42 + 13, bz), rgb(76, 90, 84), "roof")
	-- lawn with a flagpole and a monument plaque
	local lz = c.Z + 55
	Kit.part(parent, "Forecourt", Vector3.new(206, 0.3, 96), CFrame.new(c.X, 1.35, lz), PAVING, "trim", { decor = true })
	for k = -1, 1, 2 do
		Kit.part(parent, "Lawn", Vector3.new(80, 0.5, 70), CFrame.new(c.X + k * 55, 1.5, lz + 4), GRASS, "floor", { decor = true })
		Kit.part(parent, "Hedge", Vector3.new(80, 2.6, 2.4), CFrame.new(c.X + k * 55, 2.6, lz + 40), LEAF[3], "wall", { top = "floor" })
		Kit.tree(parent, c.X + k * 85, lz - 20, LEAF[1], 1.5)
		Kit.tree(parent, c.X + k * 85, lz + 25, LEAF[2], 1.4)
	end
	Kit.part(parent, "FlagBase", Vector3.new(4, 1.2, 4), CFrame.new(c.X, 2.1, lz + 18), STONE, "base")
	Kit.part(parent, "Flagpole", Vector3.new(0.6, 36, 0.6), CFrame.new(c.X, 20.7, lz + 18), rgb(190, 190, 186), "plain", { smooth = true })
	Kit.part(parent, "Flag", Vector3.new(9, 6, 0.2), CFrame.new(c.X + 4.8, 35.6, lz + 18), rgb(38, 62, 104), "plain", { decor = true, collide = false })
	local mon = Kit.part(parent, "Monument", Vector3.new(14, 5, 3), CFrame.new(c.X, 3.7, lz + 34), rgb(64, 64, 64), "base", { top = "trim" })
	Kit.sign(mon, Enum.NormalId.Back, "CIDADE NOVA · 1902", rgb(196, 176, 124), Enum.Font.Garamond)
	Kit.bench(parent, c.X - 28, lz + 30, 0)
	Kit.bench(parent, c.X + 28, lz + 30, 0)
end

-- Public -----------------------------------------------------------------------------------------

local GROUND_ROLE: { [string]: string } = {
	Parque = "floor", Casas = "trim", Cemiterio = "floor", Praca = "trim", Industrial = "plain", Porto = "plain",
}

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
	local def = CityLayout.Regions[region]
	blockBase(block, i, j, def.ground, GROUND_ROLE[region] or "trim")
	if region == "Praca" then
		cityHallBlock(block, i, j, rng)
	elseif region == "Centro" then
		if i == 0 and j == -1 then
			twinTowers(block, i, j)
		else
			downtownBlock(block, i, j, rng)
		end
	elseif region == "Comercial" then
		if i == 2 and j == -1 then
			mallBlock(block, i, j)
		else
			shopBlock(block, i, j, rng)
		end
	elseif region == "Hoteis" then
		hotelBlock(block, i, j, rng)
	elseif region == "Hospital" then
		hospitalBlock(block, i, j, rng)
	elseif region == "Escola" then
		schoolBlock(block, i, j, rng)
	elseif region == "Parque" then
		parkBlock(block, i, j, rng)
	elseif region == "Casas" then
		residentialBlock(block, i, j, rng)
	elseif region == "Industrial" then
		industrialBlock(block, i, j, rng)
	elseif region == "Porto" then
		portBlock(block, i, j, rng)
	elseif region == "Cemiterio" then
		cemeteryBlock(block, i, j, rng)
	end
	sidewalkProps(block, i, j, region, rng)
	for _, s in TrafficRules.busStops() do
		local si, sj = CityLayout.blockAt(s.pos)
		if si == i and sj == j then
			Kit.busStop(block, s.pos.X, s.pos.Z, s.yaw)
		end
	end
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
	-- one grass floor under the whole map, in pieces (a single part stops at 2048 studs)
	local base = Workspace:FindFirstChild("Baseplate")
	if base then
		base:Destroy()
	end
	Kit.part(g, "Grass", Vector3.new(3600, 16, 3600), CFrame.new(-300, -8, 0), GRASS, "base", { top = "floor" })
	local ext = CityLayout.EXTENT
	Kit.part(g, "SeaFloor", Vector3.new(900, 1, 3600), CFrame.new(ext + 460, -6, 0), rgb(24, 32, 38), "plain")
	Kit.part(g, "Sea", Vector3.new(900, 1, 3600), CFrame.new(ext + 460, -0.6, 0), rgb(46, 64, 74), "plain", { transparency = 0.15, collide = false, reflectance = 0.2 })
	Kit.part(g, "QuayWall", Vector3.new(6, 10, 2 * ext), CFrame.new(ext + 3, -4, 0), rgb(96, 96, 94), "base", { top = "trim" })
	-- low ridges around the city edge, so the world does not end flat
	local hill, hillTop = rgb(84, 104, 72), rgb(76, 96, 66)
	for _, s in { { 0, -ext - 70 }, { 0, ext + 70 } } do
		Kit.part(g, "Hill", Vector3.new(2 * ext, 10, 60), CFrame.new(s[1], 5, s[2]), hill, "wall", { top = "floor" })
		Kit.part(g, "HillTop", Vector3.new(2 * ext - 80, 8, 30), CFrame.new(s[1], 14, s[2]), hillTop, "wall", { top = "floor" })
	end
	Kit.part(g, "Hill", Vector3.new(60, 10, 2 * ext), CFrame.new(-ext - 70, 5, 0), hill, "wall", { top = "floor" })
	Kit.part(g, "HillTop", Vector3.new(30, 8, 2 * ext - 80), CFrame.new(-ext - 70, 14, 0), hillTop, "wall", { top = "floor" })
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
	for k = -N - 1, N do
		local v = CityLayout.streetCoord(k)
		Kit.part(s, "RoadNS", Vector3.new(CityLayout.STREET, 0.4, 2 * ext), CFrame.new(v, 0.2, 0), ASPHALT, "plain")
		Kit.part(s, "RoadEW", Vector3.new(2 * ext, 0.42, CityLayout.STREET), CFrame.new(0, 0.21, v), ASPHALT, "plain")
	end
	local seg = CityLayout.BLOCK - CityLayout.STREET - 2 * 22
	for k = -N - 1, N do
		local v = CityLayout.streetCoord(k)
		for b = -N, N do
			local m = b * CityLayout.BLOCK
			Kit.part(s, "LineNS", Vector3.new(0.5, 0.1, seg), CFrame.new(v, 0.45, m), LINE_YELLOW, "plain", { decor = true, collide = false })
			Kit.part(s, "LineEW", Vector3.new(seg, 0.1, 0.5), CFrame.new(m, 0.47, v), LINE_YELLOW, "plain", { decor = true, collide = false })
		end
	end
	return Kit.partCount - before
end

-- Wear on the asphalt: tyre tracks, repairs and manholes for the streets of one axis ("NS" / "EW").
-- About 140 flat parts per axis, decor only (the world budget of 35k parts leaves little room).
function CityBuilder.buildStreetWear(axis: string): number
	local before = Kit.partCount
	local city = root()
	local name = `StreetWear{axis}`
	local old = city:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local s = sub(city, name)
	local ns = axis == "NS"
	local top = if ns then 0.4 else 0.42
	local flatOpts = { decor = true, collide = false }
	-- `across` / `along` = position across and along the street; w x l = its size that way
	local function lay(n: string, v: number, across: number, along: number, w: number, l: number, h: number, color: Color3)
		local size = if ns then Vector3.new(w, 0.1, l) else Vector3.new(l, 0.1, w)
		local at = if ns then Vector3.new(v + across, top + h - 0.05, along) else Vector3.new(along, top + h - 0.05, v + across)
		Kit.part(s, n, size, CFrame.new(at), color, "plain", flatOpts)
	end
	local rng = Random.new(if ns then 41 else 42)
	for k = -CityLayout.N - 1, CityLayout.N do
		local v = CityLayout.streetCoord(k)
		for _, across in { -9.4, -4.8, 4.8, 9.4 } do
			lay("TyreTrack", v, across, 0, 1.7, 2 * CityLayout.EXTENT, if ns then 0.008 else 0.01, ASPHALT_WORN)
		end
		for b = -CityLayout.N, CityLayout.N do
			local m = b * CityLayout.BLOCK
			if rng:NextNumber() < 0.2 then
				lay("Patch", v, (rng:NextInteger(0, 1) * 2 - 1) * rng:NextNumber(5, 9), m + rng:NextNumber(-85, 85), rng:NextInteger(4, 7), rng:NextInteger(5, 16), 0.02, ASPHALT_PATCH)
			end
			if rng:NextNumber() < 0.12 then
				local across, along = (rng:NextInteger(0, 1) * 2 - 1) * 7.1, m + rng:NextNumber(-80, 80)
				local at = if ns then Vector3.new(v + across, top + 0.01, along) else Vector3.new(along, top + 0.01, v + across)
				Kit.part(s, "Manhole", Vector3.new(0.1, 3, 3), CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2), DARK_METAL, "plain", { decor = true, collide = false, shape = Enum.PartType.Cylinder })
			end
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
	local z = CityLayout.streetCoord(kz)
	for kx = -N - 1, N do
		local x = CityLayout.streetCoord(kx)
		for _, side in { -1, 1 } do
			for _, off in { -9, 0, 9 } do
				Kit.part(row, "Zebra", Vector3.new(4, 0.1, 6), CFrame.new(x + off, 0.48, z + side * 17), LINE_WHITE, "plain", { decor = true, collide = false })
				Kit.part(row, "Zebra", Vector3.new(6, 0.1, 4), CFrame.new(x + side * 17, 0.5, z + off), LINE_WHITE, "plain", { decor = true, collide = false })
			end
		end
		Kit.trafficLight(row, x - 14.6, z - 14.6, Vector3.new(1, 0, 0))
		Kit.streetSign(row, x + 14.6, z + 14.6, STREET_NAMES_EW[(kz + N + 1) % #STREET_NAMES_EW + 1])
	end
	return Kit.partCount - before
end

-- Real match spawns spread through the city.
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
	for _, b in { { -1, -1 }, { 0, -1 }, { -1, 0 }, { 0, 0 }, { -2, 0 }, { 1, 0 }, { -1, 1 }, { 1, -2 } } do
		n += 1
		local x, z = CityLayout.streetCoord(b[1]), CityLayout.streetCoord(b[2])
		Kit.part(heroes, `HeroSpawn{n}`, Vector3.new(8, 0.2, 8), CFrame.new(x - 16.5, 1.1, z + 16.5), rgb(70, 120, 180), "plain", { decor = true, collide = false, transparency = 1 })
	end
	n = 0
	for _, b in { { 3, -4 }, { -5, -4 }, { 3, 3 }, { -4, 3 }, { 4, 0 }, { -5, 0 }, { 0, 4 }, { 0, -5 } } do
		n += 1
		local x, z = CityLayout.streetCoord(b[1]), CityLayout.streetCoord(b[2])
		Kit.part(variants, `VariantSpawn{n}`, Vector3.new(8, 0.2, 8), CFrame.new(x + 16.5, 1.1, z - 16.5), rgb(170, 40, 45), "plain", { decor = true, collide = false, transparency = 1 })
	end
	return n
end

return CityBuilder

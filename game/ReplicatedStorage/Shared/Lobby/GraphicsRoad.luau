--!strict
-- The avenue behind the test dummy (Gráficos avançados), in the measures of the city: road 28 studs, sidewalks 6, a
-- crossing every 250. What stands on it are the models the game really uses, the full one and the light one, so "how far
-- the detail goes" is shown by the real thing; the light ones are painted grey to be told apart. Night light is baked in
-- the colours. Built a few blocks per frame after the screen opens. Same as docs/animacoes/graficos_rua.js, with fewer
-- pieces on a phone. Space of the stage: x right, y up, the road runs to +Z from behind him.

local Shared = script.Parent.Parent
local City = Shared:WaitForChild("City")
local AssetIds = require(Shared:WaitForChild("Config"):WaitForChild("AssetIds"))
local BlockVisual = require(City:WaitForChild("BlockVisual"))
local CarVisual = require(City:WaitForChild("CarVisual"))
local PedKit = require(City:WaitForChild("PedKit"))
local HeavyModel = require(City:WaitForChild("HeavyModel")) :: any
local PropModel = require(City:WaitForChild("PropModel")) :: any
local VehicleKit = require(City:WaitForChild("VehicleKit"))

local GraphicsRoad = {}

local CAR_UP = VehicleKit.Specs.car.pivotY -- a car is placed by the middle of its body
local START, END, POST = 12.6, 1500, 40 -- where the road begins, where it ends, a street lamp every so many studs
local CURB = 0.6
local GAIN = 3.8 -- the page drew these colours as they are; here the stage's low light falls on them too
local PAINT = { 2, 3, 5, 8, 7 } -- of CarVisual.Colors: the darkest ones would not be seen here
local LEAVES = { Color3.fromHex("4f6140"), Color3.fromHex("5d6b45"), Color3.fromHex("6b6240") }
local WHITE = Color3.fromRGB(214, 210, 200)
local PLASTIC = Enum.Material.SmoothPlastic

local function linear(c: number): number
	return if c <= 0.04045 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4
end
local function screen(c: number): number
	return if c <= 0.0031308 then math.max(c, 0) * 12.92 else math.min(1.055 * c ^ (1 / 2.4) - 0.055, 1)
end

-- What the lamps do to a colour at a place (pure; tested).
function GraphicsRoad.lit(c: Color3, x: number, y: number, z: number): Color3
	local l = 0
	local k = math.floor((z - 22) / POST + 0.5)
	for a = math.max(k - 1, 0), k + 1 do
		for _, s in { -1, 1 } do
			local d = math.sqrt((x - s * 12) ^ 2 + ((y - 8) * 0.55) ^ 2 + (z - (22 + a * POST)) ^ 2)
			l += 1 / (1 + (d / 8.5) ^ 3)
		end
	end
	local far = 1 - 0.62 * math.clamp(z / END, 0, 1) -- the end of the avenue sinks into the dark
	far *= GAIN
	return Color3.new(screen(linear(c.R) * (0.3 + l * 1.15) * far), screen(linear(c.G) * (0.34 + l * 0.98) * far), screen(linear(c.B) * (0.42 + l * 0.74) * far))
end

type Item = { z: number, show: (on: boolean) -> (), on: boolean }
type Thing = { z: number, near: Instance?, far: Instance?, state: string, drives: boolean }
type Goer = { model: Model, z: number, way: number, first: number, long: number, put: (z: number, dt: number) -> () }

export type Road = {
	set: (detail: number, seen: number) -> (),
	crowd: (dt: number, reach: number?, chosen: number) -> (),
	mark: (on: boolean) -> (),
	traffic: (dt: number, on: boolean, detail: number, seen: number) -> (),
	ready: () -> boolean,
	count: () -> number,
	destroy: () -> (),
}

-- What stands on the road: kind, x, z, turn, and whether a phone draws it too. Cars: k = "car".
local H = math.pi / 2
GraphicsRoad.THINGS = {
	{ k = "car", x = 10, z = 31, r = 0, phone = true }, { k = "car", x = -10, z = 43, r = 0, phone = true }, { k = "car", x = 10, z = 62, r = 0, phone = true },
	{ k = "van", x = -10, z = 65, r = 0 }, { k = "truck", x = 10, z = 81, r = 0, far = true }, { k = "car", x = -10, z = 88, r = 0 }, { k = "car", x = 10, z = 112, r = 0 },
	{ k = "van", x = 10, z = 134, r = 0, far = true }, { k = "car", x = -10, z = 150, r = 0 }, { k = "car", x = 10, z = 176, r = 0, far = true }, { k = "car", x = -10, z = 206, r = 0, far = true },
	{ k = "tree", x = 17, z = 42, r = 1, phone = true }, { k = "tree", x = -17, z = 36, r = 2, phone = true }, { k = "tree", x = 17, z = 74, r = 3 }, { k = "tree", x = -17, z = 68, r = 4 },
	{ k = "tree", x = 17, z = 106, r = 5 }, { k = "tree", x = -17, z = 100, r = 6 }, { k = "tree", x = 17, z = 162, r = 1, far = true }, { k = "tree", x = -17, z = 156, r = 2, far = true },
	{ k = "tree", x = 17, z = 194, r = 3, far = true }, { k = "tree", x = -17, z = 188, r = 4, far = true }, { k = "tree", x = -17, z = 228, r = 5, far = true },
	{ k = "bench", x = 17.4, z = 30, r = H, phone = true }, { k = "bench", x = -17.4, z = 92, r = -H }, { k = "bench", x = 17.4, z = 148, r = H },
	{ k = "bin", x = 15.8, z = 36, r = H, phone = true }, { k = "bin", x = -15.8, z = 59, r = -H }, { k = "bin", x = 15.8, z = 98, r = H }, { k = "bin", x = -15.8, z = 140, r = -H },
	{ k = "busStop", x = 17, z = 58, r = H }, { k = "newsstand", x = -18, z = 50, r = -H, phone = true }, { k = "newsstand", x = 18, z = 120, r = H },
	{ k = "hydrant", x = 15.8, z = 33, r = H, phone = true }, { k = "hydrant", x = -15.8, z = 74, r = 0 },
} :: { any }
for a = 0, 5 do
	for _, s in { -1, 1 } do
		table.insert(GraphicsRoad.THINGS, { k = "lamp", x = s * 15.6, z = 22 + a * POST, r = s * H, phone = a < 3, far = a > 3 })
	end
end
table.sort(GraphicsRoad.THINGS, function(a, b)
	return a.z < b.z
end)

local WALLS = { "8d8a82", "857468", "74797c", "927d6a", "6f756f", "9a938a", "6c5f5a" }
local CLOTH = { "5c3330", "38483f", "3b4652", "5a4c38" }
local GLOW = { "d8b778", "c9a262", "b9c0b8", "e0c690" }

export type Box = { x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, color: string, glow: boolean }

-- Ground, buildings and their windows, nearest first (pure; tested). `phone`: fewer windows.
function GraphicsRoad.boxes(phone: boolean): { Box }
	local list: { Box } = {}
	local seed = 11
	local function rnd(): number
		seed = seed * 16807 % 2147483647
		return seed / 2147483647
	end
	local function add(x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, color: string, glow: boolean?)
		table.insert(list, { x0 = math.min(x0, x1), x1 = math.max(x0, x1), y0 = y0, y1 = y1, z0 = z0, z1 = z1, color = color, glow = glow == true })
	end
	local z = START
	while z < END do
		local mouth = 246 + math.max(0, math.floor((z - 246) / 250)) * 250 -- the crossing this piece is before, or in
		local inside = z >= mouth and z < mouth + 28
		local stop = if inside then mouth + 28 elseif z < mouth then mouth else mouth + 250
		local e = math.min(z + 30, stop, END)
		for x = -14, 7, 7 do -- in lanes, so that the light of the lamps falls off to the middle
			add(x, x + 7, -0.4, 0, z, e, "4a4d50")
		end
		for _, s in { -1, 1 } do
			if inside then
				add(s * 14, s * 60, -0.4, 0, z, e, "4a4d50")
			else
				add(s * 14, s * 20, -0.4, CURB, z, e, "7c7a74")
				add(s * 13.95, s * 14.5, -0.4, CURB + 0.02, z, e, "97948c")
			end
		end
		z = e
	end
	for a = START + 3, END - 8, 20 do
		add(-0.22, 0.22, 0, 0.03, a, a + 8, "a8a59b")
	end
	for a = 262, END - 1, POST do
		for _, s in { -1, 1 } do
			add(s * 15.3, s * 15.9, CURB, 15.5, a - 0.3, a + 0.3, "3a3b3d")
			add(s * 11.4, s * 15.6, 15.2, 15.6, a - 0.4, a + 0.4, "3a3b3d")
			add(s * 11, s * 13, 14.9, 15.2, a - 0.6, a + 0.6, "f0dcae", true)
		end
	end
	local fine = if phone then 90 else 210
	for _, s in { -1, 1 } do
		z = START + 8
		while z < END do
			local lot = (z - 10) % 250
			local room = 236 - lot
			local deep = math.min(room, 34 + math.floor(rnd() * 4) * 7)
			if deep < 26 then
				z += room + 28
				continue
			end
			local tower = rnd() < 0.16 and z > 160
			local floors = if tower then 17 + math.floor(rnd() * 9) else 4 + math.floor(rnd() * 8)
			local high = floors * 12 + 4
			local x, out = s * 20, s * 50
			local wall = WALLS[1 + math.floor(rnd() * #WALLS)]
			local b = z + deep - 1.5
			add(x, out, 0, high, z, b, wall)
			add(x - s * 0.6, out, high, high + 1.6, z - 0.5, b + 0.5, "a7a49b")
			add(x - s * 0.5, x, 11.2, 12.4, z, b, "a7a49b")
			local cols = math.max(2, math.floor(deep / 8 + 0.5))
			local w = (deep - 1.5) / cols
			local close = z < fine
			local every = if z < 600 then 1 elseif phone then 3 else 2 -- far away a window stands for its neighbours
			for f = 0, floors - 1 do
				for c = 0, cols - 1 do
					local on = rnd() < (if f == 0 then 0.5 else 0.34)
					local tone = GLOW[1 + math.floor(rnd() * 4)]
					local a, y = z + c * w + 1.3, f * 12 + (if f > 0 then 4.4 else 2.2)
					if on and (f + c) % every == 0 then
						add(x - s * 0.12, x, y, y + (if f > 0 then 5.4 else 8), a, a + w - 2.6, tone, true)
					elseif not on and z < (if phone then 90 else 330) then
						add(x - s * 0.12, x, y, y + (if f > 0 then 5.4 else 8), a, a + w - 2.6, "20282d")
					end
				end
				if f > 0 and z < 330 then -- one sill for the whole floor
					add(x - s * 0.5, x, f * 12 + 3.8, f * 12 + 4.4, z + 0.9, b - 0.9, "a7a49b")
				end
				if f > 0 and (tower or lot < 2 or z < 30) then -- the side that looks at him
					for c = 0, 2 do
						if rnd() < 0.3 then
							add(s * (23 + c * 9), s * (28.5 + c * 9), f * 12 + 4.4, f * 12 + 9.8, z - 0.12, z, "d8b778", true)
						end
					end
				end
			end
			if close then -- what is seen up close: a dark foot, window bars, a door, awnings over the shops
				add(x - s * 0.3, x, CURB, CURB + 1.5, z, b, "4c4a48")
				local cloth = CLOTH[1 + math.floor(rnd() * 4)]
				for c = 0, cols - 1 do
					local a = z + c * w + 1.3
					local d = a + w - 2.6
					local m = (a + d) / 2
					if floors > 1 then
						add(x - s * 0.26, x, 16.4, high - 2, m - 0.11, m + 0.11, "55534e")
					end
					if c % 3 == 1 then
						add(x - s * 0.3, x, CURB, 9, m - 1.7, m + 1.7, "3d3129")
						add(x - s * 0.42, x, 4.4, 5, m + 0.9, m + 1.2, "a98a4e")
					else
						for q = 0, 5 do
							add(x - s * (q * 0.55 + 0.55), x - s * q * 0.55, 9.9 - q * 0.3, 10.3 - q * 0.3, a - 0.4, d + 0.4, if q % 2 == 1 then cloth else "9b958a")
						end
					end
				end
			end
			if tower then
				add(s * 33.6, s * 34.4, high, high + 26, z + deep / 2 - 0.4, z + deep / 2 + 0.4, "3a3b3d")
			end
			z += deep
		end
	end
	table.sort(list, function(a, b)
		return a.z0 < b.z0
	end)
	return list
end

local function part(size: Vector3, color: Color3, at: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = PLASTIC
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.Color = color
	p.CFrame = at
	p.Parent = parent
	return p
end

local function grey(c: Color3): Color3
	local v = (c.R * 0.3 + c.G * 0.59 + c.B * 0.11) * 0.55 + 0.16
	return Color3.new(v, v * 1.02, v * 1.05)
end

-- `site`: the stage. `pace` is called for every few blocks and may wait. `phone` draws less.
function GraphicsRoad.new(parent: Instance, site: CFrame, phone: boolean, pace: () -> ()): Road
	local folder = Instance.new("Folder")
	folder.Name = "Road"
	folder.Parent = parent
	local store = Instance.new("Folder") -- models that are not shown now
	local things: { Thing } = {}
	local flat: { Item } = {}
	local shown = 0
	local made, over, done = 0, false, false
	local lastDetail, lastSeen = 0, 0
	local lastReach = math.huge -- where cars and people stop being drawn

	-- the light of the lamps on blocks that already stand; what glows by itself is left alone
	local function shine(model: Model, dull: boolean)
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				p.CastShadow = false
				if p.Material ~= Enum.Material.Neon then
					local at = site:PointToObjectSpace(p.Position)
					p.Color = GraphicsRoad.lit(if dull then grey(p.Color) else p.Color, at.X, at.Y, at.Z)
				end
			end
		end
	end
	local function step()
		made += 1
		pace()
		if over then
			error("road closed", 0) -- the screen closed while it was being built
		end
	end
	local function car(level: string, color: number, tint: Color3?): (Model, (CFrame) -> ())
		local v = CarVisual.new("car", color, level :: any, function() -- it asks once every 24 blocks
			for _ = 1, 24 do
				step()
			end
		end)
		for p, percent in v.painted do
			if tint then
				p.Color = Color3.new(math.min(tint.R * percent / 100, 1), math.min(tint.G * percent / 100, 1), math.min(tint.B * percent / 100, 1))
			end
		end
		return v.model, function(at: CFrame)
			local parts: { BasePart }, places: { CFrame } = {}, {}
			CarVisual.frames(v, at, nil, parts, places)
			for i, p in parts do
				p.CFrame = places[i]
			end
		end
	end
	local function piece(k: string, level: string, at: CFrame, color: number): Model
		local model: Model
		if k == "car" then
			local put
			model, put = car(level, color)
			put(at * CFrame.new(0, CAR_UP, 0))
		else
			local source = (HeavyModel[k] or PropModel[k])[level]
			local v = BlockVisual.new(k, source, false, if phone then 0.05 else nil, step)
			if k == "van" then
				BlockVisual.paint(v, Color3.fromHex("b4b2aa"))
			elseif k == "truck" then
				BlockVisual.paint(v, Color3.fromHex("5d2c2c"))
			else
				BlockVisual.paint(v, if k == "tree" then LEAVES[color % #LEAVES + 1] else WHITE)
			end
			if level == "near" then
				BlockVisual.lamp(v, "night", true)
			end
			BlockVisual.place(v, at, 1)
			model = v.model
		end
		shine(model, level == "far")
		return model
	end
	local function reveal()
		-- the flat boxes come and go one by one with `seen`
		while shown < #flat and flat[shown + 1].z <= lastSeen do
			shown += 1
			flat[shown].show(true)
		end
		while shown > 0 and flat[shown].z > lastSeen do
			flat[shown].show(false)
			shown -= 1
		end
		for _, t in things do
			local state = if t.z > lastSeen or (t.drives and t.z > lastReach) then "" elseif t.z <= lastDetail and t.near then "near" else "far"
			if state ~= t.state then
				t.state = state
				if t.near then
					t.near.Parent = if state == "near" then folder else store
				end
				if t.far then
					t.far.Parent = if state == "far" then folder else store
				end
			end
		end
	end

	-- where the full models end: a painted line across the road, from kerb to kerb, and its number
	local line = Instance.new("Folder")
	line.Name = "Line"
	local cream = Color3.fromHex("e6e0d2")
	local stripe = part(Vector3.new(28, 0.06, 0.8), Color3.fromRGB(196, 191, 178), site, line)
	stripe.Material = Enum.Material.Neon -- plain paint that can be read at night
	local sheet = part(Vector3.new(9, 0.05, 11), cream, site, line)
	sheet.Transparency = 1
	local face = Instance.new("SurfaceGui")
	face.Face = Enum.NormalId.Top
	face.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	face.PixelsPerStud = 10 -- text stops growing at 100 pixels
	face.LightInfluence = 0
	face.Parent = sheet
	local function text(color: Color3, on: SurfaceGui): TextLabel
		local t = Instance.new("TextLabel")
		t.Name = "Number"
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
		t.TextScaled = true
		t.TextColor3 = color
		t.Parent = on
		return t
	end
	local number = text(cream, face)

	-- where cars and people end: a sign over the road that looks as big from anywhere, and those who come and go
	local gate = Instance.new("Folder")
	gate.Name = "Gate"
	local board = part(Vector3.one, Color3.fromRGB(112, 109, 100), site, gate)
	board.Material = Enum.Material.Neon
	local legs = { part(Vector3.one, Color3.fromHex("7d8280"), site, gate), part(Vector3.one, Color3.fromHex("7d8280"), site, gate) }
	local plate = Instance.new("SurfaceGui")
	plate.Face = Enum.NormalId.Front
	plate.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	plate.CanvasSize = Vector2.new(200, 100)
	plate.LightInfluence = 0
	plate.Parent = board
	local reachText = text(Color3.fromHex("22282a"), plate)
	local goers: { Goer } = {}
	local PEOPLE = 250 -- as in the game (CityConfig.Pedestrians.Range)

	-- a car that drives away: it changes from the full model to the light one as it goes over the line
	local drive: { near: Model, far: Model, put: (CFrame) -> () }? = nil
	local gone = -1

	task.spawn(function()
		local ok, err = pcall(function()
			local list = GraphicsRoad.boxes(phone)
			for i, o in list do
				local c = Color3.fromHex(o.color)
				local mid = Vector3.new((o.x0 + o.x1) / 2, (o.y0 + o.y1) / 2, (o.z0 + o.z1) / 2)
				if not o.glow then
					c = GraphicsRoad.lit(c, mid.X, mid.Y, mid.Z)
				else
					c = c:Lerp(Color3.new(), 0.3 + 0.35 * o.z0 / END)
				end
				local p = part(Vector3.new(o.x1 - o.x0, o.y1 - o.y0, o.z1 - o.z0), c, site * CFrame.new(mid), folder)
				p.Transparency = 1
				if o.glow then
					p.Material = Enum.Material.Neon
				end
				table.insert(flat, { z = o.z0, on = false, show = function(on: boolean)
					p.Transparency = if on then 0 else 1
				end })
				if i % 2 == 0 then
					step()
				end
			end
			-- the light each lamp throws on the road
			for a = 22, if phone then 200 else 520, POST do
				for _, s in { -1, 1 } do
					local p = part(Vector3.new(30, 0.05, 34), Color3.new(), site * CFrame.new(s * 9, 0.04 + s * 0.012, a), folder)
					p.Transparency = 1
					local d = Instance.new("Decal")
					d.Texture = AssetIds.Particles.Glow
					d.Color3 = Color3.fromRGB(255, 208, 142)
					d.Face = Enum.NormalId.Top
					d.Transparency = 1
					d.Parent = p
					table.insert(flat, { z = a, on = false, show = function(on: boolean)
						d.Transparency = if on then 0.78 else 1
					end })
				end
			end
			table.sort(flat, function(x, y)
				return x.z < y.z
			end)
			shown = 0
			for _, item in flat do
				item.show(false)
			end
			reveal()
			local nearCar, putNear = car("near", 1, Color3.fromHex("8f2f27")) -- red, so that it stands out from the parked ones
			local farCar, putFar = car("far", 1)
			for _, model in { nearCar, farCar } do
				for _, p in model:GetDescendants() do
					if p:IsA("BasePart") then
						p.CastShadow = false
						p.Color = if model == farCar then grey(p.Color) else p.Color
					end
				end
			end
			drive = { near = nearCar, far = farCar, put = function(at: CFrame)
				putNear(at)
				putFar(at)
			end }
			for i, t in GraphicsRoad.THINGS do
				local at = site * CFrame.new(t.x, if t.k == "car" or HeavyModel[t.k] then 0 else CURB, t.z) * CFrame.Angles(0, t.r, 0)
				local paint = PAINT[i % #PAINT + 1]
				local far = piece(t.k, "far", at, paint)
				far.Parent = store
				local near = if t.far or (phone and not t.phone) then nil else piece(t.k, "near", at, paint)
				if near then
					near.Parent = store
				end
				table.insert(things, { z = t.z, near = near, far = far, state = "", drives = t.k == "car" or t.k == "van" or t.k == "truck" })
				reveal()
			end
			local function brighter(model: Model, times: number) -- they never stop under a lamp
				for _, p in model:GetDescendants() do
					if p:IsA("BasePart") then
						p.CastShadow = false
						if p.Material ~= Enum.Material.Neon then
							local c = p.Color
							p.Color = Color3.new(math.min(c.R * times + 0.05, 1), math.min(c.G * times + 0.05, 1), math.min(c.B * times + 0.05, 1))
						end
					end
				end
			end
			for i = 1, if phone then 10 else 18 do
				local away = i % 2 == 0
				local model, putCar = car("far", PAINT[i % #PAINT + 1])
				brighter(model, 1.5)
				local lamps = {}
				for _, s in { -1, 1 } do
					local p = part(Vector3.new(0.9, 0.5, 0.3), if away then Color3.fromRGB(190, 44, 34) else Color3.fromRGB(226, 214, 180), site, model)
					p.Material = Enum.Material.Neon
					lamps[s] = p
				end
				local size = VehicleKit.Specs.car.size
				table.insert(goers, { model = model, z = 24 + (i - 1) * 688 / (if phone then 10 else 18), way = if away then 34 else -34, first = 20, long = 688, put = function(z)
					local at = site * CFrame.new(if away then -3.9 else 3.9, CAR_UP, z) * CFrame.Angles(0, if away then math.pi else 0, 0)
					putCar(at)
					for s, p in lamps do
						p.CFrame = at * CFrame.new(s * (size.X / 2 - 0.9), 0.1, (if away then 1 else -1) * (size.Z / 2 + 0.05))
					end
				end })
			end
			for i, at in { CFrame.new(-18.3, 0, 15.6) * CFrame.Angles(0, -1, 0), CFrame.new(-15, 0, 16.2) * CFrame.Angles(0, 0.9, 0) } do -- two who talk, in front
				local fig = PedKit.build(PedKit.randomLook(Random.new(i * 5)), if phone then "far" else "near", false, step)
				brighter(fig.model, 1.5)
				local clock = i * 3
				table.insert(goers, { model = fig.model, z = 19, way = 0, first = 19, long = 1, put = function(_, dt)
					clock += dt
					local parts: { BasePart }, places: { CFrame } = {}, {}
					PedKit.move(fig, site * CFrame.new(0, CURB + PedKit.FEET, 0) * at, PedKit.stand(clock, i * 0.4, false), parts, places)
					for k, p in parts do
						p.CFrame = places[k]
					end
				end })
			end
			for i = 1, if phone then 8 else 16 do
				local fig = PedKit.build(PedKit.randomLook(Random.new(i * 7)), "far", false, step)
				brighter(fig.model, 1.9)
				local left = i % 2 == 0
				local first = if left then 58 elseif i % 4 == 1 then 20 else 130 -- between the newsstands
				local long = if left then 194 elseif i % 4 == 1 then 90 else 122
				local way = if i % 3 == 0 then -5.5 else 5.5
				table.insert(goers, { model = fig.model, z = first + i * 37 % long, way = way, first = first, long = long, put = function(z)
					local parts: { BasePart }, places: { CFrame } = {}, {}
					local at = CFrame.new(if left then -18.6 else 18.6, CURB + PedKit.FEET, z) * CFrame.Angles(0, if way > 0 then math.pi else 0, 0)
					PedKit.move(fig, site * at, PedKit.step("walk", z * math.sign(way) + 1000), parts, places)
					for k, p in parts do
						p.CFrame = places[k]
					end
				end })
			end
			done = true
		end)
		if not ok and not over then
			warn(`[Gráficos] a avenida não terminou de ser montada: {err}`)
		end
	end)

	return {
		-- detail, seen: studs from the dummy
		set = function(detail: number, seen: number)
			if detail == lastDetail and math.abs(seen - lastSeen) < 0.5 then
				return
			end
			if detail ~= lastDetail then
				stripe.CFrame = site * CFrame.new(0, 0.07, detail)
				sheet.CFrame = site * CFrame.new(3.7, 0.08, detail - 5.4) * CFrame.Angles(0, math.pi / 2, 0)
				number.Text = tostring(detail)
				face.Enabled = detail > 23
			end
			lastDetail, lastSeen = detail, seen
			reveal()
		end,
		mark = function(on: boolean)
			line.Parent = if on then folder else store
		end,
		-- cars and people up to `reach` studs (nil: this is not what is being shown); `chosen` is what the sign says
		crowd = function(dt: number, reach: number?, chosen: number)
			local far = reach or math.huge
			if far ~= lastReach then
				lastReach = far
				reveal()
			end
			gate.Parent = if reach then folder else store
			if reach then
				local high = 3.4 * math.max(1, (reach + 25) / 125)
				local wide = math.max(high, 14)
				board.Size = Vector3.new(high * 2, high, 0.5)
				board.CFrame = site * CFrame.new(0, 9 + high / 2, reach)
				for i, s in { -1, 1 } do
					legs[i].Size = Vector3.new(0.12 * high, 9 + high, 0.4)
					legs[i].CFrame = site * CFrame.new(s * wide, (9 + high) / 2, reach + 0.5)
				end
				reachText.Text = tostring(chosen)
			end
			for _, g in goers do
				g.z = g.first + (g.z - g.first + g.way * dt) % g.long
				local on = reach ~= nil and g.z < math.min(far, lastSeen, if math.abs(g.way) < 10 then PEOPLE else math.huge)
				g.model.Parent = if on then folder else store
				if on then
					g.put(g.z, dt)
				end
			end
		end,
		-- a car every few seconds: from beside him, into its lane and away
		traffic = function(dt: number, on: boolean, detail: number, seen: number)
			local d = drive
			if d == nil then
				return
			end
			gone = if not on then -1 elseif gone < 0 then 0 else gone + dt
			if gone > 6.5 then
				gone = 0
			end
			local z = -34 + math.max(0, gone - 0.35) * 46
			local show = gone > 0.35 and z < seen
			local full = z < detail
			d.near.Parent = if show and full then folder else store
			d.far.Parent = if show and not full then folder else store
			if show then
				local k = math.clamp(z / 34, 0, 1)
				local e = k * k * (3 - 2 * k)
				local yaw = math.atan2(3.9 * 6 * k * (1 - k), 34)
				d.put(site * CFrame.new(-7.6 + 3.9 * e, CAR_UP, z) * CFrame.Angles(0, math.pi + yaw, 0))
			end
		end,
		ready = function()
			return done
		end,
		count = function()
			return made
		end,
		destroy = function()
			over = true
			folder:Destroy()
			store:Destroy()
			line:Destroy()
			gate:Destroy()
		end,
	}
end

return GraphicsRoad

--!strict
-- Edit-mode building kit for the city. Parts only: no meshes, no textures, no Roblox material
-- textures (everything is Plastic / SmoothPlastic; Neon only for light sources). Detail comes from
-- construction and from the classic surface patterns used with intent:
--   smooth    large walls, glass, metal          (calm surfaces read as "serious")
--   inlet     trims, cornices, bands             (fine recessed grid, like cut stone)
--   universal plinths, bases, machinery          (heavier pattern near the ground)
--   studs     roofs, floors, lawns, canopies     (the classic look, where you stand)
--
-- Buildings are HOLLOW: a floor slab per storey, structural piers, and facade panels per storey
-- (window glass + spandrel) that break. Break both sides of a storey and you can cross the building.
--
-- Tags used at runtime:
--   WindowGlass  glass that lights up at night         Breakable  facade panel / glass / sign / awning
--   StreetProp   whole street object (Model)           NightLight lights switched on at night
--   CargoBox     a whole container (Part)
--   TrafficLight intersection light (Model)            RescueSpot Attachment where a civilian can be in danger

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local City = ReplicatedStorage.Shared.City
local BlockVisual = require(City.BlockVisual)
local PropModel = require(City.PropModel) :: any
local PropRules = require(City.PropRules)

local Kit = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
Kit.rgb = rgb

local ROLE: { [string]: Enum.SurfaceType } = {
	wall = Enum.SurfaceType.Smooth,
	trim = Enum.SurfaceType.Inlet,
	base = Enum.SurfaceType.Universal,
	floor = Enum.SurfaceType.Studs,
	roof = Enum.SurfaceType.Studs,
	glass = Enum.SurfaceType.Smooth,
	plain = Enum.SurfaceType.Smooth,
}
local FACES = { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }

Kit.partCount = 0

export type Opts = {
	decor: boolean?, -- small detail: no query, no shadow
	collide: boolean?,
	transparency: number?,
	reflectance: number?,
	smooth: boolean?, -- SmoothPlastic (metal, lamps)
	neon: boolean?, -- light sources only
	shape: Enum.PartType?,
	wedge: boolean?,
	top: string?, -- role for the top face only
	tags: { string }?,
	breakKind: string?, -- "Glass" | "Panel" | "Prop": adds the Breakable tag
}

-- The engine clamps every side of a part to MAX_SIDE studs (a longer road silently became a shorter
-- one and left holes to the void). Longer parts are split into equal pieces along that side.
local MAX_SIDE = 2048

function Kit.part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, role: string, opts: Opts?): BasePart
	local longest = math.max(size.X, size.Y, size.Z)
	if longest > MAX_SIDE then
		local n = math.ceil(longest / MAX_SIDE)
		local axis = if size.X == longest then Vector3.xAxis elseif size.Y == longest then Vector3.yAxis else Vector3.zAxis
		local piece = longest / n
		local pieceSize = size - axis * (longest - piece)
		local first: BasePart? = nil
		for i = 1, n do
			local offset = axis * ((i - (n + 1) / 2) * piece)
			local p = Kit.part(parent, name, pieceSize, cf * CFrame.new(offset), color, role, opts)
			first = first or p
		end
		return first :: BasePart
	end
	local o: Opts = opts or {}
	local p: BasePart = if o.wedge then Instance.new("WedgePart") else Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = if role == "glass" and o.tags and table.find(o.tags, "WindowGlass") then Kit.glassTone(color, cf.Position) else color
	p.Material = if o.neon then Enum.Material.Neon elseif o.smooth or role == "glass" then Enum.Material.SmoothPlastic else Enum.Material.Plastic
	if o.shape and p:IsA("Part") then
		p.Shape = o.shape
	end
	local tiny = size.X < 0.6 or size.Y < 0.6 or size.Z < 0.6
	local pattern = ROLE[role] or Enum.SurfaceType.Smooth
	for _, face in FACES do
		(p :: any)[face] = if tiny and pattern ~= Enum.SurfaceType.Studs then Enum.SurfaceType.Smooth else pattern
	end
	if o.top then
		p.TopSurface = ROLE[o.top]
	end
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = if o.collide == nil then true else o.collide
	p.CanTouch = false -- nothing in the city uses Touched
	if o.decor or size.X * size.Y * size.Z < 40 then
		p.CastShadow = false
	end
	if o.decor then
		p.CanQuery = false
	end
	if role == "glass" then
		p.Reflectance = o.reflectance or 0.05
		p.Transparency = o.transparency or 0.18
	elseif o.transparency then
		p.Transparency = o.transparency
	end
	if o.reflectance and role ~= "glass" then
		p.Reflectance = o.reflectance
	end
	if o.tags then
		for _, tag in o.tags do
			CollectionService:AddTag(p, tag)
		end
	end
	if o.breakKind then
		CollectionService:AddTag(p, "Breakable")
		p:SetAttribute("BreakKind", o.breakKind)
		p.CanQuery = true -- the server's destruction index needs to find it
	end
	p.Parent = parent
	Kit.partCount += 1
	return p
end

function Kit.model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- Lettering on a face. Serious fonts: modern signs Gotham Medium, classic ones Garamond.
function Kit.sign(partOnFace: BasePart, face: Enum.NormalId, text: string, color: Color3, font: Enum.Font?)
	local g = Instance.new("SurfaceGui")
	g.Name = "Sign"
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 24
	g.LightInfluence = 0.6
	g.Parent = partOnFace
	local l = Instance.new("TextLabel")
	l.Name = "Text"
	l.Size = UDim2.fromScale(0.9, 0.7)
	l.Position = UDim2.fromScale(0.05, 0.15)
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.Text = text
	l.TextColor3 = color
	l.TextScaled = true
	l.Font = font or Enum.Font.GothamMedium
	l.Parent = g
end

-- Faces: N = -Z, S = +Z, E = +X, W = -X
type FaceInfo = { normal: Vector3, along: Vector3, surface: Enum.NormalId }
local FACE: { [string]: FaceInfo } = {
	N = { normal = Vector3.new(0, 0, -1), along = Vector3.new(1, 0, 0), surface = Enum.NormalId.Front },
	S = { normal = Vector3.new(0, 0, 1), along = Vector3.new(1, 0, 0), surface = Enum.NormalId.Back },
	E = { normal = Vector3.new(1, 0, 0), along = Vector3.new(0, 0, 1), surface = Enum.NormalId.Right },
	W = { normal = Vector3.new(-1, 0, 0), along = Vector3.new(0, 0, 1), surface = Enum.NormalId.Left },
}
Kit.FACE = FACE
local ALL_FACES = { "N", "S", "E", "W" }

-- A box against a face: `width` along the face, `height`, `depth` out of the face.
-- `protrude` = how far its outer side sits beyond the face plane (negative = recessed).
local function faceBox(parent: Instance, name: string, center: Vector3, halfDepth: number, face: string, alongOffset: number, width: number, height: number, depth: number, y: number, protrude: number, color: Color3, role: string, opts: Opts?): BasePart
	local f = FACE[face]
	local size = if math.abs(f.normal.Z) > 0.5 then Vector3.new(width, height, depth) else Vector3.new(depth, height, width)
	local pos = Vector3.new(center.X, y, center.Z) + f.normal * (halfDepth + protrude - depth / 2) + f.along * alongOffset
	return Kit.part(parent, name, size, CFrame.new(pos), color, role, opts)
end
Kit.faceBox = faceBox

local GLASS_NIGHT = { "WindowGlass" }

-- A wall of windows is never one flat sheet: each pane takes the palette's glass lifted towards the
-- sky, a little lighter or darker than its neighbours, and one in eight has its blinds down. Stable by
-- position, so a rebuild gives the same city.
local SKY_GLASS = rgb(150, 162, 170)
local BLINDS = rgb(204, 198, 184)
function Kit.glassTone(color: Color3, at: Vector3): Color3
	local n = math.noise(at.X * 0.131 + 7.3, at.Y * 0.217 + 1.7, at.Z * 0.131 - 4.1)
	local roll = math.abs(math.floor(at.X * 3.7 + at.Y * 11.3 + at.Z * 5.9)) % 100
	local c = color:Lerp(SKY_GLASS, 0.3 + 0.16 * math.clamp(n * 1.6, -1, 1))
	if roll < 12 then
		c = c:Lerp(BLINDS, 0.4)
	elseif roll < 34 then
		c = c:Lerp(color, 0.45) -- a darker room
	end
	return c
end

-- Palettes -------------------------------------------------------------------------------------
-- wall (body), pier (structure), trim (bands, cornice), glass, roof, accent (signs, awnings).
export type Palette = { wall: Color3, pier: Color3, trim: Color3, glass: Color3, roof: Color3, accent: Color3 }

Kit.Palettes = {
	limestone = { wall = rgb(196, 188, 170), pier = rgb(182, 173, 154), trim = rgb(222, 215, 198), glass = rgb(52, 64, 76), roof = rgb(74, 74, 76), accent = rgb(54, 64, 52) },
	sandstone = { wall = rgb(170, 146, 112), pier = rgb(156, 132, 100), trim = rgb(206, 192, 164), glass = rgb(46, 56, 66), roof = rgb(70, 66, 62), accent = rgb(110, 36, 34) },
	redbrick = { wall = rgb(124, 70, 56), pier = rgb(108, 60, 48), trim = rgb(206, 196, 176), glass = rgb(40, 48, 56), roof = rgb(60, 58, 58), accent = rgb(38, 62, 50) },
	brownstone = { wall = rgb(96, 70, 56), pier = rgb(84, 60, 48), trim = rgb(176, 160, 136), glass = rgb(38, 44, 52), roof = rgb(58, 54, 52), accent = rgb(96, 34, 32) },
	greystone = { wall = rgb(146, 146, 142), pier = rgb(130, 130, 128), trim = rgb(190, 188, 182), glass = rgb(48, 58, 70), roof = rgb(70, 72, 74), accent = rgb(40, 50, 70) },
	charcoal = { wall = rgb(70, 72, 76), pier = rgb(58, 60, 64), trim = rgb(150, 148, 142), glass = rgb(44, 52, 62), roof = rgb(52, 54, 56), accent = rgb(150, 118, 64) },
	whitestone = { wall = rgb(214, 212, 204), pier = rgb(198, 196, 188), trim = rgb(232, 230, 222), glass = rgb(56, 70, 84), roof = rgb(80, 82, 84), accent = rgb(140, 36, 40) },
	blueglass = { wall = rgb(60, 78, 96), pier = rgb(96, 102, 110), trim = rgb(140, 144, 150), glass = rgb(62, 84, 106), roof = rgb(64, 66, 70), accent = rgb(196, 200, 204) },
	greenglass = { wall = rgb(64, 84, 82), pier = rgb(90, 98, 98), trim = rgb(150, 154, 150), glass = rgb(58, 82, 80), roof = rgb(62, 66, 66), accent = rgb(200, 204, 200) },
	darkglass = { wall = rgb(40, 44, 52), pier = rgb(30, 32, 36), trim = rgb(110, 112, 118), glass = rgb(36, 42, 52), roof = rgb(48, 50, 54), accent = rgb(196, 168, 110) },
	bronzeglass = { wall = rgb(88, 74, 60), pier = rgb(66, 56, 46), trim = rgb(150, 126, 90), glass = rgb(78, 68, 58), roof = rgb(58, 54, 50), accent = rgb(206, 180, 120) },
} :: { [string]: Palette }

-- Hollow building --------------------------------------------------------------------------

export type BuildingSpec = {
	name: string,
	x: number,
	z: number,
	w: number, -- size along X
	d: number, -- size along Z
	floors: number,
	floorH: number?,
	style: string, -- "masonry" | "glass" | "classic"
	palette: Palette,
	fronts: { string }, -- street faces; fronts[1] gets the entrance and the sign
	sign: string?,
	signFont: Enum.Font?,
	bay: number?, -- distance between piers
	storefront: boolean?, -- default true: glass fronts on the ground floor
	awning: boolean?,
	crown: string?, -- "tank" | "ac" | "antenna" | "steps" | "helipad" | "none"
	cornice: boolean?, -- default true for masonry / classic
	baseY: number?,
	lobby: boolean?, -- reception desk + columns inside
}

function Kit.building(parent: Instance, spec: BuildingSpec): Model
	local m = Kit.model(parent, spec.name)
	local P = spec.palette
	local fh = spec.floorH or 12
	local baseY = spec.baseY or 1.2
	local nf = spec.floors
	local H = nf * fh
	local w, d = spec.w, spec.d
	local c = Vector3.new(spec.x, 0, spec.z)
	local glassStyle = spec.style == "glass"
	local classic = spec.style == "classic"
	local storefront = spec.storefront ~= false
	local bay = spec.bay or (if glassStyle then 16 elseif classic then 13 else 15)
	local isFront: { [string]: boolean } = {}
	for _, f in spec.fronts do
		isFront[f] = true
	end
	local function half(face: string): number
		return if face == "N" or face == "S" then d / 2 else w / 2
	end
	local function faceW(face: string): number
		return if face == "N" or face == "S" then w else d
	end

	-- slabs: ground floor, one per storey, roof. Masonry slabs run out to the facade as a band.
	Kit.part(m, "GroundSlab", Vector3.new(w, 0.8, d), CFrame.new(c.X, baseY + 0.4, c.Z), rgb(92, 90, 86), "floor")
	for f = 1, nf do
		local y = baseY + f * fh - 0.7
		if f == nf then
			Kit.part(m, "RoofSlab", Vector3.new(w, 1.4, d), CFrame.new(c.X, y, c.Z), P.roof, "roof")
		elseif glassStyle then
			Kit.part(m, "Slab", Vector3.new(w - 1.6, 1.4, d - 1.6), CFrame.new(c.X, y, c.Z), rgb(58, 60, 64), "floor")
		else
			local slab = Kit.part(m, "Slab", Vector3.new(w + 0.6, 1.4, d + 0.6), CFrame.new(c.X, y, c.Z), P.trim, "trim", { top = "floor" })
			slab.BottomSurface = Enum.SurfaceType.Smooth
		end
	end

	-- corner columns (full height)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local size = if glassStyle then Vector3.new(1.4, H, 1.4) else Vector3.new(2.4, H, 2.4)
			Kit.part(m, "Corner", size, CFrame.new(c.X + sx * (w / 2 - size.X / 2 + 0.4), baseY + H / 2, c.Z + sz * (d / 2 - size.Z / 2 + 0.4)), if glassStyle then P.pier else P.trim, if glassStyle then "plain" else "trim", { smooth = glassStyle })
		end
	end

	for _, face in ALL_FACES do
		local fw = faceW(face)
		local hd = half(face)
		local inner = fw - 3.2 -- between the corner columns

		-- ground floor
		local firstUpper = 2
		if storefront then
			local gTop = baseY + fh - 1.4
			local glassH = 7.6
			if isFront[face] then
				local main = face == spec.fronts[1]
				if main then
					local door = 9
					local side = (inner - door) / 2
					for _, sgn in { -1, 1 } do
						faceBox(m, "ShopGlass", c, hd, face, sgn * (door + side) / 2, side, glassH, 0.4, baseY + 0.8 + glassH / 2, -0.5, P.glass, "glass", { tags = GLASS_NIGHT, breakKind = "Glass" })
						faceBox(m, "DoorJamb", c, hd, face, sgn * (door / 2 + 0.4), 0.8, glassH, 1, baseY + 0.8 + glassH / 2, 0.1, P.pier, "trim", { decor = true })
					end
				else
					faceBox(m, "ShopGlass", c, hd, face, 0, inner, glassH, 0.4, baseY + 0.8 + glassH / 2, -0.5, P.glass, "glass", { tags = GLASS_NIGHT, breakKind = "Glass" })
				end
				local fasciaH = gTop - (baseY + 0.8 + glassH)
				local fascia = faceBox(m, "Fascia", c, hd, face, 0, inner, fasciaH, 1, gTop - fasciaH / 2, 0.2, if classic then P.trim else P.pier, "trim", { breakKind = "Panel" })
				if main and spec.sign then
					Kit.sign(fascia, FACE[face].surface, spec.sign, if classic then P.accent else rgb(232, 226, 210), spec.signFont)
				end
				if main and spec.awning then
					faceBox(m, "Awning", c, hd, face, 0, inner * 0.8, 0.5, 4.5, baseY + 0.8 + glassH + 0.4, 4.5, P.accent, "plain", { breakKind = "Panel", decor = true })
				end
			else
				faceBox(m, "Wall", c, hd, face, 0, inner, gTop - baseY - 0.8, 1, (gTop + baseY + 0.8) / 2, -0.2, P.wall, "wall", { breakKind = "Panel" })
			end
		else
			firstUpper = 1
		end

		-- upper storeys
		if glassStyle then
			-- curtain wall: one glass panel per two storeys, slabs visible behind the tint
			local f = firstUpper
			while f <= nf do
				local n = math.min(2, nf - f + 1)
				local y0 = baseY + (f - 1) * fh
				local h = n * fh - (if f + n - 1 == nf then 1.4 else 0)
				faceBox(m, "Curtain", c, hd, face, 0, inner, h - 0.1, 0.4, y0 + h / 2, -0.1, P.glass, "glass", { tags = GLASS_NIGHT, breakKind = "Glass", reflectance = 0.08, transparency = 0.12 })
				f += n
			end
		else
			for f = firstUpper, nf do
				local y0 = baseY + (f - 1) * fh -- top of the slab below
				local spandrel = if classic then 3.6 else 3.2
				local winH = fh - 1.4 - spandrel
				faceBox(m, "Spandrel", c, hd, face, 0, inner, spandrel, 1, y0 + spandrel / 2, -0.1, P.wall, "wall", { breakKind = "Panel" })
				faceBox(m, "Window", c, hd, face, 0, inner, winH, 0.4, y0 + spandrel + winH / 2, -0.6, P.glass, "glass", { tags = GLASS_NIGHT, breakKind = "Glass" })
			end
		end

		-- piers (structure, unbreakable): the gaps between them are big enough to walk through
		local count = math.max(1, math.floor(inner / bay) - 1)
		local y0 = baseY + (firstUpper - 1) * fh
		local ph = baseY + H - y0
		for k = 1, count do
			local off = -inner / 2 + k * inner / (count + 1)
			if glassStyle then
				faceBox(m, "Mullion", c, hd, face, off, 0.6, ph, 0.8, y0 + ph / 2, 0.5, P.pier, "plain", { smooth = true })
			else
				faceBox(m, "Pier", c, hd, face, off, if classic then 1.8 else 1.4, ph, 1.2, y0 + ph / 2, 0.4, P.pier, "wall")
			end
		end
	end

	-- top: cornice + parapet, or a metal band for glass towers
	local top = baseY + H
	if glassStyle then
		Kit.part(m, "TopBand", Vector3.new(w + 0.4, 2, d + 0.4), CFrame.new(c.X, top + 1, c.Z), P.pier, "plain", { smooth = true })
	elseif spec.cornice ~= false then
		Kit.part(m, "Cornice", Vector3.new(w + 2, 1.2, d + 2), CFrame.new(c.X, top + 0.6, c.Z), P.trim, "trim")
		for _, face in ALL_FACES do
			faceBox(m, "Parapet", c, half(face), face, 0, faceW(face), 2.2, 0.8, top + 2.3, 0, P.wall, "wall", { decor = true, top = "trim" })
		end
	end
	local crown = spec.crown or "ac"
	if crown == "tank" then
		local tx, tz = c.X + w * 0.22, c.Z - d * 0.2
		Kit.part(m, "TankStand", Vector3.new(7, 3, 7), CFrame.new(tx, top + 2.7, tz), rgb(56, 54, 52), "base")
		Kit.part(m, "WaterTank", Vector3.new(8, 7, 7), CFrame.new(tx, top + 7.6, tz) * CFrame.Angles(0, 0, math.rad(90)), rgb(96, 76, 58), "plain", { shape = Enum.PartType.Cylinder })
		Kit.part(m, "TankCap", Vector3.new(1.6, 7.6, 7.6), CFrame.new(tx, top + 11.6, tz) * CFrame.Angles(0, 0, math.rad(90)), rgb(66, 56, 48), "plain", { shape = Enum.PartType.Cylinder, decor = true })
	elseif crown == "ac" then
		Kit.part(m, "AirCon", Vector3.new(7, 3, 5), CFrame.new(c.X - w * 0.2, top + 2.7, c.Z + d * 0.15), rgb(120, 122, 124), "base")
		Kit.part(m, "Stairhouse", Vector3.new(8, 5, 8), CFrame.new(c.X + w * 0.2, top + 3.7, c.Z - d * 0.2), P.wall, "wall", { top = "roof" })
	elseif crown == "antenna" then
		Kit.part(m, "Plant", Vector3.new(w * 0.5, 6, d * 0.5), CFrame.new(c.X, top + 5, c.Z), P.pier, "base", { top = "roof" })
		Kit.part(m, "Mast", Vector3.new(1, 34, 1), CFrame.new(c.X, top + 25, c.Z), rgb(60, 62, 66), "plain", { smooth = true })
		Kit.part(m, "Beacon", Vector3.new(1.4, 1.4, 1.4), CFrame.new(c.X, top + 42.6, c.Z), rgb(170, 40, 36), "plain", { neon = true, decor = true })
	elseif crown == "steps" then
		Kit.part(m, "Crown1", Vector3.new(w * 0.72, 7, d * 0.72), CFrame.new(c.X, top + 3.5, c.Z), P.wall, "wall", { top = "roof" })
		Kit.part(m, "Crown1Band", Vector3.new(w * 0.72 + 1, 1, d * 0.72 + 1), CFrame.new(c.X, top + 7.5, c.Z), P.trim, "trim")
		Kit.part(m, "Crown2", Vector3.new(w * 0.46, 7, d * 0.46), CFrame.new(c.X, top + 11.5, c.Z), P.wall, "wall", { top = "roof" })
		Kit.part(m, "Crown3", Vector3.new(w * 0.22, 9, d * 0.22), CFrame.new(c.X, top + 19.5, c.Z), P.trim, "trim", { top = "roof" })
		Kit.part(m, "Spire", Vector3.new(1.2, 16, 1.2), CFrame.new(c.X, top + 32, c.Z), P.accent, "plain", { smooth = true })
	elseif crown == "helipad" then
		local s = math.min(w, d) * 0.6
		Kit.part(m, "Helipad", Vector3.new(s, 1, s), CFrame.new(c.X, top + 1.9, c.Z), rgb(56, 58, 62), "base", { top = "plain" })
		Kit.part(m, "HeliMark", Vector3.new(s * 0.5, 0.1, 3), CFrame.new(c.X, top + 2.45, c.Z), rgb(214, 210, 198), "plain", { decor = true, collide = false })
	end

	if spec.lobby then
		Kit.part(m, "Desk", Vector3.new(12, 3.4, 3), CFrame.new(c.X, baseY + 2.5, c.Z), P.pier, "trim")
		for _, sx in { -1, 1 } do
			Kit.part(m, "Column", Vector3.new(2.4, fh - 2.2, 2.4), CFrame.new(c.X + sx * w * 0.22, baseY + 0.8 + (fh - 2.2) / 2, c.Z), P.trim, "trim")
		end
		m:SetAttribute("HasInterior", true)
	end
	m:SetAttribute("Hollow", true)
	m:SetAttribute("Style", spec.style)
	m:SetAttribute("Floors", nf)

	local spot = Instance.new("Attachment")
	spot.Name = "RescueSpot"
	spot.Parent = m:FindFirstChild("RoofSlab") :: BasePart
	spot.WorldPosition = Vector3.new(c.X - w * 0.25, top + 0.1, c.Z + d * 0.25)
	CollectionService:AddTag(spot, "RescueSpot")
	pcall(function()
		(m :: any).LevelOfDetail = Enum.ModelLevelOfDetail.StreamingMesh
	end)
	return m
end

-- Warehouse / factory: long shed, roll-up doors, sawtooth roof, optional chimneys.
function Kit.warehouse(parent: Instance, name: string, x: number, z: number, w: number, d: number, face: string, P: Palette, chimneys: boolean, sign: string?): Model
	local m = Kit.model(parent, name)
	local c = Vector3.new(x, 0, z)
	local f = FACE[face]
	local H = 22
	local hd = if face == "N" or face == "S" then d / 2 else w / 2
	local fw = if face == "N" or face == "S" then w else d
	Kit.part(m, "Body", Vector3.new(w, H, d), CFrame.new(x, 1.2 + H / 2, z), P.wall, "wall")
	Kit.part(m, "Plinth", Vector3.new(w + 1, 2.4, d + 1), CFrame.new(x, 2.4, z), rgb(82, 80, 78), "base")
	Kit.part(m, "Band", Vector3.new(w + 0.8, 1.2, d + 0.8), CFrame.new(x, 1.2 + H - 0.6, z), P.trim, "trim")
	for k = -1, 1, 2 do
		faceBox(m, "DoorFrame", c, hd, face, k * fw * 0.24, 17, 15, 0.8, 1.2 + 7.5, 0.5, P.pier, "trim")
		faceBox(m, "RollDoor", c, hd, face, k * fw * 0.24, 15, 13.4, 0.4, 1.2 + 6.7, 0.7, rgb(112, 114, 116), "base", { breakKind = "Panel" })
	end
	faceBox(m, "Dock", c, hd, face, 0, fw * 0.8, 2.4, 6, 2.4, 6, rgb(96, 96, 96), "floor")
	faceBox(m, "HighWindows", c, hd, face, 0, fw - 8, 3.4, 0.4, 1.2 + H - 5, 0.2, P.glass, "glass", { tags = GLASS_NIGHT, breakKind = "Glass" })
	for k = -3, 3 do
		local off = k * fw * 0.13
		if math.abs(math.abs(off) - fw * 0.24) > 10 then
			faceBox(m, "Pilaster", c, hd, face, off, 1.6, H - 3, 0.8, 1.2 + (H - 3) / 2, 0.5, P.pier, "wall")
		end
	end
	local sides = if face == "N" or face == "S" then { "E", "W" } else { "N", "S" }
	for _, sf in sides do
		local shd = if sf == "N" or sf == "S" then d / 2 else w / 2
		local sfw = if sf == "N" or sf == "S" then w else d
		faceBox(m, "SideWindows", c, shd, sf, 0, sfw * 0.7, 3.4, 0.4, 1.2 + H - 5, 0.2, P.glass, "glass", { tags = GLASS_NIGHT, breakKind = "Glass" })
	end
	-- sawtooth roof (three wedges)
	local along = if face == "N" or face == "S" then "X" else "Z"
	for k = -1, 1 do
		local size = if along == "X" then Vector3.new(w / 3 - 0.5, 7, d) else Vector3.new(w, 7, d / 3 - 0.5)
		local pos = if along == "X" then Vector3.new(x + k * w / 3, 1.2 + H + 3.5, z) else Vector3.new(x, 1.2 + H + 3.5, z + k * d / 3)
		local rot = if along == "X" then CFrame.Angles(0, math.rad(90), 0) else CFrame.identity
		local wedgeSize = if along == "X" then Vector3.new(size.Z, size.Y, size.X) else size
		Kit.part(m, "Sawtooth", wedgeSize, CFrame.new(pos) * rot, P.roof, "roof", { wedge = true })
	end
	if sign then
		local sp = faceBox(m, "SignBoard", c, hd, face, 0, math.min(40, fw * 0.5), 4, 0.6, 1.2 + H - 9.5, 0.6, P.pier, "trim", { breakKind = "Panel" })
		Kit.sign(sp, f.surface, sign, rgb(226, 220, 204))
	end
	if chimneys then
		for k = -1, 1, 2 do
			local p = c - f.normal * (hd * 0.4) + f.along * (k * fw * 0.3)
			Kit.part(m, "ChimneyBase", Vector3.new(9, 7, 9), CFrame.new(p.X, 1.2 + H + 3.5, p.Z), rgb(92, 56, 46), "base")
			Kit.part(m, "Chimney", Vector3.new(6, 44, 6), CFrame.new(p.X, 1.2 + H + 29, p.Z), P.wall, "wall")
			Kit.part(m, "ChimneyBand", Vector3.new(7, 2, 7), CFrame.new(p.X, 1.2 + H + 44, p.Z), rgb(70, 70, 72), "trim")
			Kit.part(m, "ChimneyTop", Vector3.new(7, 1.4, 7), CFrame.new(p.X, 1.2 + H + 51.6, p.Z), rgb(44, 44, 46), "trim")
		end
	end
	local spot = Instance.new("Attachment")
	spot.Name = "RescueSpot"
	spot.Parent = m:FindFirstChild("Body") :: BasePart
	spot.WorldPosition = Vector3.new(x, 1.2 + H + 1, z)
	CollectionService:AddTag(spot, "RescueSpot")
	return m
end

-- Street props -------------------------------------------------------------------------------

local METAL = rgb(38, 40, 44)
local REACH = 5 -- studs from the sidewalk: blocks that start lower than this can be bumped into

-- Turns a plain prop into the real one: the light version of its model (PropModel), as anchored blocks of the map.
-- Keeps what other systems look for: "Head" with the lamp's light and wire, and the lamps of a traffic light by name.
-- Up close each client covers it with the detailed version (StreetPropController).
function Kit.skin(m: Model): Model
	local prop = PropRules.read(m)
	if prop == nil or m:GetAttribute("PropAt") then
		return m
	end
	local keep: { Instance } = {}
	local head = m:FindFirstChild("Head")
	for _, d in if head then head:GetChildren() else {} do
		table.insert(keep, d)
	end
	local wire: Vector3? = nil
	for _, d in keep do
		if d:IsA("Attachment") then
			wire = d.WorldPosition
		end
	end
	local v = BlockVisual.new(prop.kind, PropModel[prop.kind].far, false)
	BlockVisual.paint(v, prop.paint or METAL)
	for _, l in v.labels do
		l.Text = prop.label or l.Text
	end
	BlockVisual.place(v, prop.at, prop.scale)
	for name, list in v.lamps do
		for _, l in list do
			l.part.Name = name
			-- as placed: green one way, red the other; the clients run them
			local on = name == "ns.green" or name == "ew.red"
			if on or not name:find("%.") then
				l.part.Color = l.color
			end
			if on then
				l.part.Material = Enum.Material.Neon
			end
			if name == "night" then
				if #keep == 0 then
					CollectionService:AddTag(l.part, "NightLight")
				else
					l.part.Name = "Head"
					for _, d in keep do
						d.Parent = l.part
						if d:IsA("Attachment") and wire then
							d.WorldPosition = wire
						end
					end
				end
			end
		end
	end
	local before = 0
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") then
			before += 1
		end
		d:Destroy()
	end
	for _, p in v.parts do
		local low = p.Position.Y - p.Size.Y / 2 - prop.at.Position.Y
		local solid = low < REACH and p.Transparency < 1
		p.CanCollide = solid
		p.CanQuery = solid
		p.Parent = m
	end
	v.model:Destroy()
	PropRules.write(m, prop)
	Kit.partCount += #v.parts - before
	return m
end

local function prop(parent: Instance, name: string): Model
	local m = Kit.model(parent, name)
	CollectionService:AddTag(m, "StreetProp")
	return m
end

function Kit.lamp(parent: Instance, x: number, z: number, armDir: Vector3)
	local m = prop(parent, "StreetLamp")
	Kit.part(m, "Base", Vector3.new(1.4, 1.6, 1.4), CFrame.new(x, 1.8, z), METAL, "base")
	Kit.part(m, "Pole", Vector3.new(0.6, 15, 0.6), CFrame.new(x, 1 + 8, z), METAL, "plain", { smooth = true })
	local hx, hz = x + armDir.X * 3.4, z + armDir.Z * 3.4
	Kit.part(m, "Arm", Vector3.new(math.max(0.4, math.abs(armDir.X) * 6.6), 0.4, math.max(0.4, math.abs(armDir.Z) * 6.6)), CFrame.new(x + armDir.X * 1.7, 16.2, z + armDir.Z * 1.7), METAL, "plain", { smooth = true, decor = true })
	Kit.part(m, "Hood", Vector3.new(2.6, 0.6, 1.6), CFrame.new(hx, 16, hz), METAL, "plain", { smooth = true, decor = true })
	local head = Kit.part(m, "Head", Vector3.new(2, 0.3, 1.2), CFrame.new(hx, 15.6, hz), rgb(236, 222, 186), "plain", { smooth = true, decor = true })
	local light = Instance.new("PointLight")
	light.Name = "NightLight"
	light.Range = 30
	light.Brightness = 1.6
	light.Color = rgb(255, 210, 150)
	light.Shadows = false
	light.Enabled = false
	light.Parent = head
	CollectionService:AddTag(light, "NightLight")
	local a = Instance.new("Attachment")
	a.Name = "Wire"
	a.Parent = head
	return Kit.skin(m)
end

function Kit.tree(parent: Instance, x: number, z: number, leaf: Color3, scale: number)
	local m = prop(parent, "Tree")
	local h = 7 * scale
	Kit.part(m, "Trunk", Vector3.new(1.2 * scale, h, 1.2 * scale), CFrame.new(x, 1 + h / 2, z), rgb(72, 56, 44), "plain")
	Kit.part(m, "Canopy", Vector3.new(8, 4, 8) * scale, CFrame.new(x, 1 + h + 1.4 * scale, z), leaf, "wall", { top = "floor" })
	Kit.part(m, "CanopyMid", Vector3.new(6, 3, 6) * scale, CFrame.new(x, 1 + h + 4.6 * scale, z) * CFrame.Angles(0, math.rad(45), 0), leaf:Lerp(Color3.new(0, 0, 0), 0.08), "wall", { top = "floor" })
	Kit.part(m, "CanopyTop", Vector3.new(3, 2, 3) * scale, CFrame.new(x, 1 + h + 7 * scale, z), leaf:Lerp(Color3.new(0, 0, 0), 0.14), "wall", { top = "floor", decor = true })
	Kit.skin(m)
end

-- Bare tree (cemetery): trunk and crooked branches.
function Kit.bareTree(parent: Instance, x: number, z: number, scale: number)
	local m = prop(parent, "BareTree")
	local bark = rgb(64, 54, 46)
	local h = 9 * scale
	Kit.part(m, "Trunk", Vector3.new(1.3 * scale, h, 1.3 * scale), CFrame.new(x, 1 + h / 2, z), bark, "plain")
	for k = 0, 3 do
		local yaw = math.rad(k * 90 + 25)
		local cf = CFrame.new(x, 1 + h * (0.55 + 0.12 * (k % 2)), z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(-50), 0, 0) * CFrame.new(0, 2.6 * scale, 0)
		Kit.part(m, "Branch", Vector3.new(0.6, 5.2 * scale, 0.6), cf, bark, "plain", { decor = true })
	end
end

function Kit.bench(parent: Instance, x: number, z: number, yaw: number)
	local m = prop(parent, "Bench")
	local base = CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	Kit.part(m, "Seat", Vector3.new(6, 0.4, 2), base * CFrame.new(0, 2.6, 0), rgb(92, 68, 50), "trim")
	Kit.part(m, "Back", Vector3.new(6, 1.6, 0.3), base * CFrame.new(0, 3.8, 0.9), rgb(92, 68, 50), "trim", { decor = true })
	for k = -1, 1, 2 do
		Kit.part(m, "Leg", Vector3.new(0.4, 2.2, 2), base * CFrame.new(k * 2.6, 1.9, 0), METAL, "plain", { smooth = true, decor = true })
	end
	Kit.skin(m)
end

function Kit.bin(parent: Instance, x: number, z: number)
	local m = prop(parent, "TrashBin")
	Kit.part(m, "Bin", Vector3.new(1.8, 3, 1.8), CFrame.new(x, 2.5, z), rgb(36, 50, 42), "base")
	Kit.part(m, "Lid", Vector3.new(2, 0.4, 2), CFrame.new(x, 4.2, z), METAL, "plain", { smooth = true, decor = true })
	Kit.skin(m)
end

function Kit.hydrant(parent: Instance, x: number, z: number)
	local m = prop(parent, "Hydrant")
	Kit.part(m, "Body", Vector3.new(1.2, 2.4, 1.2), CFrame.new(x, 2.2, z), rgb(128, 36, 32), "base")
	Kit.part(m, "Cap", Vector3.new(1.5, 0.5, 1.5), CFrame.new(x, 3.6, z), rgb(96, 30, 28), "plain", { decor = true })
	Kit.skin(m)
end

function Kit.busStop(parent: Instance, x: number, z: number, yaw: number)
	local m = prop(parent, "BusStop")
	local base = CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	Kit.part(m, "Roof", Vector3.new(10, 0.5, 4), base * CFrame.new(0, 9, 0.2), METAL, "plain", { smooth = true })
	Kit.part(m, "Back", Vector3.new(10, 6.5, 0.3), base * CFrame.new(0, 5, 1.7), rgb(70, 86, 96), "glass", { breakKind = "Glass", transparency = 0.45 })
	for k = -1, 1, 2 do
		Kit.part(m, "Post", Vector3.new(0.5, 8, 0.5), base * CFrame.new(k * 4.7, 5, 1.6), METAL, "plain", { smooth = true, decor = true })
	end
	Kit.part(m, "Seat", Vector3.new(7, 0.4, 1.4), base * CFrame.new(0, 2.8, 1), rgb(92, 68, 50), "trim")
	local sp = Kit.part(m, "Sign", Vector3.new(3, 1.6, 0.3), base * CFrame.new(-4.7, 10.4, 1.6), rgb(30, 52, 78), "plain", { decor = true })
	Kit.sign(sp, Enum.NormalId.Front, "ÔNIBUS", rgb(230, 228, 220))
	Kit.skin(m)
end

function Kit.newsstand(parent: Instance, x: number, z: number, yaw: number, roof: Color3)
	local m = prop(parent, "Newsstand")
	local base = CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	Kit.part(m, "Body", Vector3.new(7, 5, 3.4), base * CFrame.new(0, 3.5, 0), rgb(40, 62, 50), "trim")
	Kit.part(m, "Roof", Vector3.new(8, 0.6, 4.2), base * CFrame.new(0, 6.3, 0), roof, "roof")
	local sp = Kit.part(m, "Sign", Vector3.new(6, 1.2, 0.3), base * CFrame.new(0, 7.2, -1.6), rgb(28, 30, 32), "plain", { decor = true })
	Kit.sign(sp, Enum.NormalId.Front, "BANCA", rgb(220, 196, 130))
	Kit.skin(m)
end

function Kit.streetSign(parent: Instance, x: number, z: number, text: string)
	local m = prop(parent, "StreetSign")
	-- plate above bus height (it overhangs the corner of the road)
	Kit.part(m, "Post", Vector3.new(0.4, 11, 0.4), CFrame.new(x, 6.5, z), METAL, "plain", { smooth = true, decor = true })
	local sp = Kit.part(m, "Plate", Vector3.new(7, 1.4, 0.3), CFrame.new(x, 11.8, z), rgb(30, 70, 50), "plain", { decor = true })
	Kit.sign(sp, Enum.NormalId.Front, text, rgb(236, 234, 226))
	Kit.sign(sp, Enum.NormalId.Back, text, rgb(236, 234, 226))
	Kit.skin(m)
end

function Kit.trafficLight(parent: Instance, x: number, z: number, armDir: Vector3)
	local m = prop(parent, "TrafficLight")
	CollectionService:AddTag(m, "TrafficLight")
	Kit.part(m, "Base", Vector3.new(1.4, 1.4, 1.4), CFrame.new(x, 1.7, z), METAL, "base")
	Kit.part(m, "Pole", Vector3.new(0.7, 16, 0.7), CFrame.new(x, 1 + 8, z), METAL, "plain", { smooth = true })
	local ax, az = x + armDir.X * 5, z + armDir.Z * 5
	Kit.part(m, "Arm", Vector3.new(math.max(0.5, math.abs(armDir.X) * 10), 0.5, math.max(0.5, math.abs(armDir.Z) * 10)), CFrame.new(ax, 16.4, az), METAL, "plain", { smooth = true, decor = true })
	Kit.part(m, "HeadNS", Vector3.new(1.4, 3.6, 1.4), CFrame.new(ax + armDir.X * 4, 15, az + armDir.Z * 4), rgb(30, 32, 34), "trim", { decor = true })
	Kit.part(m, "LampNS", Vector3.new(1.5, 1, 1.5), CFrame.new(ax + armDir.X * 4, 15, az + armDir.Z * 4), rgb(60, 200, 110), "plain", { decor = true, neon = true })
	Kit.part(m, "HeadEW", Vector3.new(1.4, 3.6, 1.4), CFrame.new(x, 11, z), rgb(30, 32, 34), "trim", { decor = true })
	Kit.part(m, "LampEW", Vector3.new(1.5, 1, 1.5), CFrame.new(x, 11, z), rgb(200, 50, 44), "plain", { decor = true, neon = true })
	Kit.skin(m)
end

function Kit.container(parent: Instance, x: number, y: number, z: number, alongX: boolean, color: Color3)
	local size = if alongX then Vector3.new(20, 8.6, 8) else Vector3.new(8, 8.6, 20)
	Kit.part(parent, "Container", size, CFrame.new(x, y + 4.3, z), color, "trim", { breakKind = "Panel", tags = { "CargoBox" } })
end

-- Port crane (landmark)
function Kit.crane(parent: Instance, x: number, z: number, color: Color3)
	local m = Kit.model(parent, "Crane")
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			Kit.part(m, "Leg", Vector3.new(2.4, 40, 2.4), CFrame.new(x + sx * 9, 1 + 20, z + sz * 9), color, "trim")
		end
		Kit.part(m, "Brace", Vector3.new(1.2, 1.2, 20), CFrame.new(x + sx * 9, 22, z), color, "trim", { decor = true })
	end
	Kit.part(m, "Platform", Vector3.new(22, 3, 22), CFrame.new(x, 42.5, z), color, "base")
	Kit.part(m, "Tower", Vector3.new(6, 26, 6), CFrame.new(x, 57, z), color, "trim")
	Kit.part(m, "Boom", Vector3.new(80, 3, 4), CFrame.new(x + 34, 70, z), color, "trim")
	Kit.part(m, "CounterJib", Vector3.new(24, 3, 4), CFrame.new(x - 16, 70, z), color, "trim")
	Kit.part(m, "Counterweight", Vector3.new(7, 7, 6), CFrame.new(x - 24, 66, z), rgb(62, 64, 68), "base")
	Kit.part(m, "Cab", Vector3.new(7, 6, 7), CFrame.new(x + 5, 64, z), rgb(200, 196, 186), "wall")
	Kit.part(m, "Cable", Vector3.new(0.3, 30, 0.3), CFrame.new(x + 60, 53.5, z), rgb(30, 30, 32), "plain", { decor = true })
	Kit.part(m, "Hook", Vector3.new(3, 2, 3), CFrame.new(x + 60, 38, z), rgb(150, 120, 50), "trim", { decor = true })
	return m
end

return Kit

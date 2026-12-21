--!strict
-- Edit-mode building kit for the city (stud style, parts only, no meshes).
-- Surface roles: walls = Universal, floors/roofs = Studs, trims/structure = Weld, glass = Smooth.
-- Tags used at runtime:
--   WindowGlass  glass that lights up at night         Breakable  facade panel / glass / sign / awning
--   StreetProp   whole street object (Model) that breaks NightLight  lights switched on at night
--   TrafficLight intersection light (Model)             RescueSpot  Attachment where a pedestrian can be in danger

local CollectionService = game:GetService("CollectionService")

local Kit = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
Kit.rgb = rgb

local ROLE: { [string]: Enum.SurfaceType } = {
	wall = Enum.SurfaceType.Universal,
	floor = Enum.SurfaceType.Studs,
	roof = Enum.SurfaceType.Studs,
	trim = Enum.SurfaceType.Weld,
	glass = Enum.SurfaceType.Smooth,
	plain = Enum.SurfaceType.Smooth,
}
local FACES = { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }

Kit.partCount = 0

export type Opts = {
	decor: boolean?, -- small: no touch/query/shadow
	collide: boolean?,
	transparency: number?,
	material: Enum.Material?,
	shape: Enum.PartType?,
	wedge: boolean?,
	top: string?, -- role for the top face only
	tags: { string }?,
	breakKind: string?, -- "Glass" | "Panel": adds the Breakable tag
}

function Kit.part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, role: string, opts: Opts?): BasePart
	local o: Opts = opts or {}
	local p: BasePart = if o.wedge then Instance.new("WedgePart") else Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = o.material or Enum.Material.Plastic
	if o.shape and p:IsA("Part") then
		p.Shape = o.shape
	end
	local tiny = size.X < 0.5 and size.Y < 0.5 and size.Z < 0.5
	local pattern = if tiny then Enum.SurfaceType.Smooth else (ROLE[role] or Enum.SurfaceType.Universal)
	for _, face in FACES do
		(p :: any)[face] = pattern
	end
	if o.top and not tiny then
		p.TopSurface = ROLE[o.top]
	end
	p.CanCollide = if o.collide == nil then true else o.collide
	p.CanTouch = false -- nothing in the city uses Touched (cheaper physics)
	local small = size.X * size.Y * size.Z < 40
	if o.decor or small then
		p.CastShadow = false
	end
	if o.decor then
		p.CanQuery = false
	end
	if o.transparency then
		p.Transparency = o.transparency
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

function Kit.sign(partOnFace: BasePart, face: Enum.NormalId, text: string, color: Color3, bg: Color3?)
	local g = Instance.new("SurfaceGui")
	g.Name = "Sign"
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 24
	g.LightInfluence = 0.3
	g.Parent = partOnFace
	local l = Instance.new("TextLabel")
	l.Name = "Text"
	l.Size = UDim2.fromScale(0.92, 0.84)
	l.Position = UDim2.fromScale(0.04, 0.08)
	l.BackgroundTransparency = if bg then 0 else 1
	if bg then
		l.BackgroundColor3 = bg
	end
	l.BorderSizePixel = 0
	l.Text = text
	l.TextColor3 = color
	l.TextScaled = true
	l.Font = Enum.Font.GothamBlack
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

-- A box stuck on a face: `width` along the face, `height`, `depth` out of the face.
local function faceBox(parent: Instance, name: string, center: Vector3, halfDepth: number, face: string, alongOffset: number, width: number, height: number, depth: number, y: number, protrude: number, color: Color3, role: string, opts: Opts?): BasePart
	local f = FACE[face]
	local size = if math.abs(f.normal.Z) > 0.5 then Vector3.new(width, height, depth) else Vector3.new(depth, height, width)
	local pos = Vector3.new(center.X, y, center.Z) + f.normal * (halfDepth + protrude - depth / 2) + f.along * alongOffset
	return Kit.part(parent, name, size, CFrame.new(pos), color, role, opts)
end
Kit.faceBox = faceBox

export type BuildingSpec = {
	name: string,
	x: number,
	z: number,
	w: number, -- size along X
	d: number, -- size along Z
	floors: number,
	floorH: number?,
	body: Color3,
	trim: Color3,
	glass: Color3,
	roofColor: Color3,
	fronts: { string }, -- faces that get full facade detail; fronts[1] is the main entrance
	style: string, -- office | apartment | shop | hotel | hospital | school | mall
	sign: string?,
	signColor: Color3?,
	interior: boolean?,
	roof: string?, -- flat | stepped
	baseY: number?,
}

local GLASS_NIGHT = { "WindowGlass" }

-- Generic multi-storey building with detailed street faces, breakable glass bands and a roof.
function Kit.building(parent: Instance, spec: BuildingSpec): Model
	local m = Kit.model(parent, spec.name)
	local fh = spec.floorH or 12
	local baseY = spec.baseY or 1
	local H = spec.floors * fh
	local c = Vector3.new(spec.x, 0, spec.z)
	local w, d = spec.w, spec.d
	local function half(face: string): number
		return if face == "N" or face == "S" then d / 2 else w / 2
	end
	local function faceW(face: string): number
		return if face == "N" or face == "S" then w else d
	end

	-- body
	if spec.interior then
		-- hollow ground floor: floor, 3 walls, front wall split around a wide door, ceiling, upper core
		local f = FACE[spec.fronts[1]]
		local hw = fh
		Kit.part(m, "GroundFloor", Vector3.new(w - 2, 0.4, d - 2), CFrame.new(c.X, baseY + 0.2, c.Z), rgb(220, 205, 180), "floor")
		for _, face in { "N", "S", "E", "W" } do
			local fw = faceW(face)
			if face == spec.fronts[1] then
				local door = math.min(16, fw * 0.3)
				local side = (fw - door) / 2
				faceBox(m, "Wall", c, half(face), face, -(door + side) / 2, side, hw, 1, baseY + hw / 2, 0, spec.body, "wall")
				faceBox(m, "Wall", c, half(face), face, (door + side) / 2, side, hw, 1, baseY + hw / 2, 0, spec.body, "wall")
				faceBox(m, "Lintel", c, half(face), face, 0, door, 2, 1, baseY + hw - 1, 0, spec.trim, "trim")
			else
				faceBox(m, "Wall", c, half(face), face, 0, fw, hw, 1, baseY + hw / 2, 0, spec.body, "wall")
			end
		end
		if spec.floors > 1 then
			Kit.part(m, "Core", Vector3.new(w, H - hw, d), CFrame.new(c.X, baseY + hw + (H - hw) / 2, c.Z), spec.body, "wall")
		else
			Kit.part(m, "Ceiling", Vector3.new(w, 1, d), CFrame.new(c.X, baseY + hw + 0.5, c.Z), spec.body, "wall")
		end
		-- simple interior: counter, two shelves, a rug
		local inward = -f.normal
		local ic = c + inward * (half(spec.fronts[1]) * 0.35)
		Kit.part(m, "Counter", if math.abs(f.normal.Z) > 0.5 then Vector3.new(14, 3, 3) else Vector3.new(3, 3, 14), CFrame.new(ic.X, baseY + 1.9, ic.Z), spec.trim, "trim")
		local back = c + inward * (half(spec.fronts[1]) - 3)
		for k = -1, 1, 2 do
			local p = back + f.along * (k * faceW(spec.fronts[1]) * 0.25)
			Kit.part(m, "Shelf", if math.abs(f.normal.Z) > 0.5 then Vector3.new(12, 7, 2) else Vector3.new(2, 7, 12), CFrame.new(p.X, baseY + 3.9, p.Z), rgb(170, 115, 70), "trim")
		end
		Kit.part(m, "Rug", Vector3.new(12, 0.1, 12), CFrame.new(c.X, baseY + 0.45, c.Z), spec.signColor or rgb(200, 80, 90), "plain", { decor = true })
		m:SetAttribute("HasInterior", true)
	else
		Kit.part(m, "Core", Vector3.new(w, H, d), CFrame.new(c.X, baseY + H / 2, c.Z), spec.body, "wall")
	end
	Kit.part(m, "Plinth", Vector3.new(w + 1, 1.2, d + 1), CFrame.new(c.X, baseY + 0.6, c.Z), spec.trim, "trim")

	-- corner pilasters
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			Kit.part(m, "Pilaster", Vector3.new(2, H, 2), CFrame.new(c.X + sx * (w / 2), baseY + H / 2, c.Z + sz * (d / 2)), spec.trim, "trim")
		end
	end

	-- facades
	for index, face in spec.fronts do
		local fw = faceW(face)
		local hd = half(face)
		local main = index == 1
		-- ground floor: shop window, door, awning, sign
		if not spec.interior or not main then
			faceBox(m, "ShopGlass", c, hd, face, if main then -fw * 0.16 else 0, fw * (if main then 0.5 else 0.7), 6, 0.4, baseY + 4.6, 0.3, spec.glass, "glass", { tags = GLASS_NIGHT, breakKind = "Glass" })
		end
		if main then
			if not spec.interior then
				faceBox(m, "DoorFrame", c, hd, face, fw * 0.28, 7, 9, 0.6, baseY + 4.5 + 0.6, 0.5, spec.trim, "trim")
				faceBox(m, "Door", c, hd, face, fw * 0.28, 5, 8, 0.3, baseY + 4.0 + 0.6, 0.7, spec.glass:Lerp(Color3.new(1, 1, 1), 0.3), "glass")
			else
				faceBox(m, "Entrance", c, hd, face, 0, math.min(16, fw * 0.3) + 2, 1.2, 1.2, baseY + fh - 0.3, 0.8, spec.trim, "trim")
			end
			if spec.sign then
				local signPart = faceBox(m, "SignBoard", c, hd, face, 0, math.min(fw * 0.6, 40), 3.2, 0.6, baseY + fh - 2.2 + (if spec.interior then 3.4 else 0), 1.0, spec.signColor or spec.trim, "trim", { breakKind = "Panel" })
				Kit.sign(signPart, FACE[face].surface, spec.sign, Color3.new(1, 1, 1))
			end
		end
		faceBox(m, "Awning", c, hd, face, if main then -fw * 0.16 else 0, fw * (if main then 0.54 else 0.74), 0.6, 4, baseY + 8.2, 4, spec.roofColor, "roof", { breakKind = "Panel", decor = true })
		-- upper floors
		for f = 2, spec.floors do
			local y0 = baseY + (f - 1) * fh
			if spec.style == "apartment" then
				for k = -1, 1, 2 do
					faceBox(m, "Window", c, hd, face, k * fw * 0.22, fw * 0.3, fh * 0.48, 0.4, y0 + fh * 0.52, 0.3, spec.glass, "glass", { tags = GLASS_NIGHT, breakKind = "Glass" })
				end
				if f % 2 == 0 then
					faceBox(m, "Balcony", c, hd, face, 0, fw * 0.8, 0.6, 3, y0 + 0.6, 3, spec.trim, "floor", { breakKind = "Panel" })
				else
					faceBox(m, "Sill", c, hd, face, 0, fw - 6, 0.6, 1, y0 + fh * 0.26, 0.9, spec.trim, "trim", { decor = true })
				end
			else
				local tall = if spec.style == "office" or spec.style == "mall" then 0.66 else 0.5
				faceBox(m, "Window", c, hd, face, 0, fw - 5, fh * tall, 0.4, y0 + fh * 0.55, 0.3, spec.glass, "glass", { tags = GLASS_NIGHT, breakKind = "Glass" })
				faceBox(m, "Sill", c, hd, face, 0, fw - 4, 0.6, 1, y0 + fh * (0.55 - tall / 2) - 0.3, 0.9, spec.trim, "trim", { decor = true })
			end
		end
		-- vertical accent strip in the middle of wide office / hotel faces
		if (spec.style == "office" or spec.style == "hotel") and fw > 50 and spec.floors > 3 then
			faceBox(m, "Mullion", c, hd, face, 0, 2, H - fh, 1.2, baseY + fh + (H - fh) / 2, 1.0, spec.trim, "trim")
		end
	end

	-- cornice + roof
	local top = baseY + H
	Kit.part(m, "Cornice", Vector3.new(w + 1.6, 1.4, d + 1.6), CFrame.new(c.X, top + 0.7, c.Z), spec.trim, "trim")
	if spec.roof == "stepped" then
		Kit.part(m, "Roof1", Vector3.new(w * 0.74, 4, d * 0.74), CFrame.new(c.X, top + 3.4, c.Z), spec.roofColor, "wall", { top = "roof" })
		Kit.part(m, "Roof2", Vector3.new(w * 0.48, 4, d * 0.48), CFrame.new(c.X, top + 7.4, c.Z), spec.roofColor:Lerp(Color3.new(0, 0, 0), 0.12), "wall", { top = "roof" })
		Kit.part(m, "Roof3", Vector3.new(w * 0.24, 3, d * 0.24), CFrame.new(c.X, top + 10.9, c.Z), spec.trim, "trim")
	else
		Kit.part(m, "RoofDeck", Vector3.new(w - 1, 0.4, d - 1), CFrame.new(c.X, top + 1.5, c.Z), spec.roofColor, "roof")
		for _, face in { "N", "S", "E", "W" } do
			faceBox(m, "Parapet", c, half(face), face, 0, faceW(face) + 1.6, 2.6, 1, top + 2.6, 0.8, spec.trim, "trim")
		end
		Kit.part(m, "AirCon", Vector3.new(6, 3, 4), CFrame.new(c.X - w * 0.2, top + 3.2, c.Z + d * 0.15), rgb(200, 205, 210), "trim")
		if spec.floors >= 4 then
			Kit.part(m, "WaterTank", Vector3.new(6, 6, 6), CFrame.new(c.X + w * 0.2, top + 4.7, c.Z - d * 0.2), rgb(150, 110, 80), "trim")
		end
	end
	local spot = Instance.new("Attachment")
	spot.Name = "RescueSpot"
	spot.Parent = m:FindFirstChild("Cornice") :: BasePart
	spot.WorldPosition = Vector3.new(c.X, top + 3.2, c.Z)
	CollectionService:AddTag(spot, "RescueSpot")

	m:SetAttribute("Style", spec.style)
	m:SetAttribute("Floors", spec.floors)
	pcall(function()
		(m :: any).LevelOfDetail = Enum.ModelLevelOfDetail.StreamingMesh
	end)
	return m
end

-- House, front faces `face`. Stepped roof, chimney, porch, picket fence and hedge (stud style).
function Kit.house(parent: Instance, name: string, x: number, z: number, face: string, body: Color3, roof: Color3, floors: number, width: number?, depth: number?): Model
	local m = Kit.model(parent, name)
	local f = FACE[face]
	local w, d = width or 34, depth or 28
	local alongZ = math.abs(f.normal.Z) > 0.5
	local sx, sz = if alongZ then w else d, if alongZ then d else w
	local c = Vector3.new(x, 0, z)
	local hdepth = d / 2
	local fw = w
	local FH = 12
	local H = floors * FH
	local white = rgb(250, 250, 245)
	Kit.part(m, "Base", Vector3.new(sx + 2, 0.8, sz + 2), CFrame.new(x, 1.4, z), rgb(200, 195, 185), "trim")
	Kit.part(m, "Body", Vector3.new(sx, H, sz), CFrame.new(x, 1.8 + H / 2, z), body, "wall")
	for k = -1, 1, 2 do -- corner boards
		faceBox(m, "Corner", c, hdepth, face, k * (fw / 2 - 0.6), 1.4, H, 0.6, 1.8 + H / 2, 0.3, white, "trim", { decor = true })
	end
	faceBox(m, "DoorFrame", c, hdepth, face, -fw * 0.22, 6.4, 9, 0.6, 1.8 + 4.5, 0.4, white, "trim")
	faceBox(m, "Door", c, hdepth, face, -fw * 0.22, 4.6, 8, 0.3, 1.8 + 4, 0.6, rgb(150, 95, 60), "plain")
	faceBox(m, "Porch", c, hdepth, face, -fw * 0.22, 10, 0.6, 4, 2.1, 2, rgb(190, 150, 110), "floor")
	faceBox(m, "PorchRoof", c, hdepth, face, -fw * 0.22, 11, 0.8, 4.4, 1.8 + 10, 2.2, roof, "trim")
	for _, off in { fw * 0.12, fw * 0.32 } do
		faceBox(m, "WindowFrame", c, hdepth, face, off, 6.4, 6, 0.5, 1.8 + 5.6, 0.4, white, "trim")
		faceBox(m, "Window", c, hdepth, face, off, 5, 4.6, 0.3, 1.8 + 5.6, 0.6, rgb(150, 205, 240), "glass", { tags = GLASS_NIGHT, breakKind = "Glass" })
	end
	faceBox(m, "Sill", c, hdepth, face, fw * 0.22, fw * 0.36, 0.6, 1, 1.8 + 2.4, 0.6, white, "trim", { decor = true })
	faceBox(m, "FlowerBox", c, hdepth, face, fw * 0.22, fw * 0.3, 1, 1.2, 1.8 + 1.6, 1.2, rgb(240, 120, 150), "plain", { decor = true })
	if floors > 1 then
		for _, off in { -fw * 0.22, fw * 0.22 } do
			faceBox(m, "WindowUp", c, hdepth, face, off, 8, 4.6, 0.4, 1.8 + FH + 6, 0.4, rgb(150, 205, 240), "glass", { tags = GLASS_NIGHT, breakKind = "Glass" })
		end
		faceBox(m, "FloorBand", c, hdepth, face, 0, fw + 0.8, 0.8, 0.6, 1.8 + FH, 0.5, white, "trim", { decor = true })
	end
	local top = 1.8 + H
	local cut = if alongZ then Vector3.new(0, 0, 1) else Vector3.new(1, 0, 0)
	Kit.part(m, "Eave", Vector3.new(sx + 3, 1, sz + 3), CFrame.new(x, top + 0.5, z), roof, "trim")
	Kit.part(m, "Roof1", Vector3.new(sx + 1, 2.6, sz + 1) - cut * 7, CFrame.new(x, top + 2.3, z), roof, "wall", { top = "roof" })
	Kit.part(m, "Roof2", Vector3.new(sx + 1, 2.6, sz + 1) - cut * 15, CFrame.new(x, top + 4.9, z), roof:Lerp(Color3.new(0, 0, 0), 0.12), "wall", { top = "roof" })
	Kit.part(m, "Roof3", Vector3.new(sx + 1, 2.6, sz + 1) - cut * 22, CFrame.new(x, top + 7.5, z), roof:Lerp(Color3.new(0, 0, 0), 0.22), "wall", { top = "roof" })
	local ch = c + f.along * (fw * 0.3) - f.normal * 3
	Kit.part(m, "Chimney", Vector3.new(3, 10, 3), CFrame.new(ch.X, top + 6, ch.Z), rgb(190, 110, 90), "trim")
	Kit.part(m, "ChimneyCap", Vector3.new(3.8, 1, 3.8), CFrame.new(ch.X, top + 11.5, ch.Z), rgb(120, 120, 125), "trim", { decor = true })
	-- front garden: picket fence with a gap at the path, and a path to the door
	local yardDepth = 9
	local fenceLine = c + f.normal * (hdepth + yardDepth)
	local gapAt = -fw * 0.22
	local function fenceRun(from: number, to: number)
		local mid = (from + to) / 2
		local len = to - from
		local p = fenceLine + f.along * mid
		local rail = if alongZ then Vector3.new(len, 0.6, 0.5) else Vector3.new(0.5, 0.6, len)
		Kit.part(m, "FenceRail", rail, CFrame.new(p.X, 3.4, p.Z), white, "trim", { decor = true })
		local pickets = if alongZ then Vector3.new(len, 2.4, 0.3) else Vector3.new(0.3, 2.4, len)
		Kit.part(m, "FencePickets", pickets, CFrame.new(p.X, 2.4, p.Z), white, "wall", { decor = true, top = "trim" })
	end
	fenceRun(-fw / 2 - 2, gapAt - 3)
	fenceRun(gapAt + 3, fw / 2 + 2)
	local pathP = c + f.normal * (hdepth + yardDepth / 2) + f.along * gapAt
	local pathSize = if alongZ then Vector3.new(4, 0.2, yardDepth) else Vector3.new(yardDepth, 0.2, 4)
	Kit.part(m, "Path", pathSize, CFrame.new(pathP.X, 1.3, pathP.Z), rgb(225, 215, 195), "floor", { decor = true, collide = false })
	local hp = c + f.normal * (hdepth + 3) + f.along * (fw * 0.25)
	local hedgeSize = if alongZ then Vector3.new(fw * 0.4, 2.4, 2.4) else Vector3.new(2.4, 2.4, fw * 0.4)
	Kit.part(m, "Hedge", hedgeSize, CFrame.new(hp.X, 2.4, hp.Z), rgb(70, 160, 70), "wall", { decor = true, top = "floor" })
	local spot = Instance.new("Attachment")
	spot.Name = "RescueSpot"
	spot.Parent = m:FindFirstChild("Eave") :: BasePart
	spot.WorldPosition = Vector3.new(x, top + 10, z)
	CollectionService:AddTag(spot, "RescueSpot")
	return m
end

-- Warehouse / factory: big shed with roll-up doors and a sawtooth roof.
function Kit.warehouse(parent: Instance, name: string, x: number, z: number, w: number, d: number, face: string, body: Color3, accent: Color3, chimneys: boolean, sign: string?): Model
	local m = Kit.model(parent, name)
	local c = Vector3.new(x, 0, z)
	local f = FACE[face]
	local H = 20
	local hd = if face == "N" or face == "S" then d / 2 else w / 2
	local fw = if face == "N" or face == "S" then w else d
	Kit.part(m, "Body", Vector3.new(w, H, d), CFrame.new(x, 1 + H / 2, z), body, "wall")
	Kit.part(m, "Plinth", Vector3.new(w + 1, 1.6, d + 1), CFrame.new(x, 1.8, z), rgb(120, 120, 125), "trim")
	for k = -1, 1, 2 do
		faceBox(m, "RollDoorFrame", c, hd, face, k * fw * 0.22, 16, 14, 0.6, 1 + 7.4, 0.4, accent, "trim")
		faceBox(m, "RollDoor", c, hd, face, k * fw * 0.22, 14, 12.6, 0.4, 1 + 6.8, 0.7, rgb(170, 175, 180), "trim", { breakKind = "Panel" })
	end
	faceBox(m, "Dock", c, hd, face, 0, fw * 0.8, 2, 6, 2, 6, rgb(150, 150, 150), "floor")
	faceBox(m, "WindowBand", c, hd, face, 0, fw - 6, 3, 0.4, 1 + H - 4, 0.3, rgb(160, 200, 225), "glass", { tags = GLASS_NIGHT, breakKind = "Glass" })
	faceBox(m, "Stripe", c, hd, face, 0, fw + 0.4, 1, 0.4, 1 + H - 0.5, 0.3, accent, "trim", { decor = true })
	-- corrugated ribs on the main face and high windows on the two side faces
	for k = -3, 3 do
		if k ~= 0 then
			local off = k * fw * 0.13 + (if k > 0 then fw * 0.03 else -fw * 0.03)
			if math.abs(math.abs(off) - fw * 0.22) > 9 then
				faceBox(m, "Rib", c, hd, face, off, 1.2, H - 5, 0.5, 1 + (H - 5) / 2 + 1.6, 0.3, body:Lerp(Color3.new(0, 0, 0), 0.12), "trim", { decor = true })
			end
		end
	end
	local sides = if face == "N" or face == "S" then { "E", "W" } else { "N", "S" }
	for _, sf in sides do
		local shd = if sf == "N" or sf == "S" then d / 2 else w / 2
		local sfw = if sf == "N" or sf == "S" then w else d
		faceBox(m, "SideWindows", c, shd, sf, 0, sfw * 0.7, 3, 0.4, 1 + H - 5, 0.3, rgb(160, 200, 225), "glass", { tags = GLASS_NIGHT, breakKind = "Glass" })
		faceBox(m, "SideStripe", c, shd, sf, 0, sfw + 0.4, 1, 0.4, 1 + H - 0.5, 0.3, accent, "trim", { decor = true })
	end
	for k = -1, 1 do
		local vp = c - f.normal * (hd * 0.3) + f.along * (k * fw * 0.33)
		Kit.part(m, "RoofVent", Vector3.new(4, 3, 4), CFrame.new(vp.X, 1 + H + 7.5, vp.Z), rgb(200, 205, 210), "trim", { decor = true })
	end
	-- sawtooth roof (three wedges)
	local along = if face == "N" or face == "S" then "X" else "Z"
	for k = -1, 1 do
		local size = if along == "X" then Vector3.new(w / 3 - 0.5, 6, d) else Vector3.new(w, 6, d / 3 - 0.5)
		local pos = if along == "X" then Vector3.new(x + k * w / 3, 1 + H + 3, z) else Vector3.new(x, 1 + H + 3, z + k * d / 3)
		local rot = if along == "X" then CFrame.Angles(0, math.rad(90), 0) else CFrame.identity
		local wedgeSize = if along == "X" then Vector3.new(size.Z, size.Y, size.X) else size
		Kit.part(m, "Sawtooth", wedgeSize, CFrame.new(pos) * rot, rgb(150, 155, 165), "roof", { wedge = true })
	end
	if sign then
		local sp = faceBox(m, "SignBoard", c, hd, face, 0, math.min(36, fw * 0.5), 4, 0.6, 1 + H - 8.5, 0.6, accent, "trim", { breakKind = "Panel" })
		Kit.sign(sp, f.surface, sign, rgb(30, 30, 35))
	end
	if chimneys then
		for k = -1, 1, 2 do
			local p = c - f.normal * (hd * 0.4) + f.along * (k * fw * 0.3)
			Kit.part(m, "ChimneyBase", Vector3.new(8, 6, 8), CFrame.new(p.X, 1 + H + 3, p.Z), rgb(160, 80, 60), "trim")
			Kit.part(m, "Chimney", Vector3.new(5, 34, 5), CFrame.new(p.X, 1 + H + 23, p.Z), rgb(185, 95, 70), "wall")
			Kit.part(m, "ChimneyBand", Vector3.new(6, 2, 6), CFrame.new(p.X, 1 + H + 33, p.Z), rgb(240, 240, 240), "trim")
		end
	end
	local spot = Instance.new("Attachment")
	spot.Name = "RescueSpot"
	spot.Parent = m:FindFirstChild("Body") :: BasePart
	spot.WorldPosition = Vector3.new(x, 1 + H + 1, z)
	CollectionService:AddTag(spot, "RescueSpot")
	m:SetAttribute("HasInterior", false)
	return m
end

-- Street props ---------------------------------------------------------------------------------

local function prop(parent: Instance, name: string): Model
	local m = Kit.model(parent, name)
	CollectionService:AddTag(m, "StreetProp")
	return m
end

function Kit.lamp(parent: Instance, x: number, z: number, armDir: Vector3)
	local m = prop(parent, "StreetLamp")
	Kit.part(m, "Pole", Vector3.new(0.8, 14, 0.8), CFrame.new(x, 1 + 7, z), rgb(55, 60, 72), "trim")
	local hx, hz = x + armDir.X * 3, z + armDir.Z * 3
	Kit.part(m, "Arm", Vector3.new(math.max(0.6, math.abs(armDir.X) * 6), 0.6, math.max(0.6, math.abs(armDir.Z) * 6)), CFrame.new(x + armDir.X * 1.5, 14.6, z + armDir.Z * 1.5), rgb(55, 60, 72), "trim", { decor = true })
	local head = Kit.part(m, "Head", Vector3.new(2.2, 0.9, 2.2), CFrame.new(hx, 14.4, hz), rgb(250, 240, 200), "plain", { decor = true })
	local light = Instance.new("PointLight")
	light.Name = "NightLight"
	light.Range = 26
	light.Brightness = 1.4
	light.Color = rgb(255, 220, 160)
	light.Enabled = false
	light.Parent = head
	CollectionService:AddTag(light, "NightLight")
	local a = Instance.new("Attachment")
	a.Name = "Wire"
	a.Parent = head
	return m
end

function Kit.tree(parent: Instance, x: number, z: number, leaf: Color3, scale: number)
	local m = prop(parent, "Tree")
	local h = 6 * scale
	Kit.part(m, "Trunk", Vector3.new(1.4 * scale, h, 1.4 * scale), CFrame.new(x, 1 + h / 2, z), rgb(125, 85, 55), "trim")
	Kit.part(m, "Canopy", Vector3.new(7, 4, 7) * scale, CFrame.new(x, 1 + h + 1.6 * scale, z), leaf, "wall", { top = "roof" })
	Kit.part(m, "CanopyTop", Vector3.new(4.4, 3, 4.4) * scale, CFrame.new(x, 1 + h + 4.8 * scale, z) * CFrame.Angles(0, math.rad(45), 0), leaf:Lerp(Color3.new(1, 1, 1), 0.08), "wall", { top = "roof" })
end

function Kit.bench(parent: Instance, x: number, z: number, yaw: number)
	local m = prop(parent, "Bench")
	local base = CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	Kit.part(m, "Seat", Vector3.new(6, 0.5, 2), base * CFrame.new(0, 2.6, 0), rgb(170, 115, 70), "trim")
	Kit.part(m, "Back", Vector3.new(6, 1.6, 0.4), base * CFrame.new(0, 3.8, 0.8), rgb(170, 115, 70), "trim", { decor = true })
	Kit.part(m, "Legs", Vector3.new(5, 1.4, 1.4), base * CFrame.new(0, 1.7, 0), rgb(60, 65, 75), "trim", { decor = true })
end

function Kit.bin(parent: Instance, x: number, z: number)
	local m = prop(parent, "TrashBin")
	Kit.part(m, "Bin", Vector3.new(2, 3, 2), CFrame.new(x, 2.5, z), rgb(60, 140, 80), "trim")
	Kit.part(m, "Lid", Vector3.new(2.4, 0.4, 2.4), CFrame.new(x, 4.2, z), rgb(45, 110, 60), "trim", { decor = true })
end

function Kit.hydrant(parent: Instance, x: number, z: number)
	local m = prop(parent, "Hydrant")
	Kit.part(m, "Body", Vector3.new(1.4, 2.4, 1.4), CFrame.new(x, 2.2, z), rgb(220, 40, 40), "trim")
	Kit.part(m, "Cap", Vector3.new(1.8, 0.5, 1.8), CFrame.new(x, 3.6, z), rgb(240, 200, 60), "trim", { decor = true })
end

function Kit.busStop(parent: Instance, x: number, z: number, yaw: number)
	local m = prop(parent, "BusStop")
	local base = CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	Kit.part(m, "Roof", Vector3.new(10, 0.6, 4), base * CFrame.new(0, 9, 0), rgb(240, 120, 40), "roof")
	Kit.part(m, "Back", Vector3.new(10, 6.5, 0.3), base * CFrame.new(0, 5, 1.7), rgb(180, 220, 245), "glass", { transparency = 0.3, breakKind = "Glass" })
	for k = -1, 1, 2 do
		Kit.part(m, "Post", Vector3.new(0.6, 8, 0.6), base * CFrame.new(k * 4.6, 5, 1.6), rgb(60, 65, 75), "trim", { decor = true })
	end
	Kit.part(m, "Seat", Vector3.new(7, 0.5, 1.4), base * CFrame.new(0, 2.8, 1), rgb(60, 65, 75), "trim")
	local sp = Kit.part(m, "Sign", Vector3.new(3, 1.6, 0.3), base * CFrame.new(-4.6, 10.6, 1.6), rgb(30, 90, 170), "trim", { decor = true })
	Kit.sign(sp, Enum.NormalId.Front, "ÔNIBUS", Color3.new(1, 1, 1))
end

function Kit.newsstand(parent: Instance, x: number, z: number, yaw: number, roof: Color3)
	local m = prop(parent, "Newsstand")
	local base = CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	Kit.part(m, "Body", Vector3.new(7, 5, 3.4), base * CFrame.new(0, 3.5, 0), rgb(240, 240, 235), "wall")
	Kit.part(m, "Front", Vector3.new(6, 2.6, 0.3), base * CFrame.new(0, 4.4, -1.8), rgb(250, 220, 120), "plain", { decor = true })
	Kit.part(m, "Roof", Vector3.new(8.4, 0.8, 4.6), base * CFrame.new(0, 6.4, -0.3), roof, "roof")
	local sp = Kit.part(m, "Sign", Vector3.new(6, 1.4, 0.3), base * CFrame.new(0, 7.5, -2.0), roof, "trim", { decor = true })
	Kit.sign(sp, Enum.NormalId.Front, "BANCA", Color3.new(1, 1, 1))
end

function Kit.streetSign(parent: Instance, x: number, z: number, text: string)
	local m = prop(parent, "StreetSign")
	-- plate above bus height (it overhangs the corner of the road)
	Kit.part(m, "Post", Vector3.new(0.5, 11, 0.5), CFrame.new(x, 6.5, z), rgb(70, 75, 85), "trim", { decor = true })
	local sp = Kit.part(m, "Plate", Vector3.new(7, 1.4, 0.3), CFrame.new(x, 11.8, z), rgb(30, 110, 70), "trim", { decor = true })
	Kit.sign(sp, Enum.NormalId.Front, text, Color3.new(1, 1, 1))
	Kit.sign(sp, Enum.NormalId.Back, text, Color3.new(1, 1, 1))
end

-- Traffic light at an intersection corner: pole, arm over the road, NS and EW lamps.
function Kit.trafficLight(parent: Instance, x: number, z: number, armDir: Vector3)
	local m = prop(parent, "TrafficLight")
	CollectionService:AddTag(m, "TrafficLight")
	Kit.part(m, "Pole", Vector3.new(0.8, 16, 0.8), CFrame.new(x, 1 + 8, z), rgb(50, 55, 65), "trim")
	local ax, az = x + armDir.X * 5, z + armDir.Z * 5
	Kit.part(m, "Arm", Vector3.new(math.max(0.6, math.abs(armDir.X) * 10), 0.6, math.max(0.6, math.abs(armDir.Z) * 10)), CFrame.new(x + armDir.X * 5, 16.4, z + armDir.Z * 5), rgb(50, 55, 65), "trim", { decor = true })
	Kit.part(m, "HeadNS", Vector3.new(1.6, 3.6, 1.6), CFrame.new(ax + armDir.X * 4, 15, az + armDir.Z * 4), rgb(35, 38, 45), "trim", { decor = true })
	Kit.part(m, "LampNS", Vector3.new(1.7, 1.2, 1.7), CFrame.new(ax + armDir.X * 4, 15, az + armDir.Z * 4), rgb(60, 220, 90), "plain", { decor = true, material = Enum.Material.Neon })
	Kit.part(m, "HeadEW", Vector3.new(1.6, 3.6, 1.6), CFrame.new(x, 11, z), rgb(35, 38, 45), "trim", { decor = true })
	Kit.part(m, "LampEW", Vector3.new(1.7, 1.2, 1.7), CFrame.new(x, 11, z), rgb(230, 50, 50), "plain", { decor = true, material = Enum.Material.Neon })
end

function Kit.container(parent: Instance, x: number, y: number, z: number, alongX: boolean, color: Color3)
	local size = if alongX then Vector3.new(20, 8.6, 8) else Vector3.new(8, 8.6, 20)
	Kit.part(parent, "Container", size, CFrame.new(x, y + 4.3, z), color, "trim", { breakKind = "Panel" })
end

-- Port crane (landmark)
function Kit.crane(parent: Instance, x: number, z: number, color: Color3)
	local m = Kit.model(parent, "Crane")
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			Kit.part(m, "Leg", Vector3.new(2.4, 40, 2.4), CFrame.new(x + sx * 9, 1 + 20, z + sz * 9), color, "trim")
		end
	end
	Kit.part(m, "Platform", Vector3.new(22, 3, 22), CFrame.new(x, 42.5, z), color, "trim")
	Kit.part(m, "Tower", Vector3.new(6, 26, 6), CFrame.new(x, 57, z), color, "trim")
	Kit.part(m, "Boom", Vector3.new(80, 3, 4), CFrame.new(x + 34, 70, z), color, "trim")
	Kit.part(m, "CounterJib", Vector3.new(24, 3, 4), CFrame.new(x - 16, 70, z), color, "trim")
	Kit.part(m, "Counterweight", Vector3.new(7, 7, 6), CFrame.new(x - 24, 66, z), rgb(90, 95, 105), "trim")
	Kit.part(m, "Cab", Vector3.new(7, 6, 7), CFrame.new(x + 5, 64, z), rgb(240, 240, 235), "wall")
	Kit.part(m, "Cable", Vector3.new(0.4, 30, 0.4), CFrame.new(x + 60, 53.5, z), rgb(40, 40, 45), "plain", { decor = true })
	Kit.part(m, "Hook", Vector3.new(3, 2, 3), CFrame.new(x + 60, 38, z), rgb(250, 200, 40), "trim", { decor = true })
	Kit.part(m, "Stripe", Vector3.new(6.4, 2, 6.4), CFrame.new(x, 68, z), rgb(245, 245, 245), "trim", { decor = true })
	return m
end

return Kit

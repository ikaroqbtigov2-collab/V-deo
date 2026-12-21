--!strict
-- Builds Workspace.Lobby: a waiting terrace OFF the map (south of the city, raised, with a view of the
-- skyline), and the base daylight. Built around the origin, then moved to LOBBY_ORIGIN. Idempotent:
-- deletes and rebuilds its own model only. The city and MatchSpawns come from ServerStorage.DevTools.CityBuilder.
-- Run in edit mode (run_luau target "edit").

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local C = {
	paving = rgb(150, 146, 138),
	pavingDark = rgb(132, 128, 122),
	curb = rgb(110, 108, 104),
	asphalt = rgb(46, 48, 52),
	lane = rgb(220, 215, 200),
	grass = rgb(96, 118, 80),
	leaf1 = rgb(66, 96, 58),
	leaf2 = rgb(78, 108, 64),
	trunk = rgb(72, 56, 44),
	water = rgb(52, 74, 82),
	stone = rgb(176, 172, 164),
	frame = rgb(38, 40, 44),
	screen = rgb(16, 18, 22),
	blue = rgb(70, 120, 180),
	blueLight = rgb(150, 180, 214),
	red = rgb(170, 40, 45),
	redLight = rgb(214, 140, 136),
	mint = rgb(120, 124, 122), -- spawn pads
	lilac = rgb(70, 72, 76), -- shop body (charcoal)
	pink = rgb(60, 44, 40), -- awning (dark brown)
	yellow = rgb(196, 176, 124), -- bronze
	white = rgb(214, 210, 200),
	wood = rgb(92, 68, 50),
	metal = rgb(60, 62, 66),
	gold = rgb(176, 148, 92),
}

-- Surface roles (no MaterialVariants in this place, so SurfaceType patterns stand in):
local PATTERN = {
	fill = Enum.SurfaceType.Smooth,
	floor = Enum.SurfaceType.Studs,
	structure = Enum.SurfaceType.Inlet,
	smooth = Enum.SurfaceType.Smooth,
}

local FACES = { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }

type PartOpts = {
	pattern: Enum.SurfaceType?,
	top: Enum.SurfaceType?,
	collide: boolean?,
	decor: boolean?, -- small decoration: no touch/query, no shadow
	transparency: number?,
	material: Enum.Material?,
	shape: Enum.PartType?,
}

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, opts: PartOpts?): Part
	local o: PartOpts = opts or {}
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = o.material or Enum.Material.Plastic
	if o.shape then
		p.Shape = o.shape
	end
	local tiny = size.X < 0.5 and size.Y < 0.5 and size.Z < 0.5
	local pattern = if tiny then PATTERN.smooth else (o.pattern or PATTERN.fill)
	for _, face in FACES do
		(p :: any)[face] = pattern
	end
	if o.top and not tiny then
		p.TopSurface = o.top
	end
	p.CanCollide = if o.collide == nil then true else o.collide
	if o.decor then
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
	end
	p.Transparency = o.transparency or 0
	p.Parent = parent
	return p
end

local function model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function at(x: number, y: number, z: number, yaw: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0)
end

local function textLabel(parent: Instance, name: string, text: string, pos: UDim2, size: UDim2, color: Color3, maxSize: number, bold: boolean): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.Text = text
	l.TextColor3 = color
	l.TextScaled = true
	l.Font = if bold then Enum.Font.GothamBold else Enum.Font.GothamMedium
	l.TextStrokeTransparency = 1
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = maxSize
	c.Parent = l
	l.Parent = parent
	return l
end

local function surfaceGui(parentPart: BasePart, name: string, face: Enum.NormalId, ppu: number): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Name = name
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = ppu
	g.LightInfluence = 0
	g.Brightness = 1
	g.Parent = parentPart
	return g
end

-- Square, chunky tree (one recipe for the whole plaza).
local function tree(parent: Instance, x: number, z: number, leaf: Color3, scale: number)
	local m = model(parent, "Tree")
	local h = 7 * scale
	part(m, "Trunk", Vector3.new(1.6, h, 1.6) * Vector3.new(scale, 1, scale), at(x, 1 + h / 2, z), C.trunk, { pattern = PATTERN.structure, decor = true })
	part(m, "Canopy1", Vector3.new(8, 4, 8) * scale, at(x, 1 + h + 1.5 * scale, z), leaf, { decor = true })
	part(m, "Canopy2", Vector3.new(6, 3, 6) * scale, at(x, 1 + h + 4.8 * scale, z, 15), leaf, { decor = true })
	part(m, "Canopy3", Vector3.new(3.6, 2, 3.6) * scale, at(x, 1 + h + 7.1 * scale, z, 30), leaf, { decor = true })
end

local function planter(parent: Instance, x: number, z: number, leaf: Color3)
	local m = model(parent, "Planter")
	part(m, "Box", Vector3.new(12, 1.6, 12), at(x, 1.8, z), C.stone, { pattern = PATTERN.structure })
	part(m, "Soil", Vector3.new(10.6, 0.4, 10.6), at(x, 2.62, z), C.grass, { decor = true, top = PATTERN.floor })
	tree(m, x, z + 0.01, leaf, 1)
end

local function bench(parent: Instance, x: number, z: number, yaw: number)
	local m = model(parent, "Bench")
	local base = at(x, 0, z, yaw)
	part(m, "Seat", Vector3.new(6, 0.4, 1.8), base * CFrame.new(0, 2.6, 0), C.wood, { pattern = PATTERN.structure })
	part(m, "Back", Vector3.new(6, 1.6, 0.4), base * CFrame.new(0, 3.8, 0.75), C.wood, { pattern = PATTERN.structure, decor = true })
	for _, dx in { -2.4, 2.4 } do
		part(m, "Leg", Vector3.new(0.5, 1.4, 1.6), base * CFrame.new(dx, 1.7, 0), C.metal, { pattern = PATTERN.structure, decor = true })
	end
end

local function lamp(parent: Instance, x: number, z: number)
	local m = model(parent, "StreetLamp")
	part(m, "Base", Vector3.new(1.4, 0.8, 1.4), at(x, 1.4, z), C.frame, { pattern = PATTERN.structure, decor = true })
	part(m, "Pole", Vector3.new(0.6, 11, 0.6), at(x, 7.3, z), C.frame, { pattern = PATTERN.structure, decor = true })
	local head = part(m, "Head", Vector3.new(1.8, 1, 1.8), at(x, 13.3, z), C.white, { decor = true })
	part(m, "Glow", Vector3.new(1.4, 0.2, 1.4), at(x, 12.7, z), C.yellow, { decor = true, material = Enum.Material.Neon })
	local light = Instance.new("PointLight")
	light.Name = "NightLight"
	light.Range = 22
	light.Brightness = 1.2
	light.Color = rgb(255, 225, 170)
	light.Enabled = false -- night mode (Slice 2) switches these on
	light.Parent = head
end

local function kiosk(parent: Instance, x: number, z: number, yaw: number, roof: Color3, sign: string)
	local m = model(parent, "Kiosk")
	local base = at(x, 0, z, yaw)
	part(m, "Body", Vector3.new(8, 5, 6), base * CFrame.new(0, 3.5, 0), C.white, { pattern = PATTERN.fill })
	part(m, "Counter", Vector3.new(8.4, 0.6, 1.4), base * CFrame.new(0, 3.3, -3.4), C.wood, { pattern = PATTERN.structure })
	part(m, "Window", Vector3.new(6.4, 2.2, 0.2), base * CFrame.new(0, 4.9, -3.05), C.screen, { decor = true })
	part(m, "Roof", Vector3.new(10, 0.8, 8), base * CFrame.new(0, 6.4, -0.4), roof, { top = PATTERN.floor })
	part(m, "RoofLip", Vector3.new(10.4, 0.5, 0.6), base * CFrame.new(0, 5.85, -4.25), roof, { pattern = PATTERN.structure, decor = true })
	local board = part(m, "SignBoard", Vector3.new(7, 1.6, 0.3), base * CFrame.new(0, 7.7, -1), roof, { decor = true })
	local g = surfaceGui(board, "Sign", Enum.NormalId.Front, 40)
	textLabel(g, "Text", sign, UDim2.fromScale(0.05, 0.05), UDim2.fromScale(0.9, 0.9), C.white, 60, true)
end

-- R6 training dummy (anchored root, welded limbs) -------------------------------------------
local function dummy(parent: Instance, name: string, x: number, z: number, yaw: number)
	local m = model(parent, name)
	local base = at(x, 1.3, z, yaw) -- standing on the training mat stand
	local skin = rgb(186, 160, 120)
	local root = part(m, "HumanoidRootPart", Vector3.new(2, 2, 1), base * CFrame.new(0, 4, 0), skin, { pattern = PATTERN.smooth, transparency = 1, collide = false })
	local torso = part(m, "Torso", Vector3.new(2, 2, 1), base * CFrame.new(0, 4, 0), rgb(150, 128, 96), { pattern = PATTERN.smooth })
	local head = part(m, "Head", Vector3.new(2, 1, 1), base * CFrame.new(0, 5.5, 0), skin, { pattern = PATTERN.smooth })
	local la = part(m, "Left Arm", Vector3.new(1, 2, 1), base * CFrame.new(-1.5, 4, 0), skin, { pattern = PATTERN.smooth })
	local ra = part(m, "Right Arm", Vector3.new(1, 2, 1), base * CFrame.new(1.5, 4, 0), skin, { pattern = PATTERN.smooth })
	local ll = part(m, "Left Leg", Vector3.new(1, 2, 1), base * CFrame.new(-0.5, 2, 0), rgb(60, 70, 90), { pattern = PATTERN.smooth })
	local rl = part(m, "Right Leg", Vector3.new(1, 2, 1), base * CFrame.new(0.5, 2, 0), rgb(60, 70, 90), { pattern = PATTERN.smooth })
	for _, limb in { torso, head, la, ra, ll, rl } do
		limb.Anchored = false
	end
	local function joint(name: string, p0: BasePart, p1: BasePart)
		local j = Instance.new("Motor6D")
		j.Name = name
		j.Part0 = p0
		j.Part1 = p1
		j.C0 = p0.CFrame:ToObjectSpace(p1.CFrame)
		j.C1 = CFrame.identity
		j.Parent = p0
	end
	joint("RootJoint", root, torso)
	joint("Neck", torso, head)
	joint("Left Shoulder", torso, la)
	joint("Right Shoulder", torso, ra)
	joint("Left Hip", torso, ll)
	joint("Right Hip", torso, rl)
	-- target face
	part(m, "Target", Vector3.new(1.2, 1.2, 0.1), base * CFrame.new(0, 4.2, -0.55), C.red, { pattern = PATTERN.smooth, decor = true }).Anchored = false
	local face = m:FindFirstChild("Target") :: BasePart
	local w = Instance.new("WeldConstraint")
	w.Part0 = torso
	w.Part1 = face
	w.Parent = face
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R6
	humanoid.MaxHealth = 1000
	humanoid.Health = 1000
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = m
	m.PrimaryPart = root
	local bb = Instance.new("BillboardGui")
	bb.Name = "HealthTag"
	bb.Size = UDim2.new(5, 0, 1.4, 0) -- studs: shrinks with distance, no overlap
	bb.StudsOffset = Vector3.new(0, 3.2, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 80
	bb.Adornee = head
	bb.Parent = head
	textLabel(bb, "Title", "Boneco de Treino", UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.5), C.white, 22, true)
	textLabel(bb, "HP", "1000 / 1000", UDim2.fromScale(0, 0.5), UDim2.fromScale(1, 0.5), C.yellow, 20, false)
	-- stand
	part(m, "Stand", Vector3.new(3, 1, 3), base * CFrame.new(0, 0.5, 0), C.metal, { pattern = PATTERN.structure })
	return m
end

-- Build ----------------------------------------------------------------------------------------

for _, name in { "Lobby" } do
	local old = Workspace:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end
local defaultSpawn = Workspace:FindFirstChild("SpawnLocation")
if defaultSpawn then
	defaultSpawn:Destroy() -- players are spawned by MatchService (CharacterAutoLoads = false)
end

local LOBBY_ORIGIN = CFrame.new(0, 60, 2000) -- beyond the city's south ridge; unreachable from the map

local lobby = model(Workspace, "Lobby")
local plaza = folder(lobby, "Plaza")

-- Ground: curb (same footprint as a city sidewalk block) and plaza paving with a checker pattern.
-- The streets around the plaza are drawn by the city builder (ServerStorage.DevTools.CityBuilder).
part(plaza, "Curb", Vector3.new(222, 1, 222), at(0, 0.5, 0), C.curb, { pattern = PATTERN.structure })
-- the terrace stands on a stone mesa, closed by a parapet with a glass rail
part(plaza, "Mesa", Vector3.new(232, 60, 232), at(0, -30, 0), rgb(96, 94, 90), { pattern = Enum.SurfaceType.Universal })
part(plaza, "MesaCap", Vector3.new(236, 1.6, 236), at(0, -0.4, 0), rgb(120, 118, 112), { pattern = PATTERN.structure })
for _, s in { { 0, -112, 224, 2 }, { 0, 112, 224, 2 }, { -112, 0, 2, 224 }, { 112, 0, 2, 224 } } do
	part(plaza, "Parapet", Vector3.new(s[3], 3.2, s[4]), at(s[1], 2.6, s[2]), C.stone, { pattern = PATTERN.structure })
	part(plaza, "GlassRail", Vector3.new(s[3], 4, s[4] * 0.2), at(s[1], 6.2, s[2]), rgb(120, 140, 150), { pattern = PATTERN.smooth, transparency = 0.6, material = Enum.Material.SmoothPlastic })
	part(plaza, "RailCap", Vector3.new(s[3], 0.4, if s[4] > 2 then s[4] else 0.8), at(s[1], 8.4, s[2]), C.metal, { pattern = PATTERN.smooth, material = Enum.Material.SmoothPlastic })
end
part(plaza, "Paving", Vector3.new(220, 1, 220), at(0, 0.52, 0), C.paving, { top = PATTERN.floor })
for ix = -4, 4 do
	for iz = -4, 4 do
		if (ix + iz) % 2 == 0 and math.max(math.abs(ix), math.abs(iz)) >= 1 then
			part(plaza, "Tile", Vector3.new(22, 0.1, 22), at(ix * 22, 1.07, iz * 22), C.pavingDark, { decor = true, top = PATTERN.floor, collide = false })
		end
	end
end

-- Central fountain
local fountain = model(lobby, "Fountain")
part(fountain, "Rim", Vector3.new(26, 2.4, 26), at(0, 2.2, 0), C.stone, { pattern = PATTERN.structure })
part(fountain, "Water", Vector3.new(23, 0.4, 23), at(0, 3.0, 0), C.water, { decor = true, transparency = 0.15, collide = false })
part(fountain, "Basin", Vector3.new(23, 1.6, 23), at(0, 2.0, 0), rgb(40, 56, 62), { decor = true })
part(fountain, "Column", Vector3.new(4, 7, 4), at(0, 6.4, 0, 45), C.stone, { pattern = PATTERN.structure })
part(fountain, "Bowl", Vector3.new(9, 1.2, 9), at(0, 10.2, 0, 45), C.stone, { pattern = PATTERN.structure })
part(fountain, "BowlWater", Vector3.new(7.6, 0.3, 7.6), at(0, 10.9, 0, 45), C.water, { decor = true, transparency = 0.15, collide = false })
part(fountain, "Finial", Vector3.new(1.4, 2.4, 1.4), at(0, 12, 0, 45), C.gold, { decor = true })

-- Spawns around the fountain
local spawns = folder(lobby, "Spawns")
for i = 0, 5 do
	local a = math.rad(i * 60 + 30)
	local x, z = math.sin(a) * 26, math.cos(a) * 26
	part(spawns, `Spawn{i + 1}`, Vector3.new(6, 0.2, 6), CFrame.new(x, 1.13, z) * CFrame.Angles(0, a + math.pi, 0), C.mint, { decor = true, collide = false, top = PATTERN.floor })
end

-- Telão (big screen) on the north side, facing the plaza (+Z)
local board = model(lobby, "Board")
local boardZ = -86
for _, x in { -33, 33 } do
	part(board, "Pillar", Vector3.new(4, 40, 4), at(x, 21, boardZ), C.frame, { pattern = PATTERN.structure })
end
part(board, "Frame", Vector3.new(66, 34, 3), at(0, 24, boardZ), C.frame, { pattern = PATTERN.structure })
local screen = part(board, "Screen", Vector3.new(62, 30, 0.4), at(0, 24, boardZ + 1.6), C.screen, { pattern = PATTERN.smooth })
part(board, "TopBand", Vector3.new(68, 2, 4), at(0, 42, boardZ), C.frame, { pattern = PATTERN.structure, decor = true })
part(board, "BottomBand", Vector3.new(68, 2, 4), at(0, 6, boardZ), C.frame, { pattern = PATTERN.structure, decor = true })
part(board, "Base", Vector3.new(74, 2, 10), at(0, 2, boardZ), C.stone, { pattern = PATTERN.structure })
do
	local g = surfaceGui(screen, "BoardGui", Enum.NormalId.Back, 20)
	local bg = Instance.new("Frame")
	bg.Name = "Background"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = rgb(16, 18, 22)
	bg.BorderSizePixel = 0
	bg.Parent = g
	local stripeTop = Instance.new("Frame")
	stripeTop.Size = UDim2.fromScale(1, 0.03)
	stripeTop.BackgroundColor3 = C.yellow
	stripeTop.BorderSizePixel = 0
	stripeTop.Parent = bg
	textLabel(bg, "Title", "HERÓIS vs VARIANTES", UDim2.fromScale(0.04, 0.06), UDim2.fromScale(0.92, 0.16), C.white, 140, true)
	textLabel(bg, "Phase", "INTERVALO", UDim2.fromScale(0.04, 0.25), UDim2.fromScale(0.5, 0.14), C.yellow, 100, false)
	local timer = textLabel(bg, "Timer", "--:--", UDim2.fromScale(0.56, 0.22), UDim2.fromScale(0.4, 0.22), C.white, 180, true)
	timer.TextXAlignment = Enum.TextXAlignment.Right
	textLabel(bg, "Status", "Aguardando jogadores", UDim2.fromScale(0.04, 0.42), UDim2.fromScale(0.92, 0.1), rgb(170, 172, 176), 70, false).TextXAlignment = Enum.TextXAlignment.Left
	local newsBar = Instance.new("Frame")
	newsBar.Name = "NewsBar"
	newsBar.Position = UDim2.fromScale(0, 0.7)
	newsBar.Size = UDim2.fromScale(1, 0.22)
	newsBar.BackgroundColor3 = rgb(30, 32, 36)
	newsBar.BorderSizePixel = 0
	newsBar.Parent = bg
	textLabel(newsBar, "NewsTag", "AO VIVO", UDim2.fromScale(0.02, 0.1), UDim2.fromScale(0.18, 0.8), C.redLight, 70, true)
	textLabel(newsBar, "News", "Aguardando a próxima partida.", UDim2.fromScale(0.22, 0.1), UDim2.fromScale(0.76, 0.8), C.white, 70, true).TextXAlignment = Enum.TextXAlignment.Left
end

-- Podiums: blue (heroes) on the left, red (variants) on the right, centre ones tallest
local podiums = folder(lobby, "Podiums")
local heights = { 4, 3.2, 2.6, 2, 1.6 }
for i = 1, 5 do
	for _, side in { { "Hero", -1, C.blue, C.blueLight }, { "Variant", 1, C.red, C.redLight } } do
		local team, sign, color, light = side[1] :: string, side[2] :: number, side[3] :: Color3, side[4] :: Color3
		local m = model(podiums, `{team}{i}`)
		local x = sign * (6 + (i - 1) * 7.5)
		local h = heights[i]
		local z = boardZ + 22
		part(m, "Block", Vector3.new(6, h, 6), at(x, 1 + h / 2, z), color, { pattern = PATTERN.structure })
		local top = part(m, "Top", Vector3.new(6.4, 0.6, 6.4), at(x, 1 + h + 0.3, z), light, { top = PATTERN.floor })
		local numberPlate = part(m, "Number", Vector3.new(2.4, 1.4, 0.2), at(x, 1 + h / 2, z + 3.1), C.white, { decor = true })
		local ng = surfaceGui(numberPlate, "NumberGui", Enum.NormalId.Back, 40)
		textLabel(ng, "Text", tostring(i), UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), color, 60, true)
		local bb = Instance.new("BillboardGui")
		bb.Name = "NameTag"
		bb.Size = UDim2.new(7, 0, 1.3, 0)
		bb.StudsOffset = Vector3.new(0, 7.5, 0)
		bb.MaxDistance = 150
		bb.Adornee = top
		bb.Parent = top
		local l = textLabel(bb, "Label", "", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), light, 26, true)
		l.TextStrokeTransparency = 0
	end
end
-- team signs above the podium rows
for _, side in { { "HERÓIS", -1, C.blue }, { "VARIANTES", 1, C.red } } do
	local sign = part(lobby, "TeamSign", Vector3.new(22, 4, 0.6), at((side[2] :: number) * 21, 12, boardZ + 12), side[3] :: Color3, { decor = true, pattern = PATTERN.structure })
	local g = surfaceGui(sign, "SignGui", Enum.NormalId.Back, 20)
	textLabel(g, "Text", side[1] :: string, UDim2.fromScale(0.03, 0.05), UDim2.fromScale(0.94, 0.9), C.white, 80, true)
	part(lobby, "SignPost", Vector3.new(0.8, 10, 0.8), at((side[2] :: number) * 21, 5.5, boardZ + 12.4), C.frame, { decor = true, pattern = PATTERN.structure })
end

-- Scoreboard (placar) on the east side, facing west
local score = model(lobby, "Scoreboard")
local sx = 90
part(score, "Back", Vector3.new(36, 24, 2), at(sx, 15, -10, 90), C.frame, { pattern = PATTERN.structure })
local panel = part(score, "Panel", Vector3.new(33, 21, 0.4), at(sx - 1.2, 15, -10, 90), C.screen, { pattern = PATTERN.smooth })
for _, dz in { -14, 14 } do
	part(score, "Leg", Vector3.new(2, 5, 2), at(sx, 2.5, -10 + dz, 90), C.frame, { pattern = PATTERN.structure })
end
part(score, "Crest", Vector3.new(38, 2, 2.4), at(sx, 28, -10, 90), C.frame, { pattern = PATTERN.structure, decor = true })
do
	local g = surfaceGui(panel, "ScoreGui", Enum.NormalId.Front, 20)
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = rgb(20, 22, 26)
	bg.BorderSizePixel = 0
	bg.Parent = g
	textLabel(bg, "Title", "PLACAR", UDim2.fromScale(0.05, 0.04), UDim2.fromScale(0.9, 0.16), C.white, 90, true)
	local lines = textLabel(bg, "Lines", "", UDim2.fromScale(0.06, 0.24), UDim2.fromScale(0.88, 0.72), C.white, 36, false)
	lines.TextXAlignment = Enum.TextXAlignment.Left
	lines.TextYAlignment = Enum.TextYAlignment.Top
	lines.TextScaled = false
	lines.TextSize = 30
	lines.TextWrapped = true
end

-- Training area (south-west): fenced, with dummies
local training = model(lobby, "Training")
local tx, tz = -62, 58
part(training, "Mat", Vector3.new(44, 0.3, 30), at(tx, 1.17, tz), rgb(70, 74, 78), { top = PATTERN.floor })
for _, dx in { -22, 22 } do
	for k = -3, 3 do
		part(training, "FencePost", Vector3.new(0.8, 3.6, 0.8), at(tx + dx, 2.8, tz + k * 4.6), C.metal, { pattern = PATTERN.structure, decor = true })
	end
	part(training, "FenceRail", Vector3.new(0.4, 0.5, 30), at(tx + dx, 3.9, tz), C.metal, { pattern = PATTERN.structure, decor = true })
end
for k = -4, 4 do
	if k ~= 0 then
		part(training, "FencePost", Vector3.new(0.8, 3.6, 0.8), at(tx + k * 5, 2.8, tz + 15), C.metal, { pattern = PATTERN.structure, decor = true })
	end
end
part(training, "FenceRailBack", Vector3.new(44, 0.5, 0.4), at(tx, 3.9, tz + 15), C.metal, { pattern = PATTERN.structure, decor = true })
local dummies = folder(training, "Dummies")
for i, dx in { -12, 0, 12 } do
	dummy(dummies, `Dummy{i}`, tx + dx, tz + 4, 180)
end
do
	local sign = part(training, "Sign", Vector3.new(14, 3, 0.5), at(tx, 8.5, tz - 15.5), C.frame, { decor = true, pattern = PATTERN.structure })
	local g = surfaceGui(sign, "SignGui", Enum.NormalId.Front, 30)
	textLabel(g, "Text", "ÁREA DE TREINO", UDim2.fromScale(0.03, 0.08), UDim2.fromScale(0.94, 0.84), C.white, 80, false)
	for _, dx in { -6, 6 } do
		part(training, "SignPost", Vector3.new(0.7, 7, 0.7), at(tx + dx, 4.5, tz - 15.5), C.frame, { decor = true, pattern = PATTERN.structure })
	end
end

-- Shop entrance (south-east): storefront facing the plaza centre
local shop = model(lobby, "ShopEntrance")
local shx, shz = 64, 74
local shopBase = at(shx, 0, shz, 0) -- front faces -Z (towards the plaza)
part(shop, "Body", Vector3.new(36, 18, 14), shopBase * CFrame.new(0, 10, 4), C.lilac, { pattern = PATTERN.fill })
part(shop, "Roof", Vector3.new(38, 1.2, 16), shopBase * CFrame.new(0, 19.6, 4), rgb(52, 54, 58), { top = PATTERN.floor })
part(shop, "RoofStep", Vector3.new(30, 1.2, 12), shopBase * CFrame.new(0, 20.8, 5), rgb(46, 48, 52), { top = PATTERN.floor })
part(shop, "Trim", Vector3.new(36.4, 0.8, 0.6), shopBase * CFrame.new(0, 12.6, -3.2), C.white, { pattern = PATTERN.structure, decor = true })
part(shop, "DoorFrame", Vector3.new(9, 9.2, 0.6), shopBase * CFrame.new(0, 5.6, -3.3), C.white, { pattern = PATTERN.structure })
part(shop, "Door", Vector3.new(7, 8, 0.3), shopBase * CFrame.new(0, 5.0, -3.5), rgb(40, 44, 50), { pattern = PATTERN.smooth, decor = true })
for _, dx in { -11.5, 11.5 } do
	part(shop, "WindowFrame", Vector3.new(9, 7, 0.6), shopBase * CFrame.new(dx, 6.5, -3.3), C.white, { pattern = PATTERN.structure })
	part(shop, "Window", Vector3.new(7.8, 5.8, 0.3), shopBase * CFrame.new(dx, 6.5, -3.5), rgb(60, 72, 82), { pattern = PATTERN.smooth, decor = true, transparency = 0.2 })
	part(shop, "Sill", Vector3.new(9.6, 0.5, 1.4), shopBase * CFrame.new(dx, 2.9, -3.7), C.white, { pattern = PATTERN.structure, decor = true })
end
-- striped awning
for k = -8, 8 do
	local color = C.pink
	part(shop, "Awning", Vector3.new(2.1, 0.5, 5), shopBase * CFrame.new(k * 2.1, 11.2, -5.4) * CFrame.Angles(math.rad(-15), 0, 0), color, { decor = true })
end
do
	local sign = part(shop, "SignBoard", Vector3.new(20, 4.4, 0.6), shopBase * CFrame.new(0, 15.6, -3.4), C.frame, { pattern = PATTERN.structure })
	local g = surfaceGui(sign, "SignGui", Enum.NormalId.Front, 30)
	textLabel(g, "Text", "LOJA", UDim2.fromScale(0.04, 0.08), UDim2.fromScale(0.92, 0.84), C.yellow, 110, true)
end
part(shop, "Step", Vector3.new(12, 0.6, 3), shopBase * CFrame.new(0, 1.3, -4.6), C.stone, { pattern = PATTERN.structure })

-- Plaza dressing: planters, benches, lamps, kiosks
for _, p in { { -45, -40 }, { 45, -40 }, { -45, 25 }, { 45, 25 }, { -90, -60 }, { 90, 50 }, { 0, 95 }, { -95, 10 } } do
	planter(lobby, p[1], p[2], if (p[1] + p[2]) % 3 == 0 then C.leaf2 else C.leaf1)
end
for _, b in { { -30, 22 }, { 30, 22 }, { -30, -24 }, { 30, -24 }, { -40, 0 }, { 40, 0 } } do
	-- face the fountain: local -Z points at the origin
	bench(lobby, b[1], b[2], math.deg(math.atan2(b[1], b[2])))
end
for _, l in { { -100, -100 }, { 100, -100 }, { -100, 100 }, { 100, 100 }, { -100, 0 }, { 100, 20 }, { 0, -100 }, { 30, 100 }, { -60, -60 }, { 60, -60 }, { -20, 70 }, { 25, 60 } } do
	lamp(lobby, l[1], l[2])
end
kiosk(lobby, -78, -30, -90, C.frame, "CAFÉ")
kiosk(lobby, 80, 34, 90, C.frame, "JORNAIS")
kiosk(lobby, -20, 96, 0, C.frame, "INFORMAÇÕES")

-- Match spawns now come from the city: ServerStorage.DevTools.CityBuilder.buildMatchSpawns().

-- Move the finished terrace off the map
lobby:PivotTo(LOBBY_ORIGIN)

-- Base daylight (LightingService applies the per-match day / sunset / night draw)
pcall(function()
	(Lighting :: any).LightingStyle = Enum.LightingStyle.Soft
end)
pcall(function()
	(Lighting :: any).PrioritizeLightingQuality = true
end)
Lighting.GlobalShadows = true
Lighting.ClockTime = 15.2
Lighting.Ambient = rgb(92, 94, 100)
Lighting.OutdoorAmbient = rgb(118, 118, 122)
Lighting.Brightness = 2.4
Lighting.EnvironmentDiffuseScale = 0.4
Lighting.EnvironmentSpecularScale = 0.4
local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
atmosphere.Density = 0.34
atmosphere.Offset = 0.12
atmosphere.Color = rgb(200, 196, 186)
atmosphere.Decay = rgb(120, 118, 112)
atmosphere.Glare = 0.2
atmosphere.Haze = 1.6
atmosphere.Parent = Lighting
local cc = Lighting:FindFirstChild("ColorCorrection") :: ColorCorrectionEffect? or Instance.new("ColorCorrectionEffect")
assert(cc)
cc.Name = "ColorCorrection"
cc.Saturation = -0.12
cc.Contrast = 0.08
cc.Brightness = 0
cc.TintColor = rgb(255, 250, 242)
cc.Parent = Lighting
local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
bloom.Intensity = 0.2
bloom.Size = 18
bloom.Threshold = 1.8
bloom.Parent = Lighting
local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
if dof then
	dof.Enabled = false -- blurs the far city; off for readability
end

local count = 0
for _, d in lobby:GetDescendants() do
	if d:IsA("BasePart") then
		count += 1
	end
end
return { lobbyParts = count, spawns = #spawns:GetChildren(), podiums = #podiums:GetChildren() }

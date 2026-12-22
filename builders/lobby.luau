--!strict
-- Builds Workspace.Lobby: "Estação Central", a closed train-station hall OFF the map where players wait
-- for the next match. Built directly at LOBBY_ORIGIN, in stages so each run_luau stays small:
--   shell     -> deletes the old Lobby; floor, walls, gables, glass roof on steel arches
--   fixtures  -> departures board (telão), team lineup (Podiums), clock, spawns, scoreboard
--   platform  -> platform edge, track pit, rails, open tunnel mouths + tubes, edge barrier, ticket gates
--               (the train is built afterwards by tools/train_build.py)
--   rooms     -> shop front (ShopEntrance), café, training room (Training.Dummies), benches, lamps
--   lighting  -> base daylight (LightingService applies the per-match draw)
-- Run each stage in edit mode: replace the STAGE value below (tools: scratchpad lobby/run.sh).
-- Names that game code binds to: Board.BoardGui(Title/Phase/Timer/Status/News), Scoreboard.ScoreGui
-- (Title/Lines), Podiums.Hero1..5/Variant1..5 (Top, Label), Spawns, ShopEntrance, Training.Dummies.

local STAGE: string = "all"

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local LOBBY_ORIGIN = CFrame.new(0, 60, 2000) -- beyond the city's south ridge; unreachable from the map

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local C = {
	stone = rgb(178, 170, 156), -- limestone walls
	stoneLight = rgb(198, 191, 178), -- trim, sills, cornices
	stoneDark = rgb(146, 138, 126),
	granite = rgb(98, 96, 94), -- plinths, risers
	floor = rgb(186, 182, 172), -- terrazzo
	floorBand = rgb(122, 116, 108),
	floorInlay = rgb(156, 148, 136),
	steel = rgb(50, 60, 58), -- station ironwork, dark green-grey
	steelLight = rgb(74, 86, 84),
	brass = rgb(176, 148, 92),
	wood = rgb(104, 76, 54),
	woodDark = rgb(78, 58, 42),
	glassFrost = rgb(214, 220, 218),
	glassRoof = rgb(176, 196, 202),
	glassDark = rgb(30, 36, 40),
	screen = rgb(14, 16, 18),
	amber = rgb(232, 182, 84),
	white = rgb(226, 222, 212),
	blue = rgb(70, 120, 180),
	blueLight = rgb(150, 180, 214),
	red = rgb(170, 40, 45),
	redLight = rgb(214, 140, 136),
	tactile = rgb(196, 166, 76),
	ballast = rgb(84, 80, 76),
	rail = rgb(120, 118, 114),
	tunnel = rgb(12, 12, 14),
	train = rgb(60, 68, 78),
	trainDark = rgb(40, 44, 50),
	leaf1 = rgb(66, 92, 58),
	leaf2 = rgb(80, 104, 66),
	trunk = rgb(72, 56, 44),
	rubber = rgb(52, 56, 58),
}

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
	decor: boolean?,
	transparency: number?,
	material: Enum.Material?,
	reflect: number?,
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
	p.Reflectance = o.reflect or 0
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

-- Local hall space -> world. Floor top is y = 1; the hall interior spans x -90..90, z -60..60.
local function at(x: number, y: number, z: number, yaw: number?): CFrame
	return LOBBY_ORIGIN * CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0)
end

-- Axis-aligned box from its centre and size (local hall space).
local function box(parent: Instance, name: string, x: number, y: number, z: number, sx: number, sy: number, sz: number, color: Color3, opts: PartOpts?): Part
	return part(parent, name, Vector3.new(sx, sy, sz), at(x, y, z), color, opts)
end

local GLASS: PartOpts = { pattern = PATTERN.smooth, material = Enum.Material.SmoothPlastic, transparency = 0.35, decor = true }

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

local function plate(parentPart: BasePart, face: Enum.NormalId, text: string, color: Color3, maxSize: number)
	local g = surfaceGui(parentPart, "SignGui", face, 40)
	textLabel(g, "Text", text, UDim2.fromScale(0.04, 0.1), UDim2.fromScale(0.92, 0.8), color, maxSize, true)
end

-- The tunnel mouth in both end walls: the train's way in (west) and out (east).
local TUNNEL = { z0 = 36, z1 = 58, top = 14 }

-- Roof arch: polygon nodes over the hall's width (z -62..62), springing at y 36, crown at y 58.
local ARCH_SEGMENTS = 8
local function archNode(k: number): (number, number)
	local t = math.pi * k / ARCH_SEGMENTS
	return -62 * math.cos(t), 36 + 22 * math.sin(t)
end
local function archSegmentCF(x: number, k: number): (CFrame, number)
	local z0, y0 = archNode(k - 1)
	local z1, y1 = archNode(k)
	local a, b = Vector3.new(x, y0, z0), Vector3.new(x, y1, z1)
	return LOBBY_ORIGIN * CFrame.lookAt((a + b) / 2, b), (b - a).Magnitude
end

local PIERS: { number } = {}
for i = 0, 11 do
	table.insert(PIERS, -88 + 16 * i)
end

local function count(root: Instance): number
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

local function lobbyModel(): Model
	local lobby = Workspace:FindFirstChild("Lobby")
	assert(lobby and lobby:IsA("Model"), "run the shell stage first")
	return lobby
end

-- Removes every child with one of these names (so a stage can be re-run).
local function clear(parent: Instance, names: { string })
	for _, child in parent:GetChildren() do
		if table.find(names, child.Name) then
			child:Destroy()
		end
	end
end

local function fresh(parent: Instance, name: string): Model
	local old = parent:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	return model(parent, name)
end

-- Stage: shell ----------------------------------------------------------------------------------
local function buildShell(): number
	local old = Workspace:FindFirstChild("Lobby")
	if old then
		old:Destroy()
	end
	local defaultSpawn = Workspace:FindFirstChild("SpawnLocation")
	if defaultSpawn then
		defaultSpawn:Destroy() -- players are spawned by MatchService (CharacterAutoLoads = false)
	end
	local lobby = model(Workspace, "Lobby")
	local hall = model(lobby, "Hall")

	-- Floor: terrazzo concourse with a dark border band and an inlaid frame around the centre.
	local floor = folder(hall, "Floor")
	box(floor, "Concourse", 0, 0, -12, 180, 2, 96, C.floor, { top = PATTERN.floor })
	box(floor, "BorderN", 0, 1.03, -57.5, 180, 0.06, 5, C.floorBand, { decor = true, collide = false })
	box(floor, "BorderW", -87.5, 1.03, -12, 5, 0.06, 96, C.floorBand, { decor = true, collide = false })
	box(floor, "BorderE", 87.5, 1.03, -12, 5, 0.06, 96, C.floorBand, { decor = true, collide = false })
	for _, s in { { 0, -40, 96, 1.2 }, { 0, 20, 96, 1.2 }, { -48, -10, 1.2, 61.2 }, { 48, -10, 1.2, 61.2 } } do
		box(floor, "Inlay", s[1], 1.03, s[2], s[3], 0.06, s[4], C.floorInlay, { decor = true, collide = false })
	end
	part(floor, "Medallion", Vector3.new(22, 0.08, 22), at(0, 1.04, 6, 45), C.floorBand, { decor = true, collide = false })
	part(floor, "MedallionInner", Vector3.new(15, 0.1, 15), at(0, 1.06, 6, 45), C.floorInlay, { decor = true, collide = false })

	-- Long walls (north z = -62, south z = +62): plinth, sills band, piers between tall windows, upper band,
	-- two-step cornice; pilasters with capitals inside. North keeps three solid bays for the board.
	local walls = folder(hall, "Walls")
	for _, side in { -1, 1 } do
		local zc = side * 62
		local zi = side * 60 -- inner face
		local bottom = if side == 1 then -4 else 1 -- the south wall drops into the track pit
		box(walls, "HallWall", 0, (bottom + 12) / 2, zc, 188, 12 - bottom, 4, C.stone, { pattern = PATTERN.structure })
		box(walls, "HallWall", 0, 33, zc, 188, 6, 4, C.stone, { pattern = PATTERN.structure })
		box(walls, "Cornice", 0, 36.6, zc - side * 1, 188, 1.2, 6, C.stoneLight, { pattern = PATTERN.structure })
		box(walls, "Cornice", 0, 37.6, zc - side * 1.4, 188, 0.8, 6.8, C.stoneDark, { pattern = PATTERN.structure, decor = true })
		if side == -1 then
			box(walls, "Plinth", 0, 2.5, zi - side * 0.5, 180, 3, 1, C.granite, { pattern = PATTERN.structure })
		end
		for _, x in PIERS do
			box(walls, "Pier", x, 21, zc, 4, 18, 4, C.stone, { pattern = PATTERN.structure })
			box(walls, "Pilaster", x, (bottom + 30) / 2, zi - side * 0.7, 3, 30 - bottom, 1.4, C.stoneLight, { pattern = PATTERN.structure })
			box(walls, "Capital", x, 30.6, zi - side * 1, 4.2, 1.2, 2.2, C.stoneDark, { pattern = PATTERN.structure, decor = true })
		end
		for i = 1, #PIERS - 1 do
			local cx = PIERS[i] + 8
			if side == -1 and math.abs(cx) < 24 then
				continue
			end
			box(walls, "Window", cx, 21, zc, 12, 18, 0.4, C.glassFrost, GLASS)
			box(walls, "Mullion", cx, 21, zc - side * 0.3, 0.6, 18, 0.8, C.steel, { decor = true })
			box(walls, "Transom", cx, 25, zc - side * 0.3, 12, 0.6, 0.8, C.steel, { decor = true })
			box(walls, "Sill", cx, 12.3, zi - side * 0.6, 13, 0.8, 2.2, C.stoneLight, { pattern = PATTERN.structure, decor = true })
			box(walls, "Keystone", cx, 29.4, zi - side * 0.3, 2, 2.4, 1, C.stoneLight, { pattern = PATTERN.structure, decor = true })
		end
		if side == -1 then
			box(walls, "BoardWall", 0, 21, zc, 48, 18, 4, C.stone, { pattern = PATTERN.structure })
		end
	end

	-- End walls (east x = +92, west x = -92): cornice, a few pilasters, gable with a lunette, and a
	-- real tunnel mouth over the track (z 36..58, y -4..14) for the train to come and go.
	local T0, T1, TTOP = TUNNEL.z0, TUNNEL.z1, TUNNEL.top
	local function aroundMouth(xc: number, y0: number, y1: number)
		box(walls, "HallWall", xc, (y0 + y1) / 2, (-64 + T0) / 2, 4, y1 - y0, T0 + 64, C.stone, { pattern = PATTERN.structure })
		box(walls, "HallWall", xc, (y0 + y1) / 2, (T1 + 64) / 2, 4, y1 - y0, 64 - T1, C.stone, { pattern = PATTERN.structure })
	end
	for _, side in { -1, 1 } do
		local xc = side * 92
		local xi = side * 90
		if side == 1 then
			aroundMouth(xc, -4, 36)
			box(walls, "HallWall", xc, (TTOP + 36) / 2, (T0 + T1) / 2, 4, 36 - TTOP, T1 - T0, C.stone, { pattern = PATTERN.structure })
		else
			-- west end: a glazed screen above y 12 lets the afternoon sun into the training room;
			-- over the tunnel mouth the glass starts higher, above a stone header.
			aroundMouth(xc, -4, 12)
			box(walls, "HallWall", xc, (TTOP + 16.4) / 2, (T0 + T1) / 2, 4, 16.4 - TTOP, T1 - T0, C.stone, { pattern = PATTERN.structure })
			box(walls, "ScreenSill", xi + 0.4, 12.4, (-62 + T0) / 2, 3.2, 0.8, T0 + 62, C.stoneLight, { pattern = PATTERN.structure })
			box(walls, "ScreenSill", xi + 0.4, 12.4, (T1 + 62) / 2, 3.2, 0.8, 62 - T1, C.stoneLight, { pattern = PATTERN.structure })
			box(walls, "ScreenSill", xi + 0.4, 16.8, (T0 + T1) / 2, 3.2, 0.8, T1 - T0, C.stoneLight, { pattern = PATTERN.structure })
			box(walls, "Screen", xc, 24.4, (-62 + T0) / 2, 0.4, 24, T0 + 62, C.glassFrost, GLASS)
			box(walls, "Screen", xc, 24.4, (T1 + 62) / 2, 0.4, 24, 62 - T1, C.glassFrost, GLASS)
			box(walls, "Screen", xc, 26.8, (T0 + T1) / 2, 0.4, 19.2, T1 - T0, C.glassFrost, GLASS)
			for z = -56, 56, 8 do
				local over = z > T0 and z < T1
				local y0 = if over then 17.2 else 12.4
				box(walls, "ScreenBar", xc + 0.6, (y0 + 36.4) / 2, z, 0.6, 36.4 - y0, 0.6, C.steel, { decor = true })
			end
			box(walls, "ScreenTransom", xc + 0.6, 26, 0, 0.6, 0.6, 124, C.steel, { decor = true })
			for _, z in { -62.5, 62.5 } do
				box(walls, "HallWall", xc, 24.4, z, 4, 24, 3, C.stone, { pattern = PATTERN.structure })
			end
			box(walls, "HallWall", xc, 36.6, 0, 4, 1.2, 128, C.stone, { pattern = PATTERN.structure })
		end
		box(walls, "Cornice", xc - side * 1, 36.6, 0, 6, 1.2, 128, C.stoneLight, { pattern = PATTERN.structure })
		box(walls, "Plinth", xi - side * 0.5, 2.5, -12, 1, 3, 96, C.granite, { pattern = PATTERN.structure })
		if side == 1 then
			for _, z in { -52, 0, 28 } do
				box(walls, "Pilaster", xi - 0.7, 15.5, z, 1.4, 29, 3, C.stoneLight, { pattern = PATTERN.structure })
				box(walls, "Capital", xi - 1, 30.6, z, 2.2, 1.2, 4.2, C.stoneDark, { pattern = PATTERN.structure, decor = true })
			end
		end
		for k = 1, ARCH_SEGMENTS do
			local z0, y0 = archNode(k - 1)
			local z1, y1 = archNode(k)
			local top = math.max(y0, y1)
			if k <= 2 or k >= ARCH_SEGMENTS - 1 then
				box(walls, "Gable", xc, (37 + top) / 2, (z0 + z1) / 2, 4, top - 37, math.abs(z1 - z0), C.stone, { pattern = PATTERN.structure })
			else
				box(walls, "GableSill", xc, 38, (z0 + z1) / 2, 4, 2, math.abs(z1 - z0), C.stoneLight, { pattern = PATTERN.structure })
				box(walls, "Lunette", xc, (39 + top) / 2, (z0 + z1) / 2, 0.4, top - 39, math.abs(z1 - z0), C.glassFrost, GLASS)
				if k < ARCH_SEGMENTS - 1 then
					box(walls, "LunetteBar", xc - side * 0.4, (39 + y1) / 2, z1, 0.8, y1 - 39, 0.8, C.steel, { decor = true })
				end
			end
		end
	end

	-- Roof: steel arch ribs over every pier, purlins at the arch nodes, glass between.
	local roof = folder(hall, "Roof")
	for _, x in PIERS do
		for k = 1, ARCH_SEGMENTS do
			local cf, len = archSegmentCF(x, k)
			part(roof, "Rib", Vector3.new(1.4, 1.8, len + 0.6), cf, C.steel, { pattern = PATTERN.structure, decor = true })
		end
	end
	for k = 1, ARCH_SEGMENTS - 1 do
		local z, y = archNode(k)
		box(roof, "Purlin", 0, y + 0.6, z, 184, 1, 1, C.steelLight, { decor = true })
	end
	for k = 1, ARCH_SEGMENTS do
		local cf, len = archSegmentCF(0, k)
		part(roof, "RoofGlass", Vector3.new(188, 0.3, len + 0.4), cf * CFrame.new(0, 1.1, 0), C.glassRoof, {
			pattern = PATTERN.smooth,
			material = Enum.Material.SmoothPlastic,
			transparency = 0.55,
			decor = true,
		})
	end
	return count(lobby)
end

-- Stage: fixtures -------------------------------------------------------------------------------
local function dial(parent: Instance, center: CFrame)
	part(parent, "Dial", Vector3.new(3.8, 3.8, 0.2), center, C.white, { decor = true, pattern = PATTERN.smooth })
	part(parent, "HourHand", Vector3.new(0.3, 1.3, 0.12), center * CFrame.new(0.42, 0.25, -0.16) * CFrame.Angles(0, 0, math.rad(-60)), C.steel, { decor = true })
	part(parent, "MinuteHand", Vector3.new(0.22, 1.7, 0.12), center * CFrame.new(0, -0.8, -0.18), C.steel, { decor = true })
end

local function buildFixtures(): number
	local lobby = lobbyModel()
	clear(lobby, { "Podiums", "Planter", "Clock", "Spawns" })

	-- Departures board on the north wall (the telão). Screen faces +Z (its Back face).
	local board = fresh(lobby, "Board")
	box(board, "Frame", 0, 21, -59.2, 48, 24, 1.6, C.steel, { pattern = PATTERN.structure })
	local screen = box(board, "Screen", 0, 21.2, -58.3, 44, 20, 0.3, C.screen, { pattern = PATTERN.smooth })
	box(board, "Hood", 0, 33.4, -58.4, 50, 1, 3.4, C.steelLight, { pattern = PATTERN.structure, decor = true })
	box(board, "Shelf", 0, 8.7, -58.6, 50, 0.8, 2.6, C.steelLight, { pattern = PATTERN.structure, decor = true })
	for _, x in { -18, 18 } do
		box(board, "Bracket", x, 34.6, -59.2, 1, 1.6, 1.6, C.steel, { decor = true })
	end
	do
		local g = surfaceGui(screen, "BoardGui", Enum.NormalId.Back, 20)
		local bg = Instance.new("Frame")
		bg.Name = "Background"
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = rgb(14, 16, 18)
		bg.BorderSizePixel = 0
		bg.Parent = g
		local rule = Instance.new("Frame")
		rule.Name = "Rule"
		rule.Position = UDim2.fromScale(0.04, 0.215)
		rule.Size = UDim2.fromScale(0.92, 0.006)
		rule.BackgroundColor3 = rgb(70, 66, 58)
		rule.BorderSizePixel = 0
		rule.Parent = bg
		textLabel(bg, "Header", "PRÓXIMA PARTIDA", UDim2.fromScale(0.04, 0.06), UDim2.fromScale(0.42, 0.11), C.amber, 80, true).TextXAlignment = Enum.TextXAlignment.Left
		local title = textLabel(bg, "Title", "HERÓIS vs VARIANTES", UDim2.fromScale(0.56, 0.08), UDim2.fromScale(0.4, 0.08), rgb(150, 146, 136), 56, false)
		title.TextXAlignment = Enum.TextXAlignment.Right
		textLabel(bg, "Phase", "INTERVALO", UDim2.fromScale(0.04, 0.27), UDim2.fromScale(0.5, 0.14), C.white, 110, true).TextXAlignment = Enum.TextXAlignment.Left
		local timer = textLabel(bg, "Timer", "--:--", UDim2.fromScale(0.56, 0.25), UDim2.fromScale(0.4, 0.26), C.amber, 220, true)
		timer.TextXAlignment = Enum.TextXAlignment.Right
		timer.Font = Enum.Font.Code
		textLabel(bg, "Status", "Aguardando jogadores", UDim2.fromScale(0.04, 0.44), UDim2.fromScale(0.6, 0.1), rgb(170, 168, 160), 70, false).TextXAlignment = Enum.TextXAlignment.Left
		local newsBar = Instance.new("Frame")
		newsBar.Name = "NewsBar"
		newsBar.Position = UDim2.fromScale(0, 0.72)
		newsBar.Size = UDim2.fromScale(1, 0.2)
		newsBar.BackgroundColor3 = rgb(26, 28, 30)
		newsBar.BorderSizePixel = 0
		newsBar.Parent = bg
		textLabel(newsBar, "NewsTag", "AVISO", UDim2.fromScale(0.04, 0.15), UDim2.fromScale(0.12, 0.7), C.amber, 64, true).TextXAlignment = Enum.TextXAlignment.Left
		textLabel(newsBar, "News", "Aguardando a próxima partida.", UDim2.fromScale(0.17, 0.15), UDim2.fromScale(0.79, 0.7), C.white, 64, false).TextXAlignment = Enum.TextXAlignment.Left
	end

	-- Team banners hanging beside the board.
	for _, side in { { "HERÓIS", -1, C.blue }, { "VARIANTES", 1, C.red } } do
		local x = (side[2] :: number) * 32
		local banner = box(board, "Banner", x, 20, -58.4, 8, 16, 0.3, side[3] :: Color3, { decor = true })
		box(board, "BannerRod", x, 28.3, -58.3, 9.4, 0.5, 0.5, C.brass, { decor = true })
		local g = surfaceGui(banner, "BannerGui", Enum.NormalId.Back, 30)
		local l = textLabel(g, "Text", side[1] :: string, UDim2.fromScale(0.08, 0.06), UDim2.fromScale(0.84, 0.14), C.white, 60, true)
		l.TextXAlignment = Enum.TextXAlignment.Center
		local stripe = Instance.new("Frame")
		stripe.Position = UDim2.fromScale(0.08, 0.23)
		stripe.Size = UDim2.fromScale(0.84, 0.012)
		stripe.BackgroundColor3 = C.white
		stripe.BorderSizePixel = 0
		stripe.Parent = g
	end

	-- Team lineup: a low stage under the board with five plinths per team (names float above).
	local podiums = folder(lobby, "Podiums")
	box(podiums, "Stage", 0, 1.6, -51, 62, 1.2, 10, C.stoneLight, { pattern = PATTERN.structure, top = PATTERN.floor })
	box(podiums, "StageStep", 0, 1.25, -45.4, 62, 0.5, 1.4, C.stoneDark, { pattern = PATTERN.structure })
	for i = 1, 5 do
		for _, side in { { "Hero", -1, C.blue, C.blueLight }, { "Variant", 1, C.red, C.redLight } } do
			local team, sign, color, light = side[1] :: string, side[2] :: number, side[3] :: Color3, side[4] :: Color3
			local m = model(podiums, `{team}{i}`)
			local x = sign * (5 + (i - 1) * 5.6)
			box(m, "Block", x, 3.4, -51, 3.6, 2.4, 3.6, C.granite, { pattern = PATTERN.structure })
			local top = box(m, "Top", x, 4.8, -51, 4.2, 0.4, 4.2, light, { top = PATTERN.floor })
			box(m, "Band", x, 3.4, -49.15, 3.62, 0.5, 0.1, color, { decor = true })
			local bb = Instance.new("BillboardGui")
			bb.Name = "NameTag"
			bb.Size = UDim2.new(6, 0, 1.2, 0)
			bb.StudsOffset = Vector3.new(0, 7.5, 0)
			bb.MaxDistance = 150
			bb.Adornee = top
			bb.Parent = top
			textLabel(bb, "Label", "", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), light, 26, true).TextStrokeTransparency = 0.4
		end
	end

	-- End walls: tall windows like the long walls, and a large clock over the shop and the training room.
	local ends = fresh(lobby, "EndWalls")
	for _, w in { { 1, 14 }, { 1, 47 } } do
		local side, z = w[1], w[2]
		local xi = side * 90
		-- the end walls are solid (void behind): a pale frosted pane laid on the stone reads as a window
		box(ends, "Window", side * 89.85, 26, z, 0.2, 14, 10, rgb(196, 210, 216), { decor = true, pattern = PATTERN.smooth, material = Enum.Material.SmoothPlastic })
		box(ends, "Mullion", side * 89.6, 26, z, 0.4, 14, 0.6, C.steel, { decor = true })
		box(ends, "Transom", side * 89.6, 29, z, 0.4, 0.6, 10, C.steel, { decor = true })
		box(ends, "Sill", xi - side * 0.6, 18.6, z, 2.2, 0.8, 11, C.stoneLight, { pattern = PATTERN.structure, decor = true })
		box(ends, "Keystone", xi - side * 0.3, 33.4, z, 1, 2.4, 2, C.stoneLight, { pattern = PATTERN.structure, decor = true })
	end
	for _, w in { { 1, -26 } } do
		local side, z = w[1], w[2]
		local face = at(side * 89.3, 26.5, z, side * 90) -- -Z of this frame points into the hall
		part(ends, "ClockRim", Vector3.new(11, 11, 0.8), face, C.steel, { pattern = PATTERN.structure, decor = true })
		part(ends, "ClockFace", Vector3.new(9.4, 9.4, 0.2), face * CFrame.new(0, 0, -0.5), C.white, { decor = true })
		part(ends, "HourHand", Vector3.new(0.6, 3, 0.15), face * CFrame.new(0.75, 0.9, -0.7) * CFrame.Angles(0, 0, math.rad(-40)), C.steel, { decor = true })
		part(ends, "MinuteHand", Vector3.new(0.45, 4.2, 0.15), face * CFrame.new(-1.2, -1.2, -0.75) * CFrame.Angles(0, 0, math.rad(-135)), C.steel, { decor = true })
		part(ends, "Pin", Vector3.new(0.7, 0.7, 0.2), face * CFrame.new(0, 0, -0.85), C.brass, { decor = true })
	end

	-- Planters flanking the stage.
	for _, x in { -40, 40 } do
		local m = model(lobby, "Planter")
		box(m, "Box", x, 2.6, -51, 7, 3.2, 7, C.stoneDark, { pattern = PATTERN.structure })
		box(m, "Soil", x, 4.25, -51, 6, 0.2, 6, C.trunk, { decor = true })
		box(m, "Trunk", x, 7.5, -51, 0.9, 6.5, 0.9, C.trunk, { decor = true })
		part(m, "Leaves", Vector3.new(5.4, 3.6, 5.4), at(x, 10.6, -51, 12), C.leaf1, { decor = true })
		part(m, "LeavesTop", Vector3.new(3.6, 2.6, 3.6), at(x, 13.2, -51, 37), C.leaf2, { decor = true })
	end

	-- Station clock on a column in the middle of the concourse; spawns around it.
	local clock = model(lobby, "Clock")
	local cz = 6 -- south of the spawns, so the clock never hides the board
	box(clock, "Base", 0, 1.4, cz, 9, 0.8, 9, C.granite, { pattern = PATTERN.structure })
	box(clock, "Base2", 0, 2.2, cz, 6.6, 0.8, 6.6, C.stoneDark, { pattern = PATTERN.structure })
	box(clock, "Column", 0, 9.6, cz, 1.6, 14, 1.6, C.steel, { pattern = PATTERN.structure })
	box(clock, "Collar", 0, 15.2, cz, 2.6, 0.8, 2.6, C.brass, { decor = true })
	box(clock, "Case", 0, 18.2, cz, 4.6, 4.6, 4.6, C.steel, { pattern = PATTERN.structure })
	for i = 0, 3 do
		dial(clock, at(0, 18.2, cz, i * 90) * CFrame.new(0, 0, -2.4))
	end
	box(clock, "Cap", 0, 21, cz, 5.4, 0.8, 5.4, C.steelLight, { decor = true })
	box(clock, "Cap2", 0, 21.8, cz, 3.4, 0.8, 3.4, C.steel, { decor = true })
	box(clock, "Finial", 0, 23, cz, 0.7, 1.6, 0.7, C.brass, { decor = true })

	local spawns = folder(lobby, "Spawns")
	-- a loose row between the clock and the board; players appear facing the board (-Z)
	for i, x in { -21, -13, -5, 5, 13, 21 } do
		part(spawns, `Spawn{i}`, Vector3.new(6, 0.2, 6), at(x, 1.1, -14 + (i % 2) * 4), C.floor, {
			decor = true,
			collide = false,
			transparency = 1,
		})
	end

	-- Scoreboard: a platform indicator hanging over the gates (front faces the concourse, back the train).
	local score = fresh(lobby, "Scoreboard")
	local back = box(score, "Back", 0, 19, 24, 26, 12, 1, C.steel, { pattern = PATTERN.structure })
	local panel = box(score, "Panel", 0, 19, 23.35, 24, 10.4, 0.3, C.screen, { pattern = PATTERN.smooth })
	for _, x in { -11, 11 } do
		box(score, "Rod", x, 40.2, 24, 0.4, 30.4, 0.4, C.steel, { decor = true })
	end
	do
		local g = surfaceGui(panel, "ScoreGui", Enum.NormalId.Front, 20)
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = rgb(14, 16, 18)
		bg.BorderSizePixel = 0
		bg.Parent = g
		textLabel(bg, "Title", "PLACAR", UDim2.fromScale(0.05, 0.05), UDim2.fromScale(0.9, 0.15), C.amber, 80, true).TextXAlignment = Enum.TextXAlignment.Left
		local lines = textLabel(bg, "Lines", "", UDim2.fromScale(0.05, 0.27), UDim2.fromScale(0.9, 0.68), C.white, 36, false)
		lines.TextXAlignment = Enum.TextXAlignment.Left
		lines.TextYAlignment = Enum.TextYAlignment.Top
		lines.TextScaled = false
		lines.TextSize = 30
		lines.TextWrapped = true
		local g2 = surfaceGui(back, "PlatformGui", Enum.NormalId.Back, 20)
		local t1 = textLabel(g2, "Text", "PLATAFORMA 1", UDim2.fromScale(0.05, 0.18), UDim2.fromScale(0.9, 0.3), C.white, 90, true)
		t1.TextScaled = false
		t1.TextSize = 72
		local t2 = textLabel(g2, "Sub", "EXPRESSO CENTRO", UDim2.fromScale(0.05, 0.58), UDim2.fromScale(0.9, 0.18), C.amber, 40, false)
		t2.TextScaled = false
		t2.TextSize = 36
	end
	return count(lobby)
end

-- Stage: platform -------------------------------------------------------------------------------
local function buildPlatform(): number
	local lobby = lobbyModel()
	local platform = fresh(lobby, "Platform")
	box(platform, "Coping", 0, 1.15, 35.4, 180, 0.3, 1.2, C.stoneLight, { pattern = PATTERN.structure })
	box(platform, "TactileLine", 0, 1.05, 33, 180, 0.12, 1, C.tactile, { decor = true, collide = false, top = PATTERN.floor })
	box(platform, "Face", 0, -1.5, 36.4, 180, 5, 0.8, C.stoneDark, { pattern = PATTERN.structure })
	box(platform, "PitFloor", 0, -4.5, 49, 180, 1, 26, C.ballast, { top = PATTERN.floor })
	box(platform, "Ballast", 0, -3.6, 41.5, 180, 0.8, 8, rgb(98, 94, 88), { top = PATTERN.floor })
	for _, z in { 39.25, 43.75 } do
		box(platform, "Rail", 0, -2.95, z, 180, 0.5, 0.4, C.rail, { decor = true })
	end
	for _, x in { -86, -80, -74, -68, 68, 74, 80, 86 } do
		box(platform, "Sleeper", x, -3.3, 41.5, 1.2, 0.3, 7, C.woodDark, { decor = true })
	end
	-- tunnel mouths in both end walls: stone portal inside, a dark tube outside running 236 studs
	-- to a closed end. The train waits in the west tube and leaves through the east one.
	local zc = (TUNNEL.z0 + TUNNEL.z1) / 2
	local zw = TUNNEL.z1 - TUNNEL.z0
	local tunnels = folder(platform, "Tunnels")
	for _, side in { -1, 1 } do
		for _, z in { TUNNEL.z0 - 0.6, TUNNEL.z1 + 0.6 } do
			box(platform, "Jamb", side * 89.4, (TUNNEL.top - 4) / 2, z, 1.2, TUNNEL.top + 4, 1.6, C.stoneLight, { pattern = PATTERN.structure, decor = true })
		end
		box(platform, "Lintel", side * 89.4, TUNNEL.top + 1, zc, 1.2, 2, zw + 2.8, C.stoneLight, { pattern = PATTERN.structure, decor = true })
		box(platform, "Keystone", side * 89.2, TUNNEL.top + 1, zc, 1.6, 2.6, 2.4, C.stoneDark, { pattern = PATTERN.structure, decor = true })
		local tx = side * (94 + 118)
		box(tunnels, "TunnelFloor", tx, -4.5, zc, 236, 1, zw, C.tunnel, { decor = true })
		box(tunnels, "TunnelRoof", tx, TUNNEL.top + 0.5, zc, 236, 1, zw + 2, C.tunnel, { decor = true })
		for _, z in { TUNNEL.z0 - 0.5, TUNNEL.z1 + 0.5 } do
			box(tunnels, "TunnelWall", tx, (TUNNEL.top - 4) / 2, z, 236, TUNNEL.top + 4, 1, C.tunnel, { decor = true })
		end
		box(tunnels, "TunnelEnd", side * 330.5, (TUNNEL.top - 4) / 2, zc, 1, TUNNEL.top + 4, zw, C.tunnel, { decor = true })
		box(tunnels, "TunnelBallast", tx, -3.6, 41.5, 236, 0.8, 8, rgb(40, 38, 36), { decor = true })
		for _, z in { 39.25, 43.75 } do
			box(tunnels, "TunnelRail", tx, -2.95, z, 236, 0.5, 0.4, C.rail, { decor = true })
		end
		for k = 0, 6 do
			box(tunnels, "TunnelLamp", side * (104 + k * 32), 9, TUNNEL.z1 - 0.2, 1.4, 0.3, 0.3, rgb(255, 217, 160), { decor = true, material = Enum.Material.Neon })
		end
	end
	-- invisible edge barrier: nobody walks onto the track (boarding is a camera move, not a walk)
	local edge = box(platform, "EdgeBarrier", 0, 6, 36.2, 176, 10, 0.4, C.stone, { collide = true })
	edge.Transparency = 1
	edge.CanQuery = false
	edge.CastShadow = false
	-- the train itself (Platform.Train) is built by tools/train_build.py from builders/train/train.json:
	-- run it after this stage.
	-- ticket gates in front of the platform (gaps between cabinets are the walkways)
	for _, x in { -30, -22, -14, 14, 22, 30 } do
		box(platform, "Gate", x, 2.9, 28.5, 1.2, 3.8, 4, C.steel, { pattern = PATTERN.structure })
		box(platform, "GateTop", x, 4.9, 28.5, 1.3, 0.2, 4.1, C.steelLight, { decor = true })
		box(platform, "GateLight", x, 4.3, 26.45, 0.6, 0.3, 0.1, rgb(120, 200, 140), { decor = true, material = Enum.Material.Neon })
	end
	return count(lobby)
end

-- Stage: rooms ----------------------------------------------------------------------------------
local function statue(parent: Instance, x: number, z: number, body: Color3, legs: Color3, accent: Color3)
	local m = model(parent, "Mannequin")
	local base = at(x, 0, z, 90) -- faces -X, out of the window
	part(m, "Plinth", Vector3.new(3, 1.2, 3), base * CFrame.new(0, 1.6, 0), C.granite, { pattern = PATTERN.structure })
	part(m, "Torso", Vector3.new(2, 2, 1), base * CFrame.new(0, 5.2, 0), body, { decor = true })
	part(m, "Head", Vector3.new(1.2, 1.2, 1.2), base * CFrame.new(0, 6.8, 0), legs, { decor = true })
	part(m, "Visor", Vector3.new(1, 0.3, 0.1), base * CFrame.new(0, 6.8, -0.62), accent, { decor = true })
	part(m, "LeftArm", Vector3.new(1, 2, 1), base * CFrame.new(-1.5, 5.2, 0), body, { decor = true })
	part(m, "RightArm", Vector3.new(1, 2, 1), base * CFrame.new(1.5, 5.2, 0), body, { decor = true })
	part(m, "Legs", Vector3.new(2, 2, 1), base * CFrame.new(0, 3.2, 0), legs, { decor = true })
end

local function dummy(parent: Instance, name: string, x: number, z: number, yaw: number)
	local m = model(parent, name)
	local base = at(x, 1.3, z, yaw)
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
	local function joint(jname: string, p0: BasePart, p1: BasePart)
		local j = Instance.new("Motor6D")
		j.Name = jname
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
	local target = part(m, "Target", Vector3.new(1.2, 1.2, 0.1), base * CFrame.new(0, 4.2, -0.55), C.red, { pattern = PATTERN.smooth, decor = true })
	target.Anchored = false
	local w = Instance.new("WeldConstraint")
	w.Part0 = torso
	w.Part1 = target
	w.Parent = target
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R6
	humanoid.MaxHealth = 1000
	humanoid.Health = 1000
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = m
	m.PrimaryPart = root
	local bb = Instance.new("BillboardGui")
	bb.Name = "HealthTag"
	bb.Size = UDim2.new(5, 0, 1.4, 0)
	bb.StudsOffset = Vector3.new(0, 3.2, 0)
	bb.MaxDistance = 80
	bb.Adornee = head
	bb.Parent = head
	textLabel(bb, "Title", "Boneco de Treino", UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.5), C.white, 22, true)
	textLabel(bb, "HP", "1000 / 1000", UDim2.fromScale(0, 0.5), UDim2.fromScale(1, 0.5), C.amber, 20, false)
	part(m, "Stand", Vector3.new(3, 1, 3), base * CFrame.new(0, 0.5, 0), C.steel, { pattern = PATTERN.structure })
end

local function bench(parent: Instance, x: number, z: number, yaw: number)
	local m = model(parent, "Bench")
	local b = at(x, 0, z, yaw)
	part(m, "Seat", Vector3.new(9, 0.4, 2), b * CFrame.new(0, 2.6, 0), C.wood, { pattern = PATTERN.structure })
	part(m, "Back", Vector3.new(9, 1.8, 0.3), b * CFrame.new(0, 3.9, 0.95), C.wood, { pattern = PATTERN.structure, decor = true })
	for _, dx in { -4.1, 4.1 } do
		part(m, "Frame", Vector3.new(0.4, 2.6, 2.2), b * CFrame.new(dx, 2.3, 0.1), C.steel, { decor = true })
	end
end

local function lamp(parent: Instance, x: number, k: number, alwaysOn: boolean?)
	local m = model(parent, "PendantLamp")
	local z, ceiling = archNode(k) -- hangs from purlin k
	local bottom = 21
	box(m, "Rod", x, (bottom + ceiling) / 2 + 1.5, z, 0.2, ceiling - bottom - 3, 0.2, C.steel, { decor = true })
	local shade = box(m, "Shade", x, bottom, z, 3, 1, 3, C.steel, { decor = true })
	box(m, "Bulb", x, bottom - 0.6, z, 1.8, 0.2, 1.8, rgb(250, 232, 190), { decor = true, material = Enum.Material.Neon })
	local light = Instance.new("PointLight")
	light.Name = "NightLight"
	light.Range = 26
	light.Brightness = 1.2
	light.Color = rgb(255, 225, 170)
	light.Enabled = alwaysOn == true -- the hall lamps wait for night mode (LightingService)
	if alwaysOn then
		light.Name = "RoomLight"
		light.Range = 30
		light.Brightness = 1.6
	end
	light.Parent = shade
end

local function buildRooms(): number
	local lobby = lobbyModel()
	clear(lobby, { "Cafe", "Furniture" })

	-- Shop front set into the east wall (x 78..90, z -42..-10). Display windows show two heroes.
	local shop = fresh(lobby, "ShopEntrance")
	box(shop, "FloorWood", 84, 1.1, -26, 12, 0.2, 32, C.wood, { top = PATTERN.floor })
	local ceiling = box(shop, "Ceiling", 84, 13, -26, 12, 1, 32, rgb(64, 56, 50), { pattern = PATTERN.structure })
	for _, z in { -42.5, -9.5 } do
		box(shop, "SideWall", 84, 7, z, 12, 12, 1, rgb(70, 60, 52), { pattern = PATTERN.structure })
	end
	local light = Instance.new("PointLight")
	light.Name = "ShopLight"
	light.Range = 18
	light.Brightness = 1.4
	light.Color = rgb(255, 226, 180)
	light.Parent = ceiling
	for _, z in { -40.5, -11.5 } do
		box(shop, "Pier", 78, 9.5, z, 3, 17, 3, C.stoneLight, { pattern = PATTERN.structure })
	end
	for _, z in { -29.6, -22.4 } do
		box(shop, "DoorPost", 78, 6, z, 1.2, 10, 1.2, C.steel, { pattern = PATTERN.structure })
	end
	for _, z in { -34.3, -17.7 } do
		box(shop, "Riser", 78, 2, z, 1.6, 2, 9.4, C.granite, { pattern = PATTERN.structure })
		box(shop, "Display", 78, 6.5, z, 0.3, 7, 9.4, C.glassFrost, { pattern = PATTERN.smooth, material = Enum.Material.SmoothPlastic, transparency = 0.7 })
	end
	box(shop, "DoorGlass", 78.3, 5.5, -26, 0.2, 9, 6, C.glassDark, { pattern = PATTERN.smooth, material = Enum.Material.SmoothPlastic, transparency = 0.4 })
	box(shop, "Transom", 78, 11, -26, 1.4, 2, 26, C.steel, { pattern = PATTERN.structure })
	box(shop, "Upper", 78.4, 15, -26, 1.6, 6, 32, C.stone, { pattern = PATTERN.structure })
	local fascia = box(shop, "Fascia", 77.3, 15, -26, 0.4, 3.6, 22, C.steel, { pattern = PATTERN.structure })
	do
		local g = surfaceGui(fascia, "SignGui", Enum.NormalId.Left, 30)
		textLabel(g, "Text", "LOJA", UDim2.fromScale(0.05, 0.08), UDim2.fromScale(0.9, 0.58), C.brass, 120, true)
		textLabel(g, "Sub", "HERÓIS  ·  SKINS", UDim2.fromScale(0.05, 0.66), UDim2.fromScale(0.9, 0.26), rgb(190, 186, 176), 50, false)
	end
	box(shop, "Cornice", 77.6, 18.4, -26, 3, 0.8, 34, C.stoneLight, { pattern = PATTERN.structure, decor = true })
	box(shop, "Canopy", 76, 12.4, -26, 4, 0.4, 34, C.steel, { decor = true })
	statue(shop, 82, -34.3, rgb(120, 200, 190), rgb(236, 234, 226), rgb(60, 110, 160)) -- Cotovia
	statue(shop, 82, -17.7, rgb(70, 130, 90), rgb(214, 206, 180), rgb(200, 160, 60)) -- Baluarte

	-- Café counter against the east wall, south of the shop.
	local cafe = model(lobby, "Cafe")
	box(cafe, "Counter", 82, 2.8, 10, 2.4, 3.6, 18, C.woodDark, { pattern = PATTERN.structure })
	box(cafe, "CounterTop", 81.8, 4.7, 10, 3, 0.3, 18.4, C.stoneLight, { decor = true })
	box(cafe, "BackShelf", 88.6, 7, 10, 1.6, 0.4, 16, C.wood, { decor = true })
	box(cafe, "BackShelf", 88.6, 9.5, 10, 1.6, 0.4, 16, C.wood, { decor = true })
	local cafeSign = box(cafe, "Sign", 88.9, 13, 10, 0.4, 2.4, 10, C.steel, { decor = true })
	plate(cafeSign, Enum.NormalId.Left, "CAFÉ", C.brass, 80)
	for _, z in { 4, 16 } do
		box(cafe, "TablePost", 72, 2.9, z, 0.5, 3.8, 0.5, C.steel, { decor = true })
		box(cafe, "TableTop", 72, 4.9, z, 2.8, 0.2, 2.8, C.stoneLight)
	end

	box(cafe, "Machine", 87.4, 6.3, 6, 2.4, 2.8, 3, C.steelLight, { decor = true })
	box(cafe, "MachineTop", 87.4, 7.9, 6, 2.6, 0.4, 3.2, C.brass, { decor = true })
	for _, z in { 4, 8, 12, 16 } do
		box(cafe, "StoolLeg", 79.2, 2.4, z, 0.4, 2.8, 0.4, C.steel, { decor = true })
		box(cafe, "StoolSeat", 79.2, 3.9, z, 1.6, 0.3, 1.6, C.wood)
	end

	-- Training room behind a glazed partition on the west side (x -90..-58, z -60..28).
	local training = fresh(lobby, "Training")
	box(training, "Mat", -74, 1.1, -16, 31, 0.2, 87, rgb(112, 116, 112), { top = PATTERN.floor })
	for _, x in { -80, -68 } do
		box(training, "Lane", x, 1.22, -16, 0.4, 0.04, 70, rgb(196, 190, 176), { decor = true, collide = false })
	end
	for _, seg in { { -33, 54 }, { 15, 26 } } do
		box(training, "LowWall", -58, 2.5, seg[1], 1, 3, seg[2], C.stoneLight, { pattern = PATTERN.structure })
		box(training, "Glass", -58, 9, seg[1], 0.3, 10, seg[2], C.glassFrost, {
			pattern = PATTERN.smooth,
			material = Enum.Material.SmoothPlastic,
			transparency = 0.6,
		})
	end
	for _, z in { -60, -47, -33, -19, -6, 2, 15, 28 } do
		box(training, "Post", -58, 7.5, z, 0.8, 13, 0.8, C.steel, { pattern = PATTERN.structure })
	end
	box(training, "Beam", -58, 14.5, -16, 1, 1, 88, C.steel, { pattern = PATTERN.structure })
	local tsign = box(training, "Sign", -57.3, 12.6, -2, 0.3, 1.6, 9, C.steel, { decor = true })
	plate(tsign, Enum.NormalId.Right, "SALA DE TREINO", C.white, 60)
	box(training, "Mirror", -89.6, 7, -16, 0.2, 7.6, 40, rgb(170, 182, 186), {
		pattern = PATTERN.smooth,
		material = Enum.Material.SmoothPlastic,
		reflect = 0.25,
		decor = true,
	})
	local dummies = folder(training, "Dummies")
	for i, z in { -40, -24, -8 } do
		dummy(dummies, `Dummy{i}`, -72, z, -90)
	end
	for _, k in { 2, 3, 4, 5 } do
		lamp(training, -74, k, true) -- the room sits in the wall's shadow: keep its lamps on
	end
	-- punching bags on a frame near the back
	box(training, "BagBeam", -82, 14, -50, 1, 1, 18, C.steel, { pattern = PATTERN.structure })
	for _, z in { -58.5, -41.5 } do
		box(training, "BagPost", -82, 7.5, z, 1, 13, 1, C.steel, { pattern = PATTERN.structure })
	end
	for _, z in { -54, -46 } do
		box(training, "Chain", -82, 11.5, z, 0.2, 4, 0.2, C.steelLight, { decor = true })
		box(training, "Bag", -82, 7.4, z, 2.2, 4.4, 2.2, rgb(110, 40, 36), { pattern = PATTERN.structure })
	end

	-- Benches facing the board, and pendant lamps from the roof.
	local furniture = model(lobby, "Furniture")
	for _, x in { -44, -30, -16, 16, 30, 44 } do
		bench(furniture, x, 14, 0)
	end
	for _, x in { -40, -16, 16, 40 } do
		for _, k in { 3, 4 } do
			lamp(furniture, x, k)
		end
	end
	return count(lobby)
end

-- Stage: lighting -------------------------------------------------------------------------------
local function buildLighting(): number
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
		dof.Enabled = false
	end
	return count(lobbyModel())
end

local stages: { [string]: () -> number } = {
	shell = buildShell,
	fixtures = buildFixtures,
	platform = buildPlatform,
	rooms = buildRooms,
	lighting = buildLighting,
}
if STAGE == "all" then
	local n = 0
	for _, name in { "shell", "fixtures", "platform", "rooms", "lighting" } do
		n = stages[name]()
	end
	return { lobbyParts = n }
end
local fn = stages[STAGE]
assert(fn, `unknown stage {STAGE}`)
return { stage = STAGE, lobbyParts = fn() }

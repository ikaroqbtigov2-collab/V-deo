--!strict
-- The stage of "Gráficos avançados": a black hall, a lift that brings the test dummy up, a fan that blows on his cape, and
-- the avenue behind him (GraphicsRoad). It says what each sign makes him do, how he answers a touch, and where the camera
-- stands. Client only and far from the map; whoever opens it (GraphicsController) owns the screen, the light and the end.
-- Same as docs/animacoes/graficos.js. Space of the stage: x right, y up, floor at 0, he looks to -Z.

local Workspace = game:GetService("Workspace")

local Shared = script.Parent.Parent
local AssetIds = require(Shared:WaitForChild("Config"):WaitForChild("AssetIds"))
local GraphicsConfig = require(Shared:WaitForChild("Config"):WaitForChild("GraphicsConfig"))
local ClipPlayer = require(Shared:WaitForChild("Combat"):WaitForChild("ClipPlayer"))
local VfxKit = require(Shared:WaitForChild("Vfx"):WaitForChild("VfxKit"))
local DummyBody = require(script.Parent:WaitForChild("DummyBody"))
local DummyPlayer = require(script.Parent:WaitForChild("DummyPlayer"))
local GraphicsRoad = require(script.Parent:WaitForChild("GraphicsRoad"))

local GraphicsShow = {}

GraphicsShow.SITE = CFrame.new(0, 1400, 0) -- over the city and out of every flight
GraphicsShow.FOV = 34
GraphicsShow.LIGHT = { key = Vector3.new(9, 20, -15), sun = 1.2, tone = Color3.fromRGB(22, 17, 8), air = Color3.fromRGB(40, 46, 52) }
GraphicsShow.LAG, GraphicsShow.RISE = 0.6, 2.3 -- seconds: the doors open first, then he comes up
GraphicsShow.POST_AT = 3.6 -- the signs come in
GraphicsShow.MENU_AT = 4.2 -- and answer
GraphicsShow.DOWN = 2.75 -- after this he is out of sight

local LOW = -8.8 -- where the lift waits
local HOLE = 3.15 -- a slab of the floor
local TURN = 27 -- he stands a little to one side, so that the cape shows
local FAN = Vector3.new(HOLE * 1.5, 0, HOLE * 2.5)
local WAY = -FAN.Unit
local ease, near = DummyPlayer.ease, DummyPlayer.near
local CAM = { -- from, to
	base = { Vector3.new(-1.3, 4.3, -13), Vector3.new(0, 2.75, 0) },
	carDistance = { Vector3.new(-2.6, 11, -18), Vector3.new(-4.6, 2, 30) },
	drawDistance = { Vector3.new(-1, 15, -30), Vector3.new(-3, 0, 62) },
} :: { [string]: { Vector3 } }
local CHIPS = { Low = 6, Medium = 18, High = 46 } :: { [string]: number }
local PUFFS = { Low = 3, Medium = 8, High = 18 } :: { [string]: number }

local function hex(s: string): Color3
	return Color3.fromHex(s)
end
local FLOOR, KERB, SHAFT, PLATE, TREAD = hex("33383a"), hex("5d6462"), hex("1b1f1f"), hex("4c5452"), hex("656e6b")
local LEAF, RIB, PALE_STRIPE, RED_STRIPE = hex("3d4442"), hex("4b5350"), hex("cfc7b3"), hex("7c332a")
local IRON, PALE, BLADE = hex("59625f"), hex("b8b1a0"), hex("c4c8c0")

-- Several blocks that move as one.
type Group = { parts: { BasePart }, offsets: { CFrame }, frames: { CFrame }, folder: Folder, at: CFrame? }
local function group(name: string, parent: Instance): Group
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return { parts = {}, offsets = {}, frames = {}, folder = folder, at = nil }
end
local function put(g: Group, size: Vector3, at: CFrame, color: Color3, shade: boolean?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = shade == true
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.Color = color
	p.Parent = g.folder
	table.insert(g.parts, p)
	table.insert(g.offsets, at)
	return p
end
local function brick(g: Group, w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, shade: boolean?): Part
	return put(g, Vector3.new(w, h, d), CFrame.new(x, y, z), color, shade)
end
local function place(g: Group, at: CFrame)
	if g.at == at then
		return
	end
	g.at = at
	for i, offset in g.offsets do
		g.frames[i] = at * offset
	end
	Workspace:BulkMoveTo(g.parts, g.frames, Enum.BulkMoveMode.FireCFrameChanged)
end
local HIDDEN = CFrame.new(0, -60, 0) -- under the black floor

-- Where the parts of a body are, for a pose and the place of its root.
function GraphicsShow.places(pose: ClipPlayer.Pose, root: CFrame): DummyBody.Places
	local function off(part: string): CFrame
		return CFrame.new(-ClipPlayer.PIVOT[part])
	end
	local torso = root * pose.T
	return {
		T = torso, H = torso * pose.H * off("H"), RA = torso * pose.RA * off("RA"), LA = torso * pose.LA * off("LA"),
		RL = root * pose.RL * off("RL"), LL = root * pose.LL * off("LL"),
	}
end

-- Which part of him a touch answers with (pure; tested). `back`: he shows his back.
function GraphicsShow.answer(part: string, back: boolean): string
	return if back then "susto" elseif part == "H" then "cabeca" elseif part == "T" then "musculo" elseif part == "RA" then "acenar" elseif part == "LA" then "soco" else "pulinho"
end

-- The move of a sign and its value (pure; tested).
function GraphicsShow.moveOf(key: string, value: any): string
	if key == "capeQuality" then
		return if value == "Simple" then "capa_simples" elseif value == "Detailed" then "capa_detalhada" else "capa_normal"
	elseif key == "carDistance" then
		return "longe"
	elseif key == "drawDistance" then
		return "binoculo"
	elseif key == "shadows" then
		return if value then "sombra_on" else "sombra_off"
	end
	return "poeira"
end

export type Area = { w: number, h: number, x: number, y: number, aw: number, ah: number } -- the screen, and the middle and size of the part of it that is free
export type Look = { cf: CFrame, light: number }

-- The camera for a place and a target of the stage, turned so that the target falls in the middle of the free area (pure; tested).
function GraphicsShow.camera(from: Vector3, to: Vector3, area: Area): CFrame
	local t = math.tan(math.rad(GraphicsShow.FOV / 2)) / (area.h / 2)
	return CFrame.lookAt(from, to) * CFrame.Angles(0, -math.atan((area.w / 2 - area.x) * t), 0) * CFrame.Angles(-math.atan((area.h / 2 - area.y) * t), 0, 0)
end

-- How many times further away he has to be seen from, to fit in the free area (pure; tested).
function GraphicsShow.far(area: Area): number
	local t = 2 * math.tan(math.rad(GraphicsShow.FOV / 2))
	return math.max(7.9 * area.h / (t * area.ah), 6.4 * area.h / (t * area.aw)) / 13
end

function GraphicsShow.new(parent: Instance, site: CFrame, set: { [string]: any }, o: { phone: boolean, calm: boolean })
	local folder = Instance.new("Folder")
	folder.Name = "GraphicsStage"
	folder.Parent = parent
	local rng = Random.new()

	-- the hall ------------------------------------------------------------------------------------------------------
	local still = group("Hall", folder)
	local night = Color3.new()
	for _, w in { { 700, 4, 1640, 0, -40, 760 }, { 700, 4, 1640, 0, 470, 760 }, { 4, 520, 1640, -350, 215, 760 }, { 4, 520, 1640, 350, 215, 760 }, { 700, 520, 4, 0, 215, -60 }, { 700, 520, 4, 0, 215, 1580 } } do
		brick(still, w[1], w[2], w[3], w[4], w[5], w[6], night).Material = Enum.Material.Neon -- black that no light can touch
	end
	for x = -4, 3 do
		for z = -4, 3 do -- slabs, and a square hole for the lift
			if (x >= -1 and x < 1 and z >= -1 and z < 1) or (x == 1 and z == 2) then
				continue -- his lift, and the fan's
			end
			brick(still, HOLE - 0.05, 0.4, HOLE - 0.05, (x + 0.5) * HOLE, -0.2, (z + 0.5) * HOLE, FLOOR)
		end
	end
	for _, s in { -1, 1 } do
		brick(still, HOLE * 2 + 0.5, 0.1, 0.25, 0, 0.03, s * (HOLE + 0.08), KERB)
		brick(still, 0.25, 0.1, HOLE * 2 + 0.5, s * (HOLE + 0.08), 0.03, 0, KERB)
		brick(still, HOLE * 2, 12, 0.2, 0, -6.2, s * HOLE, SHAFT)
		brick(still, 0.2, 12, HOLE * 2, s * HOLE, -6.2, 0, SHAFT)
		brick(still, HOLE + 0.3, 0.08, 0.18, FAN.X, 0.02, FAN.Z + s * (HOLE / 2 + 0.03), KERB)
		brick(still, 0.18, 0.08, HOLE + 0.3, FAN.X + s * (HOLE / 2 + 0.03), 0.02, FAN.Z, KERB)
	end
	place(still, site)

	local lift, BIG = group("Lift", folder), HOLE - 0.12
	brick(lift, BIG * 2, 0.5, BIG * 2, 0, -0.27, 0, PLATE)
	for i = 0, 8 do
		for j = 0, 8 do
			put(lift, Vector3.new(0.42, 0.05, 0.1), CFrame.new((i - 4) * 0.58, 0, (j - 4) * 0.58) * CFrame.Angles(0, if (i + j) % 2 == 1 then math.pi / 4 else -math.pi / 4, 0), TREAD)
		end
	end
	for i = 0, 13 do
		for _, s in { -1, 1 } do
			local a, b = (i - 6.5) * BIG / 7, s * (BIG - 0.16)
			local c = if i % 2 == 1 then PALE_STRIPE else RED_STRIPE
			brick(lift, BIG / 7 - 0.01, 0.06, 0.3, a, 0, b, c)
			if i > 0 and i < 13 then
				brick(lift, 0.3, 0.06, BIG / 7 - 0.01, b, 0, a, c)
			end
		end
	end
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			brick(lift, 0.5, 9, 0.5, x * (BIG - 0.5), -5, z * (BIG - 0.5), PLATE)
		end
	end

	-- two doors over the hole, that slide under the floor before he comes up
	local doors: { { s: number, g: Group } } = {}
	for _, s in { -1, 1 } do
		local g = group("Door", folder)
		brick(g, HOLE - 0.02, 0.3, HOLE * 2 - 0.04, 0, 0, 0, LEAF)
		for i = 0, 4 do
			brick(g, HOLE - 0.5, 0.05, 0.14, 0, 0.16, (i - 2) * 1.15, RIB)
		end
		for i = 0, 11 do
			brick(g, 0.34, 0.05, HOLE / 6 - 0.01, -s * (HOLE / 2 - 0.19), 0.165, (i - 5.5) * HOLE / 6, if i % 2 == 1 then PALE_STRIPE else RED_STRIPE)
		end
		table.insert(doors, { s = s, g = g })
	end

	-- the fan: it comes up in front of him to blow on the cape, and goes back down
	local fan, rotor = group("Fan", folder), group("Rotor", folder)
	local HEAD = CFrame.new(0, 4.1, 0) * CFrame.Angles(0, math.atan2(WAY.X, WAY.Z), 0) -- the head looks to its own +z
	do
		brick(fan, HOLE - 0.1, 0.4, HOLE - 0.1, 0, -0.21, 0, PLATE)
		brick(fan, 2.2, 0.3, 2.2, 0, 0.12, 0, IRON, true)
		brick(fan, 0.5, 3.2, 0.5, 0, 1.7, 0, IRON, true)
		brick(fan, HOLE - 0.2, 7, HOLE - 0.2, 0, -3.9, 0, SHAFT)
		for a = 0, 3 do
			local turn = CFrame.Angles(0, a * math.pi / 2, 0)
			put(fan, Vector3.new(0.12, 1.2, 0.5), turn * CFrame.new(0, 0.7, 0.42), IRON)
		end
		local function onHead(w: number, h: number, d: number, at: CFrame, c: Color3, shade: boolean?)
			put(fan, Vector3.new(w, h, d), HEAD * at, c, shade)
		end
		onHead(0.9, 0.9, 1.3, CFrame.new(0, 0, -0.75), IRON, true)
		onHead(0.7, 0.12, 1.34, CFrame.new(0, 0.42, -0.75), PALE)
		for i = 0, 7 do -- eight sides, and their bars
			local a = (i + 0.5) * math.pi / 4
			for _, z in { -0.3, 0.5 } do
				onHead(1.76, 0.14, 0.16, CFrame.new(math.sin(a) * 2.05, math.cos(a) * 2.05, z) * CFrame.Angles(0, 0, -a), PALE, true)
			end
			onHead(0.94, 0.05, 0.06, CFrame.new(math.sin(a) * 1.1, math.cos(a) * 1.1, 0.53) * CFrame.Angles(0, 0, -a), PALE)
		end
		for i = 0, 15 do
			local a = i * math.pi / 8
			onHead(0.05, 1.75, 0.05, CFrame.new(math.sin(a) * 1.18, math.cos(a) * 1.18, 0.52) * CFrame.Angles(0, 0, -a), PALE)
		end
		onHead(0.62, 0.62, 0.12, CFrame.new(0, 0, 0.56), RED_STRIPE)
		for i = 0, 3 do
			put(rotor, Vector3.new(0.78, 1.45, 0.07), CFrame.Angles(0, 0, i * math.pi / 2) * CFrame.new(0.12, 1.02, 0.1) * CFrame.Angles(0, 0.5, 0), BLADE)
		end
		brick(rotor, 0.5, 0.5, 0.4, 0, 0, 0.1, IRON)
	end
	local cover = group("FanCover", folder)
	brick(cover, HOLE - 0.05, 0.3, HOLE - 0.05, FAN.X, -0.16, FAN.Z, LEAF)

	-- the air of the fan, seen
	local motes = group("Motes", folder)
	local mote: { { t: number, x: number, y: number, l: number } } = {}
	for i = 1, 22 do
		brick(motes, 0.035, 0.035, 1, 0, 0, 0, hex("8b9296")).Transparency = 1
		table.insert(mote, { t = i / 22, x = rng:NextNumber(-2, 2), y = rng:NextNumber(-1.9, 2.1), l = rng:NextNumber(0.4, 1.3) })
	end

	-- dust: our own drawing of smoke, and small chips
	local source = group("Dust", folder)
	local pad = brick(source, 0.2, 0.2, 0.2, 0, 0, 0, FLOOR)
	pad.Transparency = 1
	local smoke = VfxKit.emitter(pad, {
		tex = AssetIds.Particles.Smoke, color = { hex("9a948a"), hex("6f6a62") }, size = { { 0, 1.5 }, { 0.3, 3.2 }, { 1, 5 } },
		alpha = { { 0, 0.5 }, { 0.1, 0.36 }, { 0.55, 0.66 }, { 1, 1 } }, life = { 1, 1.7 }, speed = { 3, 7.5 }, spread = 78, drag = 2.6, turned = true, spin = 24,
	} :: any)
	smoke.Brightness = 0.55
	type Bit = { t: number, life: number, p: Vector3, v: Vector3, s: number, r: number, w: number, part: Part }
	local bits: { Bit } = {}
	local shards = group("Chips", folder)
	for i = 1, CHIPS.High do
		local s = rng:NextNumber(0.07, 0.24)
		local p = brick(shards, s, s, s, 0, 0, 0, hex("7b7a74"))
		p.Transparency = 1
		table.insert(bits, { t = 9, life = 1, p = Vector3.zero, v = Vector3.zero, s = s, r = 0, w = 0, part = p })
	end

	-- lights that make no shadow: the edge from behind, a warm side, a pale front (the key is the sun: LIGHT)
	local lamps: { { light: SpotLight, power: number } } = {}
	for _, l in { { hex("a9c6e0"), 2.6, -10, 12, 14 }, { hex("ffd2a6"), 0.9, 14, 5, 7 }, { hex("cfdbe4"), 0.45, -7, 6, -18 } } :: { { any } } do
		local p = brick(source, 0.2, 0.2, 0.2, 0, 0, 0, night)
		p.Transparency = 1
		p.CFrame = site * CFrame.lookAt(Vector3.new(l[3], l[4], l[5]), Vector3.new(0, 2, 0))
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Front
		light.Color = l[1]
		light.Range = 44
		light.Angle = 58
		light.Brightness = 0
		light.Shadows = false
		light.Parent = p
		table.insert(lamps, { light = light, power = l[2] })
	end

	-- him -------------------------------------------------------------------------------------------------------------
	local body = DummyBody.new(folder)
	local n = 0
	local PER_FRAME = if o.phone then 14 else 40
	local road = GraphicsRoad.new(folder, site, o.phone, function()
		n += 1
		if n % PER_FRAME == 0 then
			task.wait()
		end
	end)
	road.mark(false)
	road.set(set.carDistance, 0)
	local reach = set.drawDistance

	local self: any = { mode = "in", moved = 0, set = set, folder = folder, road = road, body = body }
	local clock, high, side, spin, spun = 0, LOW, 0, 0, 0
	local show: string? = nil
	local showUntil, seen, dim, fidget = 0, 20, 0, 8
	local fanUp, wind, shake = 0, 0, 0
	local taps: { number } = {}
	local first, spinAt, lookAt = true, 0, -9
	local eye, gaze = Vector2.zero, Vector2.zero
	local air = Vector3.zero
	local yaw = 0
	local at, to = CAM.base[1], CAM.base[2]
	local shaded: boolean? = nil

	local function burst()
		local from = CFrame.Angles(0, yaw, 0) * Vector3.new(-0.5, 0.1, -2.3)
		pad.CFrame = site * CFrame.new(from + Vector3.new(0, 0.25, 0))
		smoke:Emit(PUFFS[set.particles] or 18)
		for i, b in bits do
			b.t = 9
			if i <= (CHIPS[set.particles] or 46) then
				local a, v = rng:NextNumber(0, 6.28), rng:NextNumber(2, 9)
				b.t, b.life, b.p = 0, rng:NextNumber(1.3, 2.1), from
				b.v = Vector3.new(math.cos(a) * v, rng:NextNumber(5, 13), math.sin(a) * v)
				b.r, b.w = rng:NextNumber(0, 6), rng:NextNumber(-9, 9)
			end
		end
		shake = 1
	end
	local act = DummyPlayer.new(function(cue: string)
		if cue == "dust" then
			burst()
		end
	end)
	self.act = act
	act.play("subir", false, 1)

	-- A sign was changed; `same` = it already was like that.
	function self.change(key: string, same: boolean)
		if self.mode ~= "menu" then
			return
		end
		local move = GraphicsShow.moveOf(key, set[key])
		if CAM[key] then
			show, showUntil = key, clock + (if key == "carDistance" then 4.6 else 2.6) -- time for the car to go over the line
			if act.id ~= move or not act.held then
				act.play(move, true)
			end
		else
			show = nil
			act.held = false
			if key == "particles" and act.id == "poeira" and act.frame < 50 and not same then
				return -- he is already on his way down
			end
			act.play(move, false, if key == "capeQuality" then 16 else 12)
		end
		spun = 0
	end

	function self.reset()
		show = nil
		act.held = false
		if self.mode == "menu" then
			act.play("padrao")
		end
	end

	-- Touching him: each part has its own answer, and he only takes so much of it.
	function self.poke(part: string)
		if self.mode ~= "menu" then
			return
		end
		first = false
		if act.id == "bravo" and act.held then
			showUntil = clock + 1.6
			return
		elseif act.id ~= "parado" and act.frame < 12 then
			return
		end
		local kept = { clock }
		for _, t in taps do
			if clock - t < 6 then
				table.insert(kept, t)
			end
		end
		taps = kept
		show, spun = nil, 0
		local back = math.abs(near(act.state.yaw + spin + side)) > 105
		if #taps > 6 then
			taps = {}
			act.play("bravo", true)
			showUntil = clock + 2.8
			return
		end
		act.play(GraphicsShow.answer(part, back), false, if back then 20 elseif part == "H" then 5 else 12)
	end

	-- Dragging turns him, by degrees; he goes back by himself.
	function self.turn(by: number)
		if self.mode == "menu" then
			spun += by
			spinAt = clock
			first = false
		end
	end

	-- Where the pointer is from him, -1 to 1: he follows it with his eyes for a while.
	function self.watch(x: number, y: number)
		eye = Vector2.new(math.clamp(x, -1, 1), math.clamp(y, -1, 1))
		lookAt = clock
	end

	function self.leave()
		if self.mode == "menu" then
			self.mode, self.moved = "out", 0
			show, spun = nil, 0
			act.play("descer")
		end
	end

	-- True while the tip about touching him makes sense.
	function self.tip(): boolean
		return self.mode == "menu" and first and show == nil and act.id == "parado"
	end

	-- One frame. `busy`: a ruler is being dragged; `held`: the finger is turning him.
	function self.step(dt: number, area: Area, busy: boolean, held: boolean): Look
		local function toward(from: number, goal: number, rate: number): number
			return from + (goal - from) * (1 - math.exp(-dt * rate))
		end
		clock += dt
		self.moved += dt
		local moved, mode = self.moved, self.mode
		high = if mode == "in" then LOW * (1 - ease((moved - GraphicsShow.LAG) / GraphicsShow.RISE)) elseif mode == "out" then LOW * ease((moved - 0.55) / 1.7) else 0
		dim = toward(dim, if mode == "out" then ease(1 - (moved - 1.2) / 0.9) elseif mode == "menu" then 1 else ease(moved / 1.1), 8)
		if mode == "menu" then
			if (show or act.id == "bravo") and clock > showUntil and not busy then
				show = nil
				act.held = false
			end
			if act.id ~= "parado" or held then
				fidget = clock + 6 + rng:NextNumber() * 5
			elseif clock > fidget and not o.calm then
				local heavy = GraphicsConfig.weight(set) > 0.74
				act.play(if heavy and rng:NextNumber() < 0.6 then "cansado" elseif rng:NextNumber() < 0.5 then "gola" else "espiar", false, 20)
			end
			if spinAt > 0 and clock - spinAt > 3 and not held then
				spun, spinAt = 0, 0
			end
		end
		if math.abs(spun) > 360 and not held then
			local whole = (if spun > 0 then math.floor(spun / 360) else math.ceil(spun / 360)) * 360
			spin -= whole
			spun -= whole
		end
		spin = toward(spin, spun, if held then 18 else 5)

		act.step(if mode == "in" and moved < GraphicsShow.LAG then 0 else dt)
		local cape = act.id:sub(1, 4) == "capa"
		side = toward(side, if mode == "menu" and show == nil and not cape then TURN else 0, 3)
		local gape = if mode == "in" then ease(moved / 0.75) elseif mode == "out" then 1 - ease((moved - 2) / 0.7) else 1
		for _, d in doors do
			place(d.g, site * (if gape < 0.999 then CFrame.new(d.s * HOLE * (0.5 + gape), if gape > 0.001 then -0.62 else -0.17, 0) else HIDDEN))
		end

		-- the fan and its air
		local blowing = cape and act.frame > 6 and act.frame < DummyPlayer.len(act.id) - 74
		fanUp = math.clamp(fanUp + (if blowing then dt / 0.85 else -dt / 1.1), 0, 1)
		wind = toward(wind, if blowing then 1 else 0, if blowing then 2.6 else 2)
		local fanAt = site * CFrame.new(FAN.X, -7.4 * (1 - ease(fanUp)), FAN.Z)
		place(fan, if fanUp > 0 then fanAt else site * HIDDEN)
		self.blade = (self.blade or 0) - dt * 34 * wind
		place(rotor, if fanUp > 0 then fanAt * HEAD * CFrame.Angles(0, 0, self.blade) else site * HIDDEN)
		place(cover, if fanUp > 0 then site * HIDDEN else site)
		if wind > 0.05 then
			for i, m in mote do
				m.t += dt * 1.5
				if m.t > 1 then
					m.t -= 1
					m.x, m.y = rng:NextNumber(-2.2, 2.2), rng:NextNumber(-2, 2.2)
				end
				local along = m.t * 17
				local thin = math.sin(m.t * math.pi) * ease(wind * 1.6 - 0.5)
				local p = motes.parts[i]
				p.Size = Vector3.new(0.035, 0.035, m.l * 1.6)
				p.Transparency = 1 - 0.5 * thin
				p.CFrame = site * CFrame.new(FAN.X + WAY.X * along - WAY.Z * m.x, 4 + m.y, FAN.Z + WAY.Z * along + WAY.X * m.x) * CFrame.Angles(0, math.atan2(WAY.X, WAY.Z), 0)
			end
			self.airy = true
		elseif self.airy then
			self.airy = false
			for _, p in motes.parts do
				p.Transparency = 1
			end
		end
		place(lift, site * CFrame.new(0, high, 0))

		-- body
		yaw = math.rad(act.state.yaw + spin + side)
		local root = site * CFrame.new(0, 3 + high + act.state.up, 0) * CFrame.Angles(0, yaw, 0)
		local places = GraphicsShow.places(act.state.pose, root)
		local free = act.state.idle
		local facing = math.abs(near(act.state.yaw + spin + side)) < 70
		local on = if clock - lookAt < 3 and facing then free else 0
		gaze = Vector2.new(
			toward(gaze.X, math.clamp(eye.X * on - (if facing then side / 32 * free else 0), -1.3, 1.3), 5),
			toward(gaze.Y, eye.Y * on, 5)
		)
		if gaze.Magnitude > 0.002 then
			local neck = CFrame.new((places.T * CFrame.new(0, 1, 0)).Position)
			local turn = neck * site.Rotation * CFrame.Angles(0, math.rad(gaze.X * 32), 0) * CFrame.Angles(math.rad(gaze.Y * 16), 0, 0) * site.Rotation:Inverse() * neck:Inverse()
			places.H = turn * places.H
		end
		local e = act.state.eyes
		local face = table.clone(e)
		face.open = e.open * (if e.open > 0.4 then act.state.blink else 1)
		face.x, face.y = e.x + gaze.X * 0.9, e.y + gaze.Y * 0.9
		body.face(face)
		body.place(places)

		-- the air comes from his front and from one side, so the cape shows from wherever he is seen
		local gust = 9 + 4 * math.sin(clock * 1.1) + 2 * math.sin(clock * 2.7)
		local a = yaw + 0.95 + 0.4 * math.sin(clock * 0.5)
		local blast = 40 + 8 * math.sin(clock * 3.1) + 5 * math.sin(clock * 7.7)
		air = Vector3.new(math.sin(a) * gust, 0, math.cos(a) * gust):Lerp(WAY * blast, wind)
		if not self.dressed then
			self.dressed = true
			body.settle(places)
		end
		body.flow(dt, places, site:VectorToWorldSpace(air), site.Y + high + 0.05, set.capeQuality)
		if shaded ~= set.shadows then
			shaded = set.shadows
			body.shade(set.shadows)
		end
		for _, b in bits do
			b.t += dt
			local left = if b.t < b.life then math.clamp((b.life - b.t) * 4, 0, 1) else 0
			if left > 0 then
				b.v += Vector3.new(0, -32 * dt, 0)
				b.p += b.v * dt
				b.r += b.w * dt
				if b.p.Y < b.s / 2 then
					b.p = Vector3.new(b.p.X, b.s / 2, b.p.Z)
					b.v = Vector3.new(b.v.X * 0.5, b.v.Y * -0.25, b.v.Z * 0.5)
					b.w *= 0.4
				end
				b.part.CFrame = site * CFrame.new(b.p) * CFrame.Angles(b.r, b.r, 0)
				b.part.Transparency = 1 - left
			elseif b.part.Transparency < 1 then
				b.part.Transparency = 1
			end
		end

		-- the avenue lights up from here to the end, and goes dark again
		seen = toward(seen, if show then 1530 else 0, if show then 3.4 else 5) -- the map is always whole
		-- the sign over the road goes to the chosen distance, and with it the last car and the last person
		reach = if show == "drawDistance" then toward(reach, set.drawDistance, 5) else set.drawDistance
		road.set(if show == "drawDistance" then 1000 else set.carDistance, if seen > 14 then seen else 0)
		road.crowd(if o.calm then 0 else dt, if show == "drawDistance" and seen > 14 then reach else nil, set.drawDistance)
		road.mark(show == "carDistance")
		road.traffic(dt, show == "carDistance" and not o.calm, set.carDistance, seen)
		for _, l in lamps do
			l.light.Brightness = l.power * dim
		end

		-- camera
		local far = GraphicsShow.far(area)
		local c = CAM[show or "base"]
		local wide = if show then math.min(1, area.aw / area.h * 720 / 680) else 1
		local zoom = far * (if cape then 1.1 else 1)
		at = at:Lerp(Vector3.new(c[1].X * zoom * wide, (c[1].Y - 2.75) * zoom + 2.75, c[1].Z * zoom), 1 - math.exp(-dt * 2.9))
		to = to:Lerp(Vector3.new(c[2].X * wide, c[2].Y + (if show then (wide - 1) * 13 else act.state.up * 0.45), c[2].Z), 1 - math.exp(-dt * 2.9))
		shake = math.max(0, shake - dt * 3)
		local jolt = if o.calm then 0 else math.sin(clock * 55) * 0.07 * shake * shake
		return { cf = site * GraphicsShow.camera(at + Vector3.new(0, jolt, 0), to, area), light = dim * (if show then 0.6 else 1) }
	end

	function self.showing(): string?
		return show
	end

	function self.destroy()
		road.destroy()
		folder:Destroy()
	end

	return self
end

return GraphicsShow

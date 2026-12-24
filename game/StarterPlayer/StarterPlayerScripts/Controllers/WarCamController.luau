--!strict
-- "Guerra bot": films the bots' fights live, from the test menu. The server says whom to watch (WarCamService, player
-- attributes BotWar and War); WarShots says how; this module looks for a clear view, cuts and holds the camera.
-- A take ends when its time is up, when a wall gets in the way, when a hard blow asks for a closer look, when the fight
-- changes or when a building near it starts to fall. The own body stands still meanwhile and the bots ignore it.
-- Ways out: the "Sair" button, X, B on a gamepad, or the test menu's key (F2).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = Shared:WaitForChild("Combat")
local CombatVfx = require(Combat:WaitForChild("CombatVfx"))
local RigAnimator = require(Combat:WaitForChild("RigAnimator"))
local WarShots = require(Combat:WaitForChild("WarShots"))
local HeroData = require(Shared:WaitForChild("Config"):WaitForChild("HeroData")) :: any
local VariantData = require(Shared:WaitForChild("Config"):WaitForChild("VariantData")) :: any
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local Quality = require(Shared:WaitForChild("Util"):WaitForChild("Quality"))
local Cover = require(Shared:WaitForChild("Ui"):WaitForChild("Cover"))
local Kit = require(Shared:WaitForChild("Ui"):WaitForChild("Kit"))
local Motion = require(Shared:WaitForChild("Ui"):WaitForChild("Motion"))
local Theme = require(Shared:WaitForChild("Ui"):WaitForChild("Theme"))
local MovementController = require(script.Parent:WaitForChild("MovementController"))

local player = Players.LocalPlayer
local C = Theme.color

local WarCamController = {}

local STEP = "HvVBotWar"
local KEYS = "HvVBotWarKeys"
local BLOCKED = 0.2 -- seconds behind a wall before it cuts
local CUT_ON_HIT = 1.5 -- a take has shown at least this much before a blow may cut it
local FALL_NEAR = 260 -- studs: a building this close to the fight is part of it
local CONTROLS = 3.5 -- seconds the buttons stay after the last touch
local WAIT = 1.6 -- how long a new fight may take to be loaded before it is shown anyway
local BLACK = Color3.fromRGB(5, 7, 6)

type Fighter = { name: string, model: Model?, root: BasePart?, humanoid: Humanoid?, subject: WarShots.Subject? }
export type Take = {
	scene: WarShots.Scene?,
	fighters: { Fighter },
	shot: WarShots.Shot?,
	t: number, -- into the take
	side: number,
	last: string?,
	before: string?,
	pull: number, -- 1 = where the take wants it; less when a wall is behind it
	blocked: number,
	hitAt: number, -- seconds since a hard blow
	hitWho: Model?,
	fall: { min: Vector3, max: Vector3, age: number }?,
	cut: boolean, -- wants another take now
	rng: Random,
}

local running: { stop: () -> () }? = nil
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

-- People, cars and effects never count as something in the way: only the city does.
function WarCamController.look()
	local list: { Instance } = {}
	for model in RigAnimator.tracked() do
		table.insert(list, model)
	end
	for _, name in { "CityDynamic", "ClientTraffic", "ClientCars", "ClientPedestrians", "BuildingFx", "CombatEffects", "ClientDebris" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(list, folder)
		end
	end
	params.FilterDescendantsInstances = list
end

-- How much of the way from `from` to `to` is free, 0..1.
local function free(from: Vector3, to: Vector3): number
	local way = to - from
	if way.Magnitude < 0.1 then
		return 1
	end
	local hit = Workspace:Raycast(from, way, params)
	return if hit then hit.Distance / way.Magnitude else 1
end

-- "a|b" -> who they are (pure; tested).
function WarCamController.names(war: any): { string }
	return if type(war) == "string" and war ~= "" then string.split(war, "|") else {}
end

function WarCamController.newTake(war: any, rng: Random): Take
	local fighters = {}
	for i, name in WarCamController.names(war) do
		if i <= 2 then
			table.insert(fighters, { name = name })
		end
	end
	return {
		scene = nil, fighters = fighters, shot = nil, t = 0, side = if rng:NextNumber() < 0.5 then 1 else -1, last = nil, before = nil,
		pull = 1, blocked = 0, hitAt = math.huge, hitWho = nil, fall = nil, cut = false, rng = rng,
	}
end

local function find(f: Fighter): boolean
	if f.root and f.root.Parent and f.model and f.model.Parent == Workspace then
		return true
	end
	local model = Workspace:FindFirstChild(f.name)
	local root = model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if model and root and model:IsA("Model") then
		f.model, f.root, f.humanoid = model, root, model:FindFirstChildOfClass("Humanoid")
		return true
	end
	return false
end

-- Is everybody of this take on this machine already (the city streams)?
function WarCamController.ready(k: Take): boolean
	for _, f in k.fighters do
		if not find(f) then
			return false
		end
	end
	return #k.fighters > 0
end

-- Where the two are now. False with nobody to film.
function WarCamController.watch(k: Take, dt: number, aspect: number): boolean
	for _, f in k.fighters do
		if not find(f) then
			continue -- fell or not here yet: the last place it was at
		end
		local root = f.root :: BasePart
		local pos, look = root.Position, root.CFrame.LookVector
		local s = f.subject
		if s == nil then
			local h = Vector3.new(look.X, 0, look.Z)
			f.subject = { pos = pos, vel = root.AssemblyLinearVelocity, heading = if h.Magnitude > 0.05 then h.Unit else Vector3.zAxis }
		else
			if (s.pos - pos).Magnitude > 60 then
				k.cut = true
			end
			WarShots.follow(s, pos, look, math.min(dt, 0.05))
		end
	end
	local a, b = k.fighters[1] and k.fighters[1].subject, k.fighters[2] and k.fighters[2].subject
	a, b = a or b, if a then b else nil
	if a == nil then
		return false
	end
	local gap = if b then Vector3.new(b.pos.X - a.pos.X, 0, b.pos.Z - a.pos.Z) else a.heading * 5
	local scene = k.scene
	if scene == nil then
		k.scene = { a = a, b = b, line = if gap.Magnitude > 0.5 then gap.Unit else a.heading, aspect = aspect }
	else
		scene.a, scene.b, scene.aspect = a, b, aspect
		if gap.Magnitude > 2.5 then -- on top of each other: the old line will do
			scene.line = WarShots.turn(scene.line, gap.Unit, math.min(dt, 0.05), 2.2)
		end
	end
	return true
end

local function centre(p: Vector3): Vector3
	return p + Vector3.new(0, 1, 0)
end

-- Would this take see what it is about, now and in a moment?
local function clear(s: WarShots.Scene, shot: WarShots.Shot): boolean
	local lead = if shot.lead == "b" and s.b then s.b else s.a
	local other = if shot.lead == "b" then s.a else s.b
	for _, t in if WarShots.STILL[shot.kind] then { 0 } else { 0, shot.seconds * 0.6 } do
		local eye = WarShots.frame(shot, s, t)
		if shot.kind == "fall" then
			local box = shot.box :: any
			return free(eye, (box.min + box.max) / 2) > 0.45
		end
		if free(centre(lead.pos), eye) < 1 then
			return false
		end
		if WarShots.PAIR[shot.kind] and other and free(centre(other.pos), eye) < 1 then
			return false
		end
	end
	if shot.kind == "flyby" then -- and see it come: from where it is now
		return free(shot.at :: Vector3, centre(lead.pos + lead.vel * 0.6)) == 1
	end
	return true
end

-- The next take: the first of the deck with a clear view, on the side of the line the camera is on; then on the other.
function WarCamController.choose(k: Take): WarShots.Shot
	local s = k.scene :: WarShots.Scene
	WarCamController.look()
	local function take(shot: WarShots.Shot): WarShots.Shot
		k.before, k.last, k.shot = k.last, shot.kind, shot
		k.t, k.blocked, k.pull, k.cut, k.side = 0, 0, 1, false, shot.side
		return shot
	end
	local fall = k.fall
	if fall then
		k.fall = nil
		local shot = WarShots.new("fall", s, k.side, "a", k.rng, fall)
		if fall.age < 1 and clear(s, shot) then
			return take(shot)
		end
	end
	local b = s.b
	local dist = if b then (b.pos - s.a.pos).Magnitude else math.huge
	local quick = if b and b.vel.Magnitude > s.a.vel.Magnitude then "b" else "a"
	local deck = WarShots.deck({
		dist = dist, speed = math.max(s.a.vel.Magnitude, if b then b.vel.Magnitude else 0), hit = k.hitAt, last = k.last, before = k.before,
	}, k.rng)
	local struck = if b and k.fighters[2] and k.fighters[2].model == k.hitWho then "b" else "a"
	for _, side in { k.side, -k.side } do
		for _, kind in deck do
			local lead = if kind == "close" then struck elseif kind == "shoulder" then (if b and k.rng:NextNumber() < 0.5 then "b" else "a") else quick
			local shot = WarShots.new(kind, s, side, lead, k.rng)
			if clear(s, shot) then
				return take(shot)
			end
		end
	end
	return take(WarShots.new(if dist < WarShots.FAR then "above" else "hunt", s, k.side, quick, k.rng))
end

-- One frame: is it time to cut, and where is the camera? Returns eye, target, lens, and whether this is the first frame
-- of a take.
function WarCamController.step(k: Take, dt: number): (Vector3, Vector3, number, boolean)
	k.t += dt
	k.hitAt += dt
	if k.fall then
		k.fall.age += dt
	end
	local shot = k.shot
	local new = shot == nil or k.cut or k.t >= shot.seconds or k.blocked > BLOCKED or (k.fall ~= nil and shot.kind ~= "fall")
	if new then
		shot = WarCamController.choose(k)
	end
	local s = k.scene :: WarShots.Scene
	local now = shot :: WarShots.Shot
	local eye, target, fov = WarShots.frame(now, s, k.t)
	local function open(): number
		if now.kind == "fall" then
			return 1
		end
		return free(centre((if now.lead == "b" and s.b then s.b else s.a).pos), eye)
	end
	local way = open()
	if not new and way < 0.75 * k.pull and k.t > 0.5 and not WarShots.STILL[now.kind] then
		-- something big came in between: a cut looks better than the camera being thrown forward
		new = true
		now = WarCamController.choose(k)
		eye, target, fov = WarShots.frame(now, s, k.t)
		way = open()
	end
	if WarShots.STILL[now.kind] then
		k.blocked = if way < 1 then k.blocked + dt else math.max(k.blocked - dt, 0)
	else
		-- a wall behind the camera: it comes closer in front of it, and goes back slowly
		local from = centre((if now.lead == "b" and s.b then s.b else s.a).pos)
		local long = math.max((eye - from).Magnitude, 0.1)
		local want = if way < 1 then math.clamp((way * long - 1) / long, 0.12, 1) else 1
		k.pull += (want - k.pull) * (if new then 1 else 1 - math.exp(-dt * (if want < k.pull then 18 else 2)))
		eye = from:Lerp(eye, k.pull)
		k.blocked = if want < 0.5 then k.blocked + dt else math.max(k.blocked - dt, 0)
	end
	-- never in the ground
	local floor = Workspace:Raycast(eye + Vector3.new(0, 2.5, 0), Vector3.new(0, -3.4, 0), params)
	if floor then
		eye = Vector3.new(eye.X, floor.Position.Y + 0.9, eye.Z)
	end
	return eye, target, fov, new
end

-- What the fights tell the camera: a hard blow on somebody in the picture, or a building coming down.
function WarCamController.onHit(k: Take, p: any)
	if type(p) ~= "table" or (p.heavy ~= true and p.broke ~= true) or p.dodged then
		return
	end
	for _, f in k.fighters do
		if f.model ~= nil and f.model == p.victim then
			k.hitAt, k.hitWho = 0, f.model
			local shot = k.shot
			if shot and shot.kind ~= "fall" and shot.kind ~= "close" and k.t > CUT_ON_HIT and k.rng:NextNumber() < 0.6 then
				k.cut = true
			end
		end
	end
end

function WarCamController.onCollapse(k: Take, p: any)
	local s = k.scene
	if s and type(p) == "table" and typeof(p.min) == "Vector3" and typeof(p.max) == "Vector3" then
		local c = (p.min + p.max) / 2
		if (Vector3.new(c.X, s.a.pos.Y, c.Z) - s.a.pos).Magnitude < FALL_NEAR then
			k.fall = { min = p.min, max = p.max, age = 0 }
		end
	end
end

-- The picture around it ------------------------------------------------------------------------------------------

local function defOf(f: Fighter?): (any, boolean)
	local model = f and f.model
	local id = model and model:GetAttribute("CharacterId")
	local variant = model ~= nil and model:GetAttribute("Kind") == "Variant"
	if type(id) ~= "string" then
		return nil, false
	end
	return if variant then VariantData[id] else HeroData[id], variant
end

export type Panel = { caption: Frame, controls: Frame, bars: { Frame } }

-- The bars, who is fighting, and the buttons (also drawn by the pictures and tests).
function WarCamController.draw(gui: Instance, view: Kit.View, tap: (string) -> ()): Panel
	local old = gui:FindFirstChild("Stage")
	if old then
		old:Destroy()
	end
	local bars = {}
	local h = Kit.by(view, 0.075, 0.06, 0.09)
	for i = 0, 1 do
		local bar = gui:FindFirstChild(`Bar{i}`) :: Frame?
		if bar == nil then
			local f = Instance.new("Frame")
			f.Name = `Bar{i}`
			f.BorderSizePixel = 0
			f.BackgroundColor3 = BLACK
			f.AnchorPoint = Vector2.new(0, i)
			f.Parent = gui
			bar = f
		end
		local f = bar :: Frame
		f.Position = UDim2.new(0, -Kit.BLEED, i, if i == 0 then -Kit.BLEED else Kit.BLEED)
		f.Size = UDim2.new(1, Kit.BLEED * 2, h, Kit.BLEED)
		table.insert(bars, f)
	end
	local root = Kit.root(gui, view, "Stage")
	local foot = view.h * (1 - h)
	local edge = Kit.by(view, 28, 16, 14)
	local names = { { "Angle", "Outro ângulo" }, { "Next", "Outra briga" }, { "Leave", "Sair" } }
	local gap = 8
	local w = Kit.by(view, 128, 112, (view.w - edge * 2 - gap * 2) / 3)
	local total = w * 3 + gap * 2
	local controls = Kit.box(root, "Controls", view.w - edge - total, foot - Kit.by(view, 16, 10, 14) - 44, total, 44)
	for i, n in names do
		Kit.button(controls, n[1], n[2], (i - 1) * (w + gap), 0, w, 44, "plain", function()
			tap(n[1])
		end)
	end
	local px = Kit.by(view, 26, 20, 22)
	local ch = px + 8
	local caption = Kit.box(root, "Caption", edge, foot - Kit.by(view, 18, 14, 14) - ch - (if view.device == "port" then 58 else 0), view.w * (if view.device == "port" then 0.92 else 0.5), ch)
	return { caption = caption, controls = controls, bars = bars }
end

-- "Fulgor contra Calvo", each name with the line of its team.
function WarCamController.caption(p: Panel, view: Kit.View, fighters: { Fighter })
	p.caption:ClearAllChildren()
	local px = Kit.by(view, 26, 20, 22)
	local x = 0
	local shown = 0
	for i = 1, 2 do
		local def, variant = defOf(fighters[i])
		if def then
			if shown > 0 then
				local v = Kit.text(p.caption, "Versus", "contra", x, 0, 80, px + 8, { px = math.floor(px * 0.72), color = C.cream })
				v.TextStrokeTransparency = 0.6
				x += v.TextBounds.X + 12
			end
			shown += 1
			Kit.box(p.caption, `Line{i}`, x, 5, 6, px - 2, if variant then C.variant else C.hero)
			local l = Kit.text(p.caption, `Name{i}`, def.name, x + 14, 0, 240, px + 8, { px = px, bold = true })
			l.TextStrokeTransparency = 0.6 -- over the picture itself, with no box behind it
			x += 14 + l.TextBounds.X + 12
		end
	end
	if shown == 0 then
		local l = Kit.text(p.caption, "Nobody", "Nenhum bot na cidade", 0, 0, 320, px + 8, { px = px, bold = true })
		l.TextStrokeTransparency = 0.6
	end
end

local function ask(action: string, ...: any)
	Net.get("Debug"):FireServer(action, ...)
end

-- Asks the server to end it (the attribute goes and close() runs).
function WarCamController.leave()
	ask("BotWar", false)
end

function WarCamController.on(): boolean
	return running ~= nil
end

local SINK = {
	Enum.KeyCode.Q, Enum.KeyCode.E, Enum.KeyCode.R, Enum.KeyCode.G, Enum.KeyCode.F, Enum.KeyCode.V, Enum.KeyCode.T, Enum.KeyCode.X, Enum.KeyCode.Space,
	Enum.KeyCode.LeftControl, Enum.KeyCode.RightControl, Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift,
	Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1,
	Enum.KeyCode.ButtonL2, Enum.KeyCode.ButtonR2, Enum.KeyCode.DPadUp, Enum.KeyCode.DPadRight, Enum.UserInputType.MouseButton1,
} :: { any }
local ANGLE: { [any]: boolean } = { [Enum.KeyCode.Space] = true, [Enum.KeyCode.ButtonA] = true, [Enum.KeyCode.Q] = true }
local NEXT: { [any]: boolean } = { [Enum.KeyCode.E] = true, [Enum.KeyCode.ButtonR1] = true }
local LEAVE: { [any]: boolean } = { [Enum.KeyCode.X] = true, [Enum.KeyCode.ButtonB] = true }

function WarCamController.open()
	if running then
		return
	end
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	MovementController.setLocked(false)
	Cover.set("botWar", true)
	local oldFov = camera.FieldOfView
	local calm = Motion.reduced()
	local gui = Kit.screen("BotWar", 40)
	local view = Kit.now(gui)
	local rng = Random.new()
	local k = WarCamController.newTake(player:GetAttribute("War"), rng)
	local coming: Take? = nil
	local waited = 0
	local touchedAt = os.clock() + 2 -- longer the first time
	local panel: Panel
	local conns: { RBXScriptConnection } = {}
	local clock = 0

	local black = Instance.new("Frame")
	black.Name = "Black"
	Kit.bleed(black)
	black.BorderSizePixel = 0
	black.BackgroundColor3 = BLACK
	black.ZIndex = 5
	black.Parent = gui

	local lensFx: DepthOfFieldEffect? = nil
	if not calm and Quality.pick(false, false, true) then
		local d = Instance.new("DepthOfFieldEffect")
		d.Name = "BotWarLens"
		d.NearIntensity, d.FarIntensity = 0, 0
		d.Parent = camera
		lensFx = d
	end

	-- the names over the heads do not belong in the picture
	local named: { Humanoid }, before: { number } = {}, {}
	local function hush()
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if h and named[1] ~= h then
			named, before = { h }, { h.NameDisplayDistance, h.HealthDisplayDistance }
			h.NameDisplayDistance, h.HealthDisplayDistance = 0, 0
		end
	end

	local function act(what: string)
		touchedAt = math.max(touchedAt, os.clock())
		if what == "Angle" then
			k.cut = true
		elseif what == "Next" then
			ask("BotWarNext")
		else
			WarCamController.leave()
		end
	end
	local function draw()
		view = Kit.now(gui)
		panel = WarCamController.draw(gui, view, act)
		WarCamController.caption(panel, view, k.fighters)
	end
	draw()

	local function finish()
		if running == nil then
			return
		end
		running = nil
		RunService:UnbindFromRenderStep(STEP)
		ContextActionService:UnbindAction(KEYS)
		for _, c in conns do
			c:Disconnect()
		end
		if lensFx then
			lensFx:Destroy()
		end
		if named[1] and named[1].Parent then
			named[1].NameDisplayDistance, named[1].HealthDisplayDistance = before[1], before[2]
		end
		camera.FieldOfView = oldFov
		Cover.giveBackCamera()
		-- the city around the own body may have to come back first
		for _, name in { "Stage", "Bar0", "Bar1" } do
			local f = gui:FindFirstChild(name)
			if f then
				f:Destroy()
			end
		end
		black.BackgroundTransparency = 0
		black.Visible = true
		task.spawn(function()
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				pcall(function()
					(player :: any):RequestStreamAroundAsync(root.Position, 3)
				end)
			end
			Cover.set("botWar", false)
			Motion.to(black, 0.3, { BackgroundTransparency = 1 }, nil, nil, function()
				gui:Destroy()
			end)
		end)
	end
	running = { stop = finish }

	table.insert(conns, player:GetAttributeChangedSignal("War"):Connect(function()
		coming, waited = WarCamController.newTake(player:GetAttribute("War"), rng), 0
	end))
	table.insert(conns, camera:GetPropertyChangedSignal("ViewportSize"):Connect(draw))
	table.insert(conns, Net.get("CombatFx").OnClientEvent:Connect(function(kind: string, p: any)
		if kind == "Hit" then
			WarCamController.onHit(k, p)
		end
	end))
	table.insert(conns, Net.get("CityEvent").OnClientEvent:Connect(function(kind: string, p: any)
		if kind == "Collapse" then
			WarCamController.onCollapse(k, p)
		end
	end))
	table.insert(conns, UserInputService.InputChanged:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseMovement and input.Delta.Magnitude > 1 then
			touchedAt = math.max(touchedAt, os.clock())
		end
	end))
	table.insert(conns, UserInputService.InputBegan:Connect(function()
		touchedAt = math.max(touchedAt, os.clock())
	end))
	-- none of the fight's keys reach the body that stands still
	ContextActionService:BindActionAtPriority(KEYS, function(_, inputState, input)
		if inputState == Enum.UserInputState.Begin then
			local key = input.KeyCode
			if ANGLE[key] then
				act("Angle")
			elseif NEXT[key] then
				act("Next")
			elseif LEAVE[key] then
				act("Leave")
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, 3000, table.unpack(SINK))

	local shownControls = true
	local lensNow = 60
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Last.Value + 5, function(dt: number)
		local cam = Workspace.CurrentCamera
		if cam == nil then
			return
		end
		clock += dt
		hush()
		if cam.CameraType ~= Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Scriptable -- a new body gives it back
		end
		if coming then
			waited += dt
			if WarCamController.ready(coming) or waited > WAIT then
				if #coming.fighters > 0 or #k.fighters == 0 or waited > WAIT then
					k, coming = coming, nil
					WarCamController.caption(panel, view, k.fighters)
				end
			end
		end
		local wanted = os.clock() - touchedAt < CONTROLS
		if wanted ~= shownControls then
			shownControls = wanted
			panel.controls.Visible = wanted
		end
		local v = cam.ViewportSize
		if not WarCamController.watch(k, dt, v.X / math.max(v.Y, 1)) then
			return -- nobody on this machine yet: the last picture (or the black one) stays
		end
		local eye, target, fov, new = WarCamController.step(k, dt)
		if (target - eye).Magnitude < 0.05 then
			return
		end
		lensNow = if new then fov else lensNow + (fov - lensNow) * (1 - math.exp(-dt * 6))
		local cf = CFrame.lookAt(eye, target)
		if not calm then -- a hand holds it: slow, a fraction of a degree
			local sway = math.min(lensNow / 60, 1) * 0.45
			cf *= CFrame.Angles(math.rad(math.noise(clock * 0.4, 1.7) * sway), math.rad(math.noise(clock * 0.33, 8.3) * sway), math.rad(math.noise(clock * 0.27, 4.1) * sway * 0.6))
			cf *= CombatVfx.shakeNow(lensNow / 70)
		end
		cam.CFrame, cam.FieldOfView = cf, lensNow
		if lensFx then
			local kind = (k.shot :: WarShots.Shot).kind
			local soft = if kind == "close" or kind == "shoulder" or kind == "long" or kind == "hunt" then 0.24 else 0
			lensFx.FarIntensity = soft
			lensFx.FocusDistance = (target - eye).Magnitude
			lensFx.InFocusRadius = 16 + (target - eye).Magnitude * 0.25
		end
		if black.Visible then
			black.BackgroundTransparency += dt / 0.35
			if black.BackgroundTransparency >= 1 then
				black.Visible = false
			end
		end
	end)
end

function WarCamController.close()
	if running then
		running.stop()
	end
end

function WarCamController.start()
	local function sync()
		if player:GetAttribute("BotWar") == true then
			WarCamController.open()
		else
			WarCamController.close()
		end
	end
	player:GetAttributeChangedSignal("BotWar"):Connect(sync)
	sync()
end

return WarCamController

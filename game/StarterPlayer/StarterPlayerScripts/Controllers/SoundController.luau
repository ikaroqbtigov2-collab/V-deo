--!strict
-- What this player hears. It listens to the same events the other controllers draw, and to the state of the
-- characters and cars around the camera; SoundData says how each sound is, SoundKit plays it.
--   once a frame    steps, wind, held powers, engines and tyres (only what is near)
--   four times a second   music, the city's or the station's background, fire, horns, the train, the countdown
-- The own punch, dash and Impulso sound at the press (CombatController, FlightController), so they are skipped here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local SoundKit = require(Shared:WaitForChild("Audio"):WaitForChild("SoundKit"))
local SoundRules = require(Shared:WaitForChild("Audio"):WaitForChild("SoundRules"))
local TrainTimeline = require(Shared:WaitForChild("Lobby"):WaitForChild("TrainTimeline"))
local RigAnimator = require(Shared:WaitForChild("Combat"):WaitForChild("RigAnimator"))
local Teams = require(Shared:WaitForChild("Combat"):WaitForChild("Teams"))
local Motion = require(Shared:WaitForChild("Ui"):WaitForChild("Motion"))
local DriveConfig = require(Config:WaitForChild("DriveConfig"))
local DEEP = { van = 0.9, truck = 0.72, bus = 0.68 } :: { [string]: number } -- the engine against a car's
local SettingsController = require(script.Parent:WaitForChild("SettingsController"))
local BuildingFxController = require(script.Parent:WaitForChild("BuildingFxController")) :: any

local player = Players.LocalPlayer
local SoundController = {}

local LISTEN = 150 -- studs around the camera where characters and cars make sound
local MAX_ENGINES = 4
local LOBBY = TrainTimeline.LOBBY_ORIGIN
local LOBBY_SIZE = 420 -- studs around the lobby's middle that still are the lobby
local CHIME_LEAD = 0.5 -- seconds between the chime and the doors

-- What the hands hold open -> its loop.
local CHANNEL_LOOP: { [string]: string } = {
	Beam = "Beam", Solar = "Beam", Thrust = "Beam",
	Hold = "MetalHold", Ball = "MetalHold", Ride = "MetalHold",
}

type Walker = { walked: number, air: boolean, fall: number, channel: string?, loop: SoundKit.Loop? }
type Car = { engine: SoundKit.Loop, skid: SoundKit.Loop?, seen: boolean }

local walkers: { [Model]: Walker } = {}
local cars: { [Model]: Car } = {}
local music: SoundKit.Loop? = nil
local backs: { [string]: SoundKit.Loop } = {} -- background loops made so far
local wind: SoundKit.Loop
local trainT = -1
local hornAt = 0
local beeped = -1
local credits = -1

local function rootOf(model: Instance?): BasePart?
	if typeof(model) ~= "Instance" then
		return nil
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function positionOf(p: any): Vector3?
	if typeof(p.pos) == "Vector3" then
		return p.pos
	end
	local root = rootOf(p.who)
	return if root then root.Position else nil
end

local function inCity(ear: Vector3): boolean
	return (ear - LOBBY.Position).Magnitude > LOBBY_SIZE
end

-- Fights --------------------------------------------------------------------------------------------

local function onAbility(p: any)
	local at = positionOf(p)
	if at == nil then
		return
	end
	local kind = p.kind
	task.delay(if p.echo then 0 else math.clamp(tonumber(p.windup) or 0.1, 0, 2), function()
		local root = rootOf(p.who)
		local where = if p.echo or root == nil then at else root.Position
		if kind == "area" then
			SoundKit.play("Slam", where)
		elseif kind == "dash" then
			SoundKit.play("Impulse", where)
		elseif kind == "projectile" then
			SoundKit.play("Bolt", where)
		elseif kind == "pull" then
			SoundKit.play("SwingHeavy", where)
		end
	end)
end

function SoundController.onFx(kind: string, p: any)
	if type(p) ~= "table" then
		return
	end
	local mine = p.who ~= nil and p.who == player.Character
	if kind == "Swing" then
		local at = positionOf(p)
		if at and not mine then
			SoundKit.play(if p.step == 4 then "SwingHeavy" else "Swing", at)
		end
	elseif kind == "Hit" then
		local at = if typeof(p.pos) == "Vector3" then p.pos else nil
		if at == nil or p.tick or p.kept then
			return
		end
		SoundKit.play(if p.dodged then "Dodge" elseif p.broke then "GuardBreak" elseif p.blocked then "Block" elseif p.heavy then "HitHeavy" else "Hit", at)
	elseif kind == "Ability" then
		onAbility(p)
	elseif kind == "Impact" then
		local at = positionOf(p)
		if at then
			SoundKit.play(if (tonumber(p.size) or 0) > 3 then "Blast" else "Hit", at)
		end
	elseif kind == "Dash" or kind == "Impulse" then
		local at = positionOf(p)
		if at and not mine then
			SoundKit.play(kind, at)
		end
	elseif kind == "Fly" then
		local at = positionOf(p)
		if at and p.on == true then
			SoundKit.play("TakeOff", at)
		end
	elseif kind == "Shot" then
		local at = if typeof(p.from) == "Vector3" then p.from else positionOf(p)
		if at and not (p.style == "rubble" and (tonumber(p.size) or 0) < 3) then
			SoundKit.play(if p.style == "rubble" then "SwingHeavy" else "Bolt", at)
		end
	elseif kind == "Blast" or kind == "SkyfallHit" then
		local at = positionOf(p)
		if at then
			SoundKit.play(if kind == "Blast" then "Blast" else "Collapse", at)
		end
	elseif kind == "Overheat" then
		local at = positionOf(p)
		if at then
			SoundKit.play("Overheat", at)
		end
	elseif kind == "Metal" or kind == "Mount" or kind == "CarGrab" then
		local at = positionOf(p)
		if at then
			SoundKit.play("MetalCatch", at)
		end
	elseif kind == "CarThrow" then
		local at = positionOf(p)
		if at then
			SoundKit.play("MetalThrow", at)
		end
	elseif kind == "CarBroken" then
		local at = positionOf(p)
		if at then
			SoundKit.play("CarExplode", at)
		end
	elseif kind == "LiftAsk" and p.pilot == player.Character then
		SoundKit.play("Confirm")
	elseif kind == "LiftOffer" and p.to == player.Character then
		SoundKit.play("Confirm")
	end
end

-- The city breaking ---------------------------------------------------------------------------------

function SoundController.onCity(kind: string, p: any)
	if type(p) ~= "table" then
		return
	end
	if kind == "Breaks" then
		for name, at in SoundRules.breaks(p.list, SoundKit.ear()) do
			SoundKit.play(name, at)
		end
	elseif typeof(p.min) == "Vector3" and typeof(p.max) == "Vector3" then
		local middle = (p.min + p.max) / 2
		if kind == "Collapse" then
			SoundKit.play("Collapse", middle)
		elseif kind == "Uproot" then
			SoundKit.play("Rumble", middle)
		end
	elseif kind == "Fire" and p.flames and type(p.points) == "table" and typeof(p.points[1]) == "Vector3" then
		SoundKit.play("FireStart", p.points[1])
	end
end

-- Match and interface -------------------------------------------------------------------------------

function SoundController.onMatch(kind: string, p: any)
	if type(p) ~= "table" then
		return
	end
	if kind == "Phase" and p.phase == "Match" then
		local wait = (tonumber(p.starts) or 0) - Workspace:GetServerTimeNow() -- after the arrival of the variants
		if wait > 0.05 and wait < 30 then
			task.delay(wait, SoundKit.play, "MatchStart")
		else
			SoundKit.play("MatchStart")
		end
	elseif kind == "Result" then
		local team = player:GetAttribute("Team")
		local won = if team == "Variant" then p.winner == "Variant" else p.winner == "Hero"
		SoundKit.play(if won then "Victory" else "Defeat")
	end
end

local function onNotify(kind: string)
	if kind == "Elimination" then
		SoundKit.play("Out")
	elseif kind == "Warning" then
		SoundKit.play("Error")
	elseif kind == "Reward" then
		SoundKit.play("Confirm")
	end
end

local function onShop(snapshot: any, result: any)
	local now = if type(snapshot) == "table" then tonumber(snapshot.credits) else nil
	if type(result) == "table" then
		if not result.ok then
			SoundKit.play("Error")
		elseif now and credits >= 0 and now < credits then
			SoundKit.play("Buy")
		else
			SoundKit.play("Confirm")
		end
	end
	credits = now or credits
end

-- Bodies: steps, landing, held powers ---------------------------------------------------------------

local function forget(model: Model)
	local w = walkers[model]
	if w and w.loop then
		SoundKit.finish(w.loop, 0.2)
	end
	walkers[model] = nil
end

local function stepWalker(model: Model, w: Walker, root: BasePart, dt: number)
	local v = root.AssemblyLinearVelocity
	local busy = model:GetAttribute("Driving") or model:GetAttribute("Flying") or model:GetAttribute("Lifted") or model:GetAttribute("Emote")
	local onFoot = not busy and math.abs(v.Y) < 4
	if onFoot then
		if w.air and w.fall > 34 then
			SoundKit.play("Land", root.Position, math.clamp(w.fall / 80, 0.5, 1.3))
			w.walked = 0
		end
		w.air, w.fall = false, 0
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		if speed > 4 then
			w.walked += speed * dt
			if w.walked >= SoundRules.stride(speed) then
				w.walked = 0
				local variant = Teams.of(model) == "Variant"
				SoundKit.play("Step", root.Position - Vector3.new(0, 3, 0), if variant then 1.4 else 1, if variant then 0.8 else 1)
			end
		else
			w.walked = 2 -- the first step of a walk comes early
		end
	else
		w.air = not busy
		w.fall = if busy then 0 else math.max(w.fall, -v.Y)
	end

	local channel = model:GetAttribute("Channel")
	if channel ~= w.channel then
		w.channel = channel
		if w.loop then
			SoundKit.finish(w.loop, 0.25)
			w.loop = nil
		end
		local name = if type(channel) == "string" then CHANNEL_LOOP[channel] else nil
		if name then
			local l = SoundKit.loop(name)
			l.sound.PlaybackSpeed = if channel == "Solar" then 0.8 elseif channel == "Beam" then 1.25 else 1
			SoundKit.fade(l, 1, 0.18)
			w.loop = l
			if name == "Beam" then
				SoundKit.play("BeamStart", root.Position)
			end
		end
	end
	if w.loop then
		SoundKit.place(w.loop, root.Position)
	end
end

local function bodies(ear: Vector3, dt: number)
	for model in RigAnimator.tracked() do
		local root = rootOf(model)
		if root and (root.Position - ear).Magnitude < LISTEN then
			local w = walkers[model]
			if w == nil then
				w = { walked = 0, air = false, fall = 0, channel = nil, loop = nil }
				walkers[model] = w
			end
			stepWalker(model, w, root, dt)
		elseif walkers[model] then
			forget(model)
		end
	end
	for model in walkers do
		if model.Parent == nil then
			forget(model)
		end
	end
end

-- Cars ----------------------------------------------------------------------------------------------

local function stopCar(model: Model, c: Car)
	SoundKit.finish(c.engine, 0.35)
	if c.skid then
		SoundKit.finish(c.skid, 0.2)
	end
	cars[model] = nil
end

-- Which cars run near the camera (four times a second: the list hardly changes).
local function findCars(ear: Vector3)
	local dynamic = Workspace:FindFirstChild("CityDynamic")
	local near: { { m: Model, d: number } } = {}
	for _, m in if dynamic then dynamic:GetChildren() else {} do
		if m:IsA("Model") and m.PrimaryPart and m:GetAttribute("Driven") == true and m:GetAttribute("Broken") ~= true then
			local d = (m.PrimaryPart.Position - ear).Magnitude
			if d < LISTEN then
				table.insert(near, { m = m, d = d })
			end
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	for _, c in cars do
		c.seen = false
	end
	for i = 1, math.min(#near, MAX_ENGINES) do
		local m = near[i].m
		local c = cars[m]
		if c == nil then
			c = { engine = SoundKit.loop("Engine"), skid = nil, seen = true }
			cars[m] = c
			SoundKit.fade(c.engine, 0.6, 1.2)
			SoundKit.play("CarDoor", near[i].m:GetPivot().Position)
			SoundKit.play("EngineStart", near[i].m:GetPivot().Position)
		end
		c.seen = true
	end
	for m, c in cars do
		if not c.seen then
			if m.Parent ~= nil and m:GetAttribute("Broken") ~= true then
				SoundKit.play("CarDoor", m:GetPivot().Position)
			end
			stopCar(m, c)
		end
	end
end

local function drive()
	for m, c in cars do
		local chassis = m.PrimaryPart
		if chassis == nil then
			stopCar(m, c)
			continue
		end
		local kind = m:GetAttribute("Kind")
		local FEEL = DriveConfig.of(kind).Feel
		local v = chassis.CFrame:VectorToObjectSpace(chassis.AssemblyLinearVelocity)
		local pitch, loud = SoundRules.engine(v.Z, FEEL.maxSpeed)
		pitch *= DEEP[kind :: any] or 1
		local s = c.engine.sound
		s.PlaybackSpeed += (pitch - s.PlaybackSpeed) * 0.2 -- the revs follow, they do not jump
		SoundKit.fade(c.engine, loud, 0.4)
		SoundKit.place(c.engine, chassis.Position)
		local sliding = math.abs(v.X) > FEEL.slideAt * 0.8 and math.abs(v.Y) < 8 and chassis.CFrame.UpVector.Y > 0.6
		if sliding and c.skid == nil then
			c.skid = SoundKit.loop("Skid")
		end
		if c.skid then
			SoundKit.fade(c.skid, if sliding then math.clamp(math.abs(v.X) / 40, 0.35, 1) else 0, 0.15)
			SoundKit.place(c.skid, chassis.Position)
		end
	end
end

-- Music and places ----------------------------------------------------------------------------------

local function back(name: string, level: number, seconds: number)
	local l = backs[name]
	if l == nil then
		if level <= 0 then
			return
		end
		l = SoundKit.loop(name)
		backs[name] = l
	end
	SoundKit.fade(l, level, seconds)
end

local function setMusic(name: string?, pick: number)
	local now = music
	if (now and now.name) == name then
		return
	end
	if now then
		SoundKit.finish(now, if name == nil then 0.6 else 2.5)
	end
	music = nil
	if name then
		SoundKit.stop("Victory")
		SoundKit.stop("Defeat")
		local l = SoundKit.loop(name, pick)
		SoundKit.fade(l, 1, if name == "LobbyMusic" then 4 else 1.5)
		music = l
	end
end

local function trainAt(t: number): Vector3
	return (LOBBY * CFrame.new(TrainTimeline.trainX(t), 4, TrainTimeline.TRACK_Z)).Position
end

local function train(state: Instance)
	local arriveAt = state:GetAttribute("TrainArriveAt")
	local t = if type(arriveAt) == "number" and arriveAt > 0 then Workspace:GetServerTimeNow() - arriveAt else -1
	local before = trainT
	trainT = t
	if t < 0 then
		return
	end
	local platform = (LOBBY * CFrame.new(0, 4, TrainTimeline.TRACK_Z)).Position
	if SoundRules.passed(before, t, TrainTimeline.ARRIVE0) or SoundRules.passed(before, t, TrainTimeline.LEAVE0) then
		SoundKit.play("Train", platform)
	elseif SoundRules.passed(before, t, TrainTimeline.OPEN0) or SoundRules.passed(before, t, TrainTimeline.CLOSE0) then
		SoundKit.play("TrainDoor", platform)
	elseif SoundRules.passed(before, t, TrainTimeline.CLOSE0 - CHIME_LEAD) then
		SoundKit.play("TrainChime", trainAt(t))
	elseif SoundRules.passed(before, t, TrainTimeline.ARRIVE1 + 1.6) then
		SoundKit.stop("Train") -- it stands
	end
end

local function places(ear: Vector3)
	local state = ReplicatedStorage:FindFirstChild("MatchState")
	local cityState = ReplicatedStorage:FindFirstChild("CityState")
	local city = inCity(ear)
	local left: number? = nil
	if state then
		local phase = state:GetAttribute("Phase")
		local endsAt = state:GetAttribute("PhaseEndsAt")
		if type(endsAt) == "number" and endsAt > 0 then
			left = endsAt - Workspace:GetServerTimeNow()
		end
		setMusic(SoundRules.music(phase, city, left), if type(endsAt) == "number" then math.floor(endsAt) % 2 + 1 else 1)
		local whole = if left then math.ceil(left) else -1
		if whole ~= beeped then
			beeped = whole
			if phase == "Match" and city and whole >= 1 and whole <= 5 then
				SoundKit.play("Beep")
			end
		end
		if not city then
			train(state)
		end
	end
	local day = cityState == nil or cityState:GetAttribute("TimeOfDay") ~= "Night"
	local street = if city then SoundRules.height(ear.Y) else 0
	back("CityDay", if day then street else 0, 2)
	back("CityNight", if day then 0 else street, 2)
	back("Station", if city then 0 else 1, 2)

	local fire = if city then BuildingFxController.nearestFlame(ear) else nil
	back("Fire", if fire then 1 else 0, 0.8)
	if fire and backs.Fire then
		SoundKit.place(backs.Fire, fire)
	end

	local now = os.clock()
	if city and now > hornAt then
		if hornAt > 0 then
			local a = math.random() * math.pi * 2
			SoundKit.play("Horn", Vector3.new(ear.X + math.cos(a) * 170, 6, ear.Z + math.sin(a) * 170), street)
		end
		hornAt = now + 14 + math.random() * 22
	end
end

local function ownBody()
	local character = player.Character
	local root = rootOf(character)
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if character == nil or root == nil or humanoid == nil or humanoid.Health <= 0 then
		SoundKit.fade(wind, 0, 0.3)
		back("Heartbeat", 0, 0.3)
		return
	end
	local speed = root.AssemblyLinearVelocity.Magnitude
	local moving = character:GetAttribute("Driving") == nil and (character:GetAttribute("Flying") or character:GetAttribute("Lifted") or math.abs(root.AssemblyLinearVelocity.Y) > 40)
	local pitch, loud = SoundRules.wind(if moving then speed else 0)
	wind.sound.PlaybackSpeed = pitch
	SoundKit.fade(wind, loud, 0.35)
	local low = player:GetAttribute("InMatch") == true and humanoid.Health / math.max(humanoid.MaxHealth, 1) < 0.2
	back("Heartbeat", if low then 1 else 0, 0.6)
end

local slow = 0
function SoundController.step(dt: number)
	local ear = SoundKit.ear()
	slow += dt
	if slow > 0.25 then
		slow = 0
		places(ear)
		findCars(ear)
		ownBody()
	end
	bodies(ear, dt)
	drive()
	SoundKit.step(dt)
end

-- Edit-mode checks and start() share this.
function SoundController.begin()
	SoundKit.setVolumes(SettingsController.get("musicVolume"), SettingsController.get("sfxVolume"))
	wind = SoundKit.loop("Wind")
end

function SoundController.start()
	SoundController.begin()
	SoundKit.prepare()
	SettingsController.changed:Connect(function(key: string)
		if key == "musicVolume" or key == "sfxVolume" then
			SoundKit.setVolumes(SettingsController.get("musicVolume"), SettingsController.get("sfxVolume"))
			if key == "sfxVolume" then
				SoundKit.play("Click")
			end
		end
	end)
	Motion.onPress = function()
		SoundKit.play("Click")
	end
	Net.get("CombatFx").OnClientEvent:Connect(SoundController.onFx)
	Net.get("CityEvent").OnClientEvent:Connect(SoundController.onCity)
	Net.get("MatchEvent").OnClientEvent:Connect(SoundController.onMatch)
	Net.get("Notify").OnClientEvent:Connect(onNotify)
	Net.get("ShopState").OnClientEvent:Connect(onShop)
	RunService.Heartbeat:Connect(function(dt: number)
		SoundController.step(math.min(dt, 0.1))
	end)
end

return SoundController

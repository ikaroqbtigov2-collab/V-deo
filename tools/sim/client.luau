-- run.py tools/sim/client.luau out --world : the player's own controllers against a fake player, away from the engine.
local now = 100
local real = os
os = setmetatable({ clock = function() return now end }, { __index = real })
clock = 1000
sg.clock = 1000
local RS, SPS = game:GetService("ReplicatedStorage"), game:GetService("StarterPlayer").StarterPlayerScripts
local Shared, C = RS.Shared, SPS.Controllers
local Players, UIS, Run = game:GetService("Players"), game:GetService("UserInputService"), game:GetService("RunService")
local player = Instance.new("Player") player.Name = "Eu" player.Parent = Players Players.LocalPlayer = player
player:SetAttribute("InMatch", true) player:SetAttribute("Team", "Variant")
Instance.new("PlayerGui", player)
local Remotes = Instance.new("Folder") Remotes.Name = "Remotes" Remotes.Parent = RS
local sent = {}
for _, n in { "Notify", "MatchEvent", "ClientReady", "SetSetting", "CityEvent", "ShopAction", "ShopState", "Combat", "Emote", "Debug", "DebugState", "CombatFx", "Match", "PedEvent" } do
	local r = Instance.new("RemoteEvent") r.Name = n r.Parent = Remotes
	rawset(r, "FireServer", function(_, ...) table.insert(sent, { n, ... }) end)
end
local keys = {}
local lastInput = Enum.UserInputType.MouseMovement
rawset(UIS, "IsKeyDown", function(_, k) return keys[k] == true end)
rawset(UIS, "GetLastInputType", function() return lastInput end)
rawset(UIS, "GetFocusedTextBox", function() return nil end)
local function sig() local fns = {} return { Connect = function(_, f) table.insert(fns, f) return { Disconnect = function() end } end, Fire = function(_, ...) for _, f in fns do f(...) end end } end
UIS.InputBegan, UIS.InputEnded, UIS.InputChanged, UIS.JumpRequest = sig(), sig(), sig(), sig()
player.CharacterAdded = sig() player.CharacterRemoving = sig()
Run.Heartbeat, Run.RenderStepped, Run.PreSimulation, Run.Stepped = sig(), sig(), sig(), sig()
rawset(Run, "UnbindFromRenderStep", function() end)
local cam = workspace.CurrentCamera cam.CFrame = CFrame.lookAt(Vector3.new(0, 66, 14), Vector3.new(0, 60, -20)) cam.ViewportSize = Vector2 and Vector2.new(1280, 720) cam.FieldOfView = 70
local Builder = require(Shared.Character.CharacterBuilder)
local function body(name, id, at, fly)
	local m = Builder.rig(name) m.Name = name m.Parent = workspace
	m:SetAttribute("CharacterId", id) m:SetAttribute("CanFly", fly) m:SetAttribute("Flying", false) m:SetAttribute("Team", if name == "Eu" then "Variant" else "Hero")
	m.HumanoidRootPart.CFrame = CFrame.new(at) m.Humanoid.MoveDirection = Vector3.new()
	game:GetService("CollectionService"):AddTag(m, "Fighter")
	return m
end
local floor = Instance.new("Part") floor.Size = Vector3.new(900, 2, 900) floor.Position = Vector3.new(0, -1, 0) floor.Parent = workspace
local me = body("Eu", ID or "Tyrant", Vector3.new(0, 60, 0), true) player.Character = me me.PrimaryPart = me.HumanoidRootPart
local foe = body("Foe", "Flare", Vector3.new(0, 62, -24), false) foe.PrimaryPart = foe.HumanoidRootPart
local touch = { action = sig(), on = {}, isActive = function() return false end, isHeld = function() return false end, moveVector = function() return Vector3.new() end, stick = function() return { X = 0, Y = 0, Magnitude = 0 } end }
setmetatable(touch, { __index = function(_, k) return function() end end })
stub({ "StarterPlayer", "StarterPlayerScripts", "Controllers", "TouchController" }, touch)
for _, n in { "SettingsController", "TrafficController", "HeavyController", "LiftController", "HudController", "ChannelControllerX", "RideController", "DriveController", "ShiftLockController" } do
	if C:FindFirstChild(n) then local s = { nearest = function() return nil, math.huge end, nearestCar = function() return math.huge, false, "car" end, nearestDoor = function() return nil, math.huge end,  changed = sig(), get = function(k) return if k == "cameraShake" then 1 else false end } setmetatable(s, { __index = function(_, k) return function() return nil end end }) stub({ "StarterPlayer", "StarterPlayerScripts", "Controllers", n }, s) end
end
local Combat, Flight, Variant, Rig = require(C.CombatController), require(C.FlightController), require(C.VariantController), require(Shared.Combat.RigAnimator)
Flight.start() Variant.start() Combat.start()
for _, m in { me, foe } do if not Rig.tracked()[m] then Rig.track(m) end end
local root, other = me.HumanoidRootPart, foe.HumanoidRootPart
function step(seconds, each)
	for _ = 1, math.ceil(seconds * 60) do
		now += 1 / 60 sg.clock += 1 / 60
		for _, f in sg.bound or {} do f(1 / 60) end
		Run.Heartbeat:Fire(1 / 60) Run.RenderStepped:Fire(1 / 60)
		if me.Humanoid.FloorMaterial == Enum.Material.Air then root.AssemblyLinearVelocity -= Vector3.new(0, workspace.Gravity / 60, 0) end
		root.CFrame += root.AssemblyLinearVelocity / 60
		local i = 1 while i <= #waiting do local w = waiting[i] if now >= w.at then table.remove(waiting, i) w.f() else i += 1 end end
		if each then each() end
	end
end
waiting = {}
task.delay = function(s, f, ...) local a = { ... } table.insert(waiting, { at = now + s, f = function() f(table.unpack(a)) end }) end
sg.task.delay = task.delay
local function press(key, mouse) local i = { KeyCode = key or Enum.KeyCode.Unknown, UserInputType = mouse or Enum.UserInputType.Keyboard, Position = Vector3.new() } if key then keys[key] = true end UIS.InputBegan:Fire(i, false) return function() if key then keys[key] = nil end UIS.InputEnded:Fire(i, false) end end
local M = Enum.UserInputType.MouseButton1
local function last(kind) for i = #sent, 1, -1 do if sent[i][1] == "Combat" and sent[i][2] == kind then return sent[i] end end end
local fx = function(...) Remotes.CombatFx.OnClientEvent:Fire(...) end
local function check(ok, what) print((ok and "ok   " or "FAIL ") .. what) end

-- flying: the punch goes after somebody, and the request leaves when it is near
me:SetAttribute("Flying", true) me.Humanoid.FloorMaterial = Enum.Material.Air Flight.takeOff()
check(Flight.isFlying(), "voando")
local up = press(nil, M) up()
step(0.02) check(Rig.doing(me, now) ~= nil, "pose do soco na hora: " .. tostring(Rig.doing(me, now)))
local k = 0 step(0.6, function() k += 1 if k % 3 == 0 then print(math.floor(k/60*100)/100, math.floor((root.Position - other.Position).Magnitude*10)/10, math.floor(root.AssemblyLinearVelocity.Magnitude), last("M1") ~= nil) end end) check(last("M1") ~= nil, "mandou o soco")
check((root.Position - other.Position).Magnitude < 7, `chegou no alvo ({math.floor((root.Position - other.Position).Magnitude * 10) / 10})`)
local n = 0
for i = 2, 4 do if i == 4 then keys[Enum.KeyCode.C] = true end press(nil, M)() step(0.4) end
keys[Enum.KeyCode.C] = nil
check(last("M1")[4] == "down", "quarto golpe com C: para baixo (" .. tostring(last("M1")[4]) .. ")")
-- chase
me:SetAttribute("ChaseUntil", sg.clock + 0.5) press(Enum.KeyCode.LeftControl)() keys[Enum.KeyCode.LeftControl] = nil
check(last("Dash") and last("Dash")[3] == "F", "perseguir")
-- hit in the air, thrown, stopped
fx("Hit", { victim = me, attacker = foe, pos = root.Position, react = "ar_recuar", side = -1, size = 1.4, sky = true, damage = 7 })
me:SetAttribute("StunUntil", sg.clock + 1)
fx("Knock", { vel = Vector3.new(0, 8, 96), ragdoll = false, seconds = 0.9, face = other.Position, air = true })
step(0.3) me:SetAttribute("ThrownAt", sg.clock - 0.3) sent = {}
press(Enum.KeyCode.LeftControl)() keys[Enum.KeyCode.LeftControl] = nil
check(last("Dash") ~= nil, "frear mesmo atordoado")
fx("Leg", { dir = Vector3.new(), speed = 0, seconds = 0.3, look = foe, fly = true, through = true, keep = 0 })
step(0.1) check(root.AssemblyLinearVelocity.Magnitude < 5, `parou no ar ({math.floor(root.AssemblyLinearVelocity.Magnitude)})`)
-- the exchange
me:SetAttribute("Channel", "Clash") sent = {} press(nil, M)() check(last("M1") ~= nil, "troca de golpes: cada aperto conta") me:SetAttribute("Channel", nil) me:SetAttribute("StunUntil", 0)
fx("ClashPress", { count = 1, theirs = 0 }) fx("Notice", { text = "x" })
-- the others' swings, everyone's styles
for _, id in { "Usual", "Tyrant", "Butcher", "Comet", "Ember", "Sinister", "Air", "AirClumsy" } do for s = 1, 4 do fx("Swing", { who = foe, step = s, mode = "down", style = id }) step(0.1) end end
fx("VariantFx", { who = foe, name = "Launch", pos = other.Position, dir = Vector3.new(0, 0, -1), slide = me }) step(0.4)
fx("Dash", { who = foe, dir = "L" })
-- held by somebody, down on the street
local w = Instance.new("Weld") w.Name = "GrabWeld" w.Part0, w.Part1 = other, root w.Parent = root
me:SetAttribute("Grabbed", "Foe") me:SetAttribute("GrabPose", "erguido") me:SetAttribute("GrabPath", "hoist") step(0.5)
check(w.C0.Position.Y > 2, `erguido pela solda ({math.floor(w.C0.Position.Y * 10) / 10})`)
w:Destroy() for _, a in { "Grabbed", "GrabPose", "GrabPath" } do me:SetAttribute(a, nil) end
me:SetAttribute("Flying", false) Flight.stop(false)
me:SetAttribute("DownAt", sg.clock) me:SetAttribute("DownWay", "back") me:SetAttribute("DownUntil", sg.clock + 1) me:SetAttribute("DownLaid", true)
fx("Knock", { vel = Vector3.new(0, -30, 0), ragdoll = false, seconds = 1, down = true }) step(0.3)
step(1) for _, a in { "DownAt", "DownWay", "DownUntil", "DownLaid" } do me:SetAttribute(a, nil) end
-- pushed on the feet
root.CFrame = CFrame.new(0, 3, 0) root.AssemblyLinearVelocity = Vector3.new() me.Humanoid.FloorMaterial = Enum.Material.Plastic
fx("Knock", { vel = Vector3.new(0, 0, 58), ragdoll = false, stands = true, seconds = 0.9, face = Vector3.new(0, 3, -4) }) step(0.1)
check(root.AssemblyLinearVelocity.Z > 30, `empurrado de pé ({math.floor(root.AssemblyLinearVelocity.Z)})`) step(1)
-- on the ground: near a target
root.CFrame = CFrame.new(0, 3, 0) other.CFrame = CFrame.new(0, 3, -5) sent = {} press(nil, M)() step(0.02)
check(last("M1") and table.find(last("M1")[3], foe) or print("alvos", last("M1") and #last("M1")[3], root.CFrame.LookVector.Z), "soco no chão leva o alvo") check(string.find(tostring(Rig.doing(me, now)), "calvo") ~= nil, "combo próprio: " .. tostring(Rig.doing(me, now)))
-- the leap of who cannot fly
step(1) me:SetAttribute("CanFly", false) me:SetAttribute("CharacterId", "Flare") root.CFrame = CFrame.new(0, 3, 0) other.CFrame = CFrame.new(0, 30, -22) foe:SetAttribute("Flying", true) foe.Humanoid.FloorMaterial = Enum.Material.Air
cam.CFrame = CFrame.lookAt(Vector3.new(0, 5, 8), Vector3.new(0, 30, -22)) sent = {}
press(Enum.KeyCode.Space)() keys[Enum.KeyCode.Space] = nil
check(last("Leap") and last("Leap")[3] == foe, "salto de briga")
me.Humanoid.FloorMaterial = Enum.Material.Air root.CFrame = CFrame.new(0, 28, -17) root.AssemblyLinearVelocity = Vector3.new(0, -20, 0) me:SetAttribute("HangUntil", sg.clock + 0.8) step(0.3)
check(math.abs(root.AssemblyLinearVelocity.Y) < 12, `fica no ar ({math.floor(root.AssemblyLinearVelocity.Y)})`)
press(nil, M)() step(0.05) check(string.find(tostring(Rig.doing(me, now)), "ar_") ~= nil, "combo do ar: " .. tostring(Rig.doing(me, now)))

-- run.py tools/sim/webman.luau out --world : Web-Man's keys and swing with the real controllers and a fake player, away from the engine.
local now = 100
local real = os
os = setmetatable({ clock = function() return now end }, { __index = real })
clock = 1000
sg.clock = 1000
local RS, SPS = game:GetService("ReplicatedStorage"), game:GetService("StarterPlayer").StarterPlayerScripts
local Shared, C = RS.Shared, SPS.Controllers
local Players, UIS, Run = game:GetService("Players"), game:GetService("UserInputService"), game:GetService("RunService")
local player = Instance.new("Player") player.Name = "Eu" player.Parent = Players Players.LocalPlayer = player
player:SetAttribute("InMatch", true) player:SetAttribute("Team", "Hero")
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
	m:SetAttribute("CharacterId", id) m:SetAttribute("CanFly", fly) m:SetAttribute("Flying", false) m:SetAttribute("Team", if name == "Eu" then "Hero" else "Variant")
	m.HumanoidRootPart.CFrame = CFrame.new(at) m.Humanoid.MoveDirection = Vector3.new()
	game:GetService("CollectionService"):AddTag(m, "Fighter")
	return m
end
local floor = Instance.new("Part") floor.Size = Vector3.new(6000, 2, 6000) floor.Position = Vector3.new(0, -1, 0) floor.Parent = workspace
local me = body("Eu", "WebMan", Vector3.new(0, 3, 0), false) player.Character = me me.PrimaryPart = me.HumanoidRootPart
local foe = body("Foe", "Tyrant", Vector3.new(0, 90, -400), true) foe.PrimaryPart = foe.HumanoidRootPart
local touch = { action = sig(), on = {}, isActive = function() return false end, isHeld = function() return false end, moveVector = function() return Vector3.new() end, stick = function() return { X = 0, Y = 0, Magnitude = 0 } end }
setmetatable(touch, { __index = function(_, k) return function() end end })
stub({ "StarterPlayer", "StarterPlayerScripts", "Controllers", "TouchController" }, touch)
for _, n in { "SettingsController", "TrafficController", "HeavyController", "LiftController", "HudController", "ChannelControllerX", "RideController", "DriveController", "ShiftLockController" } do
	if C:FindFirstChild(n) then local s = { nearest = function() return nil, math.huge end, nearestCar = function() return math.huge, false, "car" end, nearestDoor = function() return nil, math.huge end,  changed = sig(), get = function(k) return if k == "cameraShake" then 1 else false end } setmetatable(s, { __index = function(_, k) return function() return nil end end }) stub({ "StarterPlayer", "StarterPlayerScripts", "Controllers", n }, s) end
end
local Web = require(C.WebController)
local Combat, Flight, Variant, Rig = require(C.CombatController), require(C.FlightController), require(C.VariantController), require(Shared.Combat.RigAnimator)
Flight.start() Variant.start() Combat.start() Web.start()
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


-- a street: tall walls on both sides
for _, x in { -40, 40 } do local w = Instance.new("Part") w.Size = Vector3.new(4, 160, 1600) w.Position = Vector3.new(x, 80, -600) w.Anchored = true w.Parent = workspace end
cam.CFrame = CFrame.lookAt(Vector3.new(0, 20, 14), Vector3.new(0, 30, -40))
local function count(kind) local n = 0 for _, s in sent do if s[1] == "Combat" and s[2] == "Web" and s[3] == kind then n += 1 end end return n end
-- on the street the key only jumps
me.Humanoid.FloorMaterial = Enum.Material.Plastic
local up = press(Enum.KeyCode.Space) check(count("Shoot") == 0, "no chão só pula")
root.AssemblyLinearVelocity = Vector3.new(0, 50, -20) me.Humanoid.FloorMaterial = Enum.Material.Air
me.Humanoid.MoveDirection = Vector3.new(0, 0, -1)
step(0.5) check(count("Shoot") == 1, `segurando no ar: teia ({count("Shoot")})`)
me:SetAttribute("Web", "wall")
local top, low, high = 0, 999, 0
step(3, function() cam.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 6, 14), root.Position + Vector3.new(0, 14, -40)) if Web.tied() then me:SetAttribute("Web", "wall") else me:SetAttribute("Web", nil) end
 top = math.max(top, (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude) low, high = math.min(low, root.Position.Y), math.max(high, root.Position.Y) end)
check(top > 45, `ganhou velocidade: {math.floor(top)}`) check(low > 4, `mais baixo {math.floor(low)}, mais alto {math.floor(high)}`)
-- chain: let go while rising, hold again
local z = root.Position.Z
for i = 1, 6 do
	local waited = 0
	step(1.6, function() cam.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 6, 14), root.Position + Vector3.new(0, 14, -40)) me:SetAttribute("Web", if Web.tied() then "wall" else nil)
		waited += 1 if waited > 20 and Web.tied() and root.AssemblyLinearVelocity.Y > 25 and up then up() up = nil end
		if up == nil and not Web.tied() and root.AssemblyLinearVelocity.Y < 5 then up = press(Enum.KeyCode.Space) end
		low = math.min(low, root.Position.Y) end)
end
check(z - root.Position.Z > 250, `percorreu {math.floor(z - root.Position.Z)} studs em 9.6 s, mais baixo {math.floor(low)}, teias {count("Shoot")}, soltou {count("Off")}`)
check(math.abs(root.Position.X) < 38, "não atravessou a parede")
-- let go at speed, falling, and the stick a little to the side: he curves, whichever way the camera looks
if up then up() up = nil end
local put, by = root.CFrame, me.Humanoid.MoveDirection
root.CFrame = CFrame.new(0, 150, 1500) step(0.3) up = nil me:SetAttribute("Web", nil)
if Web.swinging() then
	root.AssemblyLinearVelocity = Vector3.new(0, 0, -100)
	me.Humanoid.MoveDirection = Vector3.new(0.7071, 0, -0.7071) step(0.15) local lean = root.CFrame.UpVector step(0.5)
	local v = root.AssemblyLinearVelocity
	check(math.abs(math.deg(math.atan2(v.X, -v.Z)) - 45) < 6, `curva caindo: {math.floor(math.deg(math.atan2(v.X, -v.Z)))} graus, velocidade {math.floor((v * Vector3.new(1, 0, 1)).Magnitude)}`)
	check(lean.X > 0.05, `inclina para dentro da curva ({math.floor(lean.X * 100) / 100})`)
	-- the reflex, falling: the server's step aside is not undone by the swing
	fx("Leg", { dir = Vector3.new(-1, 0, 0), speed = 58, seconds = 0.17, through = true, keep = 0.25 }) step(0.1)
	check(root.AssemblyLinearVelocity.X < -40, `reflexo caindo: sai para o lado ({math.floor(root.AssemblyLinearVelocity.X)})`) step(0.4)
else check(false, "devia estar caindo do balanço") end
root.CFrame, me.Humanoid.MoveDirection = put, by
-- onto a variant
if up then up() up = nil end step(0.3)
root.CFrame = CFrame.new(0, 80, -500) root.AssemblyLinearVelocity = Vector3.new() other.CFrame = CFrame.new(0, 95, -550) foe:SetAttribute("Flying", true) sent = {}
cam.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 4, 14), other.Position)
up = press(Enum.KeyCode.Space) check(count("Tie") == 1, "mirando em quem voa: prende nele")
me:SetAttribute("Web", "tie") up() step(0.4) check(Web.tied(), "soltar a tecla não solta de quem está preso")
local far = (root.Position - other.Position).Magnitude
local f = press(Enum.KeyCode.F) step(1.2) f() check((root.Position - other.Position).Magnitude < far - 25, `recolheu: {math.floor(far)} para {math.floor((root.Position - other.Position).Magnitude)}`)
check(last("Block") == nil or last("Block")[3] ~= true, "sem levantar a guarda") check(count("Climb") >= 1, "perto, sobe")
fx("Web", { who = me, on = foe, back = true, hand = 1 }) me:SetAttribute("Web", "back")
other.AssemblyLinearVelocity = Vector3.new(0, 0, -60)
step(0.8, function() other.CFrame += Vector3.new(0, 0, -1) end) check((root.Position - other.Position).Magnitude < 4, `nas costas dela em voo ({math.floor((root.Position - other.Position).Magnitude * 10) / 10})`)
sent = {} press(nil, M)() check(count("Blow") == 1, "soco das costas") press(nil, M)() check(count("Blow") == 1, "um por vez")
up = press(Enum.KeyCode.Space) up() check(not Web.tied() and count("Off") == 1, "pula fora") step(0.1) check(root.AssemblyLinearVelocity.Y > 10, "para cima")
me:SetAttribute("Web", nil)
-- the flying kick
step(0.3) cam.CFrame = CFrame.lookAt(root.Position, other.Position) sent = {} press(nil, M)() check(count("Kick") == 1, "chute voador")
-- a move takes the body
root.CFrame = CFrame.new(0, 80, -500) root.AssemblyLinearVelocity = Vector3.new(0, 0, 0) cam.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 6, 14), root.Position + Vector3.new(0, 14, -40)) other.CFrame = CFrame.new(0, 400, 900)
step(0.3) up = press(Enum.KeyCode.Space) step(0.1) check(Web.tied(), "outra teia") me:SetAttribute("Channel", "WebDance") step(0.05) check(not Web.tied(), "o golpe solta a linha") me:SetAttribute("Channel", nil) up()
-- down on the street
step(6, function() if not Web.swinging() then root.AssemblyLinearVelocity = Vector3.new() end end) me.Humanoid.FloorMaterial = Enum.Material.Plastic step(0.2) check(not Web.swinging(), `em pé na rua ({math.floor(root.Position.Y * 10) / 10})`) check(root.CFrame.UpVector.Y > 0.99, "de pé, sem torto")
check(me.Humanoid.AutoRotate == true, "gira sozinho de novo") check(math.abs(cam.FieldOfView - 70) < 1, `câmera voltou ({cam.FieldOfView})`)
-- climbing: jumps at the wall on his right with the stick into it; up, still, over the top; then the jump off and letting go
do
	local function state(on) me.Humanoid.FloorMaterial = if on then Enum.Material.Air else Enum.Material.Plastic end
	local function at(x, y, v) state(true) root.CFrame = CFrame.new(x, y, -300) root.AssemblyLinearVelocity = v end
	local into, count2 = Vector3.new(1, 0, 0), function(kind) return count(kind) end
	me:SetAttribute("Web", nil) step(0.6) sent = {} me.Humanoid.MoveDirection = into cam.CFrame = CFrame.lookAt(Vector3.new(20, 20, -300), Vector3.new(38, 20, -300))
	at(34, 8, Vector3.new(16, 40, 0)) step(0.1) check(count2("Stick") == 1 and Web.tied(), "pulou contra a parede: grudou")
	local y = root.Position.Y step(1) check(root.Position.Y - y > 14, `sobe: {math.floor(root.Position.Y - y)} em 1 s`) check(math.abs(root.Position.X - 36.45) < 0.4, `na distância certa ({math.floor(root.Position.X * 100) / 100})`)
	check(root.CFrame.LookVector.X > 0.98 and root.CFrame.UpVector.Y > 0.98, "de frente para a parede, cabeça para cima")
	me.Humanoid.MoveDirection = Vector3.new() y = root.Position.Y step(1) check(math.abs(root.Position.Y - y) < 3, "sem direcional, parado") check(Web.tied(), "agarrado")
	me.Humanoid.MoveDirection = Vector3.new(0, 0, 1) step(0.8) check(math.abs(root.CFrame.UpVector.Z) > 0.95, "de lado, a cabeça vai na frente")
	me.Humanoid.MoveDirection = into y = root.Position.Y sent = {} local u = press(Enum.KeyCode.Space) step(0.12) check(not Web.tied() and root.AssemblyLinearVelocity.X < -20 and count2("Unstick") == 1, `Espaço salta para fora ({math.floor(root.AssemblyLinearVelocity.X)}, {math.floor(root.AssemblyLinearVelocity.Y)})`) u() step(0.6)
	at(35, 60, Vector3.new(0, 0, 0)) step(0.6) check(Web.tied(), "grudou de novo") local c = press(Enum.KeyCode.C) step(0.05) check(not Web.tied(), "C solta") c() step(0.6)
	at(35, 60, Vector3.new(0, 0, 0)) step(0.6) check(Web.tied(), "outra vez") me:SetAttribute("StunUntil", sg.clock + 0.5) step(0.1) check(not Web.tied(), "apanhou: cai da parede") me:SetAttribute("StunUntil", nil)
	step(0.6) at(35, 146, Vector3.new(0, 0, 0)) step(0.2) for _ = 1, 200 do if not Web.swinging() then break end step(1 / 60) end check(not Web.tied() and math.abs(root.Position.Y - 163) < 0.7 and root.Position.X > 38, `em pé no telhado ({math.floor(root.Position.X)}, {math.floor(root.Position.Y * 10) / 10})`) check(root.CFrame.UpVector.Y > 0.99 and me.Humanoid.AutoRotate, "de pé e livre")
	state(false) me.Humanoid.MoveDirection = into root.CFrame = CFrame.new(35, 3, -300) root.AssemblyLinearVelocity = Vector3.new() sent = {} step(0.5, function() root.CFrame = CFrame.new(35, 3, -300) end) check(count2("Stick") == 0, "andando na calçada contra a parede não gruda")
	me.Humanoid.MoveDirection = Vector3.new()
end
-- held on the street: the blow no guard holds
me.Humanoid.MoveDirection = Vector3.new() step(1.5) root.CFrame = CFrame.new(0, 3, -300) root.AssemblyLinearVelocity = Vector3.new() sent = {} other.CFrame = root.CFrame * CFrame.new(0, 0, -5) local m = press(nil, M) step(0.8, function() root.CFrame = CFrame.new(0, 3, -300) end) check(last("M1") and last("M1")[4] == "break", "segurar o soco: quebra a guarda (" .. tostring(last("M1") and last("M1")[4]) .. ")") m()

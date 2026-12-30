--!strict
-- The player's side of the fight: reads input, shows the result at once (pose, lunge, dash move)
-- and asks the server, which decides. Also plays what the server reports for everyone (swings,
-- hits, abilities, dashes), applies knock-backs sent to this player, and runs the pose engine
-- (RigAnimator) for every character nearby.
--
-- Keys: M1 = left mouse (or gamepad R2 / Golpe), F = block (L2 / Bloquear), Ctrl = dash
-- (B / Esquivar; in the air: Impulso forward, a barrel roll to the sides), Q E R G = abilities
-- (X, Y, R1, L1). Hold jump on the 4th M1 for an uppercut; the 4th M1 in a jump slams down, while
-- flying it throws the target along the punch. On touch devices the screen tap is not an attack:
-- only the Golpe button is.
--
-- Air aim help: in the air (flying or jumping) punches fly to the closest enemy ahead of the camera
-- (CombatConfig.AirAssist) and abilities aim at it; brackets (StarterGui.AimMarker) show who it is.
-- Combo hits hold the victim in front of the attacker (the server sends the point; this client
-- keeps its own body there for the stun, hanging in the air when it was hit in the air).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = Shared:WaitForChild("Combat")
local AbilityKit = require(Combat:WaitForChild("AbilityKit"))
local CombatConfig = require(Combat:WaitForChild("CombatConfig"))
local AirRules = require(Combat:WaitForChild("AirRules"))
local BrawlData = require(Combat:WaitForChild("BrawlData"))
local CombatRules = require(Combat:WaitForChild("CombatRules"))
local CombatVfx = require(Combat:WaitForChild("CombatVfx"))
local ClipPlayer = require(Combat:WaitForChild("ClipPlayer"))
local Poses = require(Combat:WaitForChild("Poses"))
local RigAnimator = require(Combat:WaitForChild("RigAnimator"))
local Teams = require(Shared:WaitForChild("Combat"):WaitForChild("Teams"))
local EconomyConfig = require(Shared:WaitForChild("Config"):WaitForChild("EconomyConfig"))
local HeroData = require(Shared:WaitForChild("Config"):WaitForChild("HeroData"))
local VariantData = require(Shared:WaitForChild("Config"):WaitForChild("VariantData"))
local SoundKit = require(Shared:WaitForChild("Audio"):WaitForChild("SoundKit"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local Carve = require(Shared:WaitForChild("City"):WaitForChild("Carve"))

local ChannelController = require(script.Parent:WaitForChild("ChannelController"))
local FlightController = require(script.Parent:WaitForChild("FlightController"))
local LegRules = require(Combat:WaitForChild("LegRules"))
local VariantVfx = require(Shared:WaitForChild("Vfx"):WaitForChild("VariantVfx"))
local LiftController = require(script.Parent:WaitForChild("LiftController"))
local SettingsController = require(script.Parent:WaitForChild("SettingsController"))
local TouchController = require(script.Parent:WaitForChild("TouchController"))
local WebController = require(script.Parent:WaitForChild("WebController"))

local M1 = CombatConfig.M1
local DASH = CombatConfig.Dash
local DriveConfig = require(Shared:WaitForChild("Config"):WaitForChild("DriveConfig"))
local DriveRules = require(Shared:WaitForChild("City"):WaitForChild("DriveRules"))
local HeavyController = require(script.Parent:WaitForChild("HeavyController"))
local TrafficController = require(script.Parent:WaitForChild("TrafficController"))
local CAR = CombatConfig.Car
local player = Players.LocalPlayer

local CombatController = {}

local remote: RemoteEvent
local predicted = CombatRules.newState() -- local mirror for timing only
local drive: { vel: Vector3, untilT: number, keepY: boolean }? = nil
-- who cannot fly, up there for a moment (AirBrawl): the punch that goes after somebody
local reachFor: { part: BasePart, gap: number, speed: number, untilT: number }? = nil
local struckAt = -math.huge -- the last blow that held us in the air
local ending: { mode: string, at: number, dived: boolean }? = nil -- the last combo we ended up there
local punchDown = false -- the button is still held
local punchAt = -math.huge -- since then
local HOLD = 0.3 -- held this long on the street it is the blow no guard holds (who has one)
local held: { point: Vector3, face: Vector3, untilT: number, air: boolean }? = nil
local marker: BillboardGui? = nil
local ragdollUntil = 0
local blindFx: ColorCorrectionEffect? = nil
local bubbles: { [Model]: Part } = {}

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function me(): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid and humanoid.Health <= 0 then
		return nil, nil, nil
	end
	return character, humanoid, root
end

-- Nothing to do with the hands now: stunned, or still coming out of a car.
local function myStunned(character: Model): boolean
	return player:GetAttribute("GettingOut") == true or (character:GetAttribute("StunUntil") or 0) > serverNow()
end

-- El Colorado holding on to whoever his horn keeps in the air.
local function clinging(character: Model): boolean
	return (character:GetAttribute("Clinging") or 0) > Workspace:GetServerTimeNow()
end

local function myDef(): any
	local id = player:GetAttribute("CharacterId")
	local team = Teams.of(player)
	if player:GetAttribute("InMatch") and team == "Variant" then
		return VariantData[id]
	elseif player:GetAttribute("InMatch") and team == "Hero" then
		return HeroData[id]
	end
	return HeroData[player:GetAttribute("EquippedHero") or EconomyConfig.DefaultHero]
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
end

local function moveVector(humanoid: Humanoid): Vector3
	return if TouchController.isActive() then TouchController.moveVector() else humanoid.MoveDirection
end

-- Moves the own character for a short time (lunges, dashes). The humanoid keeps running. While
-- flying, the flight takes the velocity instead.
local function push(vel: Vector3, seconds: number, keepY: boolean)
	if FlightController.isFlying() then
		FlightController.override(vel, seconds)
		return
	end
	WebController.rest(seconds)
	drive = { vel = vel, untilT = os.clock() + seconds, keepY = keepY }
end

local function inAir(humanoid: Humanoid): boolean
	return FlightController.isFlying() or humanoid.FloorMaterial == Enum.Material.Air
end

-- Studs between the feet and what is under them (up to 60).
local function over(character: Model, root: BasePart): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	for model in RigAnimator.tracked() do
		table.insert(ignore, model)
	end
	table.insert(ignore, character)
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -60, 0), params)
	return if hit then math.max(hit.Distance - 3, 0) else 60
end

-- The same the server asks (AirBrawl.up): is this a fight in the air?
local function upThere(character: Model, root: BasePart): boolean
	return FlightController.isFlying() or (character:GetAttribute("HangUntil") or 0) > serverNow() or over(character, root) > BrawlData.SKY - 3
end

-- Up, down or straight on: the keys, or where the camera looks when there are no keys for it.
local function finalAsked(jumpHeld: boolean): string
	local camera = Workspace.CurrentCamera
	local keys = UserInputService:GetLastInputType()
	local free = TouchController.isActive() or string.find(keys.Name, "Gamepad", 1, true) ~= nil
	return AirRules.final(jumpHeld, UserInputService:IsKeyDown(Enum.KeyCode.C), if free and camera then camera.CFrame.LookVector.Y else nil)
end

-- Enemies worth aiming at: every tracked character except us and our own team in a match.
local function ally(myTeam: any, model: Model): boolean
	return myTeam ~= nil and myTeam ~= "Lobby" and myTeam ~= Teams.Neutral and model:GetAttribute("Team") == myTeam
end

local function airCandidates(character: Model): ({ Model }, { Vector3 })
	local models, positions = {}, {}
	local myTeam = character:GetAttribute("Team")
	for model in RigAnimator.tracked() do
		if model ~= character and model.Parent then
			local h = model:FindFirstChildOfClass("Humanoid")
			local r = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if h and r and h.Health > 0 and not ally(myTeam, model) then
				table.insert(models, model)
				table.insert(positions, r.Position)
			end
		end
	end
	return models, positions
end

-- The target the air aim help would pick now, or nil.
local function pickAirTarget(character: Model, root: BasePart): Model?
	local camera = Workspace.CurrentCamera
	local look = if camera then camera.CFrame.LookVector else root.CFrame.LookVector
	local models, positions = airCandidates(character)
	local i = CombatRules.airAssistPick(root.Position, look, positions)
	return if i then models[i] else nil
end

local function characterOf(part: Instance): Model?
	local model = part:FindFirstAncestorOfClass("Model")
	while model and model:FindFirstChildOfClass("Humanoid") == nil do
		model = model:FindFirstAncestorOfClass("Model")
	end
	return model
end

-- Others in front of us, for aim assist and as hit candidates for the server.
local function targetsInFront(character: Model, root: BasePart, range: number): { Model }
	local look = flat(root.CFrame.LookVector)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local cf = CFrame.lookAt(root.Position + look * (range / 2 + 0.5), root.Position + look * 10)
	local out, seen = {}, {}
	for _, part in Workspace:GetPartBoundsInBox(cf, Vector3.new(M1.width, M1.height, range + 1), params) do
		local model = characterOf(part)
		if model and not seen[model] then
			local h = model:FindFirstChildOfClass("Humanoid")
			if h and h.Health > 0 then
				seen[model] = true
				table.insert(out, model)
			end
		end
	end
	return out
end

-- Turn towards the closest target in a cone so combos stick. Returns its root.
local function aimAssist(character: Model, root: BasePart): BasePart?
	local best, bestDist = nil, M1.aimAssistRange
	local look = flat(root.CFrame.LookVector)
	for _, model in Workspace:GetChildren() do
		if model ~= character and model:IsA("Model") then
			local other = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			local h = model:FindFirstChildOfClass("Humanoid")
			if other and h and h.Health > 0 and not ally(character:GetAttribute("Team"), model) then
				local d = other.Position - root.Position
				local dist = d.Magnitude
				if dist < bestDist and flat(d):Dot(look) >= M1.aimAssistCone then
					best, bestDist = other, dist
				end
			end
		end
	end
	local lobby = Workspace:FindFirstChild("Lobby")
	local dummies = lobby and lobby:FindFirstChild("Dummies", true)
	if dummies then
		for _, model in dummies:GetChildren() do
			local other = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if other then
				local d = other.Position - root.Position
				if d.Magnitude < bestDist and flat(d):Dot(look) >= M1.aimAssistCone then
					best, bestDist = other, d.Magnitude
				end
			end
		end
	end
	if best then
		local p = root.Position
		root.CFrame = CFrame.lookAt(p, Vector3.new(best.Position.X, p.Y, best.Position.Z))
	end
	return best
end

-- Actions -----------------------------------------------------------------------------------------

-- Cars ----------------------------------------------------------------------------------------------

local function driving(): boolean
	return player:GetAttribute("AtWheel") == true
end

-- Someone else moves this body: at the wheel, or holding on to a flying hero.
local function seated(): boolean
	return driving() or player:GetAttribute("Lifted") == true
end

-- Does this character get into cars instead of lifting them?
local function drives(): boolean
	local def = myDef()
	return def ~= nil and def.car == "drive"
end

local CAR_HINT = 9 -- studs from a car's centre (DriveRules.reach: at a van's door): right beside it

-- Is a car (a passing one, a parked one or one lying around) close enough to pick up, or (`seat`) to get into?
-- And whether the closest has someone at the wheel, how far it is (a van, truck or bus: its door) and what it is.
local function nearCar(root: BasePart, seat: boolean): (boolean, boolean, number, string)
	local range = (if seat then DriveConfig.Enter.range else CAR.grabRange) - 1
	local best, driven, what = TrafficController.nearestCar(root.Position, seat)
	for _, name in { "ClientTraffic", "CityDynamic" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			for _, m in folder:GetChildren() do
				local kind = m:GetAttribute("Kind")
				local usable = not seat or (kind and not m:GetAttribute("Broken") and m:GetPivot().UpVector.Y > 0.5)
				if m:IsA("Model") and not m:GetAttribute("Carried") and usable then
					local pp = m.PrimaryPart
					local pos = if pp then pp.Position else m:GetPivot().Position
					local d = if seat and pp and type(kind) == "string" then DriveRules.reach(kind, pp.CFrame, root.Position) else (pos - root.Position).Magnitude
					if d <= range and (d < best or name == "CityDynamic") then -- the server, too, takes one lying around first
						best, driven = math.min(d, best), false
						what = if type(kind) == "string" then kind else "car"
					end
				end
			end
		end
	end
	return best <= range, driven, best, what
end

-- What the two car buttons offer now: lift "hidden" | "grab" | "throw" | "offer" | "cancel" | "release",
-- seat "hidden" | "enter" | "steal" | "exit" | "accept" | "ask" | "drop"; and the kind of vehicle.
local function carState(character: Model, root: BasePart): (string, string, string?)
	local key, ride = nil :: string?, nil :: string?
	if player:GetAttribute("InMatch") then
		key, ride = LiftController.state(character, root)
		if ride == "ask" and nearCar(root, true) then
			ride = nil -- a car right here comes first
		end
	end
	local team = Teams.of(character)
	local hands = not character:GetAttribute("Carrying") and not driving() and player:GetAttribute("InMatch") and (team == "Hero" or team == "Variant")
	local seat = "hidden"
	local hint: string? = nil -- the key, on a keyboard
	local what: string? = character:GetAttribute("CarKind")
	if hands and not key and not ride and not FlightController.isFlying() then
		local near, driven, distance, kind = nearCar(root, true)
		what = kind
		if near then
			seat = if driven then "steal" else "enter"
			hint = if distance < CAR_HINT then seat else nil
		end
	end
	LiftController.show(key, ride or hint, what)
	if character:GetAttribute("Carrying") then
		return "throw", "hidden"
	elseif driving() then
		return "hidden", "exit", what
	elseif not hands then
		return "hidden", "hidden"
	end
	if key or ride or character:GetAttribute("Channel") == "Ride" then
		return key or "hidden", ride or "hidden"
	end
	return if not drives() and nearCar(root, false) then "grab" else "hidden", seat, what
end

local function say(text: string)
	local hud = script.Parent:FindFirstChild("HudController")
	if hud and hud:IsA("ModuleScript") then
		(require(hud) :: any).notice(text)
	end
end

-- Into the closest car, or out of the one we drive.
local function doDrive()
	local character, humanoid, root = me()
	if character and seated() then
		remote:FireServer("Drive")
		return
	end
	if character == nil or humanoid == nil or root == nil or myStunned(character) or character:GetAttribute("Carrying") then
		return
	end
	if not player:GetAttribute("InMatch") then
		say("Carros só na partida")
	elseif select(2, LiftController.state(character, root)) then
		remote:FireServer("Drive") -- takes the hand, or asks for it (the server tries a car first)
	elseif FlightController.isFlying() then
		local near, _, _, kind = nearCar(root, true)
		if character:GetAttribute("Channel") ~= "Ride" and near then
			say("Pouse para entrar " .. DriveConfig.of(kind).words[2])
		end
	elseif nearCar(root, true) then
		remote:FireServer("Drive")
	elseif HeavyController.beside(root.Position, 5) then
		say("Vá até a porta da frente para entrar")
	end
end

local function doGrab()
	local character, humanoid, root = me()
	if character and driving() then
		remote:FireServer("Grab")
		return
	end
	if character == nil or humanoid == nil or root == nil or myStunned(character) or seated() then
		return
	end
	if character:GetAttribute("Channel") == "Ride" then
		if LiftController.state(character, root) then
			remote:FireServer("Grab") -- a hand out, back in, or the passenger off
		elseif player:GetAttribute("InMatch") then
			say(if character:GetAttribute("RideCar") then "Nenhum aliado a pé por perto" else "Só dá para dar carona em cima de um carro comum")
		end
		return
	end
	if character:GetAttribute("Carrying") then
		local camera = Workspace.CurrentCamera
		local aim = if camera then camera.CFrame.LookVector else root.CFrame.LookVector
		local target = if inAir(humanoid) then pickAirTarget(character, root) else nil
		local targetRoot = target and target:FindFirstChild("HumanoidRootPart") :: BasePart?
		if targetRoot then
			aim = (targetRoot.Position - root.Position).Unit -- air aim help: the car goes for the target
		elseif not inAir(humanoid) then
			aim = Vector3.new(aim.X, math.max(aim.Y, -0.05), aim.Z) -- never straight into the floor
		end
		local f = flat(aim)
		root.CFrame = CFrame.lookAt(root.Position, root.Position + f)
		RigAnimator.play(character, "soco3", 0.12, 0.1)
		remote:FireServer("Grab", aim)
	elseif drives() then
		doDrive()
	elseif not player:GetAttribute("InMatch") then
		say("Carros só na partida")
	elseif carState(character, root) == "grab" then
		remote:FireServer("Grab")
	end
end

-- Thrown, or flying fast: the glass, panels and building parts just ahead stop colliding for this
-- body (the server breaks them / cuts the hole a moment later), so it goes through the wall instead
-- of bouncing off it. The ground, streets and cars still stop it.
local ghosted: { [BasePart]: number } = {}
local function passThrough(character: Model, root: BasePart)
	local t = os.clock()
	for part, untilT in ghosted do
		if t > untilT or part.Parent == nil then
			if part.Parent then
				part.CanCollide = true
			end
			ghosted[part] = nil
		end
	end
	if not player:GetAttribute("InMatch") or seated() then
		return -- DriveController opens the way for a car, the pilot for a passenger
	end
	local vel = root.AssemblyLinearVelocity
	local knocked = (character:GetAttribute("KnockUntil") or 0) > serverNow()
	if CombatRules.smashPower(vel.Magnitude, knocked, FlightController.isFlying()) <= 0 then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = { character }
	local reach = vel.Unit * (vel.Magnitude * 0.15 + 5)
	for _ = 1, 4 do
		params.FilterDescendantsInstances = skip
		local hit = Workspace:Raycast(root.Position, reach, params)
		if hit == nil then
			break
		end
		local part = hit.Instance
		local breakable = CollectionService:HasTag(part, "Breakable") or (part.Parent ~= nil and CollectionService:HasTag(part.Parent, "Breakable"))
		if not breakable and not Carve.eligible(part) then
			break -- the ground or a car: that stops you
		end
		part.CanCollide = false
		ghosted[part] = t + 1.2
		table.insert(skip, part)
	end
end

local function doM1(breaks: boolean?)
	local character, humanoid, root = me()
	if seated() then
		return
	end
	if character == nil or humanoid == nil or root == nil then
		return
	end
	if character:GetAttribute("Channel") == "Clash" then
		remote:FireServer("M1") -- the exchange of blows: every press counts
		return
	elseif myStunned(character) then
		if os.clock() - struckAt < 0.12 then
			remote:FireServer("M1") -- the two of us at the same moment: the server says
		end
		return
	end
	if character:GetAttribute("Carrying") then
		doGrab() -- with a car in the hands the punch throws it
		return
	end
	if WebController.attack() then
		return
	end
	local sky = upThere(character, root)
	local id = character:GetAttribute("CharacterId")
	local style = BrawlData.style(id, sky)
	local now = os.clock()
	if breaks and (sky or style.ends == nil or style.ends["break"] == nil or now < predicted.nextSwingAt or humanoid.FloorMaterial == Enum.Material.Air) then
		return
	end
	local step = CombatRules.m1(predicted, now, nil, style)
	if step == nil then
		return
	end
	if breaks then
		punchAt = math.huge -- once for each time it is held
		local own = BrawlData.blow(style, M1.steps, "break")
		predicted.combo, predicted.nextSwingAt, predicted.swingUntil = M1.steps, now + own.wait, now + own.contact + 0.1
		RigAnimator.play(character, own.clip, own.contact, 0)
		SoundKit.play("SwingHeavy", root.Position)
		push(flat(root.CFrame.LookVector) * 16, own.contact, true)
		remote:FireServer("M1", targetsInFront(character, root, M1.range), "break", false)
		return
	end
	local flying = FlightController.isFlying()
	local airborne = humanoid.FloorMaterial == Enum.Material.Air and not flying
	local jumpHeld = UserInputService:IsKeyDown(Enum.KeyCode.Space) or TouchController.isHeld("Jump")
	local ends = if sky then finalAsked(jumpHeld) else nil
	local mode = ends or CombatRules.finisherMode(airborne, jumpHeld, false)
	local blow = BrawlData.blow(style, step, mode)
	local clip = Poses.blow(style, step, mode)
	local heavy = step == M1.steps
	if clinging(character) then -- hanging on to somebody: the body stays where it is
		RigAnimator.play(character, Poses.cling(step), blow.contact, 0)
		SoundKit.play(if heavy then "SwingHeavy" else "Swing", root.Position)
		remote:FireServer("M1", targetsInFront(character, root, M1.range), false, true)
		return
	end
	if sky and heavy then
		ending = { mode = mode, at = now, dived = false }
	end
	local target = if inAir(humanoid) then pickAirTarget(character, root) else nil
	local targetRoot = target and target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if targetRoot then
		-- in the air the punch goes after them, wherever they move meanwhile
		local A = CombatConfig.AirAssist
		local travel = math.max((targetRoot.Position - root.Position).Magnitude - blow.gap, 0)
		local before = math.clamp(travel / A.homingTop - blow.contact, 0, A.homingMax) -- a long way: the blow starts a little later
		local seconds = before + blow.contact
		local speed = math.clamp(travel / seconds * 1.35, 45, A.homingTop)
		local p = root.Position
		if not flying then
			root.CFrame = CFrame.lookAt(p, Vector3.new(targetRoot.Position.X, p.Y, targetRoot.Position.Z))
		end
		if flying then
			FlightController.follow(targetRoot, blow.gap, speed, seconds + 0.06)
		elseif sky or travel > 0.5 then
			reachFor = { part = targetRoot, gap = blow.gap, speed = speed, untilT = now + seconds + 0.06 }
			WebController.rest(seconds + 0.1)
		end
		predicted.nextSwingAt += before
		RigAnimator.play(character, clip, seconds, 0)
		local function go()
			local c, _, r = me()
			if c == nil or r == nil or (before > 0 and myStunned(c)) then
				return
			end
			SoundKit.play(if heavy then "SwingHeavy" else "Swing", r.Position)
			remote:FireServer("M1", { target }, ends or jumpHeld, airborne)
		end
		if before > 0.02 then
			task.delay(before, go)
		else
			go()
		end
		return
	end
	local near = aimAssist(character, root)
	RigAnimator.play(character, clip, blow.contact, 0)
	SoundKit.play(if heavy then "SwingHeavy" else "Swing", root.Position)
	-- a step that ends where this blow needs him to be
	local lunge = M1.lunge
	if near then
		lunge = math.clamp(((near.Position - root.Position).Magnitude - blow.gap + 0.3) / blow.contact, 0, 55)
	end
	push(flat(root.CFrame.LookVector) * lunge, math.max(blow.contact, 0.12), true)
	local others = targetsInFront(character, root, M1.range)
	local model = if near then near.Parent else nil
	if near and model and model:IsA("Model") and (near.Position - root.Position).Magnitude < blow.gap + 7 and not table.find(others, model) then
		table.insert(others, 1, model)
	end
	remote:FireServer("M1", others, ends or jumpHeld, airborne)
end

-- Holding the punch after a final down: down with them to the street.
local function stepDive(character: Model, t: number)
	local e = ending
	if e and e.mode == "down" and not e.dived and punchDown and t - e.at > 0.42 and t - e.at < 1 and (character:GetAttribute("ChaseUntil") or 0) > serverNow() then
		e.dived = true
		remote:FireServer("Dash", "F")
	end
end

-- Who does not fly, on the ground, looking at somebody up there: the jump goes to them.
local function leapTarget(character: Model, humanoid: Humanoid, root: BasePart): Model?
	if character:GetAttribute("CanFly") == true or inAir(humanoid) or not player:GetAttribute("InMatch") or seated() then
		return nil
	elseif (character:GetAttribute("LeapAt") or 0) > serverNow() or character:GetAttribute("Channel") ~= nil or character:GetAttribute("Carrying") then
		return nil
	end
	local camera = Workspace.CurrentCamera
	local look = if camera then camera.CFrame.LookVector else root.CFrame.LookVector
	local models, positions = airCandidates(character)
	local best, bestDot = nil :: Model?, -1
	for i, model in models do
		local d = positions[i] - root.Position
		if d.Magnitude > 1 and AirRules.canLeap(root.Position, look, positions[i]) and d.Unit:Dot(look) > bestDot then
			best, bestDot = model, d.Unit:Dot(look)
		end
	end
	return best
end

local function jumpDown()
	if WebController.press() or WebController.tied() then
		return
	end
	local character, humanoid, root = me()
	if character == nil or humanoid == nil or root == nil or myStunned(character) or predicted.blocking then
		return
	end
	local target = leapTarget(character, humanoid, root)
	if target then
		remote:FireServer("Leap", target)
	end
end

local function setBlock(on: boolean)
	local character = me()
	if character == nil or (on and seated()) then
		return
	end
	WebController.reel(on)
	if on and WebController.tied() then
		return -- on a web the same button pulls the line in
	end
	if on and (myStunned(character) or os.clock() < predicted.swingUntil) then
		return
	end
	predicted.blocking = on
	remote:FireServer("Block", on)
end

local function doDash()
	local character, humanoid, root = me()
	if seated() then
		return
	elseif WebController.tied() then
		WebController.pay(true) -- and this one lets it out
		return
	end
	if character == nil or humanoid == nil or root == nil then
		return
	end
	local thrownAt = character:GetAttribute("ThrownAt")
	if type(thrownAt) == "number" and serverNow() - thrownAt >= AirRules.RECOVER.from and serverNow() - thrownAt <= AirRules.RECOVER.to then
		remote:FireServer("Dash", "F") -- thrown: stops there
		return
	elseif myStunned(character) or clinging(character) then
		return
	end
	local side = CombatRules.dashDirection(root.CFrame:VectorToObjectSpace(moveVector(humanoid)))
	if (character:GetAttribute("ChaseUntil") or 0) > serverNow() and side ~= "L" and side ~= "R" then
		remote:FireServer("Dash", "F") -- after whoever was just thrown
		return
	end
	local t = os.clock()
	if t < predicted.dashReadyAt then
		return
	end
	local localMove = root.CFrame:VectorToObjectSpace(moveVector(humanoid))
	local dir = CombatRules.dashDirection(localMove)
	if FlightController.isFlying() then
		-- in the air: sideways = barrel roll (dash cooldown), otherwise Impulso (its own cooldown)
		if dir == "L" or dir == "R" then
			predicted.dashReadyAt = t + DASH.cooldown
			FlightController.roll(if dir == "R" then 1 else -1)
		else
			FlightController.impulse()
		end
		return
	end
	predicted.dashReadyAt = t + DASH.cooldown
	local vec = CombatRules.dashVector(root.CFrame, dir)
	local speed = if dir == "L" or dir == "R" then DASH.sideSpeed else DASH.speed
	push(flat(vec) * speed, DASH.duration, true)
	RigAnimator.play(character, Poses.dash(dir), 0, DASH.duration)
	SoundKit.play("Dash", root.Position)
	CombatVfx.streak(root.Position, root.Position + flat(vec) * speed * DASH.duration, Color3.fromRGB(226, 222, 212))
	remote:FireServer("Dash", dir)
end

local function doAbility(slot: string)
	local character, humanoid, root = me()
	if character == nil or humanoid == nil or root == nil or myStunned(character) or predicted.blocking then
		return
	end
	if not player:GetAttribute("InMatch") or character:GetAttribute("Carrying") then
		return -- the lobby has punches only; a car in the hands takes both of them
	end
	local def = myDef()
	local ability = def and def.abilities[slot]
	if ability == nil then
		return
	end
	if slot == "G" then
		if not player:GetAttribute("InMatch") or (player:GetAttribute("Charge") or 0) < 1 then
			return
		end
	else
		local readyAt = player:GetAttribute(`Cooldown_{slot}`)
		if type(readyAt) == "number" and readyAt > serverNow() then
			return
		end
	end
	local spec = AbilityKit.get(ability, slot)
	if driving() and not AbilityKit.atWheel(spec.kind) then
		return -- at the wheel: the quick shots, and out through the roof
	elseif character:GetAttribute("Lifted") and not AbilityKit.onLift(spec.kind) then
		return -- on someone's car: the shots, and off on the eye beams
	end
	if ChannelController.handles(spec.kind) then
		ChannelController.press(slot, spec) -- the hero kits: held keys, live aim, own movement
		return
	end
	local camera = Workspace.CurrentCamera
	local aim = if camera then camera.CFrame.LookVector else root.CFrame.LookVector
	-- air aim help: abilities go for the picked target
	local target = if inAir(humanoid) then pickAirTarget(character, root) else nil
	local targetRoot = target and target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if targetRoot and (targetRoot.Position - root.Position).Magnitude > 0.5 then
		aim = (targetRoot.Position - root.Position).Unit
	end
	if spec.kind ~= "projectile" and not (spec.kind == "dash" and (spec.dir == "look" or targetRoot ~= nil)) then
		aim = flat(aim)
	end
	if spec.kind == "dash" or spec.kind == "pull" or spec.kind == "projectile" or spec.kind == "area" then
		local p = root.Position
		local f = flat(aim)
		root.CFrame = CFrame.lookAt(p, p + f)
	end
	local windup = spec.windup or 0.1
	RigAnimator.play(character, Poses.ability(spec.pose or "Point"), math.max(windup, 0.08), math.clamp(spec.duration or 0.2, 0.1, 0.9))
	if spec.kind == "dash" and not spec.blink then
		local dirVec = if spec.dir == "up" then (flat(aim) * 0.45 + Vector3.yAxis).Unit elseif spec.dir == "look" then aim else flat(aim)
		task.delay(windup, function()
			push(dirVec * (spec.speed or 80), spec.duration or 0.3, spec.dir == "forward")
		end)
	end
	remote:FireServer("Ability", slot, aim)
end

-- Server reports -----------------------------------------------------------------------------------

local function onFx(kind: string, p: any)
	if type(p) ~= "table" then
		return
	end
	local character = player.Character
	if kind == "Swing" then
		if p.who ~= character and typeof(p.who) == "Instance" then
			local style = BrawlData.byId(p.style)
			local step = tonumber(p.step) or 1
			RigAnimator.play(p.who, if clinging(p.who) then Poses.cling(step) else Poses.blow(style, step, p.mode), BrawlData.blow(style, step, p.mode).contact, 0)
		end
	elseif kind == "Pose" then
		if p.guessed and p.who == character and RigAnimator.doing(p.who) == Poses.ability(p.pose) then
			return -- already doing it since the key went down
		elseif typeof(p.who) == "Instance" and type(p.pose) == "string" then
			RigAnimator.play(p.who, Poses.ability(p.pose), tonumber(p.contact) or 0.1, math.clamp(tonumber(p.hold) or 0.12, 0, 2))
		end
	elseif kind == "Hit" then
		if p.tick then
			return -- one of many: the beam itself shows it
		end
		if p.kept then
			return -- paralysed: ColoradoVfx shows the blows that are being kept
		end
		local pos = if typeof(p.pos) == "Vector3" then p.pos else nil
		local color = if typeof(p.color) == "Color3" then p.color else Color3.new(1, 1, 1)
		if pos then
			if p.dodged then
				CombatVfx.streak(pos, pos + Vector3.new(0, 2, 0), Color3.fromRGB(150, 186, 226))
			elseif p.blocked then
				CombatVfx.burst(pos, Color3.fromRGB(150, 186, 226), false)
			else
				CombatVfx.burst(pos, color, p.heavy or p.broke)
				if (p.heavy or p.broke) and not p.sky then -- up there no street answers
					CombatVfx.ground(pos - Vector3.new(0, 2.5, 0), if p.broke then 7 else 5, color)
				end
			end
		end
		if typeof(p.victim) == "Instance" and p.victim:IsA("Model") then
			if not p.dodged and not p.blocked then
				CombatVfx.flash(p.victim)
			end
			if type(p.react) == "string" and ClipPlayer.exists(p.react) then
				RigAnimator.react(p.victim, p.react, p.side == -1)
				local from = if typeof(p.attacker) == "Instance" and p.attacker:IsA("Model") then p.attacker:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if pos and from and (pos - from.Position).Magnitude > 0.5 then
					local dir = (pos - from.Position).Unit
					VariantVfx.play("Punch", pos - dir * 0.9 + Vector3.new(0, 0.6, 0), dir, math.clamp(tonumber(p.size) or 1, 0.6, 2) * 0.9)
				end
			end
			if p.broke then
				RigAnimator.play(p.victim, "guarda_quebrada", 0.08, CombatConfig.Block.breakStun - 0.5)
			end
		end
		local involved = p.victim == character or p.attacker == character
		if involved and not p.dodged then
			for _, who in { p.victim, p.attacker } do
				if typeof(who) == "Instance" and who:IsA("Model") then
					RigAnimator.freeze(who, CombatConfig.HitStop * (if p.heavy then 1.6 else 1))
				end
			end
			local shake = if p.heavy or p.broke then CombatConfig.Shake.heavy else CombatConfig.Shake.light
			CombatVfx.shake(if p.victim == character then shake else shake * 0.6)
		end
	elseif kind == "Ability" then
		local who = p.who
		if typeof(who) ~= "Instance" or not who:IsA("Model") then
			return
		end
		local root = who:FindFirstChild("HumanoidRootPart") :: BasePart?
		local color = if typeof(p.color) == "Color3" then p.color else Color3.new(1, 1, 1)
		local pose = p.pose or (if ChannelController.handles(p.kind) then nil else "Point")
		if who ~= character and not p.echo and pose then
			RigAnimator.play(who, Poses.ability(pose), math.max(p.windup or 0.1, 0.08), math.clamp(p.duration or 0.2, 0.1, 0.9))
		end
		if root and (p.kind == "area" or p.kind == "status" or p.kind == "shield") then
			task.delay(if p.echo then 0 else (p.windup or 0.1), function()
				local at = if typeof(p.pos) == "Vector3" then p.pos else root.Position
				CombatVfx.ground(at - Vector3.new(0, 2.6, 0), if type(p.radius) == "number" then p.radius else 6, color)
			end)
		end
	elseif kind == "Impact" then
		if typeof(p.pos) == "Vector3" then
			local color = if typeof(p.color) == "Color3" then p.color else Color3.new(1, 1, 1)
			CombatVfx.burst(p.pos, color, (p.size or 0) > 3)
			if (p.size or 0) > 3 then
				CombatVfx.ground(p.pos, p.size, color)
			end
		end
	elseif kind == "ClashPress" then
		CombatVfx.shake(CombatConfig.Shake.light * 0.7)
		local r = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r then
			SoundKit.play("Swing", r.Position)
		end
	elseif kind == "Leg" and p.through then
		drive, held, reachFor = nil, nil, nil
		ragdollUntil = if ragdollUntil > 0 then 1e-3 else 0
	elseif kind == "Dash" then
		if (p.dir == "L" or p.dir == "R") and p.who ~= character and typeof(p.who) == "Instance" then
			local r = p.who:FindFirstChild("HumanoidRootPart") :: BasePart? -- a roll to the side: the punch loses them
			if r then
				FlightController.lose(r)
				if reachFor and reachFor.part == r then
					reachFor = nil
				end
			end
		end
		if p.who ~= character and typeof(p.who) == "Instance" and type(p.dir) == "string" then
			RigAnimator.play(p.who, Poses.dash(p.dir), 0, DASH.duration)
		end
	elseif kind == "Impulse" then
		if p.who ~= character and typeof(p.pos) == "Vector3" and typeof(p.who) == "Instance" then
			local r = p.who:FindFirstChild("HumanoidRootPart") :: BasePart?
			local dir = if r then r.AssemblyLinearVelocity else Vector3.zero
			CombatVfx.impulse(p.pos, if dir.Magnitude > 1 then dir else Vector3.new(0, 0, -1))
		end
	elseif kind == "Freeze" then
		if p.who == character then
			drive, held, reachFor = nil, nil, nil
			ragdollUntil = if ragdollUntil > 0 then 1e-3 else 0 -- back on its feet at once
			predicted.blocking = false
		end
	elseif kind == "Knock" then
		local _, humanoid, root = me()
		if humanoid == nil or root == nil or typeof(p.vel) ~= "Vector3" or seated() then
			return
		end
		local seconds = if type(p.seconds) == "number" then math.clamp(p.seconds, 0.1, 2) else 0.5
		local hold = if typeof(p.hold) == "Vector3" then p.hold else nil
		local face = if typeof(p.face) == "Vector3" then p.face else root.Position + root.CFrame.LookVector
		drive, reachFor = nil, nil
		if hold and p.air then
			struckAt = os.clock()
		end
		if FlightController.isFlying() then
			-- a hit never ends a flight: held in the air, or thrown and tumbling
			if hold then
				FlightController.hold(hold, face, seconds)
			elseif p.vel.Magnitude > 1 then
				FlightController.knock(p.vel, CombatConfig.Knock.tumbleSeconds)
			end
			return
		end
		if hold then
			held = { point = hold, face = face, untilT = os.clock() + seconds, air = p.air == true }
			return
		end
		held = nil
		root.AssemblyLinearVelocity = p.vel
		if p.down then
			ragdollUntil = if ragdollUntil > 0 then 1e-3 else 0 -- lies there by itself (RigAnimator), the body upright
			return
		elseif p.stands then -- pushed back on the feet
			drive = { vel = p.vel, untilT = os.clock() + 0.26, keepY = true }
			local f = flat(face - root.Position)
			root.CFrame = CFrame.lookAt(root.Position, root.Position + f)
			return
		end
		if p.ragdoll then
			ragdollUntil = os.clock() + CombatConfig.Knock.ragdollSeconds
			humanoid.PlatformStand = true
		end
	end
end

-- Per frame: own movement drive, ragdoll end, pose engine, shields, fades, blindness -------------------

local function trackAll()
	for _, model in Workspace:GetChildren() do
		if model:IsA("Model") and model:FindFirstChildOfClass("Humanoid") then
			RigAnimator.track(model)
		end
	end
	local lobby = Workspace:FindFirstChild("Lobby")
	local dummies = lobby and lobby:FindFirstChild("Dummies", true)
	if dummies then
		for _, model in dummies:GetChildren() do
			if model:IsA("Model") then
				RigAnimator.track(model)
			end
		end
	end
end

local function updateStatusVisuals(t: number)
	for model in RigAnimator.tracked() do
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		local shielded = (model:GetAttribute("ShieldUntil") or 0) > t
		local bubble = bubbles[model]
		if shielded and root then
			if bubble == nil then
				local torso = model:FindFirstChild("Torso") :: BasePart?
				local b = Instance.new("Part")
				b.Shape = Enum.PartType.Ball
				b.Size = Vector3.one * 7
				b.Material = Enum.Material.SmoothPlastic
				b.Color = if torso then torso.Color:Lerp(Color3.new(1, 1, 1), 0.5) else Color3.new(1, 1, 1)
				b.Transparency = 0.82
				b.Anchored = true
				b.CanCollide = false
				b.CanQuery = false
				b.CanTouch = false
				b.CastShadow = false
				b.Parent = Workspace.CurrentCamera
				bubbles[model] = b
				bubble = b
			end
			(bubble :: Part).CFrame = root.CFrame
		elseif bubble then
			bubble:Destroy()
			bubbles[model] = nil
		end
		local fadeUntil = model:GetAttribute("FadeUntil") or 0
		local fade = if fadeUntil > t then (model:GetAttribute("Fade") or 0.6) else 0
		if model == player.Character and fade > 0 then
			fade = math.min(fade, 0.5) -- you still see yourself
		end
		if model:GetAttribute("_fade") ~= fade then
			model:SetAttribute("_fade", fade)
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
					part.LocalTransparencyModifier = fade
				end
			end
		end
	end
	for model, bubble in bubbles do
		if model.Parent == nil then
			bubble:Destroy()
			bubbles[model] = nil
		end
	end
	local character = player.Character
	local blind = character ~= nil and (character:GetAttribute("BlindUntil") or 0) > t
	if blind and blindFx == nil then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "Blind"
		cc.Brightness = -0.32
		cc.Saturation = -0.7
		cc.Contrast = 0.1
		cc.Parent = Workspace.CurrentCamera
		blindFx = cc
	elseif not blind and blindFx then
		blindFx:Destroy()
		blindFx = nil
	end
end

local function onRender(dt: number)
	local camera = Workspace.CurrentCamera
	RigAnimator.step(dt, if camera then camera.CFrame.Position else Vector3.zero)
	CombatVfx.applyShake(dt)
end

-- Brackets on the target the air aim help would take.
local function updateMarker(character: Model?, humanoid: Humanoid?, root: BasePart?)
	if marker == nil then
		local playerGui = player:FindFirstChild("PlayerGui")
		marker = playerGui and playerGui:FindFirstChild("AimMarker") :: BillboardGui?
		if marker == nil then
			return
		end
	end
	local m = marker :: BillboardGui
	local target = if character and humanoid and root then (if inAir(humanoid) then pickAirTarget(character, root) else leapTarget(character, humanoid, root)) else nil
	local targetRoot = target and target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if targetRoot then
		m.Adornee = targetRoot
		m.Enabled = true
	else
		m.Enabled = false
		m.Adornee = nil
	end
end

local lastTrack = 0
local lastMarker = 0
local lastCarScan = 0
local function onHeartbeat(dt: number)
	local t = os.clock()
	local character, humanoid, root = me()
	if held and root then
		if t < held.untilT then
			-- held in front of the attacker by a combo; in the air we hang there (gravity cancelled)
			local toPoint = held.point - root.Position
			local v = toPoint * 14
			if v.Magnitude > 60 then
				v = v.Unit * 60
			end
			if held.air then
				root.AssemblyLinearVelocity = v + Vector3.new(0, Workspace.Gravity * dt, 0)
			else
				root.AssemblyLinearVelocity = Vector3.new(v.X, root.AssemblyLinearVelocity.Y, v.Z)
			end
			local f = flat(held.face - root.Position)
			root.CFrame = CFrame.lookAt(root.Position, root.Position + f)
		else
			held = nil
		end
	end
	if character and root and humanoid and held == nil and not FlightController.isFlying() then
		-- who cannot fly, up there while the blows land: goes after them, or hangs where it is
		local go = reachFor
		if go and (t >= go.untilT or go.part.Parent == nil or myStunned(character)) then
			reachFor, go = nil, nil
		end
		local hanging = (character:GetAttribute("HangUntil") or 0) > serverNow()
		local own = character:GetAttribute("Channel")
		if go then
			root.AssemblyLinearVelocity = LegRules.approach(root.Position, go.part.Position, go.gap, go.speed) + Vector3.new(0, Workspace.Gravity * dt, 0)
		elseif hanging and own == nil and not WebController.tied() and drive == nil and not character:GetAttribute("Grabbed") and humanoid.FloorMaterial == Enum.Material.Air and (character:GetAttribute("KnockUntil") or 0) < serverNow() then
			local move = moveVector(humanoid)
			local v = root.AssemblyLinearVelocity:Lerp(Vector3.new(move.X, 0, move.Z) * 14, 1 - math.exp(-dt * 12))
			root.AssemblyLinearVelocity = v + Vector3.new(0, Workspace.Gravity * dt, 0)
		end
	end
	if character then
		stepDive(character, t)
		if punchDown and t - punchAt >= HOLD then
			doM1(true)
		end
	end
	if t - lastMarker > 0.08 then
		lastMarker = t
		updateMarker(character, humanoid, root)
	end
	if character and root then
		passThrough(character, root)
		if t - lastCarScan > 0.2 then
			lastCarScan = t
			TouchController.setCar(carState(character, root))
		end
	else
		LiftController.show(nil, nil)
	end
	if drive and root then
		if t < drive.untilT then
			local v = drive.vel
			if drive.keepY then
				v = Vector3.new(v.X, root.AssemblyLinearVelocity.Y, v.Z)
			end
			root.AssemblyLinearVelocity = v
		else
			drive = nil
		end
	end
	if humanoid and ragdollUntil > 0 and t >= ragdollUntil then
		ragdollUntil = 0
		humanoid.PlatformStand = false
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
	if t - lastTrack > 0.5 then
		lastTrack = t
		trackAll()
	end
	updateStatusVisuals(serverNow())
end

-- Input --------------------------------------------------------------------------------------------

local KEY_ABILITY = {
	[Enum.KeyCode.Q] = "Q",
	[Enum.KeyCode.E] = "E",
	[Enum.KeyCode.R] = "R",
	[Enum.KeyCode.G] = "G",
	[Enum.KeyCode.ButtonX] = "Q",
	[Enum.KeyCode.ButtonY] = "E",
	[Enum.KeyCode.ButtonR1] = "R",
	[Enum.KeyCode.ButtonL1] = "G",
}

local function onInputBegan(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if not TouchController.isActive() then
			punchDown, punchAt = true, os.clock()
			doM1()
		end
		return
	end
	local key = input.KeyCode
	if key == Enum.KeyCode.ButtonR2 then
		punchDown, punchAt = true, os.clock()
		doM1()
	elseif key == Enum.KeyCode.Space or key == Enum.KeyCode.ButtonA then
		jumpDown()
	elseif key == Enum.KeyCode.F or key == Enum.KeyCode.ButtonL2 then
		setBlock(true)
	elseif key == Enum.KeyCode.LeftControl or key == Enum.KeyCode.RightControl or key == Enum.KeyCode.ButtonB then
		doDash()
	elseif key == Enum.KeyCode.V or key == Enum.KeyCode.DPadUp then
		doGrab()
	elseif key == Enum.KeyCode.T or key == Enum.KeyCode.DPadRight then
		doDrive()
	elseif KEY_ABILITY[key] then
		doAbility(KEY_ABILITY[key])
	end
end

local function onInputEnded(input: InputObject)
	local key = input.KeyCode
	if input.UserInputType == Enum.UserInputType.MouseButton1 or key == Enum.KeyCode.ButtonR2 then
		punchDown = false
	elseif key == Enum.KeyCode.F or key == Enum.KeyCode.ButtonL2 then
		setBlock(false)
	elseif key == Enum.KeyCode.LeftControl or key == Enum.KeyCode.RightControl or key == Enum.KeyCode.ButtonB then
		WebController.pay(false)
	elseif KEY_ABILITY[key] then
		ChannelController.release(KEY_ABILITY[key])
	end
end

local function onTouchAction(name: string, down: boolean)
	if name == "M1" then
		punchDown = down
		if down then
			punchAt = os.clock()
			doM1()
		end
	elseif name == "Jump" then
		if down then
			jumpDown()
		else
			WebController.release()
		end
	elseif name == "Block" then
		setBlock(down)
	elseif name == "Dash" then
		if down then
			doDash()
		else
			WebController.pay(false)
		end
	elseif name == "Grab" and down then
		doGrab()
	elseif name == "Drive" and down then
		doDrive()
	elseif name == "Q" or name == "E" or name == "R" or name == "G" then
		if down then
			doAbility(name)
		else
			ChannelController.release(name)
		end
	end
end

function CombatController.start()
	remote = Net.get("Combat")
	Net.get("CombatFx").OnClientEvent:Connect(onFx)
	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.InputEnded:Connect(onInputEnded)
	TouchController.action:Connect(onTouchAction)
	-- after the camera has moved, so the shake is not undone
	RunService:BindToRenderStep("CombatPoses", Enum.RenderPriority.Camera.Value + 1, onRender)
	RunService.Heartbeat:Connect(onHeartbeat)
	CombatVfx.setOptions({ reduceFlashes = SettingsController.get("reduceFlashes"), cameraShake = SettingsController.get("cameraShake") })
	SettingsController.changed:Connect(function(key: string, value: any)
		if key == "reduceFlashes" or key == "cameraShake" then
			CombatVfx.setOptions({ [key] = value })
		end
	end)
	player.CharacterAdded:Connect(function()
		predicted = CombatRules.newState()
		drive, held, reachFor, ending = nil, nil, nil, nil
		ragdollUntil = 0
		punchDown = false
	end)
	trackAll()
	task.spawn(ClipPlayer.warmUp)
end

return CombatController

--!strict
-- The own character's side of the hero abilities (LaserKit, MagnetKit, ColoradoKit, VariantKit on the server): key down and up,
-- the aim while something runs, and the movement only this client can do.
--   * press / release come from CombatController's input
--   * Aim is sent about 15 times a second while the character attribute Channel is set
--   * thrust: a jump off the ground on the eye beams, then a hover while the key is held; the continuous
--     beam aimed at the ground hovers too, lower
--   * overheating: the screen goes dark until BlindUntil and clears slowly

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = Shared:WaitForChild("Combat")
local CombatConfig = require(Combat:WaitForChild("CombatConfig"))
local AbilityKit = require(Combat:WaitForChild("AbilityKit"))
local CombatRules = require(Combat:WaitForChild("CombatRules"))
local Poses = require(Combat:WaitForChild("Poses"))
local RigAnimator = require(Combat:WaitForChild("RigAnimator"))
local VfxKit = require(Shared:WaitForChild("Vfx"):WaitForChild("VfxKit"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))

local FlightController = require(script.Parent:WaitForChild("FlightController"))
local HeroFxController = require(script.Parent:WaitForChild("HeroFxController"))
local MovementController = require(script.Parent:WaitForChild("MovementController"))
local TouchController = require(script.Parent:WaitForChild("TouchController"))

local THRUST = CombatConfig.Thrust
local AIM_EVERY = 1 / 15
local AIM_REACH = 500
local GROUND_REACH = 160
local CONFIRM = 0.6 -- seconds the server has to confirm a thrust that already started here
local CLEAR_SECONDS = 1.3 -- the sight coming back

local KINDS = { bolts = true, beam = true, thrust = true, metalThrow = true, metalBall = true, metalRide = true, skyfall = true, hammer = true, horn = true, antennae = true, surprise = true,
	flurry = true, riposte = true, skybreak = true, supremacy = true, wreck = true, debris = true, meteorfall = true, ruin = true,
	swoop = true, zigzag = true, snatch = true, hunt = true, feint = true, quake = true, intercept = true, dominion = true,
	maul = true, breaker = true, stalk = true, execution = true,
	orbit = true, pursuit = true, express = true, relentless = true,
	webdance = true, webwhip = true, ambush = true, webstorm = true,
	hoist = true, charge = true, sweep = true, haul = true, capture = true, -- the forms for the street (AbilityKit.grounded)
}
local FACES_AIM = { Volley = true, Beam = true, Solar = true, Hold = true, Ball = true, Skyfall = true, Horn = true, Debris = true, Wreck = true, Riposte = true }

local player = Players.LocalPlayer
local ChannelController = {}
ChannelController.aimOverride = nil :: (() -> Vector3)? -- DriveController aims with the mouse
ChannelController.guess = nil :: ((spec: any, aim: Vector3) -> (string?, number?))? -- ColoradoController: which move the hammer will be

local remote: RemoteEvent
local held: { slot: string, spec: any }? = nil
local thrust: { since: number, confirmed: boolean, slot: string }? = nil
local facing = false -- AutoRotate is off because of us
local sinceAim = 0
local sentAim = Vector3.zero
local veil: Frame? = nil
local blur: BlurEffect? = nil
local blindUntil = 0

local function me(): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid == nil or humanoid.Health <= 0 then
		return nil, nil, nil
	end
	return character, humanoid, root
end

-- Someone else moves this body: at the wheel, or holding on to a flying hero.
local function driving(): boolean
	return player:GetAttribute("AtWheel") == true or player:GetAttribute("Lifted") == true
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
end

-- Does this module run abilities of that kind?
function ChannelController.handles(kind: any): boolean
	return KINDS[kind] == true
end

-- From the eyes to what the middle of the screen points at.
function ChannelController.aim(): Vector3
	if ChannelController.aimOverride then
		return ChannelController.aimOverride()
	end
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if camera == nil or character == nil or head == nil then
		return Vector3.new(0, 0, -1)
	end
	local look = camera.CFrame.LookVector
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, VfxKit.folder() }
	-- start level with the head, so nothing between the camera and the body counts
	local ahead = math.max((head.Position - camera.CFrame.Position):Dot(look), 0)
	local origin = camera.CFrame.Position + look * ahead
	local hit = Workspace:Raycast(origin, look * AIM_REACH, params)
	local to = (if hit then hit.Position else origin + look * AIM_REACH) - head.Position
	return if to.Magnitude > 2 and to.Unit:Dot(look) > 0.2 then to.Unit else look
end

local function groundUnder(character: Model, root: BasePart): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, VfxKit.folder() }
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -GROUND_REACH, 0), params)
	return if hit then hit.Position else nil
end

-- Hangs the body `height` studs over the ground, steered by the stick / keys.
local function hover(character: Model, humanoid: Humanoid, root: BasePart, height: number, dt: number)
	local move = if TouchController.isActive() then TouchController.moveVector() else humanoid.MoveDirection
	local ground = groundUnder(character, root)
	local now = root.AssemblyLinearVelocity
	local climb = CombatRules.hoverClimb(if ground then root.Position.Y - ground.Y else nil, height)
	local goal = Vector3.new(move.X * THRUST.speed, climb, move.Z * THRUST.speed)
	local v = now:Lerp(goal, 1 - math.exp(-dt * THRUST.accel))
	root.AssemblyLinearVelocity = v + Vector3.new(0, Workspace.Gravity * dt, 0)
end

local function startThrust(slot: string, humanoid: Humanoid, root: BasePart)
	local camera = Workspace.CurrentCamera
	local move = if TouchController.isActive() then TouchController.moveVector() else humanoid.MoveDirection
	local push = if move.Magnitude > 0.1 then move.Unit * THRUST.blastForward else Vector3.zero
	if FlightController.isFlying() then
		return
	end
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X * 0.5, THRUST.blastUp, root.AssemblyLinearVelocity.Z * 0.5) + push
	if camera then
		local f = flat(camera.CFrame.LookVector)
		root.CFrame = CFrame.lookAt(root.Position, root.Position + f)
	end
	thrust = { since = os.clock(), confirmed = false, slot = slot }
end

-- The key went down. CombatController already checked stun, block and cooldown.
function ChannelController.press(slot: string, spec: any)
	local character, humanoid, root = me()
	if character == nil or humanoid == nil or root == nil then
		return
	end
	local aim = ChannelController.aim()
	local channel = character:GetAttribute("Channel")
	if channel ~= nil then
		if channel == "Ride" and spec.kind == "metalRide" then
			remote:FireServer("Ability", slot, aim) -- throw the car we stand on
		elseif (channel == "Carry" or channel == "Haul") and spec.kind == "snatch" then
			remote:FireServer("Ability", slot, aim) -- let go of whoever we carry
		end
		return
	end
	if (character:GetAttribute("OverheatUntil") or 0) > Workspace:GetServerTimeNow() then
		return
	end
	if not FlightController.isFlying() and humanoid.FloorMaterial ~= Enum.Material.Air then
		spec = AbilityKit.grounded(spec)
	end
	held = { slot = slot, spec = spec }
	sentAim = aim
	remote:FireServer("Ability", slot, aim)
	if spec.pose then
		local pose, contact = nil, nil
		if ChannelController.guess then
			pose, contact = ChannelController.guess(spec, aim)
		end
		RigAnimator.play(character, Poses.ability(pose or spec.pose), math.max(contact or spec.contact or spec.windup or 0.1, 0.08), math.clamp(spec.duration or 0.12, 0.12, 0.9))
	end
	if spec.kind == "thrust" and driving() then
		thrust = { since = os.clock(), confirmed = false, slot = slot } -- the server throws us out first
	elseif spec.kind == "thrust" then
		startThrust(slot, humanoid, root)
	end
end

-- The key came up.
function ChannelController.release(slot: string)
	local h = held
	if h == nil or h.slot ~= slot then
		return
	end
	held = nil
	if h.spec.hold then
		remote:FireServer("Release", slot, ChannelController.aim())
	end
	if thrust and thrust.slot == slot then
		thrust = nil
	end
end

local function stepAim(character: Model, dt: number): Vector3
	local aim = ChannelController.aim()
	RigAnimator.setAim(character, aim)
	sinceAim += dt
	if sinceAim >= AIM_EVERY and aim:Dot(sentAim) < 0.99998 then
		sinceAim = 0
		sentAim = aim
		remote:FireServer("Aim", aim)
	end
	return aim
end

local function setFacing(on: boolean, humanoid: Humanoid)
	if facing == on then
		return
	end
	facing = on
	humanoid.AutoRotate = not on and not MovementController.isLocked() and not driving()
end

local function step(dt: number)
	local character, humanoid, root = me()
	if character == nil or humanoid == nil or root == nil then
		held, thrust = nil, nil
		return
	end
	local channel = character:GetAttribute("Channel")
	local running = type(channel) == "string" and channel ~= "Blind"
	local aim: Vector3? = nil
	if running then
		aim = stepAim(character, dt)
	else
		RigAnimator.setAim(character, nil)
	end
	local stunned = (character:GetAttribute("StunUntil") or 0) > Workspace:GetServerTimeNow()
	local flying = FlightController.isFlying()

	-- the body turns with what it does
	local face = running and FACES_AIM[channel :: string] == true and not flying and not stunned and not driving()
	setFacing(face, humanoid)
	if face and aim then
		local goal = CFrame.lookAt(root.Position, root.Position + flat(aim))
		root.CFrame = root.CFrame:Lerp(goal, 1 - math.exp(-dt * 18))
	end

	-- hovering on the beams
	local th = thrust
	if th then
		local age = os.clock() - th.since
		th.confirmed = th.confirmed or channel == "Thrust"
		if stunned or (th.confirmed and channel ~= "Thrust") or (not th.confirmed and age > CONFIRM) then
			thrust = nil
		elseif age > THRUST.holdAfter and not driving() then
			hover(character, humanoid, root, THRUST.height, dt)
		end
	elseif (channel == "Beam" or channel == "Solar") and aim and aim.Y < THRUST.beamDown and not flying and not stunned and not driving() then
		hover(character, humanoid, root, THRUST.beamHeight, dt)
	end
end

-- Blindness ------------------------------------------------------------------------------------------------

local function ensureVeil(): Frame?
	if veil and veil.Parent then
		return veil
	end
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "BlindVeil"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -10 -- under the HUD: health and cooldowns stay readable
	local f = Instance.new("Frame")
	f.Name = "Veil"
	f.Size = UDim2.fromScale(1, 1)
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	f.Active = false
	f.Parent = gui
	gui.Parent = playerGui
	veil = f
	return f
end

local function goBlind(seconds: number)
	blindUntil = Workspace:GetServerTimeNow() + seconds
	local f = ensureVeil()
	if f and not VfxKit.calm() then
		f.BackgroundColor3 = Color3.fromRGB(255, 214, 200) -- the last thing the eyes see
		f.BackgroundTransparency = 0.1
	end
end

local function stepBlind()
	if blindUntil == 0 then
		return
	end
	local left = blindUntil - Workspace:GetServerTimeNow()
	local dark = CombatRules.blindness(left, CLEAR_SECONDS)
	local f = ensureVeil()
	if f then
		f.BackgroundColor3 = f.BackgroundColor3:Lerp(Color3.fromRGB(7, 2, 3), 0.25)
		f.BackgroundTransparency = 1 - dark * 0.975
	end
	local camera = Workspace.CurrentCamera
	if blur == nil and camera then
		local b = Instance.new("BlurEffect")
		b.Name = "BlindBlur"
		b.Parent = camera
		blur = b
	end
	if blur then
		blur.Size = 26 * dark
	end
	if dark <= 0 then
		blindUntil = 0
		if blur then
			blur:Destroy()
			blur = nil
		end
		if f then
			f.BackgroundTransparency = 1
		end
	end
end

local function notice(text: string)
	local hud = script.Parent:FindFirstChild("HudController")
	if hud and hud:IsA("ModuleScript") then
		(require(hud) :: any).notice(text)
	end
end

local function onFx(kind: string, p: any)
	if type(p) ~= "table" or p.who ~= player.Character then
		return
	end
	if kind == "Overheat" then
		held, thrust = nil, nil
		goBlind(tonumber(p.seconds) or CombatConfig.Heat.blindSeconds)
		notice("Seus olhos superaqueceram")
	elseif kind == "Mount" then
		thrust = nil
		FlightController.takeOff(true)
	end
end

function ChannelController.start()
	remote = Net.get("Combat")
	HeroFxController.setLocalAim(function(): Vector3?
		return ChannelController.aim()
	end)
	Net.get("CombatFx").OnClientEvent:Connect(onFx)
	player.CharacterAdded:Connect(function()
		held, thrust, facing = nil, nil, false
		blindUntil = if blindUntil > 0 then Workspace:GetServerTimeNow() else 0 -- a new body sees again
	end)
	RunService.Heartbeat:Connect(step)
	RunService.RenderStepped:Connect(stepBlind)
end

return ChannelController

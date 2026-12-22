--!strict
-- Flight. Two quick presses of jump (Space, gamepad A or the Pular button) start flying when the
-- character can fly (CanFly attribute, set by CharacterService); two more stop it, and so does a
-- slow landing, a heavy hit or the server.
--
-- Feel: starting gives a strong kick (CombatConfig.Fly.boost, plus a lift from the ground) that
-- fades to cruise speed; flying forward without stopping builds up to cruiseMax. You fly where the
-- camera looks; Space / held Pular goes up, Shift goes down. The body follows the velocity, the
-- camera opens its field of view with the speed. Dash (Ctrl / Esquivar) in the air = a new boost.
--
-- The client moves its own character (Roblox gives it the physics); the server only allows the
-- flight and stops one that goes much faster than CombatConfig.Fly.maxServerSpeed.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = Shared:WaitForChild("Combat")
local CombatConfig = require(Combat:WaitForChild("CombatConfig"))
local CombatRules = require(Combat:WaitForChild("CombatRules"))
local RigAnimator = require(Combat:WaitForChild("RigAnimator"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))

local TouchController = require(script.Parent:WaitForChild("TouchController"))

local FLY = CombatConfig.Fly
local player = Players.LocalPlayer

local FlightController = {}

local flying = false
local startedAt = 0
local boostAt = 0
local forwardSince = 0
local velocity = Vector3.zero
local lastJumpPress = -math.huge
local baseFov = 70
local remote: RemoteEvent

local function parts(): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return character, humanoid, root
end

function FlightController.isFlying(): boolean
	return flying
end

local function stunned(character: Model): boolean
	return (character:GetAttribute("StunUntil") or 0) > Workspace:GetServerTimeNow()
end

function FlightController.boost()
	if flying then
		boostAt = os.clock()
	end
end

function FlightController.stop(tellServer: boolean?)
	if not flying then
		return
	end
	flying = false
	local character, humanoid = parts()
	if humanoid then
		humanoid.AutoRotate = true
	end
	if character then
		RigAnimator.setLocalFlying(character, nil)
	end
	local camera = Workspace.CurrentCamera
	if camera then
		camera.FieldOfView = baseFov
	end
	if tellServer ~= false then
		remote:FireServer("Fly", false)
	end
end

function FlightController.takeOff()
	local character, humanoid, root = parts()
	if flying or character == nil or humanoid == nil or root == nil or humanoid.Health <= 0 then
		return
	end
	if character:GetAttribute("CanFly") ~= true or stunned(character) then
		return
	end
	flying = true
	local t = os.clock()
	startedAt = t
	boostAt = t
	forwardSince = t
	local camera = Workspace.CurrentCamera
	if camera then
		baseFov = camera.FieldOfView
	end
	local look = if camera then camera.CFrame.LookVector else root.CFrame.LookVector
	velocity = root.AssemblyLinearVelocity + look * 20
	if humanoid.FloorMaterial ~= Enum.Material.Air then
		velocity += Vector3.new(0, FLY.startLift, 0)
	end
	humanoid.AutoRotate = false
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	RigAnimator.setLocalFlying(character, true)
	remote:FireServer("Fly", true)
end

-- Every jump press goes through here: two quick ones toggle flight.
function FlightController.jumpPressed()
	local t = os.clock()
	if CombatRules.isDoubleTap(lastJumpPress, t) then
		lastJumpPress = -math.huge
		if flying then
			FlightController.stop()
		else
			FlightController.takeOff()
		end
		return
	end
	lastJumpPress = t
end

local function verticalInput(): number
	local up = UserInputService:IsKeyDown(Enum.KeyCode.Space) or TouchController.isHeld("Jump")
	local down = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
	return (if up then 1 else 0) - (if down then 1 else 0)
end

local function step(dt: number)
	if not flying then
		return
	end
	local character, humanoid, root = parts()
	local camera = Workspace.CurrentCamera
	if character == nil or humanoid == nil or root == nil or camera == nil or humanoid.Health <= 0 then
		FlightController.stop()
		return
	end
	if stunned(character) and (character:GetAttribute("StunUntil") or 0) - Workspace:GetServerTimeNow() > 0.7 then
		FlightController.stop()
		return
	end
	local t = os.clock()
	local move = if TouchController.isActive() then TouchController.moveVector() else humanoid.MoveDirection
	local camLook = camera.CFrame.LookVector
	local camRight = camera.CFrame.RightVector
	local flatLook = Vector3.new(camLook.X, 0, camLook.Z)
	local flatRight = Vector3.new(camRight.X, 0, camRight.Z)
	flatLook = if flatLook.Magnitude > 1e-3 then flatLook.Unit else Vector3.new(0, 0, -1)
	flatRight = if flatRight.Magnitude > 1e-3 then flatRight.Unit else Vector3.new(1, 0, 0)
	local f = move:Dot(flatLook)
	local r = move:Dot(flatRight)
	local vertical = verticalInput()
	-- forward follows the camera's pitch: look up and push forward to climb
	local wish = camLook * f + flatRight * r + Vector3.new(0, vertical, 0)
	local goal: Vector3
	local rate: number
	if wish.Magnitude > 0.1 then
		if f < 0.4 then
			forwardSince = t -- the build-up is only for flying forward
		end
		local speed = CombatRules.flightSpeed(t - boostAt, t - forwardSince)
		if math.abs(f) < 0.1 and math.abs(r) < 0.1 then
			speed = FLY.verticalSpeed
		end
		goal = wish.Unit * speed
		rate = FLY.accel
	else
		forwardSince = t
		goal = Vector3.zero
		rate = FLY.hoverAccel
		-- a fresh start still carries its kick even without input
		local kick = FLY.boost * math.exp(-(t - boostAt) / FLY.boostDecay)
		if kick > 4 then
			goal = camLook * kick * 0.6
		end
	end
	velocity = velocity:Lerp(goal, 1 - math.exp(-dt * rate))
	-- cancel this frame's gravity so hovering holds height
	root.AssemblyLinearVelocity = velocity + Vector3.new(0, Workspace.Gravity * dt, 0)
	root.AssemblyAngularVelocity = Vector3.zero
	-- face the way we fly (or the camera when hovering)
	local flatVel = Vector3.new(velocity.X, 0, velocity.Z)
	local face = if flatVel.Magnitude > 4 then flatVel.Unit else flatLook
	root.CFrame = CFrame.lookAt(root.Position, root.Position + face)
	-- field of view opens with speed
	local extra = math.clamp((velocity.Magnitude - FLY.cruise) / (FLY.boost), 0, 1) * FLY.fovBoost
	camera.FieldOfView = camera.FieldOfView + (baseFov + extra - camera.FieldOfView) * (1 - math.exp(-dt * 6))
	-- a slow descent onto the ground lands you
	if t - startedAt > 0.5 and velocity.Y <= 1 and vertical <= 0 and velocity.Magnitude < FLY.cruise * 0.8 then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }
		if Workspace:Raycast(root.Position, Vector3.new(0, -(3 + FLY.landProbe), 0), params) then
			FlightController.stop()
		end
	end
end

function FlightController.start()
	remote = Net.get("Combat")
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
			FlightController.jumpPressed()
		end
	end)
	TouchController.action:Connect(function(name: string, down: boolean)
		if name == "Jump" and down then
			FlightController.jumpPressed()
		end
	end)
	Net.get("CombatFx").OnClientEvent:Connect(function(kind: string, payload: any)
		if kind == "Fly" and type(payload) == "table" and payload.who == player.Character and payload.on == false then
			FlightController.stop(false)
		end
	end)
	player.CharacterAdded:Connect(function()
		flying = false
	end)
	RunService.Heartbeat:Connect(step)
end

return FlightController

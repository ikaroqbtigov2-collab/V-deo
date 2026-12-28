--!strict
-- Flight. Two quick presses of jump (Space, gamepad A or the Pular button) start flying when the
-- character can fly (CanFly attribute, set by CharacterService); two more stop it, and so does a
-- slow landing or the server.
--
-- Feel:
--   * take-off kick that fades to cruise; flying forward without stopping builds up to cruiseMax;
--     diving is faster, climbing a little slower
--   * Impulso (dash key Ctrl / B, or the Esquivar button, which reads "Impulso" in the air): a burst
--     to CombatConfig.Fly.impulse that holds, then falls back; ring, speed lines, wider view
--   * dash with the stick to a side = a barrel roll with a short invulnerability
--   * flying forward the body lies along the flight: it points up when you climb and down when you
--     dive, and banks into turns; sideways or backwards you stand up and levitate (leaning a little
--     into the drift), slower, facing where the camera looks
--   * speed lines and a wider field of view when fast
--   * you fly where the camera looks; Space / held Pular goes up, C goes down
--   * standing on a car (the Channel attribute is "Ride"): takeOff(true) starts it without a double jump,
--     the body stays upright and turns with the flight, and it never touches the ground
--   * with a passenger (the character attribute LiftMode is "mate"): the car waits, low and still, while they
--     get on, and a sideways dash slides without the roll
--   * a hit never ends the flight: a combo hit holds you in the air in front of the attacker, a
--     finisher throws you (you tumble) and then you fly on
--
-- The client moves its own character (Roblox gives it the physics); the server only allows the
-- flight, rate-limits the Impulso and stops a flight that goes much faster than maxServerSpeed.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = Shared:WaitForChild("Combat")
local CombatConfig = require(Combat:WaitForChild("CombatConfig"))
local CombatRules = require(Combat:WaitForChild("CombatRules"))
local CombatVfx = require(Combat:WaitForChild("CombatVfx"))
local LegRules = require(Combat:WaitForChild("LegRules"))
local LiftPose = require(Combat:WaitForChild("LiftPose"))
local Passives = require(Combat:WaitForChild("Passives"))
local RigAnimator = require(Combat:WaitForChild("RigAnimator"))
local SoundKit = require(Shared:WaitForChild("Audio"):WaitForChild("SoundKit"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))

local TouchController = require(script.Parent:WaitForChild("TouchController"))
local MovementController = require(script.Parent:WaitForChild("MovementController"))

local FLY = CombatConfig.Fly
local player = Players.LocalPlayer

local FlightController = {}

local flying = false
local startedAt = 0
local boostAt = 0
local impulseAt = -math.huge
local impulseReadyAt = 0
local forwardSince = 0
local velocity = Vector3.zero
local lastJumpPress = -math.huge
local baseFov = 70
local remote: RemoteEvent
local lastYaw: number? = nil
local roll = 0 -- banking, radians
local cruising = false -- lying down and flying forward (else upright, levitating)
local attitude = CFrame.identity -- the body's current rotation (smoothed)
local spin = { untilT = 0, length = 1, sign = 1 } -- barrel roll
local override: { vel: Vector3, untilT: number, face: Vector3?, pitch: number? }? = nil -- lunges and homing from the fight
local follow: { part: BasePart, gap: number, speed: number, untilT: number }? = nil -- a punch on its way to somebody
local looksAt: { dir: Vector3, untilT: number }? = nil -- a move keeps the body turned to somebody
local tumble: { untilT: number }? = nil -- thrown by a finisher
local held: { point: Vector3, face: Vector3, untilT: number }? = nil -- held by a combo
local riding = false -- standing on a car moved by magnetism
local RIDE_CLEAR = 9 -- studs from the root to the ground, car included (the character attribute RideClear for a van or a bus)

local function parts(): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return character, humanoid, root
end

local function flatUnit(v: Vector3, fallback: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else fallback
end

function FlightController.isFlying(): boolean
	return flying
end

local function stunned(character: Model): boolean
	return (character:GetAttribute("StunUntil") or 0) > Workspace:GetServerTimeNow()
end

function FlightController.stop(tellServer: boolean?)
	if not flying then
		return
	end
	flying = false
	riding = false
	override, tumble, held, follow = nil, nil, nil, nil
	local character, humanoid, root = parts()
	if humanoid then
		humanoid.AutoRotate = not MovementController.isLocked()
	end
	if root then
		-- level out (banking / rolls)
		local look = flatUnit(root.CFrame.LookVector, Vector3.new(0, 0, -1))
		root.CFrame = CFrame.lookAt(root.Position, root.Position + look)
	end
	if character then
		RigAnimator.setLocalFlying(character, nil)
	end
	local camera = Workspace.CurrentCamera
	if camera then
		camera.FieldOfView = baseFov
	end
	CombatVfx.speedLines(0, Vector3.zero, 0)
	TouchController.setFlightMode(false)
	if tellServer ~= false then
		remote:FireServer("Fly", false)
	end
end

-- `onCar`: the server put a car under the feet (it already allowed the flight).
function FlightController.takeOff(onCar: boolean?)
	local character, humanoid, root = parts()
	if flying or character == nil or humanoid == nil or root == nil or humanoid.Health <= 0 then
		return
	end
	if not player:GetAttribute("InMatch") or character:GetAttribute("Team") == "Lobby" then
		-- the lobby is the player, not the hero: no flight, and say so
		local hud = script.Parent:FindFirstChild("HudController")
		if hud and hud:IsA("ModuleScript") then
			(require(hud) :: any).notice("Só dá para voar durante a partida")
		end
		return
	end
	if (character:GetAttribute("CanFly") ~= true and not onCar) or stunned(character) then
		return
	end
	flying = true
	riding = onCar == true
	local t = os.clock()
	startedAt = t
	boostAt = t
	forwardSince = t
	lastYaw = nil
	roll = 0
	cruising = false
	attitude = root.CFrame.Rotation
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
	TouchController.setFlightMode(true)
	remote:FireServer("Fly", true)
end

-- Impulso. Returns true when it fired (the caller then tells nobody else: this sends the remote).
function FlightController.impulse(): boolean
	local character, _, root = parts()
	local t = os.clock()
	if not flying or character == nil or root == nil or t < impulseReadyAt or stunned(character) then
		return false
	end
	impulseReadyAt = t + FLY.impulseCooldown
	impulseAt = t
	forwardSince = t - FLY.buildUpSeconds * 0.5 -- comes out of it already fast
	local camera = Workspace.CurrentCamera
	local dir = if camera then camera.CFrame.LookVector else root.CFrame.LookVector
	velocity = dir * FLY.impulse
	tumble, held = nil, nil
	local belt = character:FindFirstChild("Belt") :: BasePart?
	CombatVfx.impulse(root.Position, dir)
	CombatVfx.shake(CombatConfig.Shake.light)
	SoundKit.play("Impulse", root.Position)
	remote:FireServer("Dash", "F")
	return true
end

-- Sideways dash in the air: a barrel roll. `side` = 1 right, -1 left.
function FlightController.roll(side: number)
	local character, _, root = parts()
	if not flying or root == nil then
		return
	end
	local camera = Workspace.CurrentCamera
	local right = if camera then camera.CFrame.RightVector else root.CFrame.RightVector
	velocity += flatUnit(right, Vector3.new(1, 0, 0)) * side * FLY.rollSpeed
	if character and character:GetAttribute("LiftMode") ~= "mate" then
		spin = { untilT = os.clock() + FLY.rollSeconds, length = FLY.rollSeconds, sign = -side }
	end
	SoundKit.play("Dash", root.Position)
	remote:FireServer("Dash", if side > 0 then "R" else "L")
end

-- The fight drives the body for a moment (lunges, homing on a target, dash abilities).
-- With `face` the body does not point along the way: it looks there, tipped by `pitch` (VariantController).
function FlightController.override(vel: Vector3, seconds: number, face: Vector3?, pitch: number?)
	override = { vel = vel, untilT = os.clock() + seconds, face = face, pitch = pitch }
end

-- A punch goes after `part`: up to `gap` studs in front of it, wherever it moves meanwhile, tipped towards it.
function FlightController.follow(part: BasePart, gap: number, speed: number, seconds: number)
	follow = { part = part, gap = gap, speed = speed, untilT = os.clock() + seconds }
	override = nil
end

-- It rolled away: the punch goes on where it was going.
function FlightController.lose(part: BasePart?)
	if follow and (part == nil or follow.part == part) then
		follow = nil
		velocity *= 0.5
	end
end

-- Nothing pulls the body any more (the server let it go: AirBrawl).
function FlightController.settle()
	held, tumble, override, follow = nil, nil, nil, nil
	spin.untilT = 0
	velocity = Vector3.zero
end

-- Keeps looking that way while levitating.
function FlightController.face(dir: Vector3, seconds: number)
	looksAt = { dir = dir, untilT = os.clock() + seconds }
end

-- Thrown by a finisher: tumble, then fly on.
function FlightController.knock(vel: Vector3, seconds: number)
	velocity = vel
	tumble = { untilT = os.clock() + seconds }
	held, override, follow = nil, nil, nil
	spin = { untilT = os.clock() + seconds, length = seconds, sign = 1 }
end

-- Held by a combo hit: hang at `point`, facing the attacker.
function FlightController.hold(point: Vector3, face: Vector3, seconds: number)
	held = { point = point, face = face, untilT = os.clock() + seconds }
	tumble, override, follow = nil, nil, nil
end

-- Every jump press goes through here: two quick ones toggle flight.
function FlightController.jumpPressed()
	if player:GetAttribute("AtWheel") or player:GetAttribute("GettingOut") then
		return -- the handbrake, or one foot still in the car
	elseif player:GetAttribute("Lifted") then
		remote:FireServer("Drive") -- lets go of whoever carries us
		return
	end
	local body = player.Character
	if body and (body:GetAttribute("FrozenUntil") or 0) > Workspace:GetServerTimeNow() then
		return
	end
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
	local down = UserInputService:IsKeyDown(Enum.KeyCode.C)
	return (if up then 1 else 0) - (if down then 1 else 0)
end

-- The body's attitude; writes the root CFrame.
--   cruising: it points along the flight (yaw + pitch from the velocity) and banks into turns
--   otherwise: upright, facing `face`, leaning a little into the drift
local function orient(root: BasePart, face: Vector3, dt: number, t: number, tip: number)
	local goal: CFrame
	local speed = velocity.Magnitude
	if riding then
		-- upright on the roof: turn with the flight, lean into climbs and curves
		local dir = if speed > 8 then velocity.Unit else face
		local yaw = if Vector3.new(dir.X, 0, dir.Z).Magnitude > 0.2 then math.atan2(-dir.X, -dir.Z) else math.atan2(-face.X, -face.Z)
		local turn = if lastYaw and dt > 0 then ((yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi) / dt else 0
		lastYaw = yaw
		roll += (CombatRules.bank(turn) * 0.6 - roll) * (1 - math.exp(-dt * 5))
		local pitch = math.atan2(velocity.Y, Vector3.new(velocity.X, 0, velocity.Z).Magnitude + 40) * 0.5 -- straight up stays level
		goal = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, roll)
	elseif cruising and speed > 8 then
		local dir = velocity.Unit
		local flat = Vector3.new(dir.X, 0, dir.Z)
		local yaw = if flat.Magnitude > 0.05 then math.atan2(-flat.X, -flat.Z) else (lastYaw or math.atan2(-face.X, -face.Z))
		local yawRate = 0
		if lastYaw and dt > 0 then
			local d = yaw - lastYaw
			d = (d + math.pi) % (2 * math.pi) - math.pi
			yawRate = d / dt
		end
		lastYaw = yaw
		roll += (CombatRules.bank(yawRate) - roll) * (1 - math.exp(-dt * 6))
		local pitch = math.clamp(math.asin(math.clamp(dir.Y, -1, 1)), -math.rad(FLY.maxPitch), math.rad(FLY.maxPitch))
		goal = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, roll)
	else
		local yaw = math.atan2(-face.X, -face.Z)
		lastYaw = yaw
		roll += (0 - roll) * (1 - math.exp(-dt * 6))
		local facing = CFrame.Angles(0, yaw, 0)
		local drift = facing:VectorToObjectSpace(velocity)
		local lean = math.rad(FLY.hoverLean)
		local pitch = math.clamp(drift.Z / FLY.hoverSpeed, -1, 1) * lean -- backwards: chest up
		local side = -math.clamp(drift.X / FLY.hoverSpeed, -1, 1) * lean
		goal = facing * (if tip ~= 0 then CFrame.Angles(tip, 0, 0) else CFrame.Angles(pitch, 0, side))
	end
	attitude = attitude:Lerp(goal, 1 - math.exp(-dt * FLY.turnSmooth))
	local extra = 0
	if t < spin.untilT then
		extra = spin.sign * (1 - (spin.untilT - t) / spin.length) * math.pi * 2
	end
	root.CFrame = CFrame.new(root.Position) * attitude * CFrame.Angles(0, 0, extra)
end

-- The pilot, and whoever rides along: neither is ground.
local function crew(character: Model): { Instance }
	local list: { Instance } = { character }
	if character:GetAttribute("LiftMode") == "mate" then
		for model in RigAnimator.tracked() do
			if model.Name == character:GetAttribute("LiftWith") then
				table.insert(list, model)
			end
		end
	end
	return list
end

-- Someone is getting on.
local function boarding(character: Model): boolean
	if character:GetAttribute("LiftMode") ~= "mate" then
		return false
	end
	local since = Workspace:GetServerTimeNow() - (character:GetAttribute("LiftAt") or 0)
	return since < (character:GetAttribute("LiftRun") or 0) + LiftPose.BOARD
end

-- Paralysed (El Colorado's horn): the server anchored the body; held by a variant (Grab): it is welded to theirs.
-- Nothing here may move it.
local function frozen(character: Model?): boolean
	return character ~= nil and ((character:GetAttribute("FrozenUntil") or 0) > Workspace:GetServerTimeNow() or character:GetAttribute("Grabbed") ~= nil)
end

local function step(dt: number)
	if not flying then
		return
	end
	local character, humanoid, root = parts()
	if frozen(character) then
		velocity = Vector3.zero
		held, tumble, override, follow, spin.untilT, cruising = nil, nil, nil, nil, 0, false
		forwardSince = os.clock()
		CombatVfx.speedLines(dt, velocity, 0)
		return
	end
	local camera = Workspace.CurrentCamera
	if character == nil or humanoid == nil or root == nil or camera == nil or humanoid.Health <= 0 then
		FlightController.stop()
		return
	end
	local t = os.clock()
	local camLook = camera.CFrame.LookVector
	local flatLook = flatUnit(camLook, Vector3.new(0, 0, -1))
	local flatRight = flatUnit(camera.CFrame.RightVector, Vector3.new(1, 0, 0))
	local vertical = verticalInput()
	local face: Vector3? = nil
	local tip = 0

	if not (override and t < override.untilT) then
		cruising = false -- set again below when flying forward
	end
	if held and t < held.untilT then
		-- a combo holds us in the air in front of the attacker
		local toPoint = held.point - root.Position
		velocity = toPoint * 14
		if velocity.Magnitude > 70 then
			velocity = velocity.Unit * 70
		end
		face = flatUnit(held.face - root.Position, flatLook)
		forwardSince = t
	elseif tumble and t < tumble.untilT then
		velocity *= math.exp(-dt * FLY.tumbleDrag)
		forwardSince = t
	elseif follow and t < follow.untilT and follow.part.Parent and not stunned(character) then
		local to = follow.part.Position - root.Position
		local dir = if to.Magnitude > 0.1 then to.Unit else flatLook
		velocity = LegRules.approach(root.Position, follow.part.Position, follow.gap, follow.speed)
		face = flatUnit(to, flatLook)
		tip = math.asin(math.clamp(dir.Y, -1, 1)) * 0.6
		forwardSince = t
	elseif override and t < override.untilT then
		velocity = override.vel
		face = override.face
		tip = override.pitch or 0
		cruising = face == nil and velocity.Magnitude > 30 -- homing on a target: point at it
	elseif stunned(character) then
		-- hit but not held: hang where we are
		velocity *= math.exp(-dt * 6)
		forwardSince = t
	else
		if follow then
			follow = nil
			velocity *= 0.25 -- arrived: no gliding on through them
		end
		held, tumble, override = nil, nil, nil
		local move = if TouchController.isActive() then TouchController.moveVector() else humanoid.MoveDirection
		local f = move:Dot(flatLook)
		local r = move:Dot(flatRight)
		-- forward follows the camera's pitch: look down and push forward to dive
		local wish = camLook * f + flatRight * r + Vector3.new(0, vertical, 0)
		local goal: Vector3
		local rate: number
		local sinceImpulse = t - impulseAt
		local impulsing = sinceImpulse < FLY.impulseHold + FLY.impulseDecay
		-- forward = lie down and fly; sideways / backwards = stand up and levitate
		cruising = (f > FLY.cruiseCone and f >= math.abs(r) * 0.7) or impulsing
		if wish.Magnitude > 0.1 then
			if f < 0.4 then
				forwardSince = t -- the build-up is only for flying forward
			end
			local dir = wish.Unit
			local speed = CombatRules.flightGoalSpeed(t - boostAt, t - forwardSince, sinceImpulse, dir.Y)
			if (character:GetAttribute("HasteUntil") or 0) > Workspace:GetServerTimeNow() then
				speed *= Passives.PREDATOR.flight
			end
			if math.abs(f) < 0.1 and math.abs(r) < 0.1 then
				speed = FLY.verticalSpeed
			elseif not cruising then
				speed = math.min(speed, FLY.hoverSpeed)
			end
			goal = dir * speed
			rate = if sinceImpulse < FLY.impulseHold then 3 else FLY.accel
		else
			forwardSince = t
			goal = Vector3.zero
			rate = FLY.hoverAccel
			-- a fresh start or an Impulso still carries its push without input
			local kick = FLY.boost * math.exp(-(t - boostAt) / FLY.boostDecay)
			local burst = if sinceImpulse < FLY.impulseHold + FLY.impulseDecay * 2 then CombatRules.impulseSpeed(sinceImpulse, 0) else 0
			if math.max(kick * 0.6, burst) > 4 then
				goal = camLook * math.max(kick * 0.6, burst)
				rate = 3
			end
		end
		velocity = velocity:Lerp(goal, 1 - math.exp(-dt * rate))
	end

	if riding then
		-- the car under the feet keeps off the ground
		local wait = boarding(character)
		local clear: number = character:GetAttribute("RideClear") or RIDE_CLEAR
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = crew(character)
		local ground = Workspace:Raycast(root.Position, Vector3.new(0, -clear * (if wait then 2 else 1), 0), params)
		local lift = if ground then (clear - ground.Distance) * 6 else 0
		if wait then
			-- still, facing the same way, and as low as it goes: the other one is climbing on
			velocity = Vector3.new(0, lift, 0)
			face = flatUnit(root.CFrame.LookVector, flatLook)
			forwardSince, boostAt, impulseAt = t, -math.huge, -math.huge
		elseif ground then
			velocity = Vector3.new(velocity.X, math.max(velocity.Y, lift), velocity.Z)
		end
	end

	-- cancel this frame's gravity so hovering holds height
	root.AssemblyLinearVelocity = velocity + Vector3.new(0, Workspace.Gravity * dt, 0)
	root.AssemblyAngularVelocity = Vector3.zero
	if face == nil then
		-- upright (levitating) we face where the camera looks; cruising points along the flight
		face = if looksAt and t < looksAt.untilT then looksAt.dir else flatLook
	end
	orient(root, face :: Vector3, dt, t, tip)

	-- view: wider with speed, a kick on Impulso, speed lines when fast
	local speed = velocity.Magnitude
	local extra = math.clamp((speed - FLY.cruise) / (FLY.cruiseMax - FLY.cruise + FLY.boost), 0, 1) * FLY.fovBoost
	local sinceImpulse = t - impulseAt
	if sinceImpulse < FLY.impulseHold + FLY.impulseDecay then
		extra += FLY.impulseFov * math.clamp(1 - math.max(sinceImpulse - FLY.impulseHold, 0) / FLY.impulseDecay, 0, 1)
	end
	camera.FieldOfView = camera.FieldOfView + (baseFov + extra - camera.FieldOfView) * (1 - math.exp(-dt * 7))
	CombatVfx.speedLines(dt, velocity, math.clamp((speed - FLY.speedLines) / 90, 0, 1))

	-- a slow descent onto the ground lands you
	if not riding and t - startedAt > 0.5 and velocity.Y <= 1 and vertical <= 0 and speed < FLY.cruise * 0.8 and not held then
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
		riding = false
		override, tumble, held, follow = nil, nil, nil, nil
		TouchController.setFlightMode(false)
	end)
	RunService.Heartbeat:Connect(step)
end

return FlightController

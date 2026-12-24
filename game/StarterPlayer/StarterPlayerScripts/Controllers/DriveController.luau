--!strict
-- The own car (or van, truck or bus: DriveConfig.of(kind) has the numbers of each): reads the pedals and the wheel, runs DriveRules, moves the body, and holds the camera.
--
-- Getting in and out is asked with the car button (CombatController -> "Grab"); the server welds the car to the
-- character and sets the attribute Driving, and from then on this module sets the speed and the heading of the
-- character's root every frame, like FlightController does in the air. The height comes from four rays, one
-- per wheel. A driven car has no physical collisions at all: the engine's answer to a touch is a violent push, and
-- it threw drivers out for grazing a post. Instead four box sweeps look around the car: what the car can break
-- lets it through (the server breaks it a moment later), anything else is slid along.
--
-- Keys: W S A D or the arrows, Space = handbrake, V = get out, Q = quick shots, R = out through the roof.
-- Right mouse button or a drag on the screen looks around. Gamepad: R2 / L2, left stick, A = handbrake.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local City = Shared:WaitForChild("City")
local Carve = require(City:WaitForChild("Carve"))
local DriveRules = require(City:WaitForChild("DriveRules"))
local VehicleKit = require(City:WaitForChild("VehicleKit"))
local CityLayout = require(City:WaitForChild("CityLayout"))
local CityConfig = require(Shared:WaitForChild("Config"):WaitForChild("CityConfig"))
local DriveConfig = require(Shared:WaitForChild("Config"):WaitForChild("DriveConfig"))
local CombatVfx = require(Shared:WaitForChild("Combat"):WaitForChild("CombatVfx"))
local DrivePose = require(Shared:WaitForChild("Combat"):WaitForChild("DrivePose"))
local Teams = require(Shared:WaitForChild("Combat"):WaitForChild("Teams"))
local RigAnimator = require(Shared:WaitForChild("Combat"):WaitForChild("RigAnimator"))
local Theme = require(Shared:WaitForChild("Ui"):WaitForChild("Theme"))
local SoundKit = require(Shared:WaitForChild("Audio"):WaitForChild("SoundKit"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local VfxKit = require(Shared:WaitForChild("Vfx"):WaitForChild("VfxKit"))

local CarController = require(script.Parent:WaitForChild("CarController"))
local ChannelController = require(script.Parent:WaitForChild("ChannelController"))
local MovementController = require(script.Parent:WaitForChild("MovementController"))
local TouchController = require(script.Parent:WaitForChild("TouchController"))

local HIT = DriveConfig.Hit
local KERB = 1.4 -- what is lower passes under the car
local SIDES = { Vector3.new(0, 0, -1), Vector3.new(0, 0, 1), Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0) }
local player = Players.LocalPlayer

local DriveController = {}

-- What is particular to a kind of vehicle.
type Body = {
	k: DriveConfig.Kind,
	pose: DrivePose.Seat,
	ride: number, -- chassis centre over the road
	half: Vector3, -- X and Z of what hits things
	low: number, -- and from where to where it reaches, from the chassis centre (kerbs pass below)
	high: number,
	wheels: { Vector3 }, -- front right, front left, rear right, rear left
	radius: number, -- of a wheel
}
local bodies: { [string]: Body } = {}

local function bodyOf(kind: any): Body
	local name = if type(kind) == "string" and VehicleKit.Specs[kind] then kind else "car"
	local b = bodies[name]
	if b == nil then
		local spec = VehicleKit.Specs[name]
		local w = spec.wheels
		local wheels = {}
		for _, z in { w.front, w.rear } do
			table.insert(wheels, Vector3.new(w.x, 0, z))
			table.insert(wheels, Vector3.new(-w.x, 0, z))
		end
		b = {
			k = DriveConfig.of(name), pose = DrivePose.of(name), ride = spec.pivotY, half = Vector3.new(spec.size.X / 2 + 0.05, 1, spec.size.Z / 2 + 0.1),
			low = KERB - spec.pivotY, high = if VehicleKit.voxel(name) then 2.5 else spec.size.Y / 2 + spec.cabin.Y - 0.5, wheels = wheels, radius = w.size / 2,
		}
		bodies[name] = b
	end
	return b
end

type Drive = {
	b: Body,
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	model: Model,
	chassis: BasePart,
	since: number,
	control: number, -- seconds until the car answers
	s: DriveRules.State,
	heading: number, -- radians around Y
	slope: CFrame, -- how the road tilts the car
	climb: number, -- vertical speed
	lift: number, -- the same for this step, never past the ground
	grounded: boolean,
	road: boolean,
	spin: number,
	drop: { number },
	wallAt: number,
	touchAt: number, -- the last touch with a corner
	push: Vector3, -- away from what the car is inside of, in its own axes (studs per second)
	solid: { BasePart }, -- the body's parts that collide when it is on foot
	view: { yaw: number, pitch: number, turnedAt: number, distance: number, fov: number, focus: Vector3, blend: number, start: CFrame },
}

local drive: Drive? = nil
local ghosted: { [BasePart]: number } = {}
local trigger = { gas = 0, brake = 0, stick = Vector2.zero, look = Vector2.zero }
local dragging = false
local outUntil = 0 -- just left: the attribute may still say Driving

-- Getting out. The root already stands beside the car while the body on screen is still in the seat, and to the engine
-- that body is real: solid inside a solid car, and heavy far from the root. It gets kicked out and topples over like
-- after a knockout. So until the body is clear of the car it does not collide, weighs nothing, and nobody stands on
-- their own legs: the root is held upright here.
type Leaving = {
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	solid: { BasePart }, -- what collides when on foot
	heavy: { BasePart }, -- what weighs something when on foot
	kind: string, -- "wait" (for CarExit) | "step" | "leap" | "up" (thrown out, or on the eye beams)
	at: CFrame,
	heldUntil: number, -- the root is ours
	softUntil: number, -- the body does not collide
	lightUntil: number, -- nor weigh
	held: boolean,
	soft: boolean,
	seat: DrivePose.Seat, -- of what they come out of
}
local leaving: Leaving? = nil
local TOPPLES = { Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll }
local glide: { from: Vector3, t: number }? = nil -- the camera on its way back to the character
local fovBefore = 70
local gui: Instance? = nil

local function find(name: string): any
	return gui and gui:FindFirstChild(name, true)
end

local function towards(current: number, goal: number, dt: number, rate: number): number
	return current + (goal - current) * (1 - math.exp(-dt * rate))
end

local function wrap(a: number): number
	return (a + math.pi) % (math.pi * 2) - math.pi
end

-- Pedals and wheel ------------------------------------------------------------------------------------

local function down(...: Enum.KeyCode): boolean
	for _, key in { ... } do
		if UserInputService:IsKeyDown(key) then
			return true
		end
	end
	return false
end

-- A thumb is not precise: a small dead zone, and full lock before the edge of the stick.
local function stretch(x: number, dead: number, full: number): number
	return math.sign(x) * math.clamp((math.abs(x) - dead) / (full - dead), 0, 1)
end

function DriveController.input(): DriveRules.Input
	local K = Enum.KeyCode
	local throttle = (if down(K.W, K.Up) then 1 else 0) - (if down(K.S, K.Down) then 1 else 0)
	local steer = (if down(K.D, K.Right) then 1 else 0) - (if down(K.A, K.Left) then 1 else 0)
	local brake = down(K.Space, K.ButtonA)
	if TouchController.isActive() then
		local stick = TouchController.stick()
		throttle += stretch(stick.Y, 0.18, 0.62)
		steer += stretch(stick.X, 0.12, 0.8)
		brake = brake or TouchController.isHeld("Jump")
	end
	throttle += trigger.gas - trigger.brake
	steer += stretch(trigger.stick.X, 0.12, 0.95)
	return { throttle = math.clamp(throttle, -1, 1), steer = math.clamp(steer, -1, 1), handbrake = brake }
end

local function onStick(input: InputObject)
	local key = input.KeyCode
	if key == Enum.KeyCode.ButtonR2 then
		trigger.gas = if input.Position.Z > 0.08 then input.Position.Z else 0
	elseif key == Enum.KeyCode.ButtonL2 then
		trigger.brake = if input.Position.Z > 0.08 then input.Position.Z else 0
	elseif key == Enum.KeyCode.Thumbstick1 then
		trigger.stick = Vector2.new(input.Position.X, input.Position.Y)
	elseif key == Enum.KeyCode.Thumbstick2 then
		trigger.look = Vector2.new(input.Position.X, input.Position.Y)
	end
end

-- The world around the car ----------------------------------------------------------------------------

local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude

local function ignoreFor(d: Drive): { Instance }
	local list: { Instance } = { d.character, d.model, VfxKit.folder() }
	local effects = Workspace:FindFirstChild("CombatEffects")
	if effects then
		table.insert(list, effects)
	end
	for part in ghosted do
		table.insert(list, part)
	end
	return list
end

-- The way is open: this part is not looked at again for a moment.
local function ghost(part: BasePart, seconds: number)
	ghosted[part] = os.clock() + seconds
end

local function clearGhosts(all: boolean)
	local t = os.clock()
	for part, untilT in ghosted do
		if all or t > untilT or part.Parent == nil then
			ghosted[part] = nil
		end
	end
end

-- The driver's body does not collide either (the engine turns that back on by itself, so this repeats).
local function unsolid(d: Drive)
	for _, p in d.solid do
		if p.CanCollide then
			p.CanCollide = false
		end
	end
end

local function drivenCar(part: BasePart): boolean
	local model = part:FindFirstAncestorOfClass("Model")
	return model ~= nil and model:GetAttribute("Driven") == true
end

-- What a surface does to the car: "wall" and "prop" break and let it through, "car" and "pass" (people) are
-- the server's to decide, "stop" stops it.
function DriveController.meet(part: BasePart, power: number): string
	local model = part:FindFirstAncestorOfClass("Model")
	if model and (model:GetAttribute("Kind") ~= nil or model.Name:sub(1, 8) == "Vehicle_") then
		return if model:GetAttribute("Driven") then "stop" else "car" -- head on with another driver
	elseif model and model:FindFirstChildOfClass("Humanoid") then
		return "pass"
	elseif Carve.eligible(part) then
		return if power >= CityConfig.Destruction.CarvePower then "wall" else "stop"
	end
	local node: Instance? = part
	while node and node ~= Workspace do
		if CollectionService:HasTag(node, "Breakable") or CollectionService:HasTag(node, "StreetProp") then
			return if power >= CityConfig.Destruction.PropPower then "prop" else "stop"
		end
		node = node.Parent
	end
	return "stop"
end

local function crash(d: Drive, keep: number, shake: number)
	d.s.forward *= keep
	d.s.side *= keep
	CombatVfx.shake(shake)
	SoundKit.play("CarCrash", d.chassis.Position, 0.35 + shake * 0.7)
end

-- Does something ahead touch only the outer edge of the bumper? -1 left, 1 right, 0 no: then the middle is blocked too.
local function cornerOf(d: Drive, side: Vector3, x: number, ignore: { Instance }): number
	local b = d.b
	if math.abs(x) < b.half.X * 0.6 then
		return 0
	end
	local cf = d.chassis.CFrame
	rays.FilterDescendantsInstances = ignore
	local slab = Vector3.new(b.half.X * 1.2, b.high - b.low, 0.2)
	local middle = Workspace:Blockcast(cf * CFrame.new(0, (b.high + b.low) / 2, 0), slab, cf:VectorToWorldSpace(side) * (b.half.Z + 4), rays)
	return if middle and middle.Normal.Y <= 0.6 and (middle.Instance :: BasePart).CanCollide then 0 else math.sign(x)
end

-- One side of the car: a thin slab as wide as the car goes from its middle outwards. Opens the way, or slides the car
-- along what it meets. Returns the push that gets it out.
local function probeSide(d: Drive, side: Vector3, dt: number, ignore: { Instance }): Vector3
	local s, b = d.s, d.b
	local HALF, LOW, HIGH = b.half, b.low, b.high
	local cf = d.chassis.CFrame
	local ahead = side.Z ~= 0
	local reach = if ahead then HALF.Z else HALF.X
	local width = if ahead then HALF.X else HALF.Z
	local into = math.max(Vector3.new(s.side, 0, -s.forward):Dot(side), 0) -- speed towards that side
	local slab = if ahead then Vector3.new(width * 2, HIGH - LOW, 0.2) else Vector3.new(0.2, HIGH - LOW, width * 2)
	local from = cf * CFrame.new(0, (HIGH + LOW) / 2, 0)
	local power = DriveRules.power(into, b.k.Hit)
	for _ = 1, 8 do
		rays.FilterDescendantsInstances = ignore
		local hit = Workspace:Blockcast(from, slab, cf:VectorToWorldSpace(side) * (reach + 0.4 + into * dt * 2.5), rays)
		if hit == nil then
			break
		end
		local part = hit.Instance :: BasePart
		if hit.Normal.Y > 0.6 or not (part.CanCollide or drivenCar(part)) then
			table.insert(ignore, part)
			continue
		end
		local what = DriveController.meet(part, power)
		if what ~= "stop" then
			ghost(part, if what == "car" then 0.5 else 1.2)
			table.insert(ignore, part)
			local t = os.clock()
			if (what == "wall" or what == "prop") and t > d.wallAt + (if what == "wall" then 0.45 else 0.2) then
				d.wallAt = t
				crash(d, if what == "wall" then b.k.Hit.wallKeep else b.k.Hit.propKeep, if what == "wall" then 0.8 else 0.3)
			end
			continue
		end
		-- along the surface, seen from the car
		local n = cf:VectorToObjectSpace(hit.Normal) * Vector3.new(1, 0, 1)
		n = if n.Magnitude > 0.2 then n.Unit else -side
		if n:Dot(side) > -0.05 then
			n = -side
		end
		local depth = math.max(reach - hit.Distance, 0) * math.max(-n:Dot(side), 0.2)
		local corner = if ahead and math.abs(n.Z) > 0.9 then cornerOf(d, side, cf:PointToObjectSpace(hit.Position).X, ignore) else 0
		if corner ~= 0 then -- only the edge of the bumper: aside, hardly any speed lost
			n = (Vector3.new(-corner, 0, 0) - side * 0.12).Unit
			depth = HALF.X * 0.45
		end
		if hit.Distance < reach + 0.1 + into * dt * 1.5 then
			local t = os.clock()
			if corner == 0 or t > d.touchAt + 0.3 then
				local force = DriveRules.bump(s, n)
				if math.abs(n.X) > 0.5 and ahead then
					s.yaw += math.sign(n.X) * math.min(force * 0.05, 0.9) -- the nose follows the wall
				end
				if force > 14 then
					CombatVfx.shake(math.clamp(force / 60, 0.1, 0.9))
				end
				if force > HIT.bumpFrom then
					CombatVfx.burst(hit.Position, Color3.fromRGB(196, 190, 178), force > 45)
				end
			end
			if corner ~= 0 then
				d.touchAt = t
			end
		end
		return n * math.min(depth * 10, 24) -- out of what it is already inside of
	end
	return Vector3.zero
end

local function probe(d: Drive, dt: number)
	local ignore = ignoreFor(d)
	local push = Vector3.zero
	for _, side in SIDES do
		push += probeSide(d, side, dt, ignore)
	end
	d.push = push
end

-- Road under the wheels: height, tilt, and whether it is a street.
local function feelGround(d: Drive, dt: number)
	local yaw = CFrame.Angles(0, d.heading, 0)
	local at = d.chassis.Position
	local WHEELS, RIDE = d.b.wheels, d.b.ride
	rays.FilterDescendantsInstances = ignoreFor(d)
	local h: { number? } = {}
	local count, sum, road = 0, 0, 0
	for i, w in WHEELS do
		local from = at + yaw * w + Vector3.new(0, 1.4, 0)
		local hit = Workspace:Raycast(from, Vector3.new(0, -7 - math.max(-d.climb, 0) * dt * 1.5, 0), rays)
		if hit and hit.Normal.Y > 0.5 then
			h[i] = hit.Position.Y
			count += 1
			sum += hit.Position.Y
			if CityLayout.onStreet(hit.Position) then
				road += 1
			end
		end
	end
	if count > 0 then
		d.road = road * 2 >= count
	end
	local level = if count > 0 then sum / count + RIDE else -math.huge
	local gap = at.Y - level
	local was = d.grounded
	d.grounded = count >= 2 and gap < (if was then 1.5 else 0.35)
	if d.grounded then
		if not was and d.climb < -26 then
			CombatVfx.shake(math.clamp(-d.climb / 110, 0.2, 0.8))
		end
		d.climb = math.clamp(-gap * d.b.k.Feel.rideRate, -50, 34)
		local front = ((h[1] or h[2] or at.Y - RIDE) + (h[2] or h[1] or at.Y - RIDE)) / 2
		local rear = ((h[3] or h[4] or at.Y - RIDE) + (h[4] or h[3] or at.Y - RIDE)) / 2
		local right = ((h[1] or h[3] or at.Y - RIDE) + (h[3] or h[1] or at.Y - RIDE)) / 2
		local left = ((h[2] or h[4] or at.Y - RIDE) + (h[4] or h[2] or at.Y - RIDE)) / 2
		local tilt = CFrame.Angles(math.clamp(math.atan((front - rear) / (WHEELS[3].Z - WHEELS[1].Z)), -0.5, 0.5), 0, 0)
			* CFrame.Angles(0, 0, math.clamp(math.atan((right - left) / (WHEELS[1].X * 2)), -0.4, 0.4))
		d.slope = d.slope:Lerp(tilt, 1 - math.exp(-dt * 10))
		for i = 1, 4 do -- each wheel follows its own bit of road
			local own = if h[i] then math.clamp(h[i] :: number - (at.Y - RIDE), -0.35, 0.45) else -0.3
			d.drop[i] = towards(d.drop[i], own, dt, 16)
		end
		d.lift = d.climb
	else
		d.climb = math.max(d.climb - Workspace.Gravity * dt, -140)
		d.lift = if count > 0 then math.max(d.climb, -math.max(gap, 0) / math.max(dt, 1e-3)) else d.climb
		d.slope = d.slope:Lerp(CFrame.Angles(-0.06, 0, 0), 1 - math.exp(-dt * 0.9))
		for i = 1, 4 do
			d.drop[i] = towards(d.drop[i], -0.35, dt, 9)
		end
	end
end

-- Driving ---------------------------------------------------------------------------------------------

-- On their own legs again. down: a hit is laying them on the ground, CombatController has the body now.
local function standUp(l: Leaving, down: boolean?)
	if not l.held then
		return
	end
	l.held = false
	player:SetAttribute("GettingOut", nil)
	local h = l.humanoid
	h:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	if h.Parent and h.Health > 0 then
		h.AutoRotate = not MovementController.isLocked()
		if not down then
			h.PlatformStand = false
			h:ChangeState(Enum.HumanoidStateType.Freefall)
		end
	end
end

local function harden(l: Leaving)
	if l.soft then
		l.soft = false
		for _, p in l.solid do
			p.CanCollide = true
		end
	end
end

-- The root is outside: walls and ground stop it, only the body still on its way out of the car passes through.
local function firmRoot(l: Leaving)
	local i = table.find(l.solid, l.root)
	if i then
		l.solid = table.clone(l.solid)
		table.remove(l.solid, i)
		l.root.CanCollide = true
	end
end

local function endLeaving(down: boolean?)
	local l = leaving
	if l == nil then
		return
	end
	leaving = nil
	standUp(l, down)
	harden(l)
	for _, p in l.heavy do
		p.Massless = false
	end
	for _, state in TOPPLES do
		l.humanoid:SetStateEnabled(state, true)
	end
end

-- Out of the seat. Held where they are until the server says where to (CarExit, at most a moment later).
local function beginLeaving(character: Model, humanoid: Humanoid, root: BasePart, solid: { BasePart }): Leaving
	endLeaving()
	local heavy: { BasePart } = {}
	for _, p in character:GetDescendants() do
		if p:IsA("BasePart") and p ~= root and not p.Massless then
			p.Massless = true
			table.insert(heavy, p)
		end
	end
	for _, state in TOPPLES do
		humanoid:SetStateEnabled(state, false)
	end
	local t = os.clock()
	local l: Leaving = {
		character = character, humanoid = humanoid, root = root, solid = solid, heavy = heavy, kind = "wait", at = root.CFrame,
		heldUntil = t + 0.35, softUntil = t + 0.35, lightUntil = t + 0.7, held = true, soft = true, seat = DrivePose.of(character:GetAttribute("CarKind")),
	}
	leaving = l
	player:SetAttribute("GettingOut", true)
	humanoid.PlatformStand = true
	humanoid.AutoRotate = false
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	for _, p in solid do
		p.CanCollide = false
	end
	return l
end

-- The feet at `at`: how high the root stands there, if there is ground close by.
local function standing(l: Leaving, at: Vector3): number?
	local ignore: { Instance } = { l.character }
	local dynamic = Workspace:FindFirstChild("CityDynamic")
	if dynamic then
		table.insert(ignore, dynamic)
	end
	rays.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(at + Vector3.new(0, 1, 0), Vector3.new(0, -6, 0), rays)
	return if hit then hit.Position.Y + 3 else nil
end

local function stepLeaving(dt: number)
	local l = leaving
	if l == nil then
		return
	end
	local t = os.clock()
	if l.character.Parent == nil or l.humanoid.Health <= 0 or l.root.Parent == nil then
		endLeaving(true)
		return
	end
	if l.held then
		if not l.humanoid.PlatformStand then
			l.humanoid.PlatformStand = true
		end
		local root = l.root
		if l.kind == "leap" then
			-- flies by itself, upright; lets go just before the ground
			root.CFrame = CFrame.new(root.Position) * l.at.Rotation
			local ground = standing(l, root.Position)
			if ground and root.AssemblyLinearVelocity.Y < 0 and root.Position.Y < ground + 0.6 then
				l.heldUntil = 0
			end
		else
			root.CFrame = if l.kind == "wait" then root.CFrame else l.at
			root.AssemblyLinearVelocity = Vector3.new(0, Workspace.Gravity * dt, 0) -- gravity cancelled for this step
		end
		root.AssemblyAngularVelocity = Vector3.zero
		if t > l.heldUntil then
			if l.kind ~= "leap" then
				root.AssemblyLinearVelocity = Vector3.zero
			end
			standUp(l)
			firmRoot(l)
		end
	end
	if l.soft and t > l.softUntil and not l.held then
		harden(l)
	end
	if t > l.lightUntil then
		endLeaving()
	end
end

-- The server let go of this body: where it goes on.
local function leaveTo(l: Leaving, p: any)
	local t = os.clock()
	local kind = if p.kind == "step" or p.kind == "leap" then p.kind else "up"
	l.kind = kind
	local at: CFrame = p.at
	if kind == "step" then
		local y = standing(l, at.Position)
		if y and math.abs(y - at.Position.Y) < 1.6 then
			at += Vector3.new(0, y - at.Position.Y, 0) -- a kerb, a slope
		end
	end
	l.at = at
	l.heldUntil = t + (if kind == "step" then l.seat.FREE elseif kind == "leap" then 0.4 else 0)
	l.softUntil = t + (if kind == "step" then l.seat.FREE + 0.2 else l.seat.LEAP + 0.06)
	l.lightUntil = t + (if kind == "step" then l.seat.EXIT + 0.35 else 0.7)
	if kind ~= "step" then
		firmRoot(l)
	end
	l.root.CFrame = at
	l.root.AssemblyLinearVelocity = p.vel
	l.root.AssemblyAngularVelocity = Vector3.zero
	if kind == "up" then
		standUp(l) -- the eye beams take over at once
		l.root.AssemblyLinearVelocity = p.vel
	end
end

local function stop()
	local d = drive
	if d == nil then
		return
	end
	drive = nil
	clearGhosts(true)
	if d.humanoid.Parent and d.humanoid.Health > 0 and d.root.Parent then
		beginLeaving(d.character, d.humanoid, d.root, d.solid)
	else
		d.humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		for _, p in d.solid do
			p.CanCollide = true
		end
	end
	CarController.setOwn(nil)
	RigAnimator.setSway(d.character, nil)
	ChannelController.aimOverride = nil
	TouchController.setDriveMode(false)
	player:SetAttribute("AtWheel", nil)
	CombatVfx.speedLines(0, Vector3.zero, 0)
	if dragging then
		dragging = false
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	local camera = Workspace.CurrentCamera
	if camera and camera.CameraType == Enum.CameraType.Scriptable then
		glide = if d.humanoid.Health > 0 then { from = camera.CFrame.Position, t = 0 } else nil
		camera.CameraType = Enum.CameraType.Custom
		camera.CameraSubject = d.humanoid
		camera.FieldOfView = fovBefore
	end
end

-- The car the server put around this character.
local function myCar(character: Model): Model?
	local id = character:GetAttribute("DriveCar")
	local dynamic = Workspace:FindFirstChild("CityDynamic")
	for _, m in if dynamic then dynamic:GetChildren() else {} do
		if m:IsA("Model") and m:GetAttribute("Driven") and m:GetAttribute("VehicleId") == id then
			return m
		end
	end
	return nil
end

local function begin(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local model = myCar(character)
	local chassis = model and model.PrimaryPart
	local camera = Workspace.CurrentCamera
	if chassis == nil or chassis:FindFirstChild("DriveWeld") == nil then
		return -- the weld has not arrived yet
	end
	if humanoid == nil or root == nil or model == nil or camera == nil or humanoid.Health <= 0 then
		return
	end
	local look = chassis.CFrame.LookVector
	local heading = math.atan2(-look.X, -look.Z)
	local eye = camera.CFrame.LookVector
	fovBefore = if camera.CameraType == Enum.CameraType.Scriptable then 70 else camera.FieldOfView
	endLeaving() -- straight from one car into another
	local solid: { BasePart } = {}
	for _, p in character:GetChildren() do
		if p:IsA("BasePart") and p.CanCollide then
			table.insert(solid, p)
		end
	end
	glide = nil
	local b = bodyOf(model:GetAttribute("Kind"))
	drive = {
		b = b, character = character, humanoid = humanoid, root = root, model = model, chassis = chassis,
		since = os.clock(), control = if character:GetAttribute("DriveSteal") then b.k.Enter.stealControl else b.k.Enter.control, s = DriveRules.new(), heading = heading, slope = CFrame.identity, climb = 0, lift = 0,
		grounded = true, road = true, spin = 0, drop = { 0, 0, 0, 0 }, wallAt = 0, touchAt = 0, push = Vector3.zero, solid = solid,
		view = {
			yaw = math.atan2(-eye.X, -eye.Z), pitch = 0, turnedAt = -math.huge, distance = b.k.Camera.distance, fov = fovBefore,
			focus = chassis.Position, blend = 0, start = camera.CFrame,
		},
	}
	MovementController.setLocked(false)
	humanoid.AutoRotate = false
	humanoid.PlatformStand = true
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false) -- Space is the handbrake
	camera.CameraType = Enum.CameraType.Scriptable
	ChannelController.aimOverride = DriveController.aim
	TouchController.setDriveMode(true)
	player:SetAttribute("AtWheel", true)
end

local function step(dt: number)
	local character = player.Character
	local wanted = character ~= nil and character:GetAttribute("Driving") == true
	if drive and (not wanted or drive.character ~= character or drive.model.Parent == nil) then
		stop()
	end
	if wanted and drive == nil and character and os.clock() > outUntil then
		begin(character)
	end
	stepLeaving(dt)
	local d = drive
	if d == nil then
		return
	end
	dt = math.min(dt, 0.1)
	if not d.humanoid.PlatformStand then
		d.humanoid.PlatformStand = true -- a hit or the engine stood the driver up
	end
	clearGhosts(false)
	unsolid(d)
	local s = d.s
	local ready = os.clock() - d.since > d.control
	local input: DriveRules.Input = if ready then DriveController.input() else { throttle = 0, steer = 0, handbrake = false }

	feelGround(d, dt)
	local feel = d.b.k.Feel
	DriveRules.step(s, input, { on = d.grounded, road = d.road }, dt, feel)
	probe(d, dt)

	d.heading = wrap(d.heading - s.yaw * dt)
	d.spin = (d.spin + (if input.handbrake and s.forward > 6 then 0 else s.forward * dt / d.b.radius)) % (math.pi * 2)
	local yaw = CFrame.Angles(0, d.heading, 0)
	local at = d.chassis.Position
	local cf = CFrame.new(at) * yaw * d.slope
	local velocity = yaw * (Vector3.new(s.side, 0, -s.forward) + d.push) + Vector3.new(0, d.lift, 0)
	local turning = Vector3.new(0, -s.yaw, 0)
	d.root.CFrame = cf * d.b.pose.SEAT
	d.root.AssemblyAngularVelocity = turning
	-- the root sits off the car's centre, so it moves a little faster or slower in a turn. The ride height is
	-- held here: gravity is cancelled for this step.
	d.root.AssemblyLinearVelocity = velocity + turning:Cross(d.root.Position - at) + Vector3.new(0, Workspace.Gravity * dt, 0)

	local low = 1.75 - d.b.ride -- it leans around the axles
	local lean = CFrame.new(0, low, 0) * CFrame.Angles(s.pitch, 0, s.roll) * CFrame.new(0, -low, 0)
	local hand = math.clamp(s.wheel / math.max(DriveRules.steerLimit(s.forward, feel), 0.02), -1, 1) * DrivePose.MAX_HAND * (0.45 + 0.55 * math.abs(s.wheel) / feel.steerMax)
	CarController.setOwn(d.model, {
		pose = { body = lean, steer = s.wheel, hand = hand, spin = d.spin, drop = d.drop },
		sliding = s.sliding or (input.handbrake and math.abs(s.forward) > 10),
		braking = s.braking or input.handbrake,
		grounded = d.grounded,
	})
	RigAnimator.setSway(d.character, {
		hand = hand,
		side = -s.roll / feel.rollMax,
		pitch = -s.pitch / feel.pitchMax,
		look = math.clamp(s.yaw * 0.32, -0.45, 0.45),
	})
end

-- A push from outside: another car, a hit.
local function onFx(kind: string, p: any)
	if kind == "CarExit" then
		stop()
		outUntil = os.clock() + 0.25
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and type(p) == "table" and typeof(p.vel) == "Vector3" and typeof(p.at) == "CFrame" then
			local l = leaving
			if l and l.root == root then
				-- (the word came late and they already stood up: held again)
				leaveTo(if l.held then l else beginLeaving(l.character, l.humanoid, l.root, l.solid), p)
			else -- never got to drive (out again before the car answered)
				root.CFrame = p.at
				root.AssemblyLinearVelocity = p.vel
				root.AssemblyAngularVelocity = Vector3.zero
			end
		end
		return
	elseif kind == "Knock" and leaving and type(p) == "table" then
		-- hit halfway out: the hit has the body now, which still needs a moment to come out of the car
		local l = leaving
		standUp(l, p.ragdoll == true)
		firmRoot(l)
		local t = os.clock()
		l.softUntil, l.lightUntil = math.min(l.softUntil, t + 0.35), math.min(l.lightUntil, t + 0.4)
		return
	end
	local d = drive
	if d == nil or type(p) ~= "table" then
		return
	end
	if kind == "CarBack" and typeof(p.at) == "CFrame" then
		-- the server lost track of this car and put it back
		local at = p.at.LookVector
		d.heading = math.atan2(-at.X, -at.Z)
		d.root.CFrame = p.at * d.b.pose.SEAT
		d.root.AssemblyLinearVelocity = Vector3.zero
		d.s = DriveRules.new()
		d.push = Vector3.zero
	elseif kind == "CarBump" and type(p.keep) == "number" then
		crash(d, math.clamp(p.keep, 0, 1), math.clamp((tonumber(p.power) or 0) / 90, 0.15, 0.9))
		if typeof(p.pos) == "Vector3" then
			CombatVfx.burst(p.pos, Color3.fromRGB(206, 196, 178), (tonumber(p.power) or 0) > 45)
		end
	elseif kind == "CarKick" and typeof(p.vel) == "Vector3" then
		local v = CFrame.Angles(0, d.heading, 0):VectorToObjectSpace(p.vel)
		d.s.side = math.clamp(d.s.side + v.X, -60, 60)
		d.s.forward = math.clamp(d.s.forward - v.Z, -60, d.b.k.Feel.maxSpeed)
		if p.vel.Y > 25 then
			d.climb, d.grounded = math.min(p.vel.Y * 0.6, 40), false
		end
		CombatVfx.shake(0.7)
	end
end

-- Camera ----------------------------------------------------------------------------------------------

local function look(dt: number, d: Drive)
	local v = d.view
	local stick = trigger.look
	if stick.Magnitude > 0.2 then
		v.yaw = wrap(v.yaw - stick.X * dt * 2.6)
		v.pitch = math.clamp(v.pitch + stick.Y * dt * 1.6, -0.5, 0.7)
		v.turnedAt = os.clock()
	end
end

local function onLook(delta: Vector3)
	local d = drive
	if d then
		d.view.yaw = wrap(d.view.yaw - delta.X * 0.0052)
		d.view.pitch = math.clamp(d.view.pitch - delta.Y * 0.004, -0.5, 0.7)
		d.view.turnedAt = os.clock()
	end
end

local function onRender(dt: number)
	local d = drive
	local camera = Workspace.CurrentCamera
	if d == nil or camera == nil or d.chassis.Parent == nil then
		return
	end
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable -- the engine gives it back on some events
	end
	dt = math.min(dt, 0.1)
	look(dt, d)
	local s, v, CAM = d.s, d.view, d.b.k.Camera
	local speed = math.sqrt(s.forward ^ 2 + s.side ^ 2)
	local fast = math.clamp(speed / d.b.k.Feel.maxSpeed, 0, 1)
	-- behind the car, turned a little towards where a slide is going
	if os.clock() - v.turnedAt > CAM.freeSeconds and not dragging then
		local slide = if s.forward > 8 then math.atan2(s.side, s.forward) * 0.55 else 0
		local goal = d.heading - slide
		local rate = if s.sliding then CAM.followSlide else CAM.follow
		v.yaw = wrap(v.yaw + wrap(goal - v.yaw) * (1 - math.exp(-dt * rate * (0.35 + 0.65 * math.min(speed / 25, 1)))))
		v.pitch = towards(v.pitch, 0, dt, 2.5)
	end
	local body = d.chassis.Position
	-- the height is smoothed (kerbs do not shake the picture), the place on the road is not
	v.focus = Vector3.new(body.X, towards(v.focus.Y, body.Y, dt, CAM.height_rate), body.Z)
	local turn = CFrame.Angles(0, v.yaw, 0)
	local distance = CAM.distance + CAM.pull * fast * fast
	local eye = v.focus + turn * CFrame.Angles(v.pitch * 0.8, 0, 0) * Vector3.new(0, CAM.height, distance)
	local target = v.focus + turn * Vector3.new(0, CAM.lookUp + v.pitch * 14, -CAM.lookAhead)

	-- never inside a building: comes in at once, goes back slowly
	rays.FilterDescendantsInstances = ignoreFor(d)
	local from = v.focus + Vector3.new(0, CAM.lookUp, 0)
	local way = eye - from
	local hit = Workspace:Raycast(from, way, rays)
	local room = if hit and hit.Instance.Transparency < 0.6 and (hit.Instance :: BasePart).CanCollide then math.max(hit.Distance - 1, 5) else way.Magnitude
	v.distance = if room < v.distance then room else towards(v.distance, room, dt, 3)
	eye = from + way.Unit * math.min(v.distance, way.Magnitude)

	v.fov = towards(v.fov, CAM.fov + (CAM.fovFast - CAM.fov) * fast * fast, dt, 4)
	camera.FieldOfView = v.fov
	v.blend = math.min(v.blend + dt / 0.55, 1) -- from the walking camera, in one move
	local goal = CFrame.lookAt(eye, target)
	local w = v.blend * v.blend * (3 - 2 * v.blend)
	camera.CFrame = if w < 1 then v.start:Lerp(goal, w) else goal
	camera.Focus = CFrame.new(v.focus)
	CombatVfx.speedLines(dt, d.root.AssemblyLinearVelocity, math.clamp((speed - 62) / 40, 0, 0.4))
end

-- After the engine's own camera: it already looks from behind the character, the picture gets there in one move.
local function onGlide(dt: number)
	local g = glide
	local camera = Workspace.CurrentCamera
	if g == nil or camera == nil then
		return
	end
	g.t += dt
	local to = camera.CFrame
	local x = math.min(g.t / 0.55, 1)
	if x >= 1 or camera.CameraType ~= Enum.CameraType.Custom or (to.Position - g.from).Magnitude > 60 then
		glide = nil
		return
	end
	camera.CFrame = to.Rotation + g.from:Lerp(to.Position, x * x * (3 - 2 * x))
end

-- Where the shots go from the wheel: the mouse, or on a phone and gamepad the closest enemy ahead.
function DriveController.aim(): Vector3
	local d = drive
	local camera = Workspace.CurrentCamera
	if d == nil or camera == nil then
		return Vector3.new(0, 0, -1)
	end
	local head = d.root.Position + Vector3.new(0, 1.65, 0)
	if UserInputService.MouseEnabled and not TouchController.isActive() and trigger.stick.Magnitude < 0.1 and trigger.gas < 0.1 then
		local mouse = UserInputService:GetMouseLocation()
		local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
		rays.FilterDescendantsInstances = ignoreFor(d)
		local hit = Workspace:Raycast(ray.Origin, ray.Direction * 700, rays)
		local to = (if hit then hit.Position else ray.Origin + ray.Direction * 700) - head
		return if to.Magnitude > 3 then to.Unit else ray.Direction
	end
	local eye = camera.CFrame.LookVector
	local ahead = Vector3.new(eye.X, 0, eye.Z).Unit
	local best, bestScore = nil :: Vector3?, 0.8
	local team = d.character:GetAttribute("Team")
	local alone = team == Teams.Neutral -- everybody is fair game
	for model in RigAnimator.tracked() do
		local r = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if model ~= d.character and r and (alone or model:GetAttribute("Team") ~= team) then
			local to = r.Position - head
			if to.Magnitude < 260 and to.Magnitude > 3 then
				local score = to.Unit:Dot(ahead) - to.Magnitude / 2600
				if score > bestScore then
					best, bestScore = to.Unit, score
				end
			end
		end
	end
	return best or (ahead + Vector3.new(0, 0.015, 0)).Unit
end

-- The plate: speed and bodywork -------------------------------------------------------------------------

local KMH = 1.9 -- studs per second to what the plate says

local function refreshPlate()
	local d = drive
	if d == nil then
		return
	end
	gui = gui or (player:FindFirstChild("PlayerGui") and (player :: any).PlayerGui:FindFirstChild("HUD"))
	local speed = find("DriveSpeed") :: TextLabel?
	local fill = find("DriveLifeFill") :: Frame?
	if speed then
		speed.Text = tostring(math.floor(math.abs(d.s.forward) * KMH + 0.5))
	end
	if fill then
		local life = d.model:GetAttribute("Life")
		local left = if type(life) == "number" then math.clamp(life, 0, 1) else 1
		fill.Size = UDim2.fromScale(left, 1)
		fill.BackgroundColor3 = if left < DriveConfig.Car.smokeAt then Theme.color.variant else Theme.color.cream
	end
end

function DriveController.start()
	Net.get("CombatFx").OnClientEvent:Connect(onFx)
	RunService.Heartbeat:Connect(step)
	RunService.Stepped:Connect(function()
		if drive then
			unsolid(drive)
		end
		local l = leaving
		if l and l.soft then
			for _, p in l.solid do
				if p.CanCollide then
					p.CanCollide = false -- the engine turns that back on by itself
				end
			end
		end
	end)
	RunService:BindToRenderStep("DriveCamera", Enum.RenderPriority.Camera.Value, onRender)
	RunService:BindToRenderStep("DriveGlide", Enum.RenderPriority.Camera.Value + 1, onGlide)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if input.UserInputType == Enum.UserInputType.MouseButton2 and drive and not processed then
			dragging = true
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
		if input.UserInputType == Enum.UserInputType.Gamepad1 then
			onStick(input)
		elseif drive and dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
			onLook(input.Delta)
		elseif drive and not processed and input.UserInputType == Enum.UserInputType.Touch and not TouchController.owns(input) then
			onLook(input.Delta)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Gamepad1 then
			onStick(input)
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 and dragging then
			dragging = false
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
	end)
	player.CharacterAdded:Connect(function()
		stop()
		endLeaving(true)
	end)
	task.spawn(function()
		while true do
			task.wait(0.08)
			refreshPlate()
		end
	end)
end

-- For edit-mode checks: runs the frame code on a made-up drive.
DriveController.test = {
	begin = begin,
	step = step,
	render = onRender,
	current = function(): Drive?
		return drive
	end,
	stop = stop,
	fx = onFx,
	glide = onGlide,
	leaving = function(): Leaving?
		return leaving
	end,
}

return DriveController

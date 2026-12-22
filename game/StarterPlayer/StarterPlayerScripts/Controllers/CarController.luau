--!strict
-- Draws the cars the server simulates (Workspace.CityDynamic: grabbed, thrown, driven, lying around) and
-- lends car models to TrafficController for the ones on their routes.
--
-- A shell from the server is six invisible blocks with the attributes Kind and Paint; here each gets a voxel car
-- (CarVisual) that follows it: detailed close by and whenever someone holds or drives it, lighter further away.
-- Detailed models are costly to build, so a few are made in the background and passed around.
-- DriveController reports the own car (setOwn), so its wheels and lean match the driving exactly.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local City = Shared:WaitForChild("City")
local CarVisual = require(City:WaitForChild("CarVisual"))
local VehicleKit = require(City:WaitForChild("VehicleKit"))
local DriveConfig = require(Shared:WaitForChild("Config"):WaitForChild("DriveConfig"))
local DrivePose = require(Shared:WaitForChild("Combat"):WaitForChild("DrivePose"))
local CombatVfx = require(Shared:WaitForChild("Combat"):WaitForChild("CombatVfx"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local VfxKit = require(Shared:WaitForChild("Vfx"):WaitForChild("VfxKit"))

local LOOK, FEEL = DriveConfig.Look, DriveConfig.Feel
-- How many of each level may exist, and how many wait ready (the last detailed one is for cars someone holds or
-- drives, never for the traffic).
local MOST = { detail = (if VfxKit.mobile then LOOK.detailCarsMobile else LOOK.detailCars) + 1, mid = if VfxKit.mobile then 10 else 24, far = 40 }
local READY = { detail = if VfxKit.mobile then 1 else 2, mid = 3, far = 4 }
local LIGHTER = { detail = "mid", mid = "far" } :: { [string]: string }
local PIVOT = VehicleKit.Specs.car.pivotY

local CarController = {}

export type Own = { pose: CarVisual.Pose, sliding: boolean, braking: boolean, grounded: boolean }
type Entry = {
	model: Model,
	chassis: BasePart,
	kind: string,
	paint: number,
	v: CarVisual.Visual?,
	pose: CarVisual.Pose,
	marks: { [number]: Vector3 }, -- where each back wheel last left rubber
	fx: { holder: Part, engine: ParticleEmitter, tyres: { ParticleEmitter } }?,
	seen: boolean,
	lean: number,
}

local folder: Folder
local free: { [string]: { CarVisual.Visual } } = { detail = {}, mid = {}, far = {} }
local made = { detail = 0, mid = 0, far = 0 } :: { [string]: number }
local entries: { [Model]: Entry } = {}
local own: { model: Model, state: Own }? = nil
local night = false
local parts: { BasePart } = {}
local places: { CFrame } = {}

-- Models ------------------------------------------------------------------------------------------

-- A car of the wished level, or a lighter one while no detailed model is free.
function CarController.borrow(kind: string, paint: number, level: CarVisual.Level, traffic: boolean?): CarVisual.Visual
	local l: string = if traffic and level == "detail" and #free.detail < 2 then "mid" else level
	while #free[l] == 0 and LIGHTER[l] do
		l = LIGHTER[l]
	end
	local v = table.remove(free[l])
	if v == nil then
		made[l] += 1
		v = CarVisual.new(kind, paint, l :: CarVisual.Level)
	else
		CarVisual.dress(v, kind, paint, false)
	end
	(v :: CarVisual.Visual).model.Parent = folder
	return v :: CarVisual.Visual
end

function CarController.giveBack(v: CarVisual.Visual)
	CarVisual.setLights(v, false, false, false)
	v.model.Parent = nil
	table.insert(free[v.level], v)
end

-- Keeps a few models ready, built a few blocks at a time so it never costs a visible frame.
local function stock()
	while true do
		for _, level in { "far", "mid", "detail" } do
			while made[level] < (MOST :: any)[level] and #free[level] < (READY :: any)[level] do
				made[level] += 1
				local v = CarVisual.new("car", 1, level :: CarVisual.Level, function()
					task.wait()
				end)
				table.insert(free[level], v)
			end
		end
		task.wait(0.5)
	end
end

-- The level a car should have at this distance; `was` keeps it from flickering at a border.
function CarController.levelAt(distance: number, was: string?): CarVisual.Level
	local slack = if was == "detail" then 10 else 0
	if distance < LOOK.detail + slack and not VfxKit.mobile then
		return "detail"
	end
	return if distance < LOOK.mid + (if was == "mid" then 15 else 0) then "mid" else "far"
end

-- Should `v` be swapped for one of `level`? Only when one is free. Traffic leaves the last detailed car alone.
function CarController.better(v: CarVisual.Visual, level: string, traffic: boolean?): boolean
	return v.level ~= level and #free[level] > (if traffic and level == "detail" then 1 else 0)
end

-- The own car ---------------------------------------------------------------------------------------

function CarController.setOwn(model: Model?, state: Own?)
	own = if model and state then { model = model, state = state } else nil
end

-- Rubber on the road, from a fixed set of thin blocks ------------------------------------------------

local MAX_RUBBER = if VfxKit.mobile then 50 else 120
local rubber: { Part } = {}
local nextRubber = 1

local function layRubber(from: Vector3, to: Vector3)
	local d = to - from
	local p = rubber[nextRubber]
	if p == nil or p.Parent == nil then
		p = VfxKit.holder("Rubber", folder)
		p.Color = Color3.fromRGB(26, 26, 28)
		p.Material = Enum.Material.SmoothPlastic
		p.Transparency = 0.35
		rubber[nextRubber] = p
	end
	p.Size = Vector3.new(0.62, 0.04, d.Magnitude + 0.1)
	p.CFrame = CFrame.lookAt((from + to) / 2 + Vector3.new(0, 0.02 + (nextRubber % 5) * 0.004, 0), to + Vector3.new(0, 0.02, 0))
	nextRubber = nextRubber % MAX_RUBBER + 1
end

-- Smoke ---------------------------------------------------------------------------------------------

local ENGINE: VfxKit.Layer = {
	tex = VfxKit.TEX.smoke, color = { Color3.fromRGB(52, 50, 50), Color3.fromRGB(98, 96, 95) }, size = { { 0, 1.2 }, { 1, 5.5 } },
	alpha = { { 0, 1 }, { 0.12, 0.45 }, { 0.6, 0.72 }, { 1, 1 } }, life = { 1.1, 1.8 }, speed = { 4, 8 }, spread = 16,
	accel = Vector3.new(0, 6, 0), lit = 1, spin = 40, turned = true, rate = 14, dir = Enum.NormalId.Top,
}
local TYRE: VfxKit.Layer = {
	tex = VfxKit.TEX.smoke, color = { Color3.fromRGB(176, 172, 166) }, size = { { 0, 0.8 }, { 1, 4.6 } },
	alpha = { { 0, 1 }, { 0.15, 0.66 }, { 1, 1 } }, life = { 0.45, 0.85 }, speed = { 2, 5 }, spread = 40,
	accel = Vector3.new(0, 4, 0), lit = 1, spin = 60, turned = true, rate = 22, dir = Enum.NormalId.Top,
}

local function smoke(e: Entry, engine: number, tyres: boolean)
	local fx = e.fx
	if fx == nil then
		if engine <= 0 and not tyres then
			return
		end
		local holder = VfxKit.holder("CarSmoke", folder)
		local function at(offset: Vector3, layer: VfxKit.Layer): ParticleEmitter
			local emitter = VfxKit.emitter(VfxKit.attach(holder, offset), layer)
			emitter.Enabled = false
			return emitter
		end
		fx = {
			holder = holder,
			engine = at(Vector3.new(0, 1.1, -5.6), ENGINE),
			tyres = { at(Vector3.new(2.9, -2.1, 5.4), TYRE), at(Vector3.new(-2.9, -2.1, 5.4), TYRE) },
		}
		e.fx = fx
	end
	local f = fx :: { holder: Part, engine: ParticleEmitter, tyres: { ParticleEmitter } }
	f.holder.CFrame = e.chassis.CFrame
	f.engine.Enabled = engine > 0
	f.engine.Rate = (if VfxKit.mobile then 7 else 14) * (0.5 + engine)
	for _, t in f.tyres do
		t.Enabled = tyres
	end
end

-- Every frame ---------------------------------------------------------------------------------------

local function towards(current: number, goal: number, dt: number, rate: number): number
	return current + (goal - current) * (1 - math.exp(-dt * rate))
end

-- Someone else's car: wheels, lean and steering read from how the shell moves.
local function readPose(e: Entry, dt: number): (boolean, boolean)
	local cf = e.chassis.CFrame
	local v = cf:VectorToObjectSpace(e.chassis.AssemblyLinearVelocity)
	local yaw = -e.chassis.AssemblyAngularVelocity.Y
	local p = e.pose
	local driven = e.model:GetAttribute("Driven") == true
	local rolling = cf.UpVector.Y > 0.6 and (driven or not e.model:GetAttribute("Carried"))
	if rolling then
		p.spin = ((p.spin or 0) - v.Z * dt / 1.3) % (math.pi * 2)
	end
	local steer = if driven and math.abs(v.Z) > 3 then math.clamp(math.atan(yaw * FEEL.wheelbase / -v.Z), -FEEL.steerMax, FEEL.steerMax) else 0
	p.steer = towards(p.steer or 0, steer, dt, 9)
	p.hand = math.clamp((p.steer or 0) * 3, -DrivePose.MAX_HAND, DrivePose.MAX_HAND)
	local roll = if driven then math.clamp(-yaw * v.Z * FEEL.rollPerAccel, -FEEL.rollMax, FEEL.rollMax) else 0
	e.lean = towards(e.lean, roll, dt, FEEL.leanRate)
	p.body = CFrame.Angles(0, 0, e.lean)
	return driven and math.abs(v.X) > FEEL.slideAt * 0.8, false
end

local function doors(e: Entry, now: number)
	local at = e.model:GetAttribute("DoorAt")
	e.pose.doors = nil
	if type(at) == "number" then
		local t = now - at
		local out = e.model:GetAttribute("DoorOut") == true
		if t >= 0 and t < (if out then DrivePose.EXIT else DrivePose.ENTER) then
			local side = if e.model:GetAttribute("DoorSide") == 1 then "frontRight" else "frontLeft"
			e.pose.doors = { [side] = if out then DrivePose.doorOut(t) else DrivePose.doorIn(t) }
		end
	end
end

local function marks(e: Entry, sliding: boolean)
	local cf = e.chassis.CFrame
	for i, x in { 2.98, -2.98 } do
		if not sliding then
			e.marks[i] = nil
			continue
		end
		local at = cf * Vector3.new(x, 0.03 - PIVOT, 4.9)
		local last = e.marks[i]
		if last == nil then
			e.marks[i] = at
		elseif (at - last).Magnitude > 1.5 then
			if (at - last).Magnitude < 14 then
				layRubber(last, at)
			end
			e.marks[i] = at
		end
	end
end

local function drop(e: Entry)
	if e.v then
		CarController.giveBack(e.v)
		e.v = nil
	end
	if e.fx then
		e.fx.holder:Destroy()
		e.fx = nil
	end
	entries[e.model] = nil
end

function CarController.step(dt: number, focus: Vector3)
	table.clear(parts)
	table.clear(places)
	local now = Workspace:GetServerTimeNow()
	local dynamic = Workspace:FindFirstChild("CityDynamic")
	for _, e in entries do
		e.seen = false
	end
	for _, model in if dynamic then dynamic:GetChildren() else {} do
		local kind = model:GetAttribute("Kind")
		local chassis = if model:IsA("Model") then model.PrimaryPart else nil
		if type(kind) ~= "string" or chassis == nil then
			continue
		end
		local m = model :: Model
		local e = entries[m]
		if e == nil then
			e = { model = m, chassis = chassis, kind = kind, paint = m:GetAttribute("Paint") or 1, v = nil, pose = {}, marks = {}, fx = nil, seen = true, lean = 0 }
			entries[m] = e
		end
		e.seen = true
		local distance = (chassis.Position - focus).Magnitude
		local close = distance < 120 and (m:GetAttribute("Driven") or m:GetAttribute("Carried"))
		local level = if close then "detail" else CarController.levelAt(distance, if e.v then e.v.level else nil)
		if e.v == nil or CarController.better(e.v, level) then
			local old = e.v
			e.v = CarController.borrow(kind, e.paint, level :: CarVisual.Level)
			if old then
				CarController.giveBack(old)
			end
		end
		local v = e.v :: CarVisual.Visual
		local broken = m:GetAttribute("Broken") == true
		CarVisual.dress(v, kind, e.paint, broken)

		local sliding, braking = false, false
		local mine = own ~= nil and own.model == m
		if own and mine then
			e.pose = table.clone(own.state.pose)
			sliding, braking = own.state.sliding and own.state.grounded, own.state.braking
		else
			sliding, braking = readPose(e, dt)
		end
		doors(e, now)
		if v.level == "detail" then
			CarVisual.setLights(v, night and not broken, braking, mine)
		end
		CarVisual.frames(v, chassis.CFrame, e.pose, parts, places)
		if distance < 220 then
			local life = m:GetAttribute("Life")
			local hurt = if broken then 1 elseif type(life) == "number" and life < DriveConfig.Car.smokeAt then 1 - life / DriveConfig.Car.smokeAt * 0.8 else 0
			smoke(e, hurt, sliding)
			marks(e, sliding)
		end
	end
	for _, e in entries do
		if not e.seen then
			drop(e)
		end
	end
	CarVisual.move(parts, places)
end

function CarController.isNight(): boolean
	return night
end

function CarController.prepare(parent: Instance)
	folder = Instance.new("Folder")
	folder.Name = "ClientCars"
	folder.Parent = parent
end

function CarController.start()
	CarController.prepare(Workspace)
	local state = ReplicatedStorage:WaitForChild("CityState")
	local function read()
		night = state:GetAttribute("TimeOfDay") ~= "Day"
	end
	state:GetAttributeChangedSignal("TimeOfDay"):Connect(read)
	read()
	-- after DriveController's camera, before the shake and the poses
	RunService:BindToRenderStep("Cars", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		local camera = Workspace.CurrentCamera
		if camera then
			CarController.step(math.min(dt, 0.1), camera.CFrame.Position)
		end
	end)
	Net.get("CombatFx").OnClientEvent:Connect(function(kind: string, p: any)
		if kind == "CarBroken" and type(p) == "table" and typeof(p.pos) == "Vector3" then
			CombatVfx.burst(p.pos, Color3.fromRGB(214, 150, 74), true)
			CombatVfx.burst(p.pos + Vector3.new(0, 1, 0), Color3.fromRGB(46, 42, 40), true)
			CombatVfx.ring(p.pos - Vector3.new(0, PIVOT - 0.3, 0), 13, Color3.fromRGB(206, 170, 96))
			VfxKit.scorch(p.pos - Vector3.new(0, PIVOT - 0.05, 0), Vector3.yAxis, 13)
			local camera = Workspace.CurrentCamera
			local far = if camera then (camera.CFrame.Position - p.pos).Magnitude else 1000
			CombatVfx.shake(math.clamp(1 - far / 140, 0, 0.9))
		end
	end)
	task.delay(2, stock)
end

return CarController

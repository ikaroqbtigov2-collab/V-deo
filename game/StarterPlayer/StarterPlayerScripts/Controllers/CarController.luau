--!strict
-- Draws the cars the server simulates (Workspace.CityDynamic: grabbed, thrown, driven, lying around) and
-- lends car models to TrafficController for the ones on their routes.
--
-- A shell from the server is six invisible blocks with the attributes Kind and Paint; here each gets a voxel car
-- (CarVisual) that follows it: always the full one while someone holds or drives it, otherwise by distance.
-- How detailed "close" is and how far it reaches is the player's choice (Ajustes: carDetail, carDistance).
-- Detailed models are costly to build, so a few are made in the background and passed around.
-- Vans, trucks and buses go to HeavyController, with the same pose: lean, wheels, doors, smoke and rubber are done here.
-- DriveController reports the own car (setOwn), so its wheels and lean match the driving exactly.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local City = Shared:WaitForChild("City")
local CarVisual = require(City:WaitForChild("CarVisual"))
local VehicleKit = require(City:WaitForChild("VehicleKit"))
local DriveRules = require(City:WaitForChild("DriveRules"))
local DriveConfig = require(Shared:WaitForChild("Config"):WaitForChild("DriveConfig"))
local DrivePose = require(Shared:WaitForChild("Combat"):WaitForChild("DrivePose"))
local CombatVfx = require(Shared:WaitForChild("Combat"):WaitForChild("CombatVfx"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local VfxKit = require(Shared:WaitForChild("Vfx"):WaitForChild("VfxKit"))

local HeavyController = require(script.Parent:WaitForChild("HeavyController"))
local SettingsController = require(script.Parent:WaitForChild("SettingsController"))

local LOOK = DriveConfig.Look
local DEVICE = if VfxKit.mobile then "phone" else "other"
local LIGHTER = { detail = "near", near = "mid", mid = "far" } :: { [string]: string }
local RANK = { far = 1, mid = 2, near = 3, detail = 4 } :: { [string]: number }
local LEVELS = { "far", "mid", "near", "detail" }
-- set by CarController.configure
local close = "near" -- the level of a car nearby
local reach = LOOK.distance.default -- studs
-- how many of each level may exist, and how many wait ready
local most = { detail = 0, near = 0, mid = LOOK.most[DEVICE].mid, far = 40 } :: { [string]: number }
local ready = { detail = 0, near = 0, mid = LOOK.ready.mid, far = LOOK.ready.far } :: { [string]: number }
local HELD_RANGE = 120 -- studs: a car somebody holds or drives has everything up to here
local PIVOT = VehicleKit.Specs.car.pivotY
local ENGINE_AT = { van = Vector3.new(0, 1.5, -7.2), truck = Vector3.new(0, 1.4, -9.6), bus = Vector3.new(0, 1.6, 15.2) } :: { [string]: Vector3 }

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
	heavy: string?, -- a van, truck or bus: its name at HeavyController
}

local folder: Folder
local free: { [string]: { CarVisual.Visual } } = { detail = {}, near = {}, mid = {}, far = {} }
local made = { detail = 0, near = 0, mid = 0, far = 0 } :: { [string]: number }
local entries: { [Model]: Entry } = {}
local own: { model: Model, state: Own }? = nil
local night = false
local parts: { BasePart } = {}
local places: { CFrame } = {}

-- Models ------------------------------------------------------------------------------------------

-- Models of this level the traffic may not take: they are for cars somebody holds or drives.
local function reserved(level: string, traffic: boolean?): number
	return if traffic and level == "detail" then LOOK.held - 1 else 0
end

-- The most detailed level up to `level` with a model free.
local function available(level: string, traffic: boolean?): string?
	local l: string? = level
	while l and #free[l] <= reserved(l, traffic) do
		l = LIGHTER[l]
	end
	return l
end

-- A car of the wished level, or a lighter one while no such model is free.
function CarController.borrow(kind: string, paint: number, level: string, traffic: boolean?): CarVisual.Visual
	local l = available(level, traffic) or "far"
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
	if made[v.level] > most[v.level] then
		made[v.level] -= 1 -- the setting went down
		v.model:Destroy()
		return
	end
	table.insert(free[v.level], v)
end

-- Keeps a few models ready, built a few blocks at a time so it never costs a visible frame.
local function stock()
	while true do
		for _, level in LEVELS do
			while made[level] < most[level] and #free[level] < ready[level] do
				made[level] += 1
				local v = CarVisual.new("car", 1, level :: CarVisual.Level, function()
					task.wait()
				end)
				table.insert(free[level], v)
			end
		end
		task.wait(0.25)
	end
end

-- The player's choice: detail "Auto" | "Low" | "Medium" | "High", distance in studs.
function CarController.configure(detail: string, distance: number)
	local name = if LOOK.levels[detail] then detail else LOOK.auto[DEVICE]
	close = LOOK.levels[name]
	reach = math.clamp(distance, LOOK.distance.min, LOOK.distance.max)
	HeavyController.configure(close ~= "mid", reach)
	most.detail = LOOK.held + (if close == "detail" then LOOK.detail[DEVICE] else 0)
	ready.detail = if close == "detail" then LOOK.held + 1 else 1
	most.near = if close == "mid" then 0 else LOOK.most[DEVICE].near
	ready.near = if close == "mid" then 0 else LOOK.ready.near
	for _, level in LEVELS do -- what is no longer needed goes at once
		while made[level] > most[level] and #free[level] > 0 do
			local v = table.remove(free[level]) :: CarVisual.Visual
			made[level] -= 1
			v.model:Destroy()
		end
	end
end

-- The level a car should have at this distance; `was` keeps it from flickering at a border.
function CarController.levelAt(distance: number, was: string?): string
	local rank = if was then RANK[was] else 0
	if distance < reach + (if rank >= RANK[close] then 10 else 0) then
		return close
	end
	return if distance < LOOK.mid + (if rank >= RANK.mid then 15 else 0) then "mid" else "far"
end

-- The level to swap `v` for when it should be `level`, or nil to leave it. A better one is taken as soon as one is
-- free, even if it is not the best yet; a lighter one only when it is the right one.
function CarController.swap(v: CarVisual.Visual, level: string, traffic: boolean?): string?
	if v.level == level then
		return nil
	end
	local l = available(level, traffic)
	if l == nil then
		return nil
	elseif RANK[level] > RANK[v.level] then
		return if RANK[l] > RANK[v.level] then l else nil
	end
	return if l == level then l else nil
end

-- Distance to the player: to the body or to the camera, whichever is closer.
function CarController.distanceTo(pos: Vector3): number
	local camera = Workspace.CurrentCamera
	local character = Players.LocalPlayer and Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local d = if camera then (camera.CFrame.Position - pos).Magnitude else math.huge
	return if root then math.min(d, (root.Position - pos).Magnitude) else d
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
		local spec = VehicleKit.Specs[e.kind] or VehicleKit.Specs.car
		local w = spec.wheels
		local function at(offset: Vector3, layer: VfxKit.Layer): ParticleEmitter
			local emitter = VfxKit.emitter(VfxKit.attach(holder, offset), layer)
			emitter.Enabled = false
			return emitter
		end
		fx = {
			holder = holder,
			engine = at(ENGINE_AT[e.kind] or Vector3.new(0, 1.1, -5.6), ENGINE),
			tyres = { at(Vector3.new(w.x, 0.25 - spec.pivotY, w.rear + 0.5), TYRE), at(Vector3.new(-w.x, 0.25 - spec.pivotY, w.rear + 0.5), TYRE) },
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
	local FEEL = DriveConfig.of(e.kind).Feel
	local driven = e.model:GetAttribute("Driven") == true
	local rolling = cf.UpVector.Y > 0.6 and (driven or not e.model:GetAttribute("Carried"))
	if rolling then
		p.spin = ((p.spin or 0) - v.Z * dt / ((VehicleKit.Specs[e.kind] or VehicleKit.Specs.car).wheels.size / 2)) % (math.pi * 2)
	end
	local steer = if driven and math.abs(v.Z) > 3 then math.clamp(math.atan(yaw * FEEL.wheelbase / -v.Z), -FEEL.steerMax, FEEL.steerMax) else 0
	p.steer = towards(p.steer or 0, steer, dt, 9)
	p.hand = math.clamp((p.steer or 0) * 3, -DrivePose.MAX_HAND, DrivePose.MAX_HAND)
	local roll = if driven then math.clamp(-yaw * v.Z * FEEL.rollPerAccel, -FEEL.rollMax, FEEL.rollMax) else 0
	e.lean = towards(e.lean, roll, dt, FEEL.leanRate)
	p.body = CFrame.Angles(0, 0, e.lean)
	return driven and math.abs(v.X) > FEEL.slideAt * 0.8, false
end

-- The door somebody dragged into this uses: not the one the new driver comes in by. -1 left, 1 right.
function CarController.wayOut(model: Model): number
	return DriveRules.wayOut(model:GetAttribute("Kind"), model:GetAttribute("Driven"), model:GetAttribute("DoorSide"))
end

local function doors(e: Entry, now: number)
	local seat = DrivePose.of(e.kind)
	local at = e.model:GetAttribute("DoorAt")
	e.pose.doors = nil
	local taken = e.model:GetAttribute("TakenAt")
	if e.model:GetAttribute("DoorOut") ~= "steal" and e.model:GetAttribute("DriverAt") and type(taken) == "number" and now - taken < seat.LEAP_DOOR then
		e.pose.doors = { [if CarController.wayOut(e.model) == 1 then "frontRight" else "frontLeft"] = seat.doorLeap(math.max(now - taken, 0)) }
	end
	if type(at) == "number" then
		local t = now - at
		local out = e.model:GetAttribute("DoorOut")
		local swing, seconds = seat.doorIn, seat.ENTER
		if out == "steal" then
			swing, seconds = seat.doorSteal, seat.STEAL
		elseif out == "step" then
			swing, seconds = seat.doorOut, seat.EXIT
		elseif out then
			swing, seconds = seat.doorLeap, seat.LEAP_DOOR
		end
		if t >= 0 and t < seconds then
			local side = if e.model:GetAttribute("DoorSide") == 1 then "frontRight" else "frontLeft"
			local open: { [string]: number } = e.pose.doors or {}
			open[side] = swing(t)
			e.pose.doors = open
		end
	end
end

local function marks(e: Entry, sliding: boolean)
	local cf = e.chassis.CFrame
	local spec = VehicleKit.Specs[e.kind] or VehicleKit.Specs.car
	local w = spec.wheels
	for i, x in { w.x, -w.x } do
		if not sliding then
			e.marks[i] = nil
			continue
		end
		local at = cf * Vector3.new(x, 0.03 - spec.pivotY, w.rear)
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

local TAKEN = "taken:" -- the server's copies, at HeavyController
CarController.TAKEN = TAKEN

local function drop(e: Entry)
	if e.heavy then
		HeavyController.release(e.heavy)
	end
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

function CarController.step(dt: number)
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
			e = { model = m, chassis = chassis, kind = kind, paint = m:GetAttribute("Paint") or 1, v = nil, pose = {}, marks = {}, fx = nil, seen = true, lean = 0, heavy = nil }
			entries[m] = e
		end
		e.seen = true
		local distance = CarController.distanceTo(chassis.Position)
		local broken = m:GetAttribute("Broken") == true
		local sliding, braking = false, false
		local mine = own ~= nil and own.model == m
		if own and mine then
			e.pose = table.clone(own.state.pose)
			sliding, braking = own.state.sliding and own.state.grounded, own.state.braking
		else
			sliding, braking = readPose(e, dt)
		end
		doors(e, now)
		if distance < 220 then
			local life = m:GetAttribute("Life")
			local hurt = if broken then 1 elseif type(life) == "number" and life < DriveConfig.Car.smokeAt then 1 - life / DriveConfig.Car.smokeAt * 0.8 else 0
			smoke(e, hurt, sliding)
			marks(e, sliding)
		end
		if not VehicleKit.voxel(kind) then
			local id = m:GetAttribute("VehicleId")
			local key = e.heavy or `{TAKEN}{id}`
			e.heavy = key
			e.pose.tilt = DrivePose.of(kind).TILT
			HeavyController.draw(key, {
				id = if type(id) == "string" then id else "", kind = kind, paint = e.paint, distance = distance, night = night, braking = braking,
				root = chassis.CFrame * CFrame.new(0, -VehicleKit.Specs[kind].pivotY, 0), lap = m:GetAttribute("Lap") or 0, pose = e.pose,
				held = m:GetAttribute("Driven") == true or m:GetAttribute("Carried") == true, empty = true, broken = broken,
			}, parts, places)
			continue
		end
		local held = distance < HELD_RANGE and (m:GetAttribute("Driven") or m:GetAttribute("Carried"))
		local level = if held then "detail" else CarController.levelAt(distance, if e.v then e.v.level else nil)
		local better = if e.v then CarController.swap(e.v, level, not held) else level
		if better then
			local old = e.v
			e.v = CarController.borrow(kind, e.paint, better, not held)
			if old then
				CarController.giveBack(old)
			end
		end
		local v = e.v :: CarVisual.Visual
		CarVisual.dress(v, kind, e.paint, broken)
		if v.level == "detail" or v.level == "near" then
			CarVisual.setLights(v, night and not broken, braking, mine)
		end
		CarVisual.frames(v, chassis.CFrame, e.pose, parts, places)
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
	HeavyController.prepare(folder)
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
		CarController.step(math.min(dt, 0.1))
	end)
	CarController.configure(SettingsController.get("carDetail"), SettingsController.get("carDistance"))
	SettingsController.changed:Connect(function(key: string)
		if key == "carDetail" or key == "carDistance" then
			CarController.configure(SettingsController.get("carDetail"), SettingsController.get("carDistance"))
		end
	end)
	Net.get("CombatFx").OnClientEvent:Connect(function(kind: string, p: any)
		if kind == "CarBroken" and type(p) == "table" and typeof(p.pos) == "Vector3" then
			CombatVfx.burst(p.pos, Color3.fromRGB(214, 150, 74), true)
			CombatVfx.burst(p.pos + Vector3.new(0, 1, 0), Color3.fromRGB(46, 42, 40), true)
			CombatVfx.ground(p.pos - Vector3.new(0, PIVOT - 0.3, 0), 13, Color3.fromRGB(206, 170, 96))
			VfxKit.scorch(p.pos - Vector3.new(0, PIVOT - 0.05, 0), Vector3.yAxis, 13)
			local camera = Workspace.CurrentCamera
			local far = if camera then (camera.CFrame.Position - p.pos).Magnitude else 1000
			CombatVfx.shake(math.clamp(1 - far / 140, 0, 0.9))
		end
	end)
	task.delay(2, stock)
	HeavyController.start()
end

return CarController

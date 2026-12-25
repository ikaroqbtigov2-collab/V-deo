--!strict
-- Draws the hero abilities for every character nearby, from what the server replicates:
--   * attributes on the character: Channel (which ability is running), AimDir, Heat, OverheatUntil
--   * CombatFx: Shot / ShotEnd (things in flight), Blast, Overheat, Metal (cars that joined an ability),
--     Mount, CarThrow, Skyfall, SkyfallHit
-- The looks live in Shared/Vfx; this module decides when and where. Nothing here affects the fight.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = Shared:WaitForChild("Combat")
local Vfx = Shared:WaitForChild("Vfx")
local AbilityKit = require(Combat:WaitForChild("AbilityKit"))
local CombatConfig = require(Combat:WaitForChild("CombatConfig"))
local CombatVfx = require(Combat:WaitForChild("CombatVfx"))
local RigAnimator = require(Combat:WaitForChild("RigAnimator"))
local HeroData = require(Shared:WaitForChild("Config"):WaitForChild("HeroData"))
local LaserVfx = require(Vfx:WaitForChild("LaserVfx"))
local MagnetVfx = require(Vfx:WaitForChild("MagnetVfx"))
local VariantVfx = require(Shared:WaitForChild("Vfx"):WaitForChild("VariantVfx"))
local VfxKit = require(Vfx:WaitForChild("VfxKit"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))

local SettingsController = require(script.Parent:WaitForChild("SettingsController"))

local player = Players.LocalPlayer
local HeroFxController = {}

local SEE = 700 -- studs: channels further than this are not drawn
local BEAM = AbilityKit.get(HeroData.Flare.abilities.E, "E")
local SOLAR = AbilityKit.get(HeroData.Flare.abilities.G, "G")
local BALL = AbilityKit.get(HeroData.Magnet.abilities.E, "E")
local THRUST_WIDTH = 0.4 -- of each of the two beams
local THRUST_APART = 1.1 -- studs between them on the ground
local BALL_SCRAPS, RING_SCRAPS = 140, 12

-- One running ability of one character. `update` returns nothing; `stop(cut)` ends it, cut = at once.
type Show = { kind: string, update: (dt: number) -> (), stop: () -> () }
type Actor = { show: Show?, eyes: LaserVfx.Eyes?, eyesOf: BasePart?, cars: { Model } }
type Flying = { mover: { move: (cf: CFrame, dt: number) -> (), finish: () -> (), destroy: () -> () }, pos: Vector3, vel: Vector3, gravity: number, left: number, style: string, size: number }

local actors: { [Model]: Actor } = {}
local shots: { [number]: Flying } = {}
local throwing: { [Model]: { swarm: MagnetVfx.Swarm, field: MagnetVfx.Field, at: number } } = {} -- a ball leaving the hands
local marks: { { ring: MagnetVfx.Telegraph, t: number, seconds: number } } = {}
local carTrails: { [Model]: { trails: { Trail }, untilT: number } } = {}
local localAim: (() -> Vector3?)? = nil

-- The own character's aim comes straight from the camera, not from the server.
function HeroFxController.setLocalAim(f: () -> Vector3?)
	localAim = f
end

local function actorOf(model: Model): Actor
	local a = actors[model]
	if a == nil then
		a = { show = nil, eyes = nil, eyesOf = nil, cars = {} }
		actors[model] = a
	end
	return a
end

local function part(model: Model, name: string): BasePart?
	local p = model:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p else nil
end

local function shakeFrom(pos: Vector3, amount: number, reach: number)
	local camera = Workspace.CurrentCamera
	if camera then
		CombatVfx.shake(amount * math.clamp(1 - (camera.CFrame.Position - pos).Magnitude / reach, 0, 1))
	end
end

-- Eyes ----------------------------------------------------------------------------------------------------

local function eyesOf(model: Model): (LaserVfx.Eyes?, BasePart?)
	local head = part(model, "Head")
	if head == nil then
		return nil, nil
	end
	local a = actorOf(model)
	if a.eyes == nil or a.eyesOf ~= head then
		a.eyes = LaserVfx.eyes(head)
		a.eyesOf = head
	end
	return a.eyes, head
end

local function eyePoint(head: BasePart, side: number): Vector3
	local e = LaserVfx.eyeOf(head)
	return head.CFrame * Vector3.new(e.X * side, e.Y, e.Z)
end

-- Where a beam from `from` ends, and the surface there (nil in open air or on a body).
local function trace(model: Model, from: Vector3, dir: Vector3, range: number, pierce: boolean?): (Vector3, Vector3?)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = { model, VfxKit.folder() }
	if pierce then
		for other in RigAnimator.tracked() do
			table.insert(skip, other)
		end
	end
	params.FilterDescendantsInstances = skip
	local hit = Workspace:Raycast(from, dir * range, params)
	if hit == nil then
		return from + dir * range, nil
	end
	local owner = hit.Instance:FindFirstAncestorOfClass("Model")
	local body = owner ~= nil and owner:FindFirstChildOfClass("Humanoid") ~= nil
	return hit.Position, if body then nil else hit.Normal
end

local function aimOf(model: Model, smooth: Vector3?, dt: number): Vector3
	if model == player.Character and localAim then
		local aim = localAim()
		if aim then
			return aim
		end
	end
	local sent = model:GetAttribute("AimDir")
	local root = part(model, "HumanoidRootPart")
	local goal = if typeof(sent) == "Vector3" and sent.Magnitude > 0.1 then sent elseif root then root.CFrame.LookVector else Vector3.new(0, 0, -1)
	if smooth == nil then
		return goal
	end
	local mixed = smooth:Lerp(goal, 1 - math.exp(-dt * 16))
	return if mixed.Magnitude > 0.05 then mixed.Unit else goal
end

-- Channels ------------------------------------------------------------------------------------------------

local function beamShow(model: Model, kind: string): Show
	local spec = if kind == "Solar" then SOLAR else BEAM
	local beam: LaserVfx.LaserBeam? = nil
	local t = 0
	local aim: Vector3? = nil
	local eyes = eyesOf(model)
	return {
		kind = kind,
		update = function(dt: number)
			t += dt
			local head = part(model, "Head")
			if head == nil then
				return
			end
			local dir = aimOf(model, aim, dt)
			aim = dir
			if eyes then
				eyes.charge.Enabled = t < spec.windup - 0.1 -- a dark beat before it goes
				eyes.glow.Enabled = true
			end
			if t < spec.windup then
				return
			end
			local left, right = eyePoint(head, -1), eyePoint(head, 1)
			local from = (left + right) / 2
			if beam == nil then
				beam = LaserVfx.newBeam(spec.width)
				LaserVfx.play(if kind == "Solar" then "Release" else "Muzzle", from + dir, dir)
				shakeFrom(from, if kind == "Solar" then 1.1 else 0.35, 120)
			end
			local to, normal = trace(model, from, dir, spec.range, spec.pierce)
			local open = math.clamp((t - spec.windup) / 0.07, 0, 1);
			(beam :: LaserVfx.LaserBeam).update(left, right, to, normal, open, dt)
			shakeFrom(from, if kind == "Solar" then 0.4 else 0.1, 60)
			shakeFrom(to, if kind == "Solar" then 0.35 else 0.08, 50)
		end,
		stop = function()
			if beam then
				beam.stop()
			end
			if eyes then
				eyes.charge.Enabled = false
			end
		end,
	}
end

local function thrustShow(model: Model): Show
	local beams = { [-1] = LaserVfx.newBeam(THRUST_WIDTH), [1] = LaserVfx.newBeam(THRUST_WIDTH) } -- one per eye
	local t = 0
	return {
		kind = "Thrust",
		update = function(dt: number)
			t += dt
			local head, root = part(model, "Head"), part(model, "HumanoidRootPart")
			if head == nil or root == nil then
				return
			end
			-- a little ahead of the feet, against the way the body goes
			local vel = root.AssemblyLinearVelocity
			local lean = Vector3.new(-vel.X, 0, -vel.Z) * 0.006 + Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z) * 0.16
			local middle = eyePoint(head, 0)
			local to, normal = trace(model, middle, (Vector3.new(0, -1, 0) + lean).Unit, 90, true)
			for side, beam in beams do
				local eye = eyePoint(head, side)
				beam.update(eye, eye, to + root.CFrame.RightVector * (side * THRUST_APART / 2), normal, math.clamp(t / 0.06, 0, 1), dt)
			end
		end,
		stop = function()
			for _, beam in beams do
				beam.stop()
			end
		end,
	}
end

local function hand(model: Model): Vector3?
	local arm = part(model, "Right Arm")
	return if arm then arm.CFrame * Vector3.new(0, -arm.Size.Y / 2, 0) else nil
end

local function carOf(model: Model): BasePart?
	for _, car in actorOf(model).cars do
		if car.Parent and car.PrimaryPart then
			return car.PrimaryPart
		end
	end
	return nil
end

local function holdShow(model: Model): Show
	local root = part(model, "HumanoidRootPart") :: BasePart
	local field = MagnetVfx.newField(6)
	local swarm = MagnetVfx.newSwarm(root.Position, RING_SCRAPS, 1, 18)
	local at = root.Position + Vector3.new(0, 9, 0)
	local caught = false
	return {
		kind = "Hold",
		update = function(dt: number)
			local car = carOf(model)
			local M = CombatConfig.Metal
			at = if car then car.Position else root.CFrame * Vector3.new(M.holdSide * 0.6, M.holdUp * 0.7, -M.holdAhead * 0.6)
			local near = (at - root.Position).Magnitude < 18
			if near and not caught then
				caught = true
				MagnetVfx.play("Catch", at)
			end
			field.update(hand(model), at, if car then 6 else 2.4, dt)
			swarm.update("ring", if car then root.Position else at, if car then 7 else 2, dt)
		end,
		stop = function()
			field.destroy()
			swarm.destroy()
		end,
	}
end

local function ballShow(model: Model): Show
	local root = part(model, "HumanoidRootPart") :: BasePart
	local field = MagnetVfx.newField(8)
	local swarm = MagnetVfx.newSwarm(root.Position, BALL_SCRAPS, 3, 36)
	local t = 0
	return {
		kind = "Ball",
		update = function(dt: number)
			t += dt
			local radius = BALL.radiusMin + (BALL.radiusMax - BALL.radiusMin) * math.clamp(t / BALL.maxTime, 0, 1)
			local at = root.Position + Vector3.new(0, 4.5 + radius, 0)
			field.update(nil, at, radius, dt)
			swarm.update("ball", at, radius, dt)
			shakeFrom(at, 0.12, 50)
		end,
		stop = function()
			-- the shot that follows takes the ball over; with none, it falls apart
			local entry = { swarm = swarm, field = field, at = os.clock() }
			throwing[model] = entry
			task.delay(0.35, function()
				if throwing[model] == entry then
					throwing[model] = nil
					swarm.burst(14)
					field.destroy()
				end
			end)
		end,
	}
end

local function rideShow(model: Model): Show
	local root = part(model, "HumanoidRootPart") :: BasePart
	local field = MagnetVfx.newField(6)
	local swarm = MagnetVfx.newSwarm(root.Position, RING_SCRAPS + 6, 1.3, 20)
	local slab: MagnetVfx.Swarm? = nil
	local rail = VfxKit.holder("RideTrail")
	local trails = MagnetVfx.trails(rail, 1.1)
	return {
		kind = "Ride",
		update = function(dt: number)
			local car = carOf(model)
			local under = root.CFrame * Vector3.new(0, -5.2, 0)
			local at = if car then car.Position else under
			if car == nil then
				-- no car: a raft of scrap under the feet
				local s = slab or MagnetVfx.newSwarm(root.Position, 26, 2.4, 20)
				slab = s
				s.update("ball", root.CFrame * Vector3.new(0, -4.6, 0), 1.9, dt)
			end
			field.update(nil, at, 5.5, dt)
			swarm.update("ring", root.Position - Vector3.new(0, 2, 0), 9.5, dt)
			rail.CFrame = CFrame.new(under) * root.CFrame.Rotation
			local fast = root.AssemblyLinearVelocity.Magnitude > 30
			for _, trail in trails do
				trail.Enabled = fast
			end
		end,
		stop = function()
			field.destroy()
			swarm.burst(18)
			if slab then
				slab.burst(16)
			end
			for _, trail in trails do
				trail.Enabled = false
			end
			task.delay(0.6, function()
				rail:Destroy()
			end)
		end,
	}
end

local SHOWS: { [string]: (model: Model, kind: string) -> Show } = {
	Beam = beamShow,
	Solar = beamShow,
	Thrust = thrustShow,
	Hold = holdShow,
	Ball = ballShow,
	Ride = rideShow,
}

local function stopShow(a: Actor)
	if a.show then
		a.show.stop()
		a.show = nil
	end
end

local function updateActor(model: Model, eye: Vector3, dt: number, serverNow: number)
	local root = part(model, "HumanoidRootPart")
	if root == nil then
		return
	end
	local a = actors[model]
	local kind = model:GetAttribute("Channel")
	local near = (root.Position - eye).Magnitude < SEE
	local make = if near and type(kind) == "string" then SHOWS[kind] else nil
	if a and a.show and (make == nil or a.show.kind ~= kind) then
		stopShow(a)
		table.clear(a.cars)
	end
	if make then
		a = actorOf(model)
		if a.show == nil then
			a.show = make(model, kind :: string)
		end
		(a.show :: Show).update(dt)
	end
	-- how hot the eyes look
	local heat = model:GetAttribute("Heat")
	if type(heat) == "number" and near then
		local over = (model:GetAttribute("OverheatUntil") or 0) > serverNow
		if heat <= 0.02 and not over and kind == nil and (a == nil or a.eyes == nil) then
			return
		end
		local eyes = eyesOf(model)
		if eyes then
			local firing = kind == "Beam" or kind == "Solar" or kind == "Thrust" or kind == "Volley"
			local warn = heat >= CombatConfig.Heat.warnAt
			eyes.glow.Enabled = not over and (firing or heat > 0.35)
			eyes.embers.Enabled = not over and warn
			eyes.steam.Enabled = over or warn
			eyes.light.Brightness = if over or VfxKit.calm() then 0 elseif firing then 1.4 else heat * 0.8
		end
	end
end

-- Things in flight ----------------------------------------------------------------------------------------

local function onShot(p: any)
	if type(p.id) ~= "number" or typeof(p.from) ~= "Vector3" or typeof(p.vel) ~= "Vector3" then
		return
	end
	local mover
	if p.style == "bolt" then
		mover = LaserVfx.newBolt()
		LaserVfx.play("Muzzle", p.from, p.vel)
	elseif p.style == "scrap" then
		mover = MagnetVfx.newScrap(p.size or 1.8)
		MagnetVfx.play("Push", p.from, p.vel, 0.5)
	elseif p.style == "rubble" then
		mover = VariantVfx.newRubble(p.size or 2, if type(p.colors) == "table" then p.colors else nil)
	else
		local radius = (p.size or 8) / 2
		local thrower = if typeof(p.who) == "Instance" then actors[p.who :: Model] else nil
		if thrower and thrower.show and thrower.show.kind == "Ball" then
			stopShow(thrower) -- the shot can arrive before this frame saw the channel end
		end
		local entry = if typeof(p.who) == "Instance" then throwing[p.who :: Model] else nil
		if entry then
			throwing[p.who] = nil
		end
		local swarm = if entry then entry.swarm else MagnetVfx.newSwarm(p.from, BALL_SCRAPS, 3, 4)
		local field = if entry then entry.field else MagnetVfx.newField(8)
		local rail = VfxKit.holder("BallTrail")
		MagnetVfx.trails(rail, radius * 0.7)
		MagnetVfx.play("Push", p.from, p.vel, 1.6)
		shakeFrom(p.from, 0.8, 90)
		mover = {
			move = function(cf: CFrame, dt: number)
				rail.CFrame = cf
				swarm.update("ball", cf.Position, radius, dt)
				field.update(nil, cf.Position, radius, dt)
			end,
			finish = function()
				swarm.burst(62)
				field.destroy()
				task.delay(0.5, function()
					rail:Destroy()
				end)
			end,
			destroy = function()
				swarm.destroy()
				field.destroy()
				rail:Destroy()
			end,
		}
	end
	shots[p.id] = { mover = mover, pos = p.from, vel = p.vel, gravity = tonumber(p.gravity) or 0, left = (tonumber(p.life) or 2) + 0.5, style = p.style, size = p.size or 1 }
end

local function onShotEnd(p: any)
	local s = shots[p.id]
	if s == nil or typeof(p.pos) ~= "Vector3" then
		return
	end
	shots[p.id] = nil
	local normal = if typeof(p.normal) == "Vector3" then p.normal else Vector3.yAxis
	s.mover.finish()
	if s.style == "bolt" then
		LaserVfx.play("BoltHit", p.pos, normal)
		if not p.hit then
			VfxKit.scorch(p.pos, normal, 1.6)
		end
	elseif s.style == "scrap" then
		MagnetVfx.play("ScrapHit", p.pos, normal)
	elseif s.style == "rubble" then
		if s.size < 3 then -- the big one bursts by order of the server (VariantFx)
			VariantVfx.play("Punch", p.pos, normal)
		end
	else
		MagnetVfx.play("BallHit", p.pos, normal)
		shakeFrom(p.pos, 1.4, 160)
		if not p.hit then
			VfxKit.scorch(p.pos, normal, s.size * 1.6)
		end
	end
end

local function stepShots(dt: number)
	for id, s in shots do
		s.left -= dt
		if s.left <= 0 then
			shots[id] = nil
			s.mover.finish()
			continue
		end
		s.pos += s.vel * dt - Vector3.new(0, 0.5 * s.gravity * dt * dt, 0)
		s.vel -= Vector3.new(0, s.gravity * dt, 0)
		s.mover.move(CFrame.lookAt(s.pos, s.pos + s.vel), dt)
	end
end

-- Thrown cars drag a violet trail for a moment.
local function trailCar(car: Model)
	local chassis = car.PrimaryPart
	if chassis and carTrails[car] == nil then
		carTrails[car] = { trails = MagnetVfx.trails(chassis, 1.6), untilT = os.clock() + 1.1 }
	end
end

local function clearTrail(car: Model)
	local e = carTrails[car]
	carTrails[car] = nil
	for _, trail in e.trails do
		local a0, a1 = trail.Attachment0, trail.Attachment1
		trail:Destroy()
		if a0 then
			a0:Destroy()
		end
		if a1 then
			a1:Destroy()
		end
	end
end

-- Buildings -----------------------------------------------------------------------------------------------

local function onSkyfall(p: any)
	if typeof(p.target) ~= "Vector3" then
		return
	end
	local count = if type(p.buildings) == "table" then #p.buildings else 0
	table.insert(marks, {
		ring = MagnetVfx.newTelegraph(p.target, tonumber(p.radius) or 26),
		t = 0,
		seconds = (tonumber(p.impactAt) or 2.7) + math.max(count - 1, 0) * (tonumber(p.gap) or 0.4),
	})
	local rise = tonumber(p.rise) or 0.5
	local spots: { Vector3 } = {}
	for i = 1, count do
		local b = p.buildings[i]
		if type(b) == "table" and typeof(b.min) == "Vector3" and typeof(b.max) == "Vector3" then
			table.insert(spots, Vector3.new((b.min.X + b.max.X) / 2, b.min.Y, (b.min.Z + b.max.Z) / 2))
		end
	end
	for _, at in spots do
		task.delay(rise, function()
			MagnetVfx.play("Tear", at + Vector3.new(0, 2, 0))
			shakeFrom(at, 1, 260)
		end)
	end
	if #spots == 0 then
		-- no building near: a mass of scrap comes down instead
		local swarm = MagnetVfx.newSwarm(p.target + Vector3.new(0, 30, 0), 90, 3.6, 60)
		local field = MagnetVfx.newField(12)
		local seconds, t = tonumber(p.impactAt) or 2.7, 0
		task.spawn(function()
			while t < seconds do
				local dt = task.wait()
				t += dt
				local down = math.clamp((t - seconds * 0.72) / (seconds * 0.28), 0, 1)
				local at = p.target + Vector3.new(0, 85 * (1 - down * down) + 5, 0)
				swarm.update("ball", at, 10, dt)
				field.update(nil, at, 10, dt)
			end
			swarm.burst(80)
			field.destroy()
		end)
	end
end

local function onSkyfallHit(p: any)
	if typeof(p.pos) == "Vector3" then
		MagnetVfx.play("Landing", p.pos)
		VfxKit.scorch(p.pos, Vector3.yAxis, (tonumber(p.radius) or 26) * 1.4)
		shakeFrom(p.pos, 2.2, 320)
	end
end

function HeroFxController.onFx(kind: string, p: any)
	if type(p) ~= "table" then
		return
	end
	local who: Model? = if typeof(p.who) == "Instance" and p.who:IsA("Model") then p.who else nil
	if kind == "Shot" then
		onShot(p)
	elseif kind == "ShotEnd" then
		onShotEnd(p)
	elseif kind == "Blast" and typeof(p.pos) == "Vector3" then
		local normal = if typeof(p.normal) == "Vector3" then p.normal else Vector3.yAxis
		LaserVfx.play("Blast", p.pos, normal)
		VfxKit.scorch(p.pos, normal, 6)
		shakeFrom(p.pos, 0.8, 70)
	elseif kind == "Overheat" and who then
		local head = part(who, "Head")
		if head then
			LaserVfx.play("Overheat", eyePoint(head, 0), head.CFrame.LookVector)
		end
	elseif kind == "Metal" and who and type(p.cars) == "table" then
		local a = actorOf(who)
		for _, car in p.cars do
			if typeof(car) == "Instance" and car:IsA("Model") then
				table.insert(a.cars, car)
				if car.PrimaryPart then
					MagnetVfx.play("Catch", car.PrimaryPart.Position)
				end
			end
		end
	elseif kind == "Mount" and who then
		local root = part(who, "HumanoidRootPart")
		if root then
			MagnetVfx.play("Mount", root.Position - Vector3.new(0, 4, 0))
			shakeFrom(root.Position, 0.5, 40)
		end
	elseif kind == "CarThrow" and who and who:GetAttribute("CharacterId") == HeroData.Magnet.id then
		if typeof(p.car) == "Instance" and p.car:IsA("Model") and p.car.PrimaryPart then
			trailCar(p.car)
			local root = part(who, "HumanoidRootPart")
			local at = p.car.PrimaryPart.Position
			MagnetVfx.play("Push", at, if root then root.CFrame.LookVector else Vector3.yAxis)
			shakeFrom(at, 0.5, 60)
		end
	elseif kind == "Skyfall" then
		onSkyfall(p)
	elseif kind == "SkyfallHit" then
		onSkyfallHit(p)
	end
end

-- One frame of everything (after the poses, so the eyes are where the head is drawn).
function HeroFxController.step(dt: number)
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	local serverNow = Workspace:GetServerTimeNow()
	for model in RigAnimator.tracked() do
		updateActor(model, eye, dt, serverNow)
	end
	for model, a in actors do
		if model.Parent == nil then
			stopShow(a)
			actors[model] = nil
		end
	end
	stepShots(dt)
	for i = #marks, 1, -1 do
		local m = marks[i]
		m.t += dt
		if m.t >= m.seconds then
			m.ring.destroy()
			table.remove(marks, i)
		else
			m.ring.update(m.t / m.seconds, dt)
		end
	end
	for car, e in carTrails do
		if car.Parent == nil then
			carTrails[car] = nil
		elseif os.clock() > e.untilT then
			clearTrail(car)
		end
	end
	VfxKit.step()
end

function HeroFxController.start()
	VfxKit.preload()
	VfxKit.setOptions({ reduceFlashes = SettingsController.get("reduceFlashes") })
	SettingsController.changed:Connect(function(key: string, value: any)
		if key == "reduceFlashes" then
			VfxKit.setOptions({ reduceFlashes = value })
		end
	end)
	Net.get("CombatFx").OnClientEvent:Connect(HeroFxController.onFx)
	-- after RigAnimator posed everyone (CombatPoses, Camera + 1)
	RunService:BindToRenderStep("HeroFx", Enum.RenderPriority.Camera.Value + 3, HeroFxController.step)
end

return HeroFxController

--!strict
-- Driving, server side. Every fighter gets into the nearest car, van, truck or bus, and out of it, with the "Drive"
-- action; who cannot lift cars (car = "drive" in HeroData / VariantData) may use the car button ("Grab") for it too.
-- "Car" below means any of them: the numbers come from DriveConfig.of(kind), the seat and times from DrivePose.of(kind).
--
-- The car's shell is welded to the driver's root, so it moves with the character and the driver's own machine
-- simulates it (DriveController), like walking or flying. Here the server decides everything that matters:
-- who gets in, whether the movement is possible, what the car breaks, whom it runs over, how much it stands.
--
-- Attributes on the character: Driving, DriveAt (server time), DriveSide (-1 left door, 1 right), DriveSteal
-- (the driver has to be pulled out first), DriveCar
-- (VehicleId), CarKind (which kind it was, also after getting out); after getting out with the button ExitAt (server time), ExitSide, ExitKind ("step" | "leap") and
-- ExitCar, from which RigAnimator shows the body coming out. On the car: Carried (nobody else may take it), Driven, Life (0..1), DoorAt, DoorSide, DoorOut (ExitKind, or "steal"),
-- Broken. Events (CombatFx): CarBump, CarKick and CarExit to the driver, CarBroken to everyone.
-- CombatService calls in through its hooks (enterCar, leaveCar, carAbsorb, carKick, stealCar, carDriver).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local City = Shared:WaitForChild("City")
local DriveConfig = require(Shared:WaitForChild("Config"):WaitForChild("DriveConfig"))
local DriveRules = require(City:WaitForChild("DriveRules"))
local VehicleKit = require(City:WaitForChild("VehicleKit"))
local DrivePose = require(Shared:WaitForChild("Combat"):WaitForChild("DrivePose"))
local CombatService = require(script.Parent:WaitForChild("CombatService"))
local TrafficService = require(script.Parent:WaitForChild("TrafficService"))

local ENTER, LEAVE, HIT, CHECK = DriveConfig.Enter, DriveConfig.Leave, DriveConfig.Hit, DriveConfig.Check -- what is the same for all

local DriveService = {}

type Combatant = CombatService.Combatant
export type Drive = {
	c: Combatant,
	k: DriveConfig.Kind, -- its numbers
	pose: DrivePose.Seat,
	half: Vector3, -- of its size
	model: Model,
	chassis: BasePart,
	weld: Weld,
	since: number,
	settle: number, -- seconds before the button lets out again
	last: Vector3, -- where the car was at the last check
	good: CFrame, -- the car at the last movement that was possible
	allowance: number, -- studs (DriveRules.allow)
	trail: { { t: number, at: Vector3 } }, -- the last moments, to measure the speed
	speed: number, -- measured here, not what the driver's machine says
	dir: Vector3, -- the way it moves
	backs: number, -- how often it was put back
	backAt: number,
	wallAt: number, -- the last wall that cost bodywork
	met: { [any]: number }, -- when each person or car was last hit
}

local drives: { [Combatant]: Drive } = {}
local byModel: { [Model]: Drive } = {}
local readyAt: { [Combatant]: number } = setmetatable({}, { __mode = "k" }) :: any
local hooks: { [string]: any } = {} -- phase, sweep
local fx: any = nil
local clock: (() -> number)? = nil

local function now(): number
	return if clock then clock() else Workspace:GetServerTimeNow()
end

local function life(model: Model): number
	local v = model:GetAttribute("Life")
	return if type(v) == "number" then v else 1
end

function DriveService.of(c: Combatant): Drive?
	return drives[c]
end

function DriveService.driverOf(model: Instance): Combatant?
	local d = byModel[model :: Model]
	return if d then d.c else nil
end

local function shell(model: Model, driven: boolean)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Massless = driven -- the driver's root carries the assembly
			p.CanCollide = not driven -- DriveController finds what it touches; the engine would throw the car
			p.CanQuery = true
		end
	end
end

-- Getting in ------------------------------------------------------------------------------------

-- Not called SeatWeld: that name belongs to the engine's seats, whose weld goes when the character jumps.
local function fasten(c: Combatant, chassis: BasePart, seat: CFrame): Weld
	local weld = Instance.new("Weld")
	weld.Name = "DriveWeld"
	weld.Part0 = c.root
	weld.Part1 = chassis
	weld.C0 = seat:Inverse()
	weld.Parent = chassis
	return weld
end

function DriveService.enter(c: Combatant): boolean
	local t = now()
	if drives[c] or t < (readyAt[c] or 0) or c.character:GetAttribute("Flying") then
		return false
	end
	local model = TrafficService.grab(c.root.Position, ENTER.range, function(kind: string, car: Model?): boolean
		return car == nil or (not car:GetAttribute("Broken") and car:GetPivot().UpVector.Y > 0.5)
	end, DriveRules.reach)
	local chassis = model and model.PrimaryPart
	if model == nil or chassis == nil then
		return false
	end
	local kind = model:GetAttribute("Kind")
	local k, pose = DriveConfig.of(kind), DrivePose.of(kind)
	-- a car that was driving along until this moment still has its driver
	local taken = model:GetAttribute("TakenAt")
	local someone = model:GetAttribute("DriverAt") ~= nil and type(taken) == "number" and Workspace:GetServerTimeNow() - taken < 0.05
	-- by the driver's door, unless clearly on the other side: from there the driver is pushed out
	local side = if k.Doors == 1 then pose.SIDE elseif chassis.CFrame:PointToObjectSpace(c.root.Position).X > (if someone then 2.5 else 0.5) then 1 else -1
	local steal = someone and side == pose.SIDE
	chassis.AssemblyLinearVelocity = Vector3.zero
	chassis.AssemblyAngularVelocity = Vector3.zero
	-- level again: a car that lies a little crooked would be driven crooked
	local look = chassis.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	chassis.CFrame = CFrame.lookAt(chassis.Position, chassis.Position + (if flat.Magnitude > 0.01 then flat else Vector3.zAxis))
	shell(model, true)
	c.root.CFrame = chassis.CFrame * pose.SEAT
	local weld = fasten(c, chassis, pose.SEAT)
	pcall(function()
		chassis:SetNetworkOwner(c.player)
	end)

	local d: Drive = {
		c = c, k = k, pose = pose, half = (VehicleKit.Specs[kind] or VehicleKit.Specs.car).size / 2,
		model = model, chassis = chassis, weld = weld, since = t, settle = if steal then k.Enter.stealSettle else k.Enter.settle, last = chassis.Position, good = chassis.CFrame,
		allowance = DriveRules.fullAllowance(k.Feel), trail = { { t = t, at = chassis.Position } }, speed = 0,
		dir = chassis.CFrame.LookVector, backs = 0, backAt = 0, wallAt = 0, met = {},
	}
	drives[c], byModel[model] = d, d
	c.driving = model
	model:SetAttribute("Carried", true)
	model:SetAttribute("Driven", true)
	model:SetAttribute("Life", life(model))
	model:SetAttribute("DoorOut", if steal then "steal" else nil)
	model:SetAttribute("DoorSide", side)
	model:SetAttribute("DoorAt", t)
	c.character:SetAttribute("ExitAt", nil)
	c.character:SetAttribute("DriveCar", model:GetAttribute("VehicleId"))
	c.character:SetAttribute("CarKind", kind)
	c.character:SetAttribute("DriveSide", side)
	c.character:SetAttribute("DriveSteal", if steal then true else nil)
	c.character:SetAttribute("DriveAt", t)
	c.character:SetAttribute("Driving", true)
	return true
end

-- Getting out -----------------------------------------------------------------------------------

-- The first free place around the car (and which of its Exits it is).
local function wayOut(d: Drive, first: number?): (CFrame, number)
	local look = d.chassis.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local base = CFrame.lookAt(d.chassis.Position, d.chassis.Position + (if flat.Magnitude > 0.01 then flat else Vector3.zAxis))
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { d.c.character, d.model }
	local last = #d.k.Exits
	for i, offset in d.k.Exits do
		if first and i < first then
			continue
		end
		local at = base * CFrame.new(offset)
		if i == last then
			return at, i
		end
		local free = true
		for _, p in Workspace:GetPartBoundsInBox(at + Vector3.new(0, 0.6, 0), Vector3.new(3, 4, 3), overlap) do
			if p.CanCollide then
				free = false
				break
			end
		end
		if free then
			return at, i
		end
	end
	return base, last
end

-- why: "left" | "eject" (up through the roof) | "thrown" | "broken" | "down" | "reset"
function DriveService.leave(c: Combatant, why: string): boolean
	local d = drives[c]
	if d == nil or (why == "left" and now() < d.since + d.settle) then
		return false
	end
	drives[c], byModel[d.model] = nil, nil
	c.driving = nil
	if why == "thrown" or why == "broken" then -- to find out why a driver fell out
		print(`[DriveService] {c.character.Name} out of the car: {why}, speed {math.floor(d.speed)}, bodywork {math.floor(life(d.model) * 100)}%, put back {d.backs}, height {math.floor(d.chassis.Position.Y)}`)
	end
	local t = now()
	readyAt[c] = t + (if why == "broken" then ENTER.thrownWait else ENTER.cooldown)
	local velocity = d.dir * d.speed
	local upright = d.chassis.CFrame.UpVector.Y > 0.3
	local alive = c.character.Parent ~= nil
	local spot, exit = wayOut(d, if why == "eject" or why == "broken" or not upright then #d.k.Exits else nil)
	d.weld:Destroy()
	local side = if d.chassis.CFrame:PointToObjectSpace(spot.Position).X > 0 then 1 else -1
	local kind: string? = nil -- by a door, with an animation
	if why == "left" and exit <= d.k.Doors then
		kind = if d.speed >= LEAVE.leapFrom then "leap" else "step"
	end
	local out = velocity * 0.6 + Vector3.new(0, if why == "eject" then 58 else 46, 0)
	if kind == "leap" then
		out = velocity * LEAVE.keep + spot.RightVector * side * LEAVE.leapOut + Vector3.new(0, LEAVE.leapUp, 0)
	elseif kind == "step" then
		out = Vector3.zero
	elseif why == "left" then
		out = velocity * 0.35
	end
	if alive then
		c.character:SetAttribute("ExitKind", kind)
		c.character:SetAttribute("ExitSide", side)
		c.character:SetAttribute("ExitCar", d.model:GetAttribute("VehicleId"))
		c.character:SetAttribute("ExitAt", if kind then t else nil)
		if kind then -- both hands busy until the feet are on the road
			c.state.busyUntil = math.max(c.state.busyUntil, t + (if kind == "step" then d.pose.FREE else d.pose.LEAP))
		end
		c.character:SetAttribute("Driving", nil)
		c.character:SetAttribute("DriveCar", nil)
		if c.humanoid.Health > 0 then
			c.root.CFrame = spot
			c.root.AssemblyAngularVelocity = Vector3.zero
			c.root.AssemblyLinearVelocity = out
			if c.player and why ~= "reset" then
				fx:FireClient(c.player, "CarExit", { at = spot, vel = out, kind = kind }) -- their machine moves the character
			end
		end
	end
	if d.model.Parent then
		d.model:SetAttribute("Driven", nil)
		d.model:SetAttribute("Carried", nil)
		d.model:SetAttribute("DoorSide", side)
		d.model:SetAttribute("DoorOut", kind or "leap")
		d.model:SetAttribute("DoorAt", t)
		shell(d.model, false)
		pcall(function()
			d.chassis:SetNetworkOwner(nil)
		end)
		d.chassis.AssemblyLinearVelocity = velocity * (if kind == "step" then LEAVE.rolls else LEAVE.keep)
		d.chassis.AssemblyAngularVelocity = Vector3.zero
		TrafficService.keep(d.model)
	end
	return true
end

-- Damage ----------------------------------------------------------------------------------------

local function breakCar(d: Drive)
	local c, model = d.c, d.model
	model:SetAttribute("Life", 0)
	model:SetAttribute("Broken", true)
	DriveService.leave(c, "broken")
	fx:FireAllClients("CarBroken", { car = model, pos = d.chassis.Position })
	d.chassis.AssemblyLinearVelocity += Vector3.new(0, 26, 0)
	CombatService.harm(c, d.k.Car.brokenDamage)
end

-- The bodywork takes its share of a hit on the driver; returns what is left for them.
function DriveService.absorb(c: Combatant, amount: number): number
	local d = drives[c]
	if d == nil then
		return amount
	end
	local left = life(d.model) * d.k.Car.health
	local car, rest = DriveRules.share(amount, left)
	d.model:SetAttribute("Life", math.max((left - car) / d.k.Car.health, 0))
	if left - car <= 0.5 then
		task.defer(function()
			if drives[c] == d then
				breakCar(d)
			end
		end)
	end
	return rest
end

-- What the driving itself costs. It leaves the car smoking, never in pieces.
local function wear(d: Drive, amount: number)
	local left = life(d.model)
	d.model:SetAttribute("Life", math.max(left - amount / d.k.Car.health, math.min(left, d.k.Car.wornTo)))
end

-- A strong hit pushes the car instead of throwing the driver.
function DriveService.kick(c: Combatant, velocity: Vector3)
	if c.player and drives[c] then
		fx:FireClient(c.player, "CarKick", { vel = velocity * 0.45 })
	end
end

-- Someone who lifts cars takes one with an enemy at the wheel: the driver falls out of it.
function DriveService.steal(c: Combatant, range: number): boolean
	local best: Drive? = nil
	local bestDist = range
	for driver, d in drives do
		local dist = (d.chassis.Position - c.root.Position).Magnitude
		if dist < bestDist and CombatService.canDamage(c, driver) then
			best, bestDist = d, dist
		end
	end
	if best == nil then
		return false
	end
	local driver = best.c
	DriveService.leave(driver, "thrown")
	readyAt[driver] = now() + 2
	CombatService.hit(c, driver, { amount = 6, stun = 0.5, knock = nil, guardCost = 0, heavy = true, source = "car" })
	return true
end

-- What it meets on the way ------------------------------------------------------------------------

local function people(d: Drive, t: number)
	local amount = DriveRules.runOver(d.speed, d.k.Hit)
	if amount <= 0 then
		return
	end
	for _, v in CombatService.inBox(d.chassis.CFrame + d.dir * d.speed * 0.04, d.k.Hit.reach, d.c.character) do
		if t < (d.met[v] or 0) + HIT.again or not CombatService.canDamage(d.c, v) then
			continue
		end
		d.met[v] = t
		CombatService.hit(d.c, v, {
			amount = amount,
			stun = HIT.stun,
			knock = d.dir * d.speed * 1.1 + Vector3.new(0, 24 + d.speed * 0.25, 0),
			guardCost = HIT.guardCost,
			heavy = true,
			ragdoll = true,
			source = "car",
		})
	end
end

-- The other car flies off with part of the speed; this one loses the rest. A bus hardly moves for a car.
local function bumpCar(d: Drive, other: Model, t: number)
	local body = other.PrimaryPart
	if body == nil or t < (d.met[other] or 0) + 0.5 then
		return
	end
	d.met[other] = t
	local mine, its = d.k.Car.mass, DriveConfig.of(other:GetAttribute("Kind")).Car.mass
	local share, keep = DriveRules.meet(mine, its)
	local away = body.Position - d.chassis.Position
	local flat = Vector3.new(away.X, 0, away.Z)
	local out = if flat.Magnitude > 0.1 then flat.Unit else d.dir
	local push = d.speed * HIT.carPush * share
	body.AssemblyLinearVelocity = (d.dir * 0.75 + out * 0.45) * push + Vector3.new(0, HIT.carLift * share * math.clamp(d.speed / 50, 0, 1.4), 0)
	local spin = d.dir:Cross(out).Y
	body.AssemblyAngularVelocity = Vector3.new(0, spin * d.speed * 0.05 * share, 0)
	TrafficService.keep(other)
	if d.c.player then
		fx:FireClient(d.c.player, "CarBump", { keep = keep, pos = d.chassis.Position + out * math.min(6, d.half.Z), power = d.speed })
	end
	if d.speed > 20 then
		wear(d, HIT.carDamage * d.speed / 50 * math.clamp(its / mine, 0.4, 2))
	end
end

local function traffic(d: Drive, t: number)
	if d.speed < 5 then
		return
	end
	local cf = d.chassis.CFrame + d.dir * d.speed * 0.05
	for _, id in TrafficService.touching(cf, d.half, 0.3) do
		local other = TrafficService.take(id)
		if other then
			bumpCar(d, other, t)
		end
	end
	for _, other in TrafficService.loose(d.chassis.Position, d.half.Z + 20) do
		if not drives[d.c] then
			return
		end
		local body = other.PrimaryPart
		if other ~= d.model and body and DriveRules.overlap(cf, d.half, body.CFrame, body.Size / 2, 0.3) then
			bumpCar(d, other, t)
		end
	end
end

local function buildings(d: Drive, from: Vector3, t: number)
	local power = DriveRules.power(d.speed, d.k.Hit)
	if power < HIT.minPower or hooks.sweep == nil then
		return
	end
	local nose = d.dir * (d.half.Z - 1.3)
	local broken = hooks.sweep(from + nose, d.chassis.Position + nose + d.dir * d.speed * 0.12, d.k.Hit.radius, power, d.c.player)
	if broken > 0 and power >= HIT.wallPower and t > d.wallAt + 0.5 then
		d.wallAt = t
		wear(d, d.k.Hit.wallDamage)
	end
end

-- The car was somewhere it cannot be: back to the last good place. The driver's machine is told, because it moves
-- the car; until it answers its positions are ignored.
local function putBack(d: Drive, t: number)
	if t < d.backAt + CHECK.answer then
		return
	end
	d.backs += 1
	if d.backs > CHECK.backs then
		DriveService.leave(d.c, "thrown")
		return
	end
	d.backAt = t
	d.c.root.CFrame = d.good * d.pose.SEAT
	d.c.root.AssemblyLinearVelocity = Vector3.zero
	if d.c.player then
		fx:FireClient(d.c.player, "CarBack", { at = d.good })
	end
end

-- Speed over the last moments: a single check can see no movement at all, or two at once.
local function measure(d: Drive, t: number, pos: Vector3)
	table.insert(d.trail, { t = t, at = pos })
	while #d.trail > 2 and t - d.trail[2].t >= CHECK.window do
		table.remove(d.trail, 1)
	end
	local first = d.trail[1]
	local flat = (pos - first.at) * Vector3.new(1, 0, 1)
	d.speed = math.min(flat.Magnitude / math.max(t - first.t, 1e-2), d.k.Feel.maxSpeed)
end

-- One look at every driven car.
function DriveService.check(dt: number)
	local t = now()
	for c, d in drives do
		if c.character.Parent == nil or c.humanoid.Health <= 0 then
			DriveService.leave(c, "down")
			continue
		elseif hooks.phase and hooks.phase() ~= "Match" then
			DriveService.leave(c, "reset")
			continue
		elseif d.model.Parent == nil or d.chassis.Parent == nil then
			DriveService.leave(c, "thrown")
			continue
		elseif d.weld.Parent == nil or d.weld.Part0 ~= c.root or d.weld.Part1 ~= d.chassis then
			d.weld:Destroy() -- whatever undid it, the driver stays in the car
			d.weld = fasten(c, d.chassis, d.pose.SEAT)
		end
		local pos = d.chassis.Position
		local from = d.last
		local moved = pos - from
		if t > d.since + 0.5 then -- getting in moved the root, so the first moment does not count
			local ok, left = DriveRules.allow(d.allowance, moved.Magnitude, dt, d.k.Feel)
			d.allowance = left
			if not ok then
				putBack(d, t)
				continue
			end
			if d.backs > 0 and t > d.backAt + CHECK.forget then
				d.backs -= 1
				d.backAt = t
			end
		end
		d.last = pos
		d.good = d.chassis.CFrame
		measure(d, t, pos)
		local flat = Vector3.new(moved.X, 0, moved.Z)
		if flat.Magnitude > 0.05 then
			d.dir = flat.Unit
		end
		if pos.Y < -30 then
			DriveService.leave(c, "thrown")
			continue
		end
		if t > d.since + 0.4 then
			people(d, t)
			traffic(d, t)
			if drives[c] == d then
				buildings(d, from, t)
			end
		end
	end
end

function DriveService.reset()
	for c in table.clone(drives) do
		DriveService.leave(c, "reset")
	end
end

-- Hooks this service needs; tests bring their own events and time.
function DriveService.prepare(events: any, own: { [string]: any }, time: (() -> number)?)
	fx, hooks, clock = events, own, time
	CombatService.setHooks({
		enterCar = DriveService.enter,
		leaveCar = DriveService.leave,
		carAbsorb = DriveService.absorb,
		carKick = DriveService.kick,
		stealCar = DriveService.steal,
		carDriver = DriveService.driverOf,
	})
end

function DriveService.start()
	local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
	local MatchService = require(script.Parent:WaitForChild("MatchService")) :: any
	local DestructionService = require(script.Parent:WaitForChild("DestructionService")) :: any
	DriveService.prepare(Net.get("CombatFx"), { phase = MatchService.getPhase, sweep = DestructionService.sweep })
	local waited = 0
	RunService.Heartbeat:Connect(function(dt: number)
		waited += dt
		if waited >= CHECK.every then
			DriveService.check(waited)
			waited = 0
		end
	end)
end

return DriveService

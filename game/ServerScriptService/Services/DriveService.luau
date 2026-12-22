--!strict
-- Driving, server side. A fighter who cannot lift a car (car = "drive" in HeroData / VariantData) gets into the
-- nearest one with the car button and out of it with the same button.
--
-- The car's shell is welded to the driver's root, so it moves with the character and the driver's own machine
-- simulates it (DriveController), like walking or flying. Here the server decides everything that matters:
-- who gets in, whether the movement is possible, what the car breaks, whom it runs over, how much it stands.
--
-- Attributes on the character: Driving, DriveAt (server time), DriveSide (-1 left door, 1 right), DriveCar
-- (VehicleId). On the car: Carried (nobody else may take it), Driven, Life (0..1), DoorAt, DoorSide, DoorOut,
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

local ENTER, CAR, HIT, CHECK = DriveConfig.Enter, DriveConfig.Car, DriveConfig.Hit, DriveConfig.Check

local DriveService = {}

type Combatant = CombatService.Combatant
export type Drive = {
	c: Combatant,
	model: Model,
	chassis: BasePart,
	weld: Weld,
	since: number,
	last: Vector3, -- where the car was at the last check
	speed: number, -- measured here, not what the driver's machine says
	dir: Vector3, -- the way it moves
	strikes: number,
	flippedAt: number?,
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
			p.CanCollide = not (driven and p.Name == "Wheel") -- DriveController keeps the height itself
			p.CanQuery = true
		end
	end
end

-- Getting in ------------------------------------------------------------------------------------

function DriveService.enter(c: Combatant): boolean
	local t = now()
	if drives[c] or t < (readyAt[c] or 0) or c.character:GetAttribute("Flying") then
		return false
	end
	local model = TrafficService.grab(c.root.Position, ENTER.range, function(kind: string, car: Model?): boolean
		return VehicleKit.voxel(kind) and (car == nil or (not car:GetAttribute("Broken") and (car:GetPivot().UpVector.Y > 0.5)))
	end)
	local chassis = model and model.PrimaryPart
	if model == nil or chassis == nil then
		return false
	end
	local side = if chassis.CFrame:PointToObjectSpace(c.root.Position).X > 0.5 then 1 else -1
	chassis.AssemblyLinearVelocity = Vector3.zero
	chassis.AssemblyAngularVelocity = Vector3.zero
	-- level again: a car that lies a little crooked would be driven crooked
	local look = chassis.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	chassis.CFrame = CFrame.lookAt(chassis.Position, chassis.Position + (if flat.Magnitude > 0.01 then flat else Vector3.zAxis))
	shell(model, true)
	c.root.CFrame = chassis.CFrame * DrivePose.SEAT
	local weld = Instance.new("Weld")
	weld.Name = "SeatWeld"
	weld.Part0 = c.root
	weld.Part1 = chassis
	weld.C0 = DrivePose.SEAT:Inverse()
	weld.Parent = chassis
	pcall(function()
		chassis:SetNetworkOwner(c.player)
	end)

	local d: Drive = {
		c = c, model = model, chassis = chassis, weld = weld, since = t, last = chassis.Position, speed = 0,
		dir = chassis.CFrame.LookVector, strikes = 0, flippedAt = nil, wallAt = 0, met = {},
	}
	drives[c], byModel[model] = d, d
	c.driving = model
	model:SetAttribute("Carried", true)
	model:SetAttribute("Driven", true)
	model:SetAttribute("Life", life(model))
	model:SetAttribute("DoorOut", nil)
	model:SetAttribute("DoorSide", side)
	model:SetAttribute("DoorAt", t)
	c.character:SetAttribute("DriveCar", model:GetAttribute("VehicleId"))
	c.character:SetAttribute("DriveSide", side)
	c.character:SetAttribute("DriveAt", t)
	c.character:SetAttribute("Driving", true)
	return true
end

-- Getting out -----------------------------------------------------------------------------------

-- The first free place around the car, with road or floor under it.
local function wayOut(d: Drive, first: number?): CFrame
	local look = d.chassis.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local base = CFrame.lookAt(d.chassis.Position, d.chassis.Position + (if flat.Magnitude > 0.01 then flat else Vector3.zAxis))
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { d.c.character, d.model }
	local last = #DriveConfig.Exits
	for i, offset in DriveConfig.Exits do
		if first and i < first then
			continue
		end
		local at = base * CFrame.new(offset)
		if i == last then
			return at
		end
		local free = true
		for _, p in Workspace:GetPartBoundsInBox(at + Vector3.new(0, 0.6, 0), Vector3.new(3, 4, 3), overlap) do
			if p.CanCollide then
				free = false
				break
			end
		end
		if free then
			return at
		end
	end
	return base
end

-- why: "left" | "eject" (up through the roof) | "thrown" | "broken" | "down" | "reset"
function DriveService.leave(c: Combatant, why: string): boolean
	local d = drives[c]
	if d == nil then
		return false
	end
	drives[c], byModel[d.model] = nil, nil
	c.driving = nil
	local t = now()
	readyAt[c] = t + (if why == "broken" then ENTER.thrownWait else ENTER.cooldown)
	local velocity = d.dir * d.speed
	local upright = d.chassis.CFrame.UpVector.Y > 0.3
	local alive = c.character.Parent ~= nil
	local spot = wayOut(d, if why == "eject" or why == "broken" or not upright then #DriveConfig.Exits else nil)
	d.weld:Destroy()
	local out = if why == "left" then velocity * 0.35 else velocity * 0.6 + Vector3.new(0, if why == "eject" then 58 else 46, 0)
	if alive then
		c.character:SetAttribute("Driving", nil)
		c.character:SetAttribute("DriveCar", nil)
		if c.humanoid.Health > 0 then
			c.root.CFrame = spot
			c.root.AssemblyAngularVelocity = Vector3.zero
			c.root.AssemblyLinearVelocity = out
			if c.player and why ~= "reset" then
				fx:FireClient(c.player, "CarExit", { at = spot, vel = out }) -- their machine moves the character
			end
		end
	end
	if d.model.Parent then
		local side = if d.chassis.CFrame:PointToObjectSpace(spot.Position).X > 0 then 1 else -1
		d.model:SetAttribute("Driven", nil)
		d.model:SetAttribute("Carried", nil)
		d.model:SetAttribute("DoorSide", side)
		d.model:SetAttribute("DoorOut", true)
		d.model:SetAttribute("DoorAt", t)
		shell(d.model, false)
		pcall(function()
			d.chassis:SetNetworkOwner(nil)
		end)
		d.chassis.AssemblyLinearVelocity = velocity * 0.7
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
	CombatService.harm(c, CAR.brokenDamage)
end

-- The bodywork takes its share of a hit on the driver; returns what is left for them.
function DriveService.absorb(c: Combatant, amount: number): number
	local d = drives[c]
	if d == nil then
		return amount
	end
	local left = life(d.model) * CAR.health
	local car, rest = DriveRules.share(amount, left)
	d.model:SetAttribute("Life", math.max((left - car) / CAR.health, 0))
	if left - car <= 0.5 then
		task.defer(function()
			if drives[c] == d then
				breakCar(d)
			end
		end)
	end
	return rest
end

local function wear(d: Drive, amount: number)
	local left = life(d.model) * CAR.health - amount
	d.model:SetAttribute("Life", math.max(left / CAR.health, 0))
	if left <= 0.5 then
		breakCar(d)
	end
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
	local amount = DriveRules.runOver(d.speed)
	if amount <= 0 then
		return
	end
	for _, v in CombatService.inBox(d.chassis.CFrame + d.dir * d.speed * 0.04, HIT.reach, d.c.character) do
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

-- The other car flies off with part of the speed; this one loses the rest.
local function bumpCar(d: Drive, other: Model, t: number)
	local body = other.PrimaryPart
	if body == nil or t < (d.met[other] or 0) + 0.5 then
		return
	end
	d.met[other] = t
	local away = body.Position - d.chassis.Position
	local flat = Vector3.new(away.X, 0, away.Z)
	local out = if flat.Magnitude > 0.1 then flat.Unit else d.dir
	local push = d.speed * HIT.carPush
	body.AssemblyLinearVelocity = (d.dir * 0.75 + out * 0.45) * push + Vector3.new(0, HIT.carLift * math.clamp(d.speed / 50, 0, 1.4), 0)
	local spin = d.dir:Cross(out).Y
	body.AssemblyAngularVelocity = Vector3.new(0, spin * d.speed * 0.05, 0)
	TrafficService.keep(other)
	if d.c.player then
		fx:FireClient(d.c.player, "CarBump", { keep = HIT.carKeep, pos = d.chassis.Position + out * 6, power = d.speed })
	end
	if d.speed > 20 then
		wear(d, HIT.carDamage * d.speed / 50)
	end
end

local function touches(d: Drive, pos: Vector3, halfLength: number): boolean
	local p = (d.chassis.CFrame + d.dir * d.speed * 0.05):PointToObjectSpace(pos)
	return math.abs(p.X) < 7.4 and math.abs(p.Z) < 8.5 + halfLength and math.abs(p.Y) < 6
end

local function traffic(d: Drive, t: number)
	if d.speed < 5 then
		return
	end
	local id, pos = TrafficService.nearestVehicle(d.chassis.Position, 26)
	if id and pos and touches(d, pos + Vector3.new(0, 2.35, 0), 5) then
		local other = TrafficService.take(id)
		if other then
			bumpCar(d, other, t)
		end
	end
	for _, other in TrafficService.loose(d.chassis.Position, 18) do
		if not drives[d.c] then
			return
		end
		if other ~= d.model and other.PrimaryPart and touches(d, other.PrimaryPart.Position, 5) then
			bumpCar(d, other, t)
		end
	end
end

local function buildings(d: Drive, from: Vector3, t: number)
	local power = DriveRules.power(d.speed)
	if power < HIT.minPower or hooks.sweep == nil then
		return
	end
	local nose = d.dir * 7
	local broken = hooks.sweep(from + nose, d.chassis.Position + nose + d.dir * d.speed * 0.12, HIT.radius, power, d.c.player)
	if broken > 0 and power >= HIT.wallPower and t > d.wallAt + 0.5 then
		d.wallAt = t
		wear(d, HIT.wallDamage)
	end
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
		elseif d.model.Parent == nil or d.weld.Parent == nil then
			DriveService.leave(c, "thrown")
			continue
		end
		local pos = d.chassis.Position
		local from = d.last
		local moved = pos - from
		d.last = pos
		-- possible? getting in moved the root, so the first moment does not count
		if t > d.since + 0.5 and not DriveRules.plausible(moved.Magnitude, dt) then
			d.strikes += if moved.Magnitude > CHECK.jump + DriveConfig.Feel.maxSpeed * dt then CHECK.strikes else 1
			if d.strikes >= CHECK.strikes then
				DriveService.leave(c, "thrown")
			end
			continue
		end
		d.strikes = math.max(d.strikes - 0.25, 0)
		local flat = Vector3.new(moved.X, 0, moved.Z)
		local measured = flat.Magnitude / math.max(dt, 1e-3)
		d.speed += (math.min(measured, DriveConfig.Feel.maxSpeed) - d.speed) * 0.6
		if flat.Magnitude > 0.05 then
			d.dir = flat.Unit
		end
		if d.chassis.CFrame.UpVector.Y < 0.25 then
			d.flippedAt = d.flippedAt or t
			if t - (d.flippedAt :: number) > ENTER.flipped then
				DriveService.leave(c, "thrown")
				continue
			end
		else
			d.flippedAt = nil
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

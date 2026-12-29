--!strict
-- Server side of traffic. Vehicles are client-side visuals that follow TrafficRules timelines
-- (same clock on every machine). The server only knows where they are (same math) and swaps a
-- vehicle for a physics copy when it is grabbed or hit; the client hides the visual while
-- CityState has the attribute Taken_<id> = true.
-- Attributes on the copy: VehicleId, TakenAt (server time) and, when somebody sat at the wheel, DriverAt (the car's
-- place then). They get out by themselves and run: PedestrianService decides that, CarController their door.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local City = Shared:WaitForChild("City")
local CityConfig = require(Shared:WaitForChild("Config"):WaitForChild("CityConfig"))
local TrafficRules = require(City:WaitForChild("TrafficRules"))
local VehicleKit = require(City:WaitForChild("VehicleKit"))
local DriveRules = require(City:WaitForChild("DriveRules"))

local TrafficService = {}

local timelines = TrafficRules.allTimelines()
local vehicles = TrafficRules.all(timelines) -- the parked ones too
local byId: { [string]: TrafficRules.Vehicle } = {}
for _, v in vehicles do
	byId[v.id] = v
end

type Physical = { model: Model, id: string, expires: number }
local physical: { [string]: Physical } = {}

local function cityState(): Instance
	return ReplicatedStorage:WaitForChild("CityState")
end

local function dynamicFolder(): Folder
	local f = Workspace:FindFirstChild("CityDynamic")
	if f == nil then
		f = Instance.new("Folder")
		f.Name = "CityDynamic"
		f.Parent = Workspace
	end
	return f :: Folder
end

function TrafficService.vehicles(): { TrafficRules.Vehicle }
	return vehicles
end

-- Where vehicle `id` is right now (lane position on the road surface and heading).
function TrafficService.positionOf(id: string, now: number?): (Vector3?, Vector3?)
	local v = byId[id]
	if v == nil then
		return nil, nil
	end
	local pos, dir = TrafficRules.vehicleAt(v, timelines, now or Workspace:GetServerTimeNow())
	return pos, dir
end

-- Cars that stand still within `radius`: the parked ones and the ones left lying around. fn(id, chassis, size).
function TrafficService.still(pos: Vector3, radius: number, fn: (string, CFrame, Vector3) -> ())
	for _, v in vehicles do
		local ph = physical[v.id]
		local at: CFrame? = nil
		if ph then
			local chassis = ph.model.PrimaryPart
			if chassis and not ph.model:GetAttribute("Carried") and chassis.AssemblyLinearVelocity.Magnitude < 2 and chassis.CFrame.UpVector.Y > 0.7 then
				at = chassis.CFrame
			end
		elseif v.spot and (v.spot.pos - pos).Magnitude < radius then
			at = CFrame.lookAt(v.spot.pos, v.spot.pos + v.spot.dir)
		end
		if at and (at.Position - pos).Magnitude < radius then
			fn(v.id, at, (VehicleKit.Specs[v.kind] or VehicleKit.Specs.car).size)
		end
	end
end

type Far = (kind: string, cf: CFrame, pos: Vector3) -> number

-- The chassis of a vehicle on its route.
local function frameOf(v: TrafficRules.Vehicle, now: number): CFrame
	local p, dir = TrafficRules.place(v, timelines, now)
	local at = p + Vector3.new(0, (VehicleKit.Specs[v.kind] or VehicleKit.Specs.car).pivotY, 0)
	return CFrame.lookAt(at, at + dir)
end

-- Vehicles on their routes that touch the box `half` around `cf`.
function TrafficService.touching(cf: CFrame, half: Vector3, margin: number): { string }
	local now = Workspace:GetServerTimeNow()
	local out = {}
	for _, v in vehicles do
		if physical[v.id] == nil and (TrafficRules.vehicleAt(v, timelines, now) - cf.Position).Magnitude < half.Z + 22 then
			local size = (VehicleKit.Specs[v.kind] or VehicleKit.Specs.car).size
			if DriveRules.overlap(cf, half, frameOf(v, now), size / 2, margin) then
				table.insert(out, v.id)
			end
		end
	end
	return out
end

-- Nearest vehicle still on its route within maxDist of pos. `far` measures in another way than to the middle: to a door
-- (DriveRules.reach), for example.
function TrafficService.nearestVehicle(pos: Vector3, maxDist: number, wanted: ((kind: string, model: Model?) -> boolean)?, far: Far?): (string?, Vector3?)
	local now = Workspace:GetServerTimeNow()
	local bestId, bestPos, best = nil, nil, maxDist
	for _, v in vehicles do
		if physical[v.id] == nil and (wanted == nil or wanted(v.kind)) then
			local p = TrafficRules.vehicleAt(v, timelines, now)
			local d = (p - pos).Magnitude
			if far and d < maxDist + 20 then
				d = far(v.kind, frameOf(v, now), pos)
			end
			if d < best then
				bestId, bestPos, best = v.id, p, d
			end
		end
	end
	return bestId, bestPos
end

local taken: (model: Model) -> () = function() end

-- Told about every car that leaves its lane (PedestrianService: somebody may be at the wheel).
function TrafficService.onTaken(fn: (model: Model) -> ())
	taken = fn
end

-- Replaces the route vehicle with a physics car at the same spot. Returns the physics model.
function TrafficService.take(id: string): Model?
	local v = byId[id]
	if v == nil or physical[id] then
		return nil
	end
	local count = 0
	for _ in physical do
		count += 1
	end
	if count >= CityConfig.Traffic.MaxPhysical then
		-- recycle the oldest one nobody is holding or driving
		local oldestId, oldest = nil, math.huge
		for pid, ph in physical do
			if ph.expires < oldest and not ph.model:GetAttribute("Carried") then
				oldestId, oldest = pid, ph.expires
			end
		end
		if oldestId then
			TrafficService.release(oldestId)
		end
	end
	local now = Workspace:GetServerTimeNow()
	local pos, dir = TrafficRules.place(v, timelines, now)
	local model = VehicleKit.build(v.kind, v.colorIndex)
	local spec = VehicleKit.Specs[v.kind] or VehicleKit.Specs.car
	local at = pos + Vector3.new(0, spec.pivotY + 0.05, 0)
	model:PivotTo(CFrame.lookAt(at, at + dir))
	model:SetAttribute("VehicleId", id)
	model:SetAttribute("TakenAt", now)
	model:SetAttribute("Lap", TrafficRules.lap(v, timelines, now)) -- the same passengers go on with it
	if TrafficRules.driven(v) then
		model:SetAttribute("DriverAt", model:GetPivot())
	end
	model.Parent = dynamicFolder()
	local chassis = model.PrimaryPart
	if chassis then
		pcall(function()
			chassis:SetNetworkOwner(nil)
		end)
		-- keep its momentum along the lane
		chassis.AssemblyLinearVelocity = if v.spot then Vector3.zero else dir * (TrafficRules.pace(v, timelines, now))
	end
	physical[id] = { model = model, id = id, expires = now + CityConfig.Traffic.PhysicsLifetime }
	cityState():SetAttribute(`Taken_{id}`, true)
	taken(model)
	return model
end

function TrafficService.release(id: string)
	local ph = physical[id]
	if ph then
		physical[id] = nil
		ph.model:Destroy()
	end
	cityState():SetAttribute(`Taken_{id}`, nil)
end

-- A fighter picks up the nearest car within `range` (a physics car lying around, or one still on its
-- route), or the nearest one `wanted` accepts, measured by `far`. It stays a physics car while carried or driven; keep()
-- restarts its lifetime when it is let go.
function TrafficService.grab(pos: Vector3, range: number, wanted: ((kind: string, model: Model?) -> boolean)?, far: Far?): Model?
	local now = Workspace:GetServerTimeNow()
	local best: Physical? = nil
	local bestDist = range
	for _, ph in physical do
		local chassis = ph.model.PrimaryPart
		local v = byId[ph.id]
		if chassis and not ph.model:GetAttribute("Carried") and (wanted == nil or (v ~= nil and wanted(v.kind, ph.model))) then
			local d = if far and v then far(v.kind, chassis.CFrame, pos) else (chassis.Position - pos).Magnitude
			if d < bestDist then
				best, bestDist = ph, d
			end
		end
	end
	local model: Model? = nil
	if best then
		model = best.model
	else
		local id = TrafficService.nearestVehicle(pos, range, wanted, far)
		model = if id then TrafficService.take(id) else nil
	end
	if model == nil then
		return nil
	end
	local id = model:GetAttribute("VehicleId")
	local ph = if type(id) == "string" then physical[id] else nil
	if ph then
		ph.expires = now + 120 -- a carried car does not vanish from the hands
	end
	return model
end

function TrafficService.keep(model: Model)
	local id = model:GetAttribute("VehicleId")
	local ph = if type(id) == "string" then physical[id] else nil
	if ph and ph.model == model then
		ph.expires = Workspace:GetServerTimeNow() + CityConfig.Traffic.PhysicsLifetime
	end
end

-- Physics cars within `range` that nobody holds.
function TrafficService.loose(pos: Vector3, range: number): { Model }
	local out = {}
	for _, ph in physical do
		local chassis = ph.model.PrimaryPart
		if chassis and not ph.model:GetAttribute("Carried") and (chassis.Position - pos).Magnitude <= range then
			table.insert(out, ph.model)
		end
	end
	return out
end

-- Strong impacts throw nearby cars: they become physics cars with an outward kick.
function TrafficService.knock(pos: Vector3, radius: number, power: number)
	if power < CityConfig.Traffic.KnockPower then
		return
	end
	local now = Workspace:GetServerTimeNow()
	for _, v in vehicles do
		if physical[v.id] == nil then
			local p = TrafficRules.vehicleAt(v, timelines, now)
			local away = p - pos
			if away.Magnitude <= radius then
				local model = TrafficService.take(v.id)
				local chassis = model and model.PrimaryPart
				if chassis then
					local flat = Vector3.new(away.X, 0, away.Z)
					local outward = if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(1, 0, 0)
					chassis:ApplyImpulse((outward * power * 1.2 + Vector3.new(0, power * 0.8, 0)) * chassis.AssemblyMass)
				end
			end
		end
	end
end

function TrafficService.reset()
	local ids = {}
	for id in physical do
		table.insert(ids, id)
	end
	for _, id in ids do
		TrafficService.release(id)
	end
	-- clear any stale flags too
	local state = cityState()
	for name in state:GetAttributes() do
		if string.sub(name, 1, 6) == "Taken_" then
			state:SetAttribute(name, nil)
		end
	end
end

-- Route sanity (used by tests): sample points along every timeline.
function TrafficService.samplePoints(step: number): { Vector3 }
	local out = {}
	for _, tl in timelines do
		local u = 0
		while u < tl.period do
			local p = TrafficRules.sample(tl, u)
			table.insert(out, p)
			u += step
		end
	end
	return out
end

function TrafficService.start()
	local MatchService = require(script.Parent:WaitForChild("MatchService")) :: any
	MatchService.onPhase(function(phase: string)
		if phase == "Cleanup" then
			TrafficService.reset()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local now = Workspace:GetServerTimeNow()
			local expired = {}
			for id, ph in physical do
				if ph.model:GetAttribute("Carried") then
					continue -- held or driven: CombatService / DriveService let it go first
				end
				if now >= ph.expires or ph.model.Parent == nil or (ph.model.PrimaryPart and ph.model.PrimaryPart.Position.Y < -50) then
					table.insert(expired, id)
				end
			end
			for _, id in expired do
				TrafficService.release(id)
			end
		end
	end)
end

return TrafficService

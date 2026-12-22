--!strict
-- Client traffic: every vehicle position comes from TrafficRules + GetServerTimeNow, so all
-- players see the same traffic without any network. Only vehicles near the camera get a pooled
-- model (cars and taxis from CarController, more detailed the closer they are); all are moved with one
-- BulkMoveTo per frame. Vehicles the server took over (grabbed or
-- hit: CityState Taken_<id>) are hidden while their physics copy exists.
-- Also colours the traffic lights (tag TrafficLight) from the shared light cycle.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local City = Shared:WaitForChild("City")
local CityConfig = require(Shared:WaitForChild("Config"):WaitForChild("CityConfig"))
local TrafficRules = require(City:WaitForChild("TrafficRules"))
local VehicleKit = require(City:WaitForChild("VehicleKit"))
local CarVisual = require(City:WaitForChild("CarVisual"))

local CarController = require(script.Parent:WaitForChild("CarController"))

local TrafficController = {}

type Slot = { model: Model, parts: { BasePart }, offsets: { CFrame }, pivotY: number, kind: string }
type Car = { v: CarVisual.Visual, pose: CarVisual.Pose, last: Vector3, look: Vector3 }

local LIGHT_COLORS = {
	Green = Color3.fromRGB(60, 220, 90),
	Yellow = Color3.fromRGB(255, 200, 40),
	Red = Color3.fromRGB(230, 50, 50),
}

local timelines = TrafficRules.allTimelines()
local vehicles = TrafficRules.vehicles(timelines)
local pool: { [string]: { Slot } } = {}
local active: { [string]: Slot } = {}
local cars: { [string]: Car } = {}
local taken: { [string]: boolean } = {}
local folder: Folder

local function makeSlot(kind: string, colorIndex: number): Slot
	local model = VehicleKit.build(kind, colorIndex, false)
	local pivot = model:GetPivot()
	local parts, offsets = {}, {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
			table.insert(offsets, pivot:ToObjectSpace(d.CFrame))
		end
	end
	local spec = VehicleKit.Specs[kind] or VehicleKit.Specs.car
	return { model = model, parts = parts, offsets = offsets, pivotY = spec.pivotY, kind = kind }
end

local function acquire(v: TrafficRules.Vehicle): Slot
	local list = pool[v.kind]
	local slot: Slot
	if list and #list > 0 then
		slot = table.remove(list) :: Slot
	else
		slot = makeSlot(v.kind, v.colorIndex)
	end
	-- recolour the body for this vehicle (pooled models are shared across ids)
	if v.kind == "van" then
		local color = VehicleKit.Colors[(v.colorIndex - 1) % #VehicleKit.Colors + 1]
		for _, p in slot.parts do
			if p.Name == "Chassis" or p.Name == "Cabin" then
				p.Color = color
			end
		end
	end
	slot.model.Parent = folder
	return slot
end

local function release(id: string)
	local car = cars[id]
	if car then
		cars[id] = nil
		CarController.giveBack(car.v)
	end
	local slot = active[id]
	if slot == nil then
		return
	end
	active[id] = nil
	slot.model.Parent = nil
	local list = pool[slot.kind]
	if list == nil then
		list = {}
		pool[slot.kind] = list
	end
	table.insert(list, slot)
end

local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}

local SPIN = math.pi * 2
local CAR_Y = VehicleKit.Specs.car.pivotY

-- One car or taxi on its route: the right model for the distance, wheels that roll and turn.
local function moveCar(v: TrafficRules.Vehicle, pos: Vector3, dir: Vector3, distance: number)
	local at = pos + Vector3.new(0, CAR_Y, 0)
	local car = cars[v.id]
	if car == nil then
		car = { v = CarController.borrow(v.kind, v.colorIndex, CarController.levelAt(distance), true), pose = { spin = 0, steer = 0 }, last = at, look = dir }
		cars[v.id] = car
	else
		local level = CarController.levelAt(distance, car.v.level)
		local better = CarController.swap(car.v, level, true)
		if better then
			local old = car.v
			car.v = CarController.borrow(v.kind, v.colorIndex, better, true)
			CarController.giveBack(old)
		end
	end
	if car.v.level == "detail" or car.v.level == "near" then
		local rolled = (at - car.last):Dot(dir)
		car.pose.spin = ((car.pose.spin or 0) + rolled / 1.3) % SPIN
		local turn = if rolled > 0.02 then math.atan(car.look:Cross(dir).Y / rolled * -10) else 0
		car.pose.steer = (car.pose.steer or 0) * 0.8 + math.clamp(turn, -0.6, 0.6) * 0.2
		CarVisual.setLights(car.v, CarController.isNight(), rolled < 0.02, false)
	end
	car.last, car.look = at, dir
	CarVisual.frames(car.v, CFrame.lookAt(at, at + dir), car.pose, moveParts, moveCFrames)
end

local function step()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local camPos = camera.CFrame.Position
	local now = Workspace:GetServerTimeNow()
	local range = CityConfig.Traffic.RenderDistance
	table.clear(moveParts)
	table.clear(moveCFrames)
	for _, v in vehicles do
		local pos, dir = TrafficRules.vehicleAt(v, timelines, now)
		local distance = (pos - camPos).Magnitude
		local near = distance < range
		if near and not taken[v.id] and VehicleKit.voxel(v.kind) then
			moveCar(v, pos, dir, CarController.distanceTo(pos))
		elseif near and not taken[v.id] then
			local slot = active[v.id]
			if slot == nil then
				slot = acquire(v)
				active[v.id] = slot
			end
			local at = pos + Vector3.new(0, slot.pivotY, 0)
			local root = CFrame.lookAt(at, at + dir)
			for k, p in slot.parts do
				table.insert(moveParts, p)
				table.insert(moveCFrames, root * slot.offsets[k])
			end
		elseif active[v.id] or cars[v.id] then
			release(v.id)
		end
	end
	CarVisual.move(moveParts, moveCFrames)
end

-- Where every car drawn on its route is (the car button looks for the closest one).
-- `wanted` (by kind): only those that can be driven, for example.
function TrafficController.nearestCar(pos: Vector3, wanted: ((kind: string) -> boolean)?): number
	local best = math.huge
	for _, car in cars do
		if wanted == nil or wanted(car.v.kind) then
			best = math.min(best, (car.last - pos).Magnitude)
		end
	end
	return best
end

-- Traffic lights -----------------------------------------------------------------------------

local lastNS, lastEW = "", ""

local function paint(model: Instance, ns: string, ew: string)
	local lampNS = model:FindFirstChild("LampNS") :: BasePart?
	local lampEW = model:FindFirstChild("LampEW") :: BasePart?
	if lampNS then
		lampNS.Color = LIGHT_COLORS[ns]
	end
	if lampEW then
		lampEW.Color = LIGHT_COLORS[ew]
	end
end

local function refreshLights(force: boolean)
	local now = Workspace:GetServerTimeNow()
	local ns, ew = TrafficRules.light("NS", now), TrafficRules.light("EW", now)
	if not force and ns == lastNS and ew == lastEW then
		return
	end
	lastNS, lastEW = ns, ew
	for _, model in CollectionService:GetTagged("TrafficLight") do
		paint(model, ns, ew)
	end
end

function TrafficController.start()
	folder = Instance.new("Folder")
	folder.Name = "ClientTraffic"
	folder.Parent = Workspace
	local state = ReplicatedStorage:WaitForChild("CityState")
	local function syncTaken(name: string)
		if string.sub(name, 1, 6) == "Taken_" then
			local id = string.sub(name, 7)
			taken[id] = state:GetAttribute(name) == true
		end
	end
	for name in state:GetAttributes() do
		syncTaken(name)
	end
	state.AttributeChanged:Connect(syncTaken)
	RunService.Heartbeat:Connect(step)
	CollectionService:GetInstanceAddedSignal("TrafficLight"):Connect(function(model)
		if lastNS ~= "" then
			paint(model, lastNS, lastEW)
		end
	end)
	task.spawn(function()
		refreshLights(true)
		while true do
			task.wait(CityConfig.Traffic.LightsRefresh)
			refreshLights(false)
		end
	end)
end

return TrafficController

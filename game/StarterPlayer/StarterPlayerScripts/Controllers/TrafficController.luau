--!strict
-- Client traffic: every vehicle position comes from TrafficRules + GetServerTimeNow, so all
-- players see the same traffic without any network. Only vehicles near the camera get a pooled
-- model (cars and taxis from CarController, more detailed the closer they are); all are moved with one
-- BulkMoveTo per frame. Vehicles the server took over (grabbed or
-- hit: CityState Taken_<id>) are hidden while their physics copy exists.
-- Close cars have someone at the wheel (PedKit); the parked ones are empty, stand still and are looked
-- after a few per frame.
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
local PedKit = require(City:WaitForChild("PedKit"))
local DrivePose = require(Shared:WaitForChild("Combat"):WaitForChild("DrivePose"))
local ResultSet = require(Shared:WaitForChild("Lobby"):WaitForChild("ResultSet"))
local VfxKit = require(Shared:WaitForChild("Vfx"):WaitForChild("VfxKit"))

local CarController = require(script.Parent:WaitForChild("CarController"))

local TrafficController = {}

type Slot = { model: Model, parts: { BasePart }, offsets: { CFrame }, pivotY: number, kind: string }
-- seat: the driver's limbs from the chassis, for the steering angle `hand`
type Driver = { fig: PedKit.Figure, seat: PedKit.Frames, hand: number }
type Car = { v: CarVisual.Visual, pose: CarVisual.Pose, last: Vector3, look: Vector3, driver: Driver?, driven: boolean }

local LIGHT_COLORS = {
	Green = Color3.fromRGB(60, 220, 90),
	Yellow = Color3.fromRGB(255, 200, 40),
	Red = Color3.fromRGB(230, 50, 50),
}

local timelines = TrafficRules.allTimelines()
local vehicles = TrafficRules.vehicles(timelines)
local parked = TrafficRules.parked()
local PARKED_RANGE = if VfxKit.mobile then CityConfig.Traffic.ParkedDistance.phone else CityConfig.Traffic.ParkedDistance.other
local PARKED_SHARE = 24 -- all of them are looked at once every this many frames
local drivers: { [string]: { Driver } } = {} -- free ones, by look and level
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

local function dismiss(car: Car)
	local driver = car.driver
	if driver then
		car.driver = nil
		driver.fig.model.Parent = nil
		local key = `{driver.fig.look.model}{driver.fig.level}`
		drivers[key] = drivers[key] or {}
		table.insert(drivers[key], driver)
	end
end

local function release(id: string)
	local car = cars[id]
	if car then
		cars[id] = nil
		dismiss(car)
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
local RESULT_AT = ResultSet.SITE.Position

local SPIN = math.pi * 2
local CAR_Y = VehicleKit.Specs.car.pivotY

-- Both hands on the wheel, which turns with the front wheels.
local function drive(id: string, car: Car, root: CFrame)
	local level = if car.v.level == "detail" then "near" else "far"
	if car.driver and car.driver.fig.level ~= level then
		dismiss(car)
	end
	local driver = car.driver
	if driver == nil then
		local look = PedKit.lookOf(id)
		local list = drivers[`{look.model}{level}`]
		local new: Driver = (if list then table.remove(list) else nil) or { fig = PedKit.build(look, level, true), seat = {}, hand = math.huge }
		PedKit.dress(new.fig, look.paint)
		new.fig.model.Parent = folder
		car.driver = new
		driver = new
	end
	local d = driver :: Driver
	local hand = math.clamp((car.pose.steer or 0) * 3, -DrivePose.MAX_HAND, DrivePose.MAX_HAND)
	if math.abs(hand - d.hand) > 0.03 then
		d.hand = hand
		PedKit.fromPose(DrivePose.SEAT, DrivePose.seated({ hand = hand, look = hand * 0.5 }), d.seat)
	end
	car.pose.hand = d.hand
	PedKit.move(d.fig, root, d.seat, moveParts, moveCFrames)
end

-- One car or taxi, on its route or parked: the right model for the distance, wheels that roll and turn.
local function moveCar(v: TrafficRules.Vehicle, pos: Vector3, dir: Vector3, distance: number)
	local at = pos + Vector3.new(0, CAR_Y, 0)
	local car = cars[v.id]
	if car == nil then
		local new: Car = {
			v = CarController.borrow(v.kind, v.colorIndex, CarController.levelAt(distance), true), pose = { spin = 0, steer = 0 },
			last = at, look = dir, driver = nil, driven = TrafficRules.driven(v),
		}
		cars[v.id] = new
		car = new
	else
		local level = CarController.levelAt(distance, car.v.level)
		local better = CarController.swap(car.v, level, true)
		if better then
			local old = car.v
			car.v = CarController.borrow(v.kind, v.colorIndex, better, true)
			CarController.giveBack(old)
		end
	end
	local root = CFrame.lookAt(at, at + dir)
	local close = car.v.level == "detail" or car.v.level == "near"
	if close and car.driven then
		drive(v.id, car, root)
	else
		dismiss(car)
	end
	if close and car.driven then
		local rolled = (at - car.last):Dot(dir)
		car.pose.spin = ((car.pose.spin or 0) + rolled / 1.3) % SPIN
		local turn = if rolled > 0.02 then math.atan(car.look:Cross(dir).Y / rolled * -10) else 0
		car.pose.steer = (car.pose.steer or 0) * 0.8 + math.clamp(turn, -0.6, 0.6) * 0.2
		CarVisual.setLights(car.v, CarController.isNight(), rolled < 0.02, false)
	end
	car.last, car.look = at, dir
	CarVisual.frames(car.v, root, car.pose, moveParts, moveCFrames)
end

-- The parked ones this frame has to look at.
local turn = 0
local function stepParked(camPos: Vector3)
	turn = turn % PARKED_SHARE + 1
	for i = turn, #parked, PARKED_SHARE do
		local v = parked[i]
		local spot = v.spot :: { pos: Vector3, dir: Vector3 }
		if (spot.pos - camPos).Magnitude < PARKED_RANGE and not taken[v.id] then
			moveCar(v, spot.pos, spot.dir, CarController.distanceTo(spot.pos))
		elseif cars[v.id] then
			release(v.id)
		end
	end
end

local function step()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local camPos = camera.CFrame.Position
	local now = Workspace:GetServerTimeNow()
	local range = CityConfig.Traffic.RenderDistance
	local free = Workspace:GetAttribute("ResultScene") == true -- the winners stand on an avenue
	table.clear(moveParts)
	table.clear(moveCFrames)
	for _, v in vehicles do
		local pos, dir = TrafficRules.vehicleAt(v, timelines, now)
		local distance = (pos - camPos).Magnitude
		local near = distance < range and (not free or (pos - RESULT_AT).Magnitude > ResultSet.CLEAR)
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
	stepParked(camPos)
	CarVisual.move(moveParts, moveCFrames)
end

-- How far the closest car drawn here is (for the car button), and whether someone drives it.
-- `wanted` (by kind): only those that can be driven, for example.
function TrafficController.nearestCar(pos: Vector3, wanted: ((kind: string) -> boolean)?): (number, boolean)
	local best, driven = math.huge, false
	for _, car in cars do
		if wanted == nil or wanted(car.v.kind) then
			local d = (car.last - pos).Magnitude
			if d < best then
				best, driven = d, car.driven
			end
		end
	end
	return best, driven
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
			if taken[id] then
				release(id) -- at once: a parked one would wait for its turn
			end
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

-- For edit-mode checks.
TrafficController.test = {
	begin = function(parent: Folder)
		folder = parent
	end,
	step = step,
	cars = cars,
	drivers = drivers,
}

return TrafficController

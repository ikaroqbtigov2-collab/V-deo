--!strict
-- Client traffic: every vehicle position comes from TrafficRules + GetServerTimeNow, so all
-- players see the same traffic without any network. Only vehicles near the camera get a pooled
-- model; all are moved with one BulkMoveTo per frame. Vehicles the server took over (grabbed or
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

local TrafficController = {}

type Slot = { model: Model, parts: { BasePart }, offsets: { CFrame }, pivotY: number, kind: string }

local LIGHT_COLORS = {
	Green = Color3.fromRGB(60, 220, 90),
	Yellow = Color3.fromRGB(255, 200, 40),
	Red = Color3.fromRGB(230, 50, 50),
}

local timelines = TrafficRules.allTimelines()
local vehicles = TrafficRules.vehicles(timelines)
local pool: { [string]: { Slot } } = {}
local active: { [string]: Slot } = {}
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
	if v.kind == "car" or v.kind == "van" then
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
		local near = (pos - camPos).Magnitude < range
		if near and not taken[v.id] then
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
		elseif active[v.id] then
			release(v.id)
		end
	end
	if #moveParts > 0 then
		local ok = pcall(function()
			Workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end)
		if not ok then
			for k, p in moveParts do
				p.CFrame = moveCFrames[k]
			end
		end
	end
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

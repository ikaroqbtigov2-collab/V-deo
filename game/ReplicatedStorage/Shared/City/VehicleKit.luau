--!strict
-- What the street vehicles collide with. The server only has a shell: invisible blocks, welded, facing -Z with the
-- pivot at the chassis centre; the wheels touch the road Specs[kind].pivotY under it. Each client draws the vehicle
-- around it (car and taxi: CarVisual; van, truck and bus: HeavyController), so none of the detail is replicated.

local CarVisual = require(script.Parent.CarVisual)

local VehicleKit = {}

export type Wheels = { x: number, front: number, rear: number, size: number, width: number }
export type Spec = { size: Vector3, cabin: Vector3, cabinZ: number, pivotY: number, wheels: Wheels }

local CAR: Spec = {
	size = Vector3.new(7.1, 2.1, 16.6), cabin = Vector3.new(5.7, 2.32, 6.4), cabinZ = 1, pivotY = 2.35,
	wheels = { x = 2.98, front = -5.2, rear = 4.9, size = 2.6, width = 0.9 },
}
VehicleKit.Specs = {
	car = CAR,
	taxi = CAR,
	van = {
		size = Vector3.new(7.6, 3.4, 16), cabin = Vector3.new(7.2, 3.4, 11.4), cabinZ = 2.2, pivotY = 2.9,
		wheels = { x = 3.05, front = -5.1, rear = 4.9, size = 2.8, width = 0.95 },
	},
	truck = {
		size = Vector3.new(7.7, 3.2, 21.8), cabin = Vector3.new(7.9, 5.7, 20.4), cabinZ = 0.6, pivotY = 3.2,
		wheels = { x = 3.1, front = -7.9, rear = 6.4, size = 3.1, width = 0.95 },
	},
	bus = {
		size = Vector3.new(8.4, 3.6, 32), cabin = Vector3.new(8.2, 5.2, 31.4), cabinZ = 0, pivotY = 3,
		wheels = { x = 3.55, front = -9.4, rear = 8.6, size = 3.5, width = 1.05 },
	},
} :: { [string]: Spec }

VehicleKit.Colors = CarVisual.Colors

local BUS = Color3.fromRGB(134, 64, 46)

-- Cars and taxis: these have doors and a seat for a player.
function VehicleKit.voxel(kind: any): boolean
	return kind == "car" or kind == "taxi"
end

function VehicleKit.paint(kind: string, colorIndex: number): Color3
	return if kind == "bus" then BUS else CarVisual.paint(kind, colorIndex)
end

local function part(model: Model, name: string, size: Vector3, offset: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = offset
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = 1
	p.CastShadow = false
	p.CanTouch = false
	p.Parent = model
	return p
end

-- A vehicle's shell at the origin, facing -Z, free to move.
function VehicleKit.build(kind: string, colorIndex: number): Model
	local spec = VehicleKit.Specs[kind] or VehicleKit.Specs.car
	local model = Instance.new("Model")
	model.Name = "Vehicle_" .. kind
	local chassis = part(model, "Chassis", spec.size, CFrame.identity)
	model.PrimaryPart = chassis
	part(model, "Cabin", spec.cabin, CFrame.new(0, (spec.size.Y + spec.cabin.Y) / 2, spec.cabinZ))
	local w = spec.wheels
	for _, x in { -w.x, w.x } do
		for _, z in { w.front, w.rear } do
			part(model, "Wheel", Vector3.new(w.width, w.size, w.size), CFrame.new(x, w.size / 2 - spec.pivotY, z)).Shape = Enum.PartType.Cylinder
		end
	end
	for _, p in model:GetChildren() do
		if p ~= chassis then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = chassis
			weld.Part1 = p :: BasePart
			weld.Parent = p
		end
	end
	model:SetAttribute("Kind", kind) -- what the clients draw around the shell
	model:SetAttribute("Paint", colorIndex)
	return model
end

return VehicleKit

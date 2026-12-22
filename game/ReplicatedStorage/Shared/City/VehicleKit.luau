--!strict
-- Street vehicles. Every one faces -Z (its LookVector) with its pivot at the chassis centre; wheels touch
-- the road Specs[kind].pivotY under it.
--   car, taxi  only a collision shell here (six invisible blocks); each client draws the voxel car around it
--              (CarVisual), so a street full of them costs no replication
--   van, bus   blocks, used by the client (anchored visuals) and by the server (unanchored physics copies)

local CarVisual = require(script.Parent.CarVisual)

local VehicleKit = {}

export type Spec = { size: Vector3, cabin: Vector3, cabinZ: number, pivotY: number }

local CAR: Spec = { size = Vector3.new(7.1, 2.1, 16.6), cabin = Vector3.new(5.7, 2.32, 6.4), cabinZ = 1, pivotY = 2.35 }
VehicleKit.Specs = {
	car = CAR,
	taxi = CAR,
	van = { size = Vector3.new(7.6, 3.4, 16), cabin = Vector3.new(7.2, 3.6, 11), cabinZ = 2, pivotY = 3.05 },
	bus = { size = Vector3.new(8.6, 4, 32), cabin = Vector3.new(8.2, 4.4, 31), cabinZ = 0, pivotY = 3.75 },
} :: { [string]: Spec }

VehicleKit.Colors = CarVisual.Colors

local BUS = Color3.fromRGB(150, 62, 42)
local GLASS = Color3.fromRGB(44, 54, 62)
local TYRE = Color3.fromRGB(35, 35, 40)
local WHITE = Color3.fromRGB(206, 204, 198)

local function part(model: Model, name: string, size: Vector3, offset: CFrame, color: Color3, top: Enum.SurfaceType?, physics: boolean): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = offset
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = top or Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = not physics
	p.CanCollide = physics
	p.CanTouch = false
	p.CanQuery = physics
	p.CastShadow = size.Magnitude > 6
	p.Parent = model
	return p
end

-- Drawn by the client from CarVisual, and with an inside: these can be driven.
function VehicleKit.voxel(kind: any): boolean
	return kind == "car" or kind == "taxi"
end

-- What a car collides with: the body, the cabin and four wheels it stands on.
local function shell(model: Model, spec: Spec): BasePart
	local chassis = part(model, "Chassis", spec.size, CFrame.identity, CarVisual.TAXI, nil, true)
	part(model, "Cabin", spec.cabin, CFrame.new(0, (spec.size.Y + spec.cabin.Y) / 2, spec.cabinZ), CarVisual.TAXI, nil, true)
	for _, x in { -2.98, 2.98 } do
		for _, z in { -5.2, 4.9 } do
			local wheel = part(model, "Wheel", Vector3.new(0.9, 2.6, 2.6), CFrame.new(x, 1.3 - spec.pivotY, z), TYRE, nil, true) :: Part
			wheel.Shape = Enum.PartType.Cylinder
		end
	end
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			p.Transparency = 1
			p.CastShadow = false
		end
	end
	return chassis
end

local function weldAll(model: Model, chassis: BasePart)
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p ~= chassis then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = chassis
			weld.Part1 = p
			weld.Parent = p
		end
	end
end

-- Builds a vehicle at the origin facing -Z. `physics` = unanchored, welded, collidable copy.
function VehicleKit.build(kind: string, colorIndex: number, physics: boolean): Model
	if VehicleKit.voxel(kind) then
		if not physics then
			return CarVisual.new(kind, colorIndex, "mid").model
		end
		local car = Instance.new("Model")
		car.Name = "Vehicle_" .. kind
		car.PrimaryPart = shell(car, VehicleKit.Specs[kind])
		weldAll(car, car.PrimaryPart :: BasePart)
		car:SetAttribute("Kind", kind) -- what CarController draws around the shell
		car:SetAttribute("Paint", colorIndex)
		return car
	end
	local spec = VehicleKit.Specs[kind] or VehicleKit.Specs.car
	local model = Instance.new("Model")
	model.Name = "Vehicle_" .. kind
	local body = if kind == "bus" then BUS else VehicleKit.Colors[(colorIndex - 1) % #VehicleKit.Colors + 1]
	local s = spec.size
	local chassis = part(model, "Chassis", s, CFrame.new(0, 0, 0), body, nil, physics)
	model.PrimaryPart = chassis
	local cabin = spec.cabin
	local cy = s.Y / 2 + cabin.Y / 2
	part(model, "Cabin", cabin, CFrame.new(0, cy, spec.cabinZ), body, nil, physics)
	-- glass: windshield, rear window, side bands
	part(model, "Windshield", Vector3.new(cabin.X - 0.6, cabin.Y * 0.6, 0.3), CFrame.new(0, cy + 0.2, spec.cabinZ - cabin.Z / 2 - 0.1), GLASS, nil, physics)
	part(model, "RearWindow", Vector3.new(cabin.X - 0.6, cabin.Y * 0.6, 0.3), CFrame.new(0, cy + 0.2, spec.cabinZ + cabin.Z / 2 + 0.1), GLASS, nil, physics)
	for _, sx in { -1, 1 } do
		part(model, "SideWindow", Vector3.new(0.3, cabin.Y * 0.55, cabin.Z - 1.6), CFrame.new(sx * (cabin.X / 2 + 0.1), cy + 0.2, spec.cabinZ), GLASS, nil, physics)
	end
	-- wheels
	local wheelZ = if kind == "bus" then s.Z / 2 - 5 else s.Z / 2 - 3
	local wheelD = if kind == "bus" then 3.6 else 2.8
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local wheel = part(model, "Wheel", Vector3.new(1.4, wheelD, wheelD), CFrame.new(sx * (s.X / 2 - 0.4), -s.Y / 2 + 0.05, sz * wheelZ), TYRE, nil, physics) :: Part
			wheel.Shape = Enum.PartType.Cylinder
		end
	end
	-- lights and bumpers
	for _, sx in { -1, 1 } do
		local head = part(model, "Headlight", Vector3.new(1.4, 0.8, 0.3), CFrame.new(sx * (s.X / 2 - 1.2), 0.3, -s.Z / 2 - 0.1), Color3.fromRGB(255, 245, 200), nil, physics)
		head.Material = Enum.Material.Neon
		local tail = part(model, "Taillight", Vector3.new(1.4, 0.8, 0.3), CFrame.new(sx * (s.X / 2 - 1.2), 0.3, s.Z / 2 + 0.1), Color3.fromRGB(230, 40, 40), nil, physics)
		tail.Material = Enum.Material.Neon
	end
	part(model, "Bumper", Vector3.new(s.X + 0.2, 0.7, 0.6), CFrame.new(0, -s.Y / 2 + 0.5, -s.Z / 2 - 0.2), WHITE, nil, physics)
	if kind == "bus" then
		part(model, "Stripe", Vector3.new(s.X + 0.1, 0.8, s.Z - 2), CFrame.new(0, s.Y / 2 - 0.3, 0), WHITE, nil, physics)
		part(model, "RouteSign", Vector3.new(cabin.X - 2, 1, 0.3), CFrame.new(0, cy + cabin.Y / 2 - 0.7, -cabin.Z / 2 - 0.15), Color3.fromRGB(20, 20, 25), nil, physics)
	elseif kind == "van" then
		part(model, "Logo", Vector3.new(0.3, 1.6, 5), CFrame.new(s.X / 2 + 0.25, cy, spec.cabinZ + 2), Color3.fromRGB(206, 204, 198), nil, physics)
		part(model, "Logo", Vector3.new(0.3, 1.6, 5), CFrame.new(-s.X / 2 - 0.25, cy, spec.cabinZ + 2), Color3.fromRGB(206, 204, 198), nil, physics)
	end
	if physics then
		weldAll(model, chassis)
	end
	return model
end

return VehicleKit

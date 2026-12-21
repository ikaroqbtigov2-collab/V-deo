--!strict
-- Stud-style vehicles built from parts (no meshes). Used by the client (anchored visuals that
-- follow the traffic timeline) and by the server (unanchored physics copies).
-- Every vehicle faces -Z (its LookVector) with its pivot at the chassis centre; wheels touch y = 0
-- of the pivot's ground (pivot height = VehicleKit.Specs[kind].pivotY above the road).

local VehicleKit = {}

export type Spec = { size: Vector3, cabin: Vector3, cabinZ: number, pivotY: number }

VehicleKit.Specs = {
	car = { size = Vector3.new(7, 2.6, 14), cabin = Vector3.new(6.4, 2.6, 7), cabinZ = 1, pivotY = 2.65 },
	taxi = { size = Vector3.new(7, 2.6, 14.5), cabin = Vector3.new(6.4, 2.6, 7), cabinZ = 1, pivotY = 2.65 },
	van = { size = Vector3.new(7.6, 3.4, 16), cabin = Vector3.new(7.2, 3.6, 11), cabinZ = 2, pivotY = 3.05 },
	bus = { size = Vector3.new(8.6, 4, 32), cabin = Vector3.new(8.2, 4.4, 31), cabinZ = 0, pivotY = 3.75 },
} :: { [string]: Spec }

VehicleKit.Colors = {
	Color3.fromRGB(28, 30, 34), -- black
	Color3.fromRGB(206, 206, 202), -- white
	Color3.fromRGB(150, 152, 156), -- silver
	Color3.fromRGB(38, 52, 78), -- dark blue
	Color3.fromRGB(96, 30, 34), -- maroon
	Color3.fromRGB(44, 64, 52), -- dark green
	Color3.fromRGB(92, 94, 98), -- graphite
	Color3.fromRGB(122, 106, 84), -- beige
}

local TAXI = Color3.fromRGB(196, 160, 52)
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

-- Builds a vehicle at the origin facing -Z. `physics` = unanchored, welded, collidable copy.
function VehicleKit.build(kind: string, colorIndex: number, physics: boolean): Model
	local spec = VehicleKit.Specs[kind] or VehicleKit.Specs.car
	local model = Instance.new("Model")
	model.Name = "Vehicle_" .. kind
	local body = if kind == "taxi" then TAXI elseif kind == "bus" then BUS else VehicleKit.Colors[(colorIndex - 1) % #VehicleKit.Colors + 1]
	local s = spec.size
	local chassis = part(model, "Chassis", s, CFrame.new(0, 0, 0), body, Enum.SurfaceType.Studs, physics)
	model.PrimaryPart = chassis
	local cabin = spec.cabin
	local cy = s.Y / 2 + cabin.Y / 2
	part(model, "Cabin", cabin, CFrame.new(0, cy, spec.cabinZ), body, Enum.SurfaceType.Studs, physics)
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
	if kind == "taxi" then
		part(model, "TaxiSign", Vector3.new(2.6, 0.9, 1.2), CFrame.new(0, cy + cabin.Y / 2 + 0.45, spec.cabinZ), WHITE, nil, physics)
	elseif kind == "bus" then
		part(model, "Stripe", Vector3.new(s.X + 0.1, 0.8, s.Z - 2), CFrame.new(0, s.Y / 2 - 0.3, 0), WHITE, nil, physics)
		part(model, "RouteSign", Vector3.new(cabin.X - 2, 1, 0.3), CFrame.new(0, cy + cabin.Y / 2 - 0.7, -cabin.Z / 2 - 0.15), Color3.fromRGB(20, 20, 25), nil, physics)
	elseif kind == "van" then
		part(model, "Logo", Vector3.new(0.3, 1.6, 5), CFrame.new(s.X / 2 + 0.25, cy, spec.cabinZ + 2), Color3.fromRGB(206, 204, 198), nil, physics)
		part(model, "Logo", Vector3.new(0.3, 1.6, 5), CFrame.new(-s.X / 2 - 0.25, cy, spec.cabinZ + 2), Color3.fromRGB(206, 204, 198), nil, physics)
	end
	if physics then
		for _, p in model:GetChildren() do
			if p:IsA("BasePart") and p ~= chassis then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = chassis
				weld.Part1 = p
				weld.Parent = p
			end
		end
	end
	return model
end

return VehicleKit

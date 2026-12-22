--!strict
-- Placeholder rig for the shop's 3D preview (a ViewportFrame): a blocky figure in a palette's
-- colours. Slice 3's CharacterBuilder and the skin rigs of Slice 4 replace it; until then every
-- hero, variant and skin shows as this figure with its own colours. Plastic / SmoothPlastic only.

local RigPreview = {}

export type Palette = { primary: Color3, secondary: Color3, accent: Color3, effect: Color3? }

local FACE = Color3.fromRGB(196, 172, 146)
local DARK = Color3.fromRGB(34, 36, 42)

local function part(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, smooth: boolean?)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = if smooth then Enum.Material.SmoothPlastic else Enum.Material.Plastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
end

-- Builds the figure standing on y = 0, facing -z (towards a camera placed at -z).
function RigPreview.build(palette: Palette): Model
	local m = Instance.new("Model")
	m.Name = "PreviewRig"
	local p, s, a = palette.primary, palette.secondary, palette.accent
	-- legs and boots
	part(m, "LegL", Vector3.new(0.95, 2, 1), CFrame.new(-0.5, 1.2, 0), s)
	part(m, "LegR", Vector3.new(0.95, 2, 1), CFrame.new(0.5, 1.2, 0), s)
	part(m, "BootL", Vector3.new(1, 0.45, 1.15), CFrame.new(-0.5, 0.225, -0.05), DARK, true)
	part(m, "BootR", Vector3.new(1, 0.45, 1.15), CFrame.new(0.5, 0.225, -0.05), DARK, true)
	-- torso, belt, chest mark
	part(m, "Torso", Vector3.new(2, 2, 1), CFrame.new(0, 3.2, 0), p)
	part(m, "Belt", Vector3.new(2.05, 0.3, 1.05), CFrame.new(0, 2.35, 0), a, true)
	part(m, "Mark", Vector3.new(0.6, 0.6, 0.1), CFrame.new(0, 3.5, -0.52), a, true)
	-- arms, gloves
	part(m, "ArmL", Vector3.new(0.9, 2, 0.9), CFrame.new(-1.48, 3.2, 0), p)
	part(m, "ArmR", Vector3.new(0.9, 2, 0.9), CFrame.new(1.48, 3.2, 0), p)
	part(m, "GloveL", Vector3.new(0.95, 0.5, 0.95), CFrame.new(-1.48, 2.3, 0), s, true)
	part(m, "GloveR", Vector3.new(0.95, 0.5, 0.95), CFrame.new(1.48, 2.3, 0), s, true)
	-- head with a mask band in the accent colour
	part(m, "Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 4.85, 0), FACE)
	part(m, "Mask", Vector3.new(1.26, 0.34, 1.26), CFrame.new(0, 4.95, 0), a, true)
	part(m, "Hair", Vector3.new(1.26, 0.3, 1.26), CFrame.new(0, 5.4, 0), s, true)
	m.PrimaryPart = m:FindFirstChild("Torso") :: BasePart
	m.WorldPivot = CFrame.new(0, 0, 0)
	return m
end

-- Puts a rig in a ViewportFrame with its own camera; returns the rig. Replaces the previous one.
function RigPreview.show(view: ViewportFrame, palette: Palette, yaw: number): Model
	local old = view:FindFirstChild("PreviewRig")
	if old then
		old:Destroy()
	end
	local camera = view:FindFirstChild("PreviewCamera") :: Camera?
	if camera == nil then
		local cam = Instance.new("Camera")
		cam.Name = "PreviewCamera"
		cam.FieldOfView = 30
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 3.4, -14), Vector3.new(0, 2.9, 0))
		cam.Parent = view
		camera = cam
	end
	view.CurrentCamera = camera
	local rig = RigPreview.build(palette)
	rig:PivotTo(CFrame.Angles(0, yaw, 0))
	rig.Parent = view
	return rig
end

return RigPreview

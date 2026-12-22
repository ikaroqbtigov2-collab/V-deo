--!strict
-- Placeholder rig for the shop's 3D preview (a ViewportFrame): a blocky figure in a palette's
-- colours. Slice 3's CharacterBuilder and the skin rigs of Slice 4 replace it; until then every
-- hero, variant and skin shows as this figure with its own colours. Plastic / SmoothPlastic only.
-- The figure stands still, three-quarter on, and the camera is fitted to its bounding box so the
-- whole body shows. Parts are placed with their final CFrame: Model:PivotTo is not used, because
-- Rustudio pivots a model about its PrimaryPart (the torso), which dropped the legs out of frame.

local RigPreview = {}

export type Palette = { primary: Color3, secondary: Color3, accent: Color3, effect: Color3? }

local FACE = Color3.fromRGB(196, 172, 146)
local DARK = Color3.fromRGB(34, 36, 42)

local YAW = math.rad(-24) -- three-quarter view, fixed
local FOV = 30
local MARGIN = 1.18 -- breathing room around the figure

local function part(model: Model, base: CFrame, name: string, size: Vector3, cf: CFrame, color: Color3, smooth: boolean?)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = base * cf
	p.Color = color
	p.Material = if smooth then Enum.Material.SmoothPlastic else Enum.Material.Plastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
end

-- Builds the figure standing on y = 0 at `base` (default: origin, facing -z).
function RigPreview.build(palette: Palette, base: CFrame?): Model
	local b = base or CFrame.identity
	local m = Instance.new("Model")
	m.Name = "PreviewRig"
	local p, s, a = palette.primary, palette.secondary, palette.accent
	-- legs and boots
	part(m, b, "LegL", Vector3.new(0.95, 2, 1), CFrame.new(-0.5, 1.2, 0), s)
	part(m, b, "LegR", Vector3.new(0.95, 2, 1), CFrame.new(0.5, 1.2, 0), s)
	part(m, b, "BootL", Vector3.new(1, 0.45, 1.15), CFrame.new(-0.5, 0.225, -0.05), DARK, true)
	part(m, b, "BootR", Vector3.new(1, 0.45, 1.15), CFrame.new(0.5, 0.225, -0.05), DARK, true)
	-- torso, belt, chest mark
	part(m, b, "Torso", Vector3.new(2, 2, 1), CFrame.new(0, 3.2, 0), p)
	part(m, b, "Belt", Vector3.new(2.05, 0.3, 1.05), CFrame.new(0, 2.35, 0), a, true)
	part(m, b, "Mark", Vector3.new(0.6, 0.6, 0.1), CFrame.new(0, 3.5, -0.52), a, true)
	-- arms, gloves
	part(m, b, "ArmL", Vector3.new(0.9, 2, 0.9), CFrame.new(-1.48, 3.2, 0), p)
	part(m, b, "ArmR", Vector3.new(0.9, 2, 0.9), CFrame.new(1.48, 3.2, 0), p)
	part(m, b, "GloveL", Vector3.new(0.95, 0.5, 0.95), CFrame.new(-1.48, 2.3, 0), s, true)
	part(m, b, "GloveR", Vector3.new(0.95, 0.5, 0.95), CFrame.new(1.48, 2.3, 0), s, true)
	-- head with a mask band in the accent colour
	part(m, b, "Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 4.85, 0), FACE)
	part(m, b, "Mask", Vector3.new(1.26, 0.34, 1.26), CFrame.new(0, 4.95, 0), a, true)
	part(m, b, "Hair", Vector3.new(1.26, 0.3, 1.26), CFrame.new(0, 5.4, 0), s, true)
	m.PrimaryPart = m:FindFirstChild("Torso") :: BasePart
	m.WorldPivot = b
	return m
end

-- Camera CFrame that frames a box of `size` centred at `center`, seen from -z, for a view of
-- `aspect` (width / height) and vertical field of view `fov` (degrees).
function RigPreview.fit(center: Vector3, size: Vector3, aspect: number, fov: number): CFrame
	local halfV = math.tan(math.rad(fov) / 2)
	local halfH = halfV * aspect
	local radius = size.Magnitude / 2 -- covers any yaw of the figure
	local needV = (size.Y / 2) * MARGIN / halfV
	local needH = (math.max(size.X, size.Z) / 2) * MARGIN / halfH
	local dist = math.max(needV, needH, radius * 1.05) + size.Z / 2
	return CFrame.lookAt(center + Vector3.new(0, 0, -dist), center)
end

-- Puts a still rig in a ViewportFrame with a fitted camera; replaces the previous one.
function RigPreview.show(view: ViewportFrame, palette: Palette): Model
	local old = view:FindFirstChild("PreviewRig")
	if old then
		old:Destroy()
	end
	local camera = view:FindFirstChild("PreviewCamera") :: Camera?
	if camera == nil then
		local cam = Instance.new("Camera")
		cam.Name = "PreviewCamera"
		cam.FieldOfView = FOV
		cam.Parent = view
		camera = cam
	end
	local rig = RigPreview.build(palette, CFrame.Angles(0, YAW, 0))
	local cf, size = rig:GetBoundingBox()
	local abs = view.AbsoluteSize
	local aspect = if abs.Y > 0 then abs.X / abs.Y else 372 / 236
	local cam = camera :: Camera
	cam.FieldOfView = FOV
	cam.CFrame = RigPreview.fit(cf.Position, size, aspect, FOV)
	view.CurrentCamera = cam
	rig.Parent = view
	return rig
end

RigPreview.YAW = YAW
RigPreview.FOV = FOV

return RigPreview

--!strict
-- The shop's 3D figure (a ViewportFrame): the same R6 body and costume as in the game
-- (CharacterBuilder.rig + dress, with the skin's extra pieces), anchored and standing still,
-- three-quarter on; the camera is fitted to its bounding box so the whole body shows. Parts are
-- built at their final CFrame: Model:PivotTo is not used (Rustudio pivots about the PrimaryPart).

local CharacterBuilder = require(script.Parent.Parent:WaitForChild("Character"):WaitForChild("CharacterBuilder"))
local ClipPlayer = require(script.Parent.Parent:WaitForChild("Combat"):WaitForChild("ClipPlayer"))

local RigPreview = {}

export type Palette = { primary: Color3, secondary: Color3, accent: Color3, effect: Color3? }

local YAW = math.rad(-24) -- three-quarter view, fixed
local FOV = 30
local MARGIN = 1.18 -- breathing room around the figure

-- Builds the figure standing on y = 0 at `base` (default: origin, facing -z).
function RigPreview.build(palette: Palette, base: CFrame?, look: { string }?, flies: boolean?, rigName: string?): Model
	local m = CharacterBuilder.rig("PreviewRig", base)
	local template = CharacterBuilder.template(rigName)
	local humanoid = m:FindFirstChildOfClass("Humanoid")
	if template then
		CharacterBuilder.wear(m, template)
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- clothes need a Humanoid
		end
	else
		CharacterBuilder.dress(m, palette, flies, look)
		if humanoid then
			humanoid:Destroy() -- no name plate, no physics in a viewport
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	m.WorldPivot = base or CFrame.identity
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
function RigPreview.show(view: ViewportFrame, palette: Palette, look: { string }?, flies: boolean?, rigName: string?): Model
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
	local rig = RigPreview.build(palette, CFrame.Angles(0, YAW, 0), look, flies, rigName)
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

-- A figure that can take any pose (emotes). Nothing moves by itself: call posed.set for each frame.
export type Posed = { rig: Model, set: (pose: ClipPlayer.Pose) -> () }

local ROOM = Vector3.new(6.4, 6.2, 5) -- the box a dance stays in, seen from the front
local BUST = Vector3.new(4.7, 3.1, 3)

function RigPreview.poser(rig: Model, base: CFrame): Posed
	local rootAt = base * CFrame.new(0, 3, 0)
	local motors: { { part: string, motor: Motor6D, rest: CFrame } } = {}
	for _, part in ClipPlayer.PARTS do
		local motor = rig:FindFirstChild(ClipPlayer.MOTORS[part], true)
		if motor and motor:IsA("Motor6D") then
			table.insert(motors, { part = part, motor = motor, rest = motor.C0.Rotation })
		end
	end
	local pieces: { { piece: BasePart, weld: Weld } } = {}
	for _, d in rig:GetChildren() do
		if d:IsA("BasePart") and d:GetAttribute("Costume") then
			local weld = d:FindFirstChildWhichIsA("Weld")
			if weld and weld.Part0 and weld.Part1 then
				table.insert(pieces, { piece = d, weld = weld })
			end
		end
	end
	local rootPart = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	if rootPart then
		rootPart.CFrame = rootAt
	end
	return {
		rig = rig,
		set = function(pose: ClipPlayer.Pose)
			for _, m in motors do -- the torso first (ClipPlayer.PARTS), then what hangs from it
				local from, to = m.motor.Part0, m.motor.Part1
				if from and to then
					to.CFrame = from.CFrame * ClipPlayer.c0(pose, m.part, m.rest) * m.motor.C1:Inverse()
				end
			end
			for _, p in pieces do
				local w = p.weld
				if w.Part0 == p.piece then
					p.piece.CFrame = (w.Part1 :: BasePart).CFrame * w.C1 * w.C0:Inverse()
				else
					p.piece.CFrame = (w.Part0 :: BasePart).CFrame * w.C0 * w.C1:Inverse()
				end
			end
		end,
	}
end

-- `close` frames the chest and the head (small pictures), otherwise the whole figure with room to dance.
function RigPreview.showPosed(view: ViewportFrame, palette: Palette, rigName: string?, close: boolean?): Posed
	local base = CFrame.Angles(0, YAW, 0)
	local rig = RigPreview.show(view, palette, nil, false, rigName)
	local cam = view:FindFirstChild("PreviewCamera") :: Camera
	local abs = view.AbsoluteSize
	local aspect = if abs.Y > 0 then abs.X / abs.Y else view.Size.X.Offset / math.max(view.Size.Y.Offset, 1)
	cam.CFrame = RigPreview.fit(Vector3.new(0, if close then 4 else 2.75, 0), if close then BUST else ROOM, aspect, FOV)
	return RigPreview.poser(rig, base)
end

RigPreview.YAW = YAW
RigPreview.FOV = FOV

return RigPreview

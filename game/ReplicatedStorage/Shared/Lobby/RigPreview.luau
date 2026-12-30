--!strict
-- The shop's 3D figure (a ViewportFrame): the same R6 body and costume as in the game
-- (CharacterBuilder.rig + dress, with the skin's extra pieces), standing on a round stand, three-quarter on, seen
-- from a little above. RigPreview.live gives a figure that breathes where it stands and can be turned; the camera
-- is fitted so the whole body shows from every side. Parts are placed at their final CFrame: Model:PivotTo is not
-- used (Rustudio pivots about the PrimaryPart).

local CharacterBuilder = require(script.Parent.Parent:WaitForChild("Character"):WaitForChild("CharacterBuilder"))
local Theme = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("Theme"))
local ClipPlayer = require(script.Parent.Parent:WaitForChild("Combat"):WaitForChild("ClipPlayer"))
local Poses = require(script.Parent.Parent:WaitForChild("Combat"):WaitForChild("Poses"))

local RigPreview = {}

export type Palette = { primary: Color3, secondary: Color3, accent: Color3, effect: Color3? }

local YAW = math.rad(-24) -- three-quarter view, fixed
local FOV = 30
local MARGIN = 1.18 -- breathing room around the figure
local PITCH = math.rad(11) -- the camera looks down on the stand
local STAND = 2.7 -- its radius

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

-- Camera CFrame that shows a whole cylinder (radius `r`, from y = 0 to `height`) and the stand under it, whichever way
-- the figure turns; `pitch` = looking down.
function RigPreview.around(r: number, height: number, aspect: number, fov: number, pitch: number): CFrame
	local tanV = math.tan(math.rad(fov) / 2) / 1.07 -- a little air
	local tanH = tanV * aspect
	local turn = CFrame.fromMatrix(Vector3.zero, -Vector3.xAxis, Vector3.new(0, math.cos(pitch), math.sin(pitch)), Vector3.new(0, math.sin(pitch), -math.cos(pitch)))
	local points: { Vector3 } = {}
	for i = 0, 23 do
		local a = i / 24 * math.pi * 2
		local side = Vector3.new(math.cos(a), 0, math.sin(a))
		table.insert(points, turn:PointToObjectSpace(side * r + Vector3.new(0, height, 0)))
		table.insert(points, turn:PointToObjectSpace(side * math.max(r, STAND) - Vector3.new(0, 0.35, 0)))
	end
	-- the four edges of the view: y (or x) minus tan * distance along the look is largest at the point that touches it
	local up, down, wide = -math.huge, -math.huge, -math.huge
	for _, p in points do
		up = math.max(up, p.Y + p.Z * tanV)
		down = math.max(down, -p.Y + p.Z * tanV)
		wide = math.max(wide, math.abs(p.X) + p.Z * tanH)
	end
	local middle = (up - down) / 2
	local dist = math.max((up + down) / 2 / tanV, wide / tanH)
	return turn * CFrame.new(0, middle, dist)
end

local function disc(parent: Instance, name: string, r: number, top: number, thick: number, color: Color3)
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(thick, r * 2, r * 2)
	p.CFrame = CFrame.new(0, top - thick / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	p.Parent = parent
end

-- The round stand under a figure's feet: two steps of enamel, and the dark spot where the body meets it.
function RigPreview.stand(parent: Instance)
	if parent:FindFirstChild("Stand") then
		return
	end
	local m = Instance.new("Model")
	m.Name = "Stand"
	disc(m, "Base", STAND, -0.14, 0.2, Theme.color.lip)
	disc(m, "Top", STAND - 0.18, 0, 0.16, Theme.color.enamelHi)
	disc(m, "Shade", 1.45, 0.02, 0.02, Theme.color.well)
	m.Parent = parent
end

-- Its width over its height, also before it has been drawn once.
local function aspectOf(view: ViewportFrame): number
	local abs = view.AbsoluteSize
	if abs.Y > 0 then
		return abs.X / abs.Y
	end
	local size = view.Size
	return if size.X.Offset > 0 and size.Y.Offset > 0 then size.X.Offset / size.Y.Offset else 372 / 236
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
	local aspect = aspectOf(view)
	local cam = camera :: Camera
	cam.FieldOfView = FOV
	cam.CFrame = RigPreview.fit(cf.Position, size, aspect, FOV)
	view.CurrentCamera = cam
	rig.Parent = view
	return rig
end

-- A figure that can take any pose. Nothing moves by itself: call posed.set for each frame; posed.turn(yaw) says which
-- way it faces from the next set on.
export type Posed = { rig: Model, set: (pose: ClipPlayer.Pose, seated: number?, grip: number?) -> (), turn: (yaw: number) -> () }

local ROOM = { r = 3.1, height = 6 } -- the space a dance stays in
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
	local scale: number = rig:GetAttribute("BodyScale") or 1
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
	local rate = rig:GetAttribute("Frames") -- a skin drawn at so many frames a second (FilmFrames)
	local nextAt = 0
	return {
		rig = rig,
		turn = function(yaw: number)
			if rootPart then
				rootPart.CFrame = CFrame.new(rootAt.Position) * CFrame.Angles(0, yaw, 0)
			end
		end,
		set = function(pose: ClipPlayer.Pose, seated: number?, grip: number?)
			if type(rate) == "number" then
				local now = os.clock()
				if now < nextAt then
					return
				end
				nextAt = now + 1 / rate
			end
			pose = ClipPlayer.fit(pose, scale, seated, grip)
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
	local aspect = aspectOf(view)
	if close then
		local small: number = rig:GetAttribute("BodyScale") or 1
		local head = rig:FindFirstChild("Head") :: BasePart?
		local y = if small ~= 1 and head then head.Position.Y - 0.35 else 4 -- a small body: its own head, wherever it is
		cam.CFrame = RigPreview.fit(Vector3.new(0, y, 0), BUST, aspect, FOV)
	else
		cam.CFrame = RigPreview.around(ROOM.r, ROOM.height, aspect, FOV, PITCH)
		RigPreview.stand(view)
	end
	return RigPreview.poser(rig, base)
end

-- The game's own standing pose at `seconds` (it breathes; the feet stay where they are).
-- `character`: who it is, for those who stand their own way (Poses.STYLE).
function RigPreview.idle(seconds: number, character: string?): ClipPlayer.Pose
	return ClipPlayer.sample(Poses.style(character).idle, seconds * 60)
end

-- How much room a figure takes: the farthest any piece gets from the middle, and the top of it.
function RigPreview.room(rig: Model): (number, number)
	local r, height = 0, rig:GetAttribute("Stature") or 0 -- a mesh may be taller than its part
	for _, p in rig:GetChildren() do
		if p:IsA("BasePart") and p.Transparency < 1 then
			local half = p.Size / 2
			for _, c in { Vector3.new(1, 1, 1), Vector3.new(-1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(-1, 1, -1), Vector3.new(1, -1, 1), Vector3.new(-1, -1, 1), Vector3.new(1, -1, -1), Vector3.new(-1, -1, -1) } do
				local at = p.CFrame * (half * c)
				r = math.max(r, math.sqrt(at.X * at.X + at.Z * at.Z))
				height = math.max(height, at.Y)
			end
		end
	end
	return r, height
end

-- The character itself, on its stand: whoever shows it calls set(RigPreview.idle(t)) every frame.
function RigPreview.live(view: ViewportFrame, palette: Palette, look: { string }?, flies: boolean?, rigName: string?): Posed
	local rig = RigPreview.show(view, palette, look, flies, rigName)
	local posed = RigPreview.poser(rig, CFrame.Angles(0, YAW, 0))
	posed.set(RigPreview.idle(0))
	RigPreview.stand(view)
	local aspect = aspectOf(view)
	local r, height = RigPreview.room(rig);
	(view:FindFirstChild("PreviewCamera") :: Camera).CFrame = RigPreview.around(r, height, aspect, FOV, PITCH)
	return posed
end

RigPreview.YAW = YAW
RigPreview.FOV = FOV

return RigPreview

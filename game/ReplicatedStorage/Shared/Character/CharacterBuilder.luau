--!strict
-- R6 characters made of parts. CharacterBuilder.rig() makes a standard R6 body (HumanoidRootPart,
-- Torso, Head, Left/Right Arm, Left/Right Leg) with the usual R6 joint names and C0 / C1, so any
-- R6 code works with it; CharacterBuilder.dress() paints it in a palette and welds on the costume
-- pieces (boots, gloves, belt, chest mark, mask band, hair, a cape for those who fly).
-- Plastic / SmoothPlastic only. Nothing here needs an asset id.

local CharacterBuilder = {}

export type Palette = { primary: Color3, secondary: Color3, accent: Color3, effect: Color3? }

CharacterBuilder.SKIN = Color3.fromRGB(196, 168, 140)
CharacterBuilder.DARK = Color3.fromRGB(34, 36, 42)
CharacterBuilder.LOBBY = {
	primary = Color3.fromRGB(70, 78, 76),
	secondary = Color3.fromRGB(46, 52, 58),
	accent = Color3.fromRGB(176, 148, 92),
	effect = Color3.fromRGB(226, 222, 212),
} :: Palette

-- Standard R6 joint frames (Roblox's default R6 rig values).
local JOINTS = {
	{ "RootJoint", "HumanoidRootPart", "Torso",
		CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0) },
	{ "Neck", "Torso", "Head",
		CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), CFrame.new(0, -0.62, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0) },
	{ "Right Shoulder", "Torso", "Right Arm",
		CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), CFrame.new(-0.5, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0) },
	{ "Left Shoulder", "Torso", "Left Arm",
		CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), CFrame.new(0.5, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0) },
	{ "Right Hip", "Torso", "Right Leg",
		CFrame.new(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), CFrame.new(0.5, 1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0) },
	{ "Left Hip", "Torso", "Left Leg",
		CFrame.new(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), CFrame.new(-0.5, 1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0) },
}
CharacterBuilder.JOINT_NAMES = { "RootJoint", "Neck", "Right Shoulder", "Left Shoulder", "Right Hip", "Left Hip" }

local BODY = {
	-- name, size, offset from the root (root at the torso centre)
	{ "HumanoidRootPart", Vector3.new(2, 2, 1), CFrame.identity },
	{ "Torso", Vector3.new(2, 2, 1), CFrame.identity },
	{ "Head", Vector3.new(1.25, 1.25, 1.25), CFrame.new(0, 1.62, 0) }, -- a block head (no mesh)
	{ "Right Arm", Vector3.new(1, 2, 1), CFrame.new(1.5, 0, 0) },
	{ "Left Arm", Vector3.new(1, 2, 1), CFrame.new(-1.5, 0, 0) },
	{ "Right Leg", Vector3.new(1, 2, 1), CFrame.new(0.5, -2, 0) },
	{ "Left Leg", Vector3.new(1, 2, 1), CFrame.new(-0.5, -2, 0) },
}

local function basePart(name: string, size: Vector3, cf: CFrame, color: Color3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = true
	p.CanTouch = true
	p.Parent = parent
	return p
end

-- A plain R6 body standing with its feet on y = 0 of `at` (default: origin, facing -z).
-- The model's PrimaryPart is the HumanoidRootPart.
function CharacterBuilder.rig(name: string?, at: CFrame?): Model
	local m = Instance.new("Model")
	m.Name = name or "R6"
	local root = (at or CFrame.identity) * CFrame.new(0, 3, 0)
	local parts: { [string]: Part } = {}
	for _, b in BODY do
		parts[b[1]] = basePart(b[1], b[2], root * b[3], CharacterBuilder.SKIN, m)
	end
	local hrp = parts.HumanoidRootPart
	hrp.Transparency = 1
	hrp.CanCollide = true
	parts.Torso.CanCollide = true
	parts.Head.CanCollide = true
	for _, j in JOINTS do
		local motor = Instance.new("Motor6D")
		motor.Name = j[1]
		motor.Part0 = parts[j[2]]
		motor.Part1 = parts[j[3]]
		motor.C0 = j[4]
		motor.C1 = j[5]
		motor.MaxVelocity = 0.1
		motor.Parent = parts[j[2]]
	end
	local attach = Instance.new("Attachment")
	attach.Name = "RootAttachment"
	attach.Parent = hrp
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R6
	humanoid.HipHeight = 0
	humanoid.Parent = m
	m.PrimaryPart = hrp
	return m
end

local function weldPiece(model: Model, onto: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3, transparency: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = onto.CFrame * offset
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Transparency = transparency or 0
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	local w = Instance.new("Weld")
	w.Name = "Weld"
	w.Part0 = onto
	w.Part1 = p
	w.C0 = offset
	w.Parent = p
	p:SetAttribute("Costume", true)
	p.Parent = model
	return p
end

-- Paints a rig and gives it the costume of a palette. Safe to call again (replaces the costume).
-- `flies` adds a short cape. Keeps the R6 body intact: only colours change on the limbs.
function CharacterBuilder.dress(model: Model, palette: Palette, flies: boolean?)
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") and d:GetAttribute("Costume") then
			d:Destroy()
		end
	end
	local p, s, a = palette.primary, palette.secondary, palette.accent
	local function get(n: string): BasePart?
		return model:FindFirstChild(n) :: BasePart?
	end
	local torso, head = get("Torso"), get("Head")
	local la, ra, ll, rl = get("Left Arm"), get("Right Arm"), get("Left Leg"), get("Right Leg")
	if not (torso and head and la and ra and ll and rl) then
		return
	end
	torso.Color = p
	la.Color = p
	ra.Color = p
	ll.Color = s
	rl.Color = s
	head.Color = CharacterBuilder.SKIN
	local dark = CharacterBuilder.DARK
	-- legs: boots
	weldPiece(model, ll, "BootL", Vector3.new(1.06, 0.6, 1.12), CFrame.new(0, -0.72, -0.03), dark)
	weldPiece(model, rl, "BootR", Vector3.new(1.06, 0.6, 1.12), CFrame.new(0, -0.72, -0.03), dark)
	-- arms: gloves and a cuff
	weldPiece(model, la, "GloveL", Vector3.new(1.06, 0.55, 1.06), CFrame.new(0, -0.74, 0), s)
	weldPiece(model, ra, "GloveR", Vector3.new(1.06, 0.55, 1.06), CFrame.new(0, -0.74, 0), s)
	-- torso: belt, chest mark, shoulder line
	weldPiece(model, torso, "Belt", Vector3.new(2.06, 0.3, 1.06), CFrame.new(0, -0.82, 0), a)
	weldPiece(model, torso, "Buckle", Vector3.new(0.4, 0.26, 0.08), CFrame.new(0, -0.82, -0.55), dark)
	weldPiece(model, torso, "Mark", Vector3.new(0.7, 0.7, 0.06), CFrame.new(0, 0.28, -0.53), a)
	weldPiece(model, torso, "Collar", Vector3.new(1.2, 0.18, 1.06), CFrame.new(0, 0.92, 0), s)
	-- head: mask band, eyes, hair
	weldPiece(model, head, "Mask", Vector3.new(1.31, 0.34, 1.31), CFrame.new(0, 0.1, 0), a)
	weldPiece(model, head, "EyeL", Vector3.new(0.26, 0.12, 0.04), CFrame.new(-0.27, 0.1, -0.67), Color3.fromRGB(236, 232, 222))
	weldPiece(model, head, "EyeR", Vector3.new(0.26, 0.12, 0.04), CFrame.new(0.27, 0.1, -0.67), Color3.fromRGB(236, 232, 222))
	weldPiece(model, head, "Hair", Vector3.new(1.33, 0.3, 1.33), CFrame.new(0, 0.55, 0.02), s)
	if flies then
		weldPiece(model, torso, "Cape", Vector3.new(1.8, 2.6, 0.12), CFrame.new(0, -0.35, 0.58), a)
	end
end

-- The neutral lobby look (before a hero is dressed on).
function CharacterBuilder.starter(): Model
	local m = CharacterBuilder.rig("StarterCharacter")
	CharacterBuilder.dress(m, CharacterBuilder.LOBBY, false)
	return m
end

function CharacterBuilder.isR6(model: Model): boolean
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.RigType ~= Enum.HumanoidRigType.R6 then
		return false
	end
	return model:FindFirstChild("Torso") ~= nil and model:FindFirstChild("UpperTorso") == nil
end

return CharacterBuilder

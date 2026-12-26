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

-- Standard R6 accessory attachments (the head is a 1.25 block, so its top / front are at 0.625).
local ATTACHMENTS: { [string]: { { any } } } = {
	Head = {
		{ "HatAttachment", Vector3.new(0, 0.625, 0) },
		{ "HairAttachment", Vector3.new(0, 0.625, 0) },
		{ "FaceFrontAttachment", Vector3.new(0, 0, -0.625) },
		{ "FaceCenterAttachment", Vector3.zero },
	},
	Torso = {
		{ "NeckAttachment", Vector3.new(0, 1, 0) },
		{ "BodyFrontAttachment", Vector3.new(0, 0, -0.5) },
		{ "BodyBackAttachment", Vector3.new(0, 0, 0.5) },
		{ "LeftCollarAttachment", Vector3.new(-1, 1, 0) },
		{ "RightCollarAttachment", Vector3.new(1, 1, 0) },
		{ "WaistFrontAttachment", Vector3.new(0, -1, -0.5) },
		{ "WaistCenterAttachment", Vector3.new(0, -1, 0) },
		{ "WaistBackAttachment", Vector3.new(0, -1, 0.5) },
	},
	["Left Arm"] = { { "LeftShoulderAttachment", Vector3.new(0, 1, 0) }, { "LeftGripAttachment", Vector3.new(0, -1, 0) } },
	["Right Arm"] = { { "RightShoulderAttachment", Vector3.new(0, 1, 0) }, { "RightGripAttachment", Vector3.new(0, -1, 0) } },
	["Left Leg"] = { { "LeftFootAttachment", Vector3.new(0, -1, 0) } },
	["Right Leg"] = { { "RightFootAttachment", Vector3.new(0, -1, 0) } },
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
	-- the standard R6 attachments, so a Roblox avatar's accessories sit where they should
	for limb, list in ATTACHMENTS do
		for _, a in list do
			local at = Instance.new("Attachment")
			at.Name = a[1]
			at.Position = a[2]
			at.Parent = parts[limb]
		end
	end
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

-- Extra costume pieces a skin can ask for (SkinData look = { "Helmet", "Vest", ... }), so a skin
-- changes the figure, not only its colours. Each adds welded parts: add(limb, name, size, offset,
-- colour key), colour keys p / s / a = palette primary / secondary / accent, d = dark, m = metal.
type Add = (limb: string, name: string, size: Vector3, offset: CFrame, color: string) -> Part
local function rot(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end
local PIECES: { [string]: (add: Add) -> () } = {
	Cap = function(add)
		add("Head", "CapTop", Vector3.new(1.36, 0.34, 1.36), CFrame.new(0, 0.66, 0), "p")
		add("Head", "CapBrim", Vector3.new(1.1, 0.08, 0.55), CFrame.new(0, 0.5, -0.86), "d")
	end,
	Hood = function(add)
		add("Head", "HoodBack", Vector3.new(1.47, 1.42, 0.3), CFrame.new(0, 0.05, 0.56), "s")
		add("Head", "HoodTop", Vector3.new(1.47, 0.3, 1.42), CFrame.new(0, 0.74, 0.04), "s")
		add("Head", "HoodL", Vector3.new(0.12, 1.3, 1.2), CFrame.new(-0.73, 0.05, 0.06), "s")
		add("Head", "HoodR", Vector3.new(0.12, 1.3, 1.2), CFrame.new(0.73, 0.05, 0.06), "s")
	end,
	Helmet = function(add)
		add("Head", "HelmetDome", Vector3.new(1.5, 0.52, 1.5), CFrame.new(0, 0.76, 0), "a")
		add("Head", "HelmetBrim", Vector3.new(1.72, 0.1, 1.82), CFrame.new(0, 0.5, 0), "a")
		add("Head", "HelmetRidge", Vector3.new(0.24, 0.16, 1.52), CFrame.new(0, 1.06, 0), "d")
	end,
	Crown = function(add)
		add("Head", "CrownBand", Vector3.new(1.38, 0.22, 1.38), CFrame.new(0, 0.74, 0), "a")
		for i, x in { -0.52, 0, 0.52 } do
			add("Head", `CrownSpikeF{i}`, Vector3.new(0.2, 0.42, 0.2), CFrame.new(x, 1.04, -0.58), "a")
			add("Head", `CrownSpikeB{i}`, Vector3.new(0.2, 0.42, 0.2), CFrame.new(x, 1.04, 0.58), "a")
		end
	end,
	Horns = function(add)
		add("Head", "HornL", Vector3.new(0.24, 0.72, 0.24), CFrame.new(-0.52, 0.86, 0) * rot(0, 0, 28), "d")
		add("Head", "HornR", Vector3.new(0.24, 0.72, 0.24), CFrame.new(0.52, 0.86, 0) * rot(0, 0, -28), "d")
		add("Head", "HornTipL", Vector3.new(0.14, 0.32, 0.14), CFrame.new(-0.76, 1.3, 0) * rot(0, 0, 40), "a")
		add("Head", "HornTipR", Vector3.new(0.14, 0.32, 0.14), CFrame.new(0.76, 1.3, 0) * rot(0, 0, -40), "a")
	end,
	Visor = function(add)
		add("Head", "Visor", Vector3.new(1.33, 0.36, 0.1), CFrame.new(0, 0.12, -0.66), "d")
		add("Head", "VisorLine", Vector3.new(1.1, 0.06, 0.04), CFrame.new(0, 0.12, -0.72), "a")
	end,
	Goggles = function(add)
		add("Head", "GoggleBand", Vector3.new(1.32, 0.22, 1.32), CFrame.new(0, 0.34, 0), "d")
		add("Head", "LensL", Vector3.new(0.38, 0.32, 0.08), CFrame.new(-0.28, 0.34, -0.68), "a")
		add("Head", "LensR", Vector3.new(0.38, 0.32, 0.08), CFrame.new(0.28, 0.34, -0.68), "a")
	end,
	Headband = function(add)
		add("Head", "Headband", Vector3.new(1.32, 0.2, 1.32), CFrame.new(0, 0.42, 0), "a")
		add("Head", "HeadbandTail", Vector3.new(0.12, 0.5, 0.16), CFrame.new(0.3, 0.2, 0.72) * rot(20, 0, 0), "a")
	end,
	Headphones = function(add)
		add("Head", "PhonesBand", Vector3.new(1.5, 0.16, 0.24), CFrame.new(0, 0.72, 0), "d")
		add("Head", "PhonesL", Vector3.new(0.22, 0.56, 0.56), CFrame.new(-0.73, 0.1, 0), "a")
		add("Head", "PhonesR", Vector3.new(0.22, 0.56, 0.56), CFrame.new(0.73, 0.1, 0), "a")
	end,
	Halo = function(add)
		for i = 0, 7 do
			local angle = i * math.pi / 4
			add("Head", `Halo{i}`, Vector3.new(0.62, 0.12, 0.08), CFrame.new(math.cos(angle) * 1.05, 0.25 + math.sin(angle) * 1.05, 0.78) * rot(0, 0, math.deg(angle) + 90), "a")
		end
	end,
	Scarf = function(add)
		add("Torso", "ScarfWrap", Vector3.new(1.42, 0.38, 1.22), CFrame.new(0, 1.05, 0), "a")
		add("Torso", "ScarfTail", Vector3.new(0.42, 1.2, 0.1), CFrame.new(0.45, 0.35, 0.62) * rot(-12, 0, 8), "a")
	end,
	Vest = function(add)
		add("Torso", "Vest", Vector3.new(2.12, 1.4, 1.14), CFrame.new(0, 0.18, 0), "s")
		add("Torso", "VestBadge", Vector3.new(0.36, 0.36, 0.06), CFrame.new(0.5, 0.5, -0.6), "a")
		add("Torso", "VestStripe", Vector3.new(2.14, 0.14, 1.16), CFrame.new(0, -0.2, 0), "a")
	end,
	BigMark = function(add)
		add("Torso", "BigMark", Vector3.new(1.24, 1.04, 0.06), CFrame.new(0, 0.25, -0.54), "a")
		add("Torso", "BigMarkInner", Vector3.new(0.6, 0.5, 0.07), CFrame.new(0, 0.25, -0.56), "p")
	end,
	Mantle = function(add)
		add("Torso", "MantleShoulders", Vector3.new(2.36, 0.3, 1.3), CFrame.new(0, 1.0, 0), "a")
		add("Torso", "MantleBack", Vector3.new(2.1, 3.5, 0.12), CFrame.new(0, -0.75, 0.6), "a")
	end,
	Coat = function(add)
		add("Torso", "CoatCollar", Vector3.new(2.12, 0.5, 1.14), CFrame.new(0, 0.95, 0), "p")
		add("Torso", "CoatBack", Vector3.new(2.12, 2.5, 0.12), CFrame.new(0, -1.15, 0.56), "p")
		add("Torso", "CoatL", Vector3.new(0.12, 2.4, 1.1), CFrame.new(-1.07, -1.1, 0), "p")
		add("Torso", "CoatR", Vector3.new(0.12, 2.4, 1.1), CFrame.new(1.07, -1.1, 0), "p")
	end,
	Backpack = function(add)
		add("Torso", "Pack", Vector3.new(1.6, 1.6, 0.8), CFrame.new(0, 0.1, 0.92), "s")
		add("Torso", "PackFlap", Vector3.new(1.62, 0.42, 0.82), CFrame.new(0, 0.74, 0.92), "a")
		add("Torso", "StrapL", Vector3.new(0.2, 1.8, 0.06), CFrame.new(-0.6, 0.1, -0.53), "d")
		add("Torso", "StrapR", Vector3.new(0.2, 1.8, 0.06), CFrame.new(0.6, 0.1, -0.53), "d")
	end,
	Bandolier = function(add)
		add("Torso", "Bandolier", Vector3.new(0.3, 2.7, 0.08), CFrame.new(0, 0, -0.55) * rot(0, 0, 40), "d")
		for i, k in { -0.6, 0, 0.6 } do
			add("Torso", `Pouch{i}`, Vector3.new(0.32, 0.32, 0.18), CFrame.new(-k * 0.64, k * 0.77, -0.62) * rot(0, 0, 40), "a")
		end
	end,
	Chain = function(add)
		for i = 0, 5 do
			local f = i / 5
			add("Torso", `Link{i}`, Vector3.new(0.34, 0.2, 0.12), CFrame.new(-0.85 + f * 1.7, 0.85 - f * 1.7, -0.57) * rot(0, 0, if i % 2 == 0 then -45 else 45), "m")
		end
	end,
	Speakers = function(add)
		for i, x in { -0.47, 0.47 } do
			local cone = add("Torso", `Speaker{i}`, Vector3.new(0.1, 0.72, 0.72), CFrame.new(x, 0.3, -0.54) * rot(0, 90, 0), "d")
			cone.Shape = Enum.PartType.Cylinder
			local center = add("Torso", `SpeakerCone{i}`, Vector3.new(0.11, 0.34, 0.34), CFrame.new(x, 0.3, -0.56) * rot(0, 90, 0), "a")
			center.Shape = Enum.PartType.Cylinder
		end
	end,
	Tires = function(add)
		add("Torso", "TireF", Vector3.new(2.5, 0.5, 0.26), CFrame.new(0, -0.9, -0.66), "d")
		add("Torso", "TireB", Vector3.new(2.5, 0.5, 0.26), CFrame.new(0, -0.9, 0.66), "d")
		add("Torso", "TireL", Vector3.new(0.26, 0.5, 1.58), CFrame.new(-1.12, -0.9, 0), "d")
		add("Torso", "TireR", Vector3.new(0.26, 0.5, 1.58), CFrame.new(1.12, -0.9, 0), "d")
	end,
	Pads = function(add)
		add("Left Arm", "PadL", Vector3.new(1.24, 0.42, 1.24), CFrame.new(0, 0.95, 0), "a")
		add("Right Arm", "PadR", Vector3.new(1.24, 0.42, 1.24), CFrame.new(0, 0.95, 0), "a")
	end,
	Gauntlets = function(add)
		add("Left Arm", "GauntletL", Vector3.new(1.26, 0.92, 1.26), CFrame.new(0, -0.58, 0), "a")
		add("Right Arm", "GauntletR", Vector3.new(1.26, 0.92, 1.26), CFrame.new(0, -0.58, 0), "a")
	end,
	Shield = function(add)
		add("Left Arm", "ShieldPlate", Vector3.new(0.16, 1.9, 1.7), CFrame.new(-0.6, -0.2, 0), "a")
		add("Left Arm", "ShieldRim", Vector3.new(0.18, 0.28, 1.72), CFrame.new(-0.6, 0.6, 0), "d")
	end,
	Stripes = function(add)
		add("Left Arm", "StripeLA", Vector3.new(0.06, 1.9, 0.3), CFrame.new(-0.51, 0, 0), "a")
		add("Right Arm", "StripeRA", Vector3.new(0.06, 1.9, 0.3), CFrame.new(0.51, 0, 0), "a")
		add("Left Leg", "StripeLL", Vector3.new(0.06, 1.9, 0.3), CFrame.new(-0.51, 0, 0), "a")
		add("Right Leg", "StripeRL", Vector3.new(0.06, 1.9, 0.3), CFrame.new(0.51, 0, 0), "a")
	end,
	Plates = function(add)
		add("Torso", "ChestPlate", Vector3.new(2.1, 1.0, 0.2), CFrame.new(0, 0.35, -0.52), "s")
		for _, limb in { "Left Arm", "Right Arm" } do
			add(limb, `{limb}Plate`, Vector3.new(1.08, 0.8, 1.08), CFrame.new(0, 0.15, 0), "a")
		end
		for _, limb in { "Left Leg", "Right Leg" } do
			add(limb, `{limb}Plate`, Vector3.new(1.08, 0.8, 1.08), CFrame.new(0, -0.15, 0), "a")
		end
	end,
}
CharacterBuilder.PIECES = PIECES

local METAL = Color3.fromRGB(112, 114, 118)

local LIMBS = { "Torso", "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }

-- A body drawn by meshes of its own (Costume pieces on each limb) hides the six blocks; every other look shows them.
local function showLimbs(model: Model)
	for _, name in LIMBS do
		local p = model:FindFirstChild(name) :: BasePart?
		if p then
			p.Transparency = 0
		end
	end
end

-- Paints a rig and gives it the costume of a palette. Safe to call again (replaces the costume).
-- `flies` adds a short cape (unless the look has a mantle). `look` = extra pieces of a skin.
-- Keeps the R6 body intact: only colours change on the limbs.
function CharacterBuilder.dress(model: Model, palette: Palette, flies: boolean?, look: { string }?)
	CharacterBuilder.proportion(model, 1)
	showLimbs(model)
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") and d:GetAttribute("Costume") then
			d:Destroy()
		end
	end
	CharacterBuilder.setHead(model, false)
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
	local hasMantle = false
	if look then
		local colors = { p = p, s = s, a = a, d = dark, m = METAL }
		local function add(limb: string, name: string, size: Vector3, offset: CFrame, key: string): Part
			local onto = model:FindFirstChild(limb) :: BasePart
			return weldPiece(model, onto, name, size, offset, colors[key] or a)
		end
		for _, name in look do
			local build = PIECES[name]
			if build then
				build(add)
				hasMantle = hasMantle or name == "Mantle"
			end
		end
	end
	if flies and not hasMantle then
		weldPiece(model, torso, "Cape", Vector3.new(1.8, 2.6, 0.12), CFrame.new(0, -0.35, 0.58), a)
	end
end

local RIG_FOLDERS = { "HeroRigs", "VariantRigs", "Avatars" }

-- Whole rigs (VariantData.rig): the finished bodies made in Studio, kept in ReplicatedStorage.
function CharacterBuilder.template(name: string?): Model?
	if name == nil then
		return nil
	end
	for _, folderName in RIG_FOLDERS do
		local folder = game:GetService("ReplicatedStorage"):FindFirstChild(folderName)
		local found = if folder then folder:FindFirstChild(name) else nil
		if found and found:IsA("Model") then
			return found
		end
	end
	return nil
end

-- The players' own avatars ------------------------------------------------------------------------------

function CharacterBuilder.avatarName(userId: number): string
	return `Avatar_{userId}`
end

local KEEP = { "BasePart", "Accessory", "Clothing", "ShirtGraphic", "CharacterMesh", "BodyColors" }

-- Server: remembers how a player's lobby body looks, as a template everybody can `wear` (the skin "Yourself").
function CharacterBuilder.keepAvatar(character: Model, userId: number): Model?
	local storage = game:GetService("ReplicatedStorage")
	local folder = storage:FindFirstChild("Avatars")
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = "Avatars"
		folder.Parent = storage
	end
	local was = character.Archivable
	character.Archivable = true -- the engine makes players' bodies impossible to clone
	local copy = character:Clone()
	character.Archivable = was
	if copy == nil then
		return nil
	end
	for _, d in copy:GetChildren() do
		local keep = false
		for _, class in KEEP do
			keep = keep or d:IsA(class)
		end
		if not keep then
			d:Destroy()
		end
	end
	for name in copy:GetAttributes() do
		copy:SetAttribute(name, nil)
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	copy.Name = CharacterBuilder.avatarName(userId)
	CharacterBuilder.forgetAvatar(userId)
	copy.Parent = folder
	return copy
end

function CharacterBuilder.forgetAvatar(userId: number)
	local folder = game:GetService("ReplicatedStorage"):FindFirstChild("Avatars")
	local old = folder and folder:FindFirstChild(CharacterBuilder.avatarName(userId))
	if old then
		old:Destroy()
	end
end

-- The rig of a character (its data) with a skin on, for the player `userId`. An avatar that is not here (its owner
-- left) leaves the character's own look; one that did not load is the plain body the lobby shows.
function CharacterBuilder.rigOf(data: any, skin: any, userId: number?): string?
	if skin and skin.avatar then
		local name = CharacterBuilder.avatarName(userId or 0)
		return if CharacterBuilder.template(name) then name else data.rig
	end
	return if skin and skin.rig then skin.rig else data.rig
end

-- The size of a body (1 = the usual one; a template asks for another with the attribute BodyScale). Limbs, joints and
-- attachments; the head comes from the template. The root keeps its size and its height over the floor, so the hit box
-- is everybody's; HipHeight makes up for the shorter legs. RigAnimator and RigPreview fit the poses to it.
function CharacterBuilder.proportion(model: Model, scale: number)
	if scale == (model:GetAttribute("BodyScale") or 1) then
		return
	end
	model:SetAttribute("BodyScale", if scale == 1 then nil else scale)
	for _, b in BODY do
		local p = model:FindFirstChild(b[1]) :: BasePart?
		if p and b[1] ~= "HumanoidRootPart" and b[1] ~= "Head" then
			p.Size = b[2] * scale
			for _, a in ATTACHMENTS[b[1]] or {} do
				local point = p:FindFirstChild(a[1])
				if point and point:IsA("Attachment") then
					point.Position = a[2] * scale
				end
			end
		end
	end
	for _, j in JOINTS do
		local from, to = model:FindFirstChild(j[2]), model:FindFirstChild(j[3])
		local motor = from and from:FindFirstChild(j[1])
		if motor and motor:IsA("Motor6D") and to and to:IsA("BasePart") then
			local c0: CFrame, c1: CFrame = j[4], j[5]
			motor.C0 = if j[1] == "RootJoint" then CFrame.new(0, -3 * (1 - scale), 0) * c0 else CFrame.new(c0.Position * scale) * c0.Rotation
			if j[1] ~= "Neck" then
				motor.C1 = CFrame.new(c1.Position * scale) * c1.Rotation
			end
			to.CFrame = (from :: BasePart).CFrame * motor.C0 * motor.C1:Inverse() -- also right when anchored
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.HipHeight = 2 * (1 - scale)
	end
end

-- Gives an R6 body the whole look of a template rig: skin colours, head shape, face, clothes and
-- accessories. The body keeps its own joints, so animations and combat do not change. Accessory
-- handles become plain costume parts (no Accessory: the engine would weld them a second time).
function CharacterBuilder.wear(model: Model, template: Model)
	for _, d in model:GetChildren() do
		if (d:IsA("BasePart") and d:GetAttribute("Costume")) or d:IsA("Clothing") or d:IsA("ShirtGraphic") or d:IsA("CharacterMesh") or d:IsA("BodyColors") then
			d:Destroy()
		end
	end
	CharacterBuilder.proportion(model, template:GetAttribute("BodyScale") or 1)
	for _, name in { "CarryDrop", "Stature" } do -- how much lower it holds a car; how tall it looks (the shop's camera)
		model:SetAttribute(name, template:GetAttribute(name))
	end
	for _, name in LIMBS do
		local from = template:FindFirstChild(name) :: BasePart?
		local to = model:FindFirstChild(name) :: BasePart?
		if from and to then
			to.Color = from.Color
			to.Transparency = from.Transparency
		end
	end
	local head = model:FindFirstChild("Head") :: BasePart?
	local source = template:FindFirstChild("Head") :: BasePart?
	if head and source then
		for _, d in head:GetChildren() do
			if d:IsA("DataModelMesh") or d:IsA("Decal") then
				d:Destroy()
			end
		end
		head.Size = source.Size
		head:SetAttribute("Eyes", source:GetAttribute("Eyes")) -- where a laser leaves, if not the usual place
		for _, d in source:GetChildren() do
			if d:IsA("DataModelMesh") or d:IsA("Decal") then
				d:Clone().Parent = head
			end
		end
		-- the neck sits at the bottom of this head, not of the block head
		local torso, sourceTorso = model:FindFirstChild("Torso"), template:FindFirstChild("Torso")
		local neck = torso and torso:FindFirstChild("Neck")
		local sourceNeck = sourceTorso and sourceTorso:FindFirstChild("Neck")
		if neck and sourceNeck and neck:IsA("Motor6D") and sourceNeck:IsA("Motor6D") then
			neck.C1 = sourceNeck.C1
			head.CFrame = (torso :: BasePart).CFrame * neck.C0 * neck.C1:Inverse() -- also right when anchored
		end
	end
	for _, d in template:GetChildren() do
		if d:IsA("Clothing") or d:IsA("ShirtGraphic") or d:IsA("CharacterMesh") or d:IsA("BodyColors") then
			d:Clone().Parent = model
		elseif d:IsA("BasePart") and d:GetAttribute("Costume") then -- drawn pieces (a plain body's eyes)
			local weld = d:FindFirstChildWhichIsA("Weld")
			-- a body that already wears a template holds its accessories the other way round (the piece is Part0)
			local held = weld ~= nil and weld.Part0 == d
			local limb = if weld then (if held then weld.Part1 else weld.Part0) else nil
			local onto = if limb then model:FindFirstChild(limb.Name) else nil
			if weld and onto and onto:IsA("BasePart") then
				local piece = d:Clone()
				local w = piece:FindFirstChildWhichIsA("Weld") :: Weld
				if held then
					w.Part0, w.Part1 = piece, onto
					piece.CFrame = onto.CFrame * w.C1 * w.C0:Inverse()
				else
					w.Part0, w.Part1 = onto, piece
					piece.CFrame = onto.CFrame * w.C0 * w.C1:Inverse()
				end
				piece.Anchored = false
				piece.Parent = model
			end
		elseif d:IsA("Accessory") then
			local handle = d:FindFirstChild("Handle")
			local weld = handle and handle:FindFirstChildWhichIsA("Weld")
			local onto = if weld and weld.Part1 then model:FindFirstChild(weld.Part1.Name) else nil
			if handle and handle:IsA("BasePart") and weld and onto and onto:IsA("BasePart") then
				local piece = handle:Clone()
				piece.Name = d.Name
				local w = piece:FindFirstChildWhichIsA("Weld") :: Weld
				w.Part0 = piece
				w.Part1 = onto
				piece.CFrame = onto.CFrame * weld.C1 * weld.C0:Inverse()
				piece.Anchored = false
				piece.CanCollide = false
				piece.CanQuery = false
				piece.CanTouch = false
				piece.Massless = true
				piece:SetAttribute("Costume", true)
				piece.Parent = model
			end
		end
	end
end

-- The standard R6 head: a 2x1x1 part drawn by the round head mesh, with the neck and the accessory points where
-- avatars expect them. `round` = false gives back the 1.25 block the drawn costumes are made for.
local HEAD_POINTS = { HatAttachment = Vector3.new(0, 0.6, 0), HairAttachment = Vector3.new(0, 0.6, 0), FaceFrontAttachment = Vector3.new(0, 0, -0.6) }
local BLOCK_POINTS = { HatAttachment = Vector3.new(0, 0.625, 0), HairAttachment = Vector3.new(0, 0.625, 0), FaceFrontAttachment = Vector3.new(0, 0, -0.625) }
local BLOCK_NECK = 0.62

function CharacterBuilder.setHead(model: Model, round: boolean)
	local head = model:FindFirstChild("Head") :: BasePart?
	local torso = model:FindFirstChild("Torso") :: BasePart?
	if head == nil or torso == nil then
		return
	end
	for _, d in head:GetChildren() do
		if d:IsA("DataModelMesh") then
			d:Destroy()
		end
	end
	head.Size = if round then Vector3.new(2, 1, 1) else Vector3.new(1.25, 1.25, 1.25)
	if round then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Head
		mesh.Scale = Vector3.new(1.25, 1.25, 1.25)
		mesh.Parent = head
	end
	for name, at in if round then HEAD_POINTS else BLOCK_POINTS do
		local point = head:FindFirstChild(name)
		if point and point:IsA("Attachment") then
			point.Position = at
		end
	end
	local neck = torso:FindFirstChild("Neck")
	if neck and neck:IsA("Motor6D") then
		neck.C1 = CFrame.new(0, if round then -0.5 else -BLOCK_NECK, 0) * neck.C1.Rotation
		head.CFrame = torso.CFrame * neck.C0 * neck.C1:Inverse() -- also right when anchored
	end
end

-- After the avatar's look arrived: one mesh on the head, and a face if neither the head nor the avatar has one.
function CharacterBuilder.finishHead(model: Model)
	local head = model:FindFirstChild("Head") :: BasePart?
	if head == nil then
		return
	end
	local mesh: SpecialMesh? = nil
	for _, d in head:GetChildren() do
		if d:IsA("SpecialMesh") then
			if mesh then
				mesh:Destroy() -- the newer one is the avatar's
			end
			mesh = d
		end
	end
	if mesh == nil then
		CharacterBuilder.setHead(model, true)
	end
	local painted = mesh ~= nil and mesh.TextureId ~= ""
	if not painted and head:FindFirstChildWhichIsA("Decal") == nil then
		local face = Instance.new("Decal")
		face.Name = "face"
		face.Texture = "rbxasset://textures/face.png"
		face.Face = Enum.NormalId.Front
		face.Parent = head
	end
end

-- A plain person (no costume): shirt, trousers and two eyes. The lobby puts the player's own avatar
-- on top of this (CharacterService); the eyes go when the avatar's face arrives.
CharacterBuilder.STARTER_VERSION = 4
function CharacterBuilder.plain(model: Model)
	CharacterBuilder.proportion(model, 1)
	showLimbs(model)
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") and d:GetAttribute("Costume") then
			d:Destroy()
		end
	end
	local shirt = Color3.fromRGB(126, 134, 130)
	local trousers = Color3.fromRGB(62, 72, 88)
	for name, color in { Torso = shirt, ["Left Arm"] = CharacterBuilder.SKIN, ["Right Arm"] = CharacterBuilder.SKIN, ["Left Leg"] = trousers, ["Right Leg"] = trousers } do
		local p = model:FindFirstChild(name) :: BasePart?
		if p then
			p.Color = color
		end
	end
	local head = model:FindFirstChild("Head") :: BasePart?
	if head then
		CharacterBuilder.setHead(model, true)
		head.Color = CharacterBuilder.SKIN
		weldPiece(model, head, "EyeL", Vector3.new(0.13, 0.22, 0.05), CFrame.new(-0.2, 0.08, -0.58), CharacterBuilder.DARK)
		weldPiece(model, head, "EyeR", Vector3.new(0.13, 0.22, 0.05), CFrame.new(0.2, 0.08, -0.58), CharacterBuilder.DARK)
	end
end

function CharacterBuilder.starter(): Model
	local m = CharacterBuilder.rig("StarterCharacter")
	CharacterBuilder.plain(m)
	m:SetAttribute("StarterVersion", CharacterBuilder.STARTER_VERSION)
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

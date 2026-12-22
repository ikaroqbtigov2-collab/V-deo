--!strict
-- Block-figure pedestrians (R6 proportions, parts only) and their pose math.
-- The client moves them with BulkMoveTo every frame; the server uses the same figure for the
-- "civilian in danger" NPC. Figure root = torso centre; feet at root.Y - 3.

local ClipPlayer = require(script.Parent.Parent:WaitForChild("Combat"):WaitForChild("ClipPlayer"))

local PedKit = {}

PedKit.Skins = {
	Color3.fromRGB(255, 220, 185),
	Color3.fromRGB(240, 195, 150),
	Color3.fromRGB(200, 150, 105),
	Color3.fromRGB(160, 110, 75),
	Color3.fromRGB(115, 75, 50),
	Color3.fromRGB(85, 55, 40),
}
PedKit.Shirts = {
	Color3.fromRGB(120, 40, 40), Color3.fromRGB(52, 74, 110), Color3.fromRGB(156, 132, 84),
	Color3.fromRGB(60, 84, 64), Color3.fromRGB(206, 204, 198), Color3.fromRGB(84, 70, 96),
	Color3.fromRGB(150, 112, 104), Color3.fromRGB(40, 45, 60), Color3.fromRGB(130, 90, 60),
}
PedKit.Pants = {
	Color3.fromRGB(50, 70, 120), Color3.fromRGB(40, 40, 45), Color3.fromRGB(120, 100, 80),
	Color3.fromRGB(90, 90, 100), Color3.fromRGB(160, 140, 110),
}
PedKit.Hair = {
	Color3.fromRGB(40, 30, 25), Color3.fromRGB(90, 60, 35), Color3.fromRGB(150, 120, 74),
	Color3.fromRGB(150, 60, 40), Color3.fromRGB(200, 200, 200),
}

PedKit.FEET = 3 -- root height above the ground

-- Offsets from the root (torso centre), before any swing.
local LAYOUT = {
	Torso = { size = Vector3.new(2, 2, 1), at = Vector3.new(0, 0, 0) },
	Head = { size = Vector3.new(1.2, 1.2, 1.2), at = Vector3.new(0, 1.6, 0) },
	Hair = { size = Vector3.new(1.3, 0.5, 1.3), at = Vector3.new(0, 2.25, 0.05) },
	LeftArm = { size = Vector3.new(1, 2, 1), at = Vector3.new(-1.5, 0, 0) },
	RightArm = { size = Vector3.new(1, 2, 1), at = Vector3.new(1.5, 0, 0) },
	LeftLeg = { size = Vector3.new(1, 2, 1), at = Vector3.new(-0.5, -2, 0) },
	RightLeg = { size = Vector3.new(1, 2, 1), at = Vector3.new(0.5, -2, 0) },
	Phone = { size = Vector3.new(0.6, 0.9, 0.2), at = Vector3.new(1.3, 0.9, -0.9) },
}
PedKit.ORDER = { "Torso", "Head", "Hair", "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Phone" }

export type Look = { skin: Color3, shirt: Color3, pants: Color3, hair: Color3 }

function PedKit.randomLook(rng: Random): Look
	local function pick(list: { Color3 }): Color3
		return list[rng:NextInteger(1, #list)]
	end
	return { skin = pick(PedKit.Skins), shirt = pick(PedKit.Shirts), pants = pick(PedKit.Pants), hair = pick(PedKit.Hair) }
end

-- The same person every time for the same id (the driver of a car).
function PedKit.lookOf(id: string): Look
	local seed = 7
	for i = 1, #id do
		seed = (seed * 31 + id:byte(i)) % 1000003
	end
	return PedKit.randomLook(Random.new(seed))
end

local function colorOf(name: string, look: Look): Color3
	if name == "Head" or name == "LeftArm" or name == "RightArm" then
		return look.skin
	elseif name == "Torso" then
		return look.shirt
	elseif name == "Hair" then
		return look.hair
	elseif name == "Phone" then
		return Color3.fromRGB(30, 30, 35)
	end
	return look.pants
end

-- Turns a figure into another person.
function PedKit.dress(parts: { BasePart }, look: Look)
	for i, part in parts do
		local name = PedKit.ORDER[i]
		part.Color = colorOf(name, look)
	end
end

-- Builds the figure; returns the model and its parts in PedKit.ORDER.
function PedKit.build(look: Look): (Model, { BasePart })
	local model = Instance.new("Model")
	model.Name = "Pedestrian"
	local parts = {}
	for _, name in PedKit.ORDER do
		local def = LAYOUT[name]
		local p = Instance.new("Part")
		p.Name = name
		p.Size = def.size
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = name == "Torso"
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Color = colorOf(name, look)
		if name == "Torso" or name == "Hair" then
			p.TopSurface = Enum.SurfaceType.Studs
		elseif name == "Phone" then
			p.Transparency = 1
		end
		p.Parent = model
		table.insert(parts, p)
	end
	model.PrimaryPart = parts[1]
	return model, parts
end

-- Pose kinds: "walk", "run", "idle", "phone", "chat", "panic".
-- Fills `out` (same order as PedKit.ORDER) with world CFrames for root `root` at time `t`.
function PedKit.pose(root: CFrame, kind: string, t: number, out: { CFrame })
	local swing = 0
	local armBoost = 1
	if kind == "walk" then
		swing = math.sin(t * 7) * 0.6
	elseif kind == "run" or kind == "panic" then
		swing = math.sin(t * 13) * 1.0
		armBoost = 1.3
	elseif kind == "chat" then
		swing = 0
	end
	local function limb(name: string, angle: number, extra: CFrame?): CFrame
		local def = LAYOUT[name]
		-- rotate about the shoulder / hip (top of the limb)
		local pivot = root * CFrame.new(def.at + Vector3.new(0, def.size.Y / 2, 0))
		local cf = pivot * CFrame.Angles(angle, 0, 0) * CFrame.new(0, -def.size.Y / 2, 0)
		if extra then
			cf = cf * extra
		end
		return cf
	end
	out[1] = root
	out[2] = root * CFrame.new(LAYOUT.Head.at)
	out[3] = root * CFrame.new(LAYOUT.Hair.at)
	if kind == "panic" then
		-- arms up while running
		out[4] = limb("LeftArm", math.pi * 0.9 + swing * 0.2)
		out[5] = limb("RightArm", math.pi * 0.9 - swing * 0.2)
	elseif kind == "phone" then
		out[4] = limb("LeftArm", 0)
		out[5] = limb("RightArm", 1.9)
	elseif kind == "chat" then
		out[4] = limb("LeftArm", 0.3 + math.sin(t * 3) * 0.25)
		out[5] = limb("RightArm", 0.6 + math.sin(t * 4 + 1) * 0.5)
	else
		out[4] = limb("LeftArm", swing * armBoost)
		out[5] = limb("RightArm", -swing * armBoost)
	end
	out[6] = limb("LeftLeg", -swing)
	out[7] = limb("RightLeg", swing)
	out[8] = root * CFrame.new(LAYOUT.Phone.at) * CFrame.Angles(-0.4, 0, 0)
end

-- A fighter's pose (ClipPlayer.Pose: DrivePose.seated, for example) on this figure.
function PedKit.fromPose(root: CFrame, pose: ClipPlayer.Pose, out: { CFrame })
	local function at(joint: CFrame, part: string): CFrame
		return joint * CFrame.new(-ClipPlayer.PIVOT[part])
	end
	local torso = root * pose.T
	local neck = torso * pose.H
	out[1] = torso
	out[2] = neck * CFrame.new(0, 0.6, 0)
	out[3] = neck * CFrame.new(0, 1.25, 0.05)
	out[4] = at(torso * pose.LA, "LA")
	out[5] = at(torso * pose.RA, "RA")
	out[6] = at(root * pose.LL, "LL")
	out[7] = at(root * pose.RL, "RL")
	out[8] = torso
end

-- Struck down: thrown back off the feet, lands lying, slides to a stop. The same curve as the page's
-- (ui/mockups/carro/pedestre.js, HIT).
PedKit.HIT = { up = 15, back = 24, gravity = 62 }
PedKit.AIR = 2 * PedKit.HIT.up / PedKit.HIT.gravity + 0.23

-- How far back the body is after `t` seconds.
function PedKit.thrown(t: number): number
	local s = math.max(t - PedKit.AIR, 0)
	return PedKit.HIT.back * math.min(t, PedKit.AIR) + PedKit.HIT.back * 0.55 * 0.28 * (1 - math.exp(-s / 0.28))
end

-- `root`: where they stood, facing the blow. `far`: 1 = the full throw, less when a wall is in the way.
function PedKit.hit(root: CFrame, t: number, far: number, out: { CFrame })
	local H, air = PedKit.HIT, PedKit.AIR
	local a, s = math.clamp(t / air, 0, 1), math.max(t - air, 0)
	local settle = math.clamp(s / 0.35, 0, 1)
	settle = settle * settle * (3 - 2 * settle)
	local up = if t < air then 2.95 + H.up * t - H.gravity * t * t / 2 else 0
	local turn = math.rad(92) * (1 - (1 - a) ^ 1.5)
	local drag = math.sin(math.pi * math.clamp(t / (air * 1.25), 0, 1)) -- arms and legs stay behind while the body leaves
	local body = root * CFrame.new(0, math.max(up, 0.56) - PedKit.FEET, PedKit.thrown(t) * far) * CFrame.Angles(turn, 0, 0)
	local function put(x: number, y: number, ax: number, az: number, down: number): CFrame
		return body * CFrame.new(x, y, 0) * CFrame.Angles(math.rad(ax), 0, math.rad(az)) * CFrame.new(0, down, 0)
	end
	out[1] = body
	out[2] = put(0, 1, 24 * drag, 9 * settle, 0.6)
	out[3] = out[2] * CFrame.new(0, 0.65, 0.05)
	out[4] = put(-1.5, 0.5, 70 * drag, -10 - 28 * settle, -0.5)
	out[5] = put(1.5, 0.5, 84 * drag, 12 + 56 * settle, -0.5)
	out[6] = put(-0.5, -1, 30 * drag, -2 - 5 * settle, -1)
	out[7] = put(0.5, -1, 46 * drag, 3 + 11 * settle, -1)
	out[8] = body
end

return PedKit

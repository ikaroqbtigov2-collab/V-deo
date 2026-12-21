--!strict
-- Block-figure pedestrians (R6 proportions, parts only) and their pose math.
-- The client moves them with BulkMoveTo every frame; the server uses the same figure for the
-- "civilian in danger" NPC. Figure root = torso centre; feet at root.Y - 3.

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
	Color3.fromRGB(220, 60, 60), Color3.fromRGB(60, 120, 220), Color3.fromRGB(250, 200, 40),
	Color3.fromRGB(60, 170, 100), Color3.fromRGB(245, 245, 240), Color3.fromRGB(150, 90, 200),
	Color3.fromRGB(245, 140, 170), Color3.fromRGB(40, 45, 60), Color3.fromRGB(250, 150, 60),
}
PedKit.Pants = {
	Color3.fromRGB(50, 70, 120), Color3.fromRGB(40, 40, 45), Color3.fromRGB(120, 100, 80),
	Color3.fromRGB(90, 90, 100), Color3.fromRGB(160, 140, 110),
}
PedKit.Hair = {
	Color3.fromRGB(40, 30, 25), Color3.fromRGB(90, 60, 35), Color3.fromRGB(200, 160, 90),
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
		if name == "Head" or name == "LeftArm" or name == "RightArm" then
			p.Color = look.skin
		elseif name == "Torso" then
			p.Color = look.shirt
			p.TopSurface = Enum.SurfaceType.Studs
		elseif name == "Hair" then
			p.Color = look.hair
			p.TopSurface = Enum.SurfaceType.Studs
		elseif name == "Phone" then
			p.Color = Color3.fromRGB(30, 30, 35)
			p.Transparency = 1
		else
			p.Color = look.pants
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

return PedKit

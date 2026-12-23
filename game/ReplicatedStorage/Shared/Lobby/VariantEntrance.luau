--!strict
-- The three seconds that open a match: the variants fall on an avenue, land low and stand up.
-- Everything is a function of the time `t`: the same t always gives the same picture, so it can be paused, looked at
-- in edit mode and tested. One shot, no cut: the camera waits low on the street, follows them down and comes closer.
-- `site` = a CFrame on the asphalt whose look is where the variants face (the camera is there).

local RigPreview = require(script.Parent:WaitForChild("RigPreview"))
local ClipPlayer = require(script.Parent.Parent:WaitForChild("Combat"):WaitForChild("ClipPlayer"))
local VfxKit = require(script.Parent.Parent:WaitForChild("Vfx"):WaitForChild("VfxKit"))

local VariantEntrance = {}

export type Who = { palette: any, rig: string? }
export type Scene = { set: (t: number) -> (), camera: (t: number, shake: number?) -> (CFrame, number), destroy: () -> () }

local HIT = 52 / 60 -- the clip's contact
VariantEntrance.HIT = HIT
VariantEntrance.NAME_AT = 1.5 -- the plate with their names
VariantEntrance.DARK_AT = 3 -- the picture closes
VariantEntrance.SECONDS = 3.25
VariantEntrance.FOV = 52

local DROP = 190 -- where the fall starts
local STAGGER = 0.07 -- each one lands a little after the one before
local ASPHALT = { Color3.fromRGB(58, 60, 64), Color3.fromRGB(70, 72, 76), Color3.fromRGB(44, 46, 50) }
local DUST = { Color3.fromRGB(150, 147, 142), Color3.fromRGB(126, 124, 121), Color3.fromRGB(170, 167, 160) }
local SLABS, CHUNKS, PUFFS, TRAIL = 11, 14, 22, 14
local G = 70

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function out(x: number): number -- fast, then settles
	x = 1 - math.clamp(x, 0, 1)
	return 1 - x * x * x
end

-- Where variant `i` of `n` lands, in the site's space: a loose line, the middle one ahead.
function VariantEntrance.spot(i: number, n: number): CFrame
	local x = (i - (n + 1) / 2) * 7.5
	return CFrame.new(x, 0, math.abs(x) * 0.28 + (if n > 1 and i % 2 == 0 then 1.2 else 0)) * CFrame.Angles(0, math.rad(x * 0.9), 0)
end

function VariantEntrance.landsAt(i: number): number
	return HIT + (i - 1) * STAGGER
end

-- Height of the feet over the asphalt at `t`.
function VariantEntrance.height(t: number, i: number): number
	local u = math.clamp(t / VariantEntrance.landsAt(i), 0, 1)
	return DROP * (1 - u ^ 1.35)
end

function VariantEntrance.camera(site: CFrame, n: number, t: number, shake: number?): (CFrame, number)
	local wide = (n - 1) * 7.5
	local dist = 14.5 + wide * 0.55 - 6 * smooth((t - HIT) / 2.2)
	local eye = Vector3.new(3.8 - 2 * smooth(t / 3), 1.5 + 0.9 * smooth(t / 3), -dist)
	-- the look goes down with the first one, a moment behind, and stops on them
	local h = VariantEntrance.height(math.max(t - 0.05, 0), 1)
	local look = Vector3.new(0, math.min(h, 90) * (1 - smooth((t - 0.45) / 0.45)) + 3.1, 0)
	local cf = CFrame.lookAt(site * eye, site * look)
	local since = t - HIT
	if since > 0 and since < 0.5 then
		local a = (1 - since / 0.5) ^ 2 * (shake or 1)
		cf *= CFrame.new(math.sin(since * 71) * 0.16 * a, math.sin(since * 93 + 1) * 0.24 * a, 0)
	end
	return cf, VariantEntrance.FOV
end

local function block(parent: Instance, size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Size = size
	p.Color = color
	p.Transparency = 1
	p.Parent = parent
	return p
end

-- A soft cloud that always faces the camera.
local function cloud(parent: Instance, color: Color3, turn: number): (at: Vector3, size: number, alpha: number) -> ()
	local p = block(parent, Vector3.one * 0.1, color)
	local gui = Instance.new("BillboardGui")
	gui.LightInfluence = 1
	gui.Enabled = false
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.Image = VfxKit.TEX.smoke
	image.ImageColor3 = color
	image.Rotation = turn
	image.Parent = gui
	gui.Parent = p
	return function(at, size, alpha)
		gui.Enabled = alpha < 1
		if alpha < 1 then
			p.CFrame = CFrame.new(at)
			gui.Size = UDim2.fromScale(size, size)
			image.ImageTransparency = alpha
		end
	end
end

-- What one landing throws around: broken slabs, pieces, dust, and the trail left in the air.
local function landing(parent: Instance, at: CFrame, index: number): (t: number) -> ()
	local rng = Random.new(41 + index * 7)
	local lands = VariantEntrance.landsAt(index)
	local moves: { (since: number) -> () } = {}
	local function add(p: Part, set: (since: number, p: Part) -> ())
		table.insert(moves, function(since)
			set(since, p)
		end)
	end
	for i = 1, SLABS do -- the street breaks: slabs stand up around the feet and stay
		local a = (i + rng:NextNumber(-0.3, 0.3)) / SLABS * math.pi * 2
		local r = rng:NextNumber(2.3, 3.9)
		local size = Vector3.new(rng:NextNumber(1.3, 2.6), 0.5, rng:NextNumber(1, 1.9))
		local rest = at * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.12, -r) * CFrame.Angles(math.rad(rng:NextNumber(12, 34)), rng:NextNumber(-0.4, 0.4), rng:NextNumber(-0.12, 0.12))
		add(block(parent, size, ASPHALT[rng:NextInteger(1, 3)]), function(since, p)
			p.Transparency = if since < 0 then 1 else 0
			p.CFrame = rest * CFrame.new(0, -0.9 * (1 - out(since / 0.12)), 0)
		end)
	end
	for _ = 1, CHUNKS do -- pieces fly, fall and lie there
		local a = rng:NextNumber(0, math.pi * 2)
		local v = Vector3.new(math.cos(a) * rng:NextNumber(6, 17), rng:NextNumber(14, 30), math.sin(a) * rng:NextNumber(6, 17))
		local s = rng:NextNumber(0.3, 0.85)
		local spin = Vector3.new(rng:NextNumber(-9, 9), rng:NextNumber(-9, 9), rng:NextNumber(-9, 9))
		local size = Vector3.new(s, s * rng:NextNumber(0.5, 0.9), s * rng:NextNumber(0.7, 1.2))
		local air = 2 * v.Y / G
		add(block(parent, size, ASPHALT[rng:NextInteger(1, 3)]), function(since, p)
			p.Transparency = if since < 0 then 1 else 0
			local k = math.clamp(since, 0, air)
			p.CFrame = at * CFrame.new(v.X * k, 0.2 + v.Y * k - G / 2 * k * k, v.Z * k) * CFrame.Angles(spin.X * k, spin.Y * k, spin.Z * k)
		end)
	end
	for i = 1, PUFFS do -- a low ring of dust that opens, rises a little and thins out
		local a = (i + rng:NextNumber(-0.4, 0.4)) / PUFFS * math.pi * 2
		local far, up, big = rng:NextNumber(5, 14), rng:NextNumber(0.8, 3), rng:NextNumber(5, 9)
		local life = rng:NextNumber(1.2, 2)
		local dir = at:VectorToWorldSpace(Vector3.new(math.cos(a), 0, math.sin(a)))
		local put = cloud(parent, DUST[rng:NextInteger(1, 3)], rng:NextNumber(0, 360))
		table.insert(moves, function(since)
			local u = since / life
			local size = big * (0.35 + 0.9 * out(u))
			put(at.Position + dir * (1.5 + far * out(u * 1.1)) + Vector3.new(0, size * 0.22 + up * u, 0), size, if u < 0 or u >= 1 then 1 else 0.3 + 0.7 * smooth(u))
		end)
	end
	for i = 1, TRAIL do -- the line the fall leaves
		local h = DROP * (i / TRAIL) ^ 1.6 * 0.6 + 4
		local size = rng:NextNumber(4, 6.5)
		local born = lands * (1 - h / DROP) ^ (1 / 1.35)
		local put = cloud(parent, DUST[2], rng:NextNumber(0, 360))
		table.insert(moves, function(since)
			local u = (since + lands - born) / 0.9
			put(at.Position + Vector3.new(0, h + 3 * u, 0), size * (0.6 + 0.7 * u), if u < 0 or u >= 1 then 1 else 0.45 + 0.55 * u)
		end)
	end
	return function(t)
		local since = t - lands
		for _, m in moves do
			m(since)
		end
	end
end

-- Builds everything under `parent`; nothing moves by itself, call set(t).
function VariantEntrance.new(parent: Instance, site: CFrame, list: { Who }): Scene
	local folder = Instance.new("Folder")
	folder.Name = "VariantEntrance"
	local figures: { { posed: RigPreview.Posed, root: BasePart, at: CFrame, index: number } } = {}
	local bits: { (t: number) -> () } = {}
	for i, who in list do
		local at = site * VariantEntrance.spot(i, #list)
		local rig = RigPreview.build(who.palette, at, nil, true, who.rig)
		rig.Parent = folder
		table.insert(figures, { posed = RigPreview.poser(rig, at), root = rig:FindFirstChild("HumanoidRootPart") :: BasePart, at = at, index = i })
		table.insert(bits, landing(folder, at, i))
	end
	folder.Parent = parent
	return {
		set = function(t: number)
			for _, f in figures do
				local lands = VariantEntrance.landsAt(f.index)
				f.root.CFrame = f.at * CFrame.new(0, 3 + VariantEntrance.height(t, f.index), 0)
				f.posed.set(ClipPlayer.sample("entrada", (t - lands + HIT) * 60))
			end
			for _, b in bits do
				b(t)
			end
		end,
		camera = function(t: number, shake: number?)
			return VariantEntrance.camera(site, #list, t, shake)
		end,
		destroy = function()
			folder:Destroy()
		end,
	}
end

return VariantEntrance

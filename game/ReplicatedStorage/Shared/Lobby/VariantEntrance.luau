--!strict
-- The scene that opens a match: tears open in the sky over the city, the variants fly out of them and come at the
-- camera in formation, small news drones around them; they hold the picture for a moment and shoot past.
-- Nothing is recorded: the bodies are posed every frame. Everything is a function of the time `t`, so it can be paused,
-- looked at in edit mode and tested.
--
-- The formation is laid out on the SCREEN, like a comic spread: a slot is a place in the picture (x, y from -1 to 1) and
-- how much of its height the body fills. The depth follows from that, so the same picture closes on any screen.
-- The figures are the match's own variants, each of them once. The small ones behind them (`extra`) are more of the same
-- bodies, only for the test menu's look at the whole formation: they turn away over the city before the end.

local RigPreview = require(script.Parent:WaitForChild("RigPreview"))
local ClipPlayer = require(script.Parent.Parent:WaitForChild("Combat"):WaitForChild("ClipPlayer"))
local VfxKit = require(script.Parent.Parent:WaitForChild("Vfx"):WaitForChild("VfxKit"))

local VariantEntrance = {}

export type Who = { palette: any, rig: string?, look: { string }? }
export type Slot = { x: number, y: number, size: number, head: Vector3, bank: number, pose: string, flip: boolean? }
export type Scene = {
	set: (t: number, aspect: number, calm: boolean?) -> (CFrame, number),
	destroy: () -> (),
}

VariantEntrance.NAME_AT = 2.7 -- the plates with their names
VariantEntrance.LEAVE_AT = 4.7 -- they shoot past the camera
VariantEntrance.DARK_AT = 5.3 -- the picture closes
VariantEntrance.SECONDS = 5.6
VariantEntrance.FOV = 58
VariantEntrance.MAX = 5
local EXTRAS = 9
local PORTAL_AT, PORTAL_STEP, PORTAL_OPEN = 0.3, 0.11, 0.34
local FLIGHT = 1.75 -- from the tear to the slot
local BODY = 5.6 -- studs from the soles to the top of the head

local TEAR = { Color3.fromRGB(122, 142, 30), Color3.fromRGB(196, 210, 74), Color3.fromRGB(240, 243, 196) }
local METAL, DARK, LENS = Color3.fromRGB(98, 104, 106), Color3.fromRGB(38, 42, 44), Color3.fromRGB(176, 44, 40)

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function out(x: number): number -- fast, then settles
	x = 1 - math.clamp(x, 0, 1)
	return 1 - x * x * x
end
VariantEntrance.smooth, VariantEntrance.out = smooth, out

-- Poses of a body lying on the air (torso along the way it flies): arms over the head point forward ------------------

local P = ClipPlayer.pose
local POSES: { [string]: ClipPlayer.Pose } = {
	tuck = P({ -- how each one comes out of the tear
		T = { lean = 6 }, H = { nod = -26 },
		RA = { raise = 128, swing = 24, forward = 0.1 }, LA = { raise = 118, swing = 26, forward = 0.1 },
		RL = { raise = 34, up = 0.5, forward = 0.2 }, LL = { raise = 14, up = 0.25 },
	}),
	fist = P({
		T = { lean = 4, twist = 16 }, H = { nod = -52, turn = -10 },
		RA = { raise = 174, spread = 4, up = 0.35 }, LA = { raise = -16, spread = 15, up = -0.05 },
		RL = { raise = -6, spread = 3 }, LL = { raise = 20, spread = 2, up = 0.45, forward = 0.15 },
	}),
	reach = P({
		T = { lean = 8, twist = 26 }, H = { nod = -48, turn = -16 },
		RA = { raise = 156, spread = -6, up = 0.3, forward = 0.3 }, LA = { raise = 26, spread = 46 },
		RL = { raise = -4, spread = 6 }, LL = { raise = 30, spread = 2, up = 0.5, forward = 0.2 },
	}),
	dive = P({
		T = { lean = 2 }, H = { nod = -50 },
		RA = { raise = -24, spread = 20 }, LA = { raise = -20, spread = 18 },
		RL = { raise = -5, spread = 3 }, LL = { raise = 6, spread = 3, up = 0.15 },
	}),
	both = P({
		T = { lean = 5, twist = -8 }, H = { nod = -50, turn = 6 },
		RA = { raise = 168, spread = 10, up = 0.25 }, LA = { raise = 132, spread = 8, swing = 14, up = 0.15 },
		RL = { raise = -4, spread = 4 }, LL = { raise = 16, spread = 3, up = 0.35 },
	}),
	wide = P({
		T = { lean = -4, twist = -10 }, H = { nod = -44, turn = 8 },
		RA = { raise = 64, spread = 66 }, LA = { raise = 48, spread = 70 },
		RL = { raise = 4, spread = 8 }, LL = { raise = 32, spread = 6, up = 0.45, forward = 0.1 },
	}),
}
VariantEntrance.POSES = POSES

-- The picture ---------------------------------------------------------------------------------------------------------

local function at(x: number, y: number, size: number, head: Vector3, bank: number, pose: string, mirrored: boolean?): Slot
	return { x = x, y = y, size = size, head = head.Unit, bank = math.rad(bank), pose = pose, flip = mirrored }
end
local V3 = Vector3.new

-- Lying down screens. The match's variants, by how many there are; +z comes at the camera.
local LAND: { { Slot } } = {
	{ at(-0.2, -0.1, 0.98, V3(0.72, -0.16, 0.7), 14, "reach") },
	{ at(-0.46, -0.34, 0.95, V3(0.82, -0.08, 0.62), 12, "reach"), at(0.3, 0.34, 0.6, V3(0.42, -0.34, 0.85), -10, "fist") },
	{
		at(-0.5, -0.4, 0.95, V3(0.84, -0.06, 0.6), 12, "reach"), at(0.24, 0.42, 0.58, V3(0.42, -0.34, 0.85), -10, "fist"),
		at(0.34, -0.2, 0.36, V3(0.66, -0.26, 0.74), 10, "both"),
	},
	{
		at(-0.52, -0.42, 0.95, V3(0.84, -0.06, 0.6), 12, "reach"), at(0.2, 0.44, 0.56, V3(0.42, -0.34, 0.85), -10, "fist"),
		at(0.24, -0.2, 0.36, V3(0.66, -0.26, 0.74), 10, "both"), at(0.76, 0.26, 0.32, V3(0.7, -0.1, 0.7), -14, "fist", true),
	},
	{
		at(-0.54, -0.44, 0.95, V3(0.84, -0.06, 0.6), 12, "reach"), at(0.2, 0.46, 0.54, V3(0.42, -0.34, 0.85), -10, "fist"),
		at(0.2, -0.22, 0.34, V3(0.66, -0.26, 0.74), 10, "both"), at(0.76, 0.3, 0.3, V3(0.7, -0.1, 0.7), -14, "fist", true),
		at(-0.02, 0.12, 0.25, V3(0.7, -0.22, 0.7), 8, "dive"),
	},
}
local LAND_FAR: { Slot } = {
	at(-0.66, 0.36, 0.17, V3(0.7, -0.2, 0.7), 10, "wide"), at(-0.84, 0.66, 0.12, V3(0.6, -0.3, 0.7), -8, "fist"),
	at(-0.42, 0.7, 0.13, V3(0.75, -0.25, 0.6), 12, "both"), at(-0.13, 0.52, 0.15, V3(0.7, -0.3, 0.7), -6, "dive", true),
	at(0.86, 0.68, 0.16, V3(0.8, -0.1, 0.6), 10, "fist"), at(0.62, -0.02, 0.13, V3(0.8, -0.2, 0.6), 6, "wide", true),
	at(-0.9, 0.1, 0.14, V3(0.8, -0.12, 0.6), 12, "dive"), at(-0.62, 0.86, 0.08, V3(0.7, -0.35, 0.6), 0, "fist", true),
	at(-0.02, 0.84, 0.09, V3(0.7, -0.35, 0.6), 8, "wide"),
}
-- Standing screens (phone in portrait): a column, clear of the plates at the bottom.
local PORT: { { Slot } } = {
	{ at(-0.02, 0.06, 0.4, V3(0.5, -0.26, 0.85), 14, "reach") },
	{ at(-0.3, -0.12, 0.38, V3(0.62, -0.1, 0.8), 12, "reach"), at(0.18, 0.42, 0.3, V3(0.42, -0.34, 0.85), -10, "fist") },
	{
		at(-0.32, -0.16, 0.38, V3(0.62, -0.1, 0.8), 12, "reach"), at(0.1, 0.48, 0.3, V3(0.42, -0.34, 0.85), -10, "fist"),
		at(0.4, 0.14, 0.19, V3(0.6, -0.26, 0.76), 10, "both"),
	},
	{
		at(-0.32, -0.18, 0.37, V3(0.62, -0.1, 0.8), 12, "reach"), at(0.08, 0.5, 0.29, V3(0.42, -0.34, 0.85), -10, "fist"),
		at(0.44, 0.16, 0.19, V3(0.6, -0.26, 0.76), 10, "both"), at(-0.4, 0.22, 0.16, V3(0.66, -0.2, 0.72), -10, "fist", true),
	},
	{
		at(-0.34, -0.2, 0.36, V3(0.62, -0.1, 0.8), 12, "reach"), at(0.08, 0.52, 0.28, V3(0.42, -0.34, 0.85), -10, "fist"),
		at(0.46, 0.18, 0.18, V3(0.6, -0.26, 0.76), 10, "both"), at(-0.42, 0.24, 0.16, V3(0.66, -0.2, 0.72), -10, "fist", true),
		at(0.56, -0.08, 0.14, V3(0.7, -0.22, 0.7), 8, "dive"),
	},
}
local PORT_FAR: { Slot } = {
	at(-0.74, 0.44, 0.08, V3(0.7, -0.2, 0.7), 10, "wide"), at(-0.8, 0.72, 0.06, V3(0.6, -0.3, 0.7), -8, "fist"),
	at(-0.38, 0.8, 0.065, V3(0.75, -0.25, 0.6), 12, "both"), at(0.74, 0.8, 0.07, V3(0.7, -0.3, 0.7), -6, "dive", true),
	at(0.84, 0.44, 0.08, V3(0.8, -0.1, 0.6), 10, "fist"), at(0.06, 0.22, 0.06, V3(0.8, -0.2, 0.6), 6, "wide", true),
	at(-0.84, 0.06, 0.07, V3(0.8, -0.12, 0.6), 12, "dive"), at(-0.5, 0.94, 0.045, V3(0.7, -0.35, 0.6), 0, "fist", true),
	at(0.3, 0.9, 0.05, V3(0.7, -0.35, 0.6), 8, "wide"),
}
-- Where the tears are in the first picture (screen place) and how far.
local TEARS = {
	{ -0.74, 0.6, 170 }, { -0.4, 0.36, 200 }, { -0.9, 0.2, 180 }, { -0.2, 0.62, 230 },
	{ -0.6, 0.1, 215 }, { -0.44, 0.84, 240 }, { -0.88, 0.88, 240 }, { 0.08, 0.86, 270 },
}
local DRONES = {
	{ 0.62, 0.86, 46 }, { -0.2, -0.62, 30 }, { 0.9, -0.44, 34 }, { -0.94, -0.06, 40 }, { 0.5, 0.06, 74 }, { -0.36, 0.3, 80 },
}

function VariantEntrance.slots(n: number, extras: number, portrait: boolean): { Slot }
	local list = table.clone((if portrait then PORT else LAND)[math.clamp(n, 1, VariantEntrance.MAX)])
	local far = if portrait then PORT_FAR else LAND_FAR
	for i = 1, math.min(extras, #far) do
		table.insert(list, far[i])
	end
	return list
end

-- How far a body must be to fill `size` of the picture's height.
function VariantEntrance.depth(size: number): number
	return BODY / (size * 2 * math.tan(math.rad(VariantEntrance.FOV) / 2))
end

local function onScreen(x: number, y: number, depth: number, aspect: number): Vector3
	local tan = math.tan(math.rad(VariantEntrance.FOV) / 2)
	return Vector3.new(x * tan * aspect * depth, y * tan * depth, -depth)
end

-- The camera backs away in front of them, slower and slower, with a small roll. `site` = where it starts; it looks
-- along the site's look, a little up, so the skyline stays in the lower part of the picture.
function VariantEntrance.camera(site: CFrame, t: number, calm: boolean?): CFrame
	local back = 74 * out(t / 6.5)
	local roll = math.rad(3.2) * (0.5 - smooth(t / VariantEntrance.SECONDS))
	local cf = site * CFrame.new(0, 7 * smooth(t / 5), back) * CFrame.Angles(math.rad(5.5), 0, 0) * CFrame.Angles(0, 0, roll)
	local since = t - VariantEntrance.LEAVE_AT - 0.34 -- the wind of the ones that pass
	if not calm and since > 0 and since < 0.6 then
		local a = (1 - since / 0.6) ^ 2 * smooth(since / 0.06)
		cf *= CFrame.Angles(math.sin(since * 61) * 0.007 * a, math.sin(since * 47 + 1) * 0.006 * a, math.sin(since * 39) * 0.008 * a)
	end
	return cf
end

function VariantEntrance.startsAt(i: number): number
	return PORTAL_AT + ((i - 1) % #TEARS) * PORTAL_STEP + PORTAL_OPEN * 0.6 + math.floor((i - 1) / #TEARS) * 0.24
end

-- Where body `i` is in the camera's space at `t`, how it lies, and how far its pose has opened (0 to 1).
function VariantEntrance.place(slot: Slot, i: number, extra: boolean, t: number, from: Vector3, aspect: number): (CFrame, number)
	local u = math.clamp((t - VariantEntrance.startsAt(i)) / FLIGHT, 0, 1)
	-- a quick start, a long arrival; the nearness (1 / depth) is what moves evenly
	local e = 0.55 * out(u) + 0.45 * smooth(u)
	local tan = math.tan(math.rad(VariantEntrance.FOV) / 2)
	local d0, d1 = math.max(-from.Z, 1), VariantEntrance.depth(slot.size)
	local depth = 1 / (1 / d0 + (1 / d1 - 1 / d0) * e ^ 1.7)
	local x0, y0 = from.X / (tan * aspect * d0), from.Y / (tan * d0)
	local arc = math.sin(e * math.pi) * 0.1
	local x, y = x0 + (slot.x - x0) * e, y0 + (slot.y - y0) * e + arc
	-- held: it still flies, a slow drift that never repeats at the same moment as the others
	local hold = smooth((u - 0.7) / 0.3)
	x += math.sin(t * 1.15 + i * 2.1) * 0.012 * hold
	y += math.sin(t * 1.5 + i * 1.3) * 0.016 * hold
	local p = onScreen(x, y, depth, aspect)
	local head = slot.head
	local go = math.clamp((t - VariantEntrance.LEAVE_AT - ((i * 0.37) % 0.22)) / 0.95, 0, 1)
	if go > 0 then
		if extra then -- turns away and dives over the city
			head = head:Lerp(Vector3.new(if slot.x < 0 then -0.8 else 0.9, -0.42, -0.2), smooth(go * 1.4)).Unit
			p += head * (depth * 0.9 * go * go)
		else
			p += head * ((depth + 26) * 1.5 * go ^ 2.2)
		end
	end
	local bank = slot.bank * (1 + 0.9 * math.sin(e * math.pi)) + math.sin(t * 1.3 + i) * 0.035 * hold
	local lie = math.rad(66) + math.rad(6) * go
	-- the body turns about its middle, not about the feet
	return CFrame.new(p) * CFrame.lookAt(Vector3.zero, head) * CFrame.Angles(0, 0, bank) * CFrame.Angles(-lie, 0, 0), smooth((u - 0.12) / 0.75)
end

-- Pieces --------------------------------------------------------------------------------------------------------------

local function block(parent: Instance, size: Vector3, color: Color3, neon: boolean?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Size = size
	p.Color = color
	p.Parent = parent
	return p
end

-- A tear in the sky: a ragged, lopsided splash of light with a pale middle and drops around it. It grows from nothing,
-- trembles a little and closes.
local function tear(parent: Instance, place: CFrame, index: number): (t: number, calm: boolean?) -> ()
	local rng = Random.new(90 + index * 13)
	local opens = PORTAL_AT + (index - 1) * PORTAL_STEP
	local big = rng:NextNumber(17, 24)
	local blades: { { part: Part, cf: CFrame, long: number, wide: number, seed: number, late: number, out: number } } = {}
	local lean, tall = rng:NextNumber(0, math.pi), rng:NextNumber(0.62, 0.86) -- narrower one way: no two alike, none round
	local wave2, wave3 = rng:NextNumber(0, 6), rng:NextNumber(0, 6)
	for layer, count in { 11, 9, 5 } do
		local reach = ({ 1, 0.7, 0.42 })[layer]
		for k = 1, count do
			local a = (k + rng:NextNumber(-0.32, 0.32)) / count * math.pi * 2
			-- the edge follows slow waves plus a jag of its own: a splash, not a sun or a cog
			local edge = 0.72 + 0.2 * math.sin(a * 2 + wave2) + 0.13 * math.sin(a * 3 + wave3) + rng:NextNumber(-0.14, 0.2)
			edge *= math.sqrt((math.cos(a - lean) * tall) ^ 2 + math.sin(a - lean) ^ 2)
			local long = big * reach * edge
			local wide = big * reach * rng:NextNumber(0.34, 0.62)
			local part = block(parent, Vector3.one * 0.1, TEAR[layer], true)
			part.Transparency = 1
			table.insert(blades, {
				part = part, long = long, wide = wide, seed = rng:NextNumber(0, 6), late = rng:NextNumber(0, 0.1), out = 0.42,
				cf = place * CFrame.new(0, 0, layer * 0.35) * CFrame.Angles(0, 0, a + rng:NextNumber(-0.3, 0.3)),
			})
		end
	end
	for _ = 1, 7 do -- drops thrown off it
		local a, s = rng:NextNumber(0, math.pi * 2), big * rng:NextNumber(0.05, 0.13)
		local part = block(parent, Vector3.one * 0.1, TEAR[rng:NextInteger(1, 2)], true)
		part.Transparency = 1
		table.insert(blades, {
			part = part, long = s, wide = s * rng:NextNumber(0.7, 1.5), seed = rng:NextNumber(0, 6), late = rng:NextNumber(0.05, 0.16),
			out = big * rng:NextNumber(0.86, 1.3) / s, cf = place * CFrame.Angles(0, 0, a),
		})
	end
	local halo = block(parent, Vector3.one * 0.1, TEAR[2])
	halo.Transparency = 1
	halo.CFrame = place * CFrame.new(0, 0, -0.6)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(big * 5.4, big * 5.4)
	gui.LightInfluence = 0
	local glow = Instance.new("ImageLabel")
	glow.BackgroundTransparency = 1
	glow.Size = UDim2.fromScale(1, 1)
	glow.Image = VfxKit.TEX.glow
	glow.ImageColor3 = TEAR[2]
	glow.ImageTransparency = 1
	glow.Parent = gui
	gui.Parent = halo
	return function(t, calm)
		local since = t - opens
		local shut = smooth((t - VariantEntrance.LEAVE_AT + 0.5) / 0.6)
		local life = if since <= 0 then 0 else 1 - shut
		glow.ImageTransparency = 1 - 0.5 * out(since / PORTAL_OPEN) * life
		for _, b in blades do
			local g = out((since - b.late) / PORTAL_OPEN) * life
			if g <= 0.01 then
				b.part.Transparency = 1
				continue
			end
			local shake = if calm then 0 else math.sin(t * 9 + b.seed) * 0.07 + math.sin(t * 5.3 + b.seed * 2.7) * 0.06
			local long, wide = b.long * g * (1 + shake), b.wide * g * (1 - shake * 0.6)
			b.part.Transparency = 0
			b.part.Size = Vector3.new(math.max(long, 0.05), math.max(wide, 0.05), 0.3)
			b.part.CFrame = b.cf * CFrame.new(long * b.out, 0, 0)
		end
	end
end

-- A news drone: a small square camera with four arms and one red lamp. It hovers and looks at the middle of them.
local function drone(parent: Instance): (cf: CFrame) -> ()
	local bits: { { p: Part, rel: CFrame } } = {}
	local function add(size: Vector3, color: Color3, rel: CFrame, neon: boolean?)
		table.insert(bits, { p = block(parent, size, color, neon), rel = rel })
	end
	add(Vector3.new(1.1, 0.7, 1.3), METAL, CFrame.identity)
	add(Vector3.new(0.8, 0.24, 0.9), DARK, CFrame.new(0, 0.44, 0.06))
	add(Vector3.new(0.52, 0.52, 0.3), DARK, CFrame.new(0, -0.02, -0.76))
	add(Vector3.new(0.24, 0.24, 0.1), LENS, CFrame.new(0, -0.02, -0.94), true)
	for _, s in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		add(Vector3.new(1.05, 0.12, 0.14), METAL, CFrame.new(s[1] * 0.86, 0.22, s[2] * 0.62) * CFrame.Angles(0, math.rad(-36 * s[1] * s[2]), 0))
		add(Vector3.new(0.92, 0.06, 0.2), DARK, CFrame.new(s[1] * 1.26, 0.36, s[2] * 0.92) * CFrame.Angles(0, s[1] * 0.7 + s[2], 0))
	end
	return function(cf)
		for _, b in bits do
			b.p.CFrame = cf * b.rel
		end
	end
end

-- Builds everything under `parent`; nothing moves by itself, call set(t, aspect): it returns the camera and its field of
-- view. `site`: a place in the air, over the roofs. `crowd`: who the small ones behind are, nil = nobody (a match);
-- `extras`: how many of them (fewer on weak phones).
function VariantEntrance.new(parent: Instance, site: CFrame, list: { Who }, crowd: { Who }?, extras: number?): Scene
	local folder = Instance.new("Folder")
	folder.Name = "VariantEntrance"
	local n = math.min(#list, VariantEntrance.MAX)
	local more = if crowd and #crowd > 0 then math.clamp(extras or EXTRAS, 0, EXTRAS) else 0
	local bodies: { { posed: RigPreview.Posed, root: BasePart, away: boolean } } = {}
	for i = 1, n + more do
		local who = if i <= n then list[i] else (crowd :: { Who })[(i - n - 1) % #(crowd :: { Who }) + 1]
		local rig = RigPreview.build(who.palette, site, who.look, true, who.rig)
		rig.Name = if i <= n then `Variant{i}` else `Far{i - n}`
		rig.Parent = folder
		table.insert(bodies, { posed = RigPreview.poser(rig, site), root = rig:FindFirstChild("HumanoidRootPart") :: BasePart, away = false })
	end
	-- the tears hang in the world where the first picture has them (laid out for a wide screen; a tall one squeezes them in)
	local tears: { (t: number, calm: boolean?) -> () } = {}
	local spots: { Vector3 } = {}
	local first = VariantEntrance.camera(site, 0, true)
	local laidOut = 0
	local function layTears(aspect: number)
		laidOut = aspect
		local old = folder:FindFirstChild("Tears")
		if old then
			old:Destroy()
		end
		table.clear(tears)
		local holder = Instance.new("Model")
		holder.Name = "Tears"
		for i, spot in TEARS do
			local p = first * onScreen(spot[1], spot[2], spot[3], math.max(aspect, 0.62))
			spots[i] = p
			table.insert(tears, tear(holder, CFrame.lookAt(p, p - first.LookVector) * CFrame.Angles(0, math.pi, 0), i))
		end
		holder.Parent = folder
	end
	local drones: { (cf: CFrame) -> () } = {}
	local cams = Instance.new("Model")
	cams.Name = "Drones"
	for _ in DRONES do
		table.insert(drones, drone(cams))
	end
	cams.Parent = folder
	-- the wind: thin streaks that run past the camera
	local streaks: { { p: Part, x: number, y: number, late: number, long: number } } = {}
	local wind = Random.new(17)
	for _ = 1, 16 do
		local long = wind:NextNumber(7, 16)
		local p = block(folder, Vector3.new(0.07, 0.07, long), Color3.fromRGB(226, 234, 240))
		local a = wind:NextNumber(0, math.pi * 2)
		table.insert(streaks, { p = p, x = math.cos(a) * wind:NextNumber(9, 24), y = math.sin(a) * wind:NextNumber(6, 15), late = wind:NextNumber(0, 1), long = long })
	end
	-- a soft light that travels with the camera, so the faces read at night too
	local lamp = block(folder, Vector3.one * 0.2, METAL)
	lamp.Transparency = 1
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 244, 226)
	light.Range = 40
	light.Brightness = 0.9
	light.Shadows = false
	light.Parent = lamp
	folder.Parent = parent
	return {
		set = function(t, aspect, calm)
			local portrait = aspect < 1
			if math.abs(aspect - laidOut) > 0.05 then
				layTears(aspect)
			end
			local cam = VariantEntrance.camera(site, t, calm)
			local slots = VariantEntrance.slots(n, more, portrait)
			for i, b in bodies do
				local slot = slots[i]
				if t < VariantEntrance.startsAt(i) then
					if not b.away then -- behind the camera until its turn
						b.away = true
						b.root.CFrame = site * CFrame.new(0, 0, 400)
						b.posed.set(POSES.tuck)
					end
				else
					b.away = false
					local from = cam:PointToObjectSpace(spots[(i - 1) % #spots + 1])
					local cf, open = VariantEntrance.place(slot, i, i > n, t, from, aspect)
					b.root.CFrame = cam * cf
					local pose = POSES[slot.pose]
					if slot.flip then
						pose = ClipPlayer.mirror(pose)
					end
					local tuck = if i % 2 == 0 then ClipPlayer.mirror(POSES.tuck) else POSES.tuck
					b.posed.set(ClipPlayer.lerp(tuck, pose, open))
				end
			end
			for _, set in tears do
				set(t, calm)
			end
			for i, set in drones do
				local d = DRONES[i]
				local p = onScreen(d[1] + math.sin(t * 0.8 + i * 2) * 0.02, d[2] + math.sin(t * 1.1 + i) * 0.025, d[3], aspect)
				local arrive = 1 - out((t - 0.5 - i * 0.12) / 1.4)
				p += Vector3.new((if d[1] < 0 then -1 else 1) * 30 * arrive, 14 * arrive, 0)
				set(cam * CFrame.lookAt(p, Vector3.new(0, 0, -34)) * CFrame.Angles(0, 0, math.sin(t * 1.4 + i) * 0.08))
			end
			local gust = 0.55 + 0.9 * smooth((t - VariantEntrance.LEAVE_AT) / 0.5)
			for _, s in streaks do
				local run = (t * 0.75 + s.late) % 1
				s.p.CFrame = cam * CFrame.new(s.x, s.y, -110 + 130 * run)
				s.p.Transparency = 1 - 0.34 * gust * math.sin(run * math.pi)
			end
			lamp.CFrame = cam * CFrame.new(-2, 3, -1)
			return cam, VariantEntrance.FOV
		end,
		destroy = function()
			folder:Destroy()
		end,
	}
end

return VariantEntrance

--!strict
-- The people of the city: voxel figures on the six R6 blocks (PedModel, ten looks in four sets of colours) and how
-- they move. Both come from ui/mockups/carro/pedestre.js and keep its numbers. Each limb is one anchored part with the
-- others welded to it, so whoever moves a figure moves six parts. A figure's root is 3 studs above the ground (FEET).
-- Used by the people on the street, the drivers and the civilian on a rooftop (server).

local ClipPlayer = require(script.Parent.Parent:WaitForChild("Combat"):WaitForChild("ClipPlayer"))
local PedModel = require(script.Parent:WaitForChild("PedModel"))

local PedKit = {}

PedKit.FEET = 3
PedKit.ORDER = { "Torso", "Head", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
local INDEX = { T = 1, H = 2, LA = 3, RA = 4, LL = 5, RL = 6 }

export type Look = { model: number, paint: number }
export type Frames = { CFrame } -- in PedKit.ORDER
export type Figure = {
	model: Model,
	look: Look,
	level: string, -- "near" (all the blocks) | "far" (about fifteen) | "rider" (far, with a face: seen through a window)
	roots: { [number]: BasePart }, -- by limb; a figure without legs has none for them
	offsets: { [number]: CFrame }, -- of each root from its R6 block
	parts: { BasePart },
	colors: { number }, -- of each part, into the look's paints (0 = the phone)
	phone: { BasePart },
	phoneShown: boolean,
	alpha: number,
}
type Block = { limb: number, size: Vector3, at: Vector3, paint: number, far: boolean, bag: boolean }

local blocks: { { Block } } = {}
local paints: { { { Color3 } } } = {}

local function blocksOf(model: number): { Block }
	if blocks[model] == nil then
		local list: { Block } = {}
		for line in PedModel.looks[model].blocks:gmatch("[^\n]+") do
			local w = line:split(" ")
			local n = {}
			for i = 2, 8 do
				n[i] = tonumber(w[i]) :: number
			end
			table.insert(list, {
				limb = INDEX[w[1]], size = Vector3.new(n[2], n[3], n[4]), at = Vector3.new(n[5], n[6], n[7]), paint = n[8],
				far = table.find(w, "f", 9) ~= nil, bag = table.find(w, "b", 9) ~= nil,
			})
		end
		blocks[model] = list
		paints[model] = {}
		for i, set in PedModel.looks[model].paints do
			local colors = {}
			for _, hex in set:split(" ") do
				table.insert(colors, Color3.fromHex(hex))
			end
			paints[model][i] = colors
		end
	end
	return blocks[model]
end

function PedKit.randomLook(rng: Random): Look
	return { model = rng:NextInteger(1, #PedModel.looks), paint = rng:NextInteger(1, 4) }
end

-- The same person every time for the same id (the driver of a car).
function PedKit.lookOf(id: string): Look
	local seed = 7
	for i = 1, #id do
		seed = (seed * 31 + id:byte(i)) % 1000003
	end
	return PedKit.randomLook(Random.new(seed))
end

-- Figures ---------------------------------------------------------------------------------------------

local PHONE = {
	{ size = Vector3.new(0.36, 0.1, 0.7), up = 0, color = Color3.fromRGB(27, 28, 31) },
	{ size = Vector3.new(0.3, 0.02, 0.6), up = 0.055, color = Color3.fromRGB(76, 106, 128) },
}
local PHONE_AT = CFrame.new(-0.1, -1.06, -0.18) * CFrame.Angles(math.pi / 2, 0, 0)

local function block(size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Massless = true
	return p
end

-- `seated`: a driver, without legs, phone or what they carry (none of it is seen through the windows).
-- `pace` is called every few parts, for whoever builds a little per frame.
function PedKit.build(look: Look, level: string, seated: boolean?, pace: (() -> ())?): Figure
	local model = Instance.new("Model")
	model.Name = "Pedestrian"
	local fig: Figure = {
		model = model, look = look, level = level, roots = {}, offsets = {}, parts = {}, colors = {}, phone = {},
		phoneShown = false, alpha = 1,
	}
	local list = blocksOf(look.model)
	local palette = paints[look.model][look.paint]
	local function add(p: Part, limb: number, at: CFrame, paint: number)
		local root = fig.roots[limb]
		if root == nil then
			fig.roots[limb], fig.offsets[limb] = p, at
			p.Name = PedKit.ORDER[limb]
			p.Anchored = true
			p.CastShadow = true
		else
			p.Name = "Detail"
			local weld = Instance.new("Weld")
			weld.Part0 = root
			weld.Part1 = p
			weld.C0 = fig.offsets[limb]:ToObjectSpace(at)
			p.CFrame = root.CFrame * weld.C0
			weld.Parent = p
		end
		p.Parent = model
		table.insert(fig.parts, p)
		table.insert(fig.colors, paint)
		if pace and #fig.parts % 6 == 0 then
			pace()
		end
	end
	for _, b in list do
		if (b.far or level == "near" or (level == "rider" and b.limb == INDEX.H and b.size.Magnitude < 0.36)) and not (seated and (b.limb >= 5 or b.bag)) then
			add(block(b.size, palette[b.paint]), b.limb, CFrame.new(b.at), b.paint)
		end
	end
	if level == "near" and not seated then
		for _, d in PHONE do
			local p = block(d.size, d.color)
			p.Transparency = 1
			add(p, INDEX.RA, PHONE_AT * CFrame.new(0, d.up, 0), 0)
			table.insert(fig.phone, p)
		end
	end
	model.PrimaryPart = fig.roots[1]
	return fig
end

-- Another set of colours of the same look.
function PedKit.dress(fig: Figure, paint: number)
	if fig.look.paint == paint then
		return
	end
	fig.look = { model = fig.look.model, paint = paint }
	local palette = paints[fig.look.model][paint]
	for i, p in fig.parts do
		if fig.colors[i] > 0 then
			p.Color = palette[fig.colors[i]]
		end
	end
end

function PedKit.showPhone(fig: Figure, on: boolean)
	if fig.phoneShown ~= on then
		fig.phoneShown = on
		for _, p in fig.phone do
			p.Transparency = if on then 1 - fig.alpha else 1
		end
	end
end

function PedKit.fade(fig: Figure, alpha: number)
	if fig.alpha == alpha then
		return
	end
	fig.alpha = alpha
	for i, p in fig.parts do
		p.Transparency = if fig.colors[i] == 0 and not fig.phoneShown then 1 else 1 - alpha
	end
end

-- Adds the figure's parts and their places to the lists of a BulkMoveTo.
function PedKit.move(fig: Figure, root: CFrame, frames: Frames, parts: { BasePart }, cframes: { CFrame })
	for limb, p in fig.roots do
		table.insert(parts, p)
		table.insert(cframes, root * frames[limb] * fig.offsets[limb])
	end
end

-- A figure somebody else built (the civilian the server puts on a rooftop), so that this machine can move it.
function PedKit.adopt(model: Model, look: Look): Figure?
	local fig: Figure = {
		model = model, look = look, level = "near", roots = {}, offsets = {}, parts = {}, colors = {}, phone = {}, phoneShown = false, alpha = 1,
	}
	for _, b in blocksOf(look.model) do
		if fig.roots[b.limb] == nil then
			local p = model:FindFirstChild(PedKit.ORDER[b.limb])
			if p == nil or not p:IsA("BasePart") then
				return nil -- still arriving
			end
			fig.roots[b.limb], fig.offsets[b.limb] = p, CFrame.new(b.at)
		end
	end
	return fig
end

-- How they move -----------------------------------------------------------------------------------------
-- Every pose gives the six blocks from the figure's root. Legs go from the hip to a foot that stays where it was put
-- while it carries the weight: no skating.

type Hand = { number } -- swing forward, out, bend: how far the fist comes up in front
type Body = { x: number?, y: number, lean: number, yaw: number, roll: number }

local HAND = 1.5
local GROUND = CFrame.new(0, -PedKit.FEET, 0)
local DOWN = Vector3.new(0, -1, 0)

-- The shortest turn from one direction to another.
local function between(a: Vector3, b: Vector3): CFrame
	local axis = a:Cross(b)
	if axis.Magnitude < 1e-5 then
		return if a:Dot(b) > 0 then CFrame.identity else CFrame.Angles(math.pi, 0, 0)
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(a:Dot(b), -1, 1)))
end

local function limb(anchor: Vector3, tip: Vector3, base: CFrame): CFrame
	local dir = (tip - anchor).Unit
	return CFrame.new(tip - dir) * between(base:VectorToWorldSpace(DOWN), dir) * base
end

local function rig(body: Body, hands: { Hand }, feet: { Vector3 }, turn: number, nod: number): Frames
	local rad = math.rad
	local q = CFrame.fromOrientation(rad(-body.lean), rad(body.yaw), rad(-body.roll))
	local t = CFrame.new(body.x or 0, body.y, 0) * q
	local pelvis = CFrame.fromOrientation(rad(-body.lean * 0.35), rad(-body.yaw * 0.5), 0)
	local out: Frames = { t }
	local head = q:Lerp(CFrame.identity, 0.75) * CFrame.fromOrientation(rad(nod), rad(turn), 0)
	out[2] = CFrame.new(t * Vector3.new(0, 1, 0)) * head * CFrame.new(0, 0.5, 0)
	for k = 1, 2 do
		local s = if k == 1 then -1 else 1
		local swing, wide, bend = rad(hands[k][1]), rad(hands[k][2]), hands[k][3]
		local dir = Vector3.new(s * math.sin(wide), -math.cos(wide) * math.cos(swing), -math.cos(wide) * math.sin(swing))
		local shoulder = Vector3.new(s * 1.5, 0.5 - bend * 0.5, -bend * 0.35)
		out[2 + k] = limb(t * shoulder, t * (shoulder + dir * HAND), q)
		local foot, hip = feet[k], t * Vector3.new(s * 0.5, -1, 0)
		local leg = limb(hip, foot, pelvis)
		for _ = 1, 2 do -- the lowest corner of the sole on the ground
			local at = Vector3.new(foot.X, foot.Y + 0.5 * (math.abs(leg.RightVector.Y) + math.abs(leg.LookVector.Y)), foot.Z)
			leg = limb(hip, at, pelvis)
		end
		out[4 + k] = leg
	end
	for i = 1, 6 do
		out[i] = GROUND * out[i]
	end
	return out
end

-- One foot through a step: on the ground for `duty` of the cycle, then through the air. Height and place ahead.
local function foot(phase: number, duty: number, half: number, lift: number): (number, number)
	phase %= 1
	if phase < duty then
		return 0, half - 2 * half * phase / duty
	end
	local s = (phase - duty) / (1 - duty)
	local v = 2 * half * (1 - duty) / duty -- leaves and lands at the speed of the ground
	local s2, s3 = s * s, s * s * s
	local z = (2 * s3 - 3 * s2 + 1) * -half + (s3 - 2 * s2 + s) * -v + (-2 * s3 + 3 * s2) * half + (s3 - s2) * -v
	return lift * math.sin(math.pi * s) ^ 2, z
end

local WALK = { speed = 5.2, cycle = 0.86, duty = 0.58 }
local RUN = { speed = 16, cycle = 0.52, duty = 0.34 }

local function walk(phase: number, phone: boolean): Frames
	local half, w = WALK.speed * WALK.cycle * WALK.duty / 2, 2 * math.pi * phase
	local ly, lz = foot(phase, WALK.duty, half, 0.3)
	local ry, rz = foot(phase + 0.5, WALK.duty, half, 0.3)
	local swing = 20 * math.cos(w)
	return rig(
		{ y = 2.93 + 0.045 * math.cos(2 * w - 1.9), lean = 3, yaw = 5 * math.cos(w), roll = 1.6 * math.sin(w) },
		{ { 4 - swing, 4, 0.12 }, if phone then { 98, -16, 0.75 } else { 4 + swing, 4, 0.12 } },
		{ Vector3.new(-0.46, ly, -lz), Vector3.new(0.46, ry, -rz) },
		if phone then -4 else -2 * math.cos(w), if phone then -16 else 0
	)
end

local function run(phase: number): Frames
	local half, w = RUN.speed * RUN.cycle * RUN.duty / 2, 2 * math.pi * phase
	local ly, lz = foot(phase, RUN.duty, half, 1.15)
	local ry, rz = foot(phase + 0.5, RUN.duty, half, 1.15)
	local swing = 46 * math.cos(w)
	return rig(
		{ y = 2.86 - 0.13 * math.cos(2 * w - 2.3), lean = 15, yaw = 9 * math.cos(w), roll = 2 * math.sin(w) },
		{ { 38 - swing, 6, 0.75 }, { 38 + swing, 6, 0.75 } },
		{ Vector3.new(-0.4, ly, -lz), Vector3.new(0.4, ry, -rz) },
		-3 * math.cos(w), 6
	)
end

local STEPS = 52 -- frames of a cycle, solved once
local baked: { [string]: { Frames } } = {}

-- The frames of a step after walking `distance` studs: the feet follow the ground at any speed. Shared, do not change.
function PedKit.step(kind: string, distance: number): Frames
	local list = baked[kind]
	if list == nil then
		list = {}
		for i = 0, STEPS - 1 do
			list[i + 1] = if kind == "run" then run(i / STEPS) else walk(i / STEPS, kind == "text")
		end
		baked[kind] = list
	end
	local stride = if kind == "run" then RUN.speed * RUN.cycle else WALK.speed * WALK.cycle
	return list[math.floor(distance / stride % 1 * STEPS) % STEPS + 1]
end

-- Standing, for the ones far away: only the breath, solved once.
local BREATHS = 24
function PedKit.idle(t: number, off: number, phone: boolean): Frames
	local kind = if phone then "idlePhone" else "idle"
	local list = baked[kind]
	local period = 2 * math.pi / 1.5
	if list == nil then
		list = {}
		for i = 1, BREATHS do
			list[i] = PedKit.stand(i / BREATHS * period, 0, phone)
		end
		baked[kind] = list
	end
	return list[math.floor((t / period + off) % 1 * BREATHS) % BREATHS + 1]
end

-- `off` 0..1: people standing next to each other do not breathe together.
function PedKit.stand(t: number, off: number, phone: boolean): Frames
	local b, w = math.sin(t * 1.5 + off * 7), math.sin(t * 0.37 + off * 11)
	local k = math.clamp(math.abs(w) * 2, 0, 1)
	return rig(
		{ x = 0.06 * w, y = 2.985 + 0.012 * b, lean = 0.6 + 0.5 * b, yaw = 3 * w, roll = 0.9 * w },
		{ { 4 + 1.5 * b, 5, 0.1 }, if phone then { 100 + b, -16, 0.75 } else { 5 - 1.5 * b, 5, 0.1 } },
		{ Vector3.new(-0.52, 0, 0.08), Vector3.new(0.55, 0, -0.14) },
		if phone then -5 else 16 * math.sin(t * 0.29 + off * 5) * k * k * (3 - 2 * k), if phone then -18 + b else 1.5 * b
	)
end

-- Calling for help from a rooftop: both arms up, crossing over the head, looking down at the street.
function PedKit.call(t: number): Frames
	local w, b = math.sin(t * 5.2), math.sin(t * 2.6)
	return rig(
		{ x = 0.08 * b, y = 2.95 + 0.03 * w, lean = 4, yaw = 4 * b, roll = 2 * b },
		{ { 168, 14 + 17 * w, 0.1 }, { 168, 14 + 17 * w, 0.1 } },
		{ Vector3.new(-0.56, 0, 0.1), Vector3.new(0.58, 0, -0.16) },
		14 * b, -10
	)
end

-- A fighter's pose (ClipPlayer.Pose: DrivePose.seated, for example) on this figure.
function PedKit.fromPose(root: CFrame, pose: ClipPlayer.Pose, out: Frames)
	local function at(joint: CFrame, part: string): CFrame
		return joint * CFrame.new(-ClipPlayer.PIVOT[part])
	end
	local torso = root * pose.T
	out[1] = torso
	out[2] = torso * pose.H * CFrame.new(0, 0.5, 0)
	out[3] = at(torso * pose.LA, "LA")
	out[4] = at(torso * pose.RA, "RA")
	out[5] = at(root * pose.LL, "LL")
	out[6] = at(root * pose.RL, "RL")
end

-- Struck down: thrown back off the feet, lands lying, slides to a stop. Off a rooftop (`drop` studs), the fall goes on
-- to whatever is below.
PedKit.HIT = { up = 15, back = 24, gravity = 62 }
PedKit.AIR = 2 * PedKit.HIT.up / PedKit.HIT.gravity + 0.23
PedKit.LEDGE = 2 -- a smaller drop is only the kerb
local SLIDE = PedKit.HIT.back * 0.55 * 0.28
PedKit.REACH = PedKit.HIT.back * PedKit.AIR + SLIDE

-- Seconds until the body is on the ground.
function PedKit.air(drop: number): number
	local H = PedKit.HIT
	if drop <= PedKit.LEDGE then
		return PedKit.AIR
	end
	return (H.up + math.sqrt(H.up * H.up + 2 * H.gravity * (2.39 + drop))) / H.gravity
end

-- How far back the body is after `t` seconds.
function PedKit.thrown(t: number, drop: number): number
	if drop > PedKit.LEDGE then
		return PedKit.REACH * (1 - math.exp(-t * PedKit.HIT.back / PedKit.REACH))
	end
	return PedKit.HIT.back * math.min(t, PedKit.AIR) + SLIDE * (1 - math.exp(-math.max(t - PedKit.AIR, 0) / 0.28))
end

-- From where they stood, facing the blow. `far`: 1 = the full throw, less when a wall is in the way.
function PedKit.hit(t: number, far: number, drop: number): Frames
	local H, air = PedKit.HIT, PedKit.air(drop)
	local a, s = math.clamp(t / air, 0, 1), math.max(t - air, 0)
	local settle = math.clamp(s / 0.35, 0, 1)
	settle = settle * settle * (3 - 2 * settle)
	local floor = 0.56 - (if drop > PedKit.LEDGE then drop else drop * a)
	local up = if t < air then 2.95 + H.up * t - H.gravity * t * t / 2 else -math.huge
	local turn = math.rad(92) * (1 - (1 - a) ^ 1.5)
	local drag = math.sin(math.pi * math.clamp(t / (air * 1.25), 0, 1)) -- arms and legs stay behind while the body leaves
	local body = CFrame.new(0, math.max(up, floor) - PedKit.FEET, PedKit.thrown(t, drop) * far) * CFrame.Angles(turn, 0, 0)
	local function put(x: number, y: number, ax: number, az: number, down: number): CFrame
		return body * CFrame.new(x, y, 0) * CFrame.Angles(math.rad(ax), 0, math.rad(az)) * CFrame.new(0, down, 0)
	end
	return {
		body,
		put(0, 1, 24 * drag, 9 * settle, 0.5),
		put(-1.5, 0.5, 70 * drag, -10 - 28 * settle, -0.5),
		put(1.5, 0.5, 84 * drag, 12 + 56 * settle, -0.5),
		put(-0.5, -1, 30 * drag, -2 - 5 * settle, -1),
		put(0.5, -1, 46 * drag, 3 + 11 * settle, -1),
	}
end

return PedKit

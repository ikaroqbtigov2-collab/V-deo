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
type Body = { x: number?, z: number?, y: number, lean: number, yaw: number, roll: number }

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
	local t = CFrame.new(body.x or 0, body.y, body.z or 0) * q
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

-- Afraid, hurt and helping ------------------------------------------------------------------------------------
-- One function for every act of a plan (PedRules.ACTS) that is not a step of the walk. No elastic moves: what changes
-- pose is blended by whoever draws.

PedKit.RISE = 2.1 -- seconds from lying to standing

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function hands(frames: Frames, left: Hand?, right: Hand?): Frames
	local out = table.clone(frames)
	local t = frames[1]
	local q = t.Rotation
	for k, hand in { [1] = left, [2] = right } do
		local s = if k == 1 then -1 else 1
		local swing, wide, bend = math.rad(hand[1]), math.rad(hand[2]), hand[3]
		local dir = Vector3.new(s * math.sin(wide), -math.cos(wide) * math.cos(swing), -math.cos(wide) * math.sin(swing))
		local shoulder = Vector3.new(s * 1.5, 0.5 - bend * 0.5, -bend * 0.35)
		out[2 + k] = limb(t * shoulder, t * (shoulder + dir * HAND), q)
	end
	return out
end

local LEFT_ARM, RIGHT_ARM, LEFT_LEG, RIGHT_LEG, RIBS, HEAD = 1, 2, 4, 8, 16, 32 -- PedRules.BONES
local function broke(bones: number, bone: number): boolean
	return bit32.band(bones, bone) ~= 0
end

-- How somebody with a broken arm or ribs holds themselves, whatever the rest of them does.
function PedKit.nurse(frames: Frames, bones: number): Frames
	local left, right = broke(bones, LEFT_ARM), broke(bones, RIGHT_ARM)
	if left and right then
		return hands(frames, { 14, -6, 0.35 }, { 10, -4, 0.3 })
	elseif left then -- the good hand carries the other forearm against the belly
		return hands(frames, { 40, -34, 0.7 }, { 56, -42, 0.8 })
	elseif right then
		return hands(frames, { 56, -42, 0.8 }, { 40, -34, 0.7 })
	elseif broke(bones, RIBS) then
		return hands(frames, nil, { 34, -44, 0.75 })
	end
	return frames
end

-- On the back, as the fall leaves them. `curl` 0..1: how much they clutch what hurts.
local function lying(t: number, off: number, bones: number, curl: number): Frames
	local breath = math.sin(t * 2.1 + off * 7)
	local roll = curl * (9 * math.sin(t * 1.15 + off * 9) + 4 * math.sin(t * 2.7))
	local body = CFrame.new(0.12 * curl * math.sin(t * 1.15 + off * 9), 0.56 - PedKit.FEET + 0.015 * breath, 0) * CFrame.Angles(math.rad(92 - 7 * curl), 0, 0) * CFrame.Angles(0, math.rad(roll), 0)
	local function put(x: number, y: number, ax: number, az: number, down: number): CFrame
		return body * CFrame.new(x, y, 0) * CFrame.Angles(math.rad(ax), 0, math.rad(az)) * CFrame.new(0, down, 0)
	end
	local grab = curl * 58 + 3 * curl * breath
	local kick = 0.5 + 0.5 * math.sin(t * 1.9 + off * 4)
	local leftBad, rightBad = broke(bones, LEFT_LEG), broke(bones, RIGHT_LEG)
	return {
		body,
		put(0, 1, 12 * curl, 9 + 10 * curl * math.sin(t * 1.4 + off * 3), 0.5),
		put(-1.5 + 0.25 * curl, 0.5, grab, -38 + 74 * curl, -0.5),
		put(1.5 - 0.25 * curl, 0.5, grab, 68 - 104 * curl, -0.5),
		put(-0.5, -1, if leftBad then 0 else curl * (8 + 14 * kick), if leftBad then -24 else -7, -1),
		put(0.5, -1, if rightBad then 0 else curl * (8 + 14 * (1 - kick)), if rightBad then 27 else 14, -1),
	}
end

-- Back to the wall. One leg stretched; a broken one is held with both hands.
local function sitting(t: number, off: number, bones: number): Frames
	local b, w = math.sin(t * 1.9 + off * 7), math.sin(t * 0.43 + off * 11)
	local bad = if broke(bones, LEFT_LEG) then -1 elseif broke(bones, RIGHT_LEG) then 1 else 0
	local lean = if bad ~= 0 then 6 else -9
	local held: Hand = { 50 + b, -20, 0.55 }
	local frames = rig(
		{ y = 1.44 + 0.012 * b, z = 0.1, lean = lean + b, yaw = -bad * 6 + 2 * w, roll = bad * 3 },
		if bad < 0 then { { 48 + b, -4, 0.5 }, held } elseif bad > 0 then { held, { 48 + b, -4, 0.5 } } else { { 22, 9, 0.2 }, { 24, 7, 0.2 } },
		{ Vector3.new(if bad < 0 then -0.62 else -0.75, 0, -2.45), Vector3.new(if bad > 0 then 0.62 else 0.8, 0, -2.3) },
		18 * w, if bad ~= 0 then -16 + 5 * w else -6 + 3 * b
	)
	return PedKit.nurse(frames, bit32.band(bones, if bad == 0 then 0xff else LEFT_ARM + RIGHT_ARM))
end

local function kneeling(y: number, lean: number, arms: { Hand }, turn: number, nod: number, x: number?): Frames
	return rig({ x = x, y = y, lean = lean, yaw = 0, roll = 0 }, arms, { Vector3.new(-0.5, 0, -0.95), Vector3.new(0.5, 0, 2.3) }, turn, nod)
end

local OVER_HEAD: { Hand } = { { 148, -16, 0.7 }, { 152, -18, 0.7 } }

type Act = (t: number, off: number, bones: number) -> Frames
local ACT: { [string]: Act } = {
	startle = function(t)
		local k = smooth(t / 0.16)
		return rig(
			{ y = 2.95 - 0.13 * k, z = 0.25 * k, lean = 3 - 15 * k, yaw = 6 * k, roll = 0 },
			{ { 8 + 84 * k, 10 + 8 * k, 0.1 + 0.7 * k }, { 8 + 76 * k, 10 + 12 * k, 0.1 + 0.7 * k } },
			{ Vector3.new(-0.55, 0, -0.25), Vector3.new(0.6, 0, 0.2 + 0.75 * k) }, 0, 4
		)
	end,
	look = function(t, off)
		local w = math.sin(t * 1.55 + off * 6)
		local turn = w * math.abs(w) ^ 0.4
		return rig(
			{ x = 0.05 * w, y = 2.93, lean = 6, yaw = 9 * turn, roll = 1.2 * w }, { { 24, 5, 0.35 }, { 30, 3, 0.4 } },
			{ Vector3.new(-0.56, 0, -0.3), Vector3.new(0.58, 0, 0.35) }, 40 * turn, 2
		)
	end,
	window = function(t, off)
		local w = math.sin(t * 0.6 + off * 9)
		return rig(
			{ x = 0.05 * w, y = 2.98, lean = 3 + w, yaw = 3 * w, roll = w }, { { 5, 5, 0.1 }, { 6, 5, 0.1 } },
			{ Vector3.new(-0.5, 0, 0.06), Vector3.new(0.56, 0, -0.2) }, 17 * w, -5 + 4 * math.sin(t * 0.37 + off * 5)
		)
	end,
	talk = function(t, off)
		-- they take turns: one talks with a hand, the other nods
		local mine = smooth(math.sin(t * 0.7 + off * 40) * 2 + 0.5)
		local g, b = math.sin(t * 3.1 + off * 9), math.sin(t * 1.5 + off * 7)
		return rig(
			{ x = 0.05 * b, y = 2.985 + 0.012 * b, lean = 2 + mine * 2, yaw = 4 * mine * g, roll = b },
			{ { 5 + mine * 12, 5, 0.1 + mine * 0.2 }, { 6 + mine * (46 + 13 * g), 5 + mine * 6 * g, 0.1 + mine * 0.55 } },
			{ Vector3.new(-0.52, 0, 0.1), Vector3.new(0.56, 0, -0.16) }, 5 * g * mine, if mine > 0.5 then 1 else -3 + 5 * math.sin(t * 4.2)
		)
	end,
	hide = function(t, off)
		local shake, b = 0.012 * math.sin(t * 27 + off * 9), math.sin(t * 3.4 + off * 7)
		return kneeling(1.66 + 0.02 * b, 40 + b, OVER_HEAD, 6 * math.sin(t * 0.5 + off * 8), -20, shake)
	end,
	peek = function(t, off)
		local k = smooth(t / 0.9)
		local w = math.sin(math.max(t - 0.7, 0) * 1.7)
		return rig(
			{ y = 1.66 + 0.72 * k, lean = 40 - 22 * k, yaw = 6 * w * k, roll = 0 },
			{ { 148 - 108 * k, -16 + 14 * k, 0.7 }, { 152 - 104 * k, -18 + 14 * k, 0.7 } },
			{ Vector3.new(-0.5, 0, -0.95 + 0.3 * k), Vector3.new(0.5, 0, 2.3 - 1.0 * k) }, 38 * w * k, -20 + 22 * k
		)
	end,
	cower = function(t, off)
		local shake, b = 0.014 * math.sin(t * 29 + off * 9), math.sin(t * 3.8 + off * 7)
		return rig(
			{ x = shake, y = 1.72 + 0.02 * b, lean = 50 + b, yaw = 0, roll = 0 }, OVER_HEAD,
			{ Vector3.new(-0.5, 0, 2.35), Vector3.new(0.5, 0, 2.2) }, 0, -30
		)
	end,
	film = function(t, off)
		local w, b = math.sin(t * 0.9 + off * 7), math.sin(t * 1.5 + off * 5)
		return rig(
			{ x = 0.05 * w, y = 2.97, lean = -1 + b, yaw = 5 * w, roll = w }, { { 84 + b, -20, 0.8 }, { 93 + b, -9, 0.9 } },
			{ Vector3.new(-0.56, 0, -0.35), Vector3.new(0.6, 0, 0.3) }, 3 * w, 3
		)
	end,
	help = function(t, off)
		local g, b = math.sin(t * 1.3 + off * 7), math.sin(t * 2.3 + off * 3)
		return kneeling(1.7 + 0.02 * b, 30 + 2 * g, { { 58 + 6 * g, 2, 0.35 }, { 66 - 7 * g, -6, 0.4 } }, 7 * g, -17 + 3 * b)
	end,
	call = function(t, off)
		local g, b = math.sin(t * 1.9 + off * 7), math.sin(t * 1.5)
		return rig(
			{ x = 0.05 * b, y = 2.97, lean = 4, yaw = 7 * g, roll = b }, { { 34 + 20 * g, 10, 0.45 }, { 137, 3, 0.85 } },
			{ Vector3.new(-0.55, 0, -0.2), Vector3.new(0.58, 0, 0.25) }, 16 * g, -3
		)
	end,
	lie = function(t, off, bones)
		return lying(t, off, bones, 0)
	end,
	writhe = function(t, off, bones)
		return lying(t, off, bones, smooth(t / 0.9))
	end,
	sit = function(t, off, bones)
		return sitting(t, off, bones)
	end,
}
ACT.rise = function(t, off, bones)
	-- on the elbows, on one knee with a hand on it, up
	local a = lying(t, off, bones, 1)
	local half = rig({ y = 1.35, z = 0.2, lean = -34, yaw = 8, roll = 6 }, { { -38, 16, 0 }, { 26, -12, 0.4 } }, { Vector3.new(-0.55, 0, -2.2), Vector3.new(0.6, 0, -1.75) }, -8, 8)
	local knee = rig({ y = 1.75, z = 0.1, lean = 30, yaw = -5, roll = 3 }, { { 42, 2, 0.35 }, { 30, 8, 0.1 } }, { Vector3.new(-0.5, 0, -0.95), Vector3.new(0.5, 0, 2.2) }, 6, -12)
	local up = ACT.look(0, off, bones)
	local x = math.clamp(t / PedKit.RISE, 0, 1)
	local from, to, k = a, half, x / 0.32
	if x > 0.66 then
		from, to, k = knee, up, (x - 0.66) / 0.34
	elseif x > 0.32 then
		from, to, k = half, knee, (x - 0.32) / 0.34
	end
	k = smooth(k)
	local out = {}
	for i = 1, 6 do
		out[i] = from[i]:Lerp(to[i], k)
	end
	return out
end

local LIMP = 2.7 -- studs of a whole limping step
-- `bad`: -1 the left leg, 1 the right one. The good leg carries, the other barely touches the ground.
local function limp(distance: number, bad: number): Frames
	local phase = distance / LIMP % 1
	local w = 2 * math.pi * phase
	local gy, gz = foot(phase, 0.7, LIMP * 0.35, 0.28)
	local by, bz = foot(phase + 0.46, 0.4, LIMP * 0.2, 0.12)
	local dip = math.sin(w - 0.6)
	local held: Hand, free: Hand = { 24 + 4 * dip, -6, 0.25 }, { 14 - 16 * dip, 17, 0.2 }
	local good, hurt = Vector3.new(-bad * 0.42, gy, -gz), Vector3.new(bad * 0.56, by, -bz - 0.12)
	return rig(
		{ x = -bad * (0.1 + 0.09 * dip), y = 2.84 + 0.09 * dip, lean = 15 - 4 * dip, yaw = bad * 7, roll = -bad * (3 + 5 * dip) },
		if bad < 0 then { held, free } else { free, held }, if bad < 0 then { hurt, good } else { good, hurt }, 0, -7
	)
end

local CRAWL = 2.2 -- studs of a pull with each arm
local function crawl(distance: number, bones: number): Frames
	local w = 2 * math.pi * distance / CRAWL
	local a, b = math.sin(w), math.cos(w)
	local left, right = broke(bones, LEFT_LEG), broke(bones, RIGHT_LEG)
	return rig(
		{ y = 0.86 + 0.05 * b, z = 0.2, lean = 80, yaw = 5 * a, roll = 0 },
		{ { if broke(bones, LEFT_ARM) then 78 else 164 + 17 * a, 10, 0.1 }, { if broke(bones, RIGHT_ARM) then 78 else 164 - 17 * a, 10, 0.1 } },
		{ Vector3.new(if left then -0.55 else -0.9 - 0.1 * a, 0, if left then 3.1 else 2.75 - 0.35 * a), Vector3.new(if right then 0.7 else 0.9 - 0.1 * a, 0, if right then 3.1 else 2.75 + 0.35 * a) },
		0, 6
	)
end

local SNEAK = 1.9
local function sneak(distance: number): Frames
	local phase = distance / SNEAK
	local ly, lz = foot(phase, 0.6, SNEAK * 0.3, 0.2)
	local ry, rz = foot(phase + 0.5, 0.6, SNEAK * 0.3, 0.2)
	local w = 2 * math.pi * phase
	return rig(
		{ y = 2.3 + 0.04 * math.cos(2 * w), lean = 42, yaw = 5 * math.cos(w), roll = 0 }, { { 58, 2, 0.5 }, { 62, 2, 0.5 } },
		{ Vector3.new(-0.5, ly, -lz + 0.55), Vector3.new(0.5, ry, -rz + 0.55) }, 0, 14
	)
end

-- Any act: `t` seconds into it, or `distance` studs along the way. nil: not one of these (walk, run, hit).
function PedKit.act(act: string, t: number, off: number, bones: number, distance: number): Frames?
	if act == "limp" then
		return PedKit.nurse(limp(distance, if broke(bones, LEFT_LEG) then -1 else 1), bit32.band(bones, LEFT_ARM + RIGHT_ARM))
	elseif act == "crawl" then
		return crawl(distance, bones)
	elseif act == "sneak" then
		return sneak(distance)
	end
	local fn = ACT[act]
	if fn == nil then
		return nil
	end
	local frames = fn(t, off, bones)
	if bones > 0 and (act == "look" or act == "peek" or act == "window") then
		if act == "look" and broke(bones, HEAD) and not broke(bones, LEFT_ARM + RIGHT_ARM) then
			return hands(frames, nil, { 146, -8, 0.8 }) -- a hand to the head
		end
		return PedKit.nurse(frames, bones)
	end
	return frames
end

-- Turns the head to something `yaw` radians to the left of where they face, as far as a neck goes.
function PedKit.glance(frames: Frames, yaw: number): Frames
	local out = table.clone(frames)
	local neck = frames[1] * Vector3.new(0, 1, 0)
	out[2] = CFrame.new(neck) * CFrame.Angles(0, math.clamp(yaw, -1.1, 1.1), 0) * CFrame.new(-neck) * frames[2]
	return out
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

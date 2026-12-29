--!strict
-- What a web looks like (docs/animacoes/teia_desenho.js): thin threads twisted together, matte, the colour of raw
-- cotton. No light of its own, no rings. Client only; whoever makes one moves it every frame and destroys it.
--   newLine   from a hand to where it sticks: flies out, hangs loose, falls away when let go
--   splat     what it leaves on a wall: threads that run out over the surface
--   newWrap   bands round a body, one after another
--   newSense  a few short jagged strokes over a head, drawn at a low frame rate

local Quality = require(script.Parent.Parent:WaitForChild("Util"):WaitForChild("Quality"))
local VfxKit = require(script.Parent:WaitForChild("VfxKit"))

local WebVfx = {}

local PALE, DARK, BRIGHT = Color3.fromRGB(214, 211, 200), Color3.fromRGB(138, 138, 134), Color3.fromRGB(238, 235, 226)
local SPEED = 760 -- studs/s a web flies
local TAU = 2 * math.pi
local UP = Vector3.yAxis

local count = 0
function WebVfx.count(): number -- things on screen now (tests)
	return count
end

local function sides(dir: Vector3): (Vector3, Vector3)
	local u = dir:Cross(if math.abs(dir.Y) > 0.95 then Vector3.xAxis else UP).Unit
	return u, u:Cross(dir)
end

local function thread(parent: Instance, a0: Attachment, a1: Attachment, width: number, color: Color3, segments: number): Beam
	local b = VfxKit.beam(parent, a0, a1, { width = width, color = color })
	b.LightInfluence = 0.85 -- matte: as bright as the street it hangs over
	b.Segments = segments
	return b
end

-- a thread's way at a point: the beam leaves along the attachment's X
local function put(a: Attachment, at: Vector3, way: Vector3)
	local x = if way.Magnitude > 1e-4 then way.Unit else Vector3.xAxis
	a.CFrame = CFrame.fromMatrix(at, x, (sides(x)))
end

export type Line = {
	set: (from: Vector3, to: Vector3, age: number, slack: number, gone: number) -> (),
	reach: (far: number) -> number, -- seconds until it gets there
	destroy: () -> (),
}

local STRANDS = { { width = 0.1, color = PALE }, { width = 0.08, color = DARK }, { width = 0.08, color = PALE } }

function WebVfx.newLine(seed: number?): Line
	count += 1
	local parts = Quality.pick(2, 3, 4) -- stretches of each strand
	local holder = VfxKit.holder("Web")
	holder.CFrame = CFrame.identity
	local strands: { { knots: { Attachment }, beams: { Beam } } } = {}
	for _, look in STRANDS do
		local s = { knots = {}, beams = {} } :: any
		for i = 0, parts do
			s.knots[i + 1] = VfxKit.attach(holder)
			if i > 0 then
				s.beams[i] = thread(holder, s.knots[i], s.knots[i + 1], look.width, look.color, 10)
			end
		end
		table.insert(strands, s)
	end
	local shift = (seed or 1) * 1.7
	local dead = false
	return {
		reach = function(far: number): number
			return far / SPEED
		end,
		set = function(from: Vector3, to: Vector3, age: number, slack: number, gone: number)
			local far = (to - from).Magnitude
			local tip = from:Lerp(to, math.clamp(age * SPEED / math.max(far, 1), 0, 1))
			local start = from:Lerp(to, math.clamp(gone, 0, 1) * 0.75)
			local d = tip - start
			local long = d.Magnitude
			local shown = long > 0.4 and gone < 1
			for _, s in strands do
				for _, b in s.beams do
					b.Enabled = shown
				end
			end
			if not shown then
				return
			end
			local dir = d.Unit
			local u, v = sides(dir)
			local whip = math.exp(-age * 9) * math.min(1.6, long * 0.05) -- it shakes when it lands
			local drop = slack * long * 0.16 + gone * math.min(5, long * 0.35)
			local round = TAU * math.clamp(long / 14, 1.2, 0.45 * parts + 0.9)
			local function at(k: number, t: number): Vector3
				local belly = math.sin(math.pi * t)
				local a = shift + k * TAU / 3 + t * round
				local w = 0.05 + 0.05 * belly
				return start + d * t
					+ u * (math.cos(a) * w + math.sin(t * 9 - age * 40) * whip * belly)
					+ v * (math.sin(a) * w + math.cos(t * 7 - age * 33 + 1) * whip * belly)
					- UP * belly * drop * (if gone > 0 then 1.4 * (1 - t) + 0.2 else 1)
			end
			for k, s in strands do
				for i, knot in s.knots do
					local t = (i - 1) / parts
					put(knot, at(k, t), at(k, t + 0.01) - at(k, t - 0.01))
				end
				for _, b in s.beams do
					local bend = long / parts / 3
					b.CurveSize0, b.CurveSize1 = bend, bend
				end
			end
		end,
		destroy = function()
			if not dead then
				dead = true
				count -= 1
				holder:Destroy()
			end
		end,
	}
end

-- A strip between two points, still.
local function strip(parent: Instance, a: Vector3, b: Vector3, wide: number, color: Color3)
	local p = VfxKit.holder("Thread", parent)
	p.Transparency = 0
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	p.Size = Vector3.new(wide, wide * 0.6, (b - a).Magnitude + wide)
	p.CFrame = CFrame.lookAt((a + b) / 2, b, if math.abs((b - a).Unit.Y) > 0.95 then Vector3.xAxis else UP)
end

function WebVfx.splat(at: Vector3, normal: Vector3, size: number, seconds: number)
	local rng = Random.new(math.floor(math.abs(at.X * 7 + at.Y * 13 + at.Z * 3)) + 1)
	local folder = Instance.new("Folder")
	folder.Name = "WebSplat"
	local u, v = sides(normal)
	local arms: { { a: number, far: number } } = {}
	for i = 0, 7 do
		arms[i + 1] = { a = i / 8 * TAU + rng:NextNumber(-0.3, 0.3), far = rng:NextNumber(0.55, 1.3) * size }
	end
	local function spot(a: number, far: number): Vector3
		return at + u * math.cos(a) * far + v * math.sin(a) * far + normal * (0.05 + 0.12 * size * math.max(0, 1 - far / (0.5 * size)))
	end
	for i, arm in arms do
		local mid = spot(arm.a + 0.05, arm.far * 0.5)
		strip(folder, spot(arm.a, 0), mid, 0.09, PALE)
		strip(folder, mid, spot(arm.a, arm.far), 0.07, PALE)
		local other = arms[i % 8 + 1]
		local turn = if other.a < arm.a then other.a + TAU else other.a
		for _, w in if i % 3 == 0 then { 0.38, 0.7 } else { 0.42 } do
			local low = spot((arm.a + turn) / 2, math.min(arm.far, other.far) * w * 0.82)
			strip(folder, spot(arm.a, arm.far * w), low, 0.055, DARK)
			strip(folder, low, spot(turn, other.far * w), 0.055, PALE)
		end
	end
	folder.Parent = VfxKit.folder()
	count += 1
	task.delay(seconds, function()
		count -= 1
		folder:Destroy()
	end)
end

export type Wrap = { set: (body: CFrame, how: number) -> (), destroy: () -> () }

-- where the bands go, in the space of the torso, and the outline they lie on (x, z, front first, once round) at a height
local ROUND = {
	arms = { top = 0.54, low = -0.95 }, -- the arms tied down along the sides (web_amarrado: a little forward, further in at the hands)
	chest = { top = 0.5, low = -0.6 },
	legs = { top = -1.35, low = -2.75 },
}
local function outline(where: string, y: number, out: number): { Vector3 }
	if where == "arms" then
		local front, back, wide = -0.71 + y * 0.1 - out, 0.47 + y * 0.09 + out, 1.88 + y * 0.06 + out
		return { Vector3.new(-wide + 0.12, y, front), Vector3.new(wide - 0.12, y, front), Vector3.new(wide, y, back - 0.17), Vector3.new(0.98, y, back), Vector3.new(-0.98, y, back), Vector3.new(-wide, y, back - 0.17) }
	end
	local x, z = 1.02 + out, 0.52 + out
	return { Vector3.new(-x, y, -z), Vector3.new(x, y, -z), Vector3.new(x, y, z), Vector3.new(-x, y, z) }
end

function WebVfx.newWrap(bands: number, where: string, seed: number?): Wrap
	count += 1
	local rng = Random.new(seed or 5)
	local r = (ROUND :: any)[where] or ROUND.chest
	bands = math.clamp(math.floor(bands), 1, Quality.pick(5, 7, 10))
	local folder = Instance.new("Folder")
	folder.Name = "WebWrap"
	local pieces: { { part: BasePart, at: CFrame, from: number } } = {}
	for i = 0, bands - 1 do
		local t = if bands > 1 then (i * 3 % bands) / (bands - 1) else 0.5
		local y = r.top + (r.low - r.top) * t + rng:NextNumber(-0.06, 0.06)
		local tip = rng:NextNumber(-0.26, 0.26)
		for strand = 0, 2 do -- threads side by side, never quite parallel
			local dy = (strand - 1) * 0.1 + rng:NextNumber(-0.03, 0.03)
			local own, pitch = tip + rng:NextNumber(-0.09, 0.09), rng:NextNumber(-0.1, 0.1)
			local out = 0.015 + (i % 3) * 0.018 + strand * 0.006
			local round = outline(where, y + dy, out)
			local wide = round[2].X
			for k, p in round do
				round[k] = p + Vector3.new(0, own * p.X / wide + pitch * p.Z, 0)
			end
			for k, a in round do
				local b = round[k % #round + 1]
				local p = VfxKit.holder("Band", folder)
				p.Material = Enum.Material.SmoothPlastic
				p.Color = if (strand + i) % 3 == 0 then PALE elseif (strand + i) % 3 == 1 then BRIGHT else DARK
				p.Size = Vector3.new(0.035, 0.07 + rng:NextNumber(0, 0.04), (b - a).Magnitude + 0.03)
				table.insert(pieces, { part = p, at = CFrame.lookAt((a + b) / 2, b), from = (i + k / (#round + 1)) / bands })
			end
		end
	end
	folder.Parent = VfxKit.folder()
	local dead = false
	return {
		set = function(body: CFrame, how: number)
			for _, piece in pieces do
				local on = how >= piece.from
				piece.part.Transparency = if on then 0 else 1
				if on then
					piece.part.CFrame = body * piece.at
				end
			end
		end,
		destroy = function()
			if not dead then
				dead = true
				count -= 1
				folder:Destroy()
			end
		end,
	}
end

export type Sense = { set: (head: Vector3, eye: Vector3, from: Vector3?, age: number) -> boolean, destroy: () -> () }

local TALL = { 0.72, 0.86, 1, 1.12, 0.98, 0.88, 0.7 }
local KINKS = 4 -- straight bits in a stroke: the corners stay sharp
WebVfx.SENSE = 0.5 -- seconds
WebVfx.SENSE_FPS = 13 -- drawn anew this often and held in between, like a hand-drawn film
-- `from` = who is about to hit: the strokes lean to that side, and the two nearest are longer.
function WebVfx.newSense(strong: boolean?): Sense
	count += 1
	local holder = VfxKit.holder("Sense")
	holder.CFrame = CFrame.identity
	local strokes: { { beams: { Beam }, ends: { Attachment } } } = {}
	for i = 1, 7 do
		local s = { beams = {}, ends = {} } :: any
		for k = 1, KINKS do
			local a, b = VfxKit.attach(holder), VfxKit.attach(holder)
			local beam = thread(holder, a, b, 0.095 - (k - 1) * 0.013, BRIGHT, 1)
			beam.LightInfluence = 0.2 -- it has to be seen at night too
			beam.Width1 = 0.095 - k * 0.013
			beam.CurveSize0, beam.CurveSize1 = 0, 0
			s.beams[k] = beam
			table.insert(s.ends, a)
			table.insert(s.ends, b)
		end
		strokes[i] = s
	end
	local seed = math.random(1, 9999)
	local dead = false
	return {
		set = function(head: Vector3, eye: Vector3, from: Vector3?, age: number): boolean
			if age > WebVfx.SENSE then
				return false
			end
			local drawing = math.floor(age * WebVfx.SENSE_FPS)
			local rng = Random.new(seed + drawing * 31)
			local held = drawing / WebVfx.SENSE_FPS
			local flat = (eye - head) * Vector3.new(1, 0, 1)
			local toEye = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
			local side = Vector3.new(toEye.Z, 0, -toEye.X)
			local lean = if from then math.clamp((from - head):Dot(side) / 8, -1, 1) else 0
			local k = (if drawing == 0 then 0.6 else 1) * (1 - math.clamp((held - 0.28) / 0.24, 0, 1) * 0.75)
			for i, s in strokes do
				local ang = (i - 4) * 0.43 + lean * 0.4 + rng:NextNumber(-0.06, 0.06)
				local tall = TALL[i] * k * (if strong then 1.6 else 1.15) * (1 + 0.6 * math.max(0, (i - 4) / 3 * lean)) * rng:NextNumber(0.85, 1.15)
				local out = side * math.sin(ang) + UP * math.cos(ang)
				local across = side * math.cos(ang) - UP * math.sin(ang)
				local near = 0.95 + 0.06 * math.abs(i - 4) + rng:NextNumber(-0.05, 0.05)
				local wide = math.min(tall * 0.13, 0.16)
				local turn = if (i + drawing) % 2 == 0 then 1 else -1 -- the zigzag flips from one drawing to the next
				local last = head + out * near + across * (-turn * wide * 0.5)
				for n = 1, KINKS do
					local swing = if n == KINKS then 0.15 else rng:NextNumber(0.75, 1.15)
					local at = head + out * (near + tall * (n / KINKS + (if n < KINKS then rng:NextNumber(-0.05, 0.05) else 0))) + across * (turn * wide * swing)
					local way = (at - last).Unit
					put(s.ends[n * 2 - 1], last - way * 0.025, way)
					put(s.ends[n * 2], at + way * 0.025, way) -- a little over: no notch at the corner
					last = at
					turn = -turn
				end
			end
			return true
		end,
		destroy = function()
			if not dead then
				dead = true
				count -= 1
				holder:Destroy()
			end
		end,
	}
end

return WebVfx

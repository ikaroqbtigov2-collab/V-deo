--!strict
-- Effects made of real shapes: no ParticleEmitter and no picture (the owner finds the engine's particles ugly).
--   ring    a thin circle that opens (or closes) and tapers away, drawn by four plain beams; it can travel
--   spikes  long pointed shards that shoot out of a point: the drawn "hit" star
--   chips   small cubes thrown out, with weight
--   puffs   small matte blocks that drift, turn and shrink: dust
--   flash   one short bright ball and a light
-- Everything is pooled and moved by one step(dt) a frame. Things end by getting thin or small, not see-through.

local Lighting = game:GetService("Lighting")

local VfxKit = require(script.Parent.VfxKit)
local Quality = require(script.Parent.Parent:WaitForChild("Util"):WaitForChild("Quality"))

local ShapeFx = {}

local rng = Random.new()
local AWAY = CFrame.new(0, -9000, 0)
local MAX_PARTS, MAX_RINGS = 220, 36

local function density(): number
	return Quality.pick(0.45, 0.65, 1)
end
local function out3(x: number): number
	return 1 - (1 - x) ^ 3
end

-- Pools ----------------------------------------------------------------------------------------------------------

type Live = { part: Part, born: number, life: number, move: (part: Part, k: number, age: number) -> () }
local live: { Live } = {}
local free: { [Enum.PartType]: { Part } } = {}
local clock = 0

local function take(shape: Enum.PartType, color: Color3, glow: boolean): Part?
	if #live >= MAX_PARTS then
		return nil
	end
	local list = free[shape]
	if list == nil then
		list = {}
		free[shape] = list
	end
	local p = table.remove(list)
	if p == nil or p.Parent == nil then
		p = VfxKit.holder("Shape")
		p.Transparency = 0
		p.Shape = shape
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	end
	local part = p :: Part
	part.Color = color
	part.Material = if glow and not VfxKit.calm() then Enum.Material.Neon else Enum.Material.SmoothPlastic
	return part
end

-- `move` gets how far along it is (0..1) and its age.
local function start(shape: Enum.PartType, color: Color3, glow: boolean, delay: number, life: number, move: (Part, number, number) -> ())
	local p = take(shape, color, glow)
	if p then
		p.CFrame = AWAY
		table.insert(live, { part = p, born = clock + delay, life = life, move = move })
	end
end

local function scatter(axis: Vector3, spread: number): Vector3 -- a direction at most `spread` radians from the axis
	local basis = VfxKit.onSurface(Vector3.zero, axis)
	local a, b = rng:NextNumber(0, math.pi * 2), math.acos(1 - rng:NextNumber() * (1 - math.cos(spread)))
	return basis:VectorToWorldSpace(Vector3.new(math.cos(a) * math.sin(b), math.cos(b), math.sin(a) * math.sin(b)))
end

-- Rings ----------------------------------------------------------------------------------------------------------

export type Circle = { set: (cf: CFrame, radius: number, width: number) -> (), show: (on: boolean) -> (), color: (c: Color3) -> (), destroy: () -> (), alive: () -> boolean }
local QUARTER = 0.5523 -- of the radius: how far the handles of a quarter circle reach

-- A circle around the up axis of `cf`.
function ShapeFx.circle(color: Color3, parent: Instance?): Circle
	local part = VfxKit.holder("Ring", parent)
	local at: { Attachment }, beams: { Beam } = {}, {}
	for i = 1, 4 do
		at[i] = VfxKit.attach(part)
	end
	for i = 1, 4 do
		local b = VfxKit.beam(part, at[i], at[i % 4 + 1], { width = 0, color = color, light = 0.15 })
		b.Segments = 14
		beams[i] = b
	end
	return {
		set = function(cf, radius, width)
			part.CFrame = cf
			for i, a in at do
				local t = (i - 1) * math.pi / 2
				local x, z = math.cos(t), math.sin(t)
				a.CFrame = CFrame.fromMatrix(Vector3.new(x * radius, 0, z * radius), Vector3.new(-z, 0, x), Vector3.yAxis)
			end
			for _, b in beams do
				b.CurveSize0, b.CurveSize1 = radius * QUARTER, radius * QUARTER
				b.Width0, b.Width1 = width, width
			end
		end,
		show = function(on)
			for _, b in beams do
				b.Enabled = on
			end
		end,
		color = function(c)
			for _, b in beams do
				b.Color = ColorSequence.new(c)
			end
		end,
		destroy = function()
			part:Destroy()
		end,
		alive = function()
			return part.Parent ~= nil
		end,
	}
end

type LiveRing = { circle: Circle, born: number, life: number, cf: CFrame, from: number, to: number, width: number, travel: Vector3 }
local rings: { LiveRing } = {}
local freeRings: { Circle } = {}

export type RingLook = { from: number, to: number, width: number, life: number, color: Color3, delay: number?, travel: number? }

-- `up`: the axis of the circle; `travel` studs a second along it.
function ShapeFx.ring(pos: Vector3, up: Vector3, l: RingLook)
	if #rings >= MAX_RINGS then
		return
	end
	local c = table.remove(freeRings)
	if c == nil or not c.alive() then
		c = ShapeFx.circle(l.color)
	end
	local circle = c :: Circle
	circle.color(l.color)
	circle.show(false)
	table.insert(rings, {
		circle = circle, born = clock + (l.delay or 0), life = l.life, cf = VfxKit.onSurface(pos, up), from = l.from, to = l.to, width = l.width,
		travel = (if up.Magnitude > 1e-3 then up.Unit else Vector3.yAxis) * (l.travel or 0),
	})
end

-- Shapes ---------------------------------------------------------------------------------------------------------

export type SpikeLook = { count: number, long: number, thick: number, life: number, colors: { Color3 }, spread: number?, from: number?, delay: number? }

-- Out of a point; `spread` (degrees) around `dir`, 180 = everywhere. They shoot out, then thin away from the inside.
function ShapeFx.spikes(pos: Vector3, dir: Vector3, l: SpikeLook)
	local n = math.max(math.floor(l.count * density() + 0.5), 3)
	for i = 1, n do
		local d = scatter(dir, math.rad(l.spread or 180))
		local long = l.long * rng:NextNumber(0.55, 1.1)
		local thick = l.thick * rng:NextNumber(0.7, 1.2)
		local gap = l.from or 0.4
		local face = CFrame.lookAt(Vector3.zero, d) * CFrame.Angles(0, 0, rng:NextNumber(0, math.pi))
		start(Enum.PartType.Wedge, l.colors[(i - 1) % #l.colors + 1], true, l.delay or 0, l.life * rng:NextNumber(0.8, 1.15), function(p, k)
			local tip = gap + long * out3(math.min(k * 1.7, 1))
			local tail = gap + long * out3(math.max(k * 1.35 - 0.35, 0))
			local len = math.max(tip - tail, 0.05)
			local w = thick * (1 - k * k)
			-- a wedge is pointed at its front
			p.Size = Vector3.new(math.max(w * 0.4, 0.05), math.max(w * 1.5, 0.05), len)
			p.CFrame = face.Rotation + (pos + d * (tail + len / 2))
		end)
	end
end

export type ChipLook = { count: number, size: number, speed: number, life: number, colors: { Color3 }, spread: number?, drop: number?, glow: boolean?, delay: number? }

function ShapeFx.chips(pos: Vector3, dir: Vector3, l: ChipLook)
	local n = math.max(math.floor(l.count * density() + 0.5), 2)
	for i = 1, n do
		local v = scatter(dir, math.rad(l.spread or 80)) * l.speed * rng:NextNumber(0.45, 1.1)
		local s = l.size * rng:NextNumber(0.55, 1.25)
		local turn, spin = CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0), Vector3.new(rng:NextNumber(-9, 9), rng:NextNumber(-9, 9), 0)
		local drop = l.drop or 60
		start(Enum.PartType.Block, l.colors[(i - 1) % #l.colors + 1], l.glow == true, l.delay or 0, l.life * rng:NextNumber(0.7, 1.15), function(p, k, age)
			local slow = (1 - math.exp(-age * 2.6)) / 2.6 -- the air takes the speed away
			p.Size = Vector3.one * math.max(s * (1 - k * k * k), 0.05)
			p.CFrame = CFrame.new(pos + v * slow - Vector3.new(0, drop * age * age / 2, 0)) * CFrame.Angles(spin.X * age, spin.Y * age, 0) * turn
		end)
	end
end

export type PuffLook = { count: number, size: number, reach: number, life: number, colors: { Color3 }, spread: number?, rise: number?, delay: number? }

function ShapeFx.puffs(pos: Vector3, dir: Vector3, l: PuffLook)
	local n = math.max(math.floor(l.count * density() + 0.5), 2)
	for i = 1, n do
		local d = scatter(dir, math.rad(l.spread or 90))
		local far, s = l.reach * rng:NextNumber(0.5, 1.1), l.size * rng:NextNumber(0.6, 1.2)
		local turn, spin = CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6)), rng:NextNumber(-1.6, 1.6)
		start(Enum.PartType.Block, l.colors[(i - 1) % #l.colors + 1], false, l.delay or 0, l.life * rng:NextNumber(0.75, 1.2), function(p, k)
			local swell = if k < 0.25 then out3(k / 0.25) else 1 - ((k - 0.25) / 0.75) ^ 1.6
			p.Size = Vector3.one * math.max(s * swell, 0.05)
			p.CFrame = CFrame.new(pos + d * far * out3(k) + Vector3.new(0, (l.rise or 1) * k, 0)) * CFrame.Angles(0, spin * k, spin * k) * turn
		end)
	end
end

local light: PointLight? = nil
local lightUntil, lightSeconds, lightBright = 0, 0.1, 0

function ShapeFx.flash(pos: Vector3, radius: number, color: Color3, glow: Color3)
	if VfxKit.calm() then
		return
	end
	start(Enum.PartType.Ball, color, true, 0, 0.085, function(p, k)
		p.Size = Vector3.one * math.max(radius * 2 * (0.55 + 0.45 * out3(math.min(k * 2.5, 1))) * (1 - k ^ 3), 0.05)
		p.CFrame = CFrame.new(pos)
	end)
	local l = light
	if l == nil or l.Parent == nil then
		l = Instance.new("PointLight")
		l.Shadows = false
		l.Parent = VfxKit.holder("Light")
		light = l
	end
	local lamp = l :: PointLight;
	(lamp.Parent :: Part).CFrame = CFrame.new(pos)
	lamp.Color = glow
	lamp.Range = math.min(radius * 11, 40)
	lightSeconds = 0.22
	lightUntil, lightBright = clock + lightSeconds, if Lighting.ClockTime > 6 and Lighting.ClockTime < 18 then 1.2 else 2
end

-- One frame of everything.
function ShapeFx.step(dt: number)
	clock += dt
	for i = #live, 1, -1 do
		local l = live[i]
		local age = clock - l.born
		if age >= l.life or l.part.Parent == nil then
			live[i] = live[#live]
			live[#live] = nil
			if l.part.Parent then
				l.part.CFrame = AWAY
				table.insert(free[l.part.Shape], l.part)
			end
		elseif age >= 0 then
			l.move(l.part, age / l.life, age)
		end
	end
	for i = #rings, 1, -1 do
		local r = rings[i]
		local k = (clock - r.born) / r.life
		if k >= 1 or not r.circle.alive() then
			table.remove(rings, i)
			if r.circle.alive() then
				r.circle.show(false)
				table.insert(freeRings, r.circle)
			end
		elseif k >= 0 then
			-- a moving wave opens evenly, one that stays bursts open
			local e = if r.travel.Magnitude > 0 then k else out3(k)
			r.circle.set(r.cf + r.travel * (k * r.life), r.from + (r.to - r.from) * e, r.width * math.min((1 - k) * 2.2, 1))
			r.circle.show(true)
		end
	end
	if light and light.Parent then
		light.Brightness = lightBright * math.max((lightUntil - clock) / lightSeconds, 0)
	end
end

function ShapeFx.count(): (number, number)
	return #live, #rings
end

-- Takes everything away (the tests, leaving).
function ShapeFx.clear()
	for _, l in live do
		l.part:Destroy()
	end
	for _, list in free do
		for _, p in list do
			p:Destroy()
		end
	end
	for _, r in rings do
		r.circle.destroy()
	end
	for _, c in freeRings do
		c.destroy()
	end
	table.clear(live)
	table.clear(free)
	table.clear(rings)
	table.clear(freeRings)
	if light and light.Parent then
		light.Parent:Destroy()
	end
	light = nil
end

return ShapeFx

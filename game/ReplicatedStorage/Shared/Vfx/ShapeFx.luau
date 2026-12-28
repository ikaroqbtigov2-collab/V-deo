--!strict
-- Solid bits thrown out of an impact: small matte cubes with weight. Client only.
-- Everything is pooled and moved by one step(dt) a frame. They end by getting small, not see-through.
-- No hoops and no Neon here: the owner finds glowing rings cheap. Light and dust are particles (VfxKit).

local VfxKit = require(script.Parent.VfxKit)
local Quality = require(script.Parent.Parent:WaitForChild("Util"):WaitForChild("Quality"))

local ShapeFx = {}

local rng = Random.new()
local AWAY = CFrame.new(0, -9000, 0)
local MAX_PARTS = 220

local function density(): number
	return Quality.pick(0.45, 0.65, 1) * Quality.dustShare()
end
-- Pools ----------------------------------------------------------------------------------------------------------

type Live = { part: Part, born: number, life: number, move: (part: Part, k: number, age: number) -> () }
local live: { Live } = {}
local free: { [Enum.PartType]: { Part } } = {}
local clock = 0

local function take(shape: Enum.PartType, color: Color3): Part?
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
	part.Material = Enum.Material.SmoothPlastic
	return part
end

-- `move` gets how far along it is (0..1) and its age.
local function start(shape: Enum.PartType, color: Color3, delay: number, life: number, move: (Part, number, number) -> ())
	local p = take(shape, color)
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

export type ChipLook = { count: number, size: number, speed: number, life: number, colors: { Color3 }, spread: number?, drop: number?, delay: number? }

function ShapeFx.chips(pos: Vector3, dir: Vector3, l: ChipLook)
	local n = math.max(math.floor(l.count * density() + 0.5), 2)
	for i = 1, n do
		local v = scatter(dir, math.rad(l.spread or 80)) * l.speed * rng:NextNumber(0.45, 1.1)
		local s = l.size * rng:NextNumber(0.55, 1.25)
		local turn, spin = CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0), Vector3.new(rng:NextNumber(-9, 9), rng:NextNumber(-9, 9), 0)
		local drop = l.drop or 60
		start(Enum.PartType.Block, l.colors[(i - 1) % #l.colors + 1], l.delay or 0, l.life * rng:NextNumber(0.7, 1.15), function(p, k, age)
			local slow = (1 - math.exp(-age * 2.6)) / 2.6 -- the air takes the speed away
			p.Size = Vector3.one * math.max(s * (1 - k * k * k), 0.05)
			p.CFrame = CFrame.new(pos + v * slow - Vector3.new(0, drop * age * age / 2, 0)) * CFrame.Angles(spin.X * age, spin.Y * age, 0) * turn
		end)
	end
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
end

function ShapeFx.count(): number
	return #live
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
	table.clear(live)
	table.clear(free)
end

return ShapeFx

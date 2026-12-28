--!strict
-- What the variants' blows look like: dust, grit and broken street, a short star where it lands. Client only.
-- Grey and warm, nothing glows for long. Also the block the Prisioneiro tears off, in his hands and in the air.

local ShapeFx = require(script.Parent.ShapeFx)
local VfxKit = require(script.Parent.VfxKit)
local VfxLayers = require(script.Parent.VfxLayers)

local VariantVfx = {}

local dust, star, sparks, air = VfxLayers.dust, VfxLayers.star, VfxLayers.sparks, VfxLayers.air
local rng = Random.new()

local LIGHT = Color3.fromRGB(255, 226, 184)
local STREET = { Color3.fromRGB(92, 84, 76), Color3.fromRGB(128, 118, 106), Color3.fromRGB(70, 64, 58), Color3.fromRGB(168, 158, 142) }

local SOFT: { [string]: VfxKit.Effect } = {
	Punch = { layers = { star(5), sparks(6, 0.34, 34, 70, 0.22), dust(3, 0.4, 1.8, 6, 0.4) } },
	-- somebody sent flying (points where they go)
	Launch = { layers = { star(9), sparks(12, 0.6, 85, 26, 0.32), air(8, 4, 26, 80, 18, 0.45), dust(7, 1.2, 4.2, 18, 0.7) }, light = { color = LIGHT, range = 16, seconds = 0.16 } },
	-- a body, a fist or two palms into the ground
	Slam = { layers = { star(8), dust(18, 2, 7, 26, 1.1, 3), dust(10, 1.4, 5, 44, 0.8, 1), sparks(8, 0.5, 40, 75, 0.35) }, light = { color = LIGHT, range = 18, seconds = 0.16 } },
	-- the air in front of a very heavy blow
	Wreck = { layers = { star(15), air(16, 7, 40, 130, 26, 0.4), dust(14, 2, 7, 34, 1), sparks(16, 0.8, 110, 34, 0.4) }, light = { color = LIGHT, range = 26, seconds = 0.2 } },
	-- the thrown block breaks
	Burst = { layers = { star(10), dust(18, 2, 7.5, 28, 1.2, 3), sparks(8, 0.5, 50, 160, 0.35) }, light = { color = LIGHT, range = 18, seconds = 0.16 } },
	Rip = { layers = { dust(12, 1.2, 4.6, 12, 0.9, 4) } },
	TakeOff = { layers = { dust(14, 1.4, 5.4, 26, 0.9, 1) } },
	Scrape = { layers = { dust(4, 0.7, 2.6, 7, 0.5, 1) } },
	Dash = { layers = { air(6, 3.6, 8, 34, 22, 0.55) } },
	Catch = { layers = { dust(5, 0.5, 2.2, 7, 0.4), sparks(4, 0.3, 20, 160, 0.2) } },
	Parry = { layers = { star(9), sparks(14, 0.44, 52, 170, 0.28), dust(4, 0.5, 2.4, 9, 0.45) }, light = { color = LIGHT, range = 14, seconds = 0.14 } },
}

type Bits = { count: number, size: number, speed: number, life: number, spread: number }
local BITS: { [string]: Bits } = {
	Launch = { count = 9, size = 0.34, speed = 60, life = 0.5, spread = 40 },
	Slam = { count = 26, size = 0.7, speed = 46, life = 0.85, spread = 66 },
	Wreck = { count = 24, size = 0.7, speed = 84, life = 0.7, spread = 40 },
	Burst = { count = 26, size = 0.9, speed = 52, life = 0.85, spread = 100 },
	Rip = { count = 12, size = 0.6, speed = 22, life = 0.7, spread = 60 },
	TakeOff = { count = 9, size = 0.4, speed = 26, life = 0.5, spread = 80 },
}

function VariantVfx.play(name: string, pos: Vector3, dir: Vector3?, scale: number?, colors: { Color3 }?)
	local way = if dir and dir.Magnitude > 1e-3 then dir.Unit else Vector3.yAxis
	local s = scale or 1
	local bits, soft = BITS[name], SOFT[name]
	if bits then
		ShapeFx.chips(pos, way, { count = math.floor(bits.count * s ^ 0.7), size = bits.size * s ^ 0.6, speed = bits.speed * s ^ 0.4, life = bits.life, colors = colors or STREET, spread = bits.spread })
	end
	if soft then
		VfxKit.play(`Variant{name}`, soft, VfxKit.onSurface(pos, way), s)
	end
	if name == "Slam" then
		VfxKit.scorch(pos + Vector3.new(0, 0.05, 0), way, 5 * s)
	end
end

-- The block --------------------------------------------------------------------------------------------------------

export type Chunk = { set: (cf: CFrame) -> (), part: BasePart, destroy: () -> () }

-- A torn piece of wall or street: one big core and uneven lumps on it, of the colours it was torn from.
function VariantVfx.newChunk(size: number, colors: { Color3 }?): Chunk
	local list = if colors and #colors > 0 then colors else STREET
	local core = VfxKit.holder("Rubble")
	local lumps: { { part: Part, at: CFrame } } = {}
	local function lump(dims: Vector3, at: CFrame, color: Color3)
		local p = VfxKit.holder("Lump", core)
		p.Transparency = 0
		p.Material = Enum.Material.SmoothPlastic
		p.Color = color
		p.Size = dims
		p.CastShadow = true
		table.insert(lumps, { part = p, at = at })
	end
	lump(Vector3.new(0.78, 0.6, 0.7) * size, CFrame.Angles(0.1, 0.3, 0.06), list[1])
	local count = if size > 3 then 9 else 4
	for i = 1, count do
		local a = i / count * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local out = Vector3.new(math.cos(a) * 0.32, rng:NextNumber(-0.24, 0.26), math.sin(a) * 0.3) * size
		local d = Vector3.new(rng:NextNumber(0.24, 0.46), rng:NextNumber(0.2, 0.4), rng:NextNumber(0.24, 0.42)) * size
		lump(d, CFrame.new(out) * CFrame.Angles(rng:NextNumber(-0.6, 0.6), rng:NextNumber(0, 3), rng:NextNumber(-0.6, 0.6)), list[(i % #list) + 1])
	end
	if size > 3 then -- the iron that was inside
		for _ = 1, 3 do
			local a = rng:NextNumber(0, 6)
			lump(Vector3.new(0.12, 0.12, size * 0.5), CFrame.Angles(rng:NextNumber(-0.7, 0.7), a, 0) * CFrame.new(0, 0, size * 0.42), Color3.fromRGB(74, 58, 48))
		end
	end
	return {
		part = core,
		set = function(cf)
			core.CFrame = cf
			for _, l in lumps do
				l.part.CFrame = cf * l.at
			end
		end,
		destroy = function()
			core:Destroy()
		end,
	}
end

-- The block in flight: turns over itself and leaves dust. The same shape HeroFxController's other shots have.
function VariantVfx.newRubble(size: number, colors: { Color3 }?)
	local chunk = VariantVfx.newChunk(size, colors)
	local spin, axis = CFrame.identity, rng:NextUnitVector()
	local since = 0
	return {
		move = function(cf: CFrame, dt: number)
			spin = spin * CFrame.fromAxisAngle(axis, (if size > 3 then 5 else 11) * dt)
			chunk.set(CFrame.new(cf.Position) * spin)
			since += dt
			if since > 0.05 and size > 3 then
				since = 0
				ShapeFx.chips(cf.Position, -cf.LookVector, { count = 2, size = 0.34, speed = 9, life = 0.6, colors = colors or STREET, spread = 70 })
			end
		end,
		finish = chunk.destroy,
		destroy = chunk.destroy,
	}
end

return VariantVfx

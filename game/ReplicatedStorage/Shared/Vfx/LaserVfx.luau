--!strict
-- The look of the eye laser: white-hot cores in red with black edges. Pieces HeroFxController puts
-- together: newBeam (the continuous beams), bolts in flight, the charge at the eyes, blasts and steam.

local VfxKit = require(script.Parent.VfxKit)

local LaserVfx = {}

local TEX = VfxKit.TEX
local CORE = Color3.fromRGB(255, 244, 236)
local HOT = Color3.fromRGB(255, 104, 74)
local RED = Color3.fromRGB(255, 34, 24)
local DEEP = Color3.fromRGB(128, 8, 10)
local BLACK = Color3.fromRGB(16, 6, 8)
local SOOT = Color3.fromRGB(44, 40, 40)
local ASH = Color3.fromRGB(116, 110, 106)

LaserVfx.EYES = Vector3.new(0.24, 0.14, -0.64) -- the right eye, in the head's space
LaserVfx.RED = RED

-- The right eye of this head: a skin with another face says where (attribute Eyes).
function LaserVfx.eyeOf(head: BasePart): Vector3
	local own = head:GetAttribute("Eyes")
	return if typeof(own) == "Vector3" then own else LaserVfx.EYES
end

local rng = Random.new()

local EFFECTS: { [string]: VfxKit.Effect } = {
	-- the eyes when a bolt leaves
	Muzzle = {
		layers = {
			{ tex = TEX.glow, color = { BLACK }, size = { { 0, 2 }, { 1, 2.6 } }, alpha = { { 0, 0.3 }, { 1, 1 } }, life = { 0.12 }, z = -0.2 },
			{ tex = TEX.glow, color = { RED }, size = { { 0, 1.8 }, { 1, 0.4 } }, alpha = { { 0, 0 }, { 1, 0.6 } }, life = { 0.09 }, light = 0.8, z = 0.2 },
			{ tex = TEX.spark, color = { CORE, HOT }, size = { { 0, 2.6 }, { 1, 0 } }, alpha = { { 0, 0 }, { 1, 0.2 } }, life = { 0.07 }, light = 1, turned = true, z = 0.4 },
		},
	},
	-- a bolt lands
	BoltHit = {
		layers = {
			{ tex = TEX.spark, color = { CORE, HOT }, size = { { 0, 4 }, { 1, 0.4 } }, alpha = { { 0, 0 }, { 1, 0.4 } }, life = { 0.08 }, light = 1, turned = true, flash = true, z = 0.6 },
			{ tex = TEX.puff, color = { RED, DEEP }, size = { { 0, 1.4 }, { 0.3, 3.8 }, { 1, 4.4 } }, alpha = { { 0, 0.1 }, { 0.4, 0.3 }, { 1, 1 } }, life = { 0.18, 0.28 }, light = 0.5, turned = true, count = 2, z = 0.3 },
			{ tex = TEX.ring, color = { HOT, RED }, size = { { 0, 0.8 }, { 0.5, 5 }, { 1, 6.2 } }, alpha = { { 0, 0.1 }, { 1, 1 } }, life = { 0.22 }, light = 0.6, flat = true, z = 0.2 },
			{ tex = TEX.glow, color = { HOT, RED }, size = { { 0, 0.8 }, { 1, 0 } }, alpha = { { 0, 0 }, { 0.7, 0 }, { 1, 1 } }, life = { 0.16, 0.36 }, speed = { 22, 46 }, spread = 70, drag = 4, light = 0.8, along = true, squash = 1.6, count = 9 },
			{ tex = TEX.smoke, color = { SOOT, ASH }, size = { { 0, 1.2 }, { 1, 4 } }, alpha = { { 0, 0.55 }, { 0.3, 0.6 }, { 1, 1 } }, life = { 0.5, 0.9 }, speed = { 2, 6 }, spread = 40, drag = 2, lit = 1, turned = true, spin = 40, count = 3, delay = 0.05, z = -0.4 },
		},
		light = { color = RED, range = 12, seconds = 0.16, bright = 3 },
	},
	-- the eyes against the ground: jump and take-off
	Blast = {
		layers = {
			{ tex = TEX.glow, color = { BLACK }, size = { { 0, 13 }, { 1, 17 } }, alpha = { { 0, 0.25 }, { 1, 1 } }, life = { 0.22 }, z = -1 },
			{ tex = TEX.glow, color = { CORE }, size = { { 0, 11 }, { 1, 2 } }, alpha = { { 0, 0 }, { 1, 0.3 } }, life = { 0.09 }, light = 1, flash = true, z = 1.4 },
			{ tex = TEX.puff, color = { HOT, DEEP }, size = { { 0, 3 }, { 0.25, 9 }, { 1, 11 } }, alpha = { { 0, 0 }, { 0.35, 0.2 }, { 1, 1 } }, life = { 0.28, 0.42 }, speed = { 6, 16 }, spread = 55, drag = 4, light = 0.45, turned = true, spin = 60, count = 6, delay = 0.02, z = 0.6 },
			{ tex = TEX.ring, color = { CORE, RED }, size = { { 0, 2 }, { 0.4, 17 }, { 1, 22 } }, alpha = { { 0, 0 }, { 0.5, 0.35 }, { 1, 1 } }, life = { 0.3 }, light = 0.7, flat = true, count = 2 },
			{ tex = TEX.ring, color = { BLACK }, size = { { 0, 2 }, { 0.5, 20 }, { 1, 26 } }, alpha = { { 0, 0.3 }, { 1, 1 } }, life = { 0.42 }, flat = true, delay = 0.03, z = -0.3 },
			{ tex = TEX.glow, color = { HOT, RED }, size = { { 0, 1.33 }, { 1, 0 } }, alpha = { { 0, 0 }, { 0.75, 0 }, { 1, 1 } }, life = { 0.3, 0.7 }, speed = { 30, 74 }, spread = 62, drag = 3, accel = Vector3.new(0, -70, 0), light = 0.8, along = true, squash = 1.8, count = 22 },
			{ tex = TEX.smoke, color = { SOOT, ASH }, size = { { 0, 3 }, { 0.3, 8 }, { 1, 15 } }, alpha = { { 0, 0.35 }, { 0.4, 0.5 }, { 1, 1 } }, life = { 0.8, 1.5 }, speed = { 18, 34 }, spread = 88, drag = 3.2, lit = 1, turned = true, spin = 30, count = 16, delay = 0.05, z = -0.6 },
		},
		light = { color = RED, range = 26, seconds = 0.3, bright = 5 },
	},
	-- the eyes give out
	Overheat = {
		layers = {
			{ tex = TEX.glow, color = { CORE }, size = { { 0, 6 }, { 1, 1 } }, alpha = { { 0, 0 }, { 1, 0.4 } }, life = { 0.1 }, light = 1, flash = true, z = 1 },
			{ tex = TEX.puff, color = { HOT, DEEP }, size = { { 0, 1.5 }, { 0.4, 5 }, { 1, 6 } }, alpha = { { 0, 0 }, { 1, 1 } }, life = { 0.25, 0.4 }, light = 0.5, turned = true, count = 3, z = 0.6 },
			{ tex = TEX.glow, color = { HOT, RED }, size = { { 0, 0.76 }, { 1, 0 } }, alpha = { { 0, 0 }, { 1, 0.5 } }, life = { 0.3, 0.7 }, speed = { 12, 30 }, spread = 80, drag = 3, accel = Vector3.new(0, -50, 0), light = 0.8, along = true, squash = 1.5, count = 16 },
			{ tex = TEX.smoke, color = { SOOT, ASH }, size = { { 0, 1 }, { 1, 6 } }, alpha = { { 0, 0.3 }, { 1, 1 } }, life = { 0.7, 1.3 }, speed = { 4, 11 }, spread = 60, drag = 2, lit = 1, turned = true, spin = 40, count = 8, delay = 0.06 },
		},
		light = { color = RED, range = 14, seconds = 0.35, bright = 4 },
	},
	-- the special leaves the eyes
	Release = {
		layers = {
			{ tex = TEX.glow, color = { CORE }, size = { { 0, 14 }, { 1, 3 } }, alpha = { { 0, 0 }, { 1, 0.3 } }, life = { 0.1 }, light = 1, flash = true, z = 1.5 },
			{ tex = TEX.ring, color = { CORE, RED }, size = { { 0, 2 }, { 0.5, 14 }, { 1, 18 } }, alpha = { { 0, 0 }, { 1, 1 } }, life = { 0.28 }, light = 0.7, flat = true, count = 2 },
			{ tex = TEX.ring, color = { BLACK }, size = { { 0, 3 }, { 0.5, 18 }, { 1, 24 } }, alpha = { { 0, 0.2 }, { 1, 1 } }, life = { 0.36 }, flat = true, delay = 0.04, z = -0.5 },
		},
		light = { color = RED, range = 30, seconds = 0.4, bright = 6 },
	},
}

-- `up` is where the effect points (a surface normal, a direction of fire).
function LaserVfx.play(name: string, pos: Vector3, up: Vector3?, scale: number?)
	local effect = EFFECTS[name]
	if effect then
		VfxKit.play(`Laser{name}`, effect, VfxKit.onSurface(pos, up or Vector3.yAxis), scale)
	end
end

-- Running emitters at the eyes ---------------------------------------------------------------------------

export type Eyes = { at: Attachment, glow: ParticleEmitter, embers: ParticleEmitter, steam: ParticleEmitter, charge: ParticleEmitter, light: PointLight }

-- `head`: the character's head. Everything starts switched off.
function LaserVfx.eyes(head: BasePart): Eyes
	local eye = LaserVfx.eyeOf(head)
	local at = VfxKit.attach(head, Vector3.new(0, eye.Y, eye.Z))
	at.Name = "LaserEyes"
	local light = Instance.new("PointLight")
	light.Color = RED
	light.Range = 9
	light.Brightness = 0
	light.Shadows = false
	light.Parent = at
	return {
		at = at,
		glow = VfxKit.emitter(at, { tex = TEX.glow, color = { RED }, size = { { 0, 1.5 }, { 0.5, 2.1 }, { 1, 1.2 } }, alpha = { { 0, 0.7 }, { 0.5, 0.35 }, { 1, 1 } }, life = { 0.12, 0.2 }, light = 0.8, rate = 24, locked = true, z = 0.3 }),
		embers = VfxKit.emitter(at, { tex = TEX.glow, color = { HOT, RED }, size = { { 0, 0.28 }, { 1, 0 } }, alpha = { { 0, 0 }, { 1, 0.6 } }, life = { 0.3, 0.7 }, speed = { 2, 7 }, spread = 60, accel = Vector3.new(0, 6, 0), light = 0.8, rate = 22 }),
		steam = VfxKit.emitter(at, { tex = TEX.smoke, color = { Color3.fromRGB(196, 190, 186), ASH }, size = { { 0, 0.6 }, { 1, 3.4 } }, alpha = { { 0, 0.6 }, { 0.2, 0.45 }, { 1, 1 } }, life = { 0.6, 1.1 }, speed = { 3, 7 }, spread = 24, accel = Vector3.new(0, 7, 0), lit = 0.8, turned = true, spin = 60, rate = 16 }),
		charge = VfxKit.emitter(at, { tex = TEX.ring, color = { DEEP, CORE }, size = { { 0, 9 }, { 1, 0.4 } }, alpha = { { 0, 1 }, { 0.4, 0.4 }, { 1, 0 } }, life = { 0.3 }, light = 0.6, rate = 15, locked = true, z = 0.5 }),
		light = light,
	}
end

-- The continuous beam ------------------------------------------------------------------------------------

export type LaserBeam = {
	-- eyes, end point, surface there (nil = open air), 0..1 strength, seconds since the last frame
	update: (left: Vector3, right: Vector3, to: Vector3, normal: Vector3?, strength: number, dt: number) -> (),
	stop: () -> (),
	destroy: () -> (),
}

local JOINTS = 9
local JITTER_EVERY = 0.035
local MARK_EVERY = 0.7 -- studs between two burn marks

-- `width`: across the red body, in studs. Two beams leave the eyes and run into one.
function LaserVfx.newBeam(width: number): LaserBeam
	local start = VfxKit.holder("LaserStart")
	local finish = VfxKit.holder("LaserEnd")
	local out: { Attachment } = { VfxKit.attach(start), VfxKit.attach(start) }
	local mid = VfxKit.attach(start) -- where the two become one
	local tip = VfxKit.attach(finish)
	local beams: { { b: Beam, w0: number, w1: number } } = {}
	local function add(a0: Attachment, a1: Attachment, w0: number, w1: number, color: Color3, alpha: number, light: number, z: number, tex: string?)
		table.insert(beams, { b = VfxKit.beam(start, a0, a1, { width = w0, color = color, alpha = alpha, light = light, z = z, tex = tex }), w0 = w0, w1 = w1 })
	end
	-- Thin beams are drawn bands with a hard dark edge. A wide one would show its flat ends that way, so
	-- its body is soft stretched light around a solid core.
	local wide = width > 2
	local thin = math.min(width * 0.45, 0.6)
	for _, a in out do
		if not wide then
			add(a, mid, thin * 1.5, width * 1.3, BLACK, 0.15, 0, -0.1)
			add(a, mid, thin, width, RED, 0, 0.45, 0)
		end
		add(a, mid, thin * 0.45, width * 0.45, CORE, 0, 1, 0.1)
	end
	if not wide then
		add(mid, tip, width * 1.3, width * 1.6, BLACK, 0.15, 0, -0.1)
		add(mid, tip, width, width * 1.25, RED, 0, 0.45, 0)
	end
	add(mid, tip, width * 0.6, width * 0.75, HOT, 0.15, 0.7, 0.05)
	add(mid, tip, width * 0.42, width * 0.52, CORE, 0, 1, 0.1)
	-- the soft light along it: stretched glows that overlap, so none shows its ends
	local halo: { { from: Attachment, to: Attachment, span: number } } = {}
	for span = 1, 3 do
		local a0, a1 = VfxKit.attach(start), VfxKit.attach(start)
		if wide then
			add(a0, a1, width * 3.4, width * 3.8, BLACK, 0, 0, -0.3, TEX.glow)
			add(a0, a1, width * 2.5, width * 2.8, RED, 0, 0.35, -0.1, TEX.glow)
			add(a0, a1, width * 1.5, width * 1.7, HOT, 0, 0.6, 0, TEX.glow)
		end
		add(a0, a1, width * 5, width * 5, RED, 0.35, 1, -0.2, TEX.glow)
		table.insert(halo, { from = a0, to = a1, span = span })
	end
	local joints = if width > 2 then JOINTS * 2 else JOINTS
	local arcs = { VfxKit.arc(joints, math.min(width * 0.16, 0.2), RED), VfxKit.arc(joints, math.min(width * 0.12, 0.14), HOT) }

	local at = VfxKit.attach(finish)
	local ends = {
		-- round light where the two eyes meet: hides the cone they open in
		VfxKit.emitter(mid, { tex = TEX.glow, color = { HOT, RED }, size = { { 0, 2.6 }, { 1, 2 } }, alpha = { { 0, 0.1 }, { 1, 0.8 } }, life = { 0.07, 0.1 }, light = 0.9, rate = 34, locked = true, turned = true, z = 0.6 }, width),
		VfxKit.emitter(at, { tex = TEX.glow, color = { RED }, size = { { 0, 3.4 }, { 1, 2.4 } }, alpha = { { 0, 0.2 }, { 1, 0.9 } }, life = { 0.08, 0.12 }, light = 0.8, rate = 34, turned = true, z = 0.5 }, width),
		VfxKit.emitter(at, { tex = TEX.spark, color = { CORE, HOT }, size = { { 0, 3.2 }, { 1, 0.6 } }, alpha = { { 0, 0 }, { 1, 0.4 } }, life = { 0.06, 0.1 }, light = 1, rate = 24, turned = true, z = 0.8 }, width),
	}
	local surface = {
		VfxKit.emitter(at, { tex = TEX.glow, color = { HOT, RED }, size = { { 0, 0.9 }, { 1, 0 } }, alpha = { { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } }, life = { 0.25, 0.6 }, speed = { 20, 46 }, spread = 62, drag = 3, accel = Vector3.new(0, -60, 0), light = 0.8, along = true, squash = 1.7, rate = 70 }, math.sqrt(width)),
		VfxKit.emitter(at, { tex = TEX.smoke, color = { SOOT, ASH }, size = { { 0, 2 }, { 1, 9 } }, alpha = { { 0, 0.2 }, { 0.3, 0.35 }, { 1, 1 } }, life = { 0.8, 1.6 }, speed = { 5, 12 }, spread = 40, drag = 1.6, accel = Vector3.new(0, 7, 0), lit = 1, turned = true, spin = 30, rate = 18, z = -0.6 }, math.sqrt(width)),
		VfxKit.emitter(at, { tex = TEX.ring, color = { HOT, RED }, size = { { 0, 1 }, { 1, 6 } }, alpha = { { 0, 0.2 }, { 1, 1 } }, life = { 0.2 }, light = 0.6, flat = true, rate = 9 }, width),
	}
	table.insert(surface, VfxKit.emitter(at, { tex = TEX.puff, color = { HOT, DEEP }, size = { { 0, 1.4 }, { 0.4, 3.6 }, { 1, 4.2 } }, alpha = { { 0, 0.1 }, { 0.5, 0.35 }, { 1, 1 } }, life = { 0.14, 0.24 }, speed = { 1, 5 }, spread = 60, light = 0.5, turned = true, spin = 80, rate = 24, z = 0.2 }, width))
	local light = Instance.new("PointLight")
	light.Color = RED
	light.Range = math.min(9 + width * 3, 26)
	light.Brightness = 0
	light.Shadows = false
	light.Parent = at

	local sinceJitter, clock, dead = math.huge, 0, false
	local lastMark: Vector3? = nil
	local function widths(k: number)
		for _, e in beams do
			e.b.Width0 = e.w0 * k
			e.b.Width1 = e.w1 * k
		end
	end
	return {
		update = function(left: Vector3, right: Vector3, to: Vector3, normal: Vector3?, strength: number, dt: number)
			if dead then
				return
			end
			clock += dt
			local from = (left + right) / 2
			local line = to - from
			local length = math.max(line.Magnitude, 0.1)
			local dir = line / length
			start.CFrame = CFrame.new(from)
			finish.CFrame = VfxKit.onSurface(to, normal or -dir)
			out[1].WorldPosition, out[2].WorldPosition = left, right
			mid.WorldPosition = from + dir * math.min(0.9 + width * 0.3, length * 0.5)
			for _, h in halo do
				local a, b = -width, math.min(length * 0.6, width * 14)
				if h.span == 2 then
					a, b = math.min(width * 2, length * 0.2), length * 0.8
				elseif h.span == 3 then
					a, b = length * 0.45, length + width
				end
				h.from.WorldPosition = from + dir * a
				h.to.WorldPosition = from + dir * b
			end
			widths(strength * (1 + 0.09 * math.sin(clock * 71) + 0.06 * math.sin(clock * 43)))
			sinceJitter += dt
			if sinceJitter > JITTER_EVERY then
				sinceJitter = 0
				for i, arc in arcs do
					arc.set(from + dir, to, width * (0.55 + 0.3 * i) * strength)
				end
			end
			for _, e in ends do
				e.Enabled = strength > 0.3
			end
			for _, e in surface do
				e.Enabled = normal ~= nil and strength > 0.3
			end
			light.Brightness = if VfxKit.calm() then 0 else 1.5 * strength
			if normal and strength > 0.5 and (lastMark == nil or (lastMark - to).Magnitude > MARK_EVERY) then
				lastMark = to
				VfxKit.scorch(to, normal, width * rng:NextNumber(1.1, 1.5))
			end
		end,
		-- the beam thins to nothing; sparks and smoke finish on their own
		stop = function()
			if dead then
				return
			end
			dead = true
			for _, list in { ends, surface } do
				for _, e in list do
					e.Enabled = false
				end
			end
			for _, arc in arcs do
				arc.destroy()
			end
			light.Brightness = 0
			task.spawn(function()
				local left = 0.12
				while left > 0 do
					widths((left / 0.12) ^ 2)
					left -= task.wait()
				end
				start:Destroy()
				task.wait(1.6)
				finish:Destroy()
			end)
		end,
		destroy = function()
			dead = true
			for _, arc in arcs do
				arc.destroy()
			end
			start:Destroy()
			finish:Destroy()
		end,
	}
end

-- A bolt in flight: a hot head, a red body and a black tail, stretched along the way it goes -------------

export type Mover = { move: (cf: CFrame, dt: number) -> (), finish: () -> (), destroy: () -> () }

local idle: { { part: Part, trails: { Trail } } } = {}

function LaserVfx.newBolt(): Mover
	local b = table.remove(idle)
	if b == nil or b.part.Parent == nil then
		local part = VfxKit.holder("Bolt")
		local front, back = VfxKit.attach(part, Vector3.new(0, 0, -2.4)), VfxKit.attach(part, Vector3.new(0, 0, 3.4))
		local nose = VfxKit.attach(part, Vector3.new(0, 0, -1.6))
		local heel = VfxKit.attach(part, Vector3.new(0, 0, 1))
		VfxKit.beam(part, front, nose, { width = 0, tail = 1.05, color = BLACK, alpha = 0.15, z = -0.1 })
		VfxKit.beam(part, nose, back, { width = 1.05, tail = 0, color = BLACK, alpha = 0.15, z = -0.1 })
		VfxKit.beam(part, front, back, { width = 3.6, color = RED, alpha = 0.2, light = 1, tex = TEX.glow, z = -0.05 })
		VfxKit.beam(part, front, nose, { width = 0.1, tail = 0.72, color = RED, light = 0.45 })
		VfxKit.beam(part, nose, back, { width = 0.72, tail = 0, color = RED, light = 0.45 })
		VfxKit.beam(part, nose, heel, { width = 0.4, tail = 0.1, color = CORE, light = 1, z = 0.1 })
		local trails = {}
		for i, st in { { 0.42, BLACK, 0.14, 0 }, { 0.24, RED, 0.1, 0.5 } } do
			local up, down = VfxKit.attach(part, Vector3.new(0, st[1] :: number, 2)), VfxKit.attach(part, Vector3.new(0, -(st[1] :: number), 2))
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1 = up, down
			trail.Color = ColorSequence.new(st[2] :: Color3)
			trail.Lifetime = st[3] :: number
			trail.LightEmission = st[4] :: number
			trail.LightInfluence = 0
			trail.FaceCamera = true
			trail.Transparency = NumberSequence.new(0.1, 1)
			trail.WidthScale = NumberSequence.new(1, 0)
			trail.Enabled = false
			trail.Parent = part
			trails[i] = trail
		end
		b = { part = part, trails = trails }
	end
	local bolt = b :: { part: Part, trails: { Trail } }
	local fresh = true
	return {
		move = function(cf: CFrame)
			bolt.part.CFrame = cf
			if fresh then
				fresh = false
				for _, t in bolt.trails do
					t:Clear()
					t.Enabled = true
				end
			end
		end,
		finish = function()
			for _, t in bolt.trails do
				t.Enabled = false
			end
			bolt.part.CFrame = CFrame.new(0, 5000, 0) -- out of sight
			table.insert(idle, bolt)
		end,
		destroy = function()
			bolt.part:Destroy()
		end,
	}
end

return LaserVfx

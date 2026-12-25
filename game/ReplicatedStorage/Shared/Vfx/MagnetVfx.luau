--!strict
-- The look of magnetism: violet and white over black, and always real metal in it. Scraps are the only
-- solid pieces (plates, beams, blocks); the force itself is arcs, rings and glows.
-- newField = the pull around a held thing, newSwarm = scraps that orbit, pack into a ball or fly out,
-- newScrap = one thrown piece, newTelegraph = the ring on the ground where the buildings will land.

local Workspace = game:GetService("Workspace")

local VfxKit = require(script.Parent.VfxKit)

local MagnetVfx = {}

local TEX = VfxKit.TEX
local WHITE = Color3.fromRGB(244, 234, 255)
local LILAC = Color3.fromRGB(196, 132, 255)
local VIOLET = Color3.fromRGB(128, 52, 255)
local DEEP = Color3.fromRGB(62, 14, 122)
local BLACK = Color3.fromRGB(11, 6, 18)
local DUST = Color3.fromRGB(66, 62, 62)
local PALE = Color3.fromRGB(98, 94, 92)
local STEEL = { Color3.fromRGB(94, 95, 102), Color3.fromRGB(62, 63, 70), Color3.fromRGB(128, 126, 130), Color3.fromRGB(86, 70, 62), Color3.fromRGB(46, 46, 53) }

MagnetVfx.VIOLET = VIOLET

local rng = Random.new()

local EFFECTS: { [string]: VfxKit.Effect } = {
	-- the force takes hold of something
	Catch = {
		layers = {
			{ tex = TEX.ring, color = { DEEP, WHITE }, size = { { 0, 15 }, { 1, 2 } }, alpha = { { 0, 1 }, { 0.5, 0.3 }, { 1, 0 } }, life = { 0.2 }, light = 0.7, z = 0.5 },
			{ tex = TEX.glow, color = { BLACK }, size = { { 0, 10 }, { 1, 6 } }, alpha = { { 0, 0.4 }, { 1, 1 } }, life = { 0.3 }, delay = 0.1, z = -1 },
			{ tex = TEX.spark, color = { WHITE, LILAC }, size = { { 0, 7 }, { 1, 0 } }, alpha = { { 0, 0 }, { 1, 0.3 } }, life = { 0.09 }, light = 1, turned = true, delay = 0.19, flash = true, z = 1 },
			{ tex = TEX.glow, color = { WHITE, VIOLET }, size = { { 0, 0.76 }, { 1, 0 } }, alpha = { { 0, 0 }, { 1, 0.7 } }, life = { 0.2, 0.45 }, speed = { 12, 30 }, spread = 180, drag = 4, light = 0.8, along = true, squash = 1.6, count = 12, delay = 0.19 },
		},
		light = { color = VIOLET, range = 16, seconds = 0.35, bright = 3 },
	},
	-- thrown from the hand
	Push = {
		layers = {
			{ tex = TEX.spark, color = { WHITE, LILAC }, size = { { 0, 9 }, { 1, 1 } }, alpha = { { 0, 0 }, { 1, 0.4 } }, life = { 0.09 }, light = 1, flash = true, z = 1 },
			{ tex = TEX.ring, color = { WHITE, VIOLET }, size = { { 0, 2 }, { 0.5, 12 }, { 1, 16 } }, alpha = { { 0, 0 }, { 1, 1 } }, life = { 0.26 }, light = 0.7, flat = true, count = 2 },
			{ tex = TEX.ring, color = { BLACK }, size = { { 0, 3 }, { 0.5, 14 }, { 1, 20 } }, alpha = { { 0, 0.25 }, { 1, 1 } }, life = { 0.34 }, flat = true, delay = 0.04, z = -0.4 },
			{ tex = TEX.glow, color = { LILAC, VIOLET }, size = { { 0, 1.04 }, { 1, 0 } }, alpha = { { 0, 0 }, { 1, 0.7 } }, life = { 0.16, 0.34 }, speed = { 50, 110 }, spread = 16, drag = 3, light = 0.8, along = true, squash = 2.2, count = 12 },
		},
		light = { color = VIOLET, range = 20, seconds = 0.25, bright = 4 },
	},
	ScrapHit = {
		layers = {
			{ tex = TEX.spark, color = { WHITE, LILAC }, size = { { 0, 4 }, { 1, 0 } }, alpha = { { 0, 0 }, { 1, 0.3 } }, life = { 0.08 }, light = 1, turned = true, flash = true, z = 0.6 },
			{ tex = TEX.glow, color = { WHITE, VIOLET }, size = { { 0, 0.76 }, { 1, 0 } }, alpha = { { 0, 0 }, { 1, 0.7 } }, life = { 0.18, 0.4 }, speed = { 18, 40 }, spread = 70, drag = 3, accel = Vector3.new(0, -50, 0), light = 0.8, along = true, squash = 1.6, count = 9 },
			{ tex = TEX.smoke, color = { DUST, PALE }, size = { { 0, 1.4 }, { 1, 4.6 } }, alpha = { { 0, 0.5 }, { 1, 1 } }, life = { 0.5, 0.9 }, speed = { 3, 8 }, spread = 50, drag = 2, lit = 1, turned = true, count = 3, delay = 0.03, z = -0.4 },
		},
	},
	-- the ball bursts (drawn for a radius of about 18 studs)
	BallHit = {
		layers = {
			{ tex = TEX.glow, color = { BLACK }, size = { { 0, 22 }, { 1, 32 } }, alpha = { { 0, 0.15 }, { 1, 1 } }, life = { 0.32 }, z = -2 },
			{ tex = TEX.spark, color = { WHITE, LILAC }, size = { { 0, 30 }, { 1, 4 } }, alpha = { { 0, 0 }, { 1, 0.3 } }, life = { 0.1 }, light = 1, turned = true, flash = true, count = 2, z = 3 },
			{ tex = TEX.smoke, color = { Color3.fromRGB(122, 78, 186), DEEP }, size = { { 0, 6 }, { 0.25, 17 }, { 1, 22 } }, alpha = { { 0, 0.1 }, { 0.35, 0.35 }, { 1, 1 } }, life = { 0.32, 0.5 }, speed = { 8, 30 }, spread = 90, drag = 4, light = 0.3, turned = true, spin = 60, count = 11, delay = 0.02, z = 1 },
			{ tex = TEX.ring, color = { WHITE, VIOLET }, size = { { 0, 4 }, { 0.4, 34 }, { 1, 44 } }, alpha = { { 0, 0 }, { 0.5, 0.35 }, { 1, 1 } }, life = { 0.36 }, light = 0.7, flat = true, count = 2 },
			{ tex = TEX.ring, color = { BLACK }, size = { { 0, 4 }, { 0.5, 40 }, { 1, 52 } }, alpha = { { 0, 0.3 }, { 1, 1 } }, life = { 0.5 }, flat = true, delay = 0.04, z = -0.5 },
			{ tex = TEX.glow, color = { WHITE, VIOLET }, size = { { 0, 1.9 }, { 1, 0 } }, alpha = { { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } }, life = { 0.35, 0.85 }, speed = { 40, 100 }, spread = 80, drag = 2.6, accel = Vector3.new(0, -70, 0), light = 0.8, along = true, squash = 1.8, count = 26 },
			{ tex = TEX.smoke, color = { DUST, PALE }, size = { { 0, 6 }, { 0.3, 14 }, { 1, 26 } }, alpha = { { 0, 0.35 }, { 0.4, 0.5 }, { 1, 1 } }, life = { 1.1, 2.1 }, speed = { 18, 44 }, spread = 85, drag = 2.6, lit = 1, turned = true, spin = 25, count = 20, delay = 0.06, z = -1 },
		},
		light = { color = VIOLET, range = 46, seconds = 0.4, bright = 6 },
	},
	-- feet on the car
	Mount = {
		layers = {
			{ tex = TEX.ring, color = { WHITE, VIOLET }, size = { { 0, 3 }, { 0.5, 15 }, { 1, 19 } }, alpha = { { 0, 0 }, { 1, 1 } }, life = { 0.3 }, light = 0.7, flat = true, count = 2 },
			{ tex = TEX.ring, color = { BLACK }, size = { { 0, 3 }, { 1, 23 } }, alpha = { { 0, 0.3 }, { 1, 1 } }, life = { 0.4 }, flat = true, delay = 0.03, z = -0.4 },
			{ tex = TEX.smoke, color = { DUST, PALE }, size = { { 0, 3 }, { 1, 11 } }, alpha = { { 0, 0.45 }, { 1, 1 } }, life = { 0.6, 1.1 }, speed = { 14, 24 }, spread = 88, drag = 3, lit = 1, turned = true, count = 8 },
		},
		light = { color = VIOLET, range = 18, seconds = 0.3, bright = 3 },
	},
	-- a building comes out of the ground
	Tear = {
		layers = {
			{ tex = TEX.ring, color = { WHITE, VIOLET }, size = { { 0, 14 }, { 0.5, 50 }, { 1, 62 } }, alpha = { { 0, 0.1 }, { 1, 1 } }, life = { 0.5 }, light = 0.6, flat = true, count = 2 },
			{ tex = TEX.smoke, color = { DUST, PALE }, size = { { 0, 10 }, { 0.3, 22 }, { 1, 40 } }, alpha = { { 0, 0.4 }, { 0.4, 0.45 }, { 1, 1 } }, life = { 1.4, 2.6 }, speed = { 24, 46 }, spread = 85, drag = 2, lit = 1, turned = true, spin = 20, count = 22 },
			{ tex = TEX.glow, color = { LILAC, VIOLET }, size = { { 0, 2.28 }, { 1, 0 } }, alpha = { { 0, 0.1 }, { 1, 1 } }, life = { 0.6, 1.3 }, speed = { 20, 60 }, spread = 40, drag = 1.2, light = 0.8, along = true, squash = 1.6, count = 20 },
		},
	},
	-- and lands
	Landing = {
		layers = {
			{ tex = TEX.spark, color = { WHITE, LILAC }, size = { { 0, 56 }, { 1, 10 } }, alpha = { { 0, 0.05 }, { 1, 0.5 } }, life = { 0.1 }, light = 1, flash = true, z = 4 },
			{ tex = TEX.ring, color = { WHITE, VIOLET }, size = { { 0, 6 }, { 0.4, 56 }, { 1, 72 } }, alpha = { { 0, 0 }, { 0.5, 0.35 }, { 1, 1 } }, life = { 0.45 }, light = 0.7, flat = true, count = 2 },
			{ tex = TEX.ring, color = { BLACK }, size = { { 0, 6 }, { 0.5, 64 }, { 1, 84 } }, alpha = { { 0, 0.3 }, { 1, 1 } }, life = { 0.6 }, flat = true, delay = 0.04, z = -0.5 },
			{ tex = TEX.smoke, color = { Color3.fromRGB(84, 80, 78), PALE }, size = { { 0, 12 }, { 0.3, 30 }, { 1, 52 } }, alpha = { { 0, 0.25 }, { 0.4, 0.4 }, { 1, 1 } }, life = { 1.8, 3.4 }, speed = { 30, 80 }, spread = 86, drag = 2, lit = 1, turned = true, spin = 18, count = 34, delay = 0.03, z = -2 },
			{ tex = TEX.glow, color = { LILAC, VIOLET }, size = { { 0, 2.66 }, { 1, 0 } }, alpha = { { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } }, life = { 0.5, 1.1 }, speed = { 50, 120 }, spread = 75, drag = 2, accel = Vector3.new(0, -80, 0), light = 0.8, along = true, squash = 1.8, count = 30 },
		},
		light = { color = VIOLET, range = 60, seconds = 0.5, bright = 6 },
	},
}

function MagnetVfx.play(name: string, pos: Vector3, up: Vector3?, scale: number?)
	local effect = EFFECTS[name]
	if effect then
		VfxKit.play(`Magnet{name}`, effect, VfxKit.onSurface(pos, up or Vector3.yAxis), scale)
	end
end

-- The pull on one thing: arcs from the hand, a dark halo, rings closing in ------------------------------

export type Field = { update: (hand: Vector3?, at: Vector3, radius: number, dt: number) -> (), destroy: () -> () }

function MagnetVfx.newField(size: number): Field
	local part = VfxKit.holder("MagnetField")
	local at = VfxKit.attach(part)
	local running = {
		VfxKit.emitter(at, { tex = TEX.ring, color = { DEEP, LILAC }, size = { { 0, 2.6 }, { 1, 1 } }, alpha = { { 0, 1 }, { 0.5, 0.45 }, { 1, 0.9 } }, life = { 0.45 }, light = 0.6, rate = 6, locked = true, z = 1 }, size),
		VfxKit.emitter(at, { tex = TEX.glow, color = { BLACK }, size = { { 0, 2.3 }, { 1, 1.9 } }, alpha = { { 0, 1 }, { 0.5, 0.6 }, { 1, 1 } }, life = { 0.5 }, rate = 6, locked = true, z = -size }, size),
		VfxKit.emitter(at, { tex = TEX.glow, color = { VIOLET, DEEP }, size = { { 0, 3.4 }, { 1, 3 } }, alpha = { { 0, 1 }, { 0.5, 0.45 }, { 1, 1 } }, life = { 0.5 }, light = 0.8, rate = 7, locked = true, z = -size * 1.2 }, size),
		VfxKit.emitter(at, { tex = TEX.glow, color = { WHITE, VIOLET }, size = { { 0, 0.8 }, { 1, 0 } }, alpha = { { 0, 0.1 }, { 1, 0.8 } }, life = { 0.3, 0.6 }, speed = { 6, 16 }, spread = 180, drag = 2, light = 0.8, along = true, squash = 1.4, rate = 18 }),
	}
	for _, e in running do
		e.Enabled = true
	end
	local light = Instance.new("PointLight")
	light.Color = VIOLET
	light.Range = math.min(size * 4, 40)
	light.Brightness = if VfxKit.calm() then 0 else 1.6
	light.Shadows = false
	light.Parent = at
	local reach = { VfxKit.arc(14, 0.2, LILAC), VfxKit.arc(14, 0.14, VIOLET), VfxKit.arc(14, 0.1, WHITE) } -- hand to thing
	local around = { VfxKit.arc(10, 0.16, LILAC), VfxKit.arc(10, 0.16, VIOLET), VfxKit.arc(10, 0.1, WHITE), VfxKit.arc(10, 0.12, VIOLET) } -- over its surface
	local since = math.huge
	return {
		update = function(hand: Vector3?, pos: Vector3, radius: number, dt: number)
			part.CFrame = CFrame.new(pos)
			since += dt
			if since < 0.05 then
				return
			end
			since = 0
			for _, arc in reach do
				arc.show(hand ~= nil)
				if hand then
					arc.set(hand, pos, math.clamp((pos - hand).Magnitude * 0.06, 0.3, 1.8))
				end
			end
			for _, arc in around do
				local a, b = rng:NextUnitVector(), rng:NextUnitVector()
				arc.set(pos + a * radius, pos + (a + b * 0.9).Unit * radius * 1.05, radius * 0.13)
			end
		end,
		destroy = function()
			for _, list in { reach, around } do
				for _, arc in list do
					arc.destroy()
				end
			end
			for _, e in running do
				e.Enabled = false
			end
			light.Brightness = 0
			task.delay(0.7, function()
				part:Destroy()
			end)
		end,
	}
end

-- Scraps ---------------------------------------------------------------------------------------------------

local SHAPES: { { number } } = { -- plates, girders, blocks: { x, y, z } as shares of the piece's size
	{ 1, 0.14, 0.8 },
	{ 0.34, 0.34, 1.5 },
	{ 0.8, 0.5, 0.7 },
	{ 1.2, 0.12, 0.5 },
	{ 0.22, 0.22, 1.8 },
}

local function scrapPart(size: number, parent: Instance?): Part
	local s = SHAPES[rng:NextInteger(1, #SHAPES)]
	local p = VfxKit.holder("Scrap", parent)
	p.Transparency = 0
	p.Material = Enum.Material.SmoothPlastic
	p.Color = STEEL[rng:NextInteger(1, #STEEL)]
	p.Size = Vector3.new(s[1], s[2], s[3]) * size
	return p
end

type Piece = { part: Part, pos: Vector3, vel: Vector3, dir: Vector3, depth: number, rot: CFrame, axis: Vector3, spin: number, delay: number }
export type Swarm = {
	-- "ring": around `at` at `radius`; "ball": packed in a sphere of `radius`
	update: (mode: string, at: Vector3, radius: number, dt: number) -> (),
	burst: (power: number) -> (), -- flies out and falls; removes itself
	count: () -> number,
	destroy: () -> (),
}

-- `count` scraps rise from the ground around `from`.
function MagnetVfx.newSwarm(from: Vector3, count: number, size: number, reach: number): Swarm
	local folder = Instance.new("Folder")
	folder.Name = "Swarm"
	folder.Parent = VfxKit.folder()
	local pieces: { Piece } = {}
	local n = if VfxKit.mobile then math.ceil(count * 0.5) else count
	local golden = math.pi * (3 - math.sqrt(5))
	for i = 1, n do
		local y = 1 - (i - 0.5) / n * 2 -- even over a sphere
		local r = math.sqrt(1 - y * y)
		local a = rng:NextNumber(0, math.pi * 2)
		local far = rng:NextNumber(0.35, 1) * reach
		local part = scrapPart(size * rng:NextNumber(0.7, 1.35), folder)
		part.Transparency = 1
		pieces[i] = {
			part = part,
			pos = from + Vector3.new(math.cos(a) * far, -3, math.sin(a) * far),
			vel = Vector3.new(0, rng:NextNumber(8, 22), 0),
			dir = Vector3.new(math.cos(i * golden) * r, y, math.sin(i * golden) * r),
			depth = if i % 3 == 0 then 0.74 else 0.9,
			rot = CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), 0),
			axis = rng:NextUnitVector(),
			spin = rng:NextNumber(1.5, 5),
			delay = i / n * 0.55,
		}
	end
	local heart = VfxKit.holder("Heart", folder)
	heart.Shape = Enum.PartType.Ball
	heart.Material = Enum.Material.SmoothPlastic
	heart.Color = Color3.fromRGB(30, 26, 36)
	local clock = 0
	local parts, frames = table.create(n), table.create(n)
	local function push()
		table.clear(parts)
		table.clear(frames)
		for _, p in pieces do
			table.insert(parts, p.part)
			table.insert(frames, CFrame.new(p.pos) * p.rot)
		end
		if #parts > 0 then
			Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
	return {
		update = function(mode: string, at: Vector3, radius: number, dt: number)
			clock += dt
			local turn = CFrame.Angles(0, clock * (if mode == "ball" then 1.6 else 1.1), 0) * CFrame.Angles(math.sin(clock * 0.5) * 0.35, 0, 0)
			for i, p in pieces do
				if clock < p.delay then
					continue
				end
				p.part.Transparency = 0
				local goal: Vector3
				if mode == "ball" then
					goal = at + turn * (p.dir * radius * p.depth)
				else
					local a = i / n * math.pi * 2 + clock * (if i % 2 == 0 then 1.3 else 0.9)
					local r = radius * (0.85 + 0.3 * math.sin(i * 2.4))
					goal = at + Vector3.new(math.cos(a) * r, math.sin(clock * 1.4 + i * 1.7) * radius * 0.28, math.sin(a) * r)
				end
				-- a pulled spring: slow to start, then it snaps in
				local age = clock - p.delay
				local k = 18 + 150 * math.clamp(age / 0.6, 0, 1)
				p.vel += ((goal - p.pos) * k - p.vel * 2 * math.sqrt(k) * 0.85) * math.min(dt, 1 / 30)
				p.pos += p.vel * math.min(dt, 1 / 30)
				local calm = if mode == "ball" and age > 0.8 then 0.12 else 1
				p.rot = p.rot * CFrame.fromAxisAngle(p.axis, p.spin * calm * dt)
			end
			if mode == "ball" then
				local d = radius * 1.5 * math.clamp((clock - 0.35) / 0.4, 0, 1)
				heart.Transparency = if d > 0.1 then 0 else 1
				heart.Size = Vector3.one * math.max(d, 0.1)
				heart.CFrame = CFrame.new(at) * turn
			end
			push()
		end,
		burst = function(power: number)
			heart.Transparency = 1
			local centre = Vector3.zero
			for _, p in pieces do
				centre += p.pos / n
			end
			for _, p in pieces do
				local out = p.pos - centre
				p.vel = (if out.Magnitude > 0.1 then out.Unit else rng:NextUnitVector()) * power * rng:NextNumber(0.5, 1.2) + Vector3.new(0, power * rng:NextNumber(0.3, 0.8), 0)
			end
			local floor = centre.Y - 8
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { VfxKit.folder() }
			local hit = Workspace:Raycast(centre + Vector3.new(0, 3, 0), Vector3.new(0, -120, 0), params)
			if hit then
				floor = hit.Position.Y
			end
			task.spawn(function()
				local t = 0
				while t < 1.9 and folder.Parent do
					local dt = math.min(task.wait(), 1 / 20)
					t += dt
					for _, p in pieces do
						p.vel += Vector3.new(0, -110 * dt, 0)
						p.pos += p.vel * dt
						if p.pos.Y < floor + 0.4 then
							p.pos = Vector3.new(p.pos.X, floor + 0.4, p.pos.Z)
							p.vel = Vector3.new(p.vel.X * 0.55, math.abs(p.vel.Y) * 0.28, p.vel.Z * 0.55)
							p.spin *= 0.6
						end
						p.rot = p.rot * CFrame.fromAxisAngle(p.axis, p.spin * 2 * dt)
						if t > 1.4 then
							p.part.Transparency = (t - 1.4) / 0.5
						end
					end
					push()
				end
				folder:Destroy()
			end)
		end,
		count = function()
			return #pieces
		end,
		destroy = function()
			folder:Destroy()
		end,
	}
end

-- A violet trail over a black one behind something thrown.
function MagnetVfx.trails(part: BasePart, half: number): { Trail }
	local out = {}
	for i, st in { { 1.15, BLACK, 0.4, 0 }, { 0.6, VIOLET, 0.3, 0.5 }, { 0.2, WHITE, 0.16, 0.9 } } do
		local w = half * (st[1] :: number)
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = VfxKit.attach(part, Vector3.new(0, w, 0)), VfxKit.attach(part, Vector3.new(0, -w, 0))
		trail.Color = ColorSequence.new(st[2] :: Color3)
		trail.Lifetime = st[3] :: number
		trail.LightEmission = st[4] :: number
		trail.LightInfluence = 0
		trail.FaceCamera = true
		trail.Transparency = NumberSequence.new(0.25, 1)
		trail.WidthScale = NumberSequence.new(1, 0.1)
		trail.Parent = part
		out[i] = trail
	end
	return out
end

export type Mover = { move: (cf: CFrame, dt: number) -> (), finish: () -> (), destroy: () -> () }

function MagnetVfx.newScrap(size: number): Mover
	local rail = VfxKit.holder("ScrapShot")
	local part = scrapPart(size * 1.3, rail)
	MagnetVfx.trails(rail, size * 0.35)
	local spin = CFrame.identity
	local axis = rng:NextUnitVector()
	return {
		move = function(cf: CFrame, dt: number)
			spin = spin * CFrame.fromAxisAngle(axis, 16 * dt)
			rail.CFrame = cf
			part.CFrame = CFrame.new(cf.Position) * spin
		end,
		finish = function()
			part.Transparency = 1
			task.delay(0.4, function()
				rail:Destroy()
			end)
		end,
		destroy = function()
			rail:Destroy()
		end,
	}
end

-- Where the buildings will land: the exact radius, a second ring closing in as the time runs out ----------

export type Telegraph = { update: (progress: number, dt: number) -> (), destroy: () -> () }

local SEGMENTS = 28

function MagnetVfx.newTelegraph(pos: Vector3, radius: number): Telegraph
	local folder = Instance.new("Folder")
	folder.Name = "Telegraph"
	folder.Parent = VfxKit.folder()
	local function ring(width: number, color: Color3, lift: number): { Part }
		local out = {}
		for i = 1, SEGMENTS do
			local p = VfxKit.holder("Mark", folder)
			p.Transparency = 0.15
			p.Material = if color == BLACK then Enum.Material.SmoothPlastic else Enum.Material.Neon
			p.Color = color
			p.Size = Vector3.new(width, 0.08 + lift, 1)
			out[i] = p
		end
		return out
	end
	local function lay(list: { Part }, r: number, turn: number, share: number)
		local parts, frames = {}, {}
		local arc = 2 * math.pi / SEGMENTS
		for i, p in list do
			local a = i * arc + turn
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			p.Size = Vector3.new(p.Size.X, p.Size.Y, 2 * r * math.sin(arc / 2) * share)
			table.insert(parts, p)
			table.insert(frames, CFrame.lookAt(pos + dir * r + Vector3.new(0, 0.1, 0), pos + dir * r + Vector3.new(-dir.Z, 0.1, dir.X)))
		end
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	local edge, under, closing = ring(0.7, VIOLET, 0.04), ring(2, BLACK, 0), ring(0.45, LILAC, 0.06)
	local shade = VfxKit.holder("Shade", folder)
	shade.Shape = Enum.PartType.Cylinder
	shade.Color = BLACK
	shade.Material = Enum.Material.SmoothPlastic
	shade.CFrame = CFrame.new(pos + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	local turn = 0
	return {
		update = function(progress: number, dt: number)
			turn += dt * 0.35
			lay(edge, radius, turn, 0.72)
			lay(under, radius, 0, 1.03)
			lay(closing, math.max(radius * (1 - progress), 0.5), -turn * 2, 0.6)
			-- the shadow of what is coming down
			local d = radius * 2 * (0.25 + 0.7 * progress)
			shade.Size = Vector3.new(0.06, d, d)
			shade.Transparency = 0.85 - 0.4 * progress
		end,
		destroy = function()
			folder:Destroy()
		end,
	}
end

return MagnetVfx

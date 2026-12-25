--!strict
-- What El Colorado holds and what his moves look like: the red hammer with the yellow handle (the proportions of the
-- owner's own model, marreta_jogo.obj), the squeeze horn (rubber bulb, brass cornet), its waves, the paralysis with the
-- blows it keeps, and the impacts. Client only. Comic but short: small bursts, and only the release and the last blow
-- of the special are big.

local ShapeFx = require(script.Parent.ShapeFx)
local VfxKit = require(script.Parent.VfxKit)

local ColoradoVfx = {}

local CREAM = Color3.fromRGB(255, 244, 214)
local GOLD = Color3.fromRGB(255, 190, 52)
local ORANGE = Color3.fromRGB(226, 104, 26)
local DARK = Color3.fromRGB(34, 16, 10)
local DUST = Color3.fromRGB(92, 84, 76)
local PALE = Color3.fromRGB(128, 118, 106)

local RED = Color3.fromRGB(186, 26, 28)
local RED_LOW = Color3.fromRGB(150, 18, 22)
local YELLOW = Color3.fromRGB(240, 184, 36)
local YELLOW_LOW = Color3.fromRGB(206, 148, 24)
local BRASS = Color3.fromRGB(214, 164, 66)
local BRASS_LOW = Color3.fromRGB(158, 112, 40)
local RUBBER = Color3.fromRGB(30, 28, 30)

local rng = Random.new()
local HIT = { GOLD, CREAM, ORANGE }
-- the same for shapes that shine: Neon turns the plain gold into lemon
local SHINE = { Color3.fromRGB(216, 112, 14), CREAM, Color3.fromRGB(208, 78, 12) }
local RUBBLE = { DUST, GOLD, PALE, RED }

-- The soft parts: dust and the flash, particles with the game's own pictures.
local TEX = VfxKit.TEX
local HAZE = Color3.fromRGB(226, 214, 192)
local function dust(count: number, from: number, to: number, reach: number, life: number, up: number?): VfxKit.Layer
	return {
		tex = TEX.smoke, color = { HAZE, PALE }, size = { { 0, from }, { 0.35, to * 0.8 }, { 1, to } }, alpha = { { 0, 0.45 }, { 0.35, 0.62 }, { 1, 1 } },
		life = { life * 0.7, life }, speed = { reach * 0.8, reach * 1.8 }, spread = 85, drag = 3.2, accel = Vector3.new(0, up or 2, 0),
		lit = 1, turned = true, spin = 35, count = count, z = -0.4,
	}
end
local function star(size: number): VfxKit.Layer
	return { tex = TEX.spark, color = { CREAM, GOLD }, size = { { 0, size }, { 1, size * 0.3 } }, alpha = { { 0, 0 }, { 1, 0.3 } }, life = { 0.1 }, light = 0.8, turned = true, flash = true, z = 1 }
end
local function glow(size: number, life: number): VfxKit.Layer
	return { tex = TEX.glow, color = { GOLD, ORANGE }, size = { { 0, size }, { 1, size * 0.5 } }, alpha = { { 0, 0.25 }, { 1, 1 } }, life = { life }, light = 0.7, flash = true, z = 0.5 }
end
local SOFT: { [string]: VfxKit.Effect } = {
	Knock = { layers = { star(6), glow(7, 0.16), dust(8, 0.7, 3.2, 8, 0.65) }, light = { color = GOLD, range = 12, seconds = 0.16 } },
	Tap = { layers = { star(7), glow(6, 0.14) }, light = { color = GOLD, range = 10, seconds = 0.14 } },
	Release = { layers = { star(19), glow(20, 0.22), dust(12, 2, 6.5, 26, 0.85, 3) }, light = { color = GOLD, range = 34, seconds = 0.26 } },
	Launch = { layers = { star(15), glow(14, 0.2), dust(10, 1.5, 5, 22, 0.75) }, light = { color = GOLD, range = 28, seconds = 0.22 } },
	Pop = { layers = { dust(5, 0.4, 1.7, 3, 0.4) } },
}

-- Every effect: the hard parts are shapes (ShapeFx): `up` is where it points, `s` its size.
local EFFECTS: { [string]: (at: Vector3, up: Vector3, s: number) -> () } = {
	-- the hammer on the ground: small on purpose
	Knock = function(at, up, s)
		ShapeFx.ring(at, up, { from = 1, to = 7 * s, width = 0.5, life = 0.3, color = CREAM })
		ShapeFx.ring(at, up, { from = 0.6, to = 4.6 * s, width = 0.3, life = 0.3, color = GOLD, delay = 0.05 })
		ShapeFx.spikes(at, up, { count = 7, long = 3.4 * s, thick = 0.26, life = 0.2, colors = SHINE, spread = 72 })
		ShapeFx.chips(at, up, { count = 8, size = 0.34 * s, speed = 24, life = 0.5, colors = RUBBLE, spread = 62 })
	end,
	-- the hammer on somebody
	Tap = function(at, up, s)
		ShapeFx.ring(at, up, { from = 0.8, to = 4.4 * s, width = 0.4, life = 0.22, color = GOLD })
		ShapeFx.spikes(at, up, { count = 9, long = 3.6 * s, thick = 0.28, life = 0.2, colors = SHINE })
		ShapeFx.chips(at, up, { count = 6, size = 0.3 * s, speed = 28, life = 0.4, colors = HIT, spread = 70 })
	end,
	-- one wave of the horn: circles that travel and open (110 studs a second, for 36 studs)
	Wave = function(at, up, s)
		for i, c in { CREAM, GOLD, CREAM, ORANGE } do
			ShapeFx.ring(at, up, { from = 0.8 * s, to = (11.5 - i * 1.5) * s, width = 0.62 - i * 0.09, life = 0.33, color = c, travel = 110, delay = (i - 1) * 0.045 })
		end
		ShapeFx.spikes(at, up, { count = 6, long = 3, thick = 0.16, life = 0.16, colors = SHINE, spread = 38, from = 0.8 })
	end,
	-- the sound closes around somebody
	Lock = function(at, up, s)
		for i, tilt in { up, Vector3.new(0.8, 0.6, 0), Vector3.new(-0.5, 0.6, 0.7) } do
			ShapeFx.ring(at, tilt, { from = 8.5 * s, to = 2.6 * s, width = 0.34, life = 0.26, color = if i == 2 then CREAM else GOLD, delay = (i - 1) * 0.04 })
		end
		ShapeFx.chips(at, up, { count = 6, size = 0.26, speed = 12, life = 0.4, colors = HIT, spread = 180, drop = 6, delay = 0.2 })
	end,
	-- a blow that is being kept: hardly anything
	Kept = function(at, up, s)
		ShapeFx.ring(at, up, { from = 0.3, to = 1.9 * s, width = 0.18, life = 0.2, color = CREAM })
		ShapeFx.chips(at, up, { count = 3, size = 0.2, speed = 9, life = 0.28, colors = HIT, spread = 180, drop = 10 })
	end,
	-- everything at once
	Release = function(at, up, s)
		ShapeFx.ring(at, up, { from = 2, to = 17 * s, width = 0.8, life = 0.42, color = CREAM })
		ShapeFx.ring(at, up, { from = 1.5, to = 12 * s, width = 0.6, life = 0.42, color = ORANGE, delay = 0.05 })
		ShapeFx.ring(at, Vector3.new(0.75, 0.5, 0.4), { from = 2, to = 11 * s, width = 0.7, life = 0.36, color = GOLD })
		ShapeFx.ring(at, Vector3.new(-0.6, 0.5, 0.6), { from = 2, to = 9 * s, width = 0.45, life = 0.36, color = CREAM, delay = 0.03 })
		ShapeFx.spikes(at, up, { count = 18, long = 10 * s, thick = 0.62, life = 0.3, colors = SHINE, from = 1.5 })
		ShapeFx.chips(at, up, { count = 22, size = 0.62 * s, speed = 58, life = 0.75, colors = { GOLD, ORANGE, CREAM, RED }, spread = 180 })
	end,
	-- the last blow of the special (`up` = where the victim goes)
	Launch = function(at, up, s)
		ShapeFx.ring(at, up, { from = 1.5, to = 9 * s, width = 0.5, life = 0.36, color = CREAM })
		for i, c in { GOLD, CREAM, ORANGE } do
			ShapeFx.ring(at, up, { from = 1.4, to = (7.5 - i) * s, width = 0.6 - i * 0.1, life = 0.34, color = c, travel = 70, delay = 0.03 + i * 0.05 })
		end
		ShapeFx.spikes(at, up, { count = 10, long = 13 * s, thick = 0.6, life = 0.3, colors = SHINE, spread = 26, from = 1.5 })
		ShapeFx.spikes(at, up, { count = 9, long = 5.5 * s, thick = 0.4, life = 0.22, colors = SHINE, from = 1 })
		ShapeFx.chips(at, up, { count = 18, size = 0.5 * s, speed = 74, life = 0.6, colors = { GOLD, ORANGE, CREAM, RED }, spread = 42 })
	end,
}

function ColoradoVfx.play(name: string, pos: Vector3, up: Vector3?, scale: number?)
	local way = if up and up.Magnitude > 1e-3 then up.Unit else Vector3.yAxis
	local shapes, soft = EFFECTS[name], SOFT[name]
	if shapes then
		shapes(pos, way, scale or 1)
	end
	if soft then
		VfxKit.play(`Colorado{name}`, soft, VfxKit.onSurface(pos, way), scale)
	end
end

-- Props ------------------------------------------------------------------------------------------------------
-- One anchored core carries the rest, welded: moving a prop is one CFrame a frame.

type Builder = { core: Part, add: (shape: Enum.PartType, size: Vector3, at: CFrame, color: Color3) -> Part }
export type Prop = { model: Model, core: Part, set: (cf: CFrame) -> (), show: (on: boolean) -> (), shown: () -> boolean, destroy: () -> () }

local function builder(name: string, parent: Instance?): (Builder, Prop)
	local model = Instance.new("Model")
	model.Name = name
	local core = VfxKit.holder("Core", model)
	model.PrimaryPart = core
	local on = false
	local home = parent
	local b: Builder = {
		core = core,
		add = function(shape, size, at, color)
			local p = Instance.new("Part")
			p.Shape = shape
			p.Size = size
			p.Color = color
			p.Material = Enum.Material.SmoothPlastic
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
			p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
			p.Massless = true
			p.CastShadow = math.max(size.X, size.Y, size.Z) > 0.8
			p.CFrame = core.CFrame * at
			local w = Instance.new("Weld")
			w.Part0, w.Part1, w.C0 = core, p, at
			w.Parent = p
			p.Parent = model
			return p
		end,
	}
	return b, {
		model = model,
		core = core,
		set = function(cf)
			core.CFrame = cf
		end,
		show = function(want)
			if want ~= on or (want and model.Parent == nil) then
				on = want
				model.Parent = if want then home or VfxKit.folder() else nil
			end
		end,
		shown = function()
			return on
		end,
		destroy = function()
			model:Destroy()
		end,
	}
end

local ALONG_X = CFrame.identity
local ALONG_Y = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder's axis is its X
local ALONG_Z = CFrame.Angles(0, math.pi / 2, 0)

ColoradoVfx.HAMMER = 1.4 -- times the size of the model he made

-- The hammer: origin where the hands hold it, the head along X, up the handle = +Y.
function ColoradoVfx.newHammer(parent: Instance?, size: number?): Prop
	local b, prop = builder("ChipoteChillon", parent)
	local s = (size or 1) * ColoradoVfx.HAMMER
	local GRIP = 0.46 -- up the handle
	local function tube(axis: CFrame, from: number, to: number, r: number, color: Color3)
		local mid = (from + to) / 2
		local at = if axis == ALONG_X then CFrame.new(mid, 2.04 - GRIP, 0) else CFrame.new(0, mid - GRIP, 0)
		b.add(Enum.PartType.Cylinder, Vector3.new(to - from, r * 2, r * 2) * s, CFrame.new(at.Position * s) * axis, color)
	end
	-- handle
	tube(ALONG_Y, 0.04, 0.16, 0.1, YELLOW_LOW)
	tube(ALONG_Y, 0.1, 0.86, 0.08, YELLOW_LOW)
	for i = 0, 5 do
		tube(ALONG_Y, 0.2 + i * 0.125 - 0.03, 0.2 + i * 0.125 + 0.03, 0.098, YELLOW)
	end
	tube(ALONG_Y, 0.86, 1.1, 0.115, YELLOW)
	tube(ALONG_Y, 1.08, 1.36, 0.134, YELLOW)
	tube(ALONG_Y, 1.34, 2.53, 0.152, YELLOW)
	-- head
	tube(ALONG_X, -0.33, 0.33, 0.36, RED_LOW)
	b.add(Enum.PartType.Block, Vector3.new(0.34, 0.8, 0.8) * s, CFrame.new(0, (2.04 - GRIP) * s, 0), RED)
	for _, side in { -1, 1 } do
		local function part(from: number, to: number, r: number, color: Color3)
			tube(ALONG_X, math.min(from * side, to * side), math.max(from * side, to * side), r, color)
		end
		part(0.2, 0.36, 0.415, RED)
		part(0.28, 0.34, 0.448, RED_LOW)
		part(0.34, 0.885, 0.405, RED)
		for _, x in { 0.43, 0.52, 0.605, 0.69, 0.78 } do
			part(x - 0.022, x + 0.022, 0.438, RED_LOW)
		end
		part(0.88, 0.912, 0.388, RED)
		part(0.9, 0.93, 0.35, RED_LOW)
	end
	return prop
end

-- The head never goes into the floor: the handle turns up in the hands just enough for it to lie on top (pure; tested).
function ColoradoVfx.overFloor(cf: CFrame, floorY: number, front: Vector3, size: number?): CFrame
	local s = (size or 1) * ColoradoVfx.HAMMER
	local long, radius = 1.58 * s, 0.45 * s
	local up, side = cf.YVector, cf.XVector
	local least = (floorY + radius + 0.93 * s * math.abs(side.Y) - cf.Position.Y) / long
	if up.Y >= least then
		return cf
	end
	local y = math.clamp(least, -0.98, 0.98)
	local flat = Vector3.new(up.X, 0, up.Z)
	flat = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(front.X, 0, front.Z).Unit
	local turned = flat * math.sqrt(1 - y * y) + Vector3.new(0, y, 0)
	-- the smallest turn that takes the old handle there
	local axis = up:Cross(turned)
	if axis.Magnitude < 1e-4 then
		return cf
	end
	return CFrame.new(cf.Position) * CFrame.fromAxisAngle(axis.Unit, up:Angle(turned)) * cf.Rotation
end

export type HornProp = Prop & { squeeze: (amount: number) -> (), mouth: () -> Vector3 }

-- The horn: origin on the tube just ahead of the bulb, the cornet towards -Z, the rubber bulb behind.
function ColoradoVfx.newHorn(parent: Instance?): HornProp
	local b, prop = builder("Buzina", parent)
	local BULB = Vector3.new(0.92, 0.92, 1.02)
	local bulbAt = CFrame.new(0, 0, 0.98)
	local bulb = b.add(Enum.PartType.Ball, Vector3.one, bulbAt, RUBBER)
	local mesh = Instance.new("SpecialMesh") -- so it can be pressed flat
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = BULB
	mesh.Parent = bulb
	local function tube(from: number, to: number, r: number, color: Color3) -- distances ahead of the hand
		b.add(Enum.PartType.Cylinder, Vector3.new(to - from, r * 2, r * 2), CFrame.new(0, 0, -(from + to) / 2) * ALONG_Z, color)
	end
	tube(-0.62, -0.44, 0.2, BRASS_LOW)
	tube(-0.5, 0.62, 0.115, BRASS)
	tube(-0.1, -0.02, 0.165, BRASS_LOW)
	tube(0.5, 0.58, 0.165, BRASS_LOW)
	local radii = { 0.15, 0.185, 0.23, 0.29, 0.37, 0.48, 0.62 }
	for i, r in radii do
		tube(0.6 + (i - 1) * 0.115, 0.6 + i * 0.115 + 0.01, r, if i % 2 == 0 then BRASS else BRASS:Lerp(BRASS_LOW, 0.18))
	end
	tube(1.4, 1.46, 0.67, BRASS)
	tube(1.455, 1.475, 0.54, DARK) -- the dark inside of the cornet
	local out: any = prop
	out.squeeze = function(amount: number)
		local k = math.clamp(amount, 0, 1)
		mesh.Scale = Vector3.new(BULB.X * (1 - 0.42 * k), BULB.Y * (1 + 0.12 * k), BULB.Z * (1 + 0.16 * k))
	end
	out.mouth = function(): Vector3
		return prop.core.CFrame * Vector3.new(0, 0, -1.6)
	end
	return out
end

-- Where the hammer is in the hands. `two`: both hold it; `roll`: turn about the handle (0 = the head points the way an
-- overhead blow goes, 90 = across, for blows from the side); `tip`: degrees the handle leans back from the forearms.
function ColoradoVfx.inHands(right: BasePart, left: BasePart?, two: boolean, roll: number, tip: number): CFrame
	local hand = right.CFrame * Vector3.new(0, -right.Size.Y * 0.42, 0)
	local down, front = -right.CFrame.UpVector, right.CFrame.LookVector
	if two and left then
		local other = left.CFrame * Vector3.new(0, -left.Size.Y * 0.42, 0)
		if (other - hand).Magnitude < right.Size.Y * 1.5 then
			hand = (hand + other) / 2
			local d, f = down - left.CFrame.UpVector, front + left.CFrame.LookVector
			down = if d.Magnitude > 0.3 then d.Unit else down
			front = if f.Magnitude > 0.3 then f.Unit else front
		end
	end
	front = front - down * front:Dot(down)
	front = if front.Magnitude > 1e-3 then front.Unit else right.CFrame.LookVector
	local a = math.rad(tip)
	local up = down * math.cos(a) + front * math.sin(a)
	local face = front * math.cos(a) - down * math.sin(a) -- the way the head strikes, square to the handle
	return CFrame.fromMatrix(hand, face, up) * CFrame.Angles(0, math.rad(roll), 0)
end

-- The paralysis ----------------------------------------------------------------------------------------------
-- A thin ring of sound that closes in as the time runs out, and one small golden cube for every blow kept.

export type Hold = { update: (at: Vector3, hits: number, left: number, dt: number) -> (), release: (at: Vector3) -> (), destroy: () -> () }

local MOST = 14 -- cubes: more blows than this only make them faster

function ColoradoVfx.newHold(size: number): Hold
	local part = VfxKit.holder("Paralysis")
	local rings = { ShapeFx.circle(GOLD, part), ShapeFx.circle(CREAM, part), ShapeFx.circle(ORANGE, part) }
	local cubes: { Part } = {}
	local t, spin = 0, 0
	local function place(at: Vector3, hits: number, left: number)
		for i, c in cubes do
			local a = spin + i / #cubes * math.pi * 2
			local r = (2.7 + 1.3 * left) * size
			local y = math.sin(t * 2.2 + i * 1.7) * 0.5 * size
			c.CFrame = CFrame.new(at + Vector3.new(math.cos(a) * r, y, math.sin(a) * r)) * CFrame.Angles(t * 2 + i, t * 1.4, 0)
		end
	end
	return {
		update = function(at, hits, left, dt)
			t += dt
			spin += dt * (0.8 + math.min(hits, 40) * 0.07)
			part.CFrame = CFrame.new(at)
			local pulse = 1 + math.sin(t * 9) * 0.03
			for i, r in rings do -- three hoops that turn slowly and close in as the time runs out
				local turn = CFrame.Angles(0, t * (0.7 + i * 0.25), 0) * CFrame.Angles(math.rad(14 + i * 22) * (if i == 2 then -1 else 1), 0, 0)
				r.set(CFrame.new(at) * turn, (2.5 + 1.1 * left + i * 0.22) * size * pulse, (if i == 1 then 0.2 else 0.12) * size)
			end
			while #cubes < math.min(hits, MOST) do
				local c = VfxKit.holder("Kept", part)
				c.Size = Vector3.one * 0.34 * size
				c.Transparency = 0
				c.Color = if #cubes % 3 == 0 then CREAM else GOLD
				c.Material = if VfxKit.calm() then Enum.Material.SmoothPlastic else Enum.Material.Neon
				table.insert(cubes, c)
			end
			place(at, hits, left)
		end,
		release = function(at)
			for _, r in rings do
				r.destroy()
			end
			for i, c in cubes do -- they fall into the body one after the other
				local from = c.Position
				task.spawn(function()
					local start, seconds = os.clock() + (i - 1) * 0.022, 0.12
					while c.Parent do
						local k = (os.clock() - start) / seconds
						if k >= 1 then
							break
						elseif k > 0 then
							c.CFrame = CFrame.new(from:Lerp(at, k * k))
						end
						task.wait()
					end
					c:Destroy()
				end)
			end
			task.delay(1.2, function()
				part:Destroy()
			end)
		end,
		destroy = function()
			part:Destroy()
		end,
	}
end

-- A point on a body, for one of many quick impacts.
function ColoradoVfx.somewhere(at: Vector3, size: number): Vector3
	return at + Vector3.new(rng:NextNumber(-1.4, 1.4), rng:NextNumber(-1.8, 2), rng:NextNumber(-1.4, 1.4)) * size
end

return ColoradoVfx

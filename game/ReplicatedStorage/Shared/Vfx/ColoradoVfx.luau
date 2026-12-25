--!strict
-- What El Colorado holds and what his moves look like: the red hammer with the yellow handle (the proportions of the
-- owner's own model, marreta_jogo.obj), the squeeze horn (rubber bulb, brass cornet), its waves, the paralysis with the
-- blows it keeps, and the impacts. Client only. Comic but short: small bursts, and only the release and the last blow
-- of the special are big.

local VfxKit = require(script.Parent.VfxKit)

local ColoradoVfx = {}

local TEX = VfxKit.TEX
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

local EFFECTS: { [string]: VfxKit.Effect } = {
	-- the hammer on the ground or on somebody: small on purpose
	Knock = {
		layers = {
			{ tex = TEX.spark, color = { CREAM, GOLD }, size = { { 0, 6 }, { 1, 1 } }, alpha = { { 0, 0 }, { 1, 0.3 } }, life = { 0.08 }, light = 1, turned = true, flash = true, z = 1 },
			{ tex = TEX.ring, color = { CREAM, GOLD }, size = { { 0, 1.5 }, { 0.5, 8 }, { 1, 10 } }, alpha = { { 0, 0.1 }, { 1, 1 } }, life = { 0.24 }, light = 0.5, flat = true },
			{ tex = TEX.glow, color = { GOLD, ORANGE }, size = { { 0, 0.6 }, { 1, 0 } }, alpha = { { 0, 0 }, { 1, 0.7 } }, life = { 0.18, 0.36 }, speed = { 14, 30 }, spread = 75, drag = 3, accel = Vector3.new(0, -40, 0), light = 0.7, along = true, squash = 1.6, count = 9 },
			{ tex = TEX.smoke, color = { DUST, PALE }, size = { { 0, 1.6 }, { 1, 5 } }, alpha = { { 0, 0.5 }, { 1, 1 } }, life = { 0.45, 0.8 }, speed = { 6, 12 }, spread = 85, drag = 3, lit = 1, turned = true, count = 6, delay = 0.02, z = -0.4 },
		},
	},
	Tap = {
		layers = {
			{ tex = TEX.spark, color = { CREAM, GOLD }, size = { { 0, 6 }, { 1, 1 } }, alpha = { { 0, 0 }, { 1, 0.3 } }, life = { 0.09 }, light = 1, turned = true, flash = true, z = 1.4 },
			{ tex = TEX.ring, color = { CREAM, ORANGE }, size = { { 0, 1 }, { 1, 8 } }, alpha = { { 0, 0.1 }, { 1, 1 } }, life = { 0.18 }, light = 0.5, flat = true, z = 0.5 },
			{ tex = TEX.glow, color = { CREAM, GOLD }, size = { { 0, 0.7 }, { 1, 0 } }, alpha = { { 0, 0 }, { 1, 0.7 } }, life = { 0.16, 0.34 }, speed = { 22, 48 }, spread = 55, drag = 3, light = 0.7, along = true, squash = 1.8, count = 10 },
		},
	},
	-- one wave of the horn: thin rings that travel and open (up axis = where it goes; 110 studs a second for 36 studs)
	Wave = {
		layers = {
			{ tex = TEX.fine, color = { CREAM, GOLD }, size = { { 0, 1.6 }, { 1, 21 } }, alpha = { { 0, 0 }, { 0.75, 0.15 }, { 1, 1 } }, life = { 0.33 }, speed = { 110 }, light = 0.5, flat = true },
			{ tex = TEX.ring, color = { CREAM, CREAM }, size = { { 0, 1.2 }, { 1, 17 } }, alpha = { { 0, 0.3 }, { 0.75, 0.55 }, { 1, 1 } }, life = { 0.33 }, speed = { 104 }, light = 0.2, flat = true, delay = 0.04 },
			{ tex = TEX.fine, color = { GOLD, ORANGE }, size = { { 0, 1 }, { 1, 15 } }, alpha = { { 0, 0.05 }, { 0.75, 0.25 }, { 1, 1 } }, life = { 0.33 }, speed = { 100 }, light = 0.4, flat = true, delay = 0.08 },
			{ tex = TEX.fine, color = { DARK }, size = { { 0, 2 }, { 1, 24 } }, alpha = { { 0, 0.7 }, { 1, 1 } }, life = { 0.33 }, speed = { 106 }, flat = true, z = -0.6 },
			{ tex = TEX.smoke, color = { CREAM }, size = { { 0, 0.8 }, { 1, 2.6 } }, alpha = { { 0, 0.7 }, { 1, 1 } }, life = { 0.18, 0.3 }, speed = { 12, 24 }, spread = 14, drag = 3, turned = true, count = 3 },
		},
	},
	-- the sound closes around somebody
	Lock = {
		layers = {
			{ tex = TEX.fine, color = { GOLD, CREAM }, size = { { 0, 17 }, { 1, 5 } }, alpha = { { 0, 1 }, { 0.4, 0.2 }, { 1, 0 } }, life = { 0.2 }, light = 0.6, z = 1 },
			{ tex = TEX.glow, color = { DARK }, size = { { 0, 11 }, { 1, 8 } }, alpha = { { 0, 0.5 }, { 1, 1 } }, life = { 0.35 }, z = -1 },
			{ tex = TEX.spark, color = { CREAM, GOLD }, size = { { 0, 8 }, { 1, 1 } }, alpha = { { 0, 0 }, { 1, 0.4 } }, life = { 0.09 }, light = 1, flash = true, delay = 0.18, z = 1.5 },
		},
		light = { color = GOLD, range = 14, seconds = 0.3, bright = 3 },
	},
	-- a blow that is being kept: hardly anything
	Kept = {
		layers = {
			{ tex = TEX.fine, color = { CREAM, GOLD }, size = { { 0, 1 }, { 1, 4.5 } }, alpha = { { 0, 0.2 }, { 1, 1 } }, life = { 0.2 }, light = 0.4, z = 1.4 },
		},
	},
	-- everything at once
	Release = {
		layers = {
			{ tex = TEX.glow, color = { DARK }, size = { { 0, 17 }, { 1, 26 } }, alpha = { { 0, 0.2 }, { 1, 1 } }, life = { 0.32 }, z = -2 },
			{ tex = TEX.spark, color = { CREAM, GOLD }, size = { { 0, 24 }, { 1, 3 } }, alpha = { { 0, 0 }, { 1, 0.3 } }, life = { 0.1 }, light = 1, turned = true, flash = true, z = 3 },
			{ tex = TEX.ring, color = { CREAM, ORANGE }, size = { { 0, 3 }, { 0.4, 25 }, { 1, 33 } }, alpha = { { 0, 0 }, { 0.5, 0.4 }, { 1, 1 } }, life = { 0.38 }, light = 0.6, flat = true, count = 2 },
			{ tex = TEX.ring, color = { CREAM, GOLD }, size = { { 0, 3 }, { 0.5, 17 }, { 1, 22 } }, alpha = { { 0, 0.1 }, { 1, 1 } }, life = { 0.3 }, light = 0.6, z = 1 },
			{ tex = TEX.puff, color = { GOLD, ORANGE }, size = { { 0, 4 }, { 0.3, 11 }, { 1, 15 } }, alpha = { { 0, 0.1 }, { 0.4, 0.4 }, { 1, 1 } }, life = { 0.3, 0.5 }, speed = { 6, 20 }, spread = 180, drag = 4, light = 0.4, turned = true, spin = 60, count = 8, z = 1 },
			{ tex = TEX.glow, color = { CREAM, ORANGE }, size = { { 0, 1.5 }, { 1, 0 } }, alpha = { { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } }, life = { 0.35, 0.8 }, speed = { 36, 90 }, spread = 180, drag = 2.6, accel = Vector3.new(0, -60, 0), light = 0.8, along = true, squash = 1.8, count = 24 },
			{ tex = TEX.smoke, color = { DUST, PALE }, size = { { 0, 4 }, { 1, 16 } }, alpha = { { 0, 0.45 }, { 1, 1 } }, life = { 0.8, 1.5 }, speed = { 10, 26 }, spread = 180, drag = 2.6, lit = 1, turned = true, spin = 25, count = 10, delay = 0.05, z = -1 },
		},
		light = { color = GOLD, range = 34, seconds = 0.4, bright = 5 },
	},
	-- the last blow of the special (up axis = where the victim goes)
	Launch = {
		layers = {
			{ tex = TEX.glow, color = { DARK }, size = { { 0, 14 }, { 1, 22 } }, alpha = { { 0, 0.2 }, { 1, 1 } }, life = { 0.3 }, z = -2 },
			{ tex = TEX.spark, color = { CREAM, GOLD }, size = { { 0, 22 }, { 1, 3 } }, alpha = { { 0, 0 }, { 1, 0.3 } }, life = { 0.1 }, light = 1, turned = true, flash = true, z = 3 },
			{ tex = TEX.ring, color = { CREAM, ORANGE }, size = { { 0, 3 }, { 0.4, 21 }, { 1, 28 } }, alpha = { { 0, 0 }, { 0.5, 0.35 }, { 1, 1 } }, life = { 0.36 }, light = 0.6, flat = true, count = 2 },
			{ tex = TEX.ring, color = { CREAM, GOLD }, size = { { 0, 2 }, { 1, 15 } }, alpha = { { 0, 0.1 }, { 1, 1 } }, life = { 0.34 }, speed = { 60 }, light = 0.6, flat = true, delay = 0.05 },
			{ tex = TEX.glow, color = { CREAM, ORANGE }, size = { { 0, 1.4 }, { 1, 0 } }, alpha = { { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } }, life = { 0.3, 0.6 }, speed = { 60, 140 }, spread = 22, drag = 2.4, light = 0.8, along = true, squash = 2.2, count = 22 },
			{ tex = TEX.smoke, color = { DUST, PALE }, size = { { 0, 4 }, { 1, 15 } }, alpha = { { 0, 0.45 }, { 1, 1 } }, life = { 0.8, 1.4 }, speed = { 14, 40 }, spread = 60, drag = 2.6, lit = 1, turned = true, spin = 25, count = 10, delay = 0.04, z = -1 },
		},
		light = { color = GOLD, range = 32, seconds = 0.35, bright = 5 },
	},
	-- the hammer or the horn comes out of nowhere
	Pop = {
		layers = {
			{ tex = TEX.smoke, color = { CREAM, PALE }, size = { { 0, 1 }, { 1, 3 } }, alpha = { { 0, 0.55 }, { 1, 1 } }, life = { 0.22, 0.36 }, speed = { 4, 8 }, spread = 180, drag = 4, turned = true, count = 4 },
		},
	},
}

function ColoradoVfx.play(name: string, pos: Vector3, up: Vector3?, scale: number?)
	local effect = EFFECTS[name]
	if effect then
		VfxKit.play(`Colorado{name}`, effect, VfxKit.onSurface(pos, up or Vector3.yAxis), scale)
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
	local rings = {}
	for i, y in { 1.1, -1.4 } do
		local a = VfxKit.attach(part, Vector3.new(0, y, 0) * size)
		rings[i] = VfxKit.emitter(a, {
			tex = TEX.fine, color = { CREAM, GOLD }, size = { { 0, 4.4 }, { 0.5, 6 }, { 1, 6.6 } }, alpha = { { 0, 1 }, { 0.25, 0.4 }, { 1, 1 } }, life = { 0.55 },
			speed = { 0.02 }, light = 0.4, flat = true, locked = true, rate = 7,
		}, size)
		rings[i].Rate = 6 -- few enough for a phone too
		rings[i].Enabled = true
	end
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
				r.Enabled = false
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

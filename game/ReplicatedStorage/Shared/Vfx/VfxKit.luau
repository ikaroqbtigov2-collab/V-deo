--!strict
-- Building blocks of the hero effects (client only): pooled one-shot effects made of timed particle
-- layers, energy beams, jagged arcs, short lights and burn marks. The pictures are the game's own (AssetIds.Particles):
-- the owner finds the engine's ugly, so never rbxasset://textures/particles.
--
-- Rules the effects follow: about five colours each; a dark layer under every bright one; white only in
-- thin cores; the flash lasts under a tenth of a second and smoke and embers outlive it.
-- setOptions: reduceFlashes drops the layers marked `flash` and the lights; phones emit half.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local AssetIds = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("AssetIds"))
local Quality = require(script.Parent.Parent:WaitForChild("Util"):WaitForChild("Quality"))

local VfxKit = {}

local OWN = AssetIds.Particles
VfxKit.TEX = {
	glow = OWN.Glow, -- soft round light
	puff = OWN.Blast, -- a ball of fire that bursts, cools and is eaten away
	smoke = OWN.Smoke,
	spark = OWN.Star, -- flash with thin points
	fire = OWN.Fire,
	glass = OWN.Glass,
}
-- The sheets: one run through the 16 frames in a particle's life, or a loop at so many frames a second.
local SHEETS: { [string]: number } = { [OWN.Smoke] = 0, [OWN.Blast] = 0, [OWN.Fire] = 18 }
-- How much bigger a picture is drawn, so that what it shows is as big as the size asked for.
local FIT: { [string]: number } = { [OWN.Smoke] = 1.3, [OWN.Blast] = 1.2, [OWN.Glow] = 1.25, [OWN.Star] = 1.25 }
local ALONG = Enum.ParticleOrientation.VelocityParallel

export type Curve = { { number } } -- { time 0..1, value }
export type Layer = {
	tex: string,
	color: { Color3 }, -- one, or start -> end
	size: Curve,
	alpha: Curve, -- transparency over life
	life: { number },
	speed: { number }?,
	spread: number?,
	drag: number?,
	accel: Vector3?,
	light: number?, -- LightEmission
	lit: number?, -- LightInfluence
	bright: number?,
	spin: number?,
	turned: boolean?, -- random start rotation
	along: boolean?, -- stretched along the way it moves (sparks)
	squash: number?,
	dir: Enum.NormalId?,
	z: number?,
	locked: boolean?,
	count: number?, -- one-shot effects
	delay: number?,
	rate: number?, -- running emitters
	flash: boolean?,
}
export type Effect = { layers: { Layer }, light: { color: Color3, range: number, seconds: number, bright: number? }? }

local mobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local function density(): number
	return Quality.pick(0.35, 0.5, 1) * Quality.dustShare()
end
local reduceFlashes = false
local folder: Folder? = nil
local rng = Random.new()

VfxKit.mobile = mobile

function VfxKit.setOptions(o: { reduceFlashes: boolean? })
	if o.reduceFlashes ~= nil then
		reduceFlashes = o.reduceFlashes
	end
end

function VfxKit.calm(): boolean
	return reduceFlashes
end

function VfxKit.folder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "HeroFx"
	f.Parent = Workspace
	folder = f
	return f
end

-- An invisible, anchored part that carries effects.
function VfxKit.holder(name: string, parent: Instance?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.one * 0.2
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent or VfxKit.folder()
	return p
end

function VfxKit.attach(parent: BasePart, offset: Vector3?): Attachment
	local a = Instance.new("Attachment")
	a.Position = offset or Vector3.zero
	a.Parent = parent
	return a
end

local function numbers(curve: Curve, scale: number): NumberSequence
	local keys = {}
	for _, k in curve do
		table.insert(keys, NumberSequenceKeypoint.new(k[1], k[2] * scale))
	end
	return NumberSequence.new(keys)
end

local function colors(list: { Color3 }): ColorSequence
	return if #list == 1 then ColorSequence.new(list[1]) else ColorSequence.new(list[1], list[2])
end

-- Gives an emitter one of our pictures, with its frames if it is a sheet.
function VfxKit.dress(e: ParticleEmitter, tex: string)
	e.Texture = tex
	local rate = SHEETS[tex]
	if rate == nil then
		return
	end
	e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	if rate > 0 then
		e.FlipbookMode = Enum.ParticleFlipbookMode.Loop
		e.FlipbookFramerate = NumberRange.new(rate * 0.85, rate * 1.15)
		e.FlipbookStartRandom = true
	else
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
end

-- The pictures as they are written in the place (builders/fx_textures.luau): an emitter for each one.
local templates: { [string]: ParticleEmitter } = {}
local function ready(tex: string): ParticleEmitter
	local from = templates[tex]
	if from == nil then
		local folder = ReplicatedStorage:FindFirstChild("FxTextures")
		for name, id in OWN do
			local found = if folder then folder:FindFirstChild(name) else nil
			if found and found:IsA("ParticleEmitter") then
				templates[id] = found
			end
		end
		from = templates[tex]
	end
	if from then
		return from:Clone()
	end
	local e = Instance.new("ParticleEmitter")
	VfxKit.dress(e, tex)
	return e
end

local WAITS = { 0, 4, 15, 45 }
-- Loads every picture on joining, so that the first hit already shows it. Tries again if one fails, and says
-- in the console (F9) which one.
function VfxKit.preload()
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild("FxTextures", 10)
		local left = if folder then folder:GetChildren() else {}
		for try, wait in WAITS do
			task.wait(wait)
			local missing = {}
			for _, item in left do
				ContentProvider:PreloadAsync({ item }, function(_, status: Enum.AssetFetchStatus)
					if status ~= Enum.AssetFetchStatus.Success then
						table.insert(missing, item)
						if try == #WAITS then
							warn(`[Efeitos] a textura {item.Name} não carregou: {status.Name}`)
						end
					end
				end)
			end
			left = missing
			if #left == 0 then
				return
			end
		end
	end)
end

function VfxKit.emitter(parent: Instance, l: Layer, scale: number?): ParticleEmitter
	local s = scale or 1
	local e = ready(l.tex)
	e.Color = colors(l.color)
	e.Size = numbers(l.size, s * (FIT[l.tex] or 1))
	e.Transparency = numbers(l.alpha, 1)
	e.Lifetime = NumberRange.new(l.life[1], l.life[2] or l.life[1])
	local speed = l.speed or { 0.001 }
	e.Speed = NumberRange.new(speed[1] * s, (speed[2] or speed[1]) * s)
	local spread = l.spread or 0
	e.SpreadAngle = Vector2.new(spread, spread)
	e.Drag = l.drag or 0
	e.Acceleration = l.accel or Vector3.zero
	e.LightEmission = l.light or 0
	e.LightInfluence = l.lit or 0
	e.Brightness = l.bright or 1
	e.ZOffset = l.z or 0
	e.LockedToPart = l.locked == true
	e.EmissionDirection = l.dir or Enum.NormalId.Top
	if l.turned then
		e.Rotation = NumberRange.new(0, 360)
	end
	if l.spin then
		e.RotSpeed = NumberRange.new(-l.spin, l.spin)
	end
	if l.along then
		e.Orientation = ALONG
	end
	if l.squash then
		e.Squash = NumberSequence.new(l.squash)
	end
	e.Rate = (l.rate or 0) * density()
	e.Enabled = false
	e.Parent = parent
	return e
end

-- One-shot effects: a small pool of ready instances for each effect and size -----------------------------

type Ready = { part: Part, emitters: { ParticleEmitter }, light: PointLight?, freeAt: number }
local pools: { [string]: { Ready } } = {}
local MAX_READY = 10
local LIGHT = 0.4 -- the scene is dark: a little goes far

local function make(effect: Effect, scale: number): Ready
	local part = VfxKit.holder("Burst")
	local at = VfxKit.attach(part)
	local emitters = {}
	for _, l in effect.layers do
		table.insert(emitters, VfxKit.emitter(at, l, scale))
	end
	local light: PointLight? = nil
	if effect.light then
		local p = Instance.new("PointLight")
		p.Color = effect.light.color
		p.Range = math.min(effect.light.range * scale, 60)
		p.Brightness = 0
		p.Shadows = false
		p.Parent = at
		light = p
	end
	return { part = part, emitters = emitters, light = light, freeAt = 0 }
end

-- Plays `effect` at `cf` (its up axis = where the effect points). `id` names its pool.
function VfxKit.play(id: string, effect: Effect, cf: CFrame, scale: number?)
	local s = scale or 1
	local key = `{id}@{s}`
	local pool = pools[key]
	if pool == nil then
		pool = {}
		pools[key] = pool
	end
	local t = os.clock()
	local ready: Ready? = nil
	for i = #pool, 1, -1 do
		if pool[i].part.Parent == nil then
			table.remove(pool, i)
		elseif pool[i].freeAt <= t then
			ready = pool[i]
		end
	end
	if ready == nil then
		if #pool >= MAX_READY then
			return -- more than this at once is noise
		end
		ready = make(effect, s)
		table.insert(pool, ready :: Ready)
	end
	local r = ready :: Ready
	r.part.CFrame = cf
	local last = 0
	for i, l in effect.layers do
		if l.flash and reduceFlashes then
			continue
		end
		local delay = l.delay or 0
		last = math.max(last, delay + (l.life[2] or l.life[1]))
		local n = l.count or 1
		n = if n <= 2 then n else math.max(2, math.floor(n * density() + 0.5))
		if delay > 0 then
			task.delay(delay, function()
				r.emitters[i]:Emit(n)
			end)
		else
			r.emitters[i]:Emit(n)
		end
	end
	r.freeAt = t + last + 0.05
	local light, info = r.light, effect.light
	if light and info and not reduceFlashes then
		light.Brightness = (info.bright or 4) * LIGHT
		task.spawn(function()
			local left = info.seconds
			while left > 0 do
				left -= task.wait()
				light.Brightness = (info.bright or 4) * LIGHT * math.max(left / info.seconds, 0) ^ 1.5
			end
			light.Brightness = 0
		end)
	end
end

-- The frame an effect on a surface needs: up axis along the normal.
function VfxKit.onSurface(pos: Vector3, normal: Vector3): CFrame
	local up = if normal.Magnitude > 1e-3 then normal.Unit else Vector3.yAxis
	local side = if math.abs(up.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	local look = up:Cross(side).Unit
	return CFrame.fromMatrix(pos, look:Cross(up).Unit, up)
end

-- Beams --------------------------------------------------------------------------------------------------

export type BeamStyle = { width: number, tail: number?, color: Color3, alpha: number?, light: number?, tex: string?, z: number? }

function VfxKit.beam(parent: Instance, a0: Attachment, a1: Attachment, st: BeamStyle): Beam
	local b = Instance.new("Beam")
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.Width0 = st.width
	b.Width1 = st.tail or st.width
	b.FaceCamera = true
	b.Texture = st.tex or ""
	b.TextureMode = Enum.TextureMode.Stretch
	b.TextureLength = 1
	b.TextureSpeed = 0
	b.Color = ColorSequence.new(st.color)
	b.Transparency = NumberSequence.new(st.alpha or 0)
	b.LightEmission = st.light or 0
	b.LightInfluence = 0
	b.ZOffset = st.z or 0
	b.Parent = parent
	return b
end

-- A jagged line between two moving points: a chain of short beams whose joints jump. Each step draws the
-- coloured line over a wider black one.
export type Arc = {
	set: (from: Vector3, to: Vector3, spread: number) -> (),
	show: (on: boolean) -> (),
	destroy: () -> (),
}

function VfxKit.arc(joints: number, width: number, color: Color3): Arc
	local part = VfxKit.holder("Arc")
	part.CFrame = CFrame.identity
	local at: { Attachment } = {}
	local beams: { Beam } = {}
	for i = 1, joints do
		at[i] = VfxKit.attach(part)
		if i > 1 then
			local thick = width * (1 - 0.35 * (i / joints))
			table.insert(beams, VfxKit.beam(part, at[i - 1], at[i], { width = thick * 2.2, color = Color3.fromRGB(10, 5, 14), alpha = 0.25 }))
			table.insert(beams, VfxKit.beam(part, at[i - 1], at[i], { width = thick, color = color, light = 0.6, z = 0.1 }))
		end
	end
	return {
		set = function(from: Vector3, to: Vector3, spread: number)
			local line = to - from
			local frame = if line.Magnitude > 0.05 then CFrame.lookAt(from, to) else CFrame.new(from)
			-- the holder rides along so the beams are never culled
			part.CFrame = CFrame.new((from + to) / 2)
			-- one wide bend for the whole line plus a small jump at every joint
			local bendX, bendY = rng:NextNumber(-1, 1) * spread, rng:NextNumber(-1, 1) * spread
			local jump = math.min(spread * 0.55, line.Magnitude / joints * 0.45)
			for i, a in at do
				local u = (i - 1) / (joints - 1)
				local bow = math.sin(u * math.pi)
				local loose = math.min(bow * 3, 1) * jump
				local off = frame:VectorToWorldSpace(Vector3.new(bendX * bow + rng:NextNumber(-loose, loose), bendY * bow + rng:NextNumber(-loose, loose), 0))
				a.WorldPosition = from + line * u + off
			end
		end,
		show = function(on: boolean)
			for _, b in beams do
				b.Enabled = on
			end
		end,
		destroy = function()
			part:Destroy()
		end,
	}
end

-- Burn marks: dark, thin discs that stay a while and fade. A small ring buffer.
local marks: { { part: Part, born: number } } = {}
local nextMark = 1
local MAX_MARKS = if mobile then 16 else 40
local MARK_SECONDS = 7

function VfxKit.scorch(pos: Vector3, normal: Vector3, size: number, color: Color3?)
	local m = marks[nextMark]
	if m == nil or m.part.Parent == nil then
		local p = VfxKit.holder("Scorch")
		p.Shape = Enum.PartType.Cylinder
		p.Material = Enum.Material.SmoothPlastic
		m = { part = p, born = 0 }
		marks[nextMark] = m
	end
	nextMark = nextMark % MAX_MARKS + 1
	m.part.Color = color or Color3.fromRGB(56, 48, 45)
	m.part.Size = Vector3.new(0.06, size, size)
	-- a cylinder's axis is its X
	m.part.CFrame = VfxKit.onSurface(pos + normal * rng:NextNumber(0.02, 0.05), normal) * CFrame.Angles(0, 0, math.pi / 2)
	m.part.Transparency = 0
	m.born = os.clock()
end

-- Call every frame.
function VfxKit.step()
	local t = os.clock()
	for _, m in marks do
		if m.part.Transparency < 1 then
			local age = t - m.born
			m.part.Transparency = if age > MARK_SECONDS then 1 else math.clamp((age - MARK_SECONDS * 0.5) / (MARK_SECONDS * 0.5), 0, 1)
		end
	end
end

return VfxKit

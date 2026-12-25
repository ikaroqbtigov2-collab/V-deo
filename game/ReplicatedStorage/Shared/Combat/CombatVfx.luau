--!strict
-- Client-only hit and ability effects:
-- burst = small cubes thrown out of the impact point, ground = dust pushed out along the ground,
-- impulse = air torn open by a sudden acceleration (both particles, VfxKit; no glowing discs or rings),
-- flash = a white highlight on the victim for a few frames, shake = camera kick.
-- Everything lives in a local folder and removes itself. reduceFlashes keeps the cubes but drops
-- Neon and the flash.

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local VfxKit = require(script.Parent.Parent:WaitForChild("Vfx"):WaitForChild("VfxKit"))

local CombatVfx = {}

local folder: Folder? = nil
local reduceFlashes = false
local shakeScale = 1
local shakeAmount = 0
local rng = Random.new()

function CombatVfx.setOptions(options: { reduceFlashes: boolean?, cameraShake: number? })
	if options.reduceFlashes ~= nil then
		reduceFlashes = options.reduceFlashes
	end
	if options.cameraShake ~= nil then
		shakeScale = options.cameraShake
	end
end

local function holder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "LocalCombatFx"
	f.Parent = Workspace.CurrentCamera or Workspace
	folder = f
	return f
end

local function piece(size: Vector3, cf: CFrame, color: Color3, glow: boolean): Part
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = if glow and not reduceFlashes then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = holder()
	return p
end

local function fadeAway(p: BasePart, seconds: number, goal: { [string]: any })
	goal.Transparency = 1
	local tween = TweenService:Create(p, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	tween.Completed:Once(function()
		p:Destroy()
	end)
	tween:Play()
end

-- Cubes thrown out of `pos`. heavy = more and bigger.
function CombatVfx.burst(pos: Vector3, color: Color3, heavy: boolean?)
	local count = if heavy then 9 else 5
	for _ = 1, count do
		local s = rng:NextNumber(0.25, if heavy then 0.75 else 0.45)
		local dir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.3, 1), rng:NextNumber(-1, 1))
		dir = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.yAxis
		local cf = CFrame.new(pos) * CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), 0)
		local p = piece(Vector3.one * s, cf, if rng:NextNumber() < 0.35 then Color3.new(1, 1, 1) else color, true)
		local dist = rng:NextNumber(2, if heavy then 6 else 3.5)
		fadeAway(p, rng:NextNumber(0.22, 0.36), {
			CFrame = cf + dir * dist,
			Size = Vector3.one * s * 0.3,
		})
	end
end

local HAZE, PALE = Color3.fromRGB(214, 204, 188), Color3.fromRGB(122, 114, 104)
local grounds: { [string]: VfxKit.Effect } = {}

-- Dust running out along the ground to about `radius`, with a trace of `color`.
function CombatVfx.ground(pos: Vector3, radius: number, color: Color3)
	local tint = color:ToHex()
	local effect = grounds[tint]
	if effect == nil then
		effect = {
			layers = {
				{
					tex = VfxKit.TEX.smoke, color = { HAZE:Lerp(color, 0.25), PALE }, size = { { 0, 0.8 }, { 0.4, 2.6 }, { 1, 3.4 } }, alpha = { { 0, 0.4 }, { 0.4, 0.6 }, { 1, 1 } },
					life = { 0.45, 0.75 }, speed = { 9, 19 }, spread = 88, drag = 3.4, accel = Vector3.new(0, -3, 0), lit = 1, turned = true, spin = 40, count = 12, z = -0.3,
				},
			},
		}
		grounds[tint] = effect
	end
	-- a few fixed sizes, so that the ready ones are used again
	VfxKit.play(`Ground{tint}`, effect, CFrame.new(pos), math.clamp(math.round(radius / 2.5), 1, 12) / 2)
end

-- A short white flash on a character.
function CombatVfx.flash(model: Model, color: Color3?)
	if reduceFlashes then
		return
	end
	local h = Instance.new("Highlight")
	h.FillColor = color or Color3.new(1, 1, 1)
	h.FillTransparency = 0.35
	h.OutlineTransparency = 1
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Adornee = model
	h.Parent = holder()
	task.delay(0.09, function()
		h:Destroy()
	end)
end

-- A streak behind a dash or a lunge.
function CombatVfx.streak(from: Vector3, to: Vector3, color: Color3)
	local d = to - from
	if d.Magnitude < 0.5 then
		return
	end
	local p = piece(Vector3.new(0.25, 0.25, d.Magnitude), CFrame.lookAt(from + d / 2, to), color, true)
	p.Transparency = 0.4
	fadeAway(p, 0.25, { Size = Vector3.new(0.05, 0.05, d.Magnitude) })
end

-- Impulso: the air is torn open where they were and thrown back.
local IMPULSE: VfxKit.Effect = {
	layers = {
		{
			tex = VfxKit.TEX.smoke, color = { Color3.fromRGB(226, 230, 234), Color3.fromRGB(150, 160, 170) }, size = { { 0, 0.8 }, { 0.4, 3 }, { 1, 4.6 } }, alpha = { { 0, 0.5 }, { 0.4, 0.7 }, { 1, 1 } },
			life = { 0.35, 0.6 }, speed = { 20, 62 }, spread = 48, drag = 3.5, lit = 1, turned = true, spin = 50, count = 16, z = -0.3,
		},
		{
			tex = VfxKit.TEX.glow, color = { Color3.fromRGB(236, 238, 240) }, size = { { 0, 0.55 }, { 1, 0 } }, alpha = { { 0, 0.25 }, { 1, 1 } },
			life = { 0.2, 0.4 }, speed = { 40, 95 }, spread = 26, drag = 2, lit = 0.5, along = true, squash = 2, count = 16,
		},
	},
}
function CombatVfx.impulse(pos: Vector3, dir: Vector3)
	if dir.Magnitude > 1e-3 then
		VfxKit.play("Impulse", IMPULSE, VfxKit.onSurface(pos, -dir.Unit))
	end
end

-- Speed lines while flying fast: thin streaks around the camera that rush past. `amount` 0..1.
-- A small pool, moved every frame; nothing is created once it exists.
local lines: { { part: Part, offset: Vector3 } } = {}
local LINE_COUNT = 16
function CombatVfx.speedLines(dt: number, velocity: Vector3, amount: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	if amount <= 0.01 or reduceFlashes then
		for _, l in lines do
			l.part.Transparency = 1
		end
		return
	end
	if #lines == 0 then
		for _ = 1, LINE_COUNT do
			local p = piece(Vector3.new(0.04, 0.04, 5), CFrame.identity, Color3.fromRGB(236, 232, 222), false)
			p.Transparency = 1
			table.insert(lines, { part = p, offset = Vector3.zero })
		end
	end
	local dir = if velocity.Magnitude > 1 then velocity.Unit else camera.CFrame.LookVector
	local basis = CFrame.lookAt(Vector3.zero, dir)
	local speed = velocity.Magnitude
	for _, l in lines do
		local o = l.offset
		-- respawn ahead of the camera on a ring around the flight line
		if o.Magnitude < 0.1 or o.Z > 6 then
			local angle = rng:NextNumber(0, math.pi * 2)
			local radius = rng:NextNumber(3.5, 8)
			o = Vector3.new(math.cos(angle) * radius, math.sin(angle) * radius, -rng:NextNumber(14, 40))
		end
		o += Vector3.new(0, 0, speed * 1.4 * dt)
		l.offset = o
		if l.part.Parent == nil then
			l.part.Parent = holder()
		end
		l.part.CFrame = CFrame.new(camera.CFrame.Position) * basis * CFrame.new(o)
		l.part.Transparency = 1 - 0.55 * amount
	end
end

function CombatVfx.shake(amount: number)
	shakeAmount = math.max(shakeAmount, amount * shakeScale)
end

-- Call every frame after the camera has moved.
function CombatVfx.applyShake(dt: number)
	if shakeAmount < 0.01 then
		shakeAmount = 0
		return
	end
	local camera = Workspace.CurrentCamera
	if camera then
		local a = shakeAmount
		camera.CFrame = camera.CFrame * CFrame.Angles(math.rad(rng:NextNumber(-a, a) * 1.6), math.rad(rng:NextNumber(-a, a) * 1.6), 0)
	end
	shakeAmount *= math.exp(-dt * 14)
end

-- The shake of this frame, for a camera that is set after everybody else (WarCamController).
function CombatVfx.shakeNow(scale: number): CFrame
	local a = shakeAmount * scale
	if a < 0.01 then
		return CFrame.identity
	end
	return CFrame.Angles(math.rad(rng:NextNumber(-a, a) * 1.6), math.rad(rng:NextNumber(-a, a) * 1.6), 0)
end

return CombatVfx

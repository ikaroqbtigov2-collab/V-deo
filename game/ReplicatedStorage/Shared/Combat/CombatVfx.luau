--!strict
-- Client-only hit and ability effects, built from parts (no textures, no asset ids):
-- burst = small cubes thrown out of the impact point, ring = a flat disc that grows and fades,
-- flash = a white highlight on the victim for a few frames, shake = camera kick.
-- Everything lives in a local folder and removes itself. reduceFlashes keeps the cubes but drops
-- Neon and the flash.

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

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

-- A flat ring on the ground plane through `pos`, growing to `radius`.
function CombatVfx.ring(pos: Vector3, radius: number, color: Color3, seconds: number?)
	local p = piece(Vector3.new(0.2, 1, 1), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), color, true)
	p.Shape = Enum.PartType.Cylinder
	p.Transparency = 0.35
	fadeAway(p, seconds or 0.35, { Size = Vector3.new(0.2, radius * 2, radius * 2) })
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

return CombatVfx

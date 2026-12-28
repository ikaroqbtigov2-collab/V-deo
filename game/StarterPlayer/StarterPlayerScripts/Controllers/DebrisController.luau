--!strict
-- Client visuals for breaking things: pooled debris and dust. Driven by the server's CityEvent
-- "Breaks" (what broke and where); "Reset" clears everything between matches.
-- The pieces are not physics objects: each one follows its own arc to the floor found under it by a
-- single ray, bounces once and then rests without costing anything. All of a frame's moves go in one
-- BulkMoveTo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared:WaitForChild("Config"):WaitForChild("CityConfig"))
local Quality = require(Shared:WaitForChild("Util"):WaitForChild("Quality"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local VfxKit = require(Shared:WaitForChild("Vfx"):WaitForChild("VfxKit"))

local CFG = CityConfig.Destruction
local GRAVITY = 90

local DebrisController = {}

type Piece = {
	part: Part,
	born: number,
	pos: Vector3,
	vel: Vector3,
	rot: CFrame,
	axis: Vector3,
	spin: number,
	floor: number,
	bounced: boolean,
	resting: boolean,
	base: number, -- its transparency when solid
}

local function maxPieces(): number
	return Quality.pick(CFG.MaxDebrisMobile // 2, CFG.MaxDebrisMobile, CFG.MaxDebris)
end
local folder: Folder?
local free: { Part } = {}
local live: { Piece } = {}
local puffs: { { at: Attachment, dust: ParticleEmitter, glass: ParticleEmitter } } = {}
local nextPuff = 1
local rng = Random.new()
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function newPart(): Part
	local p = Instance.new("Part")
	p.Name = "Debris"
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

local function recycle(piece: Piece)
	piece.part.Parent = nil
	table.insert(free, piece.part)
end

local function floorUnder(at: Vector3): number
	local hit = Workspace:Raycast(at, Vector3.new(0, -400, 0), params)
	return if hit then hit.Position.Y else 0.5
end

local function spawnPiece(at: Vector3, size: Vector3, color: Color3, glass: boolean, from: Vector3, power: number, floor: number)
	if folder == nil then
		return
	end
	if #live >= maxPieces() then
		-- the oldest is near the front (removal swaps, so only roughly): good enough to recycle
		recycle(live[1])
		live[1] = live[#live]
		live[#live] = nil
	end
	local p = table.remove(free) or newPart()
	p.Size = size
	p.Color = color
	local base = if glass then 0.35 else 0
	p.Transparency = base
	p.Reflectance = if glass then 0.15 else 0
	local away = at - from
	local dir = if away.Magnitude > 0.1 then away.Unit else Vector3.new(0, 1, 0)
	local rot = CFrame.Angles(rng:NextNumber() * 6, rng:NextNumber() * 6, rng:NextNumber() * 6)
	p.CFrame = CFrame.new(at) * rot
	p.Parent = folder
	table.insert(live, {
		part = p,
		born = os.clock(),
		pos = at,
		vel = dir * (8 + math.min(power, 120) * 0.35) + Vector3.new(rng:NextNumber(-7, 7), 10 + rng:NextNumber() * 14, rng:NextNumber(-7, 7)),
		rot = rot,
		axis = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(0.1, 1)).Unit,
		spin = rng:NextNumber(4, 11),
		floor = floor + math.min(size.X, size.Y, size.Z) / 2,
		bounced = false,
		resting = false,
		base = base,
	})
end

local function puff(at: Vector3, glass: boolean, scale: number)
	local p = puffs[nextPuff]
	if p == nil then
		return
	end
	nextPuff = nextPuff % #puffs + 1
	p.at.WorldPosition = at
	if glass then
		p.glass:Emit(math.floor(Quality.dust(Quality.pick(3, 5, 9)) + 0.5))
	else
		p.dust.Size = NumberSequence.new(2.6 * scale, 9 * scale)
		p.dust:Emit(math.floor(Quality.dust(Quality.pick(2, 4, 8)) + 0.5))
	end
end

local function onBreaks(payload: any)
	if type(payload) ~= "table" or type(payload.list) ~= "table" then
		return
	end
	local from = if typeof(payload.from) == "Vector3" then payload.from else Vector3.zero
	local power = tonumber(payload.power) or 20
	local camera = Workspace.CurrentCamera
	local first = payload.list[1]
	local seen = if first and typeof(first.p) == "Vector3" then first.p else from
	local distance = if camera then (seen - camera.CFrame.Position).Magnitude else 0
	if distance > 700 then
		return -- too far to see
	end
	-- far away a break is a puff and a couple of pieces
	local share = (if distance > 300 then 0.34 else Quality.pick(0.35, 0.6, 1)) * Quality.dustShare()
	for index, item in payload.list do
		if typeof(item.p) ~= "Vector3" or typeof(item.s) ~= "Vector3" then
			continue
		end
		local glass = item.k == "Glass"
		local color = if typeof(item.c) == "Color3" then item.c else Color3.new(0.7, 0.7, 0.7)
		local s: Vector3 = item.s
		local volume = s.X * s.Y * s.Z
		local count = math.max(1, math.floor(math.clamp(volume / 20 + 2, 2, 6) * share + 0.5))
		local floor = floorUnder(item.p)
		for _ = 1, count do
			local offset = Vector3.new(rng:NextNumber(-0.5, 0.5) * s.X, rng:NextNumber(-0.5, 0.5) * s.Y, rng:NextNumber(-0.5, 0.5) * s.Z)
			local edge = rng:NextNumber(0.6, 2.4)
			local size = Vector3.new(math.min(edge, s.X), math.min(edge * rng:NextNumber(0.5, 1.2), s.Y), math.min(edge, s.Z))
			spawnPiece(item.p + offset, size, color, glass, from, power, floor)
		end
		if index <= 5 then
			puff(item.p, glass, math.clamp(volume ^ (1 / 3) / 5, 0.8, 2.4))
		end
	end
end

-- Dust and blocks bursting out of a box: the foot of a falling building.
function DebrisController.burst(min: Vector3, max: Vector3, color: Color3, count: number)
	local middle = (min + max) / 2
	local floor = floorUnder(Vector3.new(max.X + 6, min.Y + 3, middle.Z))
	for _ = 1, math.floor(Quality.dust(Quality.pick(count // 3, count // 2, count))) do
		local at = Vector3.new(rng:NextNumber(min.X, max.X), rng:NextNumber(min.Y, max.Y), rng:NextNumber(min.Z, max.Z))
		local edge = rng:NextNumber(1.5, 4)
		spawnPiece(at, Vector3.new(edge, edge * 0.6, edge * 0.8), color, false, Vector3.new(middle.X, min.Y - 6, middle.Z), 90, floor)
	end
end

local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}

-- One frame of every piece in the air, and the fade of the old ones.
function DebrisController.step(dt: number, now: number)
	table.clear(moveParts)
	table.clear(moveFrames)
	local i = 1
	while i <= #live do
		local q = live[i]
		local age = now - q.born
		if age >= CFG.DebrisLife + CFG.DebrisFade then
			recycle(q)
			live[i] = live[#live]
			live[#live] = nil
			continue
		end
		if not q.resting then
			q.vel -= Vector3.new(0, GRAVITY * dt, 0)
			q.pos += q.vel * dt
			q.rot = CFrame.fromAxisAngle(q.axis, q.spin * dt) * q.rot
			if q.pos.Y <= q.floor and q.vel.Y < 0 then
				q.pos = Vector3.new(q.pos.X, q.floor, q.pos.Z)
				if q.bounced or q.vel.Y > -14 then
					q.resting = true
				else
					q.bounced = true
					q.vel = Vector3.new(q.vel.X * 0.45, -q.vel.Y * 0.28, q.vel.Z * 0.45)
					q.spin *= 0.5
				end
			end
			table.insert(moveParts, q.part)
			table.insert(moveFrames, CFrame.new(q.pos) * q.rot)
		end
		if age > CFG.DebrisLife then
			q.part.Transparency = q.base + (1 - q.base) * (age - CFG.DebrisLife) / CFG.DebrisFade
		end
		i += 1
	end
	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function clearAll()
	for _, q in live do
		recycle(q)
	end
	table.clear(live)
end

DebrisController.onBreaks = onBreaks
DebrisController.clear = clearAll

local function emitter(name: string, at: Attachment): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Enabled = false
	e.SpreadAngle = Vector2.new(180, 180)
	e.Parent = at
	return e
end

-- The folder, the emitters and nothing that runs (edit-mode checks use it with step()).
function DebrisController.build(parent: Instance)
	local f = Instance.new("Folder")
	f.Name = "ClientDebris"
	f.Parent = parent
	folder = f
	params.FilterDescendantsInstances = { f }
	local holder = Instance.new("Part")
	holder.Name = "Emitters"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.Parent = f
	for i = 1, 6 do
		local at = Instance.new("Attachment")
		at.Name = `Puff{i}`
		at.Parent = holder
		local dust = emitter("Dust", at)
		VfxKit.dress(dust, VfxKit.TEX.smoke)
		dust.Color = ColorSequence.new(Color3.fromRGB(168, 162, 152), Color3.fromRGB(140, 136, 130))
		dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
		dust.Lifetime = NumberRange.new(0.8, 1.6)
		dust.Speed = NumberRange.new(5, 13)
		dust.Rotation = NumberRange.new(0, 360)
		dust.RotSpeed = NumberRange.new(-30, 30)
		dust.Drag = 3
		local glass = emitter("GlassBits", at)
		VfxKit.dress(glass, VfxKit.TEX.glass)
		glass.Rotation = NumberRange.new(0, 360)
		glass.RotSpeed = NumberRange.new(-420, 420)
		glass.Color = ColorSequence.new(Color3.fromRGB(190, 208, 216))
		glass.Size = NumberSequence.new(0.9)
		glass.Transparency = NumberSequence.new(0.2, 1)
		glass.Lifetime = NumberRange.new(0.6, 1)
		glass.Speed = NumberRange.new(10, 20)
		glass.Acceleration = Vector3.new(0, -50, 0)
		table.insert(puffs, { at = at, dust = dust, glass = glass })
	end
end

function DebrisController.start()
	DebrisController.build(Workspace)
	Net.get("CityEvent").OnClientEvent:Connect(function(kind: string, payload: any)
		if kind == "Breaks" then
			onBreaks(payload)
		elseif kind == "Reset" then
			clearAll()
		end
	end)
	RunService.Heartbeat:Connect(function(dt)
		if #live > 0 then
			DebrisController.step(math.min(dt, 0.05), os.clock())
		end
	end)
end

return DebrisController

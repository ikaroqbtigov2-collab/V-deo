--!strict
-- Client visuals for destruction: pooled debris pieces (max CityConfig.Destruction.MaxDebris,
-- oldest recycled first, soft fade) and a pooled dust puff. Driven by the server's CityEvent
-- "Breaks" (what broke and where); "Reset" clears everything between matches.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared:WaitForChild("Config"):WaitForChild("CityConfig"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))

local CFG = CityConfig.Destruction

local DebrisController = {}

type Piece = { part: Part, born: number }

local folder: Folder
local free: { Part } = {}
local live: { Piece } = {} -- oldest first
local dustPart: Part
local dust: ParticleEmitter
local sparkle: ParticleEmitter
local rng = Random.new()

local function newPart(): Part
	local p = Instance.new("Part")
	p.Name = "Debris"
	p.TopSurface = Enum.SurfaceType.Studs
	p.BottomSurface = Enum.SurfaceType.Inlet
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	return p
end

local function recycle(piece: Piece)
	local p = piece.part
	p.Anchored = true
	p.Parent = nil
	table.insert(free, p)
end

local function spawnPiece(at: Vector3, size: Vector3, color: Color3, glass: boolean, from: Vector3, power: number)
	if #live >= CFG.MaxDebris then
		recycle(table.remove(live, 1) :: Piece)
	end
	local p = table.remove(free) or newPart()
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic -- no engine materials: glass is see-through plastic
	p.Transparency = if glass then 0.35 else 0
	p.Reflectance = if glass then 0.15 else 0
	p:SetAttribute("Glass", glass)
	p.CanCollide = true
	p.Anchored = false
	p.CFrame = CFrame.new(at) * CFrame.Angles(rng:NextNumber() * 6, rng:NextNumber() * 6, rng:NextNumber() * 6)
	p.Parent = folder
	local away = at - from
	local flat = if away.Magnitude > 0.1 then away.Unit else Vector3.new(0, 1, 0)
	p.AssemblyLinearVelocity = flat * (10 + power * 0.4) + Vector3.new(rng:NextNumber(-6, 6), 12 + rng:NextNumber() * 10, rng:NextNumber(-6, 6))
	p.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), rng:NextNumber(-8, 8))
	table.insert(live, { part = p, born = os.clock() })
end

local function burst(at: Vector3, glass: boolean)
	dustPart.CFrame = CFrame.new(at)
	if glass then
		sparkle:Emit(10)
	else
		dust:Emit(14)
	end
end

local function onBreaks(payload: any)
	if type(payload) ~= "table" or type(payload.list) ~= "table" then
		return
	end
	local from = if typeof(payload.from) == "Vector3" then payload.from else Vector3.zero
	local power = tonumber(payload.power) or 20
	local camera = Workspace.CurrentCamera
	local camPos = if camera then camera.CFrame.Position else from
	if (from - camPos).Magnitude > 900 then
		return -- too far to see
	end
	for index, item in payload.list do
		if typeof(item.p) ~= "Vector3" or typeof(item.s) ~= "Vector3" then
			continue
		end
		local glass = item.k == "Glass"
		local color = if typeof(item.c) == "Color3" then item.c else Color3.new(0.7, 0.7, 0.7)
		local s: Vector3 = item.s
		if item.k == "Chunk" then
			-- the block cut out of a wall / floor: it bursts into blocks of its own colour, more the
			-- bigger the hole
			local volume = s.X * s.Y * s.Z
			local count = math.clamp(math.floor(volume / 6) + 2, 2, 8)
			for _ = 1, count do
				local offset = Vector3.new(rng:NextNumber(-0.5, 0.5) * s.X, rng:NextNumber(-0.5, 0.5) * s.Y, rng:NextNumber(-0.5, 0.5) * s.Z)
				local edge = rng:NextNumber(0.5, 1.7)
				local piece = Vector3.new(math.min(edge, s.X), math.min(edge * rng:NextNumber(0.6, 1.2), s.Y), math.min(edge, s.Z))
				spawnPiece(item.p + offset, piece, color, false, from, power)
			end
			if index <= 8 then
				burst(item.p, false)
			end
			continue
		end
		-- a few pieces from the broken face, sized from it
		local count = if glass then 3 else 4
		for _ = 1, count do
			local offset = Vector3.new(rng:NextNumber(-0.5, 0.5) * s.X, rng:NextNumber(-0.5, 0.5) * s.Y, rng:NextNumber(-0.5, 0.5) * s.Z)
			local piece = Vector3.new(math.clamp(s.X * 0.3, 0.4, 3), math.clamp(s.Y * 0.3, 0.4, 2.4), math.clamp(s.Z * 0.3, 0.4, 3))
			spawnPiece(item.p + offset, piece, color, glass, from, power)
		end
		if index <= 6 then
			burst(item.p, glass)
		end
	end
end

local function clearAll()
	for i = #live, 1, -1 do
		recycle(live[i])
	end
	table.clear(live)
end

local function fadeStep()
	local now = os.clock()
	local i = 1
	while i <= #live do
		local piece = live[i]
		local age = now - piece.born
		if age >= CFG.DebrisLife + CFG.DebrisFade then
			recycle(piece)
			table.remove(live, i)
		else
			if age > CFG.DebrisLife then
				local base = if piece.part:GetAttribute("Glass") then 0.35 else 0
				piece.part.Transparency = base + (1 - base) * (age - CFG.DebrisLife) / CFG.DebrisFade
				if piece.part.CanCollide then
					piece.part.CanCollide = false
				end
			end
			i += 1
		end
	end
end

function DebrisController.liveCount(): number
	return #live
end

function DebrisController.start()
	folder = Instance.new("Folder")
	folder.Name = "ClientDebris"
	folder.Parent = Workspace
	dustPart = Instance.new("Part")
	dustPart.Name = "DustEmitter"
	dustPart.Anchored = true
	dustPart.CanCollide = false
	dustPart.CanQuery = false
	dustPart.CanTouch = false
	dustPart.Transparency = 1
	dustPart.Size = Vector3.new(1, 1, 1)
	dustPart.Parent = folder
	dust = Instance.new("ParticleEmitter")
	dust.Name = "Dust"
	dust.Enabled = false
	dust.Color = ColorSequence.new(Color3.fromRGB(210, 205, 195))
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 9) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	dust.Lifetime = NumberRange.new(1.2, 2)
	dust.Speed = NumberRange.new(6, 14)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.Drag = 3
	dust.Parent = dustPart
	sparkle = Instance.new("ParticleEmitter")
	sparkle.Name = "GlassBits"
	sparkle.Enabled = false
	sparkle.Color = ColorSequence.new(Color3.fromRGB(200, 235, 255))
	sparkle.Size = NumberSequence.new(0.5)
	sparkle.LightEmission = 0.6
	sparkle.Lifetime = NumberRange.new(0.6, 1)
	sparkle.Speed = NumberRange.new(10, 20)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Acceleration = Vector3.new(0, -40, 0)
	sparkle.Parent = dustPart
	Net.get("CityEvent").OnClientEvent:Connect(function(kind: string, payload: any)
		if kind == "Breaks" then
			onBreaks(payload)
		elseif kind == "Reset" then
			clearAll()
		end
	end)
	RunService.Heartbeat:Connect(fadeStep)
end

return DebrisController

--!strict
-- Client visuals for wounded buildings: smoke and fire at the wounds, and the fall itself.
--   * "Fire" / "FireOut" (CityEvent): up to a few pooled fire points; only the nearest ones run.
--   * "Collapse": the server takes the real parts away; this controller drops copies of the biggest
--     ones, floor over floor, into a cloud of dust. Copies are thrown away at the end.
--   * "Uproot": the same copies leave the ground as one body, fly to the target and break up there.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared:WaitForChild("Config"):WaitForChild("CityConfig"))
local Quality = require(Shared:WaitForChild("Util"):WaitForChild("Quality"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local VfxKit = require(Shared:WaitForChild("Vfx"):WaitForChild("VfxKit"))
local Controllers = script.Parent
local CombatVfx = require(Shared:WaitForChild("Combat"):WaitForChild("CombatVfx"))
local DebrisController = require(Controllers:WaitForChild("DebrisController")) :: any

local CFG = CityConfig.Building

local BuildingFxController = {}

local mobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local MAX_POINTS = if mobile then 6 else 12
local SEE = if mobile then 500 else 900

type Set = { at: Attachment, smoke: ParticleEmitter, flame: ParticleEmitter, light: PointLight }
type Fire = { points: { Vector3 }, flames: boolean, untilT: number }
type Copy = { part: BasePart, cf: CFrame, lag: number, axis: Vector3, spin: number }
type Fall = { copies: { Copy }, t: number, seconds: number, y: number, height: number, pivot: Vector3, lean: Vector3, dust: BasePart, bursts: number, min: Vector3, max: Vector3, color: Color3 }

type Lift = { copies: { Copy }, t: number, seconds: number, pivot: Vector3, target: Vector3, height: number, axis: Vector3, min: Vector3, max: Vector3, color: Color3 }

local folder: Folder
local sets: { Set } = {}
local fires: { [string]: Fire } = {}
local falls: { Fall } = {}
local lifts: { Lift } = {}
local rng = Random.new()

local function smokeInto(e: ParticleEmitter)
	VfxKit.dress(e, VfxKit.TEX.smoke)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-18, 18)
	e.LightInfluence = 1
end

local function newSet(holder: BasePart): Set
	local at = Instance.new("Attachment")
	at.Name = "FirePoint"
	at.Parent = holder
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smokeInto(smoke)
	smoke.Color = ColorSequence.new(Color3.fromRGB(46, 43, 41), Color3.fromRGB(96, 93, 90))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 8), NumberSequenceKeypoint.new(1, 36) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.75), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(3, 5)
	smoke.Speed = NumberRange.new(9, 14)
	smoke.SpreadAngle = Vector2.new(14, 14)
	smoke.ZOffset = -2
	smoke.Acceleration = Vector3.new(2.5, 1, 0) -- a steady wind
	smoke.Rate = if mobile then 5 else 11
	smoke.Enabled = false
	smoke.Parent = at
	local flame = Instance.new("ParticleEmitter")
	flame.Name = "Flame"
	VfxKit.dress(flame, VfxKit.TEX.fire)
	flame.Color = ColorSequence.new(Color3.fromRGB(255, 176, 92), Color3.fromRGB(150, 44, 18))
	flame.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 7), NumberSequenceKeypoint.new(0.3, 13), NumberSequenceKeypoint.new(1, 8) })
	flame.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.2, 0.15), NumberSequenceKeypoint.new(1, 1) })
	flame.LightEmission = 0.7
	flame.LightInfluence = 0
	flame.ZOffset = 4 -- in front of its own smoke
	flame.Lifetime = NumberRange.new(0.7, 1.2)
	flame.Speed = NumberRange.new(3, 7)
	flame.SpreadAngle = Vector2.new(18, 18)
	flame.Rotation = NumberRange.new(-14, 14)
	flame.Rate = if mobile then 9 else 18
	flame.Enabled = false
	flame.Parent = at
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 140, 60)
	light.Range = 26
	light.Brightness = 1.6
	light.Shadows = false
	light.Enabled = false
	light.Parent = at
	return { at = at, smoke = smoke, flame = flame, light = light }
end

local function switch(set: Set, smoke: boolean, flames: boolean)
	set.smoke.Enabled = smoke
	set.flame.Enabled = flames
	set.light.Enabled = flames and Quality.level() == "High"
end

-- Gives the nearest fire points the pooled emitters.
function BuildingFxController.refresh(eye: Vector3, now: number)
	local points: { { p: Vector3, d: number, flames: boolean } } = {}
	for id, f in fires do
		if now > f.untilT then
			fires[id] = nil
			continue
		end
		for _, p in f.points do
			local d = (p - eye).Magnitude
			if d < SEE then
				table.insert(points, { p = p, d = d, flames = f.flames })
			end
		end
	end
	table.sort(points, function(a, b)
		return a.d < b.d
	end)
	for i, set in sets do
		local q = points[i]
		if q then
			set.at.WorldPosition = q.p
			switch(set, true, q.flames)
		else
			switch(set, false, false)
		end
	end
end

-- The nearest place that burns, for the sound of the fire.
function BuildingFxController.nearestFlame(eye: Vector3): Vector3?
	local best, at = 140, nil :: Vector3?
	local now = os.clock()
	for _, f in fires do
		if f.flames and now <= f.untilT then
			for _, p in f.points do
				local d = (p - eye).Magnitude
				if d < best then
					best, at = d, p
				end
			end
		end
	end
	return at
end

local function keyOf(p: any): string
	return `{tostring(p.id)}@{if typeof(p.at) == "Vector3" then `{math.floor(p.at.X)},{math.floor(p.at.Z)}` else ""}`
end

local function onFire(p: any, now: number)
	if type(p.points) ~= "table" then
		return
	end
	local points = {}
	for _, v in p.points do
		if typeof(v) == "Vector3" then
			table.insert(points, v)
		end
	end
	fires[keyOf(p)] = { points = points, flames = p.flames == true, untilT = now + (tonumber(p.seconds) or 30) + 5 }
end

-- Local copies of the biggest parts of a building that reach above `y`.
local function copyParts(model: any, y: number, top: number): { Copy }
	local copies: { Copy } = {}
	if typeof(model) ~= "Instance" then
		return copies
	end
	local list: { { part: BasePart, area: number } } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local reach = d.Position.Y + math.abs(d.CFrame.UpVector.Y) * d.Size.Y / 2
			if reach > y + 10 then
				local s = d.Size
				table.insert(list, { part = d, area = math.max(s.X * s.Y, s.Y * s.Z, s.X * s.Z) })
			end
		end
	end
	table.sort(list, function(a, b)
		return a.area > b.area
	end)
	local height = math.max(top - y, 1)
	for i = 1, math.min(#list, Quality.pick(CFG.MaxFallingMobile // 2, CFG.MaxFallingMobile, CFG.MaxFalling)) do
		local c = list[i].part:Clone()
		c:ClearAllChildren()
		for _, tag in c:GetTags() do
			c:RemoveTag(tag)
		end
		c.Anchored = true
		c.CanCollide = false
		c.CanQuery = false
		c.CanTouch = false
		c.CastShadow = false
		c.Parent = folder
		table.insert(copies, {
			part = c,
			cf = c.CFrame,
			lag = math.clamp((c.Position.Y - y) / height, 0, 1) * 0.35 + rng:NextNumber(0, 0.12),
			axis = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.3, 0.3), rng:NextNumber(-1, 1)).Unit,
			spin = rng:NextNumber(0.05, 0.3),
		})
	end
	return copies
end

-- Lets `copies` fall to `min.Y` within the box, in a cloud of dust.
local function letFall(copies: { Copy }, min: Vector3, max: Vector3, seconds: number, color: Color3?)
	local y = min.Y
	local middle = (min + max) / 2
	-- dust rolls out of the whole footprint
	local dust = Instance.new("Part")
	dust.Name = "FallDust"
	dust.Anchored = true
	dust.CanCollide = false
	dust.CanQuery = false
	dust.CanTouch = false
	dust.Transparency = 1
	dust.Size = Vector3.new(max.X - min.X, 4, max.Z - min.Z)
	dust.Position = Vector3.new(middle.X, y + 3, middle.Z)
	local e = Instance.new("ParticleEmitter")
	smokeInto(e)
	e.Color = ColorSequence.new(Color3.fromRGB(136, 131, 123), Color3.fromRGB(112, 108, 103))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 15), NumberSequenceKeypoint.new(1, 48) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(0.1, 0.2), NumberSequenceKeypoint.new(0.6, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(2.5, 4.5)
	e.Speed = NumberRange.new(8, 24)
	e.SpreadAngle = Vector2.new(85, 85)
	e.Drag = 1.2
	e.Rate = Quality.dust(Quality.pick(12, 22, 48))
	e.Parent = dust
	dust.Parent = folder
	table.insert(falls, {
		copies = copies,
		t = 0,
		seconds = seconds,
		y = y,
		height = math.max(max.Y - y, 1),
		pivot = Vector3.new(middle.X, y, middle.Z),
		lean = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)),
		dust = dust,
		bursts = 0,
		min = min,
		max = Vector3.new(max.X, y + 8, max.Z),
		color = color or Color3.fromRGB(140, 136, 130),
	})
end

-- "Collapse": what stood above the break comes straight down. Returns how many copies.
function BuildingFxController.fall(p: any): number
	if typeof(p.min) ~= "Vector3" or typeof(p.max) ~= "Vector3" then
		return 0
	end
	local copies = copyParts(p.model, p.min.Y, p.max.Y)
	letFall(copies, p.min, p.max, tonumber(p.seconds) or CFG.FallSeconds, if typeof(p.color) == "Color3" then p.color else nil)
	return #copies
end

local LIFT_SHARE = 0.46 -- of the flight spent tearing free and rising
local LIFT_HEIGHT = 34
local ARC_HEIGHT = 46 -- more, on the way over
local BREAK_SECONDS = 0.9

-- "Uproot": the whole building goes up, over, and head first into the target.
function BuildingFxController.uproot(p: any): number
	if typeof(p.min) ~= "Vector3" or typeof(p.max) ~= "Vector3" or typeof(p.target) ~= "Vector3" then
		return 0
	end
	local copies = copyParts(p.model, p.min.Y, p.max.Y)
	local middle = (p.min + p.max) / 2
	local over = Vector3.new(p.target.X - middle.X, 0, p.target.Z - middle.Z)
	over = if over.Magnitude > 1 then over.Unit else Vector3.xAxis
	table.insert(lifts, {
		copies = copies,
		t = 0,
		seconds = math.max(tonumber(p.seconds) or 2, 0.5),
		pivot = middle,
		target = p.target,
		height = p.max.Y - p.min.Y,
		axis = Vector3.yAxis:Cross(over), -- turning about it tips the roof towards the target
		min = p.min,
		max = p.max,
		color = if copies[1] then copies[1].part.Color else Color3.fromRGB(140, 136, 130),
	})
	-- the ground it was torn from
	letFall({}, p.min, Vector3.new(p.max.X, p.min.Y + 4, p.max.Z), 1.2, nil)
	return #copies
end

-- Where the body of a lifted building is, `u` = 0..1 of its flight.
local function liftFrame(l: Lift, u: number): CFrame
	local up = math.min(u / LIFT_SHARE, 1)
	local go = math.clamp((u - LIFT_SHARE) / (1 - LIFT_SHARE), 0, 1)
	local rise = 1 - (1 - up) ^ 3
	local shake = (1 - up) * 0.02
	local landing = l.target + Vector3.new(0, l.height * 0.2, 0)
	local from = l.pivot + Vector3.new(0, LIFT_HEIGHT * rise, 0)
	local across = go * go * (3 - 2 * go)
	local pos = Vector3.new(from.X + (landing.X - from.X) * across, 0, from.Z + (landing.Z - from.Z) * across)
	-- over the top, then faster and faster down
	local y = if go < 0.45
		then from.Y + ARC_HEIGHT * math.sin(go / 0.45 * math.pi / 2)
		else from.Y + ARC_HEIGHT + (landing.Y - from.Y - ARC_HEIGHT) * ((go - 0.45) / 0.55) ^ 2
	local tip = math.rad(7) * rise + math.rad(120) * go * go
	return CFrame.new(pos.X, y, pos.Z)
		* CFrame.fromAxisAngle(l.axis, tip)
		* CFrame.Angles(rng:NextNumber(-shake, shake), 0, rng:NextNumber(-shake, shake))
end

local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}

function BuildingFxController.step(dt: number)
	table.clear(moveParts)
	table.clear(moveFrames)
	for i = #lifts, 1, -1 do
		local l = lifts[i]
		l.t += dt
		local u = math.min(l.t / l.seconds, 1)
		local move = liftFrame(l, u) * CFrame.new(-l.pivot)
		for _, c in l.copies do
			local at = move * c.cf
			table.insert(moveParts, c.part)
			table.insert(moveFrames, at)
			if u >= 1 then
				c.cf = at
				c.lag = rng:NextNumber(0, 0.12)
				c.spin = rng:NextNumber(0.6, 2.4)
			end
		end
		if u >= 1 then
			table.remove(lifts, i)
			local half = Vector3.new(l.max.X - l.min.X, 0, l.max.Z - l.min.Z) / 2
			letFall(l.copies, l.target - half, l.target + half + Vector3.new(0, l.height * 0.6, 0), BREAK_SECONDS, l.color)
		end
	end
	for i = #falls, 1, -1 do
		local f = falls[i]
		f.t += dt
		-- the top lands exactly at the end, whatever the height
		local g = 2 * f.height / (f.seconds * 0.82) ^ 2
		local lean = CFrame.new(f.pivot)
			* CFrame.Angles(f.lean.X * 0.09 * math.min(f.t / f.seconds, 1), 0, f.lean.Z * 0.09 * math.min(f.t / f.seconds, 1))
			* CFrame.new(-f.pivot)
		for j = #f.copies, 1, -1 do
			local c = f.copies[j]
			local t = math.max(f.t - c.lag, 0)
			local drop = 0.5 * g * t * t
			local at = lean * CFrame.new(0, -drop, 0) * c.cf * CFrame.fromAxisAngle(c.axis, c.spin * t)
			if at.Position.Y < f.y - 1 then
				c.part:Destroy()
				f.copies[j] = f.copies[#f.copies]
				f.copies[#f.copies] = nil
			else
				table.insert(moveParts, c.part)
				table.insert(moveFrames, at)
			end
		end
		if f.bursts < 3 and f.t > f.seconds * (0.15 + 0.3 * f.bursts) then
			f.bursts += 1
			DebrisController.burst(f.min, f.max, f.color, 14)
		end
		local e = f.dust:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter
		if f.t > f.seconds then
			e.Enabled = false
		end
		if f.t > f.seconds + 5 then
			for _, c in f.copies do
				c.part:Destroy()
			end
			f.dust:Destroy()
			table.remove(falls, i)
		end
	end
	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function BuildingFxController.clear()
	table.clear(fires)
	for _, f in falls do
		for _, c in f.copies do
			c.part:Destroy()
		end
		f.dust:Destroy()
	end
	table.clear(falls)
	for _, l in lifts do
		for _, c in l.copies do
			c.part:Destroy()
		end
	end
	table.clear(lifts)
	for _, set in sets do
		switch(set, false, false)
	end
end

function BuildingFxController.build(parent: Instance)
	folder = Instance.new("Folder")
	folder.Name = "BuildingFx"
	folder.Parent = parent
	local holder = Instance.new("Part")
	holder.Name = "FirePoints"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.Parent = folder
	for _ = 1, MAX_POINTS do
		table.insert(sets, newSet(holder))
	end
end

function BuildingFxController.onEvent(kind: string, p: any)
	if kind == "Reset" then
		BuildingFxController.clear()
	elseif type(p) ~= "table" then
		return
	elseif kind == "Fire" then
		onFire(p, os.clock())
	elseif kind == "FireOut" then
		fires[keyOf(p)] = nil
	elseif kind == "Uproot" then
		BuildingFxController.uproot(p)
	elseif kind == "Collapse" then
		local camera = Workspace.CurrentCamera
		if camera and typeof(p.min) == "Vector3" then
			local distance = (camera.CFrame.Position - p.min).Magnitude
			if distance > 1200 then
				return
			end
			CombatVfx.shake(math.clamp(1 - distance / 450, 0, 1) * 0.9)
		end
		BuildingFxController.fall(p)
	end
end

function BuildingFxController.start()
	BuildingFxController.build(Workspace)
	Net.get("CityEvent").OnClientEvent:Connect(BuildingFxController.onEvent)
	local sinceRefresh = 0
	RunService.Heartbeat:Connect(function(dt)
		if #falls > 0 or #lifts > 0 then
			BuildingFxController.step(math.min(dt, 0.05))
		end
		sinceRefresh += dt
		if sinceRefresh > 0.4 then
			sinceRefresh = 0
			local camera = Workspace.CurrentCamera
			if camera then
				BuildingFxController.refresh(camera.CFrame.Position, os.clock())
			end
		end
	end)
end

return BuildingFxController

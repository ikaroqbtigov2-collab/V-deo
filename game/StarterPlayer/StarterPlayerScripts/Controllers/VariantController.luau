--!strict
-- The variants on this client (VariantKit on the server), and Unbreakable, whose moves are built the same way.
--   * everybody's: what their blows look like and sound like ("VariantFx"), the block in the Prisioneiro's hands, the
--     mark where he lands, the lines a fast body leaves behind
--   * the own body when the server says "Leg": flies that stretch (LegRules) and faces what it goes for
--   * the own body when somebody holds it (attribute Grabbed): it does nothing until it is let go
-- Nothing here decides a hit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = Shared:WaitForChild("Combat")
local CombatVfx = require(Combat:WaitForChild("CombatVfx"))
local GrabPaths = require(Combat:WaitForChild("GrabPaths"))
local LegRules = require(Combat:WaitForChild("LegRules"))
local RigAnimator = require(Combat:WaitForChild("RigAnimator"))
local SoundKit = require(Shared:WaitForChild("Audio"):WaitForChild("SoundKit"))
local MagnetVfx = require(Shared:WaitForChild("Vfx"):WaitForChild("MagnetVfx"))
local VariantVfx = require(Shared:WaitForChild("Vfx"):WaitForChild("VariantVfx"))
local VfxKit = require(Shared:WaitForChild("Vfx"):WaitForChild("VfxKit"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local ChannelController = require(script.Parent:WaitForChild("ChannelController"))
local FlightController = require(script.Parent:WaitForChild("FlightController"))
local MovementController = require(script.Parent:WaitForChild("MovementController"))
local WebController = require(script.Parent:WaitForChild("WebController"))

local player = Players.LocalPlayer
local VariantController = {}

local LINES = Color3.fromRGB(206, 200, 190)
local SHADOW = Color3.fromRGB(26, 23, 21)
local LINE_CLIPS = { mascarado_zigue1 = true, mascarado_zigue2 = true, variante_mergulho = true, calvo_corrida = true, invasor_finta = true, invasor_desvio = true, variante_agarrar = true, masc_rasteira = true, ar_baixo = true, ar_frente = true, ar_cima = true, unb_voador = true, unb_giro = true, unb_desequilibra = true, unb_corpo = true, unb_extra = true, unb_extra_ar = true, unb_costas = true, unb_final = true }
local LINE_CHANNEL: { [string]: boolean } = { Pursuit = true, PursuitLow = true, Curve = true, Climb = true, Plunge = true, WebFly = true, WebDive = true, Maul = true, MaulAir = true, MaulDrag = true, MaulDragAir = true, Pounce = true, Gallows = true, Stomp = true } -- Unbreakable's
local SCRAPE: { [string]: boolean } = { masc_rasteira = true, unb_derrapa = true } -- moves that drag along the street, and the channels that do
local SCRAPE_CHANNEL: { [string]: boolean } = { Charge = true, Haul = true, PursuitLow = true, Drag = true, Maul = true, MaulDrag = true }
local SHAKE: { [string]: number } = { Punch = 0.12, Launch = 0.5, Slam = 0.95, Wreck = 1.1, Burst = 0.8, Rip = 0.3, Parry = 0.45, Catch = 0.2 }
local SOUND: { [string]: string } = { Launch = "HitWeight", Slam = "Slam", Wreck = "Blast", Burst = "Slam", Rip = "Rumble", TakeOff = "TakeOff", Dash = "Dash", Catch = "HitWeight", Parry = "Block" }

type Moving = { leg: LegRules.Leg, target: BasePart?, untilT: number }
local moving: Moving? = nil
local facing: { target: BasePart?, dir: Vector3, untilT: number }? = nil
local wasGrabbed = false
local thrown: { vel: Vector3, at: number }? = nil -- the last Knock: said again right after being let go
local letGoAt = -math.huge

local blocks: { [Model]: { chunk: VariantVfx.Chunk, untilT: number } } = {}
local marks: { { mark: MagnetVfx.Telegraph, from: number, seconds: number } } = {}
local held: { [Model]: { path: string, at: number } } = {} -- lifted by somebody (GrabPaths)
local sliding: { [Model]: number } = {} -- pushed away on their feet, until when
local dusted: { [Model]: number } = {}
local trail: { [Model]: { last: Vector3, at: number } } = {}

local function part(model: Model, name: string): BasePart?
	local p = model:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p else nil
end

local function me(): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and part(character, "HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 then
		return nil, nil, nil
	end
	return character, humanoid, root
end

local function flat(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.1 then f.Unit else nil
end

-- The own body --------------------------------------------------------------------------------------------------

local function height(character: Model, root: BasePart): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { character, VfxKit.folder() }
	for model in RigAnimator.tracked() do
		table.insert(ignore, model)
	end
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -60, 0), params)
	return if hit then hit.Distance else 60
end

local function endLeg()
	local m = moving
	if m == nil then
		return
	end
	moving = nil
	local _, humanoid, root = me()
	if humanoid == nil or root == nil then
		return
	end
	local v = root.AssemblyLinearVelocity * (m.leg.keep or 0.2)
	if FlightController.isFlying() then
		if m.leg.land then
			FlightController.stop()
			root.AssemblyLinearVelocity = Vector3.zero
		else
			FlightController.override(v, 0.05, root.CFrame.LookVector)
		end
	else
		root.AssemblyLinearVelocity = Vector3.new(v.X, math.min(v.Y, 12), v.Z)
	end
end

local function begin(p: any)
	local speed, seconds = tonumber(p.speed), tonumber(p.seconds)
	if speed == nil or seconds == nil then
		endLeg()
		return
	end
	local character, humanoid, root = me()
	if character == nil or humanoid == nil or root == nil then
		return
	end
	local eyes = if typeof(p.look) == "Instance" and p.look:IsA("Model") then part(p.look, "HumanoidRootPart") else nil
	local target = if typeof(p.target) == "Instance" and p.target:IsA("Model") then part(p.target, "HumanoidRootPart") else nil
	local leg: LegRules.Leg = {
		target = p.target, to = if typeof(p.to) == "Vector3" then p.to else nil, dir = if typeof(p.dir) == "Vector3" then p.dir else nil,
		steer = p.steer == true, speed = math.clamp(speed, 0, 260), seconds = math.clamp(seconds, 0, 8), standoff = tonumber(p.standoff),
		fly = p.fly == true, land = p.land == true, keep = tonumber(p.keep), through = p.through == true,
		orbit = tonumber(p.orbit), turn = tonumber(p.turn), rise = tonumber(p.rise),
	}
	moving = { leg = leg, target = target, untilT = os.clock() + leg.seconds }
	if leg.fly and not FlightController.isFlying() then
		FlightController.takeOff()
	end
	if leg.through then
		thrown = nil
		FlightController.settle()
	end
	if eyes then
		facing = { target = eyes, dir = root.CFrame.LookVector, untilT = os.clock() + leg.seconds + 0.15 }
	elseif target then
		facing = { target = target, dir = root.CFrame.LookVector, untilT = os.clock() + leg.seconds + 0.5 }
	elseif leg.dir or leg.to then
		local way = flat(leg.dir or ((leg.to :: Vector3) - root.Position))
		if way then -- going straight up or down it keeps looking where it did
			facing = { target = nil, dir = way, untilT = os.clock() + math.min(leg.seconds, 0.8) }
		end
	end
end

local function grabbed(character: Model, humanoid: Humanoid): boolean
	local on = character:GetAttribute("Grabbed") ~= nil
	if on then
		moving, facing = nil, nil
		humanoid.PlatformStand = true
	elseif wasGrabbed then
		letGoAt = os.clock()
		if not (thrown and letGoAt - thrown.at < 0.3) then
			humanoid.PlatformStand = false
		end
	end
	wasGrabbed = on
	return on
end

local function stepBody(dt: number)
	local character, humanoid, root = me()
	if character == nil or humanoid == nil or root == nil then
		moving, facing, wasGrabbed = nil, nil, false
		return
	end
	if grabbed(character, humanoid) then
		return
	end
	local t = os.clock()
	-- the server hands the body back and throws it at the same moment; what arrived first does not matter
	local th = thrown
	if th and not FlightController.isFlying() and t - letGoAt < 0.12 and t - th.at < 0.4 then
		root.AssemblyLinearVelocity = th.vel
	end
	if not (moving and moving.leg.through) and (character:GetAttribute("StunUntil") or 0) > Workspace:GetServerTimeNow() then
		moving, facing = nil, nil
		return
	end
	local m, f = moving, facing
	local flying = FlightController.isFlying()
	if f then
		local dir = if f.target and f.target.Parent then flat(f.target.Position - root.Position) else f.dir
		if t > f.untilT then
			facing = nil
			if not flying then
				humanoid.AutoRotate = not MovementController.isLocked()
			end
		elseif flying then
			if dir and m == nil then
				FlightController.face(dir, 0.1)
			end
		else
			MovementController.yield(0.1)
			humanoid.AutoRotate = false
			if dir then
				root.CFrame = root.CFrame:Lerp(CFrame.lookAt(root.Position, root.Position + dir), 1 - math.exp(-dt * 24))
			end
			f.dir = dir or f.dir
		end
	end
	if m == nil then
		return
	end
	if t > m.untilT or (m.leg.target and (m.target == nil or m.target.Parent == nil)) then
		endLeg()
		return
	end
	local leg = m.leg
	local at = if m.target then m.target.Position else nil
	local aim = if leg.steer then ChannelController.aim() else nil
	local v = LegRules.velocity(root.Position, leg, at, aim, if leg.steer then height(character, root) else nil)
	if flying then
		local face = if f and f.target and f.target.Parent then flat(f.target.Position - root.Position) elseif at then flat(at - root.Position) elseif f then f.dir else flat(v)
		FlightController.override(v, 0.1, face or root.CFrame.LookVector, LegRules.pitch(v, leg))
	else
		if v.Y > 6 and humanoid.FloorMaterial ~= Enum.Material.Air then
			humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		end
		root.AssemblyLinearVelocity = v + Vector3.new(0, Workspace.Gravity * dt, 0)
	end
end

-- Everybody's ----------------------------------------------------------------------------------------------------

local function shakeFrom(pos: Vector3, amount: number)
	local camera = Workspace.CurrentCamera
	if camera then
		CombatVfx.shake(amount * math.clamp(1 - (camera.CFrame.Position - pos).Magnitude / 130, 0, 1))
	end
end

local function dropBlock(model: Model)
	local b = blocks[model]
	if b then
		blocks[model] = nil
		b.chunk.destroy()
	end
end

function VariantController.onFx(kind: string, p: any)
	if type(p) ~= "table" then
		return
	end
	local who: Model? = if typeof(p.who) == "Instance" and p.who:IsA("Model") then p.who else nil
	if kind == "Leg" then
		local seconds = if type(p) == "table" then tonumber(p.seconds) else nil
		WebController.rest(if seconds then math.clamp(seconds, 0, 4) + 0.05 else 0) -- the swing does not pull against it; none: over early
		begin(p)
	elseif kind == "Knock" and typeof(p.vel) == "Vector3" then
		moving, facing = nil, nil
		thrown = if p.hold then nil else { vel = p.vel, at = os.clock() }
	elseif kind == "Shot" and p.style == "rubble" and who then
		dropBlock(who)
	elseif kind == "VariantFx" and type(p.name) == "string" and typeof(p.pos) == "Vector3" then
		local scale = tonumber(p.scale) or 1
		local colors = if type(p.colors) == "table" then p.colors else nil
		if p.name == "Mark" then
			local radius = math.clamp(tonumber(p.radius) or 10, 2, 40)
			table.insert(marks, { mark = MagnetVfx.newTelegraph(p.pos, radius, SHADOW), from = os.clock(), seconds = math.clamp(tonumber(p.seconds) or 0.7, 0.2, 3) })
			return
		end
		if typeof(p.slide) == "Instance" and p.slide:IsA("Model") then
			sliding[p.slide] = os.clock() + 0.34
		end
		VariantVfx.play(p.name, p.pos, if typeof(p.dir) == "Vector3" then p.dir else nil, scale, colors)
		if SOUND[p.name] then
			SoundKit.play(SOUND[p.name], p.pos)
		end
		if SHAKE[p.name] then
			shakeFrom(p.pos, SHAKE[p.name] * math.min(scale, 1.5))
		end
		if p.name == "Rip" and who then
			dropBlock(who)
			blocks[who] = { chunk = VariantVfx.newChunk(tonumber(p.size) or 5, colors), untilT = os.clock() + (tonumber(p.hold) or 0.5) + 0.4 }
		end
	end
end

-- Lines behind a body that crosses the street in a blink.
local function lines(model: Model, root: BasePart, t: number)
	local id = RigAnimator.doing(model, t)
	local tr = trail[model]
	local channel = model:GetAttribute("Channel")
	if not ((id ~= nil and (LINE_CLIPS :: any)[id]) or (type(channel) == "string" and LINE_CHANNEL[channel])) then
		if tr then
			trail[model] = nil
		end
		return
	end
	if tr == nil then
		trail[model] = { last = root.Position, at = t }
	elseif t - tr.at > 0.04 then
		if (root.Position - tr.last).Magnitude > 2 then
			local off = Vector3.new(0, math.random() * 4 - 2, 0) + root.CFrame.RightVector * (math.random() * 3 - 1.5)
			CombatVfx.streak(tr.last + off, root.Position + off, LINES)
		end
		tr.last, tr.at = root.Position, t
	end
end

-- Held up by somebody: the weld goes along the path the hands draw. From when this client saw it start, like the pose.
local function carried(model: Model, t: number)
	local path = model:GetAttribute("GrabPath")
	local h = held[model]
	if type(path) ~= "string" or GrabPaths.PATHS[path] == nil then
		held[model] = nil
		return
	end
	if h == nil or h.path ~= path then
		h = { path = path, at = t }
		held[model] = h
	end
	local root = part(model, "HumanoidRootPart")
	local weld = if root then root:FindFirstChild("GrabWeld") else nil
	if weld and weld:IsA("Weld") then
		weld.C0 = GrabPaths.at(path, t - (h :: any).at)
	end
end

-- Feet, knees or a back along the street.
local function scrape(model: Model, root: BasePart, t: number)
	local id = RigAnimator.doing(model, t)
	local channel = model:GetAttribute("Channel")
	local on = (sliding[model] or 0) > t or (id ~= nil and SCRAPE[id]) or (type(channel) == "string" and SCRAPE_CHANNEL[channel]) or model:GetAttribute("GrabPath") == "face" -- by the face, along the street
	if not on or t - (dusted[model] or -math.huge) < 0.055 or root.AssemblyLinearVelocity.Magnitude < 14 then
		return
	end
	dusted[model] = t
	VariantVfx.play("Scrape", root.Position - Vector3.new(0, 2.9, 0), Vector3.yAxis)
end

function VariantController.step(dt: number, clock: number?)
	local t = clock or os.clock()
	for model in RigAnimator.tracked() do
		carried(model, t)
		local own = part(model, "HumanoidRootPart")
		if own then
			scrape(model, own, t)
		end
		local root = if model:GetAttribute("Team") == "Variant" or model:GetAttribute("Momentum") ~= nil then part(model, "HumanoidRootPart") else nil
		if root then
			lines(model, root, t)
		end
	end
	for _, list in { held, sliding, dusted } :: { { [Model]: any } } do
		for model in list do
			if model.Parent == nil then
				list[model] = nil
			end
		end
	end
	for model, b in blocks do
		local right, left = part(model, "Right Arm"), part(model, "Left Arm")
		if t > b.untilT or right == nil or left == nil or model.Parent == nil or (model:GetAttribute("StunUntil") or 0) > Workspace:GetServerTimeNow() then
			dropBlock(model)
			continue
		end
		-- between the two hands, resting on them
		local hands = (right.CFrame * Vector3.new(0, -1.2, 0) + left.CFrame * Vector3.new(0, -1.2, 0)) / 2
		local out = -(right.CFrame.UpVector + left.CFrame.UpVector)
		b.chunk.set(CFrame.new(hands + (if out.Magnitude > 0.1 then out.Unit else Vector3.yAxis) * 1.9) * right.CFrame.Rotation)
	end
	for i = #marks, 1, -1 do
		local k = marks[i]
		local progress = (t - k.from) / k.seconds
		if progress > 1.15 then
			table.remove(marks, i)
			k.mark.destroy()
		else
			k.mark.update(math.min(progress, 1), dt)
		end
	end
end

function VariantController.start()
	Net.get("CombatFx").OnClientEvent:Connect(VariantController.onFx)
	player.CharacterAdded:Connect(function()
		moving, facing, thrown, wasGrabbed = nil, nil, nil, false
	end)
	RunService.Heartbeat:Connect(stepBody)
	-- after RigAnimator posed everyone
	RunService:BindToRenderStep("VariantFx", Enum.RenderPriority.Camera.Value + 3, function(dt: number)
		VariantController.step(dt)
	end)
end

return VariantController

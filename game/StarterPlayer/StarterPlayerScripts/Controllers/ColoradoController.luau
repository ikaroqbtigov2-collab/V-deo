--!strict
-- El Colorado on this client.
--   * everybody's: the hammer and the horn in the hands while a clip of his plays (PROPS), the waves, the paralysis with
--     its kept blows (attributes FrozenAt, FrozenUntil, FrozenHits), the release, the last blow
--   * the own body when the server says "Rush": it goes to the target and stays in front of it until told to stop
--   * "Notice": a line for the player whose move found nobody
-- Nothing here decides a hit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = Shared:WaitForChild("Combat")
local ColoradoRules = require(Combat:WaitForChild("ColoradoRules"))
local CombatConfig = require(Combat:WaitForChild("CombatConfig"))
local CombatVfx = require(Combat:WaitForChild("CombatVfx"))
local RigAnimator = require(Combat:WaitForChild("RigAnimator"))
local SoundKit = require(Shared:WaitForChild("Audio"):WaitForChild("SoundKit"))
local ColoradoVfx = require(Shared:WaitForChild("Vfx"):WaitForChild("ColoradoVfx"))
local ShapeFx = require(Shared:WaitForChild("Vfx"):WaitForChild("ShapeFx"))
local VfxKit = require(Shared:WaitForChild("Vfx"):WaitForChild("VfxKit"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local MovementController = require(script.Parent:WaitForChild("MovementController"))

local player = Players.LocalPlayer
local ColoradoController = {}

local SEE = 420 -- studs: further than this no props and no hold
local GOLD = Color3.fromRGB(255, 190, 52)

-- What is in the hands during each clip, from which frame to which.
type InHand = { horn: boolean?, one: boolean?, roll: number?, tip: number?, from: number, to: number }
local PROPS: { [string]: InHand } = {
	colorado_marreta = { tip = 26, from = 4, to = 70 },
	colorado_buzina = { horn = true, from = 7, to = 78 },
	colorado_heroico = { one = true, roll = 90, tip = 6, from = 12, to = 66 },
	colorado_investida = { one = true, tip = 14, from = 0, to = 72 },
	colorado_combo1 = { roll = 90, tip = 20, from = 0, to = 32 },
	colorado_combo2 = { roll = 90, tip = 20, from = 0, to = 32 },
	colorado_combo3 = { tip = 24, from = 0, to = 34 },
	colorado_final = { roll = 90, tip = 18, from = 12, to = 76 },
	colorado_errou = { roll = 90, tip = 16, from = 0, to = 50 },
}
ColoradoController.PROPS = PROPS

type Actor = {
	hammer: ColoradoVfx.Prop?, horn: ColoradoVfx.HornProp?, squeezeAt: number,
	hood: { weld: Weld, c0: CFrame }?, hooded: boolean, buzz: number,
	hold: ColoradoVfx.Hold?, kept: number, streakAt: number, last: Vector3?,
}
local actors: { [Model]: Actor } = {}
type Rush = { target: BasePart, speed: number, standoff: number, reach: number, untilT: number }
local rush: Rush? = nil
local facing: { dir: Vector3, untilT: number }? = nil

local function actorOf(model: Model): Actor
	local a = actors[model]
	if a == nil then
		a = { hammer = nil, horn = nil, squeezeAt = -math.huge, hood = nil, hooded = false, buzz = 0, hold = nil, kept = 0, streakAt = 0, last = nil }
		actors[model] = a
	end
	return a
end

local function part(model: Model, name: string): BasePart?
	local p = model:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p else nil
end

local function shakeFrom(pos: Vector3, amount: number, reach: number)
	local camera = Workspace.CurrentCamera
	if camera then
		CombatVfx.shake(amount * math.clamp(1 - (camera.CFrame.Position - pos).Magnitude / reach, 0, 1))
	end
end

-- Props --------------------------------------------------------------------------------------------------------

local function hold(a: Actor, model: Model, id: string?, frame: number)
	local item = if id then PROPS[id] else nil
	local on = item ~= nil and frame >= item.from and frame <= item.to
	local right, left = part(model, "Right Arm"), part(model, "Left Arm")
	local size: number = model:GetAttribute("BodyScale") or 1
	if on and item and right and item.horn then
		local horn = a.horn or ColoradoVfx.newHorn()
		a.horn = horn
		if not horn.shown() then
			ColoradoVfx.play("Pop", right.CFrame * Vector3.new(0, -1, 0))
		end
		horn.show(true)
		-- the right hand has the bulb in its palm, the left one closes on it
		local at = right.CFrame * Vector3.new(0, -right.Size.Y * 0.42, 0)
		local dir = -right.CFrame.UpVector
		horn.set(CFrame.lookAt(at, at + dir, right.CFrame.LookVector) * CFrame.new(-0.05, 0.05, -1.4))
		local e = os.clock() - a.squeezeAt
		horn.squeeze(if e < 0.05 then e / 0.05 elseif e < 0.24 then 1 - (e - 0.05) / 0.19 else 0)
	elseif a.horn and a.horn.shown() then
		a.horn.show(false)
	end
	if on and item and right and not item.horn then
		local hammer = a.hammer or ColoradoVfx.newHammer(nil, size)
		a.hammer = hammer
		if not hammer.shown() then
			ColoradoVfx.play("Pop", right.CFrame * Vector3.new(0, -1, 0))
		end
		hammer.show(true)
		local root = part(model, "HumanoidRootPart")
		local cf = ColoradoVfx.inHands(right, left, not item.one, item.roll or 0, item.tip or 20)
		hammer.set(if root then ColoradoVfx.overFloor(cf, root.Position.Y - 3 * size, root.CFrame.LookVector, size) else cf)
	elseif a.hammer and a.hammer.shown() then
		a.hammer.show(false)
	end
end

-- The vinyl antennae (one piece with the hood): a hint of movement always, a fast shiver while they listen or blow.
local function antennae(a: Actor, model: Model, dt: number, t: number)
	if not a.hooded then
		a.hooded = true
		for _, w in model:GetDescendants() do
			if w:IsA("Weld") and w.Part0 and w.Part0:GetAttribute("Costume") and w.Part1 and w.Part1.Name == "Head" and w.Part0:FindFirstChildOfClass("SpecialMesh") then
				a.hood = { weld = w, c0 = w.C0 }
				break
			end
		end
	end
	local hood = a.hood
	if hood == nil or hood.weld.Parent == nil then
		return
	end
	a.buzz = math.max(a.buzz - dt * 1.6, 0)
	local want = if model:GetAttribute("Channel") == "Sense" then 1 else a.buzz
	local slow = math.sin(t * 2.3) * 0.006
	hood.weld.C0 = CFrame.Angles(slow + math.sin(t * 88) * 0.024 * want, 0, math.sin(t * 1.7) * 0.007 + math.sin(t * 97) * 0.028 * want) * hood.c0
end

-- The paralysed ------------------------------------------------------------------------------------------------

local function sizeOf(model: Model): number
	return model:GetAttribute("BodyScale") or 1
end

local function paralysis(a: Actor, model: Model, root: BasePart, dt: number, now: number)
	local untilT = model:GetAttribute("FrozenUntil")
	if type(untilT) == "number" and untilT > now - 0.5 then
		local h = a.hold or ColoradoVfx.newHold(sizeOf(model))
		a.hold = h
		local hits = model:GetAttribute("FrozenHits") or 0
		if hits > a.kept then
			ColoradoVfx.play("Kept", ColoradoVfx.somewhere(root.Position, 0.8 * sizeOf(model)))
			SoundKit.play("HitKept", root.Position)
		end
		a.kept = hits
		local from = model:GetAttribute("FrozenAt") or untilT - 3
		h.update(root.Position, hits, math.clamp((untilT - now) / math.max(untilT - from, 0.1), 0, 1), dt)
	elseif a.hold then
		a.hold.destroy() -- released without its message (they left, the match ended)
		a.hold, a.kept = nil, 0
	end
end

-- One hit after another, then the big one. `share`: how much of the health it was.
local function release(model: Model, hits: number, share: number)
	local root = part(model, "HumanoidRootPart")
	if root == nil then
		return
	end
	local a = actorOf(model)
	if a.hold then
		a.hold.release(root.Position)
		a.hold, a.kept = nil, 0
	end
	if hits <= 0 then
		ColoradoVfx.play("Kept", root.Position, nil, 2)
		return
	end
	local n = math.min(hits, 8)
	local size = sizeOf(model)
	for i = 1, n do
		task.delay((i - 1) * 0.045, function()
			if root.Parent then
				ColoradoVfx.play("Tap", ColoradoVfx.somewhere(root.Position, size))
				SoundKit.play("Hit", root.Position)
			end
		end)
	end
	task.delay(n * 0.045 + 0.05, function()
		if root.Parent then
			ColoradoVfx.play("Release", root.Position, nil, if share > 0.35 then 1.35 else 1)
			SoundKit.play("StunRelease", root.Position)
			CombatVfx.flash(model)
			shakeFrom(root.Position, 0.5 + math.min(share, 0.5) * 1.6, 120)
		end
	end)
end

-- The own body --------------------------------------------------------------------------------------------------

local function me(): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and part(character, "HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 then
		return nil, nil, nil
	end
	return character, humanoid, root
end

local function letGo()
	if rush == nil and facing == nil then
		return
	end
	local rushed = rush ~= nil
	rush, facing = nil, nil
	local _, humanoid, root = me()
	if humanoid and root then
		humanoid.AutoRotate = not MovementController.isLocked()
		if rushed then
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(v.X * 0.25, math.clamp(v.Y, -20, 12), v.Z * 0.25)
		end
	end
end

local function face(root: BasePart, dir: Vector3, rate: number)
	local f = Vector3.new(dir.X, 0, dir.Z)
	if f.Magnitude > 0.1 then
		root.CFrame = root.CFrame:Lerp(CFrame.lookAt(root.Position, root.Position + f), rate)
	end
end

local function stepBody(dt: number)
	local r, f = rush, facing
	if r == nil and f == nil then
		return
	end
	local character, humanoid, root = me()
	local t = os.clock()
	if character == nil or humanoid == nil or root == nil or (character:GetAttribute("StunUntil") or 0) > Workspace:GetServerTimeNow() then
		letGo()
		return
	end
	humanoid.AutoRotate = false
	if r then
		local gone = r.target.Parent == nil or (r.target.Position - root.Position).Magnitude > r.reach
		if t > r.untilT or gone then
			letGo()
			return
		end
		local to = r.target.Position - root.Position
		if to.Y > 1.5 and humanoid.FloorMaterial ~= Enum.Material.Air then
			humanoid:ChangeState(Enum.HumanoidStateType.Freefall) -- off the ground, after somebody who flies
		end
		root.AssemblyLinearVelocity = ColoradoRules.chase(root.Position, r.target.Position, r.standoff, r.speed) + Vector3.new(0, Workspace.Gravity * dt, 0)
		face(root, to, 1 - math.exp(-dt * 22))
	elseif f then
		if t > f.untilT then
			letGo()
			return
		end
		face(root, f.dir, 1 - math.exp(-dt * 16))
	end
end

-- Messages -------------------------------------------------------------------------------------------------------

-- A short pull of the camera on the last blow, for the two of them.
local function punch()
	local camera = Workspace.CurrentCamera
	if camera == nil or VfxKit.calm() or player:GetAttribute("AtWheel") then
		return
	end
	local character = player.Character
	if character and character:GetAttribute("Flying") then
		return -- FlightController has the view
	end
	local base = camera.FieldOfView
	camera.FieldOfView = base - 11
	TweenService:Create(camera, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = base }):Play()
end

function ColoradoController.onFx(kind: string, p: any)
	if type(p) ~= "table" then
		return
	end
	local who: Model? = if typeof(p.who) == "Instance" and p.who:IsA("Model") then p.who else nil
	local mine = who ~= nil and who == player.Character
	if kind == "Rush" then
		if typeof(p.target) == "Instance" and p.target:IsA("Model") and p.target.PrimaryPart then
			facing = nil
			rush = {
				target = p.target.PrimaryPart, speed = tonumber(p.speed) or 60, standoff = tonumber(p.standoff) or ColoradoRules.STANDOFF,
				reach = tonumber(p.reach) or 40, untilT = os.clock() + math.clamp(tonumber(p.seconds) or 0.5, 0, 6),
			}
		else
			letGo()
		end
	elseif kind == "Notice" then
		local hud = script.Parent:FindFirstChild("HudController")
		if hud and hud:IsA("ModuleScript") and type(p.text) == "string" then
			(require(hud) :: any).notice(p.text)
		end
	elseif kind == "Hammer" and typeof(p.pos) == "Vector3" then
		local ground = Workspace:Raycast(p.pos + Vector3.new(0, 1, 0), Vector3.new(0, -7, 0))
		ColoradoVfx.play("Knock", if ground then ground.Position + Vector3.new(0, 0.2, 0) else p.pos)
		SoundKit.play("Chipote", p.pos)
		shakeFrom(p.pos, if mine then 0.28 else 0.16, 50)
	elseif kind == "HammerTap" and typeof(p.pos) == "Vector3" then
		ColoradoVfx.play("Tap", p.pos, if typeof(p.dir) == "Vector3" then p.dir else nil)
		SoundKit.play("Chipote", p.pos)
	elseif kind == "Horn" and who then
		local a = actorOf(who)
		a.squeezeAt = os.clock()
		a.buzz = 0.6
		local root = part(who, "HumanoidRootPart")
		local from = if a.horn and a.horn.shown() then a.horn.mouth() elseif root then root.Position + root.CFrame.LookVector * 3 else nil
		if from then
			ColoradoVfx.play("Wave", from, if typeof(p.dir) == "Vector3" then p.dir else nil)
			SoundKit.play("SqueezeHorn", from)
		end
	elseif kind == "Freeze" and who then
		local root = part(who, "HumanoidRootPart")
		if root then
			ColoradoVfx.play("Lock", root.Position)
			SoundKit.play("Stunned", root.Position)
		end
		if mine then
			shakeFrom(Workspace.CurrentCamera.CFrame.Position, 0.35, 10)
		end
	elseif kind == "Thaw" and who then
		release(who, tonumber(p.hits) or 0, tonumber(p.share) or 0)
	elseif kind == "Sense" and who then
		actorOf(who).buzz = 1
		if typeof(p.dir) == "Vector3" then
			RigAnimator.play(who, "colorado_achei", 0.15, 0.3)
			if mine then
				rush = nil
				facing = { dir = p.dir, untilT = os.clock() + 0.6 }
			end
		end
		local root = part(who, "HumanoidRootPart")
		if root then
			SoundKit.play("Antennae", root.Position)
		end
	elseif kind == "SurpriseFinal" and typeof(p.pos) == "Vector3" then
		if p.landed then
			ColoradoVfx.play("Launch", p.pos, if typeof(p.dir) == "Vector3" then p.dir else nil)
			SoundKit.play("Blast", p.pos)
			SoundKit.play("Chipote", p.pos)
			shakeFrom(p.pos, 1.1, 110)
			local stop = CombatConfig.HitStop * 2
			for _, body in { who, p.victim } do
				if typeof(body) == "Instance" and body:IsA("Model") then
					RigAnimator.freeze(body, stop)
				end
			end
			if mine or p.victim == player.Character then
				punch()
			end
		end
	end
end

local function forget(model: Model, a: Actor)
	for _, prop in { a.hammer :: any, a.horn :: any, a.hold :: any } do
		if prop then
			prop.destroy()
		end
	end
	actors[model] = nil
end

-- One frame of everybody (after the poses, so the hands are where they are drawn).
function ColoradoController.step(dt: number, clock: number?)
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	local now, t = Workspace:GetServerTimeNow(), clock or os.clock()
	for model in RigAnimator.tracked() do
		local his = model:GetAttribute("CharacterId") == "Colorado"
		if not his and model:GetAttribute("FrozenUntil") == nil and actors[model] == nil then
			continue
		end
		local root = part(model, "HumanoidRootPart")
		if root == nil then
			continue
		end
		local a = actorOf(model)
		if (root.Position - eye).Magnitude > SEE then
			forget(model, a)
			continue
		end
		if his then
			local id, frame = RigAnimator.doing(model, t)
			hold(a, model, id, frame)
			antennae(a, model, dt, t)
			if id == "colorado_investida" and t > a.streakAt then -- the run leaves lines behind
				a.streakAt = t + 0.045
				local from = a.last
				if from and (root.Position - from).Magnitude > 1.5 then
					local off = Vector3.new(0, math.random() * 4 - 2, 0) + root.CFrame.RightVector * (math.random() * 3 - 1.5)
					CombatVfx.streak(from + off, root.Position + off, GOLD)
				end
				a.last = root.Position
			elseif id ~= "colorado_investida" then
				a.last = nil
			end
		end
		paralysis(a, model, root, dt, now)
	end
	for model, a in actors do
		if model.Parent == nil then
			forget(model, a)
		end
	end
end

function ColoradoController.start()
	Net.get("CombatFx").OnClientEvent:Connect(ColoradoController.onFx)
	player.CharacterAdded:Connect(function()
		rush, facing = nil, nil
	end)
	RunService.Heartbeat:Connect(stepBody)
	-- after RigAnimator posed everyone (CombatPoses, Camera + 1)
	RunService:BindToRenderStep("ColoradoFx", Enum.RenderPriority.Camera.Value + 3, function(dt: number)
		ColoradoController.step(dt)
		ShapeFx.step(dt)
	end)
end

return ColoradoController

--!strict
-- Webs on this client: the swing of the own body, and what everybody's webs look like.
-- The swing is physics (WebRules), not a move: every frame the speed the body has goes in and what the line leaves of it
-- comes out, so nothing he brought with him is lost. The server (WebLine) says which web holds and what the blows do.
--
-- Hold jump in the air = a web, and another one as soon as he may; let go = off, with what speed he had.
-- Aimed at somebody up there it holds on to them. On a line: block (F / Bloquear) pulls it in, dash (C, Ctrl / Esquivar)
-- lets it out; close to them he climbs on to their back. Punch: from their back his five blows, out of a swing the flying kick.
-- On a wall (WallRules): in the air, pushing the stick against one, he sticks to it and climbs wherever the stick says, round
-- corners and over the edge of the roof. Jump leaps off, dash lets go, the flying kick works from there. Not a move: no key, no cooldown.
-- CombatController asks here first (press, release, attack, reel, pay). It never requires this module's callers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = Shared:WaitForChild("Combat")
local CombatVfx = require(Combat:WaitForChild("CombatVfx"))
local Poses = require(Combat:WaitForChild("Poses"))
local RigAnimator = require(Combat:WaitForChild("RigAnimator"))
local Teams = require(Combat:WaitForChild("Teams"))
local WallRules = require(Combat:WaitForChild("WallRules"))
local WebRules = require(Combat:WaitForChild("WebRules"))
local HeroData = require(Shared:WaitForChild("Config"):WaitForChild("HeroData"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local SoundKit = require(Shared:WaitForChild("Audio"):WaitForChild("SoundKit"))
local VfxKit = require(Shared:WaitForChild("Vfx"):WaitForChild("VfxKit"))
local VariantVfx = require(Shared:WaitForChild("Vfx"):WaitForChild("VariantVfx"))
local WebVfx = require(Shared:WaitForChild("Vfx"):WaitForChild("WebVfx"))
local HudController = require(script.Parent:WaitForChild("HudController"))
local MovementController = require(script.Parent:WaitForChild("MovementController"))
local TouchController = require(script.Parent:WaitForChild("TouchController"))

local WebController = {}

local WEB, TIE, KICK, HANG = WebRules.WEB, WebRules.TIE, WebRules.KICK, WebRules.HANG
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local STAND = 3.4 -- the street is this near under the root: he stands on it
local FEET = 3
local FOV = { from = 45, by = 0.17, most = 18 }

local player = Players.LocalPlayer
local remote: RemoteEvent

-- The own swing ---------------------------------------------------------------------------------------------------------

local body = WebRules.body(Vector3.zero)
local swinging = false -- from the first web until he stands again
local bank = Vector3.zero -- how far he leans into a curve with no line
local BANK = 0.42
local held, heldAt = false, 0 -- the jump button
local reel, pay = false, false
local onBody: Model? = nil -- whose body the line holds
local onBack = false
local shotAt = -math.huge
local letAt = -math.huge
local readyAt = 0 -- the next web on a body
local kickAt = 0
local blowAt = 0
local climbAt = 0
local restUntil = 0 -- something else moves the body until then
local attitude = CFrame.identity
local baseFov: number? = nil
local fell = 0 -- speed downwards, the last frame
local wall: WallRules.Wall? = nil -- the one he climbs
local wallAt = 0 -- when he may take hold of one again

-- (No player in the editor, where the tests draw webs.)
local function mine(): Model?
	return if player then player.Character else nil
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function me(): (Model?, Humanoid?, BasePart?)
	local character = mine()
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid == nil or humanoid.Health <= 0 then
		return nil, nil, nil
	end
	return character, humanoid, root
end

local function rootOf(model: Model?): BasePart?
	local r = model and model.Parent and model:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

-- Has webs, and hands free for them.
local function can(character: Model): boolean
	local def = HeroData[character:GetAttribute("CharacterId") or ""]
	return def ~= nil and def.webs == true and player:GetAttribute("InMatch") == true
		and not (player:GetAttribute("AtWheel") or player:GetAttribute("Lifted") or player:GetAttribute("GettingOut"))
		and not character:GetAttribute("Carrying") and character:GetAttribute("Grabbed") == nil and (character:GetAttribute("FrozenUntil") or 0) <= serverNow()
end

-- A blow, a move or a throw has the body now.
local function taken(character: Model, humanoid: Humanoid): boolean
	local st = serverNow()
	return (character:GetAttribute("StunUntil") or 0) > st or (character:GetAttribute("KnockUntil") or 0) > st or character:GetAttribute("Channel") ~= nil
		or humanoid.PlatformStand or os.clock() < restUntil or (character:GetAttribute("HangUntil") or 0) > st
end

local function solid(): RaycastParams
	local ignore: { Instance } = { VfxKit.folder() }
	for model in RigAnimator.tracked() do
		table.insert(ignore, model)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	return params
end

-- Only what stays where it is: a wall of the city, not a bus.
local function wallRay(): WallRules.Ray
	local params = solid()
	for _, name in { "ClientTraffic", "ClientHeavy", "ClientCars" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			params:AddToFilter(folder)
		end
	end
	return function(from: Vector3, dir: Vector3, far: number)
		local hit = Workspace:Raycast(from, dir * far, params)
		if hit == nil or not hit.Instance.Anchored then
			return nil
		end
		return { at = hit.Position, normal = hit.Normal, far = hit.Distance }
	end
end

local function rayWith(params: RaycastParams): WebRules.Ray
	return function(from: Vector3, dir: Vector3, far: number)
		local hit = Workspace:Raycast(from, dir * far, params)
		return if hit then { at = hit.Position, normal = hit.Normal, far = hit.Distance } else nil
	end
end

local function moving(humanoid: Humanoid): Vector3
	return if TouchController.isActive() then TouchController.moveVector() else humanoid.MoveDirection
end

local function looking(): Vector3
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.LookVector else -Vector3.zAxis
end

local function enemy(model: Model): boolean
	local mine, theirs = Teams.of(player), Teams.of(model)
	return theirs ~= "Lobby" and (theirs ~= mine or theirs == nil)
end

-- Whose body the aim is on: somebody up there, nothing solid between.
local function marked(p: Vector3, aim: Vector3, params: RaycastParams): Model?
	local best: Model?, least = nil, math.huge
	for model in RigAnimator.tracked() do
		local r = rootOf(model)
		local h = model:FindFirstChildOfClass("Humanoid")
		if r and h and h.Health > 0 and model ~= mine() and enemy(model) then
			local off = WebRules.off(p, aim, r.Position)
			if off and off < least and (model:GetAttribute("Flying") or Workspace:Raycast(r.Position, Vector3.new(0, -9, 0), params) == nil) and Workspace:Raycast(p, r.Position - p, params) == nil then
				best, least = model, off
			end
		end
	end
	return best
end

local function startSwing(humanoid: Humanoid, root: BasePart)
	if swinging then
		return
	end
	swinging = true
	attitude = root.CFrame.Rotation
	bank = Vector3.zero
	local camera = Workspace.CurrentCamera
	if camera then
		baseFov = baseFov or camera.FieldOfView
	end
	humanoid.AutoRotate = false
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
end

local function stopSwing(humanoid: Humanoid?, root: BasePart?)
	if not swinging then
		return
	end
	swinging = false
	CombatVfx.speedLines(0, Vector3.zero, 0)
	if humanoid then
		humanoid.AutoRotate = not MovementController.isLocked()
	end
	if root then
		local look = root.CFrame.LookVector * FLAT
		if look.Magnitude > 1e-2 then
			root.CFrame = CFrame.lookAt(root.Position, root.Position + look)
		end
	end
end

local function tellTouch()
	TouchController.setWebMode(body.line ~= nil or onBack, wall ~= nil)
end

-- Lets go; hop = off the end of a swing by himself. told: the server already knows.
local function loose(hop: boolean, told: boolean?)
	local character = mine()
	local had = body.line ~= nil or onBack
	if not had then
		return
	end
	local rising = hop and body.v.Y > -6
	local hand = if body.line then body.line.hand else 1
	if onBody then
		readyAt = os.clock() + TIE.pause
	end
	WebRules.letGo(body, rising)
	onBody, onBack = nil, false
	letAt = os.clock()
	tellTouch()
	if character and rising then
		RigAnimator.play(character, Poses.ability(if hand == 1 then "WebLetR" else "WebLetL"), 0.05, 0.42)
	end
	if not told then
		remote:FireServer("Web", "Off")
	end
end

-- Off the wall, with the speed `v`. told: the server took him off it.
local function offWall(humanoid: Humanoid?, v: Vector3, told: boolean?)
	if wall == nil then
		return
	end
	wall = nil
	wallAt = os.clock() + WallRules.WALL.again
	body.v = v
	letAt = os.clock()
	if humanoid and not humanoid.PlatformStand and humanoid:GetState() == Enum.HumanoidStateType.Physics then
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	end
	tellTouch()
	if not told then
		remote:FireServer("Web", "Unstick")
	end
end

local function drawShot(character: Model, hand: number)
	RigAnimator.play(character, Poses.ability(if hand == 1 then "WebShootR" else "WebShootL"), 0.067, 0.04)
	local root = rootOf(character)
	if root then
		SoundKit.play("WebShot", root.Position)
	end
end

local function throwWeb(character: Model, humanoid: Humanoid, root: BasePart): boolean
	if body.rest > 0 then
		return false
	end
	local params = solid()
	local p = root.Position
	local aim = (looking() + UP * 0.16).Unit
	if not swinging then
		body.v = root.AssemblyLinearVelocity
	end
	body.p = p
	local who = if os.clock() >= readyAt then marked(p, aim, params) else nil
	local whose = rootOf(who)
	if who and whose then
		if WebRules.shoot(body, { at = whose.Position, normal = UP, far = 0 }, nil) then
			local hand = (body.line :: any).hand
			onBody, shotAt = who, os.clock()
			startSwing(humanoid, root)
			drawShot(character, hand)
			remote:FireServer("Web", "Tie", who, hand)
			tellTouch()
			return true
		end
		return false
	end
	local heading = WebRules.heading(moving(humanoid), body.v, looking())
	local hit = WebRules.anchor(rayWith(params), p, aim, heading, body.side)
	if hit and WebRules.shoot(body, hit, heading) then
		local hand = (body.line :: any).hand
		onBody, shotAt = nil, os.clock()
		startSwing(humanoid, root)
		drawShot(character, hand)
		remote:FireServer("Web", "Shoot", hit.at, hand)
		tellTouch()
		return true
	end
	return false
end

-- Input (CombatController) ------------------------------------------------------------------------------------------------

-- On a line, on somebody's back or on a wall.
function WebController.tied(): boolean
	return body.line ~= nil or onBack or wall ~= nil
end

-- Up there on his own physics: nothing else should hold the body.
function WebController.swinging(): boolean
	return swinging
end

-- Something else moves the body for a moment (a dash, a punch that goes after somebody).
function WebController.rest(seconds: number)
	restUntil = os.clock() + seconds
end

-- True: the key was for the wall and for nothing else.
function WebController.press(): boolean
	held, heldAt = true, os.clock()
	local character, humanoid, root = me()
	if character == nil or humanoid == nil or root == nil or not can(character) then
		return false
	end
	if wall then
		offWall(humanoid, WallRules.leap(wall, moving(humanoid)))
		RigAnimator.play(character, Poses.ability("WebLetR"), 0.05, 0.42)
		return true
	end
	if onBack then -- off their back, away from them
		local whose = rootOf(onBody)
		local back = if whose then (root.Position - whose.Position) * FLAT else -root.CFrame.LookVector
		local out = if back.Magnitude > 0.1 then back.Unit else -root.CFrame.LookVector
		body.v = out * WebRules.JUMP.out + UP * WebRules.JUMP.up
		loose(false)
		RigAnimator.play(character, Poses.ability("WebLetR"), 0.05, 0.42)
	elseif body.line then
		loose(true)
	elseif humanoid.FloorMaterial == Enum.Material.Air and not taken(character, humanoid) then
		throwWeb(character, humanoid, root)
	end
	return false
end

function WebController.release()
	held = false
	if body.line and not onBody then
		loose(true)
	end
end

function WebController.reel(on: boolean)
	reel = on
end
function WebController.pay(on: boolean)
	pay = on
end

-- The punch. True: it was for here.
function WebController.attack(): boolean
	local character, humanoid, root = me()
	if character == nil or humanoid == nil or root == nil or not can(character) then
		return false
	end
	local t = os.clock()
	if (character:GetAttribute("AnswerUntil") or 0) > serverNow() and not taken(character, humanoid) then
		remote:FireServer("M1") -- right after a perfect dodge: a web to the face (WebLine.answer)
		return true
	end
	if onBack then
		if t >= blowAt then
			blowAt = t + HANG[1].wait
			remote:FireServer("Web", "Blow")
		end
		return true
	end
	local airborne = swinging and (body.line ~= nil or wall ~= nil or t - letAt < KICK.after)
	if not airborne or taken(character, humanoid) then
		return body.line ~= nil or wall ~= nil
	end
	if t >= kickAt then
		local aim = looking()
		local p = root.Position
		for model in RigAnimator.tracked() do
			local r = rootOf(model)
			if r and model ~= character and enemy(model) and (model == onBody or ((r.Position - p).Magnitude < KICK.range and (r.Position - p).Unit:Dot(aim) > KICK.cone)) then
				kickAt = t + 0.4 -- the server says when he may again
				remote:FireServer("Web", "Kick", aim)
				return true
			end
		end
	end
	return body.line ~= nil or wall ~= nil -- both hands are on it
end

-- Every frame ---------------------------------------------------------------------------------------------------------------

local function orient(root: BasePart, face: Vector3, up: Vector3, dt: number, rate: number)
	local look = (face - up * face:Dot(up))
	look = if look.Magnitude > 1e-3 then look.Unit else root.CFrame.LookVector
	local goal = CFrame.lookAlong(Vector3.zero, look, up)
	attitude = attitude:Lerp(goal, 1 - math.exp(-dt * rate))
	root.CFrame = CFrame.new(root.Position) * attitude
	root.AssemblyAngularVelocity = Vector3.zero
end

local function land(character: Model, root: BasePart, hard: number, flat: number)
	if hard > 30 then
		RigAnimator.play(character, Poses.ability(if flat > 30 then "WebRoll" else "WebLand"), 0.02, if flat > 30 then 0.43 else 0.24)
		VariantVfx.play("TakeOff", root.Position - UP * FEET, UP, math.clamp(hard / 130, 0.3, 0.9))
		SoundKit.play("Land", root.Position)
	end
end

-- Takes hold, if he pushes against a wall and there is one.
local function stick(humanoid: Humanoid, root: BasePart): boolean
	if os.clock() < wallAt or onBody or moving(humanoid).Magnitude < 0.3 then
		return false
	end
	local v = if swinging then body.v else root.AssemblyLinearVelocity
	local w = WallRules.meet(wallRay(), root.Position, v, moving(humanoid))
	if w == nil then
		return false
	end
	if body.line then
		loose(false)
	end
	startSwing(humanoid, root)
	humanoid:ChangeState(Enum.HumanoidStateType.Physics) -- nothing stands him upright while he hangs there
	wall = w
	remote:FireServer("Web", "Stick", w.n)
	SoundKit.play("Land", root.Position)
	tellTouch()
	return true
end

local function climbWall(character: Model, humanoid: Humanoid, root: BasePart, dt: number)
	local w = wall :: WallRules.Wall
	MovementController.yield(0.1)
	if pay then
		offWall(humanoid, w.n * WallRules.WALL.drop)
		return
	end
	local v, over = WallRules.step(w, wallRay(), root.Position, WallRules.want(w, moving(humanoid), looking()), dt)
	body.p, body.v, fell = root.Position, v, 0
	root.AssemblyLinearVelocity = v + UP * Workspace.Gravity * dt
	humanoid.AutoRotate = false
	attitude = attitude:Lerp(WallRules.turn(w), 1 - math.exp(-dt * 16))
	root.CFrame = CFrame.new(root.Position) * attitude
	root.AssemblyAngularVelocity = Vector3.zero
	local bend = w.bend
	if bend and bend.age == 0 and bend.over then
		RigAnimator.play(character, Poses.ability("WebLedge"), 0.12, 0.3)
	elseif bend and bend.age == 0 and bend.leap then -- round a marquee
		RigAnimator.play(character, Poses.ability("WebLetL"), 0.12, bend.long)
		SoundKit.play("WebShot", root.Position)
	end
	if over then
		local n = w.n
		offWall(humanoid, if over == "lost" then w.v else Vector3.zero)
		if over ~= "lost" then
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.lookAt(root.Position, root.Position - n)
			stopSwing(humanoid, root)
		end
	end
end

local function view(dt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil or baseFov == nil then
		return
	end
	local speed = if swinging then body.v.Magnitude else 0
	local goal = baseFov + math.clamp((speed - FOV.from) * FOV.by, 0, FOV.most)
	camera.FieldOfView += (goal - camera.FieldOfView) * (1 - math.exp(-dt * 4))
	if swinging then
		CombatVfx.speedLines(dt, body.v, math.clamp((speed - 80) / 90, 0, 1))
	elseif math.abs(camera.FieldOfView - baseFov) < 0.05 then
		camera.FieldOfView = baseFov
		baseFov = nil
	end
end

function WebController.step(dt: number)
	local character, humanoid, root = me()
	view(dt)
	if character == nil or humanoid == nil or root == nil or not can(character) then
		if swinging or body.line then
			offWall(humanoid, Vector3.zero)
			loose(false)
			stopSwing(humanoid, root)
		end
		return
	end
	local t = os.clock()
	local busy = taken(character, humanoid)
	if busy then
		offWall(humanoid, root.AssemblyLinearVelocity)
		if body.line and character:GetAttribute("Channel") ~= nil then
			loose(false, true) -- the move took his hands
		end
		body.v = root.AssemblyLinearVelocity
		if onBack == false then
			if swinging then
				attitude = root.CFrame.Rotation
			end
			return
		end
	end
	-- a web the server did not hold
	if (body.line or onBack) and t - shotAt > 0.9 and character:GetAttribute("Web") == nil then
		loose(false, true)
	end
	if onBack then
		local whose = rootOf(onBody)
		if whose == nil then
			loose(false)
			return
		end
		local ahead = whose.CFrame.LookVector * FLAT
		ahead = if ahead.Magnitude > 0.1 then ahead.Unit else root.CFrame.LookVector
		local at = whose.Position - ahead * 0.95 + UP * 1.5
		MovementController.yield(0.1)
		attitude = attitude:Lerp(CFrame.lookAlong(Vector3.zero, ahead), 1 - math.exp(-dt * 14))
		root.CFrame = CFrame.new(root.Position:Lerp(at, 1 - math.exp(-dt * 30))) * attitude
		root.AssemblyLinearVelocity = whose.AssemblyLinearVelocity + UP * Workspace.Gravity * dt
		root.AssemblyAngularVelocity = Vector3.zero
		body.p, body.v = root.Position, whose.AssemblyLinearVelocity
		return
	end
	local params = solid()
	if wall then
		climbWall(character, humanoid, root, dt)
		return
	end
	local p = root.Position
	local under = Workspace:Raycast(p, Vector3.new(0, -500, 0), params)
	local floor = if under then under.Position.Y else p.Y - 500
	if (swinging or humanoid.FloorMaterial == Enum.Material.Air) and p.Y - floor > STAND + 0.4 and stick(humanoid, root) then
		return
	end
	if not swinging then
		body.rest = math.max(0, body.rest - dt)
		if held and humanoid.FloorMaterial == Enum.Material.Air and t - heldAt > 0.2 and root.AssemblyLinearVelocity.Y < 22 and p.Y - floor > STAND + 1 then
			throwWeb(character, humanoid, root)
		end
		if not swinging then
			return
		end
	end
	if body.line == nil and p.Y - floor <= STAND and body.v.Y <= 2 then -- he stands
		stopSwing(humanoid, root)
		land(character, root, fell, (body.v * FLAT).Magnitude)
		fell = 0
		return
	end
	if held and body.line == nil and body.rest <= 0 and t - heldAt > 0.2 and body.v.Y < 22 then
		throwWeb(character, humanoid, root)
	end
	body.p = p
	-- what is in the way takes its share of the speed, and no more
	local speed = body.v.Magnitude
	if speed > 1 then
		local hit = Workspace:Raycast(p, body.v.Unit * math.max(2.6, speed * dt * 1.6 + 1.8), params)
		if hit then
			body.v -= hit.Normal * math.min(body.v:Dot(hit.Normal), 0) - hit.Normal * 3
		end
	end
	local l = body.line
	if l and onBody then
		local whose = rootOf(onBody)
		if whose == nil then
			loose(false)
			l = nil
		else
			l.at, l.drift = whose.Position, whose.AssemblyLinearVelocity
			if (whose.Position - p).Magnitude < TIE.close and t - climbAt > 0.35 then
				climbAt = t
				remote:FireServer("Web", "Climb")
			end
		end
	end
	local move = if t < wallAt then Vector3.zero else moving(humanoid) -- just off a wall: the stick that held him to it does not pull him back
	local was = body.v * FLAT
	WebRules.advance(body, { move = move, reel = reel, pay = pay }, floor, dt)
	body.p = p
	fell = -body.v.Y
	root.AssemblyLinearVelocity = body.v + UP * Workspace.Gravity * dt
	local flat = body.v * FLAT
	local face = if flat.Magnitude > 9 then flat.Unit elseif move.Magnitude > 0.2 then move.Unit else attitude.LookVector * FLAT
	local side = if flat.Magnitude > 20 then (flat - was) / math.max(dt, 1 / 240) else Vector3.zero -- he leans into the curve
	side = if l or side.Magnitude < 1e-3 then Vector3.zero else (side - flat * (side:Dot(flat) / flat:Dot(flat)))
	bank = bank:Lerp(side / math.max(side.Magnitude, 1) * math.min(side.Magnitude / 300, 1) * BANK, 1 - math.exp(-dt * 7))
	local up = if l then UP:Lerp((l.at - p).Unit, 0.62).Unit else (UP + bank).Unit
	MovementController.yield(0.1)
	humanoid.AutoRotate = false
	orient(root, face, up, dt, 11)
end

-- What everybody's webs look like -----------------------------------------------------------------------------------------

type Shown = { who: Model, hand: number, at: Vector3?, on: Model?, from: number, untilT: number, goneAt: number?, line: WebVfx.Line, main: boolean }
local lines: { Shown } = {}
local main: { [Model]: { shown: Shown?, back: boolean } } = {} -- the one he hangs from
local wraps: { { on: Model, where: string, from: number, untilT: number, over: number, wrap: WebVfx.Wrap } } = {}
local senses: { { on: Model, by: Model?, from: number, sense: WebVfx.Sense } } = {}

local MOST = 14 -- lines on screen at once
local function newLine(who: Model, hand: number, at: Vector3?, on: Model?, seconds: number, isMain: boolean): Shown
	local s: Shown = { who = who, hand = hand, at = at, on = on, from = os.clock(), untilT = os.clock() + seconds, goneAt = nil, line = WebVfx.newLine(#lines + 1), main = isMain }
	table.insert(lines, s)
	if #lines > MOST then
		local old = table.remove(lines, 1) :: Shown
		old.line.destroy()
	end
	return s
end

local function dropMain(who: Model)
	local m = main[who]
	if m then
		main[who] = nil
		if m.shown then
			m.shown.goneAt = os.clock()
		end
	end
end

local function handOf(model: Model, hand: number): Vector3?
	local arm = model:FindFirstChild(if hand == -1 then "Left Arm" else "Right Arm")
	return if arm and arm:IsA("BasePart") then arm.CFrame * Vector3.new(0, -arm.Size.Y / 2, 0) else nil
end

local function modelIn(p: any, key: string): Model?
	local m = p[key]
	return if typeof(m) == "Instance" and m:IsA("Model") and m.Parent ~= nil then m else nil
end

function WebController.onFx(kind: string, p: any)
	if type(p) ~= "table" then
		return
	end
	local who = modelIn(p, "who")
	if who == nil then
		return
	end
	local own = who == mine()
	if kind == "Web" then
		local hand = if p.hand == -1 then -1 else 1
		local on, at = modelIn(p, "on"), if typeof(p.at) == "Vector3" then p.at else nil
		dropMain(who)
		if p.back and on then
			main[who] = { shown = nil, back = true }
			if own then
				body.line = nil
				onBody, onBack, blowAt = on, true, 0
				tellTouch()
			end
			return
		end
		main[who] = { shown = newLine(who, hand, at, on, 60, true), back = false }
		if at and typeof(p.normal) == "Vector3" and p.normal.Magnitude > 0.5 then
			WebVfx.splat(at, p.normal.Unit, 2.2, 6)
		end
		if not own then
			drawShot(who, hand)
		end
	elseif kind == "WebOff" then
		dropMain(who)
		if own and (body.line or onBack) and p.why ~= nil and p.why ~= "kick" then
			if p.why == "broke" then
				HudController.notice("A linha arrebentou")
			elseif p.why == "thrown" then
				HudController.notice("Ele se soltou de você")
			end
			loose(false, true)
		elseif own then
			loose(false, true)
		elseif p.why == "off" then
			local r = rootOf(who)
			if r and r.AssemblyLinearVelocity.Y > 0 then
				RigAnimator.play(who, Poses.ability("WebLetR"), 0.05, 0.42)
			end
		end
	elseif kind == "WebFx" then
		if p.kind == "line" then
			local on = modelIn(p, "to")
			local at = if typeof(p.to) == "Vector3" then p.to else nil
			if on or at then
				newLine(who, if p.hand == -1 then -1 else 1, at, on, math.clamp(tonumber(p.seconds) or 0.5, 0.1, 4), false)
				local r = rootOf(who)
				if r then
					SoundKit.play("WebShot", r.Position)
				end
			end
		elseif p.kind == "wrap" then
			local seconds = math.clamp(tonumber(p.seconds) or 1, 0.1, 6)
			local where = if p.legs then "legs" elseif p.arms then "arms" else "chest"
			if #wraps < 8 then
				local bands = math.clamp(tonumber(p.bands) or 5, 1, 16)
				local function add(place: string, n: number)
					table.insert(wraps, { on = who, where = place, from = os.clock(), untilT = os.clock() + seconds, over = math.max(tonumber(p.over) or 0.3, 0.05), wrap = WebVfx.newWrap(n, place, #wraps + 3) })
				end
				add(where, bands)
			end
			local r = rootOf(who)
			if r then
				SoundKit.play("WebWrap", r.Position)
			end
		elseif p.kind == "sense" then
			table.insert(senses, { on = who, by = modelIn(p, "from"), from = os.clock(), sense = WebVfx.newSense(p.perfect == true) })
			if own then
				SoundKit.play(if p.perfect then "SensePerfect" else "Sense")
			end
		end
	end
end

-- Which clip somebody on a line is in (RigAnimator), and where the arm points.
local function pose(who: Model, m: { shown: Shown?, back: boolean }, t: number)
	if m.back then
		RigAnimator.setHang(who, { id = "web_agarrado" })
		return
	end
	local s = m.shown :: Shown
	local root = rootOf(who)
	local whose = rootOf(s.on)
	local at = if whose then whose.Position else s.at
	if root == nil or at == nil then
		RigAnimator.setHang(who, nil)
		return
	end
	local id, frame = if s.hand == 1 then "web_balanco" else "web_balanco_e", WebRules.frame(root.Position, at, root.CFrame.LookVector)
	if who == mine() and reel and (at - root.Position).Magnitude > 14 then
		id, frame = "web_recolhe", nil :: any
	end
	RigAnimator.setHang(who, { id = id, frame = frame, at = at, hand = s.hand, weight = (t - s.from) / 0.12 })
end

local hung: { [Model]: boolean } = {}
local walked: { [Model]: number } = setmetatable({} :: any, { __mode = "k" }) -- studs somebody else has climbed
local posedAt = 0
function WebController.pose(clock: number?)
	local t = clock or os.clock()
	for who, m in main do
		if who.Parent == nil then
			main[who] = nil
			if m.shown then
				m.shown.goneAt = t
			end
		else
			pose(who, m, t)
			hung[who] = true
		end
	end
	for who in hung do
		if main[who] == nil then
			hung[who] = nil
			RigAnimator.setHang(who, nil)
		end
	end
	local character = mine()
	for who in RigAnimator.tracked() do -- on a wall: what the server says of the others, what is true of himself
		local on = if who == character then wall ~= nil else typeof(who:GetAttribute("Wall")) == "Vector3"
		if on then
			local root = rootOf(who)
			local speed = if root then root.AssemblyLinearVelocity.Magnitude else 0
			local id, frame
			if who == character and wall then
				id, frame = WallRules.clip(wall.v.Magnitude, wall.walked)
			else
				walked[who] = (walked[who] or 0) + speed * math.clamp(t - posedAt, 0, 0.1)
				id, frame = WallRules.clip(speed, walked[who])
			end
			RigAnimator.setHang(who, { id = id, frame = frame })
			hung[who] = true
		elseif walked[who] then
			walked[who] = nil
		end
	end
	posedAt = t
	if character and swinging and wall == nil and main[character] == nil then -- between two webs, at the top of the arc too
		RigAnimator.setHang(character, { id = if body.v.Y < -62 then "web_mergulho" else "web_queda" })
		hung[character] = true
	end
end

-- After everybody has been posed: the threads follow the hands.
function WebController.draw(clock: number?)
	local t = clock or os.clock()
	for i = #lines, 1, -1 do
		local s = lines[i]
		if s.goneAt == nil and t > s.untilT then
			s.goneAt = t
		end
		local gone = if s.goneAt then (t - s.goneAt) * 3.2 else 0
		local from = handOf(s.who, s.hand)
		local torso = s.on and s.on:FindFirstChild("Torso") :: BasePart?
		local to = if torso and torso.Parent then torso.Position else s.at
		if from == nil or to == nil or gone >= 1 or s.who.Parent == nil or (s.on and s.on.Parent == nil) then
			s.line.destroy()
			table.remove(lines, i)
			continue
		end
		local slack = 0
		local l = body.line
		if s.main and s.who == mine() and l then
			slack = math.clamp((l.long - (body.p - l.at).Magnitude) / 14, 0, 0.5)
		end
		s.line.set(from, to, t - s.from, slack, gone)
	end
	for i = #wraps, 1, -1 do
		local w = wraps[i]
		local torso = w.on:FindFirstChild("Torso") :: BasePart?
		if t > w.untilT or w.on.Parent == nil or torso == nil then
			w.wrap.destroy()
			table.remove(wraps, i)
			continue
		end
		w.wrap.set(torso.CFrame, (t - w.from) / w.over)
	end
	local camera = Workspace.CurrentCamera
	for i = #senses, 1, -1 do
		local s = senses[i]
		local head = s.on:FindFirstChild("Head") :: BasePart?
		local by = rootOf(s.by)
		if head == nil or camera == nil or not s.sense.set(head.Position, camera.CFrame.Position, if by then by.Position else nil, t - s.from) then
			s.sense.destroy()
			table.remove(senses, i)
		end
	end
end

function WebController.start()
	remote = Net.get("Combat")
	Net.get("CombatFx").OnClientEvent:Connect(WebController.onFx)
	player.CharacterAdded:Connect(function()
		body = WebRules.body(Vector3.zero)
		swinging, held, reel, pay, onBody, onBack = false, false, false, false, nil, false
		readyAt, kickAt, fell = 0, 0, 0
		wall, wallAt = nil, 0
		tellTouch()
	end)
	RunService.Heartbeat:Connect(WebController.step)
	RunService:BindToRenderStep("WebPose", Enum.RenderPriority.Camera.Value, function()
		WebController.pose()
	end)
	RunService:BindToRenderStep("WebDraw", Enum.RenderPriority.Camera.Value + 3, function()
		WebController.draw()
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.C then
			pay = true
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.C then
			pay = false
		elseif input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
			WebController.release()
		end
	end)
end

return WebController

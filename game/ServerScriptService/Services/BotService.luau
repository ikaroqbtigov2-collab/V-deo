--!strict
-- Bots for the admin's test matches. MatchService decides who plays and when they spawn; this service
-- gives each bot a seat (a Folder that takes the same match attributes as a Player), a body, and a brain.
--   * The body is a normal R6 rig in Workspace, simulated by the server; CharacterService dresses it and
--     CombatService registers it, so it obeys the same rules as a player (cooldowns, stun, guard, heat).
--   * What a player's own client does for its body (lunge, dash, being held or thrown, flying) is done
--     here, in step().
--   * Fighting is Bots/BotBrain (hunting, flying, buildings, cars); its decisions are the pure BotRules; actions go
--     through CombatService.act. Flight has the speeds, the build-up and the Impulso of a player's (FlightController).
--   * A bot takes the hand of a flying hero who offers a lift, in every mode. In "Still" a bot who can fly on a car
--     gives lifts itself to a player on foot beside it, and flies them once around: both sides can be tried alone.
-- Modes, for all bots at once: "Still" | "Walk" | "Fight".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = script.Parent.Parent:WaitForChild("Rules")
local CharacterBuilder = require(Shared:WaitForChild("Character"):WaitForChild("CharacterBuilder"))
local CombatConfig = require(Shared:WaitForChild("Combat"):WaitForChild("CombatConfig"))
local ColoradoRules = require(ReplicatedStorage.Shared.Combat.ColoradoRules)
local CombatRules = require(Shared:WaitForChild("Combat"):WaitForChild("CombatRules"))
local Teams = require(Shared:WaitForChild("Combat"):WaitForChild("Teams"))
local LegRules = require(Shared:WaitForChild("Combat"):WaitForChild("LegRules"))
local LiftRules = require(Shared:WaitForChild("Combat"):WaitForChild("LiftRules"))
local Passives = require(Shared:WaitForChild("Combat"):WaitForChild("Passives"))
local LiftConfig = require(Shared:WaitForChild("Config"):WaitForChild("LiftConfig"))
local BotRules = require(Rules:WaitForChild("BotRules"))
local BotBrain = require(script.Parent:WaitForChild("Bots"):WaitForChild("BotBrain"))
local CharacterService = require(script.Parent:WaitForChild("CharacterService"))
local CombatService = require(script.Parent:WaitForChild("CombatService"))

local FLY = CombatConfig.Fly
local THINK = 0.12 -- seconds between two decisions
local CORPSE_SECONDS = 2.5
local FALL_Y = -40

type Bot = BotBrain.Bot

local BotService = {}

local rng = Random.new()
local bots: { [Instance]: Bot } = {}
local order: { Folder } = {}
local mode = "Fight"
local made = 0
local onDied: ((seat: Folder) -> ())? = nil

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function unit(v: Vector3): Vector3
	return if v.Magnitude > 1e-3 then v.Unit else Vector3.zero
end

-- Seats and bodies -------------------------------------------------------------------------------

local function turnTo(root: BasePart, point: Vector3)
	local p = root.Position
	local look = Vector3.new(point.X, p.Y, point.Z)
	if (look - p).Magnitude > 0.3 then
		root.CFrame = CFrame.lookAt(p, look)
	end
end

function BotService.create(): Folder
	local holder = ServerStorage:FindFirstChild("MatchBots")
	if holder == nil then
		local f = Instance.new("Folder")
		f.Name = "MatchBots"
		f.Parent = ServerStorage
		holder = f
	end
	made += 1
	local seat = Instance.new("Folder")
	seat.Name = `Bot {made}`
	seat.Parent = holder
	bots[seat] = {
		seat = seat,
		body = nil,
		died = nil,
		held = nil,
		downUntil = 0,
		drive = nil,
		move = Vector3.zero,
		face = nil,
		goal = nil,
		thinkAt = 0,
		punchAt = 0,
		castAt = 0,
		guardUntil = 0,
		release = nil,
		stuckAt = 0,
		stuckPos = Vector3.zero,
		blocked = 0,
		liftAt = 0,
		taxi = nil,
		speed = nil,
		vel = Vector3.zero,
		forwardAt = 0,
		boostAt = -math.huge,
		impulseAt = -math.huge,
		attitude = CFrame.identity,
		yaw = nil,
		roll = 0,
		spin = nil,
		mind = nil,
		leg = nil,
	}
	table.insert(order, seat)
	return seat
end

function BotService.isBot(seat: any): boolean
	return bots[seat] ~= nil or (typeof(seat) == "Instance" and seat:IsA("Folder"))
end

function BotService.body(seat: Instance): Model?
	local bot = bots[seat]
	return if bot then bot.body else nil
end

-- What it is up to (tests and simulations).
function BotService.record(seat: Instance): Bot?
	return bots[seat]
end

-- Oldest first.
function BotService.seats(): { Folder }
	return table.clone(order)
end

local function dropBody(bot: Bot)
	if bot.died then
		bot.died:Disconnect()
		bot.died = nil
	end
	if bot.body then
		bot.body:Destroy() -- CombatService lets go of it by itself
		bot.body = nil
	end
end

-- A body ran out of health: it lies there for a moment; MatchService decides about coming back.
function BotService.bodyDied(seat: Instance, body: Model)
	task.delay(CORPSE_SECONDS, function()
		if body.Parent then
			body:Destroy()
		end
		local bot = bots[seat]
		if bot and bot.body == body then
			bot.body = nil
		end
	end)
	if onDied then
		onDied(seat :: Folder)
	end
end

-- A fresh plain body at `cframe`; MatchService then dresses it (CharacterService.prepare) and calls ready.
function BotService.load(seat: Instance, cframe: CFrame): Model?
	local bot = bots[seat]
	if bot == nil then
		return nil
	end
	dropBody(bot)
	local body = CharacterBuilder.rig(seat.Name)
	body:PivotTo(cframe)
	local humanoid = body:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.BreakJointsOnDeath = false
	body.Parent = Workspace
	pcall(function()
		(body.PrimaryPart :: BasePart):SetNetworkOwner(nil) -- the server moves it, not the nearest player
	end)
	bot.body = body
	bot.held, bot.drive, bot.release, bot.goal, bot.face = nil, nil, nil, nil, nil
	bot.rush, bot.leg = nil, nil
	bot.move = Vector3.zero
	bot.downUntil, bot.guardUntil, bot.blocked = 0, 0, 0
	bot.vel, bot.impulseAt, bot.boostAt = Vector3.zero, -math.huge, -math.huge
	bot.attitude, bot.yaw, bot.roll = cframe.Rotation, nil, 0
	BotBrain.calm(bot)
	bot.stuckPos = cframe.Position
	bot.died = humanoid.Died:Once(function()
		BotService.bodyDied(seat, body)
	end)
	return body
end

local function flyingNow(c: CombatService.Combatant): boolean
	return c.character:GetAttribute("Flying") == true
end

local function fly(c: CombatService.Combatant, on: boolean)
	if (c.character:GetAttribute("Flying") == true) ~= on then
		CombatService.act(c.character, "Fly", on)
	end
end

-- The body is dressed and registered: hook up what hits do to it.
function BotService.ready(seat: Instance)
	local bot = bots[seat]
	local body = bot and bot.body
	local c = if body then CombatService.get(body) else nil
	if bot == nil or body == nil or c == nil then
		return
	end
	c.humanoid.DisplayName = `{seat.Name}, {seat:GetAttribute("CharacterName") or ""}`
	local t = os.clock()
	bot.thinkAt = t + rng:NextNumber(0.3, 0.7)
	bot.castAt = t + rng:NextNumber(2, 4)
	-- the jump at somebody of El Colorado's moves (a player's client does it in RushController)
	c.onRush = function(r: any?)
		local target = if r and typeof(r.target) == "Instance" then r.target:FindFirstChild("HumanoidRootPart") else nil
		bot.rush = if r and target then { target = target, move = r, reach = r.reach, startT = os.clock(), untilT = os.clock() + r.seconds } else nil
	end
	-- a stretch of a variant's move (a player's client flies it in VariantController)
	c.onLeg = function(leg: any?)
		local old = bot.leg
		if leg == nil then
			bot.leg = nil
			if old then
				bot.vel *= old.leg.keep or 0.2
				if not flyingNow(c) then
					c.root.AssemblyLinearVelocity *= old.leg.keep or 0.2
				elseif old.leg.land then
					fly(c, false)
				end
			end
			return
		end
		bot.leg = { leg = leg, untilT = os.clock() + leg.seconds }
		if leg.through then -- let go by the server (AirBrawl): nothing else moves it
			bot.held, bot.drive, bot.spin, bot.downUntil, bot.vel = nil, nil, nil, 0, Vector3.zero
		end
		if leg.fly then
			fly(c, true)
		end
	end
	c.onKnock = function(p: any)
		local at = os.clock()
		bot.drive, bot.rush, bot.leg = nil, nil, nil
		if p.hold then
			bot.held = { point = p.hold, face = p.face, untilT = at + math.clamp(p.seconds, 0.1, 2) }
			return
		end
		bot.held = nil
		c.root.AssemblyLinearVelocity = p.vel
		bot.vel = p.vel
		local flying = body:GetAttribute("Flying") == true
		if p.down then
			c.root.AssemblyLinearVelocity = Vector3.zero
		elseif p.stands then
			bot.drive = { vel = p.vel, untilT = at + 0.26, forced = true }
			turnTo(c.root, p.face)
		elseif p.ragdoll then
			bot.downUntil = at + CombatConfig.Knock.ragdollSeconds
			c.humanoid.PlatformStand = true
		elseif p.vel.Magnitude > 20 then
			bot.downUntil = at + (if flying then CombatConfig.Knock.tumbleSeconds else 0.3)
			if flying then
				bot.spin = { untilT = bot.downUntil, sign = 1 }
			end
		end
	end
end

function BotService.destroy(seat: Instance)
	local bot = bots[seat]
	if bot == nil then
		return
	end
	bots[seat] = nil
	local i = table.find(order, seat :: Folder)
	if i then
		table.remove(order, i)
	end
	dropBody(bot)
	seat:Destroy()
end

function BotService.clear()
	for _, seat in BotService.seats() do
		BotService.destroy(seat)
	end
	made = 0
end

function BotService.setMode(name: string)
	if BotRules.Modes[name] then
		mode = name
		for _, bot in bots do
			BotBrain.calm(bot)
		end
	end
end

function BotService.mode(): string
	return mode
end

-- All bots in a ring around `pos`.
function BotService.gather(pos: Vector3): number
	local n = 0
	for i, seat in order do
		local body = BotService.body(seat)
		local c = if body then CombatService.get(body) else nil
		if body and c then
			local a = (i / #order) * math.pi * 2
			local offset = Vector3.new(math.cos(a), 0, math.sin(a)) * 9
			-- never inside a wall: stop short of whatever is in between
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { body }
			local hit = Workspace:Raycast(pos, offset, params)
			local at = if hit then pos + offset.Unit * math.max(hit.Distance - 2.5, 0) else pos + offset
			body:PivotTo(CFrame.new(at + Vector3.new(0, 1, 0)))
			c.root.AssemblyLinearVelocity = Vector3.zero
			n += 1
		end
	end
	return n
end

-- Brain -----------------------------------------------------------------------------------------------

-- Has it stopped getting anywhere although it wants to move?
local function watchProgress(bot: Bot, c: CombatService.Combatant, t: number)
	if t < bot.stuckAt then
		return
	end
	local moved = flat(c.root.Position - bot.stuckPos).Magnitude
	local wants = flat(bot.move).Magnitude > 0.3
	bot.blocked = if wants and moved < 3 then bot.blocked + 1 else 0
	bot.stuckPos = c.root.Position
	bot.stuckAt = t + 0.8
	if bot.blocked == 1 and c.character:GetAttribute("Flying") ~= true then
		c.humanoid.Jump = true
	elseif bot.blocked >= 2 then
		bot.goal = nil -- another way
	end
end

local function wallAhead(c: CombatService.Combatant, dir: Vector3, reach: number, target: Model?): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if target then { c.character, target } else { c.character }
	return Workspace:Raycast(c.root.Position, unit(dir) * reach, params) ~= nil
end

local function wander(bot: Bot, c: CombatService.Combatant)
	fly(c, false)
	local goal = bot.goal
	if goal == nil or flat(goal - c.root.Position).Magnitude < 8 then
		goal = BotRules.nextCrossing(c.root.Position, rng, bot.blocked >= 2)
		bot.goal = goal
	end
	bot.move = unit(flat(goal :: Vector3 - c.root.Position))
	bot.face = nil
end

-- Someone holds a hand out: a moment to notice it, then up.
local function takeLift(bot: Bot, c: CombatService.Combatant, t: number): boolean
	local offered = false
	for _, p in CombatService.everyone() do
		if
			Teams.friends(p, c) -- also a neutral one: they came to help
			and p.character:GetAttribute("LiftMode") == "offer"
			and LiftRules.inReach(p.root.Position, c.root.Position, LiftConfig.OfferRange)
		then
			offered = true
		end
	end
	if not offered or c.character:GetAttribute("CanFly") == true then
		bot.liftAt = 0
		return false
	elseif bot.liftAt == 0 then
		bot.liftAt = t + 0.7
	elseif t >= bot.liftAt then
		bot.liftAt = t + 0.7
		CombatService.act(c.character, "Drive")
	end
	bot.move, bot.face = Vector3.zero, nil
	return true
end

-- "Still": who can stand on a flying car gives a lift to the player beside it.
local function giveLift(bot: Bot, c: CombatService.Combatant, t: number)
	local ride: string?, spec = nil, nil
	for slot, s in c.specs do
		if s.kind == "metalRide" then
			ride, spec = slot, s
		end
	end
	if ride == nil or spec == nil then
		return
	end
	local taxi = bot.taxi
	if c.mate then
		if taxi == nil then
			bot.taxi = { center = c.root.Position, startT = t + 2.4 }
		elseif t > taxi.startT then
			-- up, a wide circle, and back down
			local e = t - taxi.startT
			local angle = e * 0.55
			local goal = taxi.center + Vector3.new(math.sin(angle) * 40, math.clamp(e * 9, 0, 34), (1 - math.cos(angle)) * 40)
			local to = goal - c.root.Position
			bot.move = unit(to) * math.min(to.Magnitude / 12, 1)
			if c.root.Position.Y < BotRules.CEILING and wallAhead(c, flat(to), 30) then
				bot.move = Vector3.yAxis -- over the building
			end
		end
		return
	end
	bot.taxi = nil
	bot.move = Vector3.zero
	local near = false
	for _, p in CombatService.everyone() do
		if p.player and p.team == c.team and p.lifted == nil and p.character:GetAttribute("CanFly") ~= true and (p.root.Position - c.root.Position).Magnitude < 15 then
			near = true
		end
	end
	if c.channel == nil and near and t >= bot.castAt then
		bot.castAt = t + 1
		CombatService.act(c.character, "Ability", ride, c.root.CFrame.LookVector)
	elseif c.channel and c.channel.kind == "Ride" and near and c.character:GetAttribute("LiftMode") ~= "offer" and t >= bot.castAt then
		bot.castAt = t + 1.5
		CombatService.act(c.character, "Grab")
	end
end

local function think(bot: Bot, c: CombatService.Combatant, t: number)
	bot.speed = nil
	if c.lifted == nil and takeLift(bot, c, t) then
		return
	end
	if mode == "Fight" then
		BotBrain.fight(bot, c, t, bots, wander)
		return
	end
	if bot.release then
		CombatService.act(c.character, "Release", bot.release.slot, c.aim)
		bot.release = nil
	end
	if bot.guardUntil > 0 then
		bot.guardUntil = 0
		CombatService.act(c.character, "Block", false)
	end
	if c.carrying then
		CombatService.act(c.character, "Grab") -- puts the car down
	end
	if mode == "Walk" then
		wander(bot, c)
	else
		bot.face = nil
		if c.channel == nil then
			fly(c, false)
			bot.move = Vector3.zero
		end
		if c.lifted == nil then
			giveLift(bot, c, t)
		end
	end
end

-- Body: what the player's own client does for a player -------------------------------------------------

local RIDE_CLEAR = 9 -- as in FlightController
-- Studs from the root to the city below, nil: further than `reach`.
local function rideDistance(c: CombatService.Combatant, reach: number): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	for _, v in CombatService.everyone() do
		table.insert(ignore, v.character)
	end
	params.FilterDescendantsInstances = ignore
	local ground = Workspace:Raycast(c.root.Position, Vector3.new(0, -reach, 0), params)
	return if ground then ground.Distance else nil
end

local function rideHeight(c: CombatService.Combatant): number
	local clear: number = c.character:GetAttribute("RideClear") or RIDE_CLEAR
	local distance = rideDistance(c, clear)
	return if distance then (clear - distance) * 6 else 0
end

-- The body in the air: lying along the flight and leaning into the curves, or upright and facing somebody (or standing on
-- a car). The same attitude a player's own client gives its body (FlightController.orient).
local function orient(bot: Bot, c: CombatService.Combatant, riding: boolean, dt: number, t: number)
	local root, v = c.root, bot.vel
	local speed = v.Magnitude
	local face = if bot.face then flat(bot.face - root.Position) else Vector3.zero
	local looks = root.CFrame.LookVector
	local ahead = if face.Magnitude > 0.3 then face.Unit elseif flat(v).Magnitude > 4 then flat(v).Unit else unit(flat(looks))
	local along = speed > 30 and (bot.face == nil or (bot.face - root.Position).Unit:Dot(v.Unit) > 0.55)
	local lying = along and not riding and not c.carrying and t >= bot.downUntil
	local dir = if (lying or riding) and flat(v).Magnitude > speed * 0.08 and speed > 8 then flat(v) else ahead
	local yaw = if dir.Magnitude > 1e-3 then math.atan2(-dir.X, -dir.Z) else (bot.yaw or 0)
	local turn = if bot.yaw and dt > 0 then ((yaw - bot.yaw + math.pi) % (2 * math.pi) - math.pi) / dt else 0
	bot.yaw = yaw
	local goal: CFrame
	if lying or riding then
		bot.roll += (CombatRules.bank(turn) * (if riding then 0.6 else 1) - bot.roll) * (1 - math.exp(-dt * 6))
		local pitch = if riding
			then math.atan2(v.Y, flat(v).Magnitude + 40) * 0.5
			else math.clamp(math.asin(math.clamp(v.Y / speed, -1, 1)), -math.rad(FLY.maxPitch), math.rad(FLY.maxPitch))
		goal = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, bot.roll)
	else
		bot.roll -= bot.roll * (1 - math.exp(-dt * 6))
		local facing = CFrame.Angles(0, yaw, 0)
		local drift = facing:VectorToObjectSpace(v)
		local lean = math.rad(FLY.hoverLean)
		goal = facing * CFrame.Angles(math.clamp(drift.Z / FLY.hoverSpeed, -1, 1) * lean, 0, -math.clamp(drift.X / FLY.hoverSpeed, -1, 1) * lean)
	end
	bot.attitude = bot.attitude:Lerp(goal, 1 - math.exp(-dt * FLY.turnSmooth))
	local extra = 0
	local spin = bot.spin
	if spin then
		if t < spin.untilT then
			extra = spin.sign * (1 - (spin.untilT - t) / FLY.rollSeconds) * math.pi * 2
		else
			bot.spin = nil
		end
	end
	root.CFrame = CFrame.new(root.Position) * bot.attitude * CFrame.Angles(0, 0, extra)
	root.AssemblyAngularVelocity = Vector3.zero
end

-- One frame of a leg. False: whoever it goes for is gone.
local function stepLeg(bot: Bot, c: CombatService.Combatant, leg: LegRules.Leg, flying: boolean, dt: number): boolean
	local root = c.root
	local target = if leg.target then leg.target:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if leg.target and (target == nil or leg.target.Parent == nil) then
		return false
	end
	local v = LegRules.velocity(root.Position, leg, if target then target.Position else nil, c.aim, if leg.steer then rideDistance(c, 60) or 60 else nil)
	bot.vel = v
	root.AssemblyLinearVelocity = v + Vector3.new(0, Workspace.Gravity * dt, 0)
	local eyes = if leg.look then leg.look:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local way = flat(if eyes then eyes.Position - root.Position elseif target then target.Position - root.Position else v)
	local yaw = if way.Magnitude > 0.3 then math.atan2(-way.X, -way.Z) else select(2, root.CFrame:ToOrientation())
	root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(if flying then LegRules.pitch(v, leg) else 0, 0, 0)
	if flying then
		bot.yaw, bot.attitude = yaw, root.CFrame.Rotation
	end
	return true
end

local function moveBody(bot: Bot, c: CombatService.Combatant, dt: number, t: number)
	local root, humanoid = c.root, c.humanoid
	c.flightVel = nil
	if c.lifted then
		return -- the pilot's car carries it (LiftService)
	elseif c.frozen or c.character:GetAttribute("Grabbed") then
		humanoid:Move(Vector3.zero) -- anchored, or welded to who holds it: nothing may write its place, or it would drift
		bot.held, bot.drive, bot.rush, bot.leg, bot.vel, bot.downUntil = nil, nil, nil, nil, Vector3.zero, 0
		return
	end
	local flying = c.character:GetAttribute("Flying") == true
	if flying and bot.yaw == nil then -- off the ground
		bot.attitude = root.CFrame.Rotation
		bot.yaw = select(2, root.CFrame:ToOrientation())
		bot.vel = root.AssemblyLinearVelocity + Vector3.new(0, FLY.startLift, 0)
		bot.forwardAt = t
		humanoid.AutoRotate = false
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	elseif not flying and bot.yaw then -- back on its feet: upright
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, bot.yaw, 0)
		bot.yaw, bot.spin = nil, nil
	end
	local held = bot.held
	if held then
		if t < held.untilT then
			humanoid:Move(Vector3.zero)
			local to = held.point - root.Position
			root.AssemblyLinearVelocity = unit(to) * math.min(to.Magnitude * 14, 90)
			bot.vel = Vector3.zero
			bot.attitude = root.CFrame.Rotation
			turnTo(root, held.face)
			return
		end
		bot.held = nil
	end
	if t < bot.downUntil then
		if flying then -- thrown in the air: tumbles, then flies on
			bot.vel *= math.exp(-dt * FLY.tumbleDrag)
			root.AssemblyLinearVelocity = bot.vel + Vector3.new(0, Workspace.Gravity * dt, 0)
			orient(bot, c, false, dt, t)
		end
		return
	elseif humanoid.PlatformStand then
		humanoid.PlatformStand = false
		root.CFrame = CFrame.new(root.Position + Vector3.new(0, 1, 0)) * CFrame.Angles(0, select(2, root.CFrame:ToOrientation()), 0)
	end
	local stunned = CombatRules.stunned(c.state, Workspace:GetServerTimeNow())
	local rush = bot.rush
	if rush then
		if t < rush.untilT and not stunned and rush.target.Parent and (rush.target.Position - root.Position).Magnitude <= rush.reach then
			humanoid:Move(Vector3.zero)
			local v, waits = ColoradoRules.rush(root.Position, rush.target.Position, rush.move, t - rush.startT)
			root.AssemblyLinearVelocity = if waits then Vector3.new(0, root.AssemblyLinearVelocity.Y, 0) else v + Vector3.new(0, Workspace.Gravity * dt, 0)
			turnTo(root, rush.target.Position)
			return
		end
		bot.rush = nil
	end
	local l = bot.leg
	if l then
		if t < l.untilT and (not stunned or l.leg.through) and stepLeg(bot, c, l.leg, flying, dt) then
			humanoid:Move(Vector3.zero)
			return
		end
		bot.leg = nil
		if l.leg.land then
			fly(c, false)
		end
	end
	local drive = bot.drive
	if drive and (t >= drive.untilT or (stunned and not drive.forced)) then
		bot.drive, drive = nil, nil
	end
	local move = if stunned then Vector3.zero else bot.move
	if not flying and drive == nil and humanoid.FloorMaterial == Enum.Material.Air then
		local at = Workspace:GetServerTimeNow()
		if (c.character:GetAttribute("HangUntil") or 0) > at and (c.character:GetAttribute("KnockUntil") or 0) < at then
			-- up there without wings while the blows land (AirBrawl)
			root.AssemblyLinearVelocity = root.AssemblyLinearVelocity * math.exp(-dt * 12) + Vector3.new(0, Workspace.Gravity * dt, 0)
			humanoid:Move(Vector3.zero)
			if bot.face then
				turnTo(root, bot.face)
			end
			return
		end
	end
	if flying then
		local riding = c.channel ~= nil and c.channel.kind == "Ride"
		local cap = bot.speed
		if drive then
			bot.vel = drive.vel
		elseif stunned then
			bot.vel *= math.exp(-dt * 6)
			bot.forwardAt = t
		elseif cap == nil then -- the calm flight
			local want = Vector3.new(move.X * BotRules.FLY_SPEED, move.Y * BotRules.CLIMB, move.Z * BotRules.FLY_SPEED)
			bot.vel = bot.vel:Lerp(want, 1 - math.exp(-dt * FLY.hoverAccel))
			bot.forwardAt = t
		elseif move.Magnitude < 0.05 then
			bot.vel = bot.vel:Lerp(Vector3.zero, 1 - math.exp(-dt * FLY.hoverAccel))
			bot.forwardAt = t
		else
			local dir = move.Unit
			if bot.vel.Magnitude > 5 and bot.vel.Unit:Dot(dir) < 0.3 then
				bot.forwardAt = t -- a turn back starts the build-up again
			end
			local haste = if (c.character:GetAttribute("HasteUntil") or 0) > Workspace:GetServerTimeNow() then Passives.PREDATOR.flight else 1
			local since = t - bot.impulseAt
			local speed = CombatRules.flightGoalSpeed(t - bot.boostAt, t - bot.forwardAt, since, dir.Y)
			if since > FLY.impulseHold + FLY.impulseDecay then
				speed = math.min(speed, cap)
			end
			bot.vel = bot.vel:Lerp(dir * speed * haste * math.min(move.Magnitude, 1), 1 - math.exp(-dt * (if since < FLY.impulseHold then 3 else FLY.accel)))
		end
		local vel = bot.vel
		if riding then
			vel += Vector3.new(0, rideHeight(c), 0) -- the car under its feet keeps off the ground
		elseif not drive then
			c.flightVel = vel -- a wall that stops it still breaks
		end
		root.AssemblyLinearVelocity = vel + Vector3.new(0, Workspace.Gravity * dt, 0)
		humanoid:Move(Vector3.zero)
		orient(bot, c, riding, dt, t)
		return
	end
	if drive then
		root.AssemblyLinearVelocity = Vector3.new(drive.vel.X, root.AssemblyLinearVelocity.Y, drive.vel.Z)
		return
	end
	-- a player runs forward: so do they (CombatService sets the walking speed)
	local walk = c.character:GetAttribute("WalkBase") or c.baseSpeed
	local forward = bot.face == nil or move.Magnitude < 0.05 or unit(flat(bot.face - root.Position)):Dot(unit(flat(move))) > CombatConfig.Speed.runCone
	humanoid.WalkSpeed = if mode == "Fight" and forward and not stunned then walk * CombatConfig.Speed.runMult else walk
	humanoid:Move(flat(move))
	if stunned then
		return
	end
	if bot.face then
		humanoid.AutoRotate = false
		turnTo(root, bot.face)
	else
		humanoid.AutoRotate = true
	end
end

-- One server frame for every bot.
function BotService.step(dt: number)
	local t = os.clock()
	for _, bot in bots do
		local body = bot.body
		local c = if body then CombatService.get(body) else nil
		if body == nil or c == nil or c.humanoid.Health <= 0 then
			continue
		end
		if c.root.Position.Y < FALL_Y then
			body:PivotTo(CharacterService.rescuePoint(c.team, c.root.Position))
			c.root.AssemblyLinearVelocity = Vector3.zero
		end
		if t >= bot.thinkAt then
			bot.thinkAt = t + THINK
			watchProgress(bot, c, t)
			think(bot, c, t)
		end
		moveBody(bot, c, dt, t)
	end
end

-- What the bots may know and do about the city (see BotBrain.World).
function BotService.connect(world: BotBrain.World)
	BotBrain.connect(world)
end

function BotService.setOnDied(callback: (seat: Folder) -> ())
	onDied = callback
end

function BotService.start()
	RunService.Heartbeat:Connect(BotService.step)
end

return BotService

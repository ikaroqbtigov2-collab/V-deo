--!strict
-- Bots for the admin's test matches. MatchService decides who plays and when they spawn; this service
-- gives each bot a seat (a Folder that takes the same match attributes as a Player), a body, and a brain.
--   * The body is a normal R6 rig in Workspace, simulated by the server; CharacterService dresses it and
--     CombatService registers it, so it obeys the same rules as a player (cooldowns, stun, guard, heat).
--   * What a player's own client does for its body (lunge, dash, being held or thrown, flying) is done
--     here, in step().
--   * Decisions are the pure BotRules; actions go through CombatService.act.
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
local CombatRules = require(Shared:WaitForChild("Combat"):WaitForChild("CombatRules"))
local LiftRules = require(Shared:WaitForChild("Combat"):WaitForChild("LiftRules"))
local LiftConfig = require(Shared:WaitForChild("Config"):WaitForChild("LiftConfig"))
local BotRules = require(Rules:WaitForChild("BotRules"))
local CharacterService = require(script.Parent:WaitForChild("CharacterService"))
local CombatService = require(script.Parent:WaitForChild("CombatService"))

local M1 = CombatConfig.M1
local THINK = 0.12 -- seconds between two decisions
local CORPSE_SECONDS = 2.5
local FALL_Y = -40

type Bot = {
	seat: Folder,
	body: Model?,
	died: RBXScriptConnection?,
	held: { point: Vector3, face: Vector3, untilT: number }?,
	downUntil: number, -- thrown: physics has the body
	drive: { vel: Vector3, untilT: number }?, -- lunge or dash
	move: Vector3, -- where the brain wants to go: a direction, length 0..1 (3D while flying)
	face: Vector3?, -- a point to look at
	goal: Vector3?, -- walking about
	thinkAt: number,
	punchAt: number,
	castAt: number,
	guardUntil: number,
	release: { slot: string, at: number }?,
	stuckAt: number,
	stuckPos: Vector3,
	blocked: number, -- walls in the way: how many checks in a row it has not moved
	liftAt: number, -- when it takes the hand it was offered
	taxi: { center: Vector3, startT: number }?, -- flying somebody around
}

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
	bot.move = Vector3.zero
	bot.downUntil, bot.guardUntil, bot.blocked = 0, 0, 0
	bot.stuckPos = cframe.Position
	bot.died = humanoid.Died:Once(function()
		BotService.bodyDied(seat, body)
	end)
	return body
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
	c.onKnock = function(p: any)
		local at = os.clock()
		bot.drive = nil
		if p.hold then
			bot.held = { point = p.hold, face = p.face, untilT = at + math.clamp(p.seconds, 0.1, 2) }
			return
		end
		bot.held = nil
		c.root.AssemblyLinearVelocity = p.vel
		local flying = body:GetAttribute("Flying") == true
		if p.ragdoll then
			bot.downUntil = at + CombatConfig.Knock.ragdollSeconds
			c.humanoid.PlatformStand = true
		elseif p.vel.Magnitude > 20 then
			bot.downUntil = at + (if flying then CombatConfig.Knock.tumbleSeconds else 0.3)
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

local function fly(c: CombatService.Combatant, on: boolean)
	if (c.character:GetAttribute("Flying") == true) ~= on then
		CombatService.act(c.character, "Fly", on)
	end
end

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
	if bot.blocked == 1 then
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

-- Goes to `goal`, on foot or through the air (over the roofs when a building is in the way).
local function travel(bot: Bot, c: CombatService.Combatant, goal: Vector3, target: Model?)
	local offset = goal - c.root.Position
	local canFly = c.character:GetAttribute("CanFly") == true
	local flying = c.character:GetAttribute("Flying") == true
	local across = flat(offset)
	local blocked = bot.blocked >= 2 or (flying and across.Magnitude > 4 and wallAhead(c, across, math.min(across.Magnitude, 20), target))
	local up = BotRules.wantsFlight(canFly, flying, offset, blocked)
	fly(c, up)
	if up then
		if blocked and c.root.Position.Y < BotRules.CEILING then
			bot.move = Vector3.new(0, 1, 0) + unit(across) * 0.15 -- climb the front of the building
		elseif across.Magnitude > 40 then
			bot.move = unit(across) + Vector3.new(0, if offset.Y > 6 then 0.4 else 0, 0) -- keep the height until close
		else
			bot.move = unit(offset)
		end
	else
		bot.move = unit(across)
	end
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

local function cast(bot: Bot, c: CombatService.Combatant, aim: Vector3, dist: number, t: number)
	local s = c.state
	local at = Workspace:GetServerTimeNow()
	local slots = BotRules.usable(c.specs, dist, function(slot: string)
		return if slot == "G" then s.charge >= 1 else CombatRules.cooldownReady(s, slot, at)
	end)
	if #slots == 0 then
		return
	end
	local slot = slots[rng:NextInteger(1, #slots)]
	local spec: any = c.specs[slot]
	bot.castAt = t + rng:NextNumber(2.5, 5)
	CombatService.act(c.character, "Ability", slot, aim)
	if spec.hold then
		bot.release = { slot = slot, at = t + math.max(BotRules.Use[spec.kind].hold, spec.minTime or 0) }
	elseif spec.kind == "dash" and not spec.blink then
		-- a player's client carries its own body along the dash; here the server does
		local duration = spec.duration or 0.3
		task.delay(spec.windup or 0.1, function()
			if bot.body == c.character and not CombatRules.stunned(c.state, Workspace:GetServerTimeNow()) then
				local dir = if c.character:GetAttribute("Flying") == true then aim else unit(flat(aim))
				bot.drive = { vel = dir * math.min(spec.speed or 80, 140), untilT = os.clock() + duration }
			end
		end)
	end
end

local function fight(bot: Bot, c: CombatService.Combatant, t: number)
	local target = CombatService.nearestEnemy(c)
	if target == nil then
		wander(bot, c)
		return
	end
	local offset = target.root.Position - c.root.Position
	local dist = offset.Magnitude
	local aim = unit(offset + target.root.AssemblyLinearVelocity * 0.08)
	bot.face = target.root.Position
	if c.channel then
		CombatService.act(c.character, "Aim", aim)
	end
	local release = bot.release
	if release then
		if t >= release.at or c.channel == nil then
			CombatService.act(c.character, "Release", release.slot, aim)
			bot.release = nil
		else
			bot.move = Vector3.zero
			return
		end
	end
	if bot.guardUntil > 0 then
		if t < bot.guardUntil then
			bot.move = Vector3.zero
			return
		end
		bot.guardUntil = 0
		CombatService.act(c.character, "Block", false)
	end
	if t >= bot.castAt then
		if dist < 12 or not wallAhead(c, offset, dist, target.character) then
			cast(bot, c, aim, dist, t)
		end
		if t >= bot.castAt then
			bot.castAt = t + 0.6 -- nothing to use from here: look again soon
		end
	end
	if dist > BotRules.MELEE then
		travel(bot, c, target.root.Position, target.character)
		return
	end
	bot.move = Vector3.zero
	bot.blocked = 0
	if t < bot.punchAt then
		return
	end
	if rng:NextNumber() < 0.08 then
		bot.guardUntil = t + rng:NextNumber(0.5, 1)
		CombatService.act(c.character, "Block", true)
		return
	end
	local combo = c.state.combo
	CombatService.act(c.character, "M1", { target.character }, rng:NextNumber() < 0.25, false)
	bot.drive = { vel = unit(flat(offset)) * M1.lunge, untilT = t + 0.12 }
	-- a breather after each combo, so a person can answer
	bot.punchAt = t + (if combo == M1.steps - 1 then rng:NextNumber(1, 1.7) else M1.interval + rng:NextNumber(0.04, 0.14))
end

-- Someone holds a hand out: a moment to notice it, then up.
local function takeLift(bot: Bot, c: CombatService.Combatant, t: number): boolean
	local offered = false
	for _, p in CombatService.everyone() do
		if
			p.team == c.team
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
	if c.lifted == nil and takeLift(bot, c, t) then
		return
	end
	if mode == "Fight" then
		fight(bot, c, t)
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

local function turnTo(root: BasePart, point: Vector3)
	local p = root.Position
	local look = Vector3.new(point.X, p.Y, point.Z)
	if (look - p).Magnitude > 0.3 then
		root.CFrame = CFrame.lookAt(p, look)
	end
end

local RIDE_CLEAR = 9 -- as in FlightController
local function rideHeight(c: CombatService.Combatant): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	for _, v in CombatService.everyone() do
		table.insert(ignore, v.character)
	end
	params.FilterDescendantsInstances = ignore
	local clear: number = c.character:GetAttribute("RideClear") or RIDE_CLEAR
	local ground = Workspace:Raycast(c.root.Position, Vector3.new(0, -clear, 0), params)
	return if ground then (clear - ground.Distance) * 6 else 0
end

local function moveBody(bot: Bot, c: CombatService.Combatant, dt: number, t: number)
	local root, humanoid = c.root, c.humanoid
	if c.lifted then
		return -- the pilot's car carries it (LiftService)
	end
	local held = bot.held
	if held then
		if t < held.untilT then
			humanoid:Move(Vector3.zero)
			local to = held.point - root.Position
			root.AssemblyLinearVelocity = unit(to) * math.min(to.Magnitude * 14, 90)
			turnTo(root, held.face)
			return
		end
		bot.held = nil
	end
	if t < bot.downUntil then
		return
	elseif humanoid.PlatformStand then
		humanoid.PlatformStand = false
		root.CFrame = CFrame.new(root.Position + Vector3.new(0, 1, 0)) * CFrame.Angles(0, select(2, root.CFrame:ToOrientation()), 0)
	end
	local flying = c.character:GetAttribute("Flying") == true
	local stunned = CombatRules.stunned(c.state, Workspace:GetServerTimeNow())
	local drive = bot.drive
	if drive and t < drive.untilT and not stunned then
		root.AssemblyLinearVelocity = if flying then drive.vel else Vector3.new(drive.vel.X, root.AssemblyLinearVelocity.Y, drive.vel.Z)
		return
	end
	bot.drive = nil
	local move = if stunned then Vector3.zero else bot.move
	if flying then
		local want = Vector3.new(move.X * BotRules.FLY_SPEED, move.Y * BotRules.CLIMB, move.Z * BotRules.FLY_SPEED)
		if c.channel and c.channel.kind == "Ride" then
			want += Vector3.new(0, rideHeight(c), 0) -- the car under its feet keeps off the ground
		end
		root.AssemblyLinearVelocity = root.AssemblyLinearVelocity:Lerp(want, 1 - math.exp(-dt * CombatConfig.Fly.hoverAccel))
		root.AssemblyAngularVelocity = Vector3.zero
		humanoid:Move(Vector3.zero)
	else
		-- a player runs forward: so do they (CombatService sets the walking speed)
		local walk = c.character:GetAttribute("WalkBase") or c.baseSpeed
		humanoid.WalkSpeed = if mode == "Fight" and not stunned then walk * CombatConfig.Speed.runMult else walk
		humanoid:Move(flat(move))
	end
	if stunned then
		return
	end
	if bot.face then
		humanoid.AutoRotate = false
		turnTo(root, bot.face)
	elseif flying and flat(move).Magnitude > 0.1 then
		turnTo(root, root.Position + flat(move))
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

function BotService.setOnDied(callback: (seat: Folder) -> ())
	onDied = callback
end

function BotService.start()
	RunService.Heartbeat:Connect(BotService.step)
end

return BotService

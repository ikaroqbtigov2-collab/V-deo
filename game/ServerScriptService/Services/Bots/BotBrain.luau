--!strict
-- How a bot fights ("Lutando"): picks somebody, finds them, flies or walks there, attacks, waits its turn, dodges,
-- throws cars, tears buildings down, backs off. What to do is decided by the pure BotRules; here it becomes a
-- direction to move in (bot.move, bot.speed, bot.face), carried out by BotService.moveBody, and actions through
-- CombatService.act: the same rules, cooldowns and speeds as a player.
-- A bot only knows where somebody is when it sees them or they are close; otherwise it searches around the place.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Services = script.Parent.Parent
local AbilityKit = require(Shared:WaitForChild("Combat"):WaitForChild("AbilityKit"))
local AirRules = require(Shared:WaitForChild("Combat"):WaitForChild("AirRules"))
local BrawlData = require(Shared:WaitForChild("Combat"):WaitForChild("BrawlData"))
local CombatConfig = require(Shared:WaitForChild("Combat"):WaitForChild("CombatConfig"))
local CombatRules = require(Shared:WaitForChild("Combat"):WaitForChild("CombatRules"))
local BotRules = require(Services.Parent:WaitForChild("Rules"):WaitForChild("BotRules"))
local CombatService = require(Services:WaitForChild("CombatService"))

local M1, FLY, DASH = CombatConfig.M1, CombatConfig.Fly, CombatConfig.Dash
local FLOOR = 12
local FAST = math.huge -- as fast as flight gets
local QUIET = CombatConfig.Smash.flySpeed - 3 -- does not break what it touches

type Combatant = CombatService.Combatant

export type Wreck = {
	model: Model,
	min: Vector3,
	max: Vector3,
	top: number, -- how high it stood when the bot came
	passes: number,
	stage: string, -- "back": to the start of a run   "run": through the building
	from: Vector3,
	to: Vector3,
	untilT: number,
}

export type Mind = {
	temper: BotRules.Temper,
	plan: string,
	planAt: number,
	target: Combatant?,
	seenAt: number,
	spot: Vector3?, -- where it believes the target is
	searches: number,
	rumorAt: number,
	orbit: number, -- which way it goes around somebody: 1 | -1
	orbitAt: number,
	airy: boolean, -- fights this one in the air
	airyAt: number,
	turnUntil: number, -- then it lets another one have a go
	restUntil: number,
	combo: { on: Combatant, at: number }?, -- its last punch
	chase: number?, -- when to go on after the final it has just landed
	brakeAt: number?, -- when to stop after being thrown (0: this time it does not)
	pressAt: number, -- the next blow of an exchange
	leapAt: number,
	threat: number?, -- since when somebody is attacking it
	dodgeAt: number,
	fetch: { at: Vector3, untilT: number, lookAt: number }?, -- a car it is going for
	carAt: number,
	hurlAt: number?,
	wreck: Wreck?,
	wreckAt: number,
	riseUntil: number,
	retreatUntil: number,
	retreatAt: number,
	rideAt: number,
	patrol: Vector3?,
}

export type Bot = {
	seat: Folder,
	body: Model?,
	died: RBXScriptConnection?,
	leg: { leg: any, untilT: number }?, -- a stretch of a variant's move (LegRules)
	rush: { target: BasePart, move: any, reach: number, startT: number, untilT: number }?, -- a move throws it at somebody
	held: { point: Vector3, face: Vector3, untilT: number }?,
	downUntil: number, -- thrown: physics has the body
	drive: { vel: Vector3, untilT: number, forced: boolean? }?, -- lunge or dash
	move: Vector3, -- where the brain wants to go: a direction, length 0..1 (3D while flying)
	speed: number?, -- flying: like a player, up to this speed. nil = the calm flight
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
	-- flight, as in FlightController
	vel: Vector3,
	forwardAt: number,
	boostAt: number,
	impulseAt: number,
	attitude: CFrame,
	yaw: number?,
	roll: number,
	spin: { untilT: number, sign: number }?,
	mind: Mind?,
}

-- The city, given by Main (nil in the tests that have none):
--   nearestCar(pos, range) -> where one is   buildings(pos, range, count) -> { model, min, max }   building(model) -> its state
export type World = {
	nearestCar: ((pos: Vector3, range: number) -> Vector3?)?,
	buildings: ((pos: Vector3, range: number, count: number) -> { { model: Model, min: Vector3, max: Vector3 } })?,
	building: ((model: Model) -> any)?,
}

local BotBrain = {}

local rng = Random.new()
local world: World = {}

function BotBrain.connect(w: World)
	world = w
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function unit(v: Vector3): Vector3
	return if v.Magnitude > 1e-3 then v.Unit else Vector3.zero
end

function BotBrain.newMind(id: string, t: number): Mind
	return {
		temper = BotRules.temper(id),
		plan = "search",
		planAt = 0,
		target = nil,
		seenAt = -math.huge,
		spot = nil,
		searches = 0,
		rumorAt = 0,
		orbit = if rng:NextNumber() < 0.5 then 1 else -1,
		orbitAt = 0,
		airy = false,
		airyAt = 0,
		pressAt = 0,
		leapAt = 0,
		turnUntil = 0,
		restUntil = 0,
		combo = nil,
		threat = nil,
		dodgeAt = 0,
		fetch = nil,
		carAt = t + rng:NextNumber(3, 7),
		hurlAt = nil,
		wreck = nil,
		wreckAt = t + rng:NextNumber(6, 16),
		riseUntil = 0,
		retreatUntil = 0,
		retreatAt = 0,
		rideAt = t + 1,
		patrol = nil,
	}
end

-- Eyes ------------------------------------------------------------------------------------------------

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local bodiesAt = -math.huge

-- Rays that see the city and not the people in it (the list is renewed a few times a second).
local function eyes(): RaycastParams
	local t = os.clock()
	if t - bodiesAt > 0.1 or t < bodiesAt then
		bodiesAt = t
		local ignore: { Instance } = {}
		for _, v in CombatService.everyone() do
			table.insert(ignore, v.character)
		end
		local effects = Workspace:FindFirstChild("CombatEffects")
		if effects then
			table.insert(ignore, effects)
		end
		params.FilterDescendantsInstances = ignore
	end
	return params
end

-- Nothing solid between two points (glass does not count).
local function clearLine(from: Vector3, to: Vector3): boolean
	local hit = Workspace:Raycast(from, to - from, eyes())
	return hit == nil or hit.Instance.Transparency > 0.25
end
BotBrain.clearLine = clearLine

local function roofAt(x: number, z: number): number
	local hit = Workspace:Raycast(Vector3.new(x, 700, z) + Vector3.new(0, BotBrain.base, 0), Vector3.new(0, -760, 0), eyes())
	return if hit then hit.Position.Y else BotBrain.base
end
BotBrain.base = 0 -- height of the street (the tests build theirs elsewhere)

-- Moving ----------------------------------------------------------------------------------------------

local function flying(c: Combatant): boolean
	return c.character:GetAttribute("Flying") == true
end

local function canFly(c: Combatant): boolean
	return c.character:GetAttribute("CanFly") == true
end

local function setFlight(bot: Bot, c: Combatant, on: boolean)
	if flying(c) == on or bot.leg then
		return
	end
	CombatService.act(c.character, "Fly", on)
	if on and flying(c) then
		bot.boostAt = os.clock()
	end
end

local GAPS = { 16, 44, 88, 140 }

-- Flies to `goal` at up to `cap`, over the roofs on the way, or straight through everything.
local function flyTo(bot: Bot, c: Combatant, goal: Vector3, cap: number, through: boolean?)
	setFlight(bot, c, true)
	bot.speed = cap
	local pos = c.root.Position
	local offset = goal - pos
	if bot.blocked >= 2 then
		bot.move = unit(Vector3.new(0, 1, 0) - unit(flat(offset)) * 0.25) -- something would not give: up and over
		return
	end
	local across = flat(offset)
	local far = across.Magnitude
	if through or far < 14 then
		bot.move = unit(offset) * math.min(offset.Magnitude / 6, 1)
		return
	end
	local dir = across.Unit
	local want = if far > 110 then goal.Y + 26 else goal.Y
	local slope = math.clamp((want - pos.Y) / math.max(far * 0.5, 30), -0.7, 1.4)
	for _, gap in GAPS do
		if gap < far + 8 then
			local p = pos + dir * gap
			slope = math.max(slope, (roofAt(p.X, p.Z) + 9 - pos.Y) / gap)
		end
	end
	bot.move = unit(dir + Vector3.new(0, math.min(slope, 9), 0))
end

local function walkTo(bot: Bot, c: Combatant, goal: Vector3)
	setFlight(bot, c, false)
	local pos = c.root.Position
	local next = goal
	if flat(goal - pos).Magnitude > 26 and not clearLine(pos, Vector3.new(goal.X, math.max(goal.Y, pos.Y), goal.Z)) then
		next = BotRules.streetStep(pos, goal)
		if flat(next - pos).Magnitude < 6 then
			next = goal
		end
	end
	local dir = unit(flat(next - pos))
	if bot.blocked >= 2 then -- around whatever is there
		local mind = bot.mind :: Mind
		dir = unit(dir * 0.3 + Vector3.new(-dir.Z, 0, dir.X) * mind.orbit)
		if bot.blocked >= 4 then
			mind.orbit = -mind.orbit
			bot.blocked = 1
		end
	end
	bot.move = dir
end

-- Impulso along the way it is flying. The server decides if it may.
local function impulse(bot: Bot, c: Combatant, dir: Vector3, t: number)
	if not flying(c) or t < bot.impulseAt + FLY.impulseCooldown then
		return
	end
	local was = c.impulseReadyAt
	CombatService.act(c.character, "Dash", "F")
	if c.impulseReadyAt ~= was then
		bot.impulseAt = t
		bot.vel = dir * FLY.impulse
	end
end

-- Comes out of an Impulso early, to not fly past.
local function brake(bot: Bot, cap: number)
	bot.impulseAt = math.min(bot.impulseAt, os.clock() - 60)
	if bot.vel.Magnitude > cap then
		bot.vel = bot.vel.Unit * cap
	end
end

-- Sideways to `offset`, the way this bot goes around people.
local function sideways(mind: Mind, offset: Vector3): Vector3
	local d = unit(flat(offset))
	return Vector3.new(-d.Z, 0, d.X) * mind.orbit
end

-- Fighting --------------------------------------------------------------------------------------------

local function cast(bot: Bot, c: Combatant, target: Combatant, dist: number, t: number)
	if t < bot.castAt or c.channel or c.carrying then
		return
	end
	bot.castAt = t + 0.5 -- nothing to use from here: look again soon
	local s = c.state
	local at = Workspace:GetServerTimeNow()
	if not CombatRules.canAct(s, at) then
		return
	end
	local specs = c.specs
	if not flying(c) and c.humanoid.FloorMaterial ~= Enum.Material.Air then
		specs = {}
		for slot, spec in c.specs do
			specs[slot] = AbilityKit.grounded(spec) -- what the key does from the street
		end
	end
	local up = 0 -- studs of air under whom it is for: some blows only reach who is near the street
	local slots = BotRules.usable(specs, dist, function(slot: string)
		local spec: any = specs[slot]
		if spec.reachUp and spec.reachUp < 60 then
			if up == 0 then
				local hit = Workspace:Raycast(target.root.Position, Vector3.new(0, -60, 0), eyes())
				up = if hit then hit.Distance - 3 else 60
			end
			if up > spec.reachUp then
				return false
			end
		end
		return if slot == "G" then s.charge >= 1 else CombatRules.cooldownReady(s, slot, at)
	end)
	if #slots == 0 then
		return
	end
	-- the special as soon as it is there; else any
	local slot = if slots[#slots] == "G" then "G" else slots[rng:NextInteger(1, #slots)]
	local prey: any = (c.memo :: any).prey -- whom Sinister marked
	local hunted = prey ~= nil and prey.who == target and at < prey.untilT
	if hunted and slot ~= "G" then
		for _, other in slots do
			if (specs[other] :: any).kind == "stalk" then
				slot = other -- marked and close: the leap, before anything else
			end
		end
	end
	local spec: any = specs[slot]
	local quick = if spec.kind == "projectile" or spec.kind == "bolts" then spec.speed or 200 else 900
	local aim = BotRules.lead(c.root.Position, target.root.Position, target.root.AssemblyLinearVelocity, quick, 0.03, rng)
	bot.castAt = t + (if spec.kind == "stalk" and not hunted then rng:NextNumber(0.6, 1) else rng:NextNumber(2, 4.2))
	CombatService.act(c.character, "Ability", slot, aim)
	if spec.hold then
		bot.release = { slot = slot, at = t + math.max(BotRules.Use[spec.kind].hold, spec.minTime or 0) }
	elseif spec.kind == "dash" and not spec.blink then
		-- a player's client carries its own body along the dash; here the server does
		local duration = spec.duration or 0.3
		task.delay(spec.windup or 0.1, function()
			if bot.body == c.character and not CombatRules.stunned(c.state, Workspace:GetServerTimeNow()) then
				local dir = if flying(c) then aim else unit(flat(aim))
				bot.drive = { vel = dir * math.min(spec.speed or 80, 140), untilT = os.clock() + duration }
			end
		end)
	end
end

local function punch(bot: Bot, c: Combatant, target: Combatant, t: number)
	local mind = bot.mind :: Mind
	bot.move = Vector3.zero
	bot.speed = QUIET
	bot.blocked = 0
	if t < bot.punchAt then
		return
	end
	local st = Workspace:GetServerTimeNow()
	local up = flying(c) or c.brawl.hangUntil > st
	local ends = BotRules.final(target.root.Position.Y - (BotBrain.base or 0), rng:NextNumber())
	local combo = c.state.combo
	CombatService.act(c.character, "M1", { target.character }, if up then ends else rng:NextNumber() < 0.12, false)
	mind.combo = { on = target, at = t }
	if c.channel then
		return -- the fists met
	elseif c.state.combo == combo and c.state.nextSwingAt <= st then
		bot.punchAt = t + 0.1 -- it could not
		return
	end
	-- goes after them while the blow is on its way, to where it lands
	local style = BrawlData.style(c.id, up)
	local b = BrawlData.blow(style, c.state.combo, ends)
	if c.onLeg then
		c.onLeg({ target = target.character, speed = if up then 105 else 58, seconds = b.contact + 0.04, standoff = b.gap, keep = 0.1 })
	end
	if c.state.combo ~= M1.steps then
		bot.punchAt = t + b.wait + rng:NextNumber(0.02, 0.1)
		return
	end
	mind.chase = if up and rng:NextNumber() < mind.temper.air then t + b.contact + rng:NextNumber(0.12, 0.3) else nil
	-- a breather after each combo, so a person can answer
	bot.punchAt = t + rng:NextNumber(0.9, 1.6)
	mind.orbit = if rng:NextNumber() < 0.5 then 1 else -1
	if canFly(c) and rng:NextNumber() < mind.temper.rise then
		mind.riseUntil = t + 1.1 -- up, and down on them again
		mind.airy, mind.airyAt = true, t + 9
	end
end

-- Another bot is in the middle of a combo on them: two at once would leave nobody a way out.
local function taken(bot: Bot, target: Combatant, band: { [Instance]: Bot }, t: number): boolean
	for _, other in band do
		local combo = other.mind and other.mind.combo
		if other ~= bot and combo and combo.on == target and t - combo.at < 0.9 then
			return true
		end
	end
	return false
end

-- In the middle of a combo each blow pushes them a few studs away: the next one follows.
local function reachNow(c: Combatant, mind: Mind, target: Combatant, t: number): number
	local combo = mind.combo
	local on = combo ~= nil and combo.on == target and t - combo.at < 0.8 and c.state.combo > 0 and c.state.combo < M1.steps
	return if on then 10.5 else BotRules.MELEE
end

-- Who has no wings jumps at somebody up there (AirBrawl.leap). True: on its way.
local function leap(bot: Bot, c: Combatant, target: Combatant, t: number, clear: boolean): boolean
	local mind = bot.mind :: Mind
	if canFly(c) or not clear or t < mind.leapAt or c.humanoid.FloorMaterial == Enum.Material.Air or (c.character:GetAttribute("LeapAt") or 0) > Workspace:GetServerTimeNow() then
		return false
	end
	local from, to = c.root.Position, target.root.Position
	if not AirRules.canLeap(from, unit(to - from), to) then
		return false
	end
	mind.leapAt = t + rng:NextNumber(0.6, 1.6)
	if rng:NextNumber() > 0.35 + mind.temper.air * 0.5 then
		return false
	end
	local look = unit(flat(to - from))
	if look.Magnitude > 0 then
		c.root.CFrame = CFrame.lookAt(from, from + look)
	end
	CombatService.act(c.character, "Leap", target.character)
	return c.channel ~= nil
end

-- Web-Man: the flying kick, at who is up there or far off. True: on its way.
local function webKick(bot: Bot, c: Combatant, target: Combatant, t: number, clear: boolean): boolean
	if c.web == nil or not clear or t < bot.punchAt or t < c.web.kickAt or c.channel then
		return false
	end
	local offset = target.root.Position - c.root.Position
	local dist = offset.Magnitude
	if dist < 12 or dist > 70 or not (offset.Y > 7 or dist > 26) then
		return false
	end
	local mind = bot.mind :: Mind
	if t < mind.leapAt then
		return false
	end
	mind.leapAt = t + rng:NextNumber(0.8, 2)
	if rng:NextNumber() > 0.6 then
		return false
	end
	CombatService.act(c.character, "Web", "Kick", offset.Unit)
	if c.channel == nil then
		return false
	end
	bot.punchAt = t + rng:NextNumber(1, 1.6)
	return true
end

-- What his head feels coming (WebLine.warn), and the web right after a dodge that was just in time.
local function sense(bot: Bot, c: Combatant, t: number)
	if c.web == nil then
		return
	end
	local mind = bot.mind :: Mind
	local st = Workspace:GetServerTimeNow()
	if c.web.answer and c.channel == nil and rng:NextNumber() < 0.03 then -- he does not always see the chance
		CombatService.act(c.character, "M1")
	end
	if c.sensedAt == nil or c.channel or t < mind.dodgeAt then
		return
	end
	local since = st - c.sensedAt
	if since < 0.2 then -- nobody is quicker than that
		return
	end
	c.sensedAt = nil
	if since < 0.4 and rng:NextNumber() < 0.4 then
		local side = if rng:NextNumber() < 0.5 then 1 else -1
		local was = c.state.dashReadyAt
		CombatService.act(c.character, "Dash", if side > 0 then "R" else "L")
		if c.state.dashReadyAt ~= was then
			mind.dodgeAt = t + rng:NextNumber(1.3, 3)
			bot.drive = { vel = c.root.CFrame.RightVector * side * DASH.sideSpeed, untilT = t + DASH.duration }
		end
	end
end

local function attack(bot: Bot, c: Combatant, target: Combatant, t: number, clear: boolean, band: { [Instance]: Bot })
	local mind = bot.mind :: Mind
	local pos, at = c.root.Position, target.root.Position
	local offset = at - pos
	local dist = offset.Magnitude
	bot.face = at
	if t >= mind.airyAt then
		mind.airyAt = t + rng:NextNumber(7, 13)
		mind.airy = rng:NextNumber() < 0.5
	end
	local wait = t < bot.punchAt - 0.3 or taken(bot, target, band, t)
	if t < mind.riseUntil then
		flyTo(bot, c, pos + Vector3.new(0, 50, 0) - unit(flat(offset)) * 30, FAST, true)
		return
	elseif dist <= reachNow(c, mind, target, t) and not wait then
		punch(bot, c, target, t)
		return
	elseif wait and dist < 24 then
		-- between two combos: around them, out of reach, eyes on them
		if bot.blocked >= 1 then
			mind.orbit, bot.blocked = -mind.orbit, 0
		end
		local out = (dist - 11) / 8
		bot.move = unit(sideways(mind, offset) + unit(flat(offset)) * math.clamp(out, -1, 1))
		if flying(c) then
			bot.speed = FLY.hoverSpeed
			bot.move = unit(bot.move + Vector3.new(0, math.clamp((at.Y + 2 - pos.Y) / 8, -1, 1), 0))
		end
		return
	end
	if webKick(bot, c, target, t, clear) or leap(bot, c, target, t, clear) then
		return
	end
	local inAir = target.humanoid.FloorMaterial == Enum.Material.Air or flying(target)
	local up = canFly(c) and (dist > 30 or offset.Y > 7 or not clear or mind.airy or (inAir and flying(c)))
	if not up then
		if flying(c) and offset.Y < -7 then
			flyTo(bot, c, at, math.clamp(dist * 2.4, 20, 60), true) -- down first
			return
		end
		if dist > 10 and dist < 24 and clear and Workspace:GetServerTimeNow() >= c.state.dashReadyAt and rng:NextNumber() < 0.25 then
			local was = c.state.dashReadyAt
			CombatService.act(c.character, "Dash", "F")
			if c.state.dashReadyAt ~= was then
				bot.drive = { vel = unit(flat(offset)) * DASH.speed, untilT = t + DASH.duration }
			end
		end
		walkTo(bot, c, at)
		return
	end
	if not clear and dist < 130 then
		flyTo(bot, c, at, 74, true) -- behind a wall: through it
		return
	end
	local goal = at + target.root.AssemblyLinearVelocity * math.min(dist / 200, 0.4)
	if dist > 70 then
		flyTo(bot, c, goal, FAST, clear and dist < 260)
		if clear and dist > 90 and dist < 260 and bot.vel.Magnitude > 40 and bot.vel.Unit:Dot(offset.Unit) > 0.9 then
			impulse(bot, c, unit(goal - pos), t) -- the dive
		end
	else
		if bot.vel.Magnitude > 100 and dist < 55 then
			brake(bot, 90)
		end
		flyTo(bot, c, goal, math.clamp(dist * 2.6, 24, 96), true)
	end
end

-- From a distance: around them, never close, never still.
local function shoot(bot: Bot, c: Combatant, target: Combatant, t: number, clear: boolean)
	local mind = bot.mind :: Mind
	local pos, at = c.root.Position, target.root.Position
	local offset = at - pos
	local dist = offset.Magnitude
	local range = if mind.temper.range > 0 then mind.temper.range else 40
	bot.face = at
	if dist <= reachNow(c, mind, target, t) and t >= bot.punchAt then
		punch(bot, c, target, t)
		return
	elseif leap(bot, c, target, t, clear) then
		return
	elseif not clear or dist > range + 45 then
		if dist > 40 then
			bot.face = nil
		end
		walkTo(bot, c, at)
		return
	end
	if t >= mind.orbitAt or bot.blocked >= 2 then
		mind.orbitAt = t + rng:NextNumber(1.6, 3.6)
		mind.orbit = if bot.blocked >= 2 then -mind.orbit elseif rng:NextNumber() < 0.5 then 1 else -1
		bot.blocked = 0
	end
	setFlight(bot, c, false)
	local out = math.clamp((dist - range) / 14, -1.4, 1)
	bot.move = unit(sideways(mind, offset) + unit(flat(offset)) * out)
end

-- Waiting for a turn: around them, from above.
local function circle(bot: Bot, c: Combatant, target: Combatant, t: number)
	local mind = bot.mind :: Mind
	local at = target.root.Position
	local from = flat(c.root.Position - at)
	local over = at + Vector3.new(0, 20, 0)
	local best, open = over, 0
	for i = 1, 3 do -- where there is room: in the street, not behind the houses
		local angle = math.atan2(from.Z, from.X) + 0.7 * i * mind.orbit
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local hit = Workspace:Raycast(over, dir * 50, eyes())
		local room = if hit then hit.Distance - 5 else 46
		if room > open + 12 then
			best, open = over + dir * room, room
		end
	end
	bot.face = at
	local far = (best - c.root.Position).Magnitude
	flyTo(bot, c, best, if far > 60 then far * 1.6 else QUIET, clearLine(c.root.Position, best))
end

-- Cars ------------------------------------------------------------------------------------------------

-- Goes for a car when there is one near and the mood is right. True = busy with it.
local function fetchCar(bot: Bot, c: Combatant, dist: number, t: number, eager: number): boolean
	local mind = bot.mind :: Mind
	local fetch = mind.fetch
	if fetch == nil then
		if t < mind.carAt or c.car ~= "lift" or not canFly(c) or c.channel or world.nearestCar == nil or dist < 22 or dist > 140 then
			return false
		end
		mind.carAt = t + rng:NextNumber(5, 10)
		if rng:NextNumber() > mind.temper.cars + eager then
			return false
		end
		local at = world.nearestCar(c.root.Position, 75)
		if at == nil then
			return false
		end
		mind.fetch = { at = at, untilT = t + 4, lookAt = t + 0.35 }
		return true
	end
	if t >= fetch.lookAt and world.nearestCar then
		fetch.lookAt = t + 0.35
		fetch.at = world.nearestCar(c.root.Position, 75) or fetch.at -- it drives on
	end
	local goal = fetch.at + Vector3.new(0, 5, 0)
	local d = (goal - c.root.Position).Magnitude
	if t > fetch.untilT then
		mind.fetch = nil
		return false
	elseif d < CombatConfig.Car.grabRange - 3 then
		CombatService.act(c.character, "Grab")
		mind.fetch = nil
		return c.carrying ~= nil
	end
	bot.face = nil
	flyTo(bot, c, goal, math.clamp(d * 2.6, 24, 90), d < 60)
	return true
end

-- A car over its head: up a little, then at them, or at the building it is tearing down.
local function hurl(bot: Bot, c: Combatant, target: Combatant?, t: number, clear: boolean)
	local mind = bot.mind :: Mind
	local due = mind.hurlAt or t + rng:NextNumber(0.5, 0.9)
	mind.hurlAt = due
	local pos = c.root.Position
	local wreck = mind.wreck
	local at: Vector3? = nil
	local vel = Vector3.zero
	local ready = clear
	if wreck then
		local mid = (wreck.min + wreck.max) / 2
		at = Vector3.new(mid.X, wreck.min.Y + FLOOR * 1.5, mid.Z)
		ready = true
	elseif target then
		at, vel = target.root.Position, target.root.AssemblyLinearVelocity
	end
	if at == nil then
		CombatService.act(c.character, "Grab")
		return
	end
	bot.face = at
	-- higher and closer while something is in the way
	local blind = not ready and t > due
	local step = if blind then unit(flat(at - pos)) * 20 + Vector3.new(0, 24, 0) else Vector3.zero
	flyTo(bot, c, Vector3.new(pos.X, math.max(at.Y + 14, pos.Y), pos.Z) + step, QUIET, true)
	if t >= due and (ready or t > due + 2.5) then
		mind.hurlAt = nil
		local hands = pos + Vector3.new(0, CombatConfig.Car.carryHeight, 0)
		CombatService.act(c.character, "Grab", BotRules.throwAim(hands, at, vel, Workspace.Gravity))
	end
end

-- Buildings -------------------------------------------------------------------------------------------

local SIDES = { 0, 2, 1, 3 } -- there and back, then across

-- The next run through the building, on its weakest floor. False = it is down (or not worth more).
local function nextRun(w: Wreck, t: number): boolean
	local b = if world.building then world.building(w.model) else nil
	if b == nil or b.state == "Fallen" or b.max.Y < w.top - FLOOR or w.passes >= BotRules.PASSES then
		return false
	end
	local floor = BotRules.weakFloor(b.left, b.total)
	local y = b.min.Y + (floor - 0.5) * FLOOR
	w.min, w.max = b.min, b.max
	w.from, w.to = BotRules.ram(b.min, b.max, y, SIDES[w.passes % 4 + 1], rng:NextNumber(-1, 1))
	w.stage, w.untilT = "back", t + 4
	return true
end

local function pickBuilding(c: Combatant, t: number): Wreck?
	if world.buildings == nil or world.building == nil then
		return nil
	end
	local pos = c.root.Position
	local best, bestScore = nil, math.huge
	for _, item in world.buildings(pos, 190, 8) do
		local b = world.building(item.model)
		if b and b.max.Y > b.top - FLOOR then -- not a stump
			local size = item.max - item.min
			local gap = flat((item.min + item.max) / 2 - pos).Magnitude
			-- near, already damaged, and not a whole block wide
			local score = gap + math.max(size.X, size.Z) * 0.8 - (if b.state ~= "Whole" then 90 else 0) + rng:NextNumber(0, 40)
			if score < bestScore then
				best, bestScore = item, score
			end
		end
	end
	if best == nil then
		return nil
	end
	local w: Wreck = { model = best.model, min = best.min, max = best.max, top = best.max.Y, passes = 0, stage = "back", from = pos, to = pos, untilT = t }
	return if nextRun(w, t) then w else nil
end

local function wreck(bot: Bot, c: Combatant, t: number)
	local mind = bot.mind :: Mind
	local w = mind.wreck :: Wreck
	local pos = c.root.Position
	bot.face = nil
	if w.stage == "back" then
		local d = (w.from - pos).Magnitude
		if d < 16 or t > w.untilT then
			w.stage, w.untilT = "run", t + 2.6
			local dir = unit(w.to - pos)
			impulse(bot, c, dir, t)
		else
			if d < 70 and bot.vel.Magnitude > 100 then
				brake(bot, 80)
			end
			flyTo(bot, c, w.from, math.clamp(d * 2.4, 34, 110), d < 150)
			return
		end
	end
	flyTo(bot, c, w.to, FAST, true)
	if (w.to - pos):Dot(w.to - w.from) < 12 * (w.to - w.from).Magnitude or t > w.untilT then
		w.passes += 1
		if not nextRun(w, t) then
			mind.wreck = nil
			mind.wreckAt = t + rng:NextNumber(12, 26)
		end
	end
end

-- Somebody is attacking it: after a moment to notice, out of the way or guard up. Not always.
local function dodge(bot: Bot, c: Combatant, t: number)
	local mind = bot.mind :: Mind
	if t < mind.dodgeAt or c.channel or c.carrying then
		mind.threat = nil
		return
	end
	local st = Workspace:GetServerTimeNow()
	local pos = c.root.Position
	local danger: Combatant?, fists = nil, false
	for _, v in CombatService.everyone() do
		local offset = pos - v.root.Position
		local d = offset.Magnitude
		if d < 120 and d > 0.1 and CombatService.canDamage(v, c) then
			local dir = offset.Unit
			if d < 9 and st < v.state.swingUntil and v.root.CFrame.LookVector:Dot(dir) > 0.4 then
				danger, fists = v, true
			elseif v.channel and v.channel.kind ~= "Ride" and v.aim:Dot(dir) > 0.965 then
				danger = v
			elseif d < 45 and st < v.state.busyUntil and v.aim:Dot(dir) > 0.9 then
				danger = v
			end
		end
	end
	if danger == nil then
		mind.threat = nil
		return
	end
	mind.threat = mind.threat or t
	if t - (mind.threat :: number) < mind.temper.react then
		return
	end
	mind.threat = nil
	mind.dodgeAt = t + rng:NextNumber(1.3, 3)
	local roll = rng:NextNumber()
	if fists and roll < 0.35 then
		CombatService.act(c.character, "Block", true)
		if c.state.blocking then
			bot.guardUntil = t + rng:NextNumber(0.5, 1)
			bot.face = danger.root.Position
		end
	elseif roll < 0.75 then
		local side = if rng:NextNumber() < 0.5 then 1 else -1
		local was = c.state.dashReadyAt
		CombatService.act(c.character, "Dash", if side > 0 then "R" else "L")
		if c.state.dashReadyAt ~= was then
			local air = flying(c)
			local seconds = if air then FLY.rollSeconds else DASH.duration
			bot.drive = { vel = c.root.CFrame.RightVector * side * (if air then FLY.rollSpeed else DASH.sideSpeed), untilT = t + seconds }
			if air then
				bot.spin = { untilT = t + seconds, sign = -side }
			end
		end
	end
end

-- The magnet's flight: a car under the feet to get there, and then the car itself, thrown. True = riding.
local function ride(bot: Bot, c: Combatant, target: Combatant, spot: Vector3, t: number, clear: boolean): boolean
	local mind = bot.mind :: Mind
	local slot: string? = nil
	for s, spec in c.specs do
		if spec.kind == "metalRide" then
			slot = s
		end
	end
	if slot == nil then
		return false
	end
	local offset = spot - c.root.Position
	local dist = offset.Magnitude
	if c.channel == nil then
		if dist > 130 and t >= mind.rideAt and CombatRules.cooldownReady(c.state, slot, Workspace:GetServerTimeNow()) then
			mind.rideAt = t + 3
			CombatService.act(c.character, "Ability", slot, unit(offset))
		end
		return c.channel ~= nil
	elseif c.channel.kind ~= "Ride" then
		return false
	end
	bot.face = nil
	if clear and dist < 80 and c.root.Position.Y - spot.Y < 40 and flying(c) then
		CombatService.act(c.character, "Ability", slot, unit(target.root.Position - c.root.Position))
	elseif flying(c) then
		flyTo(bot, c, spot + Vector3.new(0, 16, 0), math.clamp(dist * 1.5, 30, 96))
	else
		bot.move = Vector3.zero
	end
	return true
end

-- Thinking --------------------------------------------------------------------------------------------

-- Whom it goes for, and what it knows about where they are.
local function choose(bot: Bot, c: Combatant, band: { [Instance]: Bot }, t: number): (Combatant?, number)
	local mind = bot.mind :: Mind
	local prey: { BotRules.Prey }, who: { Combatant } = {}, {}
	for _, v in CombatService.everyone() do
		if v.team ~= "Dummy" and CombatService.canDamage(c, v) then
			local chasers = 0
			for _, other in band do
				local m = other.mind
				if other ~= bot and m and m.target == v and m.plan == "attack" then
					chasers += 1
				end
			end
			local bully = false
			for _, friend in CombatService.everyone() do
				if friend ~= c and friend.team == c.team and (friend.root.Position - v.root.Position).Magnitude < 12 then
					bully = true
				end
			end
			table.insert(who, v)
			table.insert(prey, {
				dist = (v.root.Position - c.root.Position).Magnitude,
				health = v.humanoid.Health / math.max(v.humanoid.MaxHealth, 1),
				chasers = chasers,
				mine = mind.target == v,
				bully = bully,
			})
		end
	end
	local i = BotRules.pick(prey)
	if i == nil then
		mind.target = nil
		return nil, 0
	end
	if mind.target ~= who[i] then
		mind.target = who[i]
		mind.seenAt, mind.spot, mind.searches = -math.huge, nil, 0
	end
	return who[i], prey[i].chasers
end

-- Whoever this bot's own horn holds now (El Colorado): nobody else matters until it lets go.
local function caught(c: Combatant): Combatant?
	if c.specs.E == nil or c.specs.E.kind ~= "horn" then
		return nil
	end
	for _, v in CombatService.everyone() do
		if v.frozen and v.frozen.by == (c.seat or c) and (v.root.Position - c.root.Position).Magnitude < 60 then
			return v
		end
	end
	return nil
end

-- The leap to them with the hammer, then the fists; what it would do in his place.
local function finish(bot: Bot, c: Combatant, v: Combatant, t: number)
	local offset = v.root.Position - c.root.Position
	local at = Workspace:GetServerTimeNow()
	bot.face = v.root.Position
	bot.guardUntil = 0
	if c.channel then
		bot.move = Vector3.zero
	elseif at - (v.frozen :: any).startT >= 0.3 and CombatRules.canAct(c.state, at) and CombatRules.cooldownReady(c.state, "Q", at) then
		bot.move = Vector3.zero
		CombatService.act(c.character, "Ability", "Q", unit(offset))
	elseif offset.Magnitude <= BotRules.MELEE + 0.4 then
		punch(bot, c, v, t)
	else
		walkTo(bot, c, v.root.Position)
	end
end

-- Lets go of everything it was in the middle of.
function BotBrain.calm(bot: Bot)
	bot.mind = nil
	bot.speed = nil
	bot.spin = nil
end

function BotBrain.fight(bot: Bot, c: Combatant, t: number, band: { [Instance]: Bot }, wander: (Bot, Combatant) -> ())
	local mind = bot.mind
	if mind == nil then
		mind = BotBrain.newMind(c.id, t)
		bot.mind = mind
	end
	local m = mind :: Mind
	local target, crowd = choose(bot, c, band, t)
	local pos = c.root.Position
	local dist, clear = math.huge, false
	if target then
		local at = target.root.Position
		dist = (at - pos).Magnitude
		clear = dist < BotRules.SIGHT and clearLine(pos + Vector3.new(0, 1.2, 0), at)
		if clear or dist < BotRules.HEARING then
			m.seenAt, m.searches = t, 0
		end
		if t - m.seenAt < BotRules.MEMORY then
			m.spot = at
		elseif m.spot == nil or t >= m.rumorAt or flat(m.spot - pos).Magnitude < 30 then
			m.spot = BotRules.rumor(at, m.searches, rng)
			m.searches += 1
			m.rumorAt = t + 14
		end
	end
	local sees = target ~= nil and t - m.seenAt < BotRules.MEMORY

	-- up in the air: the exchange of blows, stopping when thrown, going on after whoever was thrown
	local st = Workspace:GetServerTimeNow()
	if c.channel and c.channel.kind == "Clash" then
		if t >= m.pressAt then
			m.pressAt = t + rng:NextNumber(0.13, 0.3)
			CombatService.act(c.character, "M1")
		end
		return
	end
	local thrownAt = c.brawl.thrownAt
	if thrownAt == nil then
		m.brakeAt = nil
	elseif m.brakeAt == nil then
		m.brakeAt = if rng:NextNumber() < m.temper.air * 0.75 then thrownAt + rng:NextNumber(0.4, 0.8) else 0
	elseif m.brakeAt > 0 and st >= m.brakeAt then
		m.brakeAt = 0
		CombatService.act(c.character, "Dash", "F")
		return
	end
	if m.chase and t >= m.chase then
		m.chase = nil
		if c.brawl.chase then
			CombatService.act(c.character, "Dash", "F")
			if c.channel then
				bot.punchAt = t + rng:NextNumber(0.9, 1.4)
				return
			end
		end
	end

	-- a key held down, a guard up, a car in the hands
	if target and c.channel then
		CombatService.act(c.character, "Aim", BotRules.lead(pos, target.root.Position, target.root.AssemblyLinearVelocity, 900, 0.02, rng))
	end
	local open = if c.channel then c.channel.open else nil
	if open and target and st >= open then -- the blow that follows (Unbreakable's pursuit)
		c.channel.open = nil
		if rng:NextNumber() < 0.8 then
			CombatService.act(c.character, "Ability", c.channel.slot, unit(target.root.Position - pos))
		end
	end
	local release = bot.release
	if release then
		if t >= release.at or c.channel == nil then
			CombatService.act(c.character, "Release", release.slot, if target then unit(target.root.Position - pos) else c.aim)
			bot.release = nil
		else
			bot.move = Vector3.zero
			bot.face = if target then target.root.Position else nil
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
	if CombatRules.stunned(c.state, Workspace:GetServerTimeNow()) then
		if m.wreck and sees then
			m.wreck = nil -- somebody came for it: they are first
			m.wreckAt = t + rng:NextNumber(10, 20)
		end
		m.fetch = nil
		return
	end
	if c.carrying then
		hurl(bot, c, target, t, clear)
		return
	end
	m.hurlAt = nil
	local held = caught(c)
	if held then
		m.target, m.seenAt, m.plan = held, t, "attack"
		finish(bot, c, held, t)
		return
	end
	if c.evadedAt then -- a blow has just gone past it: whoever gave it is open
		c.evadedAt = nil
		bot.punchAt = math.min(bot.punchAt, t + 0.2)
	end
	sense(bot, c, t)
	dodge(bot, c, t)

	-- what it is in the middle of
	if m.wreck then
		if sees and dist < 60 and m.wreck.passes >= 3 and crowd < BotRules.ATTACKERS then
			m.wreck = nil
			m.wreckAt = t + rng:NextNumber(10, 20)
		else
			if m.wreck.stage == "back" and m.wreck.passes > 0 and fetchCar(bot, c, 60, t, 0) then
				return
			end
			m.plan = "wreck"
			wreck(bot, c, t)
			return
		end
	end
	if t < m.retreatUntil and target then
		m.plan = "retreat"
		bot.face = nil
		local away = pos - unit(flat(target.root.Position - pos)) * 160
		if canFly(c) then
			flyTo(bot, c, away + Vector3.new(0, 40, 0), FAST)
			impulse(bot, c, unit(bot.move), t)
		else
			walkTo(bot, c, away)
		end
		return
	end

	-- what to do next
	if t >= m.planAt then
		m.planAt = t + 0.35
		local wreckers = 0
		for _, other in band do
			if other.mind and other.mind.wreck then
				wreckers += 1
			end
		end
		if m.plan ~= "attack" then
			m.turnUntil = t + rng:NextNumber(12, 18)
		elseif crowd > 0 and t > m.turnUntil then
			m.restUntil = t + rng:NextNumber(6, 9)
		end
		if t < m.restUntil then
			crowd = BotRules.ATTACKERS
		end
		local mayWreck = t >= m.wreckAt and wreckers < BotRules.WRECKERS and world.buildings ~= nil and c.channel == nil
		m.plan = BotRules.plan({
			temper = m.temper, enemy = target ~= nil, sees = sees, dist = dist,
			health = c.humanoid.Health / math.max(c.humanoid.MaxHealth, 1),
			crowd = crowd, canFly = canFly(c), mayWreck = mayWreck, mayRetreat = t >= m.retreatAt, roll = rng:NextNumber(),
		})
		if mayWreck then
			m.wreckAt = t + rng:NextNumber(12, 26) -- one roll of the dice, not one every moment
		end
		if m.plan == "wreck" then
			m.wreck = pickBuilding(c, t)
			if m.wreck == nil then
				m.plan = if target == nil then "patrol" elseif sees then "attack" else "search"
			end
		elseif m.plan == "retreat" then
			m.retreatUntil = t + rng:NextNumber(3, 5)
			m.retreatAt = t + 28
		end
	end

	if target == nil or m.plan == "patrol" then
		if canFly(c) then
			local goal = m.patrol
			if goal == nil or flat(goal - pos).Magnitude < 30 then
				goal = BotRules.nextCrossing(pos, rng, true) :: Vector3
				goal = Vector3.new(goal.X, BotBrain.base + 34, goal.Z)
				m.patrol = goal
			end
			bot.face = nil
			flyTo(bot, c, goal :: Vector3, FLY.cruise)
		else
			wander(bot, c)
		end
		return
	end
	local spot = m.spot or target.root.Position
	if clear then
		cast(bot, c, target, dist, t)
	end
	if ride(bot, c, target, spot, t, clear) then
		return
	elseif m.plan == "search" or not sees then
		bot.face = nil
		if canFly(c) then
			local far = flat(spot - pos).Magnitude
			flyTo(bot, c, spot + Vector3.new(0, 14, 0), math.clamp(far * 1.6, QUIET, 200))
			if far > 260 then
				impulse(bot, c, unit(bot.move), t)
			end
		else
			walkTo(bot, c, spot)
		end
		return
	end
	if clear and fetchCar(bot, c, dist, t, if m.plan == "circle" then 0.35 else 0) then
		return
	end
	if m.plan == "circle" then
		circle(bot, c, target, t)
	elseif m.plan == "shoot" then
		shoot(bot, c, target, t, clear)
	else
		attack(bot, c, target, t, clear, band)
	end
end

return BotBrain

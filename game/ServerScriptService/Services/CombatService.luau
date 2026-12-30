--!strict
-- The server side of the fight. Clients only ask (remote "Combat"); this service decides every
-- hit, block, dodge, stun, knock, cooldown, special charge and flight. Rules live in the pure
-- CombatRules module; numbers in CombatConfig and AbilityKit.
--
-- Combat(action, ...) from a client, rate-limited:
--   "M1", candidates: {Model}?, jumpHeld: boolean, airborne: boolean
--   "Block", on: boolean
--      jumpHeld may also be "up" | "down": how a combo in the air ends
--   "Leap", model: who does not fly jumps at somebody in the air (AirBrawl)
--   "Dash", dir: "F" | "B" | "L" | "R"
--   "Ability", slot: "Q" | "E" | "R" | "G", aim: Vector3
--   "Release", slot, aim: Vector3   (the key of an ability that runs while held came up)
--   "Aim", aim: Vector3   (where the player looks while such an ability runs; its own rate limit)
--   "Fly", on: boolean
--   "Grab", aim: Vector3?  (pick up the nearest street car; with one in the hands, throw it along aim; who cannot
--       lift gets in; flying on a car: offer a lift, take the offer back, or let the passenger off)
--   "Drive"  (anyone: accept the lift someone offers, or get off it; else get into the nearest car, or out of it)
-- CombatFx(kind, payload) to every client: Swing, Hit, Ability, Dash, Impulse, Fly, Knock (victim
-- only: { vel, ragdoll, hold = point in front of the attacker, face = attacker position, seconds,
-- air = hang without gravity }).
--
-- Combo hits (M1 steps 1..3) hold the victim in front of the attacker (JJS style), in the air too.
-- Being hit never ends a flight: a flier who is thrown tumbles and then flies on. Training dummies
-- are moved by the server (held, thrown, fall) and walk back to their stand after a while.
--
-- Cars: a fighter in a match picks up a car (TrafficService.grab), holds it over the head (welded,
-- massless) and throws it: for Car.flySeconds it hurts whoever it meets and breaks walls on the way.
-- Walls: a thrown body (KnockUntil) or a fast flier breaks the glass and panels it passes through
-- (DestructionService.sweep); a thrown victim that breaks a wall takes Smash.slamDamage once.
--
-- Abilities that last (a held laser, a car in the air) are channels: one at a time per combatant, opened
-- by the hero kits in Services/Abilities (LaserKit, MagnetKit, ColoradoKit, VariantKit, SinisterKit, UnbreakableKit, WebManKit; WebLine = Web-Man's webs) through the `kit` table below. A stun,
-- death or the end of the match closes them.
--
-- Passives (`passive` in VariantData and HeroData, Passives): hit() asks them on the way out, on the way in and when a blow landed;
-- setHooks wraps what breaks the city. A channel with `guard` is asked before anything of a blow happens (counters).
--
-- Paralysis (El Colorado's horn, FreezeRules): the body is anchored where it is, in the air too, and can do nothing.
-- Every hit goes the usual way through CombatService.hit, once, but `hurt` writes it down instead of taking health;
-- `thaw` takes the sum in one go and credits everyone. Leaving, dying or the end of the match drops the list.
--
-- Character attributes it keeps: Channel (kind of the open channel), AimDir, Carrying, StunUntil, KnockUntil, Blocking, Flying, ShieldUntil, HasteUntil, Grabbed (Grab),
-- FrozenAt + FrozenUntil + FrozenHits (paralysed: since, until, hits kept), Momentum (0..1, Unbreakable's bar), Web ("wall" | "tie" | "back") + WebOn (whose body) + WebLeft (0..1 of that line), WrapUntil
-- (tied up), AnswerUntil (a perfect dodge can be answered), BuffUntil, FadeUntil + Fade, BlindUntil (server time). Player attributes: Cooldown_Q/E/R, Charge.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = Shared:WaitForChild("Combat")
local AirRules = require(Combat:WaitForChild("AirRules"))
local AbilityKit = require(Combat:WaitForChild("AbilityKit"))
local BrawlData = require(Combat:WaitForChild("BrawlData"))
local CombatConfig = require(Combat:WaitForChild("CombatConfig"))
local CombatRules = require(Combat:WaitForChild("CombatRules"))
local Teams = require(Shared:WaitForChild("Combat"):WaitForChild("Teams"))
local FreezeRules = require(Combat:WaitForChild("FreezeRules"))
local HeatRules = require(Combat:WaitForChild("HeatRules"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local RateLimiter = require(Shared:WaitForChild("Util"):WaitForChild("RateLimiter"))
local Carve = require(Shared:WaitForChild("City"):WaitForChild("Carve"))
local VehicleKit = require(Shared:WaitForChild("City"):WaitForChild("VehicleKit"))
local LiftRules = require(Combat:WaitForChild("LiftRules"))
local Passives = require(Combat:WaitForChild("Passives"))
local WebRules = require(Combat:WaitForChild("WebRules"))
local HeroData = require(Shared:WaitForChild("Config"):WaitForChild("HeroData"))
local VariantData = require(Shared:WaitForChild("Config"):WaitForChild("VariantData"))

local Abilities = script.Parent:WaitForChild("Abilities")
local AirBrawl = require(Abilities:WaitForChild("AirBrawl"))
local KitTools = require(Abilities:WaitForChild("KitTools"))
local LaserKit = require(Abilities:WaitForChild("LaserKit"))
local MagnetKit = require(Abilities:WaitForChild("MagnetKit"))
local ColoradoKit = require(Abilities:WaitForChild("ColoradoKit"))
local VariantKit = require(Abilities:WaitForChild("VariantKit"))
local UnbreakableKit = require(Abilities:WaitForChild("UnbreakableKit"))
local SinisterKit = require(Abilities:WaitForChild("SinisterKit"))
local WebManKit = require(Abilities:WaitForChild("WebManKit"))
local WebLine = require(Abilities:WaitForChild("WebLine"))
local Projectiles = require(Abilities:WaitForChild("Projectiles"))

local M1 = CombatConfig.M1
local FLY = CombatConfig.Fly
local CAR = CombatConfig.Car
local SMASH = CombatConfig.Smash

local CombatService = {}

-- An ability that lasts. step(dt, t) runs every frame, t = seconds since it opened; it ends at maxTime, or
-- when the key comes up after minTime. stop(reason): "done" | "overheat" | "stunned" | "hurt" | "lost" | "reset" | "gone".
export type Channel = {
	kind: string, -- what clients see in the attribute Channel
	slot: string,
	spec: any,
	minTime: number?,
	maxTime: number,
	free: boolean?, -- dashes and flight stay allowed meanwhile
	car: Model?, -- the real car under the feet (metalRide)
	fragile: boolean?, -- any hit that lands ends it ("hurt")
	step: ((dt: number, t: number) -> ())?,
	press: (() -> ())?, -- the punch pressed meanwhile (AirBrawl: the exchange of blows)
	recast: (() -> ())?, -- the key pressed again
	guard: ((a: any, o: any) -> boolean)?, -- true: that blow does nothing (a counter)
	stop: ((reason: string) -> ())?,
	openedAt: number?,
	released: boolean?,
}

export type Combatant = {
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	player: Player?,
	seat: Instance?, -- who it is in the match: the player, or a bot's seat (BotService)
	onKnock: ((payload: any) -> ())?, -- bots: moves the body when a hit holds or throws it
	onRush: ((rush: any?) -> ())?, -- bots: throws the body at somebody (kit.rush)
	onLeg: ((leg: any?) -> ())?, -- bots: one stretch of movement of an ability (kit.leg, LegRules)
	passive: string?, -- Passives
	memo: Passives.Memo,
	frozen: FreezeRules.Hold?, -- paralysed: the damage kept meanwhile
	evade: ((a: any, o: any) -> boolean)?, -- true: that blow does nothing (ColoradoKit's antennae)
	evadedAt: number?, -- and when it last did (bots answer)
	sensedAt: number?, -- when it last felt a blow coming (WebLine)
	web: WebLine.Notes?, -- who swings on webs
	freezeReady: number, -- when it may be paralysed again
	wasAnchored: boolean?, -- before the paralysis (training dummies)
	team: string, -- "Hero" | "Variant" | "Lobby" | "Dummy"
	kind: string,
	id: string,
	state: CombatRules.State,
	specs: { [string]: AbilityKit.Spec },
	color: Color3,
	baseSpeed: number,
	fastSince: number, -- flight speed check
	impulseReadyAt: number,
	home: CFrame?, -- dummies: where they stand
	carrying: { model: Model, weld: Weld }?,
	car: string, -- what it does with a car: "lift" | "drive"
	driving: Model?, -- DriveService
	lifted: Combatant?, -- LiftService: whose car this one rides on
	mate: Combatant?, -- LiftService: who rides on this one's car
	flightVel: Vector3?, -- bots: how fast it wants to fly, even when a wall has just stopped it (the wall breaks)
	liftReady: number, -- when the hands of a passenger are free to shoot
	lastHitBy: Combatant?, -- who threw this body (wall breaks are theirs)
	smashFrom: Vector3?, -- position at the last wall check
	slammed: boolean, -- the wall damage of this throw was already dealt
	aim: Vector3, -- last aim the player sent
	channel: Channel?,
	brawl: AirBrawl.Notes, -- the fight in the air
	heat: HeatRules.Heat?, -- laser eyes only
	connections: { RBXScriptConnection },
}

local combatants: { [Model]: Combatant } = {}
type DummyMotion = { vel: Vector3, hold: Vector3?, face: Vector3?, holdUntil: number, lastHit: number }
local dummyMotion: { [Combatant]: DummyMotion } = {}
local byPlayer: { [Player]: Combatant } = {}
-- Test menu only (DebugService), by seat; cleared at the end of every match.
export type Cheats = { immortal: boolean?, free: boolean?, strong: boolean? } -- free: no cooldown, full charge, no heat; strong: one hit is enough
local cheats: { [Instance]: Cheats } = {}
local fx: RemoteEvent
local combatLimiter = RateLimiter.new(CombatConfig.Rates.combat[1], CombatConfig.Rates.combat[2])
local flyLimiter = RateLimiter.new(CombatConfig.Rates.fly[1], CombatConfig.Rates.fly[2])
local aimLimiter = RateLimiter.new(CombatConfig.Rates.aim[1], CombatConfig.Rates.aim[2])
local webLimiter = RateLimiter.new(CombatConfig.Rates.web[1], CombatConfig.Rates.web[2])
-- phase(), reportHit(a, v), impact(pos, r, power, player), sweep(from, to, r, power, player),
-- grabCar(pos, range) -> Model?, keepCar(model), news(pos), and DriveService's (enterCar, leaveCar...) and
-- LiftService's (liftKey, acceptLift, askLift, leaveLift, endLift), pickBuildings(pos, range, count) -> { any },
-- uproot(model, target, seconds, player) -> { Color3 }, heap(pos, radius, colors),
-- seen(kind, payload): every effect sent to the players (PedestrianService)
local hooks: { [string]: any } = {}
local releaseCar: (c: any, vel: Vector3?) -> () -- defined with the car code below
local onGrab: (c: any, aim: any) -> () -- same
local onDrive: (c: any) -> () -- same
local closeChannel: (c: any, reason: string) -> () -- defined with the channels below
local thaw: (c: any, reason: string) -> () -- defined with the damage below
local kit: any -- what the ability kits may use of this service: defined with the abilities below
local effectsFolder: Folder

local clock: (() -> number)? = nil -- tests bring their own
local function now(): number
	return if clock then clock() else Workspace:GetServerTimeNow()
end

-- Things that happen in a moment, on this service's clock (stepAbilities).
local pending: { { at: number, run: () -> () } } = {}
local function later(seconds: number, run: () -> ())
	table.insert(pending, { at = now() + seconds, run = run })
end

local function stepPending()
	local t = now()
	local i = 1
	while i <= #pending do
		local job = pending[i]
		if t >= job.at then
			table.remove(pending, i)
			job.run()
		else
			i += 1
		end
	end
end

-- Registration ---------------------------------------------------------------------------------

local function unregister(character: Model)
	local c = combatants[character]
	if c == nil then
		return
	end
	for _, conn in c.connections do
		conn:Disconnect()
	end
	closeChannel(c, "gone")
	thaw(c, "gone")
	if c.carrying then
		releaseCar(c, nil)
	end
	if c.driving and hooks.leaveCar then
		hooks.leaveCar(c, "down")
	end
	if c.lifted and hooks.leaveLift then
		hooks.leaveLift(c, "down")
	end
	combatants[character] = nil
	if c.player and byPlayer[c.player] == c then
		byPlayer[c.player] = nil
	end
end

export type RegisterInfo = { player: Player?, seat: Instance?, team: string, kind: string, id: string, abilities: { [string]: any }, color: Color3?, car: string? }

-- Unbreakable's bar, for the screen (0..1 in twentieths).
local function publishMomentum(c: Combatant)
	c.character:SetAttribute("Momentum", if c.passive == "momentum" then math.floor(c.memo.momentum * 20 + 0.5) / 20 else nil)
end

function CombatService.register(character: Model, info: RegisterInfo): Combatant?
	unregister(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid == nil or root == nil then
		return nil
	end
	local specs = {}
	local laser = false
	for slot, ability in info.abilities do
		specs[slot] = AbilityKit.get(ability, slot)
		laser = laser or LaserKit.run[ability.kind] ~= nil
	end
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local own: any = VariantData[info.id] or HeroData[info.id]
	local c: Combatant = {
		character = character,
		humanoid = humanoid,
		root = root,
		player = info.player,
		seat = info.seat or info.player,
		onKnock = nil,
		onRush = nil,
		onLeg = nil,
		passive = if own and own.passive then own.passive.id else nil,
		memo = Passives.new(),
		frozen = nil,
		freezeReady = 0,
		wasAnchored = nil,
		team = info.team,
		kind = info.kind,
		id = info.id,
		state = CombatRules.newState(),
		specs = specs,
		color = info.color or (if torso then torso.Color else Color3.new(1, 1, 1)),
		baseSpeed = (CombatConfig.Speed :: any)[Teams.role(info.team, info.kind)] or CombatConfig.Speed.Lobby,
		fastSince = 0,
		impulseReadyAt = 0,
		home = if info.team == "Dummy" then root.CFrame else nil,
		carrying = nil,
		car = info.car or "lift",
		driving = nil,
		lifted = nil,
		mate = nil,
		flightVel = nil,
		liftReady = 0,
		lastHitBy = nil,
		smashFrom = nil,
		slammed = false,
		aim = root.CFrame.LookVector,
		channel = nil,
		brawl = AirBrawl.new(),
		web = if own and own.webs then WebLine.new() else nil,
		heat = if laser then HeatRules.new() else nil,
		connections = {},
	}
	combatants[character] = c
	character:SetAttribute("WalkBase", c.baseSpeed)
	character:SetAttribute("Carrying", nil)
	character:SetAttribute("Driving", nil)
	character:SetAttribute("Channel", nil)
	for _, name in { "Lifted", "LiftMode", "LiftEnd", "RideCar", "RideClear", "ExitAt", "FrozenAt", "FrozenUntil", "FrozenHits", "FrozenBy", "HasteUntil", "Grabbed", "GrabPath", "GrabPose", "DodgeUntil", "Clinging", "Web", "WebOn", "WebLeft", "Wall", "WrapUntil", "AnswerUntil" } do
		character:SetAttribute(name, nil)
	end
	AirBrawl.forget(c)
	publishMomentum(c)
	character:SetAttribute("Heat", if laser then 0 else nil)
	if info.player then
		byPlayer[info.player] = c
		for _, slot in { "Q", "E", "R" } do
			info.player:SetAttribute(`Cooldown_{slot}`, 0)
		end
		info.player:SetAttribute("Charge", 0)
	end
	table.insert(c.connections, humanoid.Died:Connect(function()
		unregister(character)
	end))
	table.insert(c.connections, character.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			unregister(character)
		end
	end))
	return c
end

function CombatService.everyone(): { [Model]: Combatant }
	return combatants
end

function CombatService.get(character: Model): Combatant?
	return combatants[character]
end

-- Standing around: not hit, swinging, blocking, holding anything, flying or driving (EmoteService).
function CombatService.free(character: Model): boolean
	local c = combatants[character]
	if c == nil or c.humanoid.Health <= 0 or c.channel or c.carrying or c.driving or c.lifted then
		return false
	end
	local t = now()
	return CombatRules.canAct(c.state, t) and t >= c.state.swingUntil and not c.state.blocking and character:GetAttribute("Flying") ~= true
end

local function cheat(c: Combatant, name: string): boolean
	local own = if c.seat then cheats[c.seat] else nil
	return own ~= nil and (own :: any)[name] == true
end

-- The only place that takes health. `by`: who did it (a seat, or a combatant without one).
local function hurt(v: Combatant, amount: number, by: any?)
	local hold = v.frozen
	if hold then
		if FreezeRules.store(hold, by or hold.by, amount) then
			v.character:SetAttribute("FrozenHits", hold.hits)
		end
		return
	end
	if v.driving and hooks.carAbsorb then
		amount = hooks.carAbsorb(v, amount) -- the bodywork takes most of it
	end
	if not cheat(v, "immortal") then
		v.humanoid:TakeDamage(amount)
	end
end
CombatService.harm = hurt

-- Helpers --------------------------------------------------------------------------------------

local function alive(c: Combatant): boolean
	return c.humanoid.Health > 0 and c.character.Parent ~= nil
end

local function inMatch(): boolean
	return hooks.phase ~= nil and hooks.phase() == "Match"
end

-- The arrival of the variants is on the screens: the fight has not begun.
local function truce(): boolean
	return hooks.truce ~= nil and hooks.truce()
end

-- May `a` hurt `b`?
function CombatService.canDamage(a: Combatant, b: Combatant): boolean
	if a == b or not alive(b) then
		return false
	end
	if b.team == "Dummy" then
		return a.team ~= "Dummy"
	end
	if a.team == "Lobby" or b.team == "Lobby" or a.team == "Dummy" then
		return false
	end
	return Teams.rivals(a, b) and inMatch() and not truce()
end

local function allies(a: Combatant, b: Combatant): boolean
	return a == b or (Teams.friends(a, b) and alive(b))
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
end

local function validUnit(v: any): Vector3?
	if typeof(v) ~= "Vector3" then
		return nil
	end
	local m = v.Magnitude
	if m ~= m or m < 1e-3 or m > 1e6 then
		return nil
	end
	return v.Unit
end

local function refreshSpeed(c: Combatant)
	if not alive(c) then
		return
	end
	local t = now()
	local speed = CombatRules.speed(c.baseSpeed, c.state, t)
	c.humanoid.WalkSpeed = speed
	-- the owner's client runs (x runMult) when pushing forward; it reads the walk speed from here
	c.character:SetAttribute("WalkBase", speed)
	c.humanoid.JumpPower = if CombatRules.stunned(c.state, t) then 0 else CombatConfig.JumpPower
end

local function setFlying(c: Combatant, on: boolean)
	if c.character:GetAttribute("Flying") ~= on then
		c.character:SetAttribute("Flying", on)
		fx:FireAllClients("Fly", { who = c.character, on = on })
	end
end

local function publishCharge(c: Combatant)
	if c.player then
		c.player:SetAttribute("Charge", math.floor(c.state.charge * 100 + 0.5) / 100)
	end
end

-- A van, a truck or a bus is long: a hit anywhere on it is a hit on its driver, who may sit far from there.
local function bigOne(c: Combatant): BasePart?
	local model = c.driving
	return if model and not VehicleKit.voxel(model:GetAttribute("Kind")) then model.PrimaryPart else nil
end

local function distanceTo(c: Combatant, from: Vector3): number
	local body = bigOne(c)
	if body == nil then
		return (c.root.Position - from).Magnitude
	end
	local p, half = body.CFrame:PointToObjectSpace(from), body.Size / 2 + Vector3.new(0, 2, 0)
	local near = Vector3.new(math.clamp(p.X, -half.X, half.X), math.clamp(p.Y, -half.Y, half.Y), math.clamp(p.Z, -half.Z, half.Z))
	return (p - near).Magnitude
end

-- Characters whose parts touch a box / sphere (other than `except`).
local function inBox(cf: CFrame, size: Vector3, except: Model?): { Combatant }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if except then { except, effectsFolder } else { effectsFolder }
	local out, seen = {}, {}
	for _, part in Workspace:GetPartBoundsInBox(cf, size, params) do
		local model = part:FindFirstAncestorOfClass("Model")
		while model and combatants[model] == nil do
			local driver = if model:GetAttribute("Driven") and hooks.carDriver then hooks.carDriver(model) else nil
			if driver and bigOne(driver) and driver.character ~= except then
				model = driver.character
				break
			end
			model = model:FindFirstAncestorOfClass("Model")
		end
		if model and not seen[model] then
			seen[model] = true
			table.insert(out, combatants[model])
		end
	end
	return out
end

CombatService.inBox = inBox

local function inRadius(center: Vector3, radius: number, except: Model?): { Combatant }
	local out = {}
	for model, c in combatants do
		if model ~= except and alive(c) and distanceTo(c, center) <= radius + 1.5 then
			table.insert(out, c)
		end
	end
	return out
end

-- Damage ---------------------------------------------------------------------------------------

-- Moves the body of whoever was hit: the owner's client does it, or the bot, or the server for a dummy.
local function shove(v: Combatant, payload: any)
	if v.character:GetAttribute("Grabbed") then
		return -- in somebody's hands: whoever holds it decides where it goes
	end
	if v.player then
		fx:FireClient(v.player, "Knock", payload)
	elseif v.onKnock then
		v.onKnock(payload)
	elseif v.home then
		CombatService.moveDummy(v, payload)
	elseif not v.root.Anchored then
		v.root.AssemblyLinearVelocity = payload.vel
	end
end

-- Lies on the ground where it is for `seconds`, then gets up by itself. `way`: "front" | "back" is what touches the
-- street; `laid`: the hands that held it have already put it down.
local function lay(v: Combatant, seconds: number, way: string, laid: boolean?)
	if v.humanoid.Health <= 0 or v.frozen or v.driving or v.lifted then
		return
	end
	local t = now()
	if v.character:GetAttribute("Flying") then
		setFlying(v, false)
	end
	v.state.downUntil = t + seconds
	v.state.stunUntil = math.max(v.state.stunUntil, t + seconds)
	v.character:SetAttribute("KnockUntil", 0)
	v.character:SetAttribute("StunUntil", v.state.stunUntil)
	v.character:SetAttribute("DownAt", t)
	v.character:SetAttribute("DownWay", way)
	v.character:SetAttribute("DownLaid", laid)
	v.character:SetAttribute("DownUntil", t + seconds)
	refreshSpeed(v)
	later(seconds + 0.02, function()
		refreshSpeed(v)
	end)
	shove(v, { vel = Vector3.new(0, -30, 0), ragdoll = false, hold = nil, face = nil, seconds = seconds, air = false, down = true })
end

-- Lifted off the street by a new blow.
local function rouse(v: Combatant)
	if v.state.downUntil > now() then
		v.state.downUntil = -math.huge
		v.character:SetAttribute("DownUntil", nil)
	end
end

-- Paralyses `v`. False: it cannot be right now.
local function freeze(a: Combatant, v: Combatant, seconds: number): boolean
	local t = now()
	if not CombatService.canDamage(a, v) or not FreezeRules.canFreeze(v.frozen, v.freezeReady, t) or t < v.state.iframeUntil then
		return false
	end
	if v.driving and hooks.leaveCar then
		hooks.leaveCar(v, "hit")
	end
	if v.lifted and hooks.leaveLift then
		hooks.leaveLift(v, "hit")
	end
	if v.driving or v.lifted then
		return false
	end
	closeChannel(v, "stunned")
	if v.carrying then
		releaseCar(v, nil)
	end
	local hold = FreezeRules.new(a.seat or a, t, seconds)
	local s = v.state
	v.frozen = hold
	s.frozenUntil = hold.untilT
	s.stunUntil = math.max(s.stunUntil, hold.untilT) -- what clients read as "cannot act"
	s.blocking, s.counterUntil, s.iframeUntil, s.busyUntil = false, 0, 0, 0
	v.wasAnchored = v.root.Anchored
	v.root.AssemblyLinearVelocity = Vector3.zero
	v.root.AssemblyAngularVelocity = Vector3.zero
	v.root.Anchored = true -- hangs where it is, in the air too, whatever its own client says
	dummyMotion[v] = nil
	v.character:SetAttribute("Blocking", false)
	v.character:SetAttribute("KnockUntil", 0)
	v.character:SetAttribute("StunUntil", s.stunUntil)
	v.character:SetAttribute("FrozenHits", 0)
	v.character:SetAttribute("FrozenAt", t)
	v.character:SetAttribute("FrozenBy", a.character.Name)
	v.character:SetAttribute("FrozenUntil", hold.untilT)
	refreshSpeed(v)
	if a.seat and v.seat and hooks.reportHit then
		hooks.reportHit(a.seat, v.seat)
	end
	fx:FireAllClients("Freeze", { who = v.character, by = a.character, seconds = hold.untilT - t })
	return true
end

-- The end of a paralysis. "done": the sum of everything kept lands now, once. Any other reason drops it.
thaw = function(v: Combatant, reason: string)
	local hold = v.frozen
	if hold == nil then
		return
	end
	v.frozen = nil
	local t = now()
	local total, list = FreezeRules.release(hold)
	v.freezeReady = t + FreezeRules.IMMUNITY
	v.state.frozenUntil = 0
	v.state.stunUntil = math.min(v.state.stunUntil, t)
	v.root.Anchored = v.wasAnchored == true
	for _, name in { "FrozenUntil", "FrozenAt", "FrozenHits", "FrozenBy" } do
		v.character:SetAttribute(name, nil)
	end
	if v.onKnock and v.character.Parent then
		pcall(function()
			(v.root :: any):SetNetworkOwner(nil) -- a bot's body is the server's
		end)
	end
	if reason ~= "done" or v.humanoid.Health <= 0 or v.character.Parent == nil then
		return
	end
	local counts = v.team == "Dummy" or inMatch()
	if counts and total > 0 then
		v.state.stunUntil = t + 0.9
		v.character:SetAttribute("StunUntil", v.state.stunUntil)
		task.delay(0.92, refreshSpeed, v)
		for _, entry in list do -- whoever did most last: a defeat is theirs, the others assist
			if v.seat and typeof(entry.who) == "Instance" and hooks.reportHit then
				hooks.reportHit(entry.who, v.seat)
			end
		end
	end
	refreshSpeed(v)
	fx:FireAllClients("Thaw", { who = v.character, hits = if counts then hold.hits else 0, share = math.clamp(total / math.max(v.humanoid.MaxHealth, 1), 0, 1), pos = v.root.Position })
	if counts and total > 0 then
		hurt(v, total)
		if v.humanoid.Health > 0 then -- it drops a little, then flies on
			shove(v, { vel = Vector3.new(0, -34, 0), ragdoll = v.character:GetAttribute("Flying") ~= true, hold = nil, face = v.root.Position, seconds = 0.9, air = false })
		end
	end
end

export type HitOpts = {
	amount: number,
	stun: number,
	knock: Vector3?,
	hold: Vector3?, -- combo hit: keep the victim at this point (in front of the attacker)
	air: boolean?, -- the hold hangs in the air (no gravity) for the stun
	guardCost: number,
	heavy: boolean?,
	ragdoll: boolean?,
	tick: boolean?, -- one of many small hits: clients show no impact, shake or pause
	melee: boolean?, -- by hand: a counter can answer it
	source: string, -- "m1" | ability id
	react: string?, -- how the victim's body takes it (BrawlData)
	side: number?,
	size: number?, -- of the drawing where it lands
	sky: boolean?, -- in the air: no dust from the street
	stands: boolean?, -- pushed away on its feet: not a throw
	down: string?, -- lies there for the stun when the street is under it ("front" | "back"), else goes straight down
	laid: boolean?,
}

-- Quicker on the feet (and in flight) for a while.
local function haste(c: Combatant, mult: number, seconds: number)
	c.state.speedMult, c.state.speedMultUntil = mult, now() + seconds
	c.character:SetAttribute("HasteUntil", now() + seconds) -- FlightController, BotService
	refreshSpeed(c)
	task.delay(seconds + 0.02, refreshSpeed, c)
end

-- What a clean blow does to the passives of the two.
local function learn(a: Combatant, v: Combatant, t: number)
	Passives.landed(a.passive, a.memo, t)
	publishMomentum(a)
	if a.passive == "predator" then
		haste(a, Passives.PREDATOR.speed, Passives.PREDATOR.seconds)
	end
	if Passives.struck(v.passive, v.memo, a, t) and v.player then
		fx:FireClient(v.player, "Notice", { text = `Você leu os golpes de {(a.seat and a.seat:GetAttribute("CharacterName")) or a.humanoid.DisplayName}` })
	end
end

-- One hit from `a` on `v`. Returns true when it landed (not dodged / countered).
function CombatService.hit(a: Combatant, v: Combatant, o: HitOpts): boolean
	if not CombatService.canDamage(a, v) then
		return false
	end
	if v.channel and v.channel.guard and v.channel.guard(a, o) then
		fx:FireAllClients("Hit", { victim = v.character, attacker = a.character, pos = v.root.Position, dodged = true })
		return false
	end
	if (v.evade and v.evade(a, o)) or (v.passive == "sense" and WebLine.dodge(kit, v, a, o)) then
		fx:FireAllClients("Hit", { victim = v.character, attacker = a.character, pos = v.root.Position, dodged = true })
		return false
	end
	if v.driving then -- a car around it: no stun, and the push goes to the car
		o = table.clone(o)
		if o.knock and o.knock.Magnitude > 20 and hooks.carKick then
			hooks.carKick(v, o.knock)
		end
		o.stun, o.knock, o.hold = 0, nil, nil
	end
	local kept = v.frozen ~= nil -- paralysed: the damage is written down and nothing moves it
	if kept then
		o = table.clone(o)
		o.stun, o.knock, o.hold = 0, nil, nil
	end
	local t = now()
	local fromFront = CombatRules.inFront(v.root.Position, v.root.CFrame.LookVector, a.root.Position, CombatConfig.Block.frontDot)
	local amount = o.amount * ((CombatConfig.Power :: any)[Teams.role(a.team, a.kind)] or 1) * CombatRules.outgoingMult(a.state, t)
		* Passives.outgoing(a.passive, a.memo, t, v.humanoid.Health / math.max(v.humanoid.MaxHealth, 1)) * Passives.incoming(v.passive, v.memo, a, t)
	local r = CombatRules.resolveHit(v.state, t, { amount = amount, stun = o.stun, guardCost = o.guardCost, fromFront = fromFront })
	local pos = v.root.Position
	if r.dodged then
		fx:FireAllClients("Hit", { victim = v.character, attacker = a.character, pos = pos, dodged = true })
		return false
	end
	if r.countered then
		local stun = v.state.counterStun
		a.state.stunUntil = math.max(a.state.stunUntil, t + stun)
		a.character:SetAttribute("StunUntil", a.state.stunUntil)
		refreshSpeed(a)
		fx:FireAllClients("Hit", { victim = a.character, attacker = v.character, pos = a.root.Position, countered = true })
		return false
	end
	if r.damage > 0 then
		hurt(v, if cheat(a, "strong") then math.max(r.damage, v.humanoid.MaxHealth) else r.damage, a.seat or a)
		if v.frozen and v.frozen.struck then
			v.frozen.struck(a)
		end
		CombatRules.addCharge(a.state, r.damage * CombatConfig.Charge.perDamageDealt)
		CombatRules.addCharge(v.state, r.damage * CombatConfig.Charge.perDamageTaken)
		publishCharge(a)
		publishCharge(v)
		if a.seat and v.seat and hooks.reportHit then
			hooks.reportHit(a.seat, v.seat)
		end
		if v.channel and v.channel.fragile then
			closeChannel(v, "hurt")
		end
		if v.web then
			WebLine.hurt(kit, v, if r.blocked then nil else o.knock, r.stun)
		end
	end
	if not o.tick and not r.blocked then
		learn(a, v, t)
	end
	v.character:SetAttribute("Blocking", v.state.blocking)
	if r.stun > 0 then
		v.character:SetAttribute("StunUntil", v.state.stunUntil)
		task.delay(r.stun + 0.02, refreshSpeed, v)
	end
	refreshSpeed(v)
	local landedClean = not r.blocked and not r.guardBroken
	local knock = if landedClean then o.knock else nil
	local hold = if landedClean then o.hold else nil
	if v.lifted then -- on someone's car: a strong hit tears them off, the rest they hold on through
		if LiftRules.tearsOff(knock) and hooks.leaveLift then
			hooks.leaveLift(v, "hit")
		else
			knock, hold = nil, nil
		end
	end
	local floored = o.down ~= nil and landedClean and not kept and not v.driving and not v.lifted
	if floored and (o.laid or KitTools.height(kit, v) < 4.5) then
		AirBrawl.struck(v)
		lay(v, r.stun, o.down :: string, o.laid)
		knock, hold = nil, nil
	elseif floored then
		knock = Vector3.new(0, -M1.slamDown, 0)
	end
	if hold or (knock and knock.Magnitude > 10) then
		rouse(v)
		AirBrawl.struck(v)
	end
	if (knock and knock.Magnitude > 0) or hold then
		local flying = v.character:GetAttribute("Flying") == true
		-- a flier is never laid down: it tumbles in the air and flies on
		local ragdoll = o.ragdoll == true and not flying
		if knock and knock.Magnitude > 40 and not o.stands then
			v.character:SetAttribute("KnockUntil", t + (if flying then CombatConfig.Knock.tumbleSeconds else CombatConfig.Knock.ragdollSeconds))
			v.lastHitBy = a
			v.slammed = false
			v.smashFrom = v.root.Position
			if v.carrying then
				releaseCar(v, nil) -- a hard hit makes you drop the car
			end
		end
		local payload = {
			vel = knock or Vector3.zero,
			ragdoll = ragdoll,
			hold = hold,
			face = a.root.Position,
			seconds = math.max(r.stun, 0.2),
			air = o.air == true,
			stands = o.stands,
		}
		shove(v, payload)
	end
	fx:FireAllClients("Hit", {
		victim = v.character,
		attacker = a.character,
		pos = pos,
		blocked = r.blocked,
		broke = r.guardBroken,
		tick = o.tick == true and not r.guardBroken,
		kept = kept or nil,
		heavy = o.heavy == true or r.guardBroken,
		color = a.color,
		react = if landedClean and not kept then o.react else nil,
		side = o.side,
		size = o.size,
		sky = o.sky,
	})
	if inMatch() and hooks.news and a.team ~= "Dummy" then
		hooks.news(pos)
	end
	return true
end

-- M1 -------------------------------------------------------------------------------------------

-- What the last blow of a combo draws besides the hit itself, by how it ends (BrawlData.KNOCK).
local FINAL_FX: { [string]: { name: string, scale: number } } = {
	far = { name = "Launch", scale = 1 },
	push = { name = "Launch", scale = 0.8 },
	bury = { name = "Slam", scale = 1.15 },
	drop = { name = "Slam", scale = 0.8 },
	front = { name = "Launch", scale = 1.1 },
	up = { name = "Launch", scale = 1 },
	down = { name = "Launch", scale = 1.1 },
}

local function drawFinal(c: Combatant, v: Combatant, pos: Vector3, mode: string, knock: Vector3)
	local f = FINAL_FX[mode]
	if f == nil then
		return
	end
	local slam = f.name == "Slam"
	local at = if slam then pos - Vector3.new(0, 2.9, 0) else pos
	fx:FireAllClients("VariantFx", { who = c.character, name = f.name, pos = at, dir = if slam then Vector3.yAxis else knock.Unit, scale = f.scale, slide = if mode == "push" then v.character else nil })
	if mode == "bury" and inMatch() and hooks.impact then
		hooks.impact(at + Vector3.new(0, 1, 0), 5, 40, c.seat)
	end
end

-- `asked`: how a combo that ends now should end: true (jump held) | "up" | "down" | nothing.
local function onM1(c: Combatant, candidates: any, asked: any, airborne: any)
	if c.carrying then
		releaseCar(c, CombatRules.carThrow(c.root.CFrame.LookVector))
		return
	end
	if c.channel then
		if c.channel.press then
			c.channel.press()
			return
		elseif not c.channel.free then
			return
		end
	end
	local t = now()
	if AirBrawl.late(kit, c) then
		return
	end
	if c.web then
		if WebLine.answer(kit, c) then
			return
		end
		WebLine.release(kit, c, "off")
	end
	local sky = AirBrawl.up(kit, c)
	local style = BrawlData.style(c.id, sky)
	local step = CombatRules.m1(c.state, t, M1.timingSlack, style)
	if step == nil then
		return
	end
	local finisher = step == M1.steps
	local mode = if sky then AirRules.wanted(asked) else CombatRules.finisherMode(airborne == true, asked == true or asked == "up", false)
	if mode == "knock" then
		mode = style.final
	end
	local breaks = asked == "break" and not sky and style.ends ~= nil and style.ends["break"] ~= nil
	if breaks then -- the blow no guard holds: it ends the combo wherever it was
		step, mode, finisher = M1.steps, "break", true
		local own = BrawlData.blow(style, step, mode)
		c.state.combo = M1.steps
		c.state.swingUntil, c.state.nextSwingAt = t + own.contact + 0.1, t + own.wait
	end
	local b = BrawlData.blow(style, step, mode)
	refreshSpeed(c)
	later(c.state.swingUntil - t, function()
		refreshSpeed(c)
	end)
	fx:FireAllClients("Swing", { who = c.character, step = step, mode = mode, style = style.id })
	if step == 1 then -- the rest of a combo he feels in his ribs
		WebLine.warn(kit, c, 13, 0.3)
	end
	WebLine.strain(kit, c, WebRules.TIE.blow)
	local lands = math.max(b.contact - 0.06, 0.05) -- a moment early: the request took some time to get here
	if sky then
		AirBrawl.swings(kit, c, lands)
	end
	later(lands, function()
		if not alive(c) or CombatRules.stunned(c.state, now()) or (c.channel and not c.channel.free) then
			return
		end
		local cf = c.root.CFrame
		local look = flat(cf.LookVector)
		local boxCf = CFrame.lookAt(cf.Position + look * (M1.range / 2 + 0.5), cf.Position + look * 10)
		local targets: { [Combatant]: boolean } = {}
		for _, v in inBox(boxCf, Vector3.new(M1.width, M1.height, M1.range + 1), c.character) do
			targets[v] = true
		end
		if type(candidates) == "table" then
			local n = 0
			for _, model in candidates do
				n += 1
				if n > 4 then
					break
				end
				local v = if typeof(model) == "Instance" and model:IsA("Model") then combatants[model] else nil
				if v and CombatRules.validMeleeTarget(cf.Position, look, v.root.Position, M1.range) then
					targets[v] = true
				end
			end
		end
		local count = 0
		local met: Combatant? = nil
		for v in targets do
			if not CombatService.canDamage(c, v) then
				continue
			end
			count += 1
			if count > 3 then
				break
			end
			if sky and AirBrawl.meets(kit, c, v) then
				return -- fist against fist
			elseif AirBrawl.parry(kit, c, v) then
				return
			end
			-- in the air (either side flying, a jump, or the victim above / below) the hold and the
			-- throw follow the real 3D line between the two
			local at = v.root.Position
			local offset = at - cf.Position
			local victimUp = v.character:GetAttribute("Flying") == true
			local air = sky or victimUp or airborne == true or math.abs(offset.Y) > 2.5
			local dir = if air and offset.Magnitude > 0.5 then offset.Unit else look
			local way = if sky and mode == "front" then dir else look
			local knock = if finisher then CombatRules.finalKnock(mode, way) else nil
			local final = if finisher then BrawlData.KNOCK[mode] else nil
			local hold = if finisher then nil else cf.Position + dir * (b.gap + b.push) + Vector3.new(0, if sky then b.rise or 0 else 0, 0)
			local floored = final ~= nil and final.down == true
			if CombatService.hit(c, v, {
				amount = b.damage,
				stun = b.stun,
				knock = knock,
				hold = hold,
				air = air and not finisher,
				guardCost = if breaks then 100 else 1,
				heavy = finisher,
				ragdoll = finisher and (mode == "knock" or mode == "far"),
				melee = true,
				source = "m1",
				react = b.react,
				side = b.side,
				size = b.size,
				sky = sky or nil,
				stands = if final then final.stands else nil,
				down = if floored then "front" else nil,
			}) then
				met = met or v
				if finisher and not v.state.blocking and knock and mode ~= "break" then
					drawFinal(c, v, at, mode, if knock.Magnitude > 1 then knock else look)
				end
			end
		end
		if sky then
			AirBrawl.landed(kit, c, met, step, mode)
		elseif met and airborne == true and not finisher and AirBrawl.up(kit, met) then
			AirBrawl.landed(kit, c, met, step, mode) -- a jump that reached somebody up there: it stays up with them
		end
	end)
end

-- Abilities ------------------------------------------------------------------------------------

local function knockFrom(center: Vector3, target: Vector3, power: number, lift: number): Vector3
	return flat(target - center) * power + Vector3.new(0, lift, 0)
end

local function areaHit(c: Combatant, spec: AbilityKit.Spec, center: Vector3, radius: number, hitOnce: { [Combatant]: boolean }?)
	for _, v in inRadius(center, radius, c.character) do
		if hitOnce and hitOnce[v] then
			continue
		end
		if CombatService.canDamage(c, v) then
			if hitOnce then
				hitOnce[v] = true
			end
			local knock = if spec.pullIn
				then flat(center - v.root.Position) * spec.pullIn
				else knockFrom(center, v.root.Position, spec.knock or 0, spec.lift or 0)
			local landed = CombatService.hit(c, v, {
				amount = spec.damage or 0,
				stun = spec.stun or 0,
				knock = knock,
				guardCost = 2,
				heavy = (spec.knock or 0) >= 50,
				ragdoll = (spec.knock or 0) >= 60,
				source = spec.id,
			})
			if landed and spec.slow then
				v.state.slowMult = spec.slow
				v.state.slowUntil = now() + (spec.slowSeconds or 2)
				refreshSpeed(v)
				task.delay((spec.slowSeconds or 2) + 0.02, refreshSpeed, v)
			end
		end
	end
	if spec.destroy and inMatch() and hooks.impact then
		hooks.impact(center, spec.breakRadius or radius, spec.destroy, c.seat)
		if spec.topple and hooks.pickBuildings and hooks.demolish then -- the nearest building falls whole
			local near = hooks.pickBuildings(c.root.Position, spec.topple, 1)[1]
			if near then
				hooks.demolish(near.model, c.seat)
			end
		end
	end
end

local function doDash(c: Combatant, spec: AbilityKit.Spec, aim: Vector3)
	local t0 = now()
	if spec.iframes then
		c.state.iframeUntil = t0 + spec.iframes
	end
	if spec.blink then
		local origin = c.root.Position
		local dir = flat(aim)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { c.character, effectsFolder }
		local hit = Workspace:Raycast(origin, dir * spec.blink, params)
		local dist = if hit then math.max(0, hit.Distance - 2.5) else spec.blink
		c.character:PivotTo(CFrame.lookAt(origin + dir * dist, origin + dir * (dist + 1)))
		return
	end
	local hits = spec.hits or 1
	local duration = spec.duration or 0.3
	local hitCounts: { [Combatant]: number } = {}
	local lastHit: { [Combatant]: number } = {}
	local gap = duration / hits
	local steps = math.max(2, math.ceil(duration / 0.07))
	for i = 1, steps do
		task.delay(duration * i / steps, function()
			if not alive(c) or CombatRules.stunned(c.state, now()) then
				return
			end
			if (spec.damage or 0) > 0 then
				for _, v in inRadius(c.root.Position, spec.hitRadius or 4.5, c.character) do
					local n = hitCounts[v] or 0
					if n < hits and now() - (lastHit[v] or -math.huge) >= gap * 0.9 and CombatService.canDamage(c, v) then
						hitCounts[v] = n + 1
						lastHit[v] = now()
						local look = flat(c.root.CFrame.LookVector)
						CombatService.hit(c, v, {
							amount = spec.damage,
							stun = spec.stun or 0.6,
							knock = look * (spec.knock or 30) + Vector3.new(0, spec.lift or 8, 0),
							guardCost = 2,
							heavy = (spec.knock or 0) >= 50,
							melee = true,
							ragdoll = (spec.knock or 0) >= 60,
							source = spec.id,
						})
					end
				end
			end
			if i == steps and spec.destroy and spec.slamRadius == nil and inMatch() and hooks.impact then
				hooks.impact(c.root.Position + flat(c.root.CFrame.LookVector) * 4, spec.breakRadius or 6, spec.destroy, c.seat) -- the fist
			end
			if i == steps and spec.slamRadius then
				areaHit(c, { id = spec.id, damage = math.max(spec.damage or 0, 12), stun = 0.8, knock = spec.knock or 40, lift = spec.lift or 20, destroy = spec.destroy }, c.root.Position, spec.slamRadius, nil)
				fx:FireAllClients("Ability", { who = c.character, slot = spec.slot, id = spec.id, kind = "area", radius = spec.slamRadius, pos = c.root.Position, color = c.color, echo = true })
			end
		end)
	end
end

local function doArea(c: Combatant, spec: AbilityKit.Spec, aim: Vector3)
	local hits = spec.hits or 1
	for i = 1, hits do
		task.delay((i - 1) * (spec.interval or 0.2), function()
			if not alive(c) then
				return
			end
			local center = c.root.Position + flat(aim) * (spec.offset or 0)
			areaHit(c, spec, center, spec.radius or 10, nil)
		end)
	end
end

local function doProjectile(c: Combatant, spec: AbilityKit.Spec, aim: Vector3)
	local size = spec.size or 1.6
	local speed = spec.speed or 120
	local range = spec.range or 140
	local origin = c.root.Position + Vector3.new(0, 0.8, 0) + aim * 2.5
	local ball = Instance.new("Part")
	ball.Name = spec.id
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.one * size
	ball.Material = Enum.Material.Neon
	ball.Color = c.color
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = false
	ball.CFrame = CFrame.new(origin)
	ball.Parent = effectsFolder
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { c.character, effectsFolder }
	params.FilterDescendantsInstances = ignore
	local travelled = 0
	local pos = origin
	local conn: RBXScriptConnection
	local function finish(at: Vector3, victim: Combatant?)
		conn:Disconnect()
		ball:Destroy()
		if victim then
			local knock = if spec.pullOnHit
				then flat(c.root.Position - victim.root.Position) * spec.pullOnHit + Vector3.new(0, 8, 0)
				else aim * (spec.knock or 30) + Vector3.new(0, spec.lift or 6, 0)
			CombatService.hit(c, victim, {
				amount = spec.damage or 0,
				stun = spec.stun or 0.6,
				knock = knock,
				guardCost = 2,
				heavy = (spec.knock or 0) >= 50,
				ragdoll = (spec.knock or 0) >= 60,
				source = spec.id,
			})
		end
		if spec.explode then
			areaHit(c, { id = spec.id, damage = (spec.damage or 0) * 0.5, stun = 0.5, knock = spec.knock or 30, lift = 14, destroy = spec.destroy, breakRadius = spec.breakRadius }, at, spec.explode, if victim then { [victim] = true } else nil)
		elseif spec.destroy and inMatch() and hooks.impact then
			hooks.impact(at, spec.breakRadius or size * 2, spec.destroy, c.seat)
		end
		fx:FireAllClients("Impact", { who = c.character, pos = at, color = c.color, size = math.max(size, spec.explode or 0) })
	end
	conn = RunService.Heartbeat:Connect(function(dt)
		local stepLen = math.min(speed * dt, range - travelled)
		local result = Workspace:Spherecast(pos, size / 2, aim * stepLen, params)
		if result then
			local model = result.Instance:FindFirstAncestorOfClass("Model")
			while model and combatants[model] == nil do
				model = model:FindFirstAncestorOfClass("Model")
			end
			local victim = if model then combatants[model] else nil
			if victim and not CombatService.canDamage(c, victim) then
				victim = nil -- passes through allies
				table.insert(ignore, model :: Model)
				params.FilterDescendantsInstances = ignore
			else
				finish(result.Position, victim)
				return
			end
		end
		pos += aim * stepLen
		travelled += stepLen
		ball.CFrame = CFrame.new(pos)
		if travelled >= range then
			finish(pos, nil)
		end
	end)
end

local function doPull(c: Combatant, spec: AbilityKit.Spec, aim: Vector3)
	local look = flat(aim)
	local range = spec.range or 30
	local width = spec.width or 5
	local boxCf = CFrame.lookAt(c.root.Position + look * (range / 2), c.root.Position + look * range)
	local list = inBox(boxCf, Vector3.new(width, 10, range), c.character)
	table.sort(list, function(x, y)
		return (x.root.Position - c.root.Position).Magnitude < (y.root.Position - c.root.Position).Magnitude
	end)
	local wantAll = width >= 20
	for _, v in list do
		if CombatService.canDamage(c, v) then
			local dist = (v.root.Position - c.root.Position).Magnitude
			local speed = math.min(spec.pullSpeed or 80, dist * 4.5)
			local landed = CombatService.hit(c, v, {
				amount = spec.damage or 0,
				stun = spec.stun or 1,
				knock = flat(c.root.Position - v.root.Position) * speed + Vector3.new(0, 10, 0),
				guardCost = 2,
				source = spec.id,
			})
			if landed and (spec.throw or 0) > 0 then
				task.delay(0.4, function()
					if alive(c) and alive(v) then
						CombatService.hit(c, v, {
							amount = (spec.damage or 0) * 0.6,
							stun = 1,
							knock = flat(c.root.CFrame.LookVector) * spec.throw + Vector3.new(0, 30, 0),
							guardCost = 0,
							heavy = true,
							ragdoll = true,
							source = spec.id,
						})
					end
				end)
			end
			if not wantAll then
				break
			end
		end
	end
end

local function doShield(c: Combatant, spec: AbilityKit.Spec)
	local t = now()
	local duration = spec.duration or 3
	local targets = { c }
	if spec.allies then
		for _, v in inRadius(c.root.Position, spec.allies, c.character) do
			if allies(c, v) then
				table.insert(targets, v)
			end
		end
	end
	for _, v in targets do
		v.state.shieldUntil = t + duration
		v.state.shieldReduction = spec.reduction or 0.6
		v.character:SetAttribute("ShieldUntil", v.state.shieldUntil)
	end
	if spec.counter then
		c.state.counterUntil = t + duration
		c.state.counterStun = spec.counter
	end
end

local function doStatus(c: Combatant, spec: AbilityKit.Spec)
	local t = now()
	local duration = spec.duration or 5
	local function heal(v: Combatant, amount: number)
		if v.frozen then
			return -- what it owes comes first
		end
		v.humanoid.Health = math.min(v.humanoid.MaxHealth, v.humanoid.Health + amount)
	end
	local group = { c }
	if spec.healAllies then
		for _, v in inRadius(c.root.Position, spec.healAllies, c.character) do
			if allies(c, v) and v.team ~= "Lobby" then
				table.insert(group, v)
			end
		end
	end
	for _, v in group do
		if spec.heal then
			heal(v, spec.heal)
		end
		if spec.speedMult then
			v.state.speedMult = spec.speedMult
			v.state.speedMultUntil = t + duration
			refreshSpeed(v)
			task.delay(duration + 0.02, refreshSpeed, v)
		end
	end
	if spec.damageMult then
		c.state.damageMult = spec.damageMult
		c.state.damageMultUntil = t + duration
	end
	if spec.speedMult or spec.damageMult then
		c.character:SetAttribute("BuffUntil", t + duration)
	end
	if spec.fade then
		c.character:SetAttribute("Fade", spec.fade)
		c.character:SetAttribute("FadeUntil", t + duration)
	end
	if spec.blind then
		for _, v in inRadius(c.root.Position, spec.blind, c.character) do
			if CombatService.canDamage(c, v) then
				v.character:SetAttribute("BlindUntil", t + duration)
			end
		end
	end
	if spec.liftEnemies then
		for _, v in inRadius(c.root.Position, spec.liftEnemies, c.character) do
			CombatService.hit(c, v, {
				amount = 12,
				stun = duration,
				knock = Vector3.new(0, 70, 0),
				guardCost = 3,
				heavy = true,
				source = spec.id,
			})
		end
	end
end

-- Channels -------------------------------------------------------------------------------------

local function openChannel(c: Combatant, channel: Channel)
	closeChannel(c, "lost")
	channel.openedAt = now()
	c.channel = channel
	c.state.channelMult = channel.spec.speedMult or 1
	c.character:SetAttribute("AimDir", c.aim)
	c.character:SetAttribute("Channel", channel.kind)
	refreshSpeed(c)
end

closeChannel = function(c: Combatant, reason: string)
	local channel = c.channel
	if channel == nil then
		return
	end
	c.channel = nil
	c.state.channelMult = 1
	c.character:SetAttribute("Channel", nil)
	refreshSpeed(c)
	if channel.stop then
		channel.stop(reason)
	end
end

local function setCooldown(c: Combatant, slot: string, seconds: number?)
	if slot == "G" or cheat(c, "free") then
		return -- the ultimate is paid with charge
	end
	c.state.cooldowns[slot] = math.max(c.state.cooldowns[slot] or 0, now() + (seconds or 6))
	if c.player then
		c.player:SetAttribute(`Cooldown_{slot}`, c.state.cooldowns[slot])
	end
end

-- Takes `seconds` off the wait of a slot (nil: all of it).
local function recharge(c: Combatant, slot: string, seconds: number?)
	local at = c.state.cooldowns[slot]
	if at then
		c.state.cooldowns[slot] = if seconds then at - seconds else 0
		if c.player then
			c.player:SetAttribute(`Cooldown_{slot}`, c.state.cooldowns[slot])
		end
	end
end

local function stepChannels(dt: number)
	local t = now()
	for _, c in combatants do
		local channel = c.channel
		if channel == nil then
			continue
		end
		if CombatRules.stunned(c.state, t) then
			closeChannel(c, "stunned")
			continue
		end
		local elapsed = t - (channel.openedAt or t)
		if channel.step then
			channel.step(dt, elapsed)
		end
		if c.channel == channel and (elapsed >= channel.maxTime or (channel.released and elapsed >= (channel.minTime or 0))) then
			closeChannel(c, "done")
		end
	end
end

local function onRelease(c: Combatant, slot: any, aim: any)
	local channel = c.channel
	if channel and channel.slot == slot and channel.spec.hold then
		c.aim = validUnit(aim) or c.aim
		channel.released = true
	end
end

local function onAim(c: Combatant, aim: any)
	local dir = validUnit(aim)
	if dir and c.channel then
		c.aim = dir
		c.character:SetAttribute("AimDir", dir)
	end
end

local function slow(v: Combatant, mult: number, seconds: number)
	v.state.slowMult = mult
	v.state.slowUntil = now() + seconds
	refreshSpeed(v)
	task.delay(seconds + 0.02, refreshSpeed, v)
end

-- What the hero kits (Services/Abilities) may use of this service. The car functions join it below.
kit = {
	now = now,
	inMatch = inMatch,
	hooks = hooks,
	hit = CombatService.hit,
	canDamage = CombatService.canDamage,
	area = areaHit,
	slow = slow,
	haste = haste,
	freeze = freeze,
	shove = shove,
	later = later,
	lay = lay,
	free = function(c: Combatant) -- it can move again now
		refreshSpeed(c)
	end,
	-- Can do nothing for `seconds`: what it was doing ends, a car in its hands falls.
	stun = function(v: Combatant, seconds: number)
		v.state.stunUntil = math.max(v.state.stunUntil, now() + seconds)
		v.state.blocking = false
		v.character:SetAttribute("StunUntil", v.state.stunUntil)
		v.character:SetAttribute("Blocking", false)
		closeChannel(v, "stunned")
		if v.carrying then
			releaseCar(v, nil)
		end
		if v.lifted and hooks.leaveLift then
			hooks.leaveLift(v, "hit")
		end
		refreshSpeed(v)
		task.delay(seconds + 0.02, refreshSpeed, v)
	end,
	-- Unbreakable's bar: a strong move that caught nobody takes from it; a full one is spent on the next that does.
	missed = function(c: Combatant)
		Passives.missed(c.passive, c.memo)
		publishMomentum(c)
	end,
	spend = function(c: Combatant): boolean
		local had = Passives.spend(c.passive, c.memo)
		publishMomentum(c)
		return had
	end,
	charge = function(c: Combatant, amount: number)
		CombatRules.addCharge(c.state, amount)
		publishCharge(c)
	end,
	-- Throws the fighter's own body at somebody (nil: lets go). { target, speed, standoff, seconds, leap }: see RushController.
	rush = function(c: Combatant, rush: any?)
		if c.player then
			fx:FireClient(c.player, "Rush", rush or {})
		elseif c.onRush then
			c.onRush(rush)
		end
	end,
	-- One stretch of movement for the own body (LegRules.Leg; nil: stop). See VariantController.
	leg = function(c: Combatant, leg: any?)
		if c.player then
			fx:FireClient(c.player, "Leg", leg or {})
		elseif c.onLeg then
			c.onLeg(leg)
		end
	end,
	tell = function(player: Player, kind: string, payload: any)
		fx:FireClient(player, kind, payload)
	end,
	open = openChannel,
	close = closeChannel,
	cooldown = setCooldown,
	recharge = recharge,
	setFlying = setFlying,
	all = function(): { [Model]: Combatant }
		return combatants
	end,
	effects = function(): Folder
		return effectsFolder
	end,
	fx = function(kind: string, payload: any)
		fx:FireAllClients(kind, payload)
	end,
	-- the car around a driver: its own shots start inside it
	own = function(c: Combatant): Instance
		return c.driving or c.character
	end,
	find = function(part: Instance): Combatant?
		local model = part:FindFirstAncestorOfClass("Model")
		if model and model:GetAttribute("Driven") and hooks.carDriver then
			return hooks.carDriver(model)
		end
		while model and combatants[model] == nil do
			model = model:FindFirstAncestorOfClass("Model")
		end
		return if model then combatants[model] else nil
	end,
} :: any

local RUN = { dash = doDash, area = doArea, projectile = doProjectile, pull = doPull, shield = doShield, status = doStatus }

local function onAbility(c: Combatant, slot: any, aimArg: any)
	if type(slot) ~= "string" then
		return
	end
	local spec = c.specs[slot]
	if spec == nil then
		return
	end
	local t = now()
	local s = c.state
	if c.channel then
		if c.channel.slot == slot and c.channel.recast and not CombatRules.stunned(s, t) then
			c.aim = validUnit(aimArg) or c.aim
			c.channel.recast()
		end
		return
	end
	if not CombatRules.canAct(s, t) or s.blocking or c.carrying or (c.heat and HeatRules.overheated(c.heat, t)) then
		return
	end
	c.aim = validUnit(aimArg) or c.aim
	spec = VariantKit.form(kit, c, spec) -- some of the variants' change with the feet on the ground
	local kitRun = LaserKit.run[spec.kind] or MagnetKit.run[spec.kind] or ColoradoKit.run[spec.kind] or VariantKit.run[spec.kind] or SinisterKit.run[spec.kind] or UnbreakableKit.run[spec.kind] or WebManKit.run[spec.kind]
	if c.driving and not AbilityKit.atWheel(spec.kind) then
		return
	elseif c.lifted and (t < c.liftReady or not AbilityKit.onLift(spec.kind)) then
		return
	end
	if slot == "G" then
		if not inMatch() or s.charge < 1 then
			return
		end
		s.charge = if cheat(c, "free") then 1 else 0
		publishCharge(c)
	else
		if not CombatRules.cooldownReady(s, slot, t) then
			return
		end
		if not (kitRun and spec.kind ~= "bolts") then -- those start counting when they end
			setCooldown(c, slot, spec.cooldown)
		end
	end
	if c.driving and spec.kind == "thrust" and hooks.leaveCar then
		hooks.leaveCar(c, "eject")
	elseif c.lifted and spec.kind == "thrust" and hooks.leaveLift then
		hooks.leaveLift(c, "eject")
	end
	local aim = validUnit(aimArg) or c.root.CFrame.LookVector
	c.aim = aim
	if c.web then
		WebLine.release(kit, c, "off")
	end
	WebLine.warn(kit, c, math.max(spec.range or 0, (spec.radius or 0) + 4, 14) + 6, 0.8)
	if spec.kind == "dash" and spec.dir == "forward" then
		aim = flat(aim)
	end
	local windup = spec.windup or 0.1
	if kitRun == nil then
		s.busyUntil = t + windup + math.min(spec.duration or 0.35, 0.9)
	end
	fx:FireAllClients("Ability", {
		who = c.character,
		slot = slot,
		id = spec.id,
		kind = spec.kind,
		pose = spec.pose,
		aim = aim,
		windup = spec.contact or windup,
		radius = spec.radius,
		duration = spec.duration,
		color = c.color,
	})
	if kitRun then
		kitRun(kit, c, spec, aim)
		return
	end
	task.delay(windup, function()
		if not alive(c) or CombatRules.stunned(c.state, now()) then
			return -- interrupted
		end
		local run = RUN[spec.kind]
		if run then
			(run :: any)(c, spec, aim)
		end
	end)
end

-- Block, dash, flight ---------------------------------------------------------------------------

local function onBlock(c: Combatant, on: any)
	if type(on) ~= "boolean" then
		return
	end
	if on and (c.carrying or c.channel or not CombatRules.setBlocking(c.state, true, now())) then
		return
	end
	if not on then
		c.state.blocking = false
	end
	if on then
		AirBrawl.guard(kit, c)
	end
	c.character:SetAttribute("Blocking", c.state.blocking)
	refreshSpeed(c)
end

local DASH_DIRS = { F = true, B = true, L = true, R = true }
local function onDash(c: Combatant, dir: any)
	if type(dir) ~= "string" or not DASH_DIRS[dir] then
		return
	end
	if (c.channel and not c.channel.free) or AirBrawl.dash(kit, c, dir) then
		return
	end
	if CombatRules.canAct(c.state, now()) and now() >= (if c.character:GetAttribute("Flying") and (dir == "F" or dir == "B") then c.impulseReadyAt - 0.1 else c.state.dashReadyAt) then
		WebLine.dashed(kit, c)
		WebLine.strain(kit, c, WebRules.TIE.tug)
	end
	local t = now()
	local s = c.state
	if c.character:GetAttribute("Flying") and (dir == "F" or dir == "B") then
		-- Impulso: its own cooldown; the client flies the burst, the upkeep speed check allows it
		if not CombatRules.canAct(s, t) or t < c.impulseReadyAt - 0.1 then
			return
		end
		c.impulseReadyAt = t + FLY.impulseCooldown
		c.fastSince = 0
		fx:FireAllClients("Impulse", { who = c.character, pos = c.root.Position, color = c.color })
		return
	end
	if not CombatRules.canAct(s, t) or t < s.dashReadyAt then
		return
	end
	local D = CombatConfig.Dash
	s.dashReadyAt = t + D.cooldown
	s.iframeUntil = t + D.iframes
	s.busyUntil = t + D.duration * 0.7
	s.blocking = false
	c.character:SetAttribute("Blocking", false)
	fx:FireAllClients("Dash", { who = c.character, dir = dir })
end

local function onFly(c: Combatant, on: any)
	if type(on) ~= "boolean" then
		return
	end
	if c.frozen then
		return
	end
	if on and (not c.character:GetAttribute("CanFly") or CombatRules.stunned(c.state, now())) then
		if c.player then
			fx:FireClient(c.player, "Fly", { who = c.character, on = false })
		end
		return
	end
	c.fastSince = 0
	if not on and c.channel and c.channel.kind == "Ride" then
		closeChannel(c, "lost") -- stepped off the car
		return
	end
	setFlying(c, on)
end

local function onCombat(player: Player, action: any, a: any, b: any, d: any)
	if type(action) ~= "string" then
		return
	end
	local limiter = if action == "Fly" then flyLimiter elseif action == "Aim" then aimLimiter elseif action == "Web" then webLimiter else combatLimiter
	if not limiter:allow(player) then
		return
	end
	local c = byPlayer[player]
	if c == nil or c.character ~= player.Character or not alive(c) then
		return
	end
	CombatService.act(c.character, action, a, b, d)
end

local WALKING = { M1 = true, Web = true, Leap = true, Block = true, Dash = true, Fly = true } -- not at the wheel, nor on someone's car

-- Runs one action for a registered character, after the remote's checks (also used by tests and by
-- BotService). Arguments are still validated by each handler.
function CombatService.act(character: Model, action: string, a: any, b: any, d: any)
	local c = combatants[character]
	if c == nil or not alive(c) or ((c.driving or c.lifted) and WALKING[action]) then
		return
	end
	if c.team ~= "Lobby" and c.team ~= "Dummy" and inMatch() and truce() then
		return
	end
	if action == "M1" then
		onM1(c, a, b, d)
	elseif action == "Block" then
		onBlock(c, a)
	elseif action == "Dash" then
		onDash(c, a)
	elseif action == "Web" then
		WebLine.act(kit, c, a, b, d)
	elseif action == "Leap" then
		AirBrawl.leap(kit, c, a)
	elseif action == "Ability" then
		onAbility(c, a, b)
	elseif action == "Release" then
		onRelease(c, a, b)
	elseif action == "Aim" then
		onAim(c, a)
	elseif action == "Fly" then
		onFly(c, a)
	elseif action == "Grab" then
		onGrab(c, a)
	elseif action == "Drive" then
		onDrive(c)
	end
end

-- Upkeep: guard regeneration, speeds, flight speed check ----------------------------------------

-- Everything ready again: cooldowns, charge, cold eyes.
local function refill(c: Combatant)
	table.clear(c.state.cooldowns)
	if c.player then
		for _, slot in { "Q", "E", "R" } do
			c.player:SetAttribute(`Cooldown_{slot}`, 0)
		end
	end
	if c.state.charge < 1 then
		c.state.charge = 1
	end
	publishCharge(c)
	if c.heat then
		c.heat = HeatRules.new()
		c.character:SetAttribute("Heat", 0)
		c.character:SetAttribute("BlindUntil", nil)
		c.character:SetAttribute("OverheatUntil", nil)
	end
end

-- Test menu (DebugService): what this seat gets for free, until the match ends.
function CombatService.setCheats(seat: Instance, own: Cheats?)
	cheats[seat] = own
	for _, c in combatants do
		if c.seat == seat and cheat(c, "free") then
			refill(c)
		end
	end
end

local lastUpkeep = 0
local function upkeep(dt: number)
	lastUpkeep += dt
	if lastUpkeep < 0.25 then
		return
	end
	local elapsed = lastUpkeep
	lastUpkeep = 0
	local t = now()
	for _, c in combatants do
		if alive(c) then
			CombatRules.regenGuard(c.state, t, elapsed)
			if cheat(c, "free") then
				refill(c)
			end
			if c.character:GetAttribute("Flying") then
				local speed = c.root.AssemblyLinearVelocity.Magnitude
				if speed > FLY.maxServerSpeed then
					if c.fastSince == 0 then
						c.fastSince = t
					elseif t - c.fastSince > 1 then
						setFlying(c, false)
					end
				else
					c.fastSince = 0
				end
			end
		end
	end
end

-- Dummies of the training room ------------------------------------------------------------------
-- They are anchored; the server moves the root (the body follows its joints) like a light body:
-- held in front of the attacker during a combo, thrown by finishers with gravity and drag, and back
-- on the stand a few seconds after the last hit.


function CombatService.moveDummy(v: Combatant, p: { vel: Vector3, hold: Vector3?, face: Vector3?, seconds: number, air: boolean })
	local t = now()
	local m = dummyMotion[v] or { vel = Vector3.zero, holdUntil = 0, lastHit = t }
	m.lastHit = t
	m.face = p.face
	if p.hold then
		m.hold = p.hold
		m.holdUntil = t + p.seconds
		m.vel = Vector3.zero
	else
		m.hold = nil
		m.holdUntil = 0
		m.vel = p.vel
	end
	dummyMotion[v] = m
end

local function stepDummies(dt: number)
	local D = CombatConfig.Dummy
	local t = now()
	for c, m in dummyMotion do
		local home = c.home
		if home == nil or c.character.Parent == nil then
			dummyMotion[c] = nil
			continue
		end
		local pos = c.root.Position
		local floorY = home.Position.Y
		local goal: Vector3
		if m.hold and t < m.holdUntil then
			goal = pos:Lerp(Vector3.new(m.hold.X, math.max(m.hold.Y, floorY), m.hold.Z), 1 - math.exp(-dt * 18))
		elseif t - m.lastHit > D.returnAfter then
			goal = pos:Lerp(home.Position, 1 - math.exp(-dt * 4))
			if (goal - home.Position).Magnitude < 0.05 then
				c.root.CFrame = home
				dummyMotion[c] = nil
				continue
			end
		else
			m.vel = Vector3.new(m.vel.X, m.vel.Y - D.gravity * dt, m.vel.Z) * math.exp(-dt * D.drag * (if pos.Y <= floorY + 0.05 then 1.5 else 1))
			goal = pos + m.vel * dt
			if goal.Y < floorY then
				goal = Vector3.new(goal.X, floorY, goal.Z)
				m.vel = Vector3.new(m.vel.X, 0, m.vel.Z)
			end
		end
		local faceAt = if t - m.lastHit > D.returnAfter then goal + home.LookVector else (m.face or goal + home.LookVector)
		local flatFace = Vector3.new(faceAt.X, goal.Y, faceAt.Z)
		c.root.CFrame = if (flatFace - goal).Magnitude > 0.1 then CFrame.lookAt(goal, flatFace) else CFrame.new(goal) * home.Rotation
	end
end

-- Cars ------------------------------------------------------------------------------------------

type Thrown = { by: Combatant, startT: number, untilT: number, last: Vector3, hit: { [Combatant]: boolean } }
local thrown: { [Model]: Thrown } = {}

local function setCarBody(model: Model, held: boolean)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = not held
			p.CanQuery = not held
			p.Massless = held
		end
	end
end

-- Gives a car back to the street physics with `vel`. `armed`: for Car.flySeconds it hurts whoever it
-- meets and breaks the walls on its way.
local function letCar(c: Combatant, model: Model, vel: Vector3?, armed: boolean)
	local chassis = model.PrimaryPart
	if model.Parent == nil or chassis == nil then
		return
	end
	model:SetAttribute("Carried", nil)
	setCarBody(model, false)
	pcall(function()
		chassis:SetNetworkOwner(nil)
	end)
	chassis.AssemblyLinearVelocity = vel or Vector3.zero
	chassis.AssemblyAngularVelocity = if armed then Vector3.new(math.random() * 4 - 2, math.random() * 6 - 3, math.random() * 4 - 2) else Vector3.zero
	if hooks.keepCar then
		hooks.keepCar(model)
	end
	if armed then
		local t = now()
		thrown[model] = { by = c, startT = t, untilT = t + CAR.flySeconds, last = chassis.Position, hit = {} }
		fx:FireAllClients("CarThrow", { who = c.character, car = model })
	end
end

-- Takes the nearest free car within `range` out of the street: weightless, no collisions, the server's.
-- `wanted` (kind, model): only those, if there is one.
local function takeCar(c: Combatant, range: number, wanted: ((string, Model?) -> boolean)?): Model?
	if not inMatch() or hooks.grabCar == nil then
		return nil
	end
	local model = (if wanted then hooks.grabCar(c.root.Position, range, wanted) else nil) or hooks.grabCar(c.root.Position, range) :: Model?
	local chassis = model and model.PrimaryPart
	if model == nil or chassis == nil then
		return nil
	end
	thrown[model] = nil
	model:SetAttribute("Carried", true)
	setCarBody(model, true)
	chassis.AssemblyLinearVelocity = Vector3.zero
	chassis.AssemblyAngularVelocity = Vector3.zero
	return model
end

kit.takeCar = takeCar
kit.letCar = letCar

-- Lets go of the car in the hands: thrown with `vel`, or just dropped (vel nil) in front of the body.
releaseCar = function(c: Combatant, vel: Vector3?)
	local carry = c.carrying
	if carry == nil then
		return
	end
	c.carrying = nil
	if c.character.Parent then
		c.character:SetAttribute("Carrying", nil)
	end
	carry.weld:Destroy()
	local chassis = carry.model.PrimaryPart
	if chassis == nil then
		return
	end
	local look = flat(c.root.CFrame.LookVector)
	local at = c.root.Position + Vector3.new(0, CAR.carryHeight, 0) + look * (if vel then 4 else 6)
	chassis.CFrame = CFrame.lookAt(at, at + Vector3.new(look.Z, 0, -look.X)) -- crosswise, as it was held
	letCar(c, carry.model, vel or look * 8, vel ~= nil)
end

-- Free to use a car: a fighter, not stunned, hitting, blocking or in the middle of an ability.
local function handsFree(c: Combatant): boolean
	return c.team ~= "Lobby" and c.team ~= "Dummy" and c.channel == nil and not c.state.blocking and CombatRules.canAct(c.state, now())
end

local function getIn(c: Combatant): boolean
	if handsFree(c) and inMatch() and hooks.enterCar and hooks.enterCar(c) then
		c.state.busyUntil = math.max(c.state.busyUntil, now() + 0.25)
		refreshSpeed(c)
		return true
	end
	return false
end

local function grabCar(c: Combatant)
	local t = now()
	if c.car == "drive" then
		getIn(c)
		return
	elseif not handsFree(c) then
		return
	end
	if hooks.stealCar then
		hooks.stealCar(c, CAR.grabRange) -- an enemy at the wheel is thrown out first
	end
	local model = takeCar(c, CAR.grabRange)
	local chassis = model and model.PrimaryPart
	if model == nil or chassis == nil then
		return
	end
	pcall(function()
		chassis:SetNetworkOwnershipAuto()
	end)
	local weld = Instance.new("Weld")
	weld.Name = "CarryWeld"
	weld.Part0 = c.root
	weld.Part1 = chassis
	weld.C0 = CFrame.new(0, CAR.carryHeight - (c.character:GetAttribute("CarryDrop") or 0), 0) * CFrame.Angles(0, math.pi / 2, 0)
	weld.Parent = chassis
	c.carrying = { model = model, weld = weld }
	c.character:SetAttribute("Carrying", true)
	c.state.busyUntil = math.max(c.state.busyUntil, t + 0.25)
	fx:FireAllClients("CarGrab", { who = c.character, car = model })
end

onGrab = function(c: Combatant, aim: any)
	if c.driving then
		if hooks.leaveCar then
			hooks.leaveCar(c, "left")
		end
	elseif c.carrying then
		local dir = validUnit(aim) or c.root.CFrame.LookVector
		releaseCar(c, CombatRules.carThrow(dir))
	elseif c.lifted then
		return -- the hands hold on
	elseif c.channel and c.channel.kind == "Ride" then
		if hooks.liftKey then
			hooks.liftKey(c)
		end
	else
		grabCar(c) -- picks it up, or gets in
	end
end

onDrive = function(c: Combatant)
	if c.driving then
		if hooks.leaveCar then
			hooks.leaveCar(c, "left")
		end
	elseif c.lifted then
		if hooks.leaveLift then
			hooks.leaveLift(c, "left")
		end
	elseif not c.carrying and handsFree(c) and not (hooks.acceptLift and hooks.acceptLift(c)) then
		if not getIn(c) and hooks.askLift then
			hooks.askLift(c)
		end
	end
end

-- A building falls on whoever is inside its box: the enemies of the one who brought it down are hit
-- and knocked to the ground.
function CombatService.crush(min: Vector3, max: Vector3, by: Instance?, amount: number)
	local a: Combatant? = nil
	for _, c in combatants do
		if by ~= nil and c.seat == by then
			a = c
		end
	end
	if a == nil then
		return
	end
	for _, v in combatants do
		local p = v.root.Position
		if p.X >= min.X - 3 and p.X <= max.X + 3 and p.Z >= min.Z - 3 and p.Z <= max.Z + 3 and p.Y >= min.Y - 4 and p.Y <= max.Y + 4 then
			CombatService.hit(a, v, {
				amount = amount,
				stun = 1,
				knock = Vector3.new(0, -45, 0),
				guardCost = 100,
				heavy = true,
				ragdoll = true,
				source = "collapse",
			})
		end
	end
end

-- Thrown cars hurt whoever they meet and break the walls on their way.
local function stepThrown(t: number)
	for model, th in thrown do
		local chassis = model.PrimaryPart
		if chassis == nil or model.Parent == nil or t > th.untilT then
			thrown[model] = nil
			continue
		end
		local pos = chassis.Position
		local vel = chassis.AssemblyLinearVelocity
		local speed = vel.Magnitude
		if speed < 12 and t > th.startT + 0.3 then
			thrown[model] = nil
			continue
		end
		if inMatch() and hooks.sweep and speed > 25 then
			hooks.sweep(th.last, pos + vel * SMASH.lookAhead, math.max(CAR.smashRadius, Carve.radiusFor(speed)), CAR.smashPower, th.by.seat)
		end
		th.last = pos
		local push = if speed > 1 then vel.Unit else flat(th.by.root.CFrame.LookVector)
		for _, v in inRadius(pos, CAR.hitRadius, th.by.character) do
			if not th.hit[v] then
				th.hit[v] = true
				CombatService.hit(th.by, v, {
					amount = CAR.damage,
					stun = CAR.stun,
					knock = push * CAR.knock + Vector3.new(0, 30, 0),
					guardCost = CAR.guardCost,
					heavy = true,
					ragdoll = true,
					source = "car",
				})
			end
		end
	end
end

-- Thrown bodies and fast fliers go through glass and panels.
local function stepSmash(t: number)
	if not inMatch() or hooks.sweep == nil then
		for _, c in combatants do
			c.smashFrom = nil
		end
		return
	end
	for _, c in combatants do
		if not alive(c) then
			continue
		end
		if c.driving or c.lifted then
			c.smashFrom = nil -- DriveService looks after what the car breaks, and the pilot opens the way
			continue
		end
		local pos = c.root.Position
		local knocked = (c.character:GetAttribute("KnockUntil") or 0) > t
		local flying = c.character:GetAttribute("Flying") == true
		local motion = dummyMotion[c]
		local vel = if c.home then (if motion then motion.vel else Vector3.zero) else c.root.AssemblyLinearVelocity
		if flying and not knocked and c.flightVel then
			vel = c.flightVel
		end
		local power = CombatRules.smashPower(vel.Magnitude, knocked, flying)
		if power > 0 then
			local from = c.smashFrom or pos
			local by = if knocked and c.lastHitBy then c.lastHitBy else c
			-- the faster the body, the bigger the hole it leaves
			local n = hooks.sweep(from, pos + vel * SMASH.lookAhead, Carve.radiusFor(vel.Magnitude), power, by.seat)
			if n > 0 and knocked and not c.slammed and c.lastHitBy and CombatService.canDamage(c.lastHitBy, c) then
				c.slammed = true
				hurt(c, SMASH.slamDamage, c.lastHitBy.seat or c.lastHitBy)
				fx:FireAllClients("Hit", { victim = c.character, attacker = c.lastHitBy.character, pos = pos, heavy = true, color = c.lastHitBy.color })
			end
		end
		c.smashFrom = pos
	end
end

local lastWorld = 0
local function stepWorld(dt: number)
	lastWorld += dt
	if lastWorld < 0.05 then
		return
	end
	lastWorld = 0
	local t = now()
	stepThrown(t)
	stepSmash(t)
	for _, c in combatants do
		local carry = c.carrying
		if carry and (carry.model.Parent == nil or carry.weld.Parent == nil) then
			c.carrying = nil
			c.character:SetAttribute("Carrying", nil)
		end
	end
end

CombatService.stepWorld = stepWorld -- tests

local function registerDummy(model: Instance)
	if model:IsA("Model") and model:FindFirstChildOfClass("Humanoid") then
		CombatService.register(model, { team = "Dummy", kind = "Dummy", id = model.Name, abilities = {} })
	end
end

-- Hooks set by Main / MatchService so this module does not require them (no require cycle).
function CombatService.setHooks(h: { [string]: any })
	for k, v in h do
		hooks[k] = v
	end
	-- the passive of whoever breaks it (Passives.siege); `by` is a seat
	for _, name in { "impact", "sweep" } do
		local run = h[name]
		if run then
			hooks[name] = function(a: any, b: any, c: any, d: any, by: any)
				local power, radius = if name == "impact" then c else d, if name == "impact" then b else c
				local seat = if name == "impact" then d else by
				if seat then
					for _, who in combatants do
						if who.seat == seat then
							power, radius = Passives.siege(who.passive, power, radius)
							break
						end
					end
				end
				return if name == "impact" then run(a, radius, power, seat) else run(a, b, radius, power, seat)
			end
		end
	end
end

-- Ends a match cleanly: everyone stops flying, blocking and loses the charge.
function CombatService.resetAll()
	table.clear(cheats)
	table.clear(pending)
	ColoradoKit.reset()
	VariantKit.reset()
	for _, c in combatants do
		closeChannel(c, "reset")
		thaw(c, "reset")
		c.freezeReady = 0
		c.evade = nil
		c.character:SetAttribute("DodgeUntil", nil)
		c.character:SetAttribute("Clinging", nil)
		WebLine.reset(kit, c)
		if c.carrying then
			releaseCar(c, nil)
		end
		if c.driving and hooks.leaveCar then
			hooks.leaveCar(c, "reset")
		end
		if c.lifted and hooks.leaveLift then
			hooks.leaveLift(c, "reset")
		end
		if c.heat then
			c.heat = HeatRules.new()
			c.character:SetAttribute("BlindUntil", nil)
			c.character:SetAttribute("OverheatUntil", nil)
			c.character:SetAttribute("Channel", nil)
		end
		c.state = CombatRules.newState()
		AirBrawl.forget(c)
		c.memo = Passives.new()
		publishMomentum(c)
		publishCharge(c)
		if c.character.Parent then
			setFlying(c, false)
			c.character:SetAttribute("Blocking", false)
		end
	end
end

-- One server frame of everything that lasts: channels, shots in flight, heat.
function CombatService.stepAbilities(dt: number)
	local t = now()
	for _, c in combatants do
		if c.frozen and t >= c.frozen.untilT then
			thaw(c, "done")
		end
	end
	for _, c in combatants do
		if c.passive == "momentum" then
			Passives.rest(c.passive, c.memo, t, dt)
			publishMomentum(c)
		end
	end
	stepPending()
	stepChannels(dt)
	AirBrawl.step(kit)
	Projectiles.step(kit, dt)
	LaserKit.step(kit, dt)
	MagnetKit.step(kit, dt)
	ColoradoKit.step(kit, dt)
	WebLine.step(kit, dt)
end

-- What the service needs before anyone is registered. Tests pass their own `events` (with FireAllClients
-- and FireClient) and `time`.
function CombatService.prepare(events: any, time: (() -> number)?)
	fx = events
	clock = time
	effectsFolder = Workspace:FindFirstChild("CombatEffects") :: Folder
	if effectsFolder == nil then
		effectsFolder = Instance.new("Folder")
		effectsFolder.Name = "CombatEffects"
		effectsFolder.Parent = Workspace
	end
end

function CombatService.start()
	local remote = Net.get("CombatFx")
	CombatService.prepare({
		FireAllClients = function(_, kind: string, payload: any)
			remote:FireAllClients(kind, payload)
			if hooks.seen then
				hooks.seen(kind, payload)
			end
		end,
		FireClient = function(_, player: Player, kind: string, payload: any)
			remote:FireClient(player, kind, payload)
		end,
	})
	Net.get("Combat").OnServerEvent:Connect(onCombat)
	Players.PlayerRemoving:Connect(function(player)
		combatLimiter:forget(player)
		flyLimiter:forget(player)
		aimLimiter:forget(player)
		webLimiter:forget(player)
		local c = byPlayer[player]
		if c then
			unregister(c.character)
		end
	end)
	RunService.Heartbeat:Connect(upkeep)
	RunService.Heartbeat:Connect(CombatService.stepAbilities)
	RunService.Heartbeat:Connect(stepDummies)
	RunService.Heartbeat:Connect(stepWorld)
	local lobby = Workspace:FindFirstChild("Lobby")
	local dummies = lobby and lobby:FindFirstChild("Dummies", true)
	if dummies then
		for _, d in dummies:GetChildren() do
			registerDummy(d)
		end
		dummies.ChildAdded:Connect(function(d)
			task.defer(registerDummy, d)
		end)
	end
end

return CombatService

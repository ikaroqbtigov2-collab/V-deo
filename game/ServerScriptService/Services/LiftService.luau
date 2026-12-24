--!strict
-- The lift, server side. A hero who flies standing on a real car (Ímã's Montaria de Aço) offers a hand to an ally who
-- does not fly; the ally accepts, is pulled up (from up to LiftConfig.OfferRange away) and flies along, holding on, free
-- to shoot. The hand stays out until it is taken. The ally may also ask first: then the pilot's key takes them at once.
--
-- While they ride, the passenger's root is welded to the pilot's: massless and without collisions, so the pilot's own
-- machine flies both (FlightController) and nothing pulls on the flight. The bodies on screen come from LiftPose.
--
-- The channel "Ride" of the pilot is the ride itself: when it closes (a stun, the car thrown or lost), the passenger is
-- off (endLift). It has no time limit.
--
-- Attributes. Pilot: LiftMode ("offer" | "mate"), RideCar (set by MagnetKit). Passenger: Lifted. Both: LiftWith (the
-- other's name), LiftAt (server time of the offer, or of the acceptance), LiftSide (1 right, -1 left), LiftRun (seconds
-- of the run to the car), LiftOff (server time the leap began); passenger: LiftFrom (their root in the pilot's
-- root space when they accepted), LiftEnd (when they came off). Events (CombatFx): LiftExit to the passenger,
-- LiftOffer and LiftAsk to everyone.
-- CombatService calls in through its hooks (liftKey, acceptLift, askLift, leaveLift, endLift).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LiftConfig = require(Shared:WaitForChild("Config"):WaitForChild("LiftConfig"))
local LiftPose = require(Shared:WaitForChild("Combat"):WaitForChild("LiftPose"))
local LiftRules = require(Shared:WaitForChild("Combat"):WaitForChild("LiftRules"))
local CombatRules = require(Shared:WaitForChild("Combat"):WaitForChild("CombatRules"))
local Teams = require(Shared:WaitForChild("Combat"):WaitForChild("Teams"))
local CombatService = require(script.Parent:WaitForChild("CombatService"))

local LiftService = {}

type Combatant = CombatService.Combatant
type Offer = { since: number, side: number }
type Lift = {
	pilot: Combatant,
	mate: Combatant,
	weld: Weld,
	since: number,
	run: number,
	side: number,
	from: CFrame,
	off: number?, -- when the leap began
	parts: { [BasePart]: { massless: boolean, collide: boolean } },
}

local CHECK_EVERY = 0.05
local LEAP_ROOM = Vector3.new(2.4, 4, 2.4)

local offers: { [Combatant]: Offer } = {}
local asks: { [Combatant]: number } = {} -- when they asked, by who asked
local lifts: { [Combatant]: Lift } = {} -- by passenger
local readyAt: { [Combatant]: number } = setmetatable({}, { __mode = "k" }) :: any
local fx: any = nil
local clock: (() -> number)? = nil

local function now(): number
	return if clock then clock() else Workspace:GetServerTimeNow()
end

local function alive(c: Combatant): boolean
	return c.character.Parent ~= nil and c.humanoid.Health > 0
end

-- Can this one carry somebody right now?
local function flies(c: Combatant): boolean
	local ride = c.channel
	return alive(c) and ride ~= nil and ride.kind == "Ride" and ride.car ~= nil and c.character:GetAttribute("Flying") == true
end

-- May this one be carried by `pilot`? Friends who are on foot with their hands free.
local function carriable(pilot: Combatant, c: Combatant): boolean
	return c ~= pilot
		and alive(c)
		and c.team ~= "Lobby"
		and c.kind == "Hero"
		and Teams.friends(pilot, c)
		and c.channel == nil
		and c.carrying == nil
		and c.driving == nil
		and c.lifted == nil
		and c.mate == nil
		and not c.state.blocking
		and CombatRules.canAct(c.state, now())
		and c.character:GetAttribute("CanFly") ~= true
		and now() >= (readyAt[c] or 0)
end

-- Can `pilot` pull `mate` up from where both are now?
local function reaches(pilot: Combatant, mate: Combatant): boolean
	if not LiftRules.inReach(pilot.root.Position, mate.root.Position, LiftConfig.OfferRange) or pilot.root.AssemblyLinearVelocity.Magnitude > LiftConfig.SlowTo then
		return false
	end
	local ignore: { Instance } = {}
	for _, v in CombatService.everyone() do
		table.insert(ignore, v.character)
	end
	local ride = pilot.channel
	if ride and ride.car then
		table.insert(ignore, ride.car)
	end
	local dynamic = Workspace:FindFirstChild("CityDynamic")
	if dynamic then
		table.insert(ignore, dynamic)
	end
	return LiftRules.clear(pilot.root.Position, mate.root.Position, ignore)
end

-- The closest ally `pilot` could take, `range` studs away at most.
local function nearestMate(pilot: Combatant, range: number): Combatant?
	local best, bestDist = nil :: Combatant?, range
	for _, c in CombatService.everyone() do
		if carriable(pilot, c) then
			local d = (c.root.Position - pilot.root.Position).Magnitude
			if d < bestDist then
				best, bestDist = c, d
			end
		end
	end
	return best
end

-- Whoever asked for a lift a moment ago and can be reached.
local function asking(pilot: Combatant): Combatant?
	local t = now()
	for c, at in asks do
		if t <= at + LiftConfig.AskSeconds and carriable(pilot, c) and reaches(pilot, c) then
			return c
		end
	end
	return nil
end

function LiftService.of(c: Combatant): Lift?
	return lifts[c]
end

function LiftService.offering(c: Combatant): boolean
	return offers[c] ~= nil
end

-- Offering ------------------------------------------------------------------------------------------

local function mark(c: Combatant, values: { [string]: any })
	if c.character.Parent then
		for name, value in values do
			c.character:SetAttribute(name, value)
		end
	end
end

local function clearOffer(pilot: Combatant)
	if offers[pilot] then
		offers[pilot] = nil
		mark(pilot, { LiftMode = "" })
	end
end

local takeUp: (pilot: Combatant, mate: Combatant) -> ()

function LiftService.offer(pilot: Combatant): boolean
	local t = now()
	if offers[pilot] or pilot.mate or not flies(pilot) or t < (readyAt[pilot] or 0) then
		return false
	end
	local waiting = asking(pilot)
	if waiting then
		takeUp(pilot, waiting)
		return true
	end
	local mate = nearestMate(pilot, LiftConfig.NearRange)
	if mate == nil then
		return false
	end
	local side = LiftRules.side(pilot.root.CFrame, mate.root.Position)
	offers[pilot] = { since = t, side = side }
	mark(pilot, { LiftWith = mate.character.Name, LiftAt = t, LiftSide = side, LiftRun = 0, LiftOff = 0, LiftMode = "offer" })
	fx:FireAllClients("LiftOffer", { pilot = pilot.character, to = mate.character })
	return true
end

-- Getting on ----------------------------------------------------------------------------------------

local function fasten(l: Lift)
	local weld = Instance.new("Weld")
	weld.Name = "LiftWeld"
	weld.Part0 = l.pilot.root
	weld.Part1 = l.mate.root
	weld.C0 = LiftPose.seat(l.side)
	weld.Parent = l.mate.root
	l.weld = weld
end

function LiftService.accept(mate: Combatant): boolean
	local pilot: Combatant? = nil
	local best = math.huge
	for p in offers do
		local d = (p.root.Position - mate.root.Position).Magnitude
		if
			d < best
			and flies(p)
			and carriable(p, mate)
			and reaches(p, mate)
		then
			pilot, best = p, d
		end
	end
	if pilot == nil then
		return false
	end
	takeUp(pilot, mate)
	return true
end

takeUp = function(pilot: Combatant, mate: Combatant)
	local t = now()
	clearOffer(pilot)
	asks[mate] = nil
	local side = LiftRules.side(pilot.root.CFrame, mate.root.Position)
	local from = pilot.root.CFrame:ToObjectSpace(mate.root.CFrame)
	local run = LiftRules.runSeconds((from.Position - LiftPose.foot(side)).Magnitude)
	local parts: { [BasePart]: { massless: boolean, collide: boolean } } = {}
	for _, p in mate.character:GetDescendants() do
		if p:IsA("BasePart") then
			parts[p] = { massless = p.Massless, collide = p.CanCollide }
			p.Massless = true -- the pilot's root carries the assembly
			p.CanCollide = false
		end
	end
	mate.root.AssemblyLinearVelocity = Vector3.zero
	mate.root.CFrame = pilot.root.CFrame * LiftPose.seat(side)
	local l = { pilot = pilot, mate = mate, since = t, run = run, side = side, from = from, off = nil, parts = parts } :: any
	fasten(l)
	pcall(function()
		pilot.root:SetNetworkOwner(pilot.player) -- one machine moves both
	end)
	mate.humanoid.PlatformStand = true -- on every machine: nobody's legs work against the weld
	lifts[mate] = l
	mate.lifted, pilot.mate = pilot, mate
	mate.liftReady = t + run + LiftPose.BOARD
	mark(mate, {
		LiftWith = pilot.character.Name, LiftAt = t, LiftSide = side, LiftRun = run, LiftOff = 0, LiftFrom = from, LiftEnd = 0, Lifted = true,
	})
	mark(pilot, { LiftWith = mate.character.Name, LiftAt = t, LiftSide = side, LiftRun = run, LiftOff = 0, LiftMode = "mate" })
	fx:FireAllClients("LiftOn", { pilot = pilot.character, mate = mate.character })
end

-- The ally's key with no hand out: the pilots around hear of it, and the first one who holds a hand out takes them.
function LiftService.ask(mate: Combatant): boolean
	local t = now()
	if t < (asks[mate] or -math.huge) + LiftConfig.AskAgain then
		return false
	end
	local pilot: Combatant? = nil
	local best = LiftConfig.AskRange
	for _, p in CombatService.everyone() do
		local d = (p.root.Position - mate.root.Position).Magnitude
		if d < best and p.mate == nil and flies(p) and carriable(p, mate) then
			pilot, best = p, d
		end
	end
	if pilot == nil then
		return false
	end
	asks[mate] = t
	fx:FireAllClients("LiftAsk", { pilot = pilot.character, from = mate.character })
	return true
end

-- Getting off ---------------------------------------------------------------------------------------

-- Is there room for a body at `at`? (nothing solid that is not a person or the pilot's car)
local function room(l: Lift, at: Vector3): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { l.mate.character, l.pilot.character }
	local ride = l.pilot.channel
	if ride and ride.car then
		table.insert(ignore, ride.car)
	end
	params.FilterDescendantsInstances = ignore
	for _, p in Workspace:GetPartBoundsInBox(CFrame.new(at), LEAP_ROOM, params) do
		if p.CanCollide then
			return false
		end
	end
	return true
end

-- Puts the passenger down at once. why: "leap" (the hop ended) | "eject" (on the eye beams) | "throw" (the car is about
-- to fly) | "hit" | "lost" | "down" | "reset"
local function release(l: Lift, why: string)
	local pilot, mate = l.pilot, l.mate
	local t = now()
	lifts[mate] = nil
	mate.lifted, pilot.mate = nil, nil
	readyAt[mate], readyAt[pilot] = t + LiftConfig.Cooldown, t + LiftConfig.Cooldown
	local base = pilot.root.CFrame
	local seat = base * LiftPose.seat(l.side)
	local place = base * (if why == "leap" then LiftPose.leap(l.side) else LiftPose.place(t - l.since, l.run, nil, l.from, l.side))
	if not room(l, place.Position) then
		place = seat -- against a wall: the car has just been here, so there is room
	end
	local look = Vector3.new(place.LookVector.X, 0, place.LookVector.Z)
	local spot = CFrame.lookAt(place.Position, place.Position + (if look.Magnitude > 0.1 then look else Vector3.zAxis))
	local out = (base.RightVector * Vector3.new(1, 0, 1)) * l.side
	local velocity = pilot.root.AssemblyLinearVelocity * LiftConfig.Keep
	if why == "eject" then
		velocity += Vector3.new(0, LiftConfig.EjectUp, 0)
	elseif why ~= "hit" and why ~= "down" then
		velocity += out * LiftConfig.LeapOut + Vector3.new(0, LiftConfig.LeapUp, 0)
	end
	l.weld:Destroy()
	for p, was in l.parts do
		if p.Parent then
			p.Massless, p.CanCollide = was.massless, was.collide
		end
	end
	mark(pilot, { LiftMode = "", LiftOff = if why == "leap" then l.off or t else 0, LiftEnd = if why == "leap" then t else 0 })
	mark(mate, { Lifted = false, LiftEnd = if why == "hit" or why == "down" then 0 else t })
	if not alive(mate) then
		return
	end
	mate.humanoid.PlatformStand = false
	mate.root.CFrame = spot
	mate.root.AssemblyAngularVelocity = Vector3.zero
	mate.root.AssemblyLinearVelocity = velocity
	pcall(function()
		mate.root:SetNetworkOwner(mate.player)
	end)
	if mate.player then
		fx:FireClient(mate.player, "LiftExit", { at = spot, vel = velocity }) -- their machine moves the character again
	end
end

-- The passenger's own key, or something that takes them off. "left" = a sign, a step to the edge and a leap.
function LiftService.leave(mate: Combatant, why: string): boolean
	local l = lifts[mate]
	if l == nil then
		return false
	end
	if why ~= "left" then
		release(l, why)
		return true
	end
	local t = now()
	if l.off or t < l.since + l.run + LiftPose.BOARD + LiftConfig.Settle then
		return false
	end
	l.off = t
	mate.liftReady = math.huge -- both hands and feet are busy
	mark(mate, { LiftOff = t })
	mark(l.pilot, { LiftOff = t })
	return true
end

-- The pilot's key: offer, take the offer back, or let the passenger off.
function LiftService.key(pilot: Combatant)
	if pilot.mate then
		LiftService.leave(pilot.mate, "left")
	elseif offers[pilot] then
		clearOffer(pilot)
		readyAt[pilot] = now() + 0.3
	else
		LiftService.offer(pilot)
	end
end

-- The pilot's ride is over.
function LiftService.finish(pilot: Combatant, why: string)
	clearOffer(pilot)
	if pilot.mate then
		LiftService.leave(pilot.mate, why)
	end
end

-- One look at every offer and every pair.
function LiftService.check()
	local t = now()
	for pilot, o in offers do
		if not flies(pilot) then
			clearOffer(pilot)
		elseif t > o.since + LiftPose.OFFER then
			local waiting = asking(pilot) -- asked before, and now close enough
			if waiting then
				takeUp(pilot, waiting)
			end
		end
	end
	for c, at in asks do
		if t > at + LiftConfig.AskSeconds or not alive(c) then
			asks[c] = nil
		end
	end
	for mate, l in lifts do
		if not alive(mate) then
			release(l, "down")
		elseif not flies(l.pilot) then
			release(l, "lost")
		elseif l.off and t >= l.off + LiftPose.HOP then
			release(l, "leap")
		elseif l.weld.Parent == nil or l.weld.Part0 ~= l.pilot.root or l.weld.Part1 ~= mate.root then
			l.weld:Destroy() -- whatever undid it, they keep holding on
			fasten(l)
		end
	end
end

-- Hooks this service needs; tests bring their own events and time.
function LiftService.prepare(events: any, time: (() -> number)?)
	fx, clock = events, time
	CombatService.setHooks({
		liftKey = LiftService.key,
		acceptLift = LiftService.accept,
		askLift = LiftService.ask,
		leaveLift = LiftService.leave,
		endLift = LiftService.finish,
	})
end

function LiftService.start()
	local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
	LiftService.prepare(Net.get("CombatFx"))
	local waited = 0
	RunService.Heartbeat:Connect(function(dt: number)
		waited += dt
		if waited >= CHECK_EVERY then
			waited = 0
			LiftService.check()
		end
	end)
end

return LiftService

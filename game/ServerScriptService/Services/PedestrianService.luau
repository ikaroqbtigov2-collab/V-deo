--!strict
-- What happens to the people on the street, decided once for everybody. Where they walk needs no server (PedRules);
-- this service only decides who runs away and who a variant strikes down, and tells every player (remote PedEvent):
--   "All"   (states, extras)   to whoever arrives; also after a match, empty
--   "State" (list)             PedRules.pack of the people who just changed
--   "Extra" (id, extra)        a driver thrown out of their car, or a civilian thrown off a rooftop
-- Only variants hurt people. PedHits reads the zones out of the same CombatFx events the clients draw, and flying low
-- or driving over somebody does it too. No client asks for anything here, so there is nothing to forge.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local City = Shared:WaitForChild("City")
local CityConfig = require(Shared:WaitForChild("Config"):WaitForChild("CityConfig"))
local CityLayout = require(City:WaitForChild("CityLayout"))
local PedHits = require(City:WaitForChild("PedHits"))
local PedKit = require(City:WaitForChild("PedKit"))
local PedRules = require(City:WaitForChild("PedRules"))
local DriveRules = require(City:WaitForChild("DriveRules"))
local VehicleKit = require(City:WaitForChild("VehicleKit"))
local DrivePose = require(Shared:WaitForChild("Combat"):WaitForChild("DrivePose"))
local Teams = require(Shared:WaitForChild("Combat"):WaitForChild("Teams"))
local RateLimiter = require(Shared:WaitForChild("Util"):WaitForChild("RateLimiter"))

local CFG = CityConfig.Pedestrians
local SWEEP = 1 / 15 -- seconds between two looks at the variants that fly low or drive
local SCAN = 0.3 -- and at who should run
local MAX_STRIKES = 40

local PedestrianService = {}

type Strike = { zone: PedHits.Zone, who: Model, from: number, to: number }
type Civilian = { pos: Vector3, look: PedKit.Look }

type Hooks = {
	send: (kind: string, a: any, b: any) -> (),
	fighters: () -> { [Model]: any }, -- everyone who fights, by character
	civilians: ((at: Vector3, radius: number) -> { Civilian })?, -- RescueService: takes the ones it hits off their rooftop
}
local hooks: Hooks = {
	send = function() end,
	fighters = function()
		return {}
	end,
}

local states: { [number]: PedRules.State } = {}
local extras: { [number]: PedRules.Extra } = {}
local nextExtra = PedRules.EXTRAS
local strikes: { Strike } = {}
local changed: { [number]: boolean } = {}
local clock: () -> number = function()
	return Workspace:GetServerTimeNow()
end

local function set(id: number, st: PedRules.State?): boolean
	if st == nil then
		return false
	end
	states[id] = st
	changed[id] = true
	return true
end

-- Running away ------------------------------------------------------------------------------------------

function PedestrianService.panic(pos: Vector3, radius: number)
	local now = clock()
	PedRules.each(states, pos, radius, now, function(id)
		set(id, PedRules.flee(id, states[id], now, pos))
	end)
end

-- Struck down ---------------------------------------------------------------------------------------------

local solid = RaycastParams.new()
solid.FilterType = Enum.RaycastFilterType.Include

-- How far a body thrown from `pos` gets (1 = the whole way) and how much lower the ground is there.
function PedestrianService.landing(pos: Vector3, push: Vector3, power: number): (number, number)
	local city = Workspace:FindFirstChild("City")
	if city == nil then
		return power, 0
	end
	solid.FilterDescendantsInstances = { city }
	local far = power
	local wall = Workspace:Raycast(pos, push * (PedKit.REACH * power + 2), solid)
	if wall then
		far = math.max(wall.Distance - 2.4, 0) / PedKit.REACH
	end
	local over = pos + push * PedKit.REACH * far
	local floor = Workspace:Raycast(over, Vector3.new(0, -600, 0), solid)
	return far, if floor then pos.Y - PedKit.FEET - floor.Position.Y else 0
end

local function addExtra(extra: PedRules.Extra)
	nextExtra += 1
	extras[nextExtra] = extra
	hooks.send("Extra", nextExtra, extra)
end

function PedestrianService.strike(id: number, push: Vector3, power: number): boolean
	local now = clock()
	local pos = PedRules.where(id, states[id], now)
	local far, drop = PedestrianService.landing(pos, push, power)
	return set(id, PedRules.fall(id, states[id], now, push, far, drop))
end

-- Everybody in a ball around `at`: the street, the drivers on the run and the civilians on a rooftop. With `from`, the
-- ball comes from there.
function PedestrianService.sweep(at: Vector3, radius: number, look: Vector3, burst: boolean, power: number, from: Vector3?): number
	local now = clock()
	local start = from or at
	local way = at - start
	local function reached(pos: Vector3): boolean
		local k = if way.Magnitude > 0.01 then math.clamp((pos - start):Dot(way) / way:Dot(way), 0, 1) else 0
		return (pos - start - way * k).Magnitude <= radius
	end
	local hit: { [number]: Vector3 } = {}
	if math.min(at.Y, start.Y) - radius < CityLayout.SIDEWALK_TOP + PedKit.FEET then -- a fight in the air is far from the street
		PedRules.each(states, start + way / 2, radius + way.Magnitude / 2, now, function(id, pos, mode)
			if mode ~= "down" and mode ~= "gone" and reached(pos) then
				hit[id] = pos
			end
		end)
	end
	local n = 0
	for id, pos in hit do
		n += if PedestrianService.strike(id, PedHits.push(pos, at, look, burst), power) then 1 else 0
	end
	local function throw(extra: PedRules.Extra, pos: Vector3)
		local push = PedHits.push(pos, at, look, burst)
		local far, drop = PedestrianService.landing(pos, push, power)
		extra.down = { at = now, x = push.X, z = push.Z, far = far, drop = drop, pos = pos }
		n += 1
	end
	for id, extra in extras do
		local pos, _, mode = PedRules.extraWhere(extra, now)
		if (mode == "run" or mode == "pull") and reached(pos) then
			throw(extra, pos)
			hooks.send("Extra", id, extra)
		end
	end
	if hooks.civilians then
		for _, civ in hooks.civilians(at, radius) do
			local extra: PedRules.Extra = { look = civ.look, at = now, points = { civ.pos }, down = nil }
			throw(extra, civ.pos)
			addExtra(extra)
		end
	end
	if n > 0 then
		PedestrianService.panic(at, radius + 40)
	end
	return n
end

-- One of CombatService's effects: remembers the zone of a variant's attack.
function PedestrianService.onFx(kind: string, payload: any)
	local who = type(payload) == "table" and payload.who
	if typeof(who) ~= "Instance" or not who:IsA("Model") or Teams.of(who) ~= "Variant" then
		return
	end
	local zone = PedHits.zone(kind, payload)
	if zone and #strikes < MAX_STRIKES then
		local t = clock() + zone.after
		table.insert(strikes, { zone = zone, who = who, from = t, to = t + zone.seconds })
	end
end

local function rootOf(model: Model): BasePart?
	return model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function land(now: number)
	for i = #strikes, 1, -1 do
		local s = strikes[i]
		if now < s.from then
			continue
		end
		local z = s.zone
		local root = rootOf(s.who)
		local look = if root then root.CFrame.LookVector else Vector3.zAxis
		local at: Vector3? = z.at
		if z.car then
			local body = z.car.PrimaryPart
			at = if body and body.AssemblyLinearVelocity.Magnitude > 25 then body.Position else nil
			look = if body then body.AssemblyLinearVelocity else look
		elseif at == nil and root and z.offset then
			local flat = Vector3.new(look.X, 0, look.Z)
			at = (CFrame.lookAt(root.Position, root.Position + (if flat.Magnitude > 0.01 then flat else Vector3.zAxis)) * CFrame.new(z.offset)).Position
		end
		if at then
			PedestrianService.sweep(at, z.radius, look, z.burst, if z.burst then 1.25 else 1)
		end
		if now >= s.to then
			table.remove(strikes, i)
		end
	end
end

-- Variants that fly low or drive over people. The way since the last look counts, so that speed does not skip anybody.
local function ram(character: Model, root: BasePart)
	local v = root.AssemblyLinearVelocity
	local driving, kind = character:GetAttribute("Driving") == true, character:GetAttribute("CarKind")
	local big = driving and type(kind) == "string" and not VehicleKit.voxel(kind)
	local radius = PedHits.ram(v, character:GetAttribute("Flying") == true, driving, big)
	if radius <= 0 then
		return
	end
	local at = root.Position
	if big then -- the end of it that goes first: the driver sits far from the middle
		local ahead = if v:Dot(root.CFrame.LookVector) >= 0 then 1 else -1
		local half = (VehicleKit.Specs[kind] or VehicleKit.Specs.car).size.Z / 2
		at = (root.CFrame * DrivePose.of(kind).SEAT:Inverse() * CFrame.new(0, 0, -ahead * (half - 3))).Position
	end
	PedestrianService.sweep(at, radius, v, false, math.clamp(v.Magnitude / 60, 0.7, 1.5), at - v * SWEEP)
end

-- The driver of a car somebody took -------------------------------------------------------------------------

-- `side`: the door they are thrown out of, -1 left, 1 right. `pulled`: by a thief at that door.
function PedestrianService.driverOut(vehicleId: string, car: CFrame, side: number, pulled: boolean?, kind: string?)
	addExtra(PedRules.driver(PedKit.lookOf(vehicleId), car, side, clock(), pulled, kind))
end

-- TrafficService: a car left its lane. The service that asked for it decides the thief's door right after.
function PedestrianService.carTaken(model: Model)
	task.defer(function()
		local at, id = model:GetAttribute("DriverAt"), model:GetAttribute("VehicleId")
		if typeof(at) == "CFrame" and type(id) == "string" then
			local kind = model:GetAttribute("Kind")
			if model:GetAttribute("DoorOut") == "steal" then -- the thief is at their door, and the car stands still
				PedestrianService.driverOut(id, model:GetPivot(), DrivePose.of(kind).SIDE, true, kind)
				return
			end
			PedestrianService.driverOut(id, at, DriveRules.wayOut(kind, model:GetAttribute("Driven"), model:GetAttribute("DoorSide")), nil, kind)
		end
	end)
end

-- Every frame -------------------------------------------------------------------------------------------------

local function flush()
	if next(changed) == nil then
		return
	end
	local list: { number } = {}
	for id in changed do
		if states[id] then
			PedRules.pack(id, states[id], list)
		end
	end
	table.clear(changed)
	hooks.send("State", list, nil)
end

-- A fast car somebody drives: people in its way run, whoever is at the wheel.
local function clearTheRoad(character: Model, root: BasePart)
	local v = root.AssemblyLinearVelocity
	local flat = Vector3.new(v.X, 0, v.Z)
	if character:GetAttribute("Driving") == true and flat.Magnitude > 18 then
		PedestrianService.panic(root.Position + flat * 0.45, 14 + flat.Magnitude * 0.3)
	end
end

-- Somebody else takes the place of whoever is gone, out of everybody's sight.
local function replace(now: number, eyes: { Vector3 })
	for id, st in states do
		if st.kind == "down" and now - st.at > CFG.BackSeconds then
			local new = PedRules.replace(st, now)
			local pos = PedRules.where(id, new, now)
			local seen = false
			for _, eye in eyes do
				seen = seen or (eye - pos).Magnitude < CFG.BackRange
			end
			if not seen then
				set(id, new)
			end
		end
	end
	for id, extra in extras do
		if now > PedRules.extraEnd(extra) + 1 then
			extras[id] = nil
		end
	end
end

local nextSweep, nextScan, nextReplace = 0, 0, 0
function PedestrianService.step(now: number)
	if #strikes > 0 then
		land(now)
	end
	if now >= nextSweep then
		nextSweep = now + SWEEP
		local scan = now >= nextScan
		if scan then
			nextScan = now + SCAN
		end
		local eyes = {}
		for character in hooks.fighters() do
			local root = rootOf(character)
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if root and humanoid and humanoid.Health > 0 and character.Parent then
				table.insert(eyes, root.Position)
				local variant = Teams.of(character) == "Variant"
				if variant then
					ram(character, root)
				end
				if scan and root.Position.Y < CFG.FleeRadius then
					if variant then
						PedestrianService.panic(root.Position, CFG.FleeRadius)
					end
					clearTheRoad(character, root)
				end
			end
		end
		if now >= nextReplace then
			nextReplace = now + 2
			replace(now, eyes)
		end
	end
	flush()
end

function PedestrianService.reset()
	table.clear(states)
	table.clear(extras)
	table.clear(strikes)
	table.clear(changed)
	hooks.send("All", {}, {})
end

-- Everything a player who arrives has to know.
function PedestrianService.snapshot(): ({ number }, { { id: number, extra: PedRules.Extra } })
	local list: { number } = {}
	for id, st in states do
		PedRules.pack(id, st, list)
	end
	local others = {}
	for id, extra in extras do
		table.insert(others, { id = id, extra = extra })
	end
	return list, others
end

-- The other services it talks to (start() wires them; tests pass their own, and their own clock).
function PedestrianService.connect(h: Hooks, time: (() -> number)?)
	hooks = h
	clock = time or clock
end

function PedestrianService.start()
	local Services = script.Parent
	local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
	local CombatService = require(Services:WaitForChild("CombatService")) :: any
	local MatchService = require(Services:WaitForChild("MatchService")) :: any
	local RescueService = require(Services:WaitForChild("RescueService")) :: any
	local TrafficService = require(Services:WaitForChild("TrafficService")) :: any
	local remote = Net.get("PedEvent")
	PedestrianService.connect({
		send = function(kind: string, a: any, b: any)
			remote:FireAllClients(kind, a, b)
		end,
		fighters = CombatService.everyone,
		civilians = RescueService.strike,
	})
	CombatService.setHooks({ seen = PedestrianService.onFx })
	TrafficService.onTaken(PedestrianService.carTaken)
	MatchService.onPhase(function(phase: string)
		if phase == "Cleanup" then
			PedestrianService.reset()
		end
	end)
	local limiter = RateLimiter.new(2, 0.5)
	Net.get("ClientReady").OnServerEvent:Connect(function(player: Player)
		if limiter:allow(player) then
			remote:FireClient(player, "All", PedestrianService.snapshot())
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		limiter:forget(player)
	end)
	RunService.Heartbeat:Connect(function()
		PedestrianService.step(clock())
	end)
end

return PedestrianService

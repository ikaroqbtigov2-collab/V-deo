--!strict
-- What happens to the people on the street, decided once for everybody. Their routine needs no server (PedRules). This
-- service sees what there is to be afraid of, asks PedMind what each person does about it, strikes them down, and tells
-- every player (remote PedEvent):
--   "All"   (states, extras)   to whoever arrives; also after a match, empty
--   "State" (buffer)           PedRules.pack of the people who just changed their mind
--   "Extra" (id, extra)        a driver thrown out of their car, or a civilian thrown off a rooftop
-- Only variants hurt people. PedHits reads the zones out of the same CombatFx events the clients draw, and flying low
-- or driving over somebody does it too. No client asks for anything here, so there is nothing to forge.
--
-- For whatever comes next (rescues, ambulances...): hurt() lists everybody with broken bones, injury(id) tells one,
-- heal(id) mends them, and onHurt(fn) is told at once.

local CollectionService = game:GetService("CollectionService")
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
local PedPaths = require(City:WaitForChild("PedPaths"))
local PedRules = require(City:WaitForChild("PedRules"))
local DriveRules = require(City:WaitForChild("DriveRules"))
local VehicleKit = require(City:WaitForChild("VehicleKit"))
local DrivePose = require(Shared:WaitForChild("Combat"):WaitForChild("DrivePose"))
local Teams = require(Shared:WaitForChild("Combat"):WaitForChild("Teams"))
local PedMind = require(script.Parent.Parent:WaitForChild("Rules"):WaitForChild("PedMind"))
local RateLimiter = require(Shared:WaitForChild("Util"):WaitForChild("RateLimiter"))

local CFG = CityConfig.Pedestrians
local SWEEP = 1 / 15 -- seconds between two looks at the variants that fly low or drive
local SCAN = 0.1 -- and at who sees one danger (they take turns)
local MAX_STRIKES = 40
local MAX_SCARES = 5 -- people who decide where to run in one frame
local MAX_THOUGHTS = 14 -- people who think again in one frame
local FLAT = Vector3.new(1, 0, 1)

local PedestrianService = {}

type Strike = { zone: PedHits.Zone, who: Model, from: number, to: number }
type Civilian = { pos: Vector3, look: PedKit.Look }

type Hooks = {
	send: (kind: string, a: any, b: any) -> (),
	fighters: () -> { [Model]: any }, -- everyone who fights, by character
	civilians: ((at: Vector3, radius: number) -> { Civilian })?, -- RescueService: takes the ones it hits off their rooftop
	still: ((pos: Vector3, radius: number, fn: (string, CFrame, Vector3) -> ()) -> ())?, -- TrafficService: cars to hide behind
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

-- What there is to be afraid of, and to hide behind ------------------------------------------------------------

type Noise = { at: Vector3, radius: number, till: number }
local minds: { [number]: PedMind.Mind } = {} -- whoever is doing something about it, or is hurt
local nextThought: { [number]: number } = {}
local variants: { Vector3 } = {} -- close enough to the ground to be seen from the street
local noises: { Noise } = {}
local rng = Random.new()

local function danger(at: Vector3, within: number): Vector3?
	local best, found = within, nil :: Vector3?
	for _, pos in variants do
		local d = ((pos - at) * FLAT).Magnitude
		if d < best then
			best, found = d, pos
		end
	end
	for _, noise in noises do
		local d = ((noise.at - at) * FLAT).Magnitude
		if d < math.min(best, noise.radius) then
			best, found = d, noise.at
		end
	end
	return found
end

-- What stands on the sidewalk, by block: found once, and forgotten when somebody breaks it.
local GOOD: { [string]: { any } } = {
	newsstand = { Vector3.new(6, 8, 4), 1 }, busStop = { Vector3.new(10, 9, 3.4), 0.8 }, tree = { Vector3.new(1.8, 8, 1.8), 0.62 },
	bin = { Vector3.new(1.9, 3, 1.9), 0.5 }, bench = { Vector3.new(5.4, 2.6, 1.8), 0.45 },
}
type Prop = { model: Instance, cover: PedPaths.Cover }
local props: { [string]: { Prop } }? = nil

local function propsOf(center: Vector3): { Prop }
	local all = props
	if all == nil then
		all = {}
		for n, model in CollectionService:GetTagged("StreetProp") do
			local at, spec = model:GetAttribute("PropAt"), GOOD[tostring(model:GetAttribute("PropKind"))]
			if typeof(at) == "CFrame" and spec then
				local key = tostring(PedPaths.center(at.Position))
				all[key] = all[key] or {}
				table.insert(all[key], { model = model, cover = { key = `p{n}`, at = at, size = spec[1], good = spec[2] } })
			end
		end
		props = all
	end
	return (all :: any)[tostring(center)] or {}
end

local function covers(at: Vector3, radius: number): { PedPaths.Cover }
	local out: { PedPaths.Cover } = {}
	for _, prop in propsOf(PedPaths.center(at)) do
		if prop.model:IsDescendantOf(Workspace) and ((prop.cover.at.Position - at) * FLAT).Magnitude < radius then
			table.insert(out, prop.cover)
		end
	end
	if hooks.still then
		hooks.still(at, radius, function(id: string, cf: CFrame, size: Vector3)
			table.insert(out, { key = id, at = cf, size = size, good = 0.95 })
		end)
	end
	return out
end

local hidden: { [string]: number } = {}
local world: PedMind.World = {
	now = 0, states = states, danger = danger, covers = covers, rng = rng,
	hiding = function(key: string): number
		return hidden[key] or 0
	end,
	resting = function(id: number, pos: Vector3): boolean
		for other, m in minds do
			if other ~= id and m.goal == "hurt" and m.place and ((m.place - pos) * FLAT).Magnitude < 7 then
				return true
			end
		end
		return false
	end,
}

local function countHidden()
	table.clear(hidden)
	for _, m in minds do
		if m.spot then
			hidden[m.spot.key] = (hidden[m.spot.key] or 0) + 1
		end
	end
end

local function mindOf(id: number, now: number): PedMind.Mind
	local m = minds[id]
	if m == nil then
		m = PedMind.new(id, now)
		minds[id] = m
	end
	nextThought[id] = now + CFG.Mind.Think * rng:NextNumber(0.6, 1.4)
	return m :: PedMind.Mind
end

local function forget(id: number)
	minds[id] = nil
	nextThought[id] = nil
end

-- Fear ----------------------------------------------------------------------------------------------------------

type Scare = { at: Vector3, sudden: boolean, far: number }
local scares: { [number]: Scare } = {} -- whoever has just noticed: they decide a few per frame, the closest first

local function notice(id: number, pos: Vector3, at: Vector3, sudden: boolean)
	local far = ((pos - at) * FLAT).Magnitude
	local m = minds[id]
	if m and (m.goal == "hide" or m.goal == "far" or m.goal == "cower" or (m.goal == "watch" and far > CFG.Mind.Close and not sudden)) then
		return -- they know (PedMind.think watches over them)
	end
	if m == nil and not sudden and far > CFG.Mind.Fear and PedMind.trait(id, if states[id] then states[id].life else 0).nerve <= 0.62 then
		return
	end
	local old = scares[id]
	if old == nil or far < old.far then
		scares[id] = { at = at, sudden = sudden or (old ~= nil and old.sudden), far = far }
	end
end

-- A sudden noise at `pos`: whoever is within `radius` runs from it, and it keeps them away for a moment.
function PedestrianService.panic(pos: Vector3, radius: number)
	local now = clock()
	table.insert(noises, { at = pos, radius = radius, till = now + 3 })
	if #noises > 12 then
		table.remove(noises, 1)
	end
	PedRules.each(states, pos, radius, now, function(id, at)
		notice(id, at, pos, true)
	end)
end

local function decide(now: number)
	if next(scares) == nil then
		return
	end
	local list = {}
	for id, scare in scares do
		table.insert(list, { id = id, scare = scare })
	end
	table.sort(list, function(a, b)
		return a.scare.far < b.scare.far
	end)
	local busy = 0
	for _ in minds do
		busy += 1
	end
	for k = 1, math.min(#list, MAX_SCARES) do
		local id, scare = list[k].id, list[k].scare
		scares[id] = nil
		if minds[id] == nil and busy >= CFG.Mind.Most then
			continue
		end
		local m = mindOf(id, now)
		if not set(id, PedMind.scare(m, world, scare.at, scare.sudden)) and m.goal == "" and m.bones == 0 then
			forget(id)
		elseif m.spot then
			hidden[m.spot.key] = (hidden[m.spot.key] or 0) + 1
		end
	end
	if #list > 90 then -- they were too many: the farthest ones look again later
		table.clear(scares)
	end
end

-- Struck down ---------------------------------------------------------------------------------------------

local solid = RaycastParams.new()
solid.FilterType = Enum.RaycastFilterType.Include

-- Where a body thrown from `pos` ends: how far (1 = the whole way), how much lower the ground is there, and the
-- direction, turned a little when there is no room for them straight ahead.
function PedestrianService.landing(pos: Vector3, push: Vector3, power: number): (number, number, Vector3)
	local city = Workspace:FindFirstChild("City")
	if city == nil then
		return power, 0, push
	end
	solid.FilterDescendantsInstances = { city }
	local around = covers(pos + push * PedKit.REACH * power * 0.5, 30)
	for _, m in minds do
		if m.goal == "hurt" and m.land then
			table.insert(around, { key = "", at = CFrame.new(m.land), size = Vector3.new(3.6, 4, 3.6), good = 0 })
		end
	end
	local street = not CityLayout.inLot(pos)
	local function free(at: Vector3): boolean
		return PedPaths.open(at, around, 0.7) and not (street and CityLayout.inLot(at))
	end
	local function reachOf(way: Vector3): number
		local wall = Workspace:Raycast(pos, way * (PedKit.REACH * power + 2), solid)
		return if wall then math.max(wall.Distance - 2.4, 0) else PedKit.REACH * power
	end
	-- half: from their middle to their head
	local function settle(half: number): (number?, Vector3)
		for turn = 0, 8 do
			local way = CFrame.Angles(0, math.rad(18) * ((turn + 1) // 2) * (if turn % 2 == 0 then 1 else -1), 0):VectorToWorldSpace(push)
			local most = reachOf(way)
			for back = 0, 5 do
				local reach = most - back * 0.7
				local at = pos + way * reach
				if reach > 0.5 and free(at) and free(at + way * half) and free(at - way * half) then
					return reach, way
				end
			end
		end
		return nil, push
	end
	local reach, way = settle(2.4)
	if reach == nil then
		reach, way = settle(1)
	end
	local far = reach or reachOf(push)
	local floor = Workspace:Raycast(pos + way * far, Vector3.new(0, -600, 0), solid)
	return far / PedKit.REACH, if floor then pos.Y - PedKit.FEET - floor.Position.Y else 0, way
end

local function addExtra(extra: PedRules.Extra)
	nextExtra += 1
	extras[nextExtra] = extra
	hooks.send("Extra", nextExtra, extra)
end

local hurtHeard: { (id: number, mind: PedMind.Mind) -> () } = {}
local function tellHurt(m: PedMind.Mind)
	if m.bones > 0 and m.goal == "hurt" then
		for _, fn in hurtHeard do
			task.spawn(fn, m.id, m)
		end
	end
end

-- `harm`: 40 is a punch, 100 kills most people.
function PedestrianService.strike(id: number, push: Vector3, power: number, harm: number): boolean
	local now = clock()
	world.now = now
	local pos, _, mode = PedRules.where(id, states[id], now)
	if mode == "down" or mode == "gone" or mode == "hit" then
		return false
	end
	local far, drop, away = PedestrianService.landing(pos, push, power)
	local m = mindOf(id, now)
	scares[id] = nil
	local struck = set(id, PedMind.strike(m, world, away, far, drop, harm))
	if m.goal == "dead" then
		forget(id)
	end
	tellHurt(m)
	return struck
end

-- Everybody in a ball around `at`: the street, the drivers on the run and the civilians on a rooftop. With `from`, the
-- ball comes from there.
function PedestrianService.sweep(at: Vector3, radius: number, look: Vector3, burst: boolean, power: number, harm: number, from: Vector3?): number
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
		n += if PedestrianService.strike(id, PedHits.push(pos, at, look, burst), power, harm) then 1 else 0
	end
	local function throw(id: number, extra: PedRules.Extra, pos: Vector3)
		local push = PedHits.push(pos, at, look, burst)
		local far, drop, away = PedestrianService.landing(pos, push, power)
		world.now = now
		local m = mindOf(id, now)
		extra.state = PedMind.hurtAt(m, world, pos, away, far, drop, harm, extra.state, 0)
		if m.goal == "dead" then
			forget(id)
		end
		tellHurt(m)
		n += 1
	end
	for id, extra in extras do
		local pos, _, mode = PedRules.extraWhere(extra, now)
		if mode ~= "down" and mode ~= "gone" and mode ~= "hit" and reached(pos) then
			throw(id, extra, pos)
			hooks.send("Extra", id, extra)
		end
	end
	if hooks.civilians then
		for _, civ in hooks.civilians(at, radius) do
			local extra: PedRules.Extra = { look = civ.look, at = now, points = { civ.pos } }
			throw(nextExtra + 1, extra, civ.pos)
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
			PedestrianService.sweep(at, z.radius, look, z.burst, if z.burst then 1.25 else 1, z.harm)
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
	PedestrianService.sweep(at, radius, v, false, math.clamp(v.Magnitude / 60, 0.7, 1.5), PedHits.ramHarm(v.Magnitude, big), at - v * SWEEP)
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

local function listOf(ids: { [number]: any }): { { id: number, st: PedRules.State } }
	local list = {}
	for id in ids do
		if states[id] then
			table.insert(list, { id = id, st = states[id] })
		end
	end
	return list
end

local function flush()
	if next(changed) == nil then
		return
	end
	local list = listOf(changed)
	table.clear(changed)
	hooks.send("State", PedRules.pack(list), nil)
end

-- A fast car somebody drives: whoever is in its way jumps clear, whoever is at the wheel.
local function clearTheRoad(character: Model, root: BasePart, now: number)
	local v = root.AssemblyLinearVelocity * FLAT
	if character:GetAttribute("Driving") ~= true or v.Magnitude < 18 then
		return
	end
	local at, ahead = root.Position, v * 1.3
	PedRules.each(states, at + ahead / 2, ahead.Magnitude / 2 + 8, now, function(id, pos)
		local off = (pos - at) * FLAT
		local k = math.clamp(off:Dot(ahead) / ahead:Dot(ahead), 0, 1)
		if k > 0 and (off - ahead * k).Magnitude < 7 then
			notice(id, pos, at + ahead * k * 0.7, true)
		end
	end)
end

local function finish(id: number): Vector3? -- where a plan leaves them
	local st = if id < PedRules.EXTRAS then states[id] else (if extras[id] then extras[id].state else nil)
	if st == nil then
		return nil
	end
	local at = st.pos
	for _, step in st.steps do
		at = step.points[#step.points] or at
	end
	return at
end

-- Whoever has the heart for it goes and kneels by the hurt, once it is quiet.
local function sendHelp(now: number)
	for id, m in minds do
		if m.goal ~= "hurt" or m.bones == 0 or m.tries >= 3 or now < m.settled or PedMind.legs(m.bones) == 0 and id < PedRules.EXTRAS then
			continue
		end
		local other = if m.helper then minds[m.helper] else nil
		if other and other.helps == id then
			continue
		end
		m.helper = nil
		local at = finish(id)
		if at == nil or danger(at, CFG.Mind.Fear + 10) or now - m.since < CFG.Hurt.HelpAfter then
			continue
		end
		local best, who = CFG.Hurt.HelpRange, nil :: number?
		PedRules.each(states, at, CFG.Hurt.HelpRange, now, function(near, pos, mode)
			local st, busy = states[near], minds[near]
			local d = ((pos - at) * FLAT).Magnitude
			if near ~= id and d < best and (busy == nil or busy.goal == "home" or busy.goal == "watch") and (mode == "walk" or mode == "stand" or mode == "phone" or mode == "look" or mode == "film" or mode == "window" or mode == "hurry") then
				if (st == nil or st.bones == 0) and PedMind.trait(near, if st then st.life else 0).kind and PedPaths.center(pos) == PedPaths.center(at) then
					best, who = d, near
				end
			end
		end)
		if who then
			m.tries += 1
			local helper = mindOf(who, now)
			if set(who, PedMind.help(helper, world, at)) then
				helper.helps, m.helper = id, who
			end
		end
	end
end

local function think(now: number)
	local n = 0
	for id, m in minds do
		if id >= PedRules.EXTRAS then
			if extras[id] == nil then
				forget(id)
			end
		elseif now >= (nextThought[id] or 0) then
			nextThought[id] = now + CFG.Mind.Think * rng:NextNumber(0.8, 1.2)
			local had = m.spot
			local new, done = PedMind.think(m, world)
			set(id, new)
			if done then
				forget(id)
			end
			if m.spot ~= had then
				countHidden()
			end
			n += 1
			if n >= MAX_THOUGHTS then
				return
			end
		end
	end
end

-- Somebody else takes the place of whoever is gone, out of everybody's sight.
local function replace(now: number, eyes: { Vector3 })
	local function seen(pos: Vector3): boolean
		for _, eye in eyes do
			if (eye - pos).Magnitude < CFG.BackRange then
				return true
			end
		end
		return false
	end
	for id, st in states do
		local m = minds[id]
		local late = st.kind == "plan" and (st.stay or (m ~= nil and m.bones > 0)) and now - st.at > CFG.Hurt.Stay
		if late or (st.kind == "down" and now - st.at > CFG.BackSeconds) then
			local new = PedRules.replace(st, now)
			if not seen((PedRules.where(id, new, now))) and not seen((PedRules.where(id, st, now))) then
				set(id, new)
				forget(id)
			end
		end
	end
	for id, extra in extras do
		local st = extra.state
		if now > PedRules.extraEnd(extra) + 1 then
			extras[id] = nil
			forget(id)
		elseif st and st.stay and extra.gone == nil and now - st.at > CFG.Hurt.Stay and not seen(st.pos) then
			extra.gone = now + PedRules.FADE
			hooks.send("Extra", id, extra)
		end
	end
end

local nextSweep, nextScan, nextReplace, nextHelp, turn = 0, 0, 0, 0, 0
function PedestrianService.step(now: number)
	world.now = now
	if #strikes > 0 then
		land(now)
	end
	if now >= nextSweep then
		nextSweep = now + SWEEP
		local scan = now >= nextScan
		if scan then
			nextScan = now + SCAN
			for k = #noises, 1, -1 do
				if now > noises[k].till then
					table.remove(noises, k)
				end
			end
		end
		local eyes = {}
		table.clear(variants)
		for character in hooks.fighters() do
			local root = rootOf(character)
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if root and humanoid and humanoid.Health > 0 and character.Parent then
				table.insert(eyes, root.Position)
				local low = root.Position.Y < CFG.Mind.Fear
				if Teams.of(character) == "Variant" then
					ram(character, root)
					if low then
						table.insert(variants, root.Position)
					end
				end
				if scan and low then
					clearTheRoad(character, root, now)
				end
			end
		end
		if scan and #variants > 0 then -- the street around each of them looks up, one variant at a time
			for _ = 1, math.ceil(#variants / 4) do
				turn = turn % #variants + 1
				local at = variants[turn]
				PedRules.each(states, at, CFG.Mind.Watch[2], now, function(id, pos)
					notice(id, pos, at, false)
				end)
			end
		end
		if now >= nextReplace then
			nextReplace = now + 2
			replace(now, eyes)
			countHidden()
		end
		if now >= nextHelp then
			nextHelp = now + 0.7
			sendHelp(now)
		end
	end
	decide(now)
	think(now)
	flush()
end

-- The hurt ------------------------------------------------------------------------------------------------------

export type Injury = { id: number, pos: Vector3, bones: { string }, health: number, walks: boolean, since: number }

function PedestrianService.injury(id: number): Injury?
	local m = minds[id]
	if m == nil or m.bones == 0 then
		return nil
	end
	local now = clock()
	local extra = extras[id]
	local pos = if extra then PedRules.extraWhere(extra, now) else PedRules.where(id, states[id], now)
	local names = {}
	for name, bit in PedRules.BONES do
		if bit32.band(m.bones, bit) ~= 0 then
			table.insert(names, name)
		end
	end
	table.sort(names)
	return { id = id, pos = pos, bones = names, health = m.health, walks = PedMind.legs(m.bones) == 0, since = m.since }
end

-- Everybody with a broken bone right now.
function PedestrianService.hurt(): { Injury }
	local out = {}
	for id in minds do
		local injury = PedestrianService.injury(id)
		if injury then
			table.insert(out, injury)
		end
	end
	return out
end

-- fn(id, mind) when somebody breaks something and lives.
function PedestrianService.onHurt(fn: (id: number, mind: PedMind.Mind) -> ())
	table.insert(hurtHeard, fn)
end

-- Mended: they get up and go on with their day. false: they are not hurt, or are not on the ground yet.
function PedestrianService.heal(id: number): boolean
	local m = minds[id]
	local now = clock()
	world.now = now
	if m == nil or m.bones == 0 or id >= PedRules.EXTRAS then
		return false
	end
	local new = PedMind.mend(m, world)
	if new == nil then
		return false
	end
	return set(id, new)
end

function PedestrianService.reset()
	table.clear(states)
	table.clear(extras)
	table.clear(strikes)
	table.clear(changed)
	table.clear(minds)
	table.clear(nextThought)
	table.clear(scares)
	table.clear(noises)
	table.clear(hidden)
	hooks.send("All", PedRules.pack({}), {})
end

-- Everything a player who arrives has to know.
function PedestrianService.snapshot(): (buffer, { { id: number, extra: PedRules.Extra } })
	local others = {}
	for id, extra in extras do
		table.insert(others, { id = id, extra = extra })
	end
	return PedRules.pack(listOf(states)), others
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
		still = TrafficService.still,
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

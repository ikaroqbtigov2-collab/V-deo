--!strict
-- What a bot decides, without Instances: pure, tested by DebugSpec. BotService carries it out.

local CombatConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Combat"):WaitForChild("CombatConfig"))
local CityLayout = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("City"):WaitForChild("CityLayout"))

local BotRules = {}

BotRules.Modes = { Still = true, Walk = true, Fight = true }

BotRules.MELEE = CombatConfig.M1.range - 0.6
BotRules.FLY_SPEED = CombatConfig.Smash.flySpeed - 4 -- the calm flight (giving a lift): just under the speed that breaks walls
BotRules.CLIMB = 28
BotRules.CEILING = 220 -- of the calm flight
BotRules.SIGHT = 340 -- studs it sees an enemy from, with nothing in the way
BotRules.HEARING = 42 -- this close it knows, walls or not
BotRules.MEMORY = 2.5 -- seconds it still knows where an enemy went after losing sight of them
BotRules.ATTACKERS = 2 -- bots at one enemy's throat at a time; the others circle, throw cars and break the city
BotRules.WRECKERS = 2 -- bots tearing buildings down at a time (every hole costs the server)
BotRules.PASSES = 14 -- times it goes through one building before it gives up on it

-- What each one is like. range: the distance it fights from (0 = hand to hand); wreck: the chance to go for a
-- building when it could; cars: the same for throwing one; retreat: the share of health it backs off at; rise: the
-- chance to climb away after a combo and dive again; react: seconds to notice an attack;
-- air: how well it fights up there (the chance to go on after a final, to stop when thrown).
export type Temper = { range: number, wreck: number, cars: number, retreat: number, rise: number, react: number, air: number }
BotRules.Temper = {
	Tyrant = { range = 0, wreck = 0.4, cars = 0.45, retreat = 0.22, rise = 0.4, react = 0.3, air = 0.7 },
	Butcher = { range = 0, wreck = 0.7, cars = 0.65, retreat = 0.12, rise = 0.2, react = 0.42, air = 0.45 },
	Comet = { range = 0, wreck = 0.2, cars = 0.15, retreat = 0.34, rise = 0.65, react = 0.2, air = 0.8 },
	Ember = { range = 0, wreck = 0.45, cars = 0.3, retreat = 0.28, rise = 0.5, react = 0.28, air = 0.7 },
	Sinister = { range = 0, wreck = 0.25, cars = 0.2, retreat = 0.15, rise = 0.45, react = 0.26, air = 0.7 },
	Flare = { range = 46, wreck = 0, cars = 0, retreat = 0.3, rise = 0, react = 0.28, air = 0.4 },
	Magnet = { range = 40, wreck = 0, cars = 0, retreat = 0.25, rise = 0, react = 0.32, air = 0.45 },
	Colorado = { range = 22, wreck = 0, cars = 0, retreat = 0.2, rise = 0, react = 0.4, air = 0.35 },
	Unbreakable = { range = 0, wreck = 0, cars = 0.1, retreat = 0.1, rise = 0.3, react = 0.25, air = 0.8 },
	WebMan = { range = 0, wreck = 0, cars = 0, retreat = 0.3, rise = 0, react = 0.55, air = 0.9 },
} :: { [string]: Temper }
BotRules.DefaultTemper = { range = 0, wreck = 0.35, cars = 0.35, retreat = 0.25, rise = 0.35, react = 0.3, air = 0.5 } :: Temper

function BotRules.temper(id: string): Temper
	return BotRules.Temper[id] or BotRules.DefaultTemper
end

-- How each kind of ability is used: from how far, and how long its key is held. Kinds that move their
-- owner on the owner's own client (thrust, metalRide) are left out: a bot has no client.
export type Use = { min: number, max: number, hold: number }
BotRules.Use = {
	dash = { min = 0, max = 26, hold = 0 },
	pull = { min = 0, max = 22, hold = 0 },
	area = { min = 0, max = 9, hold = 0 },
	projectile = { min = 8, max = 90, hold = 0 },
	shield = { min = 0, max = 20, hold = 0 },
	status = { min = 0, max = 30, hold = 0 },
	bolts = { min = 8, max = 110, hold = 0 },
	beam = { min = 8, max = 110, hold = 1.6 },
	metalThrow = { min = 5, max = 110, hold = 0.45 },
	metalBall = { min = 12, max = 110, hold = 1.2 },
	skyfall = { min = 20, max = 110, hold = 0 },
	hammer = { min = 0, max = 46, hold = 0 },
	horn = { min = 0, max = 30, hold = 0 },
	antennae = { min = 18, max = 340, hold = 0 },
	surprise = { min = 0, max = 42, hold = 0 },
	flurry = { min = 0, max = 18, hold = 0 },
	riposte = { min = 0, max = 9, hold = 0 },
	skybreak = { min = 0, max = 24, hold = 0 },
	supremacy = { min = 0, max = 50, hold = 0 },
	wreck = { min = 0, max = 14, hold = 0 },
	debris = { min = 14, max = 130, hold = 0 },
	meteorfall = { min = 12, max = 70, hold = 0 },
	ruin = { min = 0, max = 16, hold = 0 },
	swoop = { min = 10, max = 55, hold = 0 },
	zigzag = { min = 6, max = 30, hold = 0 },
	snatch = { min = 0, max = 32, hold = 0 },
	hunt = { min = 0, max = 70, hold = 0 },
	feint = { min = 8, max = 28, hold = 0 },
	quake = { min = 0, max = 12, hold = 0 },
	intercept = { min = 0, max = 100, hold = 0 },
	dominion = { min = 0, max = 45, hold = 0 },
	hoist = { min = 0, max = 22, hold = 0 },
	charge = { min = 5, max = 38, hold = 0 },
	sweep = { min = 5, max = 26, hold = 0 },
	haul = { min = 0, max = 30, hold = 0 },
	capture = { min = 0, max = 18, hold = 0 },
	maul = { min = 6, max = 40, hold = 0 },
	breaker = { min = 0, max = 17, hold = 0 },
	stalk = { min = 0, max = 46, hold = 0 },
	execution = { min = 0, max = 50, hold = 0 },
	orbit = { min = 0, max = 15, hold = 0 },
	pursuit = { min = 9, max = 60, hold = 0 },
	express = { min = 0, max = 24, hold = 0 },
	relentless = { min = 0, max = 55, hold = 0 },
	webdance = { min = 0, max = 17, hold = 0 },
	webwhip = { min = 6, max = 38, hold = 0 },
	ambush = { min = 6, max = 40, hold = 0 },
	webstorm = { min = 0, max = 52, hold = 0 },
} :: { [string]: Use }

-- The slots a bot could use now at this distance. `ready(slot)` says if the cooldown / charge allows it.
function BotRules.usable(specs: { [string]: any }, dist: number, ready: (string) -> boolean): { string }
	local out = {}
	for _, slot in { "Q", "E", "R", "G" } do
		local spec = specs[slot]
		local use = if spec then BotRules.Use[spec.kind] else nil
		if use then
			local far = use.max
			if spec.kind == "area" and spec.radius then
				far = spec.radius * 0.85 -- the real size of the blow, not a guess
			elseif spec.kind == "pull" and spec.range then
				far = math.min(far, spec.range - 1)
			end
			if dist >= use.min and dist <= far and ready(slot) then
				table.insert(out, slot)
			end
		end
	end
	return out
end

-- How to end a combo in the air: somebody with the street close under them goes down, else a bit of everything.
function BotRules.final(over: number, roll: number): string
	local down = if over < 45 then 0.55 else 0.3
	return if roll < down then "down" elseif roll < down + 0.2 then "up" else "front"
end

-- Whom to go for. Close, weak, already chosen or beating up a friend: better; already busy with other bots: worse.
export type Prey = { dist: number, health: number, chasers: number, mine: boolean, bully: boolean }
function BotRules.pick(list: { Prey }): number?
	local best, bestScore = nil, math.huge
	for i, p in list do
		local score = p.dist + p.health * 70 + p.chasers * 90 - (if p.mine then 80 else 0) - (if p.bully then 120 else 0)
		if score < bestScore then
			best, bestScore = i, score
		end
	end
	return best
end

-- Where to look for somebody it cannot see: around where they are, closer with every search.
function BotRules.rumor(pos: Vector3, searches: number, r: Random): Vector3
	local off = math.max(110 - searches * 35, 18)
	local a, d = r:NextNumber(0, math.pi * 2), off * math.sqrt(r:NextNumber())
	return pos + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
end

-- What to do now.
--   attack: at them, hand to hand   shoot: keep a distance and fire   circle: around them, waiting for a turn
--   search: go and look             wreck: tear a building down       retreat: away for a moment
--   patrol: nobody to fight
export type View = {
	temper: Temper,
	enemy: boolean, -- somebody is out there
	sees: boolean, -- and it knows where
	dist: number,
	health: number, -- its own, 0..1
	crowd: number, -- other bots already at that enemy
	canFly: boolean,
	mayWreck: boolean, -- a building near, the pause is over and few others are at it
	mayRetreat: boolean,
	roll: number, -- 0..1
}
function BotRules.plan(v: View): string
	local temper = v.temper
	local wreck = v.mayWreck and v.canFly and temper.wreck > 0
	if not v.enemy then
		return if wreck then "wreck" else "patrol"
	elseif not v.sees then
		return if wreck and v.roll < temper.wreck then "wreck" else "search"
	elseif v.mayRetreat and v.health < temper.retreat and v.dist < 60 then
		return "retreat"
	elseif v.crowd >= BotRules.ATTACKERS then
		if wreck and v.roll < temper.wreck * 1.4 then
			return "wreck"
		end
		return if v.canFly then "circle" else "shoot"
	elseif wreck and v.roll < temper.wreck * 0.5 then
		return "wreck"
	elseif temper.range > 0 and v.dist > 9 then
		return "shoot"
	end
	return "attack"
end

-- The direction to shoot in: where they will be, off by up to `spread` radians (a bot misses too).
function BotRules.lead(from: Vector3, to: Vector3, vel: Vector3, speed: number, spread: number, r: Random): Vector3
	local offset = to - from
	offset += vel * math.min(offset.Magnitude / math.max(speed, 1), 0.8)
	if offset.Magnitude < 1e-3 then
		return Vector3.new(0, 0, -1)
	end
	local dir = offset.Unit
	local off = Vector3.new(r:NextNumber(-1, 1), r:NextNumber(-1, 1), r:NextNumber(-1, 1)) * math.tan(spread)
	return (dir + off).Unit
end

-- The direction to throw a car in so that it falls on `to`.
function BotRules.throwAim(from: Vector3, to: Vector3, vel: Vector3, gravity: number): Vector3
	local C = CombatConfig.Car
	local seconds = (to - from).Magnitude / C.throwSpeed
	local at = to + vel * math.min(seconds, 0.8)
	local offset = at - from
	for _ = 1, 3 do -- aiming higher takes longer, and falls more
		seconds = offset.Magnitude / C.throwSpeed
		local up = 0.5 * gravity * seconds * seconds - C.throwLift * seconds
		offset = at + Vector3.new(0, up, 0) - from
	end
	return if offset.Magnitude > 1e-3 then offset.Unit else Vector3.new(0, 0, -1)
end

-- A run through a building at height `y`: from outside one side to outside the other. `side` counts the runs (it
-- crosses them), `shift` -1..1 moves the run away from the middle.
function BotRules.ram(lo: Vector3, hi: Vector3, y: number, side: number, shift: number): (Vector3, Vector3)
	local mid, half = (lo + hi) / 2, (hi - lo) / 2
	local out = 34
	local from, to
	if side % 2 == 0 then
		local z = mid.Z + half.Z * shift * 0.7
		from, to = Vector3.new(lo.X - out, y, z), Vector3.new(hi.X + out, y, z)
	else
		local x = mid.X + half.X * shift * 0.7
		from, to = Vector3.new(x, y, lo.Z - out), Vector3.new(x, y, hi.Z + out)
	end
	if side % 4 >= 2 then
		from, to = to, from
	end
	return from, to
end

-- The floor to hit: the most broken of the low ones (counted from 1), and never the ground floor first: a body flying
-- that low scrapes the street.
function BotRules.weakFloor(left: { number }, total: { number }): number
	local best, share = math.min(2, #total), math.huge
	for i = math.min(2, #total), math.min(4, #total) do
		if total[i] > 0 and left[i] / total[i] < share - 0.01 then
			best, share = i, left[i] / total[i]
		end
	end
	return best
end

-- On foot through the city: the next point on the way to `goal`, along the streets.
function BotRules.streetStep(pos: Vector3, goal: Vector3): Vector3
	local function line(v: number): number
		return CityLayout.streetCoord(math.clamp(math.round(v / CityLayout.BLOCK - 0.5), -CityLayout.N - 1, CityLayout.N))
	end
	local half = CityLayout.STREET / 2 + CityLayout.SIDEWALK
	local x, z = line(pos.X), line(pos.Z)
	local gx, gz = line(goal.X), line(goal.Z)
	local onX, onZ = math.abs(pos.X - x) <= half, math.abs(pos.Z - z) <= half -- on a street that runs along Z / along X
	local function at(px: number, pz: number): Vector3
		return Vector3.new(px, pos.Y, pz)
	end
	if onZ and (z == gz or not onX) then
		if z == gz then
			return at(goal.X, z) -- the street that passes by the goal
		end
		return at(line(goal.X), z)
	elseif onX then
		if x == gx and math.abs(goal.X - gx) <= math.abs(goal.Z - gz) then
			return at(x, goal.Z)
		end
		return at(x, gz)
	end
	return if math.abs(pos.X - x) < math.abs(pos.Z - z) then at(x, pos.Z) else at(pos.X, z)
end

-- Where a walking bot goes next: the nearest crossing, and from there (or when `away`: it could not get
-- there) one next to it, so it stays on the streets.
function BotRules.nextCrossing(pos: Vector3, r: Random, away: boolean?): Vector3
	local function index(v: number): number
		return math.clamp(math.round(v / CityLayout.BLOCK - 0.5), -CityLayout.N, CityLayout.N - 1)
	end
	local i, j = index(pos.X), index(pos.Z)
	local nearest = Vector3.new(CityLayout.streetCoord(i), pos.Y, CityLayout.streetCoord(j))
	if not away and (nearest - pos).Magnitude > 15 then
		return nearest
	end
	local step = if r:NextInteger(0, 1) == 0 then -1 else 1
	if r:NextInteger(0, 1) == 0 then
		i = math.clamp(i + step, -CityLayout.N, CityLayout.N - 1)
	else
		j = math.clamp(j + step, -CityLayout.N, CityLayout.N - 1)
	end
	return Vector3.new(CityLayout.streetCoord(i), pos.Y, CityLayout.streetCoord(j))
end

return BotRules

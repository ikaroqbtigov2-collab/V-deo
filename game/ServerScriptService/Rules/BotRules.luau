--!strict
-- What a bot decides, without Instances: pure, tested by DebugSpec. BotService carries it out.

local CombatConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Combat"):WaitForChild("CombatConfig"))
local CityLayout = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("City"):WaitForChild("CityLayout"))

local BotRules = {}

BotRules.Modes = { Still = true, Walk = true, Fight = true }

BotRules.MELEE = CombatConfig.M1.range - 0.6
BotRules.FLY_SPEED = CombatConfig.Smash.flySpeed - 4 -- just under the speed that breaks walls
BotRules.CLIMB = 28
BotRules.CEILING = 220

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
	metalThrow = { min = 14, max = 110, hold = 1.1 },
	metalBall = { min = 14, max = 110, hold = 1.8 },
	skyfall = { min = 20, max = 110, hold = 0 },
} :: { [string]: Use }

-- The slots a bot could use now at this distance. `ready(slot)` says if the cooldown / charge allows it.
function BotRules.usable(specs: { [string]: any }, dist: number, ready: (string) -> boolean): { string }
	local out = {}
	for _, slot in { "Q", "E", "R", "G" } do
		local spec = specs[slot]
		local use = if spec then BotRules.Use[spec.kind] else nil
		if use and dist >= use.min and dist <= use.max and ready(slot) then
			table.insert(out, slot)
		end
	end
	return out
end

-- Should it be in the air to reach a target at `offset`?
function BotRules.wantsFlight(canFly: boolean, flying: boolean, offset: Vector3, blocked: boolean): boolean
	if not canFly then
		return false
	end
	local across = Vector3.new(offset.X, 0, offset.Z).Magnitude
	if flying then
		return blocked or across > 16 or math.abs(offset.Y) > 5
	end
	return blocked or across > 70 or offset.Y > 9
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

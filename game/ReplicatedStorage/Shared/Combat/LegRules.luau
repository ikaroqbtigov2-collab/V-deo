--!strict
-- A "leg": one stretch of movement an ability gives to its owner's body. The server says which (VariantKit), the
-- owner's client flies it (VariantController), a bot's body follows the same numbers (BotService). No Instances here.
--   target  goes to somebody and stays `standoff` studs in front of them
--   to      goes to a point and stops there
--   dir     goes that way at full speed; steer = the way of the aim, changing with it
--   orbit   (with target) goes round them on a line: `orbit` studs out, `turn` radians a second, `rise` studs over them

export type Leg = {
	target: Model?,
	to: Vector3?,
	dir: Vector3?,
	steer: boolean?,
	speed: number,
	seconds: number,
	standoff: number?,
	fly: boolean?, -- takes off first
	land: boolean?, -- back on the feet when it ends
	look: Model?, -- keeps facing somebody, wherever the leg goes
	through: boolean?, -- even while stunned: the server has just let the body go (AirBrawl)
	orbit: number?, -- goes round the target this far out
	turn: number?, -- rad/s, + to its right
	rise: number?,
	keep: number?, -- share of the speed left when it ends (0.2)
}

local LegRules = {}

LegRules.STANDOFF = 3.3

local GAIN = 16 -- 1/s: how hard it brakes into the place

local function capped(v: Vector3, max: number): Vector3
	return if v.Magnitude > max then v.Unit * max else v
end

-- Carrying somebody: never into the ground, and off it from the start.
function LegRules.steered(aim: Vector3, height: number?): Vector3
	local up = if height and height < 7 then 0.45 elseif height and height < 12 then 0 else -0.8
	local v = Vector3.new(aim.X, math.max(aim.Y, up), aim.Z)
	return if v.Magnitude > 1e-3 then v.Unit else Vector3.yAxis
end

-- The velocity for this frame. `target` = where the leg's target is now; `aim` for the steered ones.
function LegRules.velocity(pos: Vector3, leg: Leg, target: Vector3?, aim: Vector3?, height: number?): Vector3
	if leg.target and target and leg.orbit then
		local out = Vector3.new(pos.X - target.X, 0, pos.Z - target.Z)
		local n = if out.Magnitude > 0.3 then out.Unit else Vector3.zAxis
		local round = Vector3.yAxis:Cross(n) * leg.orbit * (leg.turn or 6)
		return capped(round + n * (leg.orbit - out.Magnitude) * GAIN + Vector3.new(0, (target.Y + (leg.rise or 0) - pos.Y) * GAIN * 0.6, 0), leg.speed)
	elseif leg.target and target then
		local back = pos - target
		local side = Vector3.new(back.X, back.Y * 0.35, back.Z)
		local to = target + (if side.Magnitude > 0.3 then side.Unit else Vector3.zAxis) * (leg.standoff or LegRules.STANDOFF)
		return capped((to - pos) * GAIN, leg.speed)
	elseif leg.to then
		return capped((leg.to - pos) * GAIN, leg.speed)
	elseif leg.steer and aim then
		return LegRules.steered(aim, height) * leg.speed
	elseif leg.dir then
		return leg.dir * leg.speed
	end
	return Vector3.zero
end

-- The velocity of a punch that goes after somebody: to the point `gap` studs from them, on the side it comes from.
function LegRules.approach(pos: Vector3, target: Vector3, gap: number, speed: number): Vector3
	local back = pos - target
	local to = target + (if back.Magnitude > 0.3 then back.Unit else Vector3.zAxis) * gap
	return capped((to - pos) * GAIN, speed)
end

-- How much a flying body tips along its way, radians: the clips are drawn upright and lean by themselves, so it
-- follows only a part of a dive, and nothing at all of a jump straight up.
function LegRules.pitch(v: Vector3, leg: Leg): number
	if leg.target or v.Magnitude < 25 then
		return 0
	end
	local slope = math.asin(math.clamp(v.Y / v.Magnitude, -1, 1))
	return if leg.to and slope > 0.9 then 0 else math.clamp(slope * 0.6, -0.9, 0.7)
end

-- Where the next strike of a hunt passes through: beyond the victim, turned a little so each one comes from
-- somewhere else.
function LegRules.beyond(from: Vector3, victim: Vector3, past: number, turn: number, lift: number): Vector3
	local d = Vector3.new(victim.X - from.X, 0, victim.Z - from.Z)
	local dir = if d.Magnitude > 0.5 then d.Unit else Vector3.zAxis
	local c, s = math.cos(turn), math.sin(turn)
	return victim + Vector3.new(dir.X * c - dir.Z * s, 0, dir.X * s + dir.Z * c) * past + Vector3.new(0, lift, 0)
end

-- Round robin over `n` victims: how many strikes in all, and what each repeated one is worth.
function LegRules.strikes(n: number): number
	return if n <= 0 then 0 else math.min(4 + 2 * n, 10)
end
function LegRules.worth(time: number): number -- time = 1 for the first strike on that one
	return math.max(1 - (time - 1) * 0.12, 0.4)
end

return LegRules

--!strict
-- The choices behind El Colorado's moves, without Instances: whom the horn or the hammer reaches, how he throws
-- himself at somebody, which variant the antennae notice and how exactly.

local ColoradoRules = {}

ColoradoRules.STANDOFF = 3.3 -- studs between him and whoever he goes for

-- The enemy a move goes for: inside `range` and the cone around `aim` (cos), closest to the middle of it and to him.
-- `nearCone`: this close (studs) the cone opens, so nobody at arm's length is missed.
export type Mark = { offset: Vector3 }
function ColoradoRules.pick(list: { Mark }, aim: Vector3, range: number, cone: number, nearCone: number?): number?
	local best, bestScore = nil, math.huge
	for i, m in list do
		local dist = m.offset.Magnitude
		if dist > range then
			continue
		end
		local dot = if dist > 0.5 then m.offset.Unit:Dot(aim) else 1
		local need = if nearCone and dist < nearCone then cone - (1 - dist / nearCone) * 0.9 else cone
		if dot >= need then
			local score = dist / range + (1 - dot) * 2.2
			if score < bestScore then
				best, bestScore = i, score
			end
		end
	end
	return best
end

-- Velocity that takes a body from `pos` to its place in front of `target` and stops it there.
function ColoradoRules.chase(pos: Vector3, target: Vector3, standoff: number, speed: number): Vector3
	local back = pos - target
	local flat = Vector3.new(back.X, back.Y * 0.35, back.Z)
	local side = if flat.Magnitude > 0.3 then flat.Unit else Vector3.zAxis
	local to = target + side * standoff - pos
	local v = to * 14
	return if v.Magnitude > speed then v.Unit * speed else v
end

-- Which variant the antennae feel: hidden ones first, then the closest. `seen` = in plain sight of him.
export type Trace = { dist: number, seen: boolean }
function ColoradoRules.sense(list: { Trace }): number?
	local best, bestScore = nil, math.huge
	for i, m in list do
		local score = m.dist + (if m.seen then 400 else 0)
		if score < bestScore then
			best, bestScore = i, score
		end
	end
	return best
end

-- Only about where: somewhere within `error` studs of it.
function ColoradoRules.blur(pos: Vector3, error: number, r: Random): Vector3
	local a, d = r:NextNumber(0, math.pi * 2), error * math.sqrt(r:NextNumber())
	return pos + Vector3.new(math.cos(a) * d, r:NextNumber(-0.25, 0.25) * error, math.sin(a) * d)
end

return ColoradoRules

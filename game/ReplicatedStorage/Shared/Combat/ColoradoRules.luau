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

-- What the hammer does now: "leap" to whoever his own horn holds, "blow" on somebody near, "throw" at somebody far, and a
-- blow at the air when there is nobody. The server decides with this; his client guesses with it, to pose at once.
export type HammerMark = { offset: Vector3, held: boolean? }
export type HammerSpec = { reach: number, throwRange: number, throwCone: number, leapRange: number }
function ColoradoRules.hammer(list: { HammerMark }, aim: Vector3, spec: HammerSpec): (string, number?)
	local best, bestDist = nil, spec.leapRange
	for i, m in list do
		if m.held and m.offset.Magnitude <= bestDist then
			best, bestDist = i, m.offset.Magnitude
		end
	end
	if best then
		return "leap", best
	end
	local near = ColoradoRules.pick(list :: any, aim, spec.reach, 0.3, 9)
	if near then
		return "blow", near
	end
	local far = ColoradoRules.pick(list :: any, aim, spec.throwRange, spec.throwCone)
	if far then
		return "throw", far
	end
	return "blow", nil
end

-- The leap: the velocity that lands on `goal` when `left` runs out, up in an arc of about `lift` studs over the straight line.
function ColoradoRules.leap(pos: Vector3, goal: Vector3, left: number, total: number, lift: number): Vector3
	local time = math.max(left, 1 / 60)
	return (goal - pos) / time + Vector3.new(0, lift * math.exp(1) / math.max(total, 0.1), 0) * math.clamp((left - 0.05) / 0.05, 0, 1)
end
-- Where it lands: `standoff` in front of them, on his side.
function ColoradoRules.beside(pos: Vector3, target: Vector3, standoff: number): Vector3
	local back = pos - target
	local flat = Vector3.new(back.X, 0, back.Z)
	return target + (if flat.Magnitude > 0.3 then flat.Unit else Vector3.zAxis) * standoff
end

-- The thrown hammer: its way turned towards the target by at most `most` radians.
function ColoradoRules.steer(dir: Vector3, to: Vector3, most: number): Vector3
	if to.Magnitude < 1e-3 then
		return dir
	end
	local want = to.Unit
	local angle = math.acos(math.clamp(dir:Dot(want), -1, 1))
	if angle <= most then
		return want
	end
	local mixed = dir:Lerp(want, most / angle)
	return if mixed.Magnitude > 1e-3 then mixed.Unit else dir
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

-- One frame of a "Rush" (his client flies it, a bot's body follows the same): the velocity, and whether the feet are still
-- on the ground because it has not begun.
--   slide          that way, whoever the target is
--   wait, land     a leap: stands for `wait` seconds and is there when `land` have gone by; then it stays with them
--   none of them   straight to the place in front of the target
export type Rush = { speed: number, standoff: number, slide: Vector3?, wait: number?, land: number?, lift: number? }
function ColoradoRules.rush(pos: Vector3, target: Vector3, r: Rush, elapsed: number): (Vector3, boolean)
	if r.slide then
		return r.slide * r.speed, false
	end
	local wait, land = r.wait or 0, r.land or 0
	if elapsed < wait then
		return Vector3.zero, true
	elseif elapsed < land then
		return ColoradoRules.leap(pos, ColoradoRules.beside(pos, target, r.standoff), land - elapsed, land - wait, r.lift or 0), false
	end
	return ColoradoRules.chase(pos, target, r.standoff, r.speed), false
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

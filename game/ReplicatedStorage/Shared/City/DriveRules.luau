--!strict
-- How a car drives, as pure arithmetic: no instances, so it is tested on its own and both sides can read it.
-- The car moves on a plane: `forward` and `side` are its speed along and across itself, `yaw` how fast it
-- turns (+ = right). DriveController feeds it the stick and the ground and gives the result to the body.
--
-- What makes it feel right:
--   * the throttle answers at once and fades out near the top speed;
--   * the turn follows from the wheel angle when slow (tight) and from the tyres when fast (wide);
--   * the car turns first and the speed follows a moment later, so it always slides a little;
--   * past a point, or with the handbrake, it keeps sliding until it is steered straight again;
--   * the body leans with the forces and settles without bouncing.
-- Every function takes the numbers of the vehicle (DriveConfig.of(kind)) last; without them it is a car.

local DriveConfig = require(script.Parent.Parent.Config.DriveConfig)

local DriveRules = {}

type Feel = typeof(DriveConfig.Feel)

export type Input = { throttle: number, steer: number, handbrake: boolean } -- -1..1, -1..1 (+ right)
export type Ground = { on: boolean, road: boolean }
export type State = {
	forward: number,
	side: number,
	yaw: number,
	wheel: number, -- angle of the front wheels
	sliding: boolean,
	braking: boolean,
	roll: number,
	pitch: number,
}

function DriveRules.new(forward: number?): State
	return { forward = forward or 0, side = 0, yaw = 0, wheel = 0, sliding = false, braking = false, roll = 0, pitch = 0 }
end

local function towards(current: number, goal: number, dt: number, rate: number): number
	return goal + (current - goal) * math.exp(-dt * rate)
end

local function down(value: number, amount: number): number
	return if math.abs(value) <= amount then 0 else value - math.sign(value) * amount
end

-- The largest angle of the front wheels at this speed.
function DriveRules.steerLimit(speed: number, feel: Feel?): number
	local F = feel or DriveConfig.Feel
	speed = math.abs(speed)
	if speed < 1 then
		return F.steerMax
	end
	return math.min(F.steerMax, math.atan(F.wheelbase * F.cornerAccel / (speed * speed)))
end

local function clean(x: number, limit: number): number
	return if x ~= x then 0 else math.clamp(x, -limit, limit)
end

-- One step. dt is at most a tenth of a second.
function DriveRules.step(s: State, input: Input, ground: Ground, dt: number, feel: Feel?)
	local F = feel or DriveConfig.Feel
	dt = math.clamp(dt, 0, 0.1)
	local throttle, steer = clean(input.throttle, 1), clean(input.steer, 1)
	local before = s.forward
	local top = F.maxSpeed * (if ground.road then 1 else F.offRoad)

	-- front wheels
	local goal = steer * DriveRules.steerLimit(s.forward, F)
	s.wheel = towards(s.wheel, goal, dt, if math.abs(goal) < math.abs(s.wheel) then F.steerReturn else F.steerRate)

	s.braking = false
	if ground.on then
		-- along the car
		if input.handbrake then
			s.forward = down(s.forward, F.handbrakeDrag * dt)
		end
		if throttle > 0.05 and s.forward > -0.5 then
			if s.forward < top then
				s.forward = math.min(top, s.forward + throttle * F.accel * (1 - (math.max(s.forward, 0) / top) ^ F.accelFade) * dt)
			end
		elseif throttle < -0.05 and s.forward < 0.5 then
			s.forward = math.max(-F.reverseSpeed, s.forward + throttle * F.reverseAccel * dt)
		elseif math.abs(throttle) > 0.05 then
			s.braking = true
			s.forward = down(s.forward, math.abs(throttle) * F.brake * dt)
		else
			s.forward = down(s.forward, (F.coast + math.abs(s.forward) * F.drag) * dt)
		end
		if s.forward > top then
			s.forward = math.max(top, s.forward - F.offRoadDrag * dt)
		end

		-- turning
		local turn = s.forward * math.tan(s.wheel) / F.wheelbase
		if input.handbrake and math.abs(s.forward) > 14 then
			turn *= F.handbrakeTurn
		elseif s.sliding then
			turn *= 1.12
		end
		s.yaw = towards(s.yaw, turn, dt, F.yawRate)
	else
		s.yaw = towards(s.yaw, steer * F.airTurn, dt, 1.2)
	end

	-- the car has turned under its own speed
	local a = s.yaw * dt
	local f, r = s.forward, s.side
	s.forward = f * math.cos(a) + r * math.sin(a)
	s.side = r * math.cos(a) - f * math.sin(a)

	if ground.on then
		local slip = math.abs(s.side)
		if slip > F.slideAt or (input.handbrake and slip > F.slideEnds) then
			s.sliding = true
		elseif slip < F.slideEnds then
			s.sliding = false
		end
		local grip = F.grip
		if input.handbrake then
			grip = F.handbrakeGrip
		elseif s.sliding then
			grip = F.slideGrip * (if throttle > 0.3 then F.throttleSlide else 1)
		end
		local kept = towards(s.side, 0, dt, grip)
		local lost = slip - math.abs(kept)
		s.side = kept
		if not input.handbrake and math.abs(s.forward) > 4 and math.abs(s.forward) < top then
			s.forward += math.sign(s.forward) * lost * F.slideKeep * math.min(slip / 20, 1)
		end
	end

	-- the body: leans out of the turn, dips when braking, sits back when pulling away
	local across = s.yaw * s.forward
	local along = if dt > 0 then (s.forward - before) / dt else 0
	local roll = if ground.on then math.clamp(across * F.rollPerAccel, -F.rollMax, F.rollMax) else 0
	local pitch = if ground.on then math.clamp(along * F.pitchPerAccel, -F.pitchMax, F.pitchMax) else 0
	s.roll = towards(s.roll, roll, dt, F.leanRate)
	s.pitch = towards(s.pitch, pitch, dt, F.leanRate)
end

-- Something stopped the car: what is left of its speed after hitting a surface with normal `n` (in the car's
-- own axes: x right, z back). Slides along walls; head on it stops with a small push back.
function DriveRules.bump(s: State, n: Vector3): number
	local v = Vector3.new(s.side, 0, -s.forward)
	local into = -v:Dot(n)
	if into <= 0 then
		return 0
	end
	v += n * into * 1.12
	v *= 1 - 0.25 * math.clamp(into / 40, 0, 1)
	s.side, s.forward = v.X, -v.Z
	s.yaw *= 0.5
	return into
end

-- Damage of being run over, 0 when too slow.
function DriveRules.runOver(speed: number, hit: typeof(DriveConfig.Hit)?): number
	local H = hit or DriveConfig.Hit
	return math.clamp((speed - H.fromSpeed) * H.perSpeed, 0, H.maxDamage)
end

-- Power against buildings and props.
function DriveRules.power(speed: number, hit: typeof(DriveConfig.Hit)?): number
	return math.abs(speed) * (hit or DriveConfig.Hit).powerPerSpeed
end

-- How a hit is shared: what the bodywork takes and what is left for the driver.
function DriveRules.share(amount: number, carHealth: number): (number, number)
	local car = math.min(amount * DriveConfig.Car.absorb, carHealth)
	return car, amount - car
end

-- The most a car may be ahead of the server's clock.
function DriveRules.fullAllowance(feel: Feel?): number
	local C = DriveConfig.Check
	return (feel or DriveConfig.Feel).maxSpeed * C.tolerance * C.saved
end

-- Is this movement possible? `moved` studs since the last check, `dt` seconds later, with `allowance` studs saved.
-- Returns the new allowance; an impossible move costs nothing, because it is not accepted.
function DriveRules.allow(allowance: number, moved: number, dt: number, feel: Feel?): (boolean, number)
	local C = DriveConfig.Check
	local left = math.min(allowance + (feel or DriveConfig.Feel).maxSpeed * C.tolerance * dt, DriveRules.fullAllowance(feel))
	if moved ~= moved or moved > left + C.spare then
		return false, left
	end
	return true, left - moved -- may owe up to `spare`
end

local DOOR = 4 -- standing at a door counts like standing this far from the centre of a car

-- How far `pos` is from getting into a vehicle whose chassis is at `cf`, to compare with DriveConfig.Enter.range: a car is
-- open from everywhere around it, a big one only at its doors.
function DriveRules.reach(kind: string, cf: CFrame, pos: Vector3): number
	local board = DriveConfig.of(kind).board
	if board == nil then
		return (cf.Position - pos).Magnitude
	end
	local p = cf:PointToObjectSpace(pos)
	local best = math.huge
	for _, door in board do
		best = math.min(best, math.sqrt((p.X - door.X) ^ 2 + (p.Z - door.Z) ^ 2))
	end
	return if math.abs(p.Y) > 7 then math.huge else best + DOOR
end

-- Two vehicles meet, `mine` and `other` = their mass: how much of the push the other one takes, and what this one keeps
-- of its speed.
function DriveRules.meet(mine: number, other: number): (number, number)
	local lost = (1 - DriveConfig.Hit.carKeep) * math.clamp(other / mine, 0.25, 2.6)
	return math.clamp(math.sqrt(mine / other), 0.35, 1.4), 1 - lost
end

-- Do two boxes on the road touch? half: X and Z from the middle; margin: this close counts too.
function DriveRules.overlap(a: CFrame, halfA: Vector3, b: CFrame, halfB: Vector3, margin: number): boolean
	local d = b.Position - a.Position
	if math.abs(d.Y) > 6 then
		return false
	end
	local ax, az, bx, bz = a.RightVector, a.LookVector, b.RightVector, b.LookVector
	for _, axis in { ax, az, bx, bz } do
		local n = Vector3.new(axis.X, 0, axis.Z)
		if n.Magnitude > 0.05 then
			n = n.Unit
			local reach = math.abs(ax:Dot(n)) * halfA.X + math.abs(az:Dot(n)) * halfA.Z + math.abs(bx:Dot(n)) * halfB.X + math.abs(bz:Dot(n)) * halfB.Z
			if math.abs(d:Dot(n)) > reach + margin then
				return false
			end
		end
	end
	return true
end

-- The door the driver runs out of when somebody else has the vehicle now: not the one they came in by. A bus has only
-- one. -1 left, 1 right.
function DriveRules.wayOut(kind: any, driven: any, doorSide: any): number
	if DriveConfig.of(kind).Doors == 1 then
		return 1
	end
	return if driven and doorSide == -1 then 1 else -1
end

return DriveRules

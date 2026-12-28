--!strict
-- Pure combat rules: combo timing, blocking and guard, dodges, charge, speed, dash direction,
-- flight speed curve and double taps. No instances, no clock: callers pass `now`. The server uses
-- these to decide; the client uses the same functions to predict, so both agree.

local BrawlData = require(script.Parent.BrawlData)
local CombatConfig = require(script.Parent.CombatConfig)

local M1 = CombatConfig.M1
local BLOCK = CombatConfig.Block
local FLY = CombatConfig.Fly

local CombatRules = {}

export type State = {
	combo: number, -- last M1 step used (0 = none)
	lastSwing: number,
	nextSwingAt: number,
	swingUntil: number, -- slower walk while swinging
	stunUntil: number,
	frozenUntil: number, -- paralysed (FreezeRules): cannot do anything at all
	downUntil: number, -- lying on the ground (a stun too); just after getting up nothing hits
	busyUntil: number, -- an ability or a dash is playing
	blocking: boolean,
	guard: number,
	lastGuardHit: number,
	dashReadyAt: number,
	iframeUntil: number,
	cooldowns: { [string]: number }, -- slot -> time ready
	charge: number, -- 0..1
	shieldUntil: number,
	shieldReduction: number,
	counterUntil: number,
	counterStun: number,
	damageMult: number,
	damageMultUntil: number,
	speedMult: number,
	speedMultUntil: number,
	slowMult: number,
	slowUntil: number,
	channelMult: number, -- walk speed while an ability is held (1 = none)
}

function CombatRules.newState(): State
	return {
		combo = 0,
		lastSwing = -math.huge,
		nextSwingAt = 0,
		swingUntil = 0,
		stunUntil = 0,
		frozenUntil = 0,
		downUntil = -math.huge,
		busyUntil = 0,
		blocking = false,
		guard = BLOCK.guard,
		lastGuardHit = -math.huge,
		dashReadyAt = 0,
		iframeUntil = 0,
		cooldowns = {},
		charge = 0,
		shieldUntil = 0,
		shieldReduction = 0,
		counterUntil = 0,
		counterStun = 0,
		damageMult = 1,
		damageMultUntil = 0,
		speedMult = 1,
		speedMultUntil = 0,
		slowMult = 1,
		slowUntil = 0,
		channelMult = 1,
	}
end

function CombatRules.stunned(s: State, now: number): boolean
	return now < s.stunUntil or now < s.frozenUntil
end

-- Free to start a swing, a dash or an ability.
function CombatRules.canAct(s: State, now: number): boolean
	return now >= s.stunUntil and now >= s.frozenUntil and now >= s.busyUntil
end

-- Asks for the next M1. Returns the combo step (1..steps) and updates the state, or nil.
-- `slack` lets the server accept a request that arrives a little early (network jitter). `style` = whose combo it is
-- (BrawlData; none: the usual fists): going from the ground to the air in the middle of one keeps the count.
function CombatRules.m1(s: State, now: number, slack: number?, style: BrawlData.Style?): number?
	if not CombatRules.canAct(s, now) or s.blocking or now < s.nextSwingAt - (slack or 0) then
		return nil
	end
	local step = if now - s.lastSwing > M1.chainWindow or s.combo >= M1.steps then 1 else s.combo + 1
	s.combo = step
	s.lastSwing = now
	if style then
		local b = style.steps[step]
		s.swingUntil = now + math.max(math.min(b.wait, 0.4), b.contact)
		s.nextSwingAt = now + b.wait
	else
		s.swingUntil = now + M1.interval
		s.nextSwingAt = now + M1.interval + (if step == M1.steps then M1.endLag else 0)
	end
	return step
end

-- What a finisher (step 4) does: "knock" on the ground, "uppercut" with jump held, "slam" in a
-- jump, "air" while flying (thrown along the punch; a flier keeps flying).
function CombatRules.finisherMode(airborne: boolean, jumpHeld: boolean, flying: boolean?): string
	if flying then
		return "air"
	elseif airborne then
		return "slam"
	elseif jumpHeld then
		return "uppercut"
	end
	return "knock"
end

-- Velocity given to the victim of an M1 step. `look` = attacker's flat look direction (for "air",
-- the full 3D direction from the attacker to the victim).
function CombatRules.m1Knock(step: number, mode: string, look: Vector3): Vector3
	if step < M1.steps then
		return look * M1.push
	elseif mode == "air" then
		return look * M1.airFinisher + Vector3.new(0, 8, 0)
	elseif mode == "uppercut" then
		return look * 8 + Vector3.new(0, M1.uppercutLift, 0)
	elseif mode == "slam" then
		return look * 18 - Vector3.new(0, M1.slamDown, 0)
	end
	return look * M1.finisherKnock + Vector3.new(0, M1.finisherLift, 0)
end

-- The last blow of a style (BrawlData.KNOCK): `mode` = its own final on the ground, "front" | "up" | "down" in the air.
-- `look` = flat on the ground, the line between the two in the air.
function CombatRules.finalKnock(mode: string, look: Vector3): Vector3
	local k = BrawlData.KNOCK[mode]
	if k == nil then
		return CombatRules.m1Knock(M1.steps, mode, look)
	end
	local flat = Vector3.new(look.X, 0, look.Z)
	local way = if mode == "front" then look elseif flat.Magnitude > 1e-3 then flat.Unit else Vector3.zero
	return way * k.along + Vector3.new(0, k.up, 0)
end

function CombatRules.setBlocking(s: State, on: boolean, now: number): boolean
	if on and (not CombatRules.canAct(s, now) or now < s.swingUntil) then
		return false
	end
	s.blocking = on
	return true
end

-- Guard comes back slowly once you stop being hit.
function CombatRules.regenGuard(s: State, now: number, dt: number)
	if now - s.lastGuardHit >= BLOCK.regenDelay then
		s.guard = math.min(BLOCK.guard, s.guard + BLOCK.regenPerSecond * dt)
	end
end

export type HitInput = {
	amount: number,
	stun: number,
	guardCost: number, -- 1 for an M1, 2 for an ability
	fromFront: boolean, -- the attacker is in front of the victim
	unblockable: boolean?,
}

export type HitResult = {
	damage: number,
	stun: number,
	blocked: boolean,
	guardBroken: boolean,
	dodged: boolean,
	countered: boolean,
}

-- Decides what a hit does to `s` (the victim) and applies the state changes.
function CombatRules.resolveHit(s: State, now: number, hit: HitInput): HitResult
	local result = { damage = 0, stun = 0, blocked = false, guardBroken = false, dodged = false, countered = false }
	if now < s.iframeUntil or (now >= s.downUntil and now < s.downUntil + CombatConfig.Knock.riseSeconds) then
		result.dodged = true
		return result
	end
	if now < s.counterUntil then
		result.countered = true
		s.counterUntil = 0
		return result
	end
	local amount = hit.amount
	if now < s.shieldUntil then
		amount *= 1 - s.shieldReduction
	end
	if s.blocking and hit.fromFront and not hit.unblockable then
		s.guard -= hit.guardCost
		s.lastGuardHit = now
		if s.guard <= 0 then
			s.blocking = false
			s.guard = BLOCK.guard
			result.guardBroken = true
			result.stun = BLOCK.breakStun
			s.stunUntil = math.max(s.stunUntil, now + BLOCK.breakStun)
			result.damage = amount * (1 - BLOCK.reduction)
			return result
		end
		result.blocked = true
		result.damage = amount * (1 - BLOCK.reduction)
		return result
	end
	result.damage = amount
	result.stun = hit.stun
	if hit.stun > 0 then
		s.stunUntil = math.max(s.stunUntil, now + hit.stun)
		s.blocking = false
		s.busyUntil = math.min(s.busyUntil, now) -- a hit cancels what you were doing
	end
	return result
end

function CombatRules.addCharge(s: State, amount: number): number
	s.charge = math.clamp(s.charge + amount, 0, 1)
	return s.charge
end

function CombatRules.outgoingMult(s: State, now: number): number
	return if now < s.damageMultUntil then s.damageMult else 1
end

-- Walk speed for this moment.
function CombatRules.speed(base: number, s: State, now: number): number
	if now < s.frozenUntil or now < s.downUntil then
		return 0
	end
	local mult = 1
	if now < s.stunUntil then
		mult *= CombatConfig.Speed.stunMult
	elseif s.blocking then
		mult *= CombatConfig.Speed.blockMult
	elseif now < s.swingUntil then
		mult *= CombatConfig.Speed.attackMult
	end
	if now < s.speedMultUntil then
		mult *= s.speedMult
	end
	if now < s.slowUntil then
		mult *= s.slowMult
	end
	return base * mult * s.channelMult
end

function CombatRules.cooldownReady(s: State, slot: string, now: number): boolean
	return now >= (s.cooldowns[slot] or 0)
end

-- Which dash a move direction asks for, in the character's own space (-z = forward).
function CombatRules.dashDirection(localMove: Vector3): string
	if localMove.Magnitude < 0.2 then
		return "F"
	end
	if math.abs(localMove.X) > math.abs(localMove.Z) then
		return if localMove.X > 0 then "R" else "L"
	end
	return if localMove.Z > 0 then "B" else "F"
end

-- Unit vector of a dash in world space for a root CFrame.
function CombatRules.dashVector(rootCFrame: CFrame, dir: string): Vector3
	if dir == "B" then
		return -rootCFrame.LookVector
	elseif dir == "L" then
		return -rootCFrame.RightVector
	elseif dir == "R" then
		return rootCFrame.RightVector
	end
	return rootCFrame.LookVector
end

-- Flight speed: cruise, plus the build-up from flying forward without stopping, plus the start
-- boost that fades. `sinceBoost` = seconds since the last boost, `forwardFor` = seconds of
-- uninterrupted forward flight.
function CombatRules.flightSpeed(sinceBoost: number, forwardFor: number): number
	local build = math.clamp(forwardFor / FLY.buildUpSeconds, 0, 1)
	local cruise = FLY.cruise + (FLY.cruiseMax - FLY.cruise) * build
	return cruise + FLY.boost * math.exp(-math.max(sinceBoost, 0) / FLY.boostDecay)
end

-- Speed during an Impulso: the peak for impulseHold seconds, then a fall towards `cruise`.
-- `since` = seconds since the Impulso started (negative or huge = none).
function CombatRules.impulseSpeed(since: number, cruise: number): number
	if since < 0 then
		return cruise
	elseif since <= FLY.impulseHold then
		return FLY.impulse
	end
	return cruise + (FLY.impulse - cruise) * math.exp(-(since - FLY.impulseHold) / FLY.impulseDecay)
end

-- The speed flight aims for: cruise + build-up + start boost, faster diving and slower climbing
-- (`lookY` = vertical part of the flight direction), never below an Impulso still running.
function CombatRules.flightGoalSpeed(sinceBoost: number, forwardFor: number, sinceImpulse: number, lookY: number): number
	local base = CombatRules.flightSpeed(sinceBoost, forwardFor)
	base += math.max(-lookY, 0) * FLY.dive - math.max(lookY, 0) * FLY.climbCost
	if sinceImpulse >= 0 and sinceImpulse < FLY.impulseHold + FLY.impulseDecay * 4 then
		return math.max(base, CombatRules.impulseSpeed(sinceImpulse, base))
	end
	return base
end

-- Banking: roll (radians, + = left wing down) for a turn of `yawRate` radians per second.
function CombatRules.bank(yawRate: number): number
	return math.clamp(yawRate * 0.32, -FLY.bankMax, FLY.bankMax)
end

-- Running: moving (stick or keys) close enough to the camera's forward.
function CombatRules.isRunning(move: Vector3, flatLook: Vector3): boolean
	local m = Vector3.new(move.X, 0, move.Z)
	if m.Magnitude < 0.35 then
		return false
	end
	return m.Unit:Dot(flatLook) >= CombatConfig.Speed.runCone
end

-- Where the victim of a combo hit is held: `distance` studs from the attacker along `dir`.
function CombatRules.holdPoint(attackerPos: Vector3, dir: Vector3, distance: number?): Vector3
	return attackerPos + dir * (distance or M1.holdDistance)
end

-- Aim help in the air: picks the best of `targets` (positions) for someone at `origin` looking along
-- `look` (unit, 3D). Closer and more centred wins. Returns the index or nil.
function CombatRules.airAssistPick(origin: Vector3, look: Vector3, targets: { Vector3 }): number?
	local A = CombatConfig.AirAssist
	local best, bestScore = nil, math.huge
	for i, pos in targets do
		local d = pos - origin
		local dist = d.Magnitude
		if dist > 0.5 and dist <= A.range then
			local dot = d.Unit:Dot(look)
			if dot >= A.cone then
				local score = dist * (1.6 - dot)
				if score < bestScore then
					best, bestScore = i, score
				end
			end
		end
	end
	return best
end

-- Two presses close enough count as a double tap.
function CombatRules.isDoubleTap(lastPress: number, now: number): boolean
	local gap = now - lastPress
	return gap > 0.04 and gap <= FLY.doubleTapWindow
end

-- Is `targetPos` in front of a character at `pos` looking at `look`?
function CombatRules.inFront(pos: Vector3, look: Vector3, targetPos: Vector3, minDot: number): boolean
	local d = targetPos - pos
	local flat = Vector3.new(d.X, 0, d.Z)
	if flat.Magnitude < 0.5 then
		return true
	end
	local l = Vector3.new(look.X, 0, look.Z)
	if l.Magnitude < 1e-3 then
		return true
	end
	return flat.Unit:Dot(l.Unit) >= minDot
end

-- Server check for a client hit candidate: close enough (with latency tolerance) and not behind.
function CombatRules.validMeleeTarget(attackerPos: Vector3, look: Vector3, targetPos: Vector3, reach: number): boolean
	local dist = (targetPos - attackerPos).Magnitude
	if dist > reach + M1.tolerance then
		return false
	end
	if math.abs((targetPos - attackerPos).Y) > 4 then
		return true -- above / below (air combos): distance is the check
	end
	return CombatRules.inFront(attackerPos, look, targetPos, -0.35)
end

-- How hard a moving body hits a wall: 0 = it does not break anything.
function CombatRules.smashPower(speed: number, knocked: boolean, flying: boolean): number
	local S = CombatConfig.Smash
	if knocked and speed >= S.knockedSpeed then
		return S.power
	end
	if flying and speed >= S.flySpeed then
		return S.power
	end
	return 0
end

-- Velocity of a thrown car along `dir` (any length; flat fallback when zero).
function CombatRules.carThrow(dir: Vector3): Vector3
	local C = CombatConfig.Car
	local d = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.new(0, 0, -1)
	return d * C.throwSpeed + Vector3.new(0, C.throwLift, 0)
end

-- Vertical speed that brings a body hovering on the eye beams to `goal` studs over the ground.
-- `height` nil = no ground in reach: sink.
function CombatRules.hoverClimb(height: number?, goal: number): number
	local T = CombatConfig.Thrust
	if height == nil then
		return -T.sink
	end
	return math.clamp((goal - height) * 3, -T.sink, T.climb)
end

-- How dark a blinded player's screen is (0..1): black, a little light near the end, then it clears.
function CombatRules.blindness(left: number, clearSeconds: number): number
	if left >= clearSeconds then
		return 1
	elseif left >= 0 then
		return 0.86 + 0.14 * left / clearSeconds
	end
	return math.max(0.86 * (1 + left / clearSeconds), 0)
end

return CombatRules

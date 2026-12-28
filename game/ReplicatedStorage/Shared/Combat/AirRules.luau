--!strict
-- The fight up in the air, without Instances: when each answer is allowed and what it is worth. AirBrawl (server) decides
-- with these; the client asks the same to show what can be done now.
--   chase    Dash right after a final: after the victim, one more blow; after the final down, down with it to the street
--   recover  Dash while thrown: stops there, ready to answer
--   clash    two who punch each other at the same moment trade blows; whoever presses more wins
--   parry    the guard raised just before a punch: under it, and out behind
--   leap     who cannot fly jumps at somebody in the air and stays up while the blows land

local BrawlData = require(script.Parent.BrawlData)
local CombatConfig = require(script.Parent.CombatConfig)

local AirRules = {}

AirRules.CHASE = { window = 0.5, share = 0.6, speed = 215, runMax = 0.8, contact = 0.2, standoff = 3, keep = 11.5, stun = 0.8, radius = 7, power = 45 }
AirRules.RECOVER = { from = 0.2, to = 1.15, cooldown = 4, iframes = 0.2, seconds = 0.3 }
AirRules.CLASH = {
	window = 0.2, reach = 14, face = 0.35, seconds = 1.6, setUp = 0.2, beat = 0.15, apart = 7, rise = 3.4, turn = math.rad(36),
	press = 0.1, cap = 12, draw = 1, cooldown = 12, damage = 12, stun = 0.9, knock = 88, part = 44, partStun = 0.4,
}
AirRules.PARRY = { window = 0.2, cooldown = 6, stun = 0.6, iframes = 0.4, speed = 130, behind = 3.6, under = 4.5 }
AirRules.LEAP = { range = 45, slack = 7, cone = 0.88, speed = 95, seconds = 0.75, cooldown = 6, standoff = 3.6 }
-- Seconds somebody who does not fly hangs there: after arriving or landing a blow, after the last of a combo, after a miss.
AirRules.HANG = { blow = 0.85, final = 0.6, miss = 0.2 }
-- A body thrown down that meets the street this soon opens it; one that flew stops flying.
AirRules.FALL = { seconds = 1.3, scale = 1.15, radius = 6, power = 40, stun = 0.75 }

-- Which of the three ends: asked with the keys (`up`, `down`), else where the camera looks (`lookY`, touch and gamepad).
function AirRules.final(up: boolean, down: boolean, lookY: number?): string
	if up ~= down then
		return if up then "up" else "down"
	elseif lookY then
		return if lookY < -0.45 then "down" elseif lookY > 0.35 then "up" else "front"
	end
	return "front"
end

-- What a client may ask for the end of a combo (true = an old jump held).
function AirRules.wanted(asked: any): string
	if asked == true or asked == "up" then
		return "up"
	end
	return if asked == "down" then "down" else "front"
end

-- The end of the blow that follows a final: down after up, on the same way after the front one.
function AirRules.follow(mode: string): string
	return if mode == "up" then "down" else "front"
end

function AirRules.chaseDamage(): number
	return CombatConfig.M1.damage[4] * AirRules.CHASE.share
end

function AirRules.canRecover(thrownAt: number?, readyAt: number, now: number): boolean
	local R = AirRules.RECOVER
	return thrownAt ~= nil and now >= thrownAt + R.from and now <= thrownAt + R.to and now >= readyAt
end

-- Do two people look at each other? (their ways, flat or not, and the line from the first to the second)
function AirRules.faceToFace(lookA: Vector3, lookB: Vector3, line: Vector3): boolean
	if line.Magnitude > AirRules.CLASH.reach then
		return false
	end
	local flat = Vector3.new(line.X, 0, line.Z)
	if flat.Magnitude < 0.8 then
		return true -- one over the other: there is no front
	end
	local way = flat.Unit
	return lookA:Dot(way) > AirRules.CLASH.face and lookB:Dot(-way) > AirRules.CLASH.face
end

-- Counts one press of the exchange. Faster than a hand can press does not count.
export type Presses = { count: number, last: number }
function AirRules.press(p: Presses, now: number): boolean
	local C = AirRules.CLASH
	if now - p.last < C.press or p.count >= C.cap then
		return false
	end
	p.count += 1
	p.last = now
	return true
end

-- 1: the first won, -1: the second, 0: nobody.
function AirRules.winner(a: number, b: number): number
	if math.abs(a - b) <= AirRules.CLASH.draw then
		return 0
	end
	return if a > b then 1 else -1
end

function AirRules.parries(guardAt: number?, readyAt: number, now: number): boolean
	return guardAt ~= nil and now - guardAt <= AirRules.PARRY.window and now >= readyAt
end

-- May somebody at `from`, looking along `look`, jump at `to`? `slack`: what the server forgives.
function AirRules.canLeap(from: Vector3, look: Vector3, to: Vector3, slack: number?): boolean
	local L = AirRules.LEAP
	local d = to - from
	if d.Magnitude > L.range + (slack or 0) or d.Y < BrawlData.SKY - 5 then
		return false
	end
	return slack ~= nil or d.Unit:Dot(look) >= L.cone
end

return AirRules

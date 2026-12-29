--!strict
-- The passive of a fighter (VariantData, HeroData: passive.id), without Instances. CombatService asks here on every hit.
--   adrenaline  blows landed one after another raise the damage, a little each
--   siege       buildings and structures take more
--   predator    a blow that lands makes its owner faster for a moment
--   reading     several blows from the same fighter in a row: that fighter hurts less while it goes on
--   momentum    blows landed fill a bar; full, the next strong move breaks a guard and shoves whoever is around. A strong
--               move that catches nobody takes part of it, and so does time without landing one. Never more damage
--   sense       feels a blow meant for him a moment before (WebLine.warn). A dash at that moment is a perfect dodge: that blow
--               does nothing, he is quicker for a while and may answer at once. Never by itself, never from what hits an area

local Passives = {}

export type Read = { count: number, untilT: number }
export type Memo = { stacks: number, stackUntil: number, reads: { [any]: Read }, momentum: number, landedAt: number }

Passives.ADRENALINE = { step = 0.04, max = 7, seconds = 4 } -- up to +28%
Passives.SIEGE = { power = 1.4, radius = 1.2 }
Passives.PREDATOR = { speed = 1.25, flight = 1.15, seconds = 3 }
Passives.READING = { blows = 4, seconds = 5, taken = 0.7 } -- 30% less

Passives.SENSE = { window = 0.32, again = 2.4, speed = 1.25, seconds = 2.5, answer = 1.1 } -- window: s between the dash and the blow; answer: s to press the punch

Passives.MOMENTUM = { blow = 0.125, miss = 0.35, rest = 3.5, drain = 0.18, knock = 1.2, shove = 9 } -- drain: a second, after `rest`

function Passives.new(): Memo
	return { stacks = 0, stackUntil = 0, reads = {}, momentum = 0, landedAt = -math.huge }
end

-- Damage multiplier of whoever strikes.
function Passives.outgoing(id: string?, m: Memo, now: number): number
	if id == "adrenaline" and now < m.stackUntil then
		return 1 + m.stacks * Passives.ADRENALINE.step
	end
	return 1
end

-- Damage multiplier of whoever is struck by `from`.
function Passives.incoming(id: string?, m: Memo, from: any, now: number): number
	local r = if id == "reading" then m.reads[from] else nil
	return if r and now < r.untilT and r.count >= Passives.READING.blows then Passives.READING.taken else 1
end

-- A blow of theirs landed.
function Passives.landed(id: string?, m: Memo, now: number)
	if id == "adrenaline" then
		local rule = Passives.ADRENALINE
		m.stacks = if now < m.stackUntil then math.min(m.stacks + 1, rule.max) else 1
		m.stackUntil = now + rule.seconds
	elseif id == "momentum" then
		m.momentum = math.min(m.momentum + Passives.MOMENTUM.blow, 1)
		m.landedAt = now
	end
end

-- A strong move of theirs caught nobody.
function Passives.missed(id: string?, m: Memo)
	if id == "momentum" then
		m.momentum = math.max(m.momentum - Passives.MOMENTUM.miss, 0)
	end
end

-- Time without landing a blow.
function Passives.rest(id: string?, m: Memo, now: number, dt: number)
	if id == "momentum" and now - m.landedAt > Passives.MOMENTUM.rest then
		m.momentum = math.max(m.momentum - Passives.MOMENTUM.drain * dt, 0)
	end
end

-- Uses a full bar. False: it is not full.
function Passives.spend(id: string?, m: Memo): boolean
	if id ~= "momentum" or m.momentum < 0.999 then
		return false
	end
	m.momentum = 0
	return true
end

-- They took a blow from `from`. True: with this one they have just read that fighter.
function Passives.struck(id: string?, m: Memo, from: any, now: number): boolean
	if id ~= "reading" then
		return false
	end
	local r = m.reads[from]
	if r == nil or now >= r.untilT then
		r = { count = 0, untilT = 0 }
		m.reads[from] = r
	end
	r.count += 1
	r.untilT = now + Passives.READING.seconds
	return r.count == Passives.READING.blows
end

-- What reaches a building: power, radius.
function Passives.siege(id: string?, power: number, radius: number): (number, number)
	if id == "siege" then
		return power * Passives.SIEGE.power, radius * Passives.SIEGE.radius
	end
	return power, radius
end

return Passives

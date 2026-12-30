--!strict
-- The passive of a fighter (VariantData, HeroData: passive.id), without Instances. CombatService asks here on every hit.
--   adrenaline  blows landed one after another raise the damage, a little each
--   siege       buildings and structures take more
--   predator    a blow that lands makes its owner faster for a moment
--   reading     several blows from the same fighter in a row: that fighter hurts less while it goes on
--   momentum    blows landed fill a bar; full, the next strong move breaks a guard and shoves whoever is around. A strong
--               move that catches nobody takes part of it, and so does time without landing one. Never more damage
--   mercy       whoever has little health left takes more from him
--   sense       feels a blow meant for him, a charge or a thrown thing before it comes (WebLine). Reflex: every `reflex` seconds
--               the first blow by hand misses him by itself, even in the middle of a combo. A dash just before a blow is
--               a perfect dodge: the same, and `perfect` seconds off the wait. After both he may answer at once, harder
--               after the dodge. Never from what hits an area, a grip he is already in, or (the reflex) a special

local Passives = {}

export type Read = { count: number, untilT: number }
export type Memo = { stacks: number, stackUntil: number, reads: { [any]: Read }, momentum: number, landedAt: number }

Passives.ADRENALINE = { step = 0.04, max = 7, seconds = 4 } -- up to +28%
Passives.SIEGE = { power = 1.4, radius = 1.2 }
Passives.PREDATOR = { speed = 1.25, flight = 1.15, seconds = 3 }
Passives.READING = { blows = 4, seconds = 5, taken = 0.7 } -- 30% less

Passives.MERCY = { below = 0.35, damage = 1.25 } -- under 35% of the health: 25% more

Passives.SENSE = {
	window = 0.45, again = 2.4, -- s between the dash and the blow; from one perfect dodge to the next
	reflex = 10, perfect = 4, -- s: the wait of the reflex, and what a perfect dodge takes off it
	speed = 1.25, seconds = 2.5, brief = 1.2, answer = 1.3, -- quicker for so long (brief: after the reflex); s to press the punch
	safe = 0.4, slip = 58, slipSeconds = 0.17, -- the reflex: s nothing touches him, and the step aside that takes him out of the combo
	ahead = 0.75, closing = 45, wide = 9, -- a charge or a shot is felt so many s before; studs/s of whoever charges; how near a shot must pass
}

Passives.MOMENTUM = { blow = 0.125, miss = 0.35, rest = 3.5, drain = 0.18, knock = 1.2, shove = 9 } -- drain: a second, after `rest`

function Passives.new(): Memo
	return { stacks = 0, stackUntil = 0, reads = {}, momentum = 0, landedAt = -math.huge }
end

-- Damage multiplier of whoever strikes. `left` = the share of health the one struck still has.
function Passives.outgoing(id: string?, m: Memo, now: number, left: number?): number
	if id == "adrenaline" and now < m.stackUntil then
		return 1 + m.stacks * Passives.ADRENALINE.step
	elseif id == "mercy" and left and left <= Passives.MERCY.below then
		return Passives.MERCY.damage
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

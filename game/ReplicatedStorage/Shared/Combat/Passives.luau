--!strict
-- The passive of each variant (VariantData: passive.id), without Instances. CombatService asks here on every hit.
--   adrenaline  blows landed one after another raise the damage, a little each
--   siege       buildings and structures take more
--   predator    a blow that lands makes its owner faster for a moment
--   reading     several blows from the same fighter in a row: that fighter hurts less while it goes on

local Passives = {}

export type Read = { count: number, untilT: number }
export type Memo = { stacks: number, stackUntil: number, reads: { [any]: Read } }

Passives.ADRENALINE = { step = 0.04, max = 7, seconds = 4 } -- up to +28%
Passives.SIEGE = { power = 1.4, radius = 1.2 }
Passives.PREDATOR = { speed = 1.25, flight = 1.15, seconds = 3 }
Passives.READING = { blows = 4, seconds = 5, taken = 0.7 } -- 30% less

function Passives.new(): Memo
	return { stacks = 0, stackUntil = 0, reads = {} }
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
	end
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

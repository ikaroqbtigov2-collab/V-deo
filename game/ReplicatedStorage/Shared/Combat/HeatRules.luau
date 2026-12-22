--!strict
-- How hot the laser hero's eyes are. Pure: callers pass the time. 1 = overheated: no laser for
-- Heat.overheatSeconds and blind for the first Heat.blindSeconds of them.

local CombatConfig = require(script.Parent.CombatConfig)

local HEAT = CombatConfig.Heat

local HeatRules = {}

export type Heat = {
	value: number, -- 0..1
	usedAt: number,
	overheatUntil: number,
	blindUntil: number,
}

function HeatRules.new(): Heat
	return { value = 0, usedAt = -math.huge, overheatUntil = 0, blindUntil = 0 }
end

function HeatRules.overheated(h: Heat, now: number): boolean
	return now < h.overheatUntil
end

-- Heats the eyes. Returns true the moment they overheat.
function HeatRules.add(h: Heat, amount: number, now: number): boolean
	if HeatRules.overheated(h, now) then
		return false
	end
	h.usedAt = now
	h.value = math.min(h.value + math.max(amount, 0), 1)
	if h.value < 1 then
		return false
	end
	h.overheatUntil = now + HEAT.overheatSeconds
	h.blindUntil = now + HEAT.blindSeconds
	return true
end

-- Cools them: by themselves a moment after the last use; while overheated the gauge empties in step
-- with the time left.
function HeatRules.cool(h: Heat, now: number, dt: number)
	if h.overheatUntil > 0 then
		if now < h.overheatUntil then
			h.value = math.max((h.overheatUntil - now) / HEAT.overheatSeconds, HEAT.after)
			return
		end
		h.overheatUntil = 0
		h.value = HEAT.after
	end
	if now - h.usedAt >= HEAT.coolDelay then
		h.value = math.max(h.value - HEAT.coolPerSecond * dt, 0)
	end
end

return HeatRules

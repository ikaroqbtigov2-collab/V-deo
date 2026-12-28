--!strict
-- The paralysis of El Colorado's squeeze horn, without Instances: who is held, until when, and the damage kept
-- meanwhile. Nothing is taken from the health while it lasts; every hit is written down once, with the damage it
-- would have done, under whoever gave it. `release` hands the list over a single time: a second call gets nothing.

local FreezeRules = {}

FreezeRules.IMMUNITY = 9 -- seconds after a paralysis in which the same body cannot be paralysed again
FreezeRules.MAX_SECONDS = 4 -- no source may hold anybody longer than this, whatever its numbers say

export type Entry = { who: any, amount: number, hits: number, order: number }
export type Hold = { untilT: number, startT: number, by: any, entries: { [any]: Entry }, count: number, hits: number, total: number, open: boolean,
	struck: ((by: any) -> ())?, -- told of every blow kept (ColoradoKit)
}

function FreezeRules.new(by: any, now: number, seconds: number): Hold
	return {
		by = by, startT = now, untilT = now + math.clamp(seconds, 0, FreezeRules.MAX_SECONDS),
		entries = {}, count = 0, hits = 0, total = 0, open = true,
	}
end

function FreezeRules.canFreeze(hold: Hold?, readyAt: number, now: number): boolean
	return hold == nil and now >= readyAt
end

-- Writes one hit down. False: nothing to keep (over already, or not a real amount).
function FreezeRules.store(hold: Hold, who: any, amount: number): boolean
	if not hold.open or amount ~= amount or amount <= 0 or amount == math.huge then
		return false
	end
	local entry = hold.entries[who]
	if entry == nil then
		hold.count += 1
		entry = { who = who, amount = 0, hits = 0, order = hold.count }
		hold.entries[who] = entry
	end
	entry.amount += amount
	entry.hits += 1
	hold.hits += 1
	hold.total += amount
	return true
end

-- The sum, once. The list goes from who did least to who did most: the last one gets the credit of a defeat.
function FreezeRules.release(hold: Hold): (number, { Entry })
	if not hold.open then
		return 0, {}
	end
	hold.open = false
	local list = {}
	for _, entry in hold.entries do
		table.insert(list, entry)
	end
	table.sort(list, function(a: Entry, b: Entry)
		return if a.amount ~= b.amount then a.amount < b.amount else a.order > b.order
	end)
	return hold.total, list
end

return FreezeRules

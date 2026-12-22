--!strict
-- Pure team draft. Receives candidates, returns who is a variant and who is a hero.
-- Players who were variants last match get a lower weight (cfg.RepeatVariantWeight).

export type Candidate = { id: any, wasVariant: boolean }

local TeamDraft = {}

-- Random subset of `total` ids (used when more players are waiting than fit in a match).
function TeamDraft.selectParticipants(ids: { any }, total: number, rng: Random): { any }
	local pool = table.clone(ids)
	for i = #pool, 2, -1 do
		local j = rng:NextInteger(1, i)
		pool[i], pool[j] = pool[j], pool[i]
	end
	local out = {}
	for i = 1, math.min(total, #pool) do
		out[i] = pool[i]
	end
	return out
end

-- Weighted sampling without replacement (Efraimidis-Spirakis): key = u^(1/w), take the largest.
function TeamDraft.draft(candidates: { Candidate }, variantCount: number, repeatWeight: number, rng: Random): ({ any }, { any })
	assert(variantCount >= 1 and variantCount < #candidates, `cannot draft {variantCount} variants out of {#candidates}`)
	assert(repeatWeight > 0 and repeatWeight <= 1, "repeatWeight must be in (0, 1]")
	local keyed = {}
	for index, candidate in candidates do
		local weight = if candidate.wasVariant then repeatWeight else 1
		local u = math.max(rng:NextNumber(), 1e-12)
		table.insert(keyed, { id = candidate.id, key = u ^ (1 / weight), index = index })
	end
	table.sort(keyed, function(a, b)
		if a.key == b.key then
			return a.index < b.index
		end
		return a.key > b.key
	end)
	local variants, heroes = {}, {}
	for i, entry in keyed do
		if i <= variantCount then
			table.insert(variants, entry.id)
		else
			table.insert(heroes, entry.id)
		end
	end
	return variants, heroes
end

return TeamDraft

--!strict
-- Pure: picks `count` variant ids for one team, distinct while there are enough; when the team is
-- bigger than the list, every variant is dealt once before any repeats. Order of `variantIds` must be
-- stable (sort it before calling) so a seeded Random gives repeatable results in tests.

local VariantPicker = {}

function VariantPicker.pick(variantIds: { string }, count: number, rng: Random): { string }
	assert(#variantIds > 0, "no variants")
	local out: { string } = {}
	while #out < count do
		local pool = table.clone(variantIds)
		for i = 1, math.min(count - #out, #pool) do
			local j = rng:NextInteger(i, #pool)
			pool[i], pool[j] = pool[j], pool[i]
			table.insert(out, pool[i])
		end
	end
	return out
end

return VariantPicker

--!strict
-- Pure: picks `count` distinct variant ids for one team. Order of `variantIds` must be stable
-- (sort it before calling) so a seeded Random gives repeatable results in tests.

local VariantPicker = {}

function VariantPicker.pick(variantIds: { string }, count: number, rng: Random): { string }
	assert(count <= #variantIds, `not enough variants: need {count}, have {#variantIds}`)
	local pool = table.clone(variantIds)
	local out = {}
	for i = 1, count do
		local j = rng:NextInteger(i, #pool)
		pool[i], pool[j] = pool[j], pool[i]
		out[i] = pool[i]
	end
	return out
end

-- Fake names shown by the roulette before it lands on `result` (purely cosmetic).
function VariantPicker.rouletteReel(variantIds: { string }, result: string, length: number, rng: Random): { string }
	local reel = {}
	for i = 1, length - 1 do
		reel[i] = variantIds[rng:NextInteger(1, #variantIds)]
	end
	reel[length] = result
	return reel
end

return VariantPicker

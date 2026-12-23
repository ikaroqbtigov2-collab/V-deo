--!strict
-- Buying credits with Robux: written, tested and OFF. Nothing is shown or sold while Enabled is false.
-- To open it: create the developer products in the Creator Dashboard, put their numbers in `id`, then Enabled = true.
-- Only fixed amounts. No paid draw, box or roulette, ever: the variant roulette is free and nobody can pay to change it.

export type Pack = { id: number, name: string, credits: number }

local RobuxConfig = {
	Enabled = false,
	-- id 0 = this product does not exist yet
	Packs = {
		{ id = 0, name = "600 créditos", credits = 600 },
		{ id = 0, name = "1.500 créditos", credits = 1500 },
		{ id = 0, name = "4.000 créditos", credits = 4000 },
	} :: { Pack },
	Remember = 100, -- receipts kept in the profile, so none is paid out twice
}

-- What may be sold right now.
function RobuxConfig.forSale(): { Pack }
	local out = {}
	if RobuxConfig.Enabled then
		for _, pack in RobuxConfig.Packs do
			if pack.id > 0 then
				table.insert(out, pack)
			end
		end
	end
	return out
end

return RobuxConfig

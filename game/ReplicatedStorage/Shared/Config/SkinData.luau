--!strict
-- Skins: other looks for a character, plus each character's default look ("Default").
-- Skins only change looks and effect colour, never strength. Price comes from the rarity table.
local Types = require(script.Parent.Parent.Types)

local RARITY_PRICE: { [Types.Rarity]: number } = {
	Common = 600,
	Rare = 1500,
	Legendary = 4000,
}

local RARITY_NAME: { [Types.Rarity]: string } = {
	Common = "Comum",
	Rare = "Rara",
	Legendary = "Lendária",
}

-- None for sale now: every hero and variant is a whole rig (its data's `rig`), so its skins have to be
-- whole rigs too. The old ones were pieces over the old bodies and left with them.
local list: { Types.SkinDef } = {}

local byId: { [string]: Types.SkinDef } = {}
for _, def in list do
	byId[def.id] = def
end

local SkinData = {
	DEFAULT_ID = "Default",
	RarityPrice = RARITY_PRICE,
	RarityName = RARITY_NAME,
	List = list,
	ById = byId,
}

function SkinData.forOwner(ownerId: string): { Types.SkinDef }
	local out = {}
	for _, def in list do
		if def.owner == ownerId then
			table.insert(out, def)
		end
	end
	return out
end

return SkinData

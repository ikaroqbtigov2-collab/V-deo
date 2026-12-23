--!strict
-- Skins: other looks for a character, plus each character's default look ("Default").
-- Skins only change looks and effect colour, never strength. Price comes from the rarity table.
local HeroData = require(script.Parent.HeroData) :: any
local VariantData = require(script.Parent.VariantData) :: any
local Types = require(script.Parent.Parent.Types)

local RARITY_PRICE: { [Types.Rarity]: number } = {
	Common = 600,
	Rare = 1500,
	Special = 2500,
	Legendary = 4000,
}

local RARITY_NAME: { [Types.Rarity]: string } = {
	Common = "Comum",
	Rare = "Rara",
	Special = "Especial",
	Legendary = "Lendária",
}

-- Every hero and variant is a whole rig (its data's `rig`), so its skins are whole bodies too: another rig in
-- ReplicatedStorage (`rig`), or the player's own avatar (`avatar`). Everybody has "Yourself".
local list: { Types.SkinDef } = {}
for _, group in { { kind = "Hero", data = HeroData }, { kind = "Variant", data = VariantData } } :: { any } do
	local owners = {}
	for _, def in group.data do
		table.insert(owners, def)
	end
	table.sort(owners, function(a, b)
		return a.order < b.order
	end)
	for _, def in owners do
		table.insert(list, {
			id = `Yourself_{def.id}`, owner = def.id, ownerKind = group.kind, name = "Yourself",
			theme = `Você mesmo, com o seu avatar do Roblox e os golpes de {def.name}.`,
			rarity = "Special", price = RARITY_PRICE.Special, palette = def.palette, avatar = true,
		})
	end
end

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

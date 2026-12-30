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

-- Skins with a body of their own, by whose they are: `rig` is the model's name in HeroRigs or VariantRigs.
local RIGS: { [string]: { { id: string, name: string, theme: string, rarity: Types.Rarity, rig: string, film: any? } } } = {
	Flare = {
		{ id = "FlarePim", name = "Pim", theme = "Baixinho e cabeçudo, com o uniforme e os lasers do Fulgor.", rarity = "Rare", rig = "PimFlare" },
	},
	Magnet = {
		{ id = "MagnetCharlie", name = "Charlie", theme = "O capacete, a capa e os golpes do Ímã, com a cabeça do Charlie.", rarity = "Rare", rig = "MagnetCharlie" },
	},
	WebMan = {
		{
			id = "WebManMiles", name = "Miles", theme = "Capuz, jaqueta e tênis. Animado a 12 quadros por segundo, com borrões desenhados nos golpes.",
			rarity = "Legendary", rig = "WebManMiles",
			film = { -- colours of his own clothes: jacket sleeve down to the red cuff; trousers down to the shoe
				rate = 12, ink = Color3.fromHex("07090c"),
				arm = { Color3.fromHex("2b6572"), Color3.fromHex("1f4c59"), Color3.fromHex("12303b"), Color3.fromHex("a3161c") },
				leg = { Color3.fromHex("2a2825"), Color3.fromHex("151416"), Color3.fromHex("b3161f"), Color3.fromHex("d9d6d2") },
			},
		},
	},
	Butcher = {
		{ id = "ButcherPrisonBean", name = "Prison Bean Hair", theme = "O corpo e os golpes do Prisioneiro, careca, com um único fio de cabelo.", rarity = "Rare", rig = "PrisonBean" },
	},
}

-- Skins only the administrator has (AdminRules.isAdmin, on the server), for every character. Never sold.
local ADMIN: { { id: string, name: string, theme: string, rig: string } } = {
	{ id = "MysticBe", name = "Mystic Bê", theme = "Baixinho, só do ADM.", rig = "MysticBe" },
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
		for _, own in RIGS[def.id] or {} do
			table.insert(list, {
				id = own.id, owner = def.id, ownerKind = group.kind, name = own.name, theme = own.theme,
				rarity = own.rarity, price = RARITY_PRICE[own.rarity], palette = def.palette, rig = own.rig, film = own.film,
			})
		end
		table.insert(list, {
			id = `Yourself_{def.id}`, owner = def.id, ownerKind = group.kind, name = "Yourself",
			theme = `Você mesmo, com o seu avatar do Roblox e os golpes de {def.name}.`,
			rarity = "Special", price = RARITY_PRICE.Special, palette = def.palette, avatar = true,
		})
		for _, own in ADMIN do
			table.insert(list, {
				id = `{own.id}_{def.id}`, owner = def.id, ownerKind = group.kind, name = own.name,
				theme = `{own.theme} Usa os golpes de {def.name}.`,
				rarity = "Legendary", price = 0, palette = def.palette, rig = own.rig, admin = true,
			})
		end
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

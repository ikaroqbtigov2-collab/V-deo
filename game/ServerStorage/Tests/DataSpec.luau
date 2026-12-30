--!strict
-- Game data: validator passes on the real data and catches broken data.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local Config = Shared.Config
	local Validator = t.fresh(Shared.Util.DataValidator)
	local heroes = t.fresh(Config.HeroData)
	local variants = t.fresh(Config.VariantData)
	local skins = t.fresh(Config.SkinData)
	local assets = t.fresh(Config.AssetIds)

	t.test("dados reais passam limpos", function()
		local report = Validator.validate(heroes, variants, skins, assets, t.fresh(game:GetService("ReplicatedStorage").Shared.Config.EmoteData))
		t.ok(report.ok, "erros: " .. table.concat(report.errors, " | "))
	end)

	t.test("contagens da seção 3", function()
		local h, v, flying, ground = 0, 0, 0, 0
		for _, def in heroes do
			h += 1
			if def.flies then
				flying += 1
			else
				ground += 1
			end
		end
		for _ in variants do
			v += 1
		end
		t.eq(h, 5, "heróis")
		t.eq(v, 5, "variantes")
		t.eq(flying, 1, "só o Unbreakable voa sozinho")
		t.eq(ground, 4, "heróis com deslocamento próprio")
		for id, def in heroes do
			t.ok(type(def.travel) == "string" and type(def.rig) == "string", `{id}: deslocamento e rig`)
		end
		local sold, admin = 0, 0
		for _, skin in skins.List do
			if skin.admin then
				admin += 1
				t.eq(skin.price, 0, `{skin.id}: não tem preço`)
			else
				sold += 1
			end
		end
		t.eq(sold, 14, "skins: uma Yourself por personagem, a Charlie do Ímã, a Pim do Fulgor, a Miles do Web-Man e a Prison Bean Hair do Prisioneiro")
		t.eq(admin, 10, "Mystic Bê: uma por personagem, só do ADM")
	end)

	t.test("preços e vidas batem com a tabela", function()
		local expected = {
			Flare = { 0, 640 }, Magnet = { 0, 700 }, Colorado = { 0, 660 }, Unbreakable = { 0, 760 }, WebMan = { 0, 680 },
		}
		for id, pair in expected do
			t.eq(heroes[id].price, pair[1], `preço {id}`)
			t.eq(heroes[id].health, pair[2], `vida {id}`)
		end
		local variantHealth = { Tyrant = 1000, Butcher = 1450, Comet = 800, Ember = 900, Sinister = 1120 }
		for id, hp in variantHealth do
			t.eq(variants[id].health, hp, `vida {id}`)
		end
	end)

	t.test("validador acha id repetido, skin sem dono, preço errado e golpe faltando", function()
		local badHeroes = table.clone(heroes)
		local copy = table.clone(heroes.Flare)
		copy.abilities = table.clone(copy.abilities)
		copy.abilities.G = nil
		badHeroes.Flare = copy
		badHeroes.Tyrant = table.clone(variants.Tyrant) -- same id as a variant
		local badList = table.clone(skins.List)
		local orphan: any = {
			id = "OrphanSkin", name = "Teste", theme = "Teste", owner = "Nobody", ownerKind = "Hero",
			rarity = "Common", price = skins.RarityPrice.Common, palette = heroes.Magnet.palette,
		}
		table.insert(badList, orphan)
		local wrongPrice = table.clone(orphan)
		wrongPrice.owner = "Magnet"
		wrongPrice.id = "WrongPrice"
		wrongPrice.price = 1
		table.insert(badList, wrongPrice)
		local badSkins = table.clone(skins)
		badSkins.List = badList
		badSkins.ById = nil
		local report = Validator.validate(badHeroes, variants, badSkins, { Bad = "123" })
		t.ok(not report.ok, "deveria falhar")
		local all = table.concat(report.errors, "\n")
		t.ok(all:find("id repetido", 1, true), "não achou id repetido")
		t.ok(all:find("skin sem dono", 1, true), "não achou skin sem dono")
		t.ok(all:find("não bate com a raridade", 1, true), "não achou preço errado")
		t.ok(all:find("golpe faltando", 1, true), "não achou golpe faltando")
		t.ok(all:find("formato inválido", 1, true), "não achou asset id inválido")
	end)
end

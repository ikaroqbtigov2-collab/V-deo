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
		local report = Validator.validate(heroes, variants, skins, assets)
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
		t.eq(h, 8, "heróis")
		t.eq(v, 8, "variantes")
		t.eq(flying, 4, "heróis voadores")
		t.eq(ground, 4, "heróis terrestres")
		t.eq(#skins.List, 32, "skins")
	end)

	t.test("preços e vidas batem com a tabela", function()
		local expected = {
			Rookie = { 0, 650 }, Dash = { 0, 600 }, Skylark = { 1500, 580 }, Hook = { 2000, 620 },
			Bastion = { 3500, 850 }, Volt = { 4500, 600 }, Medic = { 5000, 600 }, Titan = { 7500, 900 },
		}
		for id, pair in expected do
			t.eq(heroes[id].price, pair[1], `preço {id}`)
			t.eq(heroes[id].health, pair[2], `vida {id}`)
		end
		local variantHealth = { Tyrant = 1000, Butcher = 1150, Comet = 800, Eclipse = 900, Ember = 900, Warden = 1100, Howl = 850, Mirror = 850 }
		for id, hp in variantHealth do
			t.eq(variants[id].health, hp, `vida {id}`)
		end
	end)

	t.test("validador acha id repetido, skin sem dono, preço errado e golpe faltando", function()
		local badHeroes = table.clone(heroes)
		local copy = table.clone(heroes.Rookie)
		copy.abilities = table.clone(copy.abilities)
		copy.abilities.G = nil
		badHeroes.Rookie = copy
		badHeroes.Tyrant = table.clone(variants.Tyrant) -- same id as a variant
		local badList = table.clone(skins.List)
		local orphan = table.clone(badList[1])
		orphan.id = "OrphanSkin"
		orphan.owner = "Nobody"
		table.insert(badList, orphan)
		local wrongPrice = table.clone(badList[2])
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

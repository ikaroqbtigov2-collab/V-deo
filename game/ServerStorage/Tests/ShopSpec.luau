--!strict
-- ShopService.check: the server's decision for every shop request (pure: no profile is touched).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

return function(t: any)
	local ShopService = t.fresh(ServerScriptService.Services.ShopService)
	local HeroData = t.fresh(ReplicatedStorage.Shared.Config.HeroData)
	local SkinData = t.fresh(ReplicatedStorage.Shared.Config.SkinData)

	local function profile(credits: number): { [string]: any }
		return { credits = credits, ownedHeroes = { Rookie = true, Dash = true }, ownedSkins = {}, equippedHero = "Rookie", equippedSkins = {} }
	end
	local function firstSkin(kind: string, owner: string?): any
		for _, s in SkinData.List do
			if s.ownerKind == kind and (owner == nil or s.owner == owner) then
				return s
			end
		end
		return nil
	end

	t.test("comprar herói: preço, saldo e repetição", function()
		local p = profile(100000)
		local ok, _, price = ShopService.check(p, false, "Buy", "Hero", "Skylark")
		t.ok(ok, "compra válida")
		t.eq(price, HeroData.Skylark.price, "cobra o preço do herói")
		t.eq((ShopService.check(p, false, "Buy", "Hero", "Rookie")), false, "herói grátis / já tem")
		t.eq((ShopService.check(profile(10), false, "Buy", "Hero", "Skylark")), false, "sem saldo")
		t.eq((ShopService.check(p, true, "Buy", "Hero", "Skylark")), false, "na partida não compra")
		t.eq((ShopService.check(p, false, "Buy", "Hero", "NaoExiste")), false, "id inválido")
	end)

	t.test("skin de herói só depois do herói; skin de variante sempre", function()
		local p = profile(100000)
		local locked = firstSkin("Hero", "Skylark")
		t.ok(locked, "existe skin da Cotovia")
		t.eq((ShopService.check(p, false, "Buy", "Skin", locked.id)), false, "sem o herói, não compra a skin")
		p.ownedHeroes.Skylark = true
		t.ok((ShopService.check(p, false, "Buy", "Skin", locked.id)), "com o herói, compra")
		local variantSkin = firstSkin("Variant")
		t.ok(variantSkin and (ShopService.check(p, false, "Buy", "Skin", variantSkin.id)), "skin de variante compra sem dono")
		p.ownedSkins[locked.id] = true
		t.eq((ShopService.check(p, false, "Buy", "Skin", locked.id)), false, "não compra duas vezes")
	end)

	t.test("equipar só o que tem", function()
		local p = profile(0)
		t.ok((ShopService.check(p, true, "Equip", "Hero", "Dash")), "equipa herói próprio (até na partida)")
		t.eq((ShopService.check(p, false, "Equip", "Hero", "Skylark")), false, "não equipa herói que não tem")
		local s = firstSkin("Hero", "Rookie")
		t.eq((ShopService.check(p, false, "Equip", "Skin", s.id)), false, "não equipa skin que não tem")
		p.ownedSkins[s.id] = true
		t.ok((ShopService.check(p, false, "Equip", "Skin", s.id)), "equipa skin própria")
		t.ok((ShopService.check(p, false, "Equip", "SkinDefault", "Rookie")), "volta ao padrão")
		t.eq((ShopService.check(p, false, "Equip", "SkinDefault", "x")), false, "padrão de personagem inválido")
		t.eq((ShopService.check(p, false, "Hack", "Hero", "Dash")), false, "ação inválida")
	end)

	t.test("snapshot só leva listas e strings", function()
		local p = profile(500)
		p.equippedSkins.Rookie = "RookieNightShift"
		local snap = ShopService.snapshot(p)
		t.eq(snap.credits, 500, "créditos")
		t.eq(#snap.ownedHeroes, 2, "heróis em lista")
		t.eq(snap.equippedSkins.Rookie, "RookieNightShift", "skin equipada")
	end)
end

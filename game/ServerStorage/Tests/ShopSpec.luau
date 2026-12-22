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

	t.test("prévia 3D: boneco inteiro no quadro e parado", function()
		local RigPreview = t.fresh(ReplicatedStorage.Shared.Lobby.RigPreview)
		local palette = HeroData.Rookie.palette
		local rig = RigPreview.build(palette, CFrame.Angles(0, RigPreview.YAW, 0))
		local cf, size = rig:GetBoundingBox()
		t.ok(size.Y > 5, "altura do boneco")
		local aspect = 374 / 240
		local cam = RigPreview.fit(cf.Position, size, aspect, RigPreview.FOV)
		local tanV = math.tan(math.rad(RigPreview.FOV) / 2)
		local inside = true
		for _, p in rig:GetChildren() do
			if p:IsA("BasePart") then
				for _, sx in { -1, 1 } do
					for _, sy in { -1, 1 } do
						for _, sz in { -1, 1 } do
							local corner = p.CFrame * Vector3.new(sx * p.Size.X / 2, sy * p.Size.Y / 2, sz * p.Size.Z / 2)
							local v = cam:PointToObjectSpace(corner)
							local depth = -v.Z
							if depth <= 0 or math.abs(v.Y) > depth * tanV or math.abs(v.X) > depth * tanV * aspect then
								inside = false
							end
						end
					end
				end
			end
		end
		t.ok(inside, "todas as peças dentro do quadro")
		local legs = rig:FindFirstChild("Left Leg") :: BasePart
		t.ok(legs.Position.Y > 0 and legs.Position.Y < 2, "pernas no chão (o modelo não gira em volta do tronco)")
		rig:Destroy()
		local src = ReplicatedStorage.Shared.Lobby.RigPreview :: ModuleScript
		t.ok(not string.find(src.Source, ":PivotTo(", 1, true), "sem PivotTo na prévia")
	end)

end

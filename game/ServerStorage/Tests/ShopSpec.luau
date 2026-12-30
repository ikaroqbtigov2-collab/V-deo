--!strict
-- ShopService.check: the server's decision for every shop request (pure: no profile is touched).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

return function(t: any)
	local ShopService = t.fresh(ServerScriptService.Services.ShopService)
	local HeroData = t.fresh(ReplicatedStorage.Shared.Config.HeroData)
	local SkinData = t.fresh(ReplicatedStorage.Shared.Config.SkinData)

	local function profile(credits: number): { [string]: any }
		return { credits = credits, ownedHeroes = { Flare = true }, ownedSkins = {}, equippedHero = "Flare", equippedSkins = {}, ownedEmotes = {}, emoteWheel = {} }
	end
	t.test("comprar herói: os dois são de graça, então nada é cobrado nem vendido", function()
		local p = profile(100000)
		for id, def in HeroData do
			t.eq(def.price, 0, `{id}: grátis`)
			t.eq((ShopService.check(p, false, "Buy", "Hero", id)), false, `{id}: não se compra o que já é de todos`)
		end
		t.eq((ShopService.check(p, false, "Buy", "Hero", "Skylark")), false, "herói que saiu do jogo")
		t.eq((ShopService.check(p, false, "Buy", "Hero", "NaoExiste")), false, "id inválido")
	end)

	t.test("skins antigas (peças sobre o corpo velho) não vendem mais", function()
		local p = profile(100000)
		for _, id in { "TyrantObsidian", "RookieNightShift" } do
			t.eq((ShopService.check(p, false, "Buy", "Skin", id)), false, `{id}: compra recusada`)
			t.eq((ShopService.check(p, false, "Equip", "Skin", id)), false, `{id}: não equipa`)
		end
	end)

	t.test("cada herói e cada variante tem a Yourself, um pouco cara", function()
		local VariantData = require(ReplicatedStorage.Shared.Config.VariantData) :: any
		for kind, data in { Hero = HeroData :: any, Variant = VariantData } do
			for id in data do
				local p = profile(2500)
				local skin = SkinData.ById[`Yourself_{id}`]
				t.ok(skin and skin.avatar and skin.name == "Yourself" and skin.owner == id and skin.ownerKind == kind, `{id} tem`)
				t.eq(skin.price, 2500, `{id}: preço`)
				p.ownedHeroes[id] = kind == "Hero"
				t.ok((ShopService.check(p, false, "Buy", "Skin", skin.id)), `{id}: compra`)
				p.credits = 2499
				t.eq((ShopService.check(p, false, "Buy", "Skin", skin.id)), false, `{id}: sem saldo não`)
				p.ownedSkins[skin.id] = true
				t.ok((ShopService.check(p, false, "Equip", "Skin", skin.id)), `{id}: equipa`)
				t.ok((ShopService.check(p, false, "Equip", "SkinDefault", id)), `{id}: volta à padrão`)
			end
		end
	end)

	t.test("Mystic Bê: só o ADM tem, em todos os personagens; ninguém compra, ganha ou veste sem ser ADM", function()
		local Profiles = t.fresh(ServerScriptService.Services.ProfileService)
		local n = 0
		for _, skin in SkinData.List do
			if not skin.admin then
				continue
			end
			n += 1
			local p = profile(100000)
			p.ownedHeroes[skin.owner] = true
			for _, admin in { true, false } do
				t.eq((ShopService.check(p, false, "Buy", "Skin", skin.id, true, admin)), false, `{skin.id}: não está à venda, nem na loja grátis`)
			end
			t.ok((ShopService.check(p, false, "Equip", "Skin", skin.id, false, true)), `{skin.id}: o ADM equipa`)
			p.ownedSkins[skin.id] = true -- even if a saved profile says so
			p.equippedSkins[skin.owner] = skin.id
			t.eq((ShopService.check(p, false, "Equip", "Skin", skin.id, true, false)), false, `{skin.id}: outro não equipa`)
			t.eq(table.find(ShopService.snapshot(p, true).ownedSkins, skin.id), nil, `{skin.id}: a loja dos outros não mostra`)
			t.eq(ShopService.snapshot(p, true).equippedSkins[skin.owner], nil, `{skin.id}: nem como equipada`)
			t.ok(table.find(ShopService.snapshot(p, false, true).ownedSkins, skin.id), `{skin.id}: a do ADM mostra`)
			t.eq(Profiles.wearable(p.equippedSkins, false)[skin.owner], nil, `{skin.id}: sai de quem deixou de ser ADM`)
			t.eq(Profiles.wearable(p.equippedSkins, true)[skin.owner], skin.id, `{skin.id}: fica no ADM`)
		end
		local people = 0
		for _, data in { HeroData, require(ReplicatedStorage.Shared.Config.VariantData) } :: { any } do
			for _ in data do
				people += 1
			end
		end
		t.eq(n, people, "uma por personagem")
		local p = profile(0)
		ShopService.unlockAll(p)
		t.eq(p.ownedSkins.MysticBe_Flare, nil, "pegar tudo não dá a skin do ADM")
	end)

	t.test("skins (duas de mentira): saldo, repetida, sem o herói, variante, e tudo que existe monta", function()
		local real = require(ReplicatedStorage.Shared.Config.SkinData) :: any
		local function fake(id: string, owner: string, kind: string): any
			return { id = id, name = id, theme = "Teste", owner = owner, ownerKind = kind, rarity = "Common", price = 600, palette = HeroData.Flare.palette }
		end
		real.ById.TestHero, real.ById.TestVariant = fake("TestHero", "Magnet", "Hero"), fake("TestVariant", "Tyrant", "Variant")
		local ok, err = pcall(function()
			local p = profile(10000)
			local could, why = ShopService.check(p, false, "Buy", "Skin", "TestHero")
			t.eq(could, false, "skin de herói que não tem")
			t.ok(string.find(why, "antes desta skin", 1, true), "diz o que falta")
			p.ownedHeroes.Magnet = true
			p.credits = 599
			could, why = ShopService.check(p, false, "Buy", "Skin", "TestHero")
			t.eq(could, false, "sem saldo")
			t.ok(string.find(why, "Faltam 1 ", 1, true), `diz quanto falta: {why}`)
			p.credits = 600
			local yes, _, price = ShopService.check(p, false, "Buy", "Skin", "TestHero")
			t.ok(yes and price == 600, "saldo certinho compra")
			t.eq((ShopService.check(p, true, "Buy", "Skin", "TestHero")), false, "na partida não compra")
			t.ok((ShopService.check(p, false, "Buy", "Skin", "TestVariant")), "skin de variante não pede herói")
			t.eq((ShopService.check(p, false, "Equip", "Skin", "TestHero")), false, "não equipa antes de comprar")
			p.ownedSkins.TestHero = true
			could, _, price = ShopService.check(p, false, "Buy", "Skin", "TestHero")
			t.ok(could == false and price == 0, "repetida não cobra")
			t.ok((ShopService.check(p, false, "Equip", "Skin", "TestHero")), "comprada equipa")
		end)
		real.ById.TestHero, real.ById.TestVariant = nil, nil
		t.ok(ok, tostring(err))
	end)

	t.test("Robux: desligado, sem ids, e um recibo nunca paga duas vezes", function()
		local RobuxConfig = t.fresh(ReplicatedStorage.Shared.Config.RobuxConfig)
		local RobuxService = t.fresh(ServerScriptService.Services.RobuxService)
		t.eq(RobuxConfig.Enabled, false, "desligado")
		t.eq(#RobuxConfig.forSale(), 0, "nada à venda")
		for _, pack in RobuxConfig.Packs do
			t.eq(pack.id, 0, `{pack.name}: id vazio`)
		end
		local packs = { { id = 77, name = "x", credits = 600 }, { id = 0, name = "y", credits = 9000 } }
		local p: any = { credits = 5, purchaseIds = {} }
		t.eq(RobuxService.apply(p, packs, 77, "a"), "granted", "primeiro recibo")
		t.eq(RobuxService.apply(p, packs, 77, "a"), "already", "o mesmo recibo de novo")
		t.eq(RobuxService.apply(p, packs, 0, "b"), "unknown", "id vazio não paga")
		t.eq(p.credits, 605, "saldo")
		for i = 1, 150 do
			RobuxService.apply(p, packs, 77, `n{i}`)
		end
		t.eq(#p.purchaseIds, RobuxConfig.Remember, "lista com limite")
	end)

	t.test("equipar só o que tem", function()
		local p = profile(0)
		t.eq((ShopService.check(p, false, "Equip", "Hero", "Magnet")), false, "não equipa herói que não tem")
		p.ownedHeroes.Magnet = true
		t.ok((ShopService.check(p, true, "Equip", "Hero", "Magnet")), "equipa herói próprio (até na partida)")
		t.eq((ShopService.check(p, false, "Equip", "Hero", "Skylark")), false, "herói que saiu do jogo")
		t.ok((ShopService.check(p, false, "Equip", "SkinDefault", "Flare")), "volta ao padrão")
		t.eq((ShopService.check(p, false, "Equip", "SkinDefault", "x")), false, "padrão de personagem inválido")
		t.eq((ShopService.check(p, false, "Hack", "Hero", "Magnet")), false, "ação inválida")
	end)

	t.test("snapshot só leva listas e strings", function()
		local p = profile(500)
		p.ownedHeroes.Magnet = true
		p.equippedSkins.Flare = "Default"
		local snap = ShopService.snapshot(p)
		t.eq(snap.credits, 500, "créditos")
		t.eq(#snap.ownedHeroes, 2, "heróis em lista")
		t.eq(snap.equippedSkins.Flare, "Default", "skin equipada")
	end)

	t.test("prévia 3D: boneco inteiro no quadro e parado", function()
		local RigPreview = t.fresh(ReplicatedStorage.Shared.Lobby.RigPreview)
		local palette = HeroData.Flare.palette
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

	t.test("personagem 3D: respira no lugar, vira para qualquer lado e nunca sai do quadro", function()
		local RigPreview = t.fresh(ReplicatedStorage.Shared.Lobby.RigPreview)
		local VariantData = t.fresh(ReplicatedStorage.Shared.Config.VariantData)
		local tanV = math.tan(math.rad(RigPreview.FOV) / 2)
		local all: { [string]: any } = {}
		for id, def in HeroData do
			all[id] = def
		end
		for id, def in VariantData do
			all[id] = def
		end
		for id, def in all do
			local view = Instance.new("ViewportFrame")
			local posed = RigPreview.live(view, def.palette, nil, true, def.rig)
			t.ok(view:FindFirstChild("Stand"), `{id}: tem o piso`)
			local cam = (view:FindFirstChild("PreviewCamera") :: Camera).CFrame
			local aspect = 372 / 236
			local head = posed.rig:FindFirstChild("Head") :: BasePart
			local foot = posed.rig:FindFirstChild("Left Leg") :: BasePart
			local moved, first = 0, head.Position
			local tall = 0
			for i = 0, 11 do
				posed.turn(RigPreview.YAW)
				posed.set(RigPreview.idle(i / 6))
				moved = math.max(moved, (head.Position - first).Magnitude)
				posed.turn(i / 12 * math.pi * 2)
				posed.set(RigPreview.idle(i / 6))
				t.ok(foot.Position.Y > 0.7 and foot.Position.Y < 1.3, `{id}: pés no piso ({foot.Position.Y})`)
				for _, p in posed.rig:GetChildren() do
					if p:IsA("BasePart") and p.Transparency < 1 then
						for _, c in { Vector3.new(1, 1, 1), Vector3.new(-1, 1, 1), Vector3.new(1, -1, 1), Vector3.new(-1, -1, 1), Vector3.new(1, 1, -1), Vector3.new(-1, 1, -1), Vector3.new(1, -1, -1), Vector3.new(-1, -1, -1) } do
							local v = cam:PointToObjectSpace(p.CFrame * (p.Size / 2 * c))
							local x, y = math.abs(v.X) / (-v.Z * tanV * aspect), math.abs(v.Y) / (-v.Z * tanV)
							tall = math.max(tall, y)
							t.ok(v.Z < 0 and x <= 1 and y <= 1, `{id}.{p.Name} fora do quadro`)
						end
					end
				end
			end
			t.ok(moved > 0.005 and moved < 0.5, `{id}: mexe pouco e no lugar ({moved})`)
			t.ok(tall > 0.75, `{id}: enche o quadro ({tall})`)
			view:Destroy()
		end
	end)

	t.test("prévia 3D da variante: o rig inteiro, vestido e ancorado", function()
		local RigPreview = t.fresh(ReplicatedStorage.Shared.Lobby.RigPreview)
		local VariantData = t.fresh(ReplicatedStorage.Shared.Config.VariantData)
		for id, def in VariantData do
			local rig = RigPreview.build(def.palette, CFrame.identity, nil, true, (def :: any).rig)
			local _, size = rig:GetBoundingBox()
			t.ok(size.Y > 5 and size.Y < 7 and size.X < 6, `{id}: tamanho {tostring(size)}`)
			t.ok(rig:FindFirstChildOfClass("Humanoid") and rig:FindFirstChildOfClass("Shirt"), `{id}: a roupa precisa do Humanoid`)
			local head = rig:FindFirstChild("Head") :: BasePart
			for _, d in rig:GetChildren() do
				if d:IsA("BasePart") then
					t.ok(d.Anchored, `{id}.{d.Name}: parado`)
					local w = if d:GetAttribute("Costume") then d:FindFirstChildWhichIsA("Weld") else nil
					if w and w.Part1 == head then
						t.ok((d.Position - head.Position).Magnitude < 1.6, `{id}.{d.Name}: na cabeça`)
					end
				end
			end
			rig:Destroy()
		end
	end)
end

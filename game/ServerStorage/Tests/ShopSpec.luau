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
		t.eq(#SkinData.List, 0, "nenhuma à venda")
		for _, id in { "TyrantObsidian", "RookieNightShift" } do
			t.eq((ShopService.check(p, false, "Buy", "Skin", id)), false, `{id}: compra recusada`)
			t.eq((ShopService.check(p, false, "Equip", "Skin", id)), false, `{id}: não equipa`)
		end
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

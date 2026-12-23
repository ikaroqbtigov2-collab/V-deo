--!strict
-- The scenes that stand outside the match: the variants' arrival, the winners and the room behind the shop.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local Entrance = t.fresh(Shared.Lobby.VariantEntrance)
	local ShopSet = t.fresh(Shared.Lobby.ShopSet)
	local Result = t.fresh(Shared.Lobby.ResultSet)
	local MatchConfig = t.fresh(Shared.Config.MatchConfig)
	local V = require(Shared.Config.VariantData) :: any
	local SITE = CFrame.new(0, 2600, 0)

	local function plastic(root: Instance): (number, string?)
		local n, odd = 0, nil
		for _, p in root:GetDescendants() do
			if p:IsA("BasePart") and p:FindFirstAncestorOfClass("Model") ~= nil then
				n += 1
				if not p.Anchored and p.Parent and p.Parent:FindFirstChildOfClass("Humanoid") == nil then
					odd = `{p:GetFullName()} solta`
				end
			end
		end
		return n, odd
	end

	t.test("entrada: tempos em ordem, e o servidor espera o mesmo tempo", function()
		t.ok(Entrance.NAME_AT < Entrance.LEAVE_AT and Entrance.LEAVE_AT < Entrance.DARK_AT and Entrance.DARK_AT < Entrance.SECONDS, "ordem")
		t.eq(MatchConfig.EntranceSeconds, Entrance.SECONDS, "MatchConfig.EntranceSeconds")
		for i = 1, Entrance.MAX do
			t.ok(Entrance.startsAt(i) < Entrance.NAME_AT, `variante {i} já saiu do rasgo quando os nomes aparecem`)
		end
	end)

	t.test("entrada: na formação ninguém fica em cima do outro", function()
		for _, portrait in { false, true } do
			for n = 1, Entrance.MAX do
				local slots = Entrance.slots(n, 0, portrait)
				t.eq(#slots, n, "um lugar para cada")
				for i = 1, n do
					for j = i + 1, n do
						local a, b = slots[i], slots[j]
						local apart = Vector2.new(a.x - b.x, a.y - b.y).Magnitude
						t.ok(apart > 0.25, `{i} e {j} de {n}: {apart}`)
						t.ok(math.abs(Entrance.depth(a.size) - Entrance.depth(b.size)) > 0.5 or apart > 0.6, `{i} e {j} de {n} na mesma distância`)
					end
				end
			end
		end
	end)

	t.test("entrada: a câmera anda sem pulo até eles passarem", function()
		for _, calm in { false, true } do
			local before: CFrame? = nil
			for k = 0, math.floor(Entrance.LEAVE_AT * 60) do
				local cf = Entrance.camera(SITE, k / 60, calm)
				t.ok(cf.Position.X == cf.Position.X, "posição válida")
				if before then
					t.ok((cf.Position - before.Position).Magnitude < 1.5, `sem pulo no quadro {k}`)
				end
				before = cf
			end
		end
	end)

	t.test("entrada: monta, toca em qualquer ordem e some inteira", function()
		local box = Instance.new("Folder")
		box.Name = "SceneSpecBox"
		box.Parent = Workspace
		local scene = Entrance.new(box, SITE, {
			{ palette = V.Tyrant.palette, rig = V.Tyrant.rig },
			{ palette = V.Ember.palette, rig = V.Ember.rig },
		}, { { palette = V.Comet.palette, rig = V.Comet.rig } }, 2)
		for _, at in { 0, 1, 3, 0.5, 5.5, 2 } do
			local cf, fov = scene.set(at, 16 / 9)
			t.ok(cf.Position.X == cf.Position.X and fov > 20 and fov < 100, `câmera em {at}`)
		end
		local n, odd = plastic(box)
		t.ok(n > 60 and n < 1400, `{n} peças`)
		t.eq(odd, nil, "nada solto")
		scene.destroy()
		t.eq(#box:GetChildren(), 0, "sobrou coisa da entrada")
		box:Destroy()
	end)

	t.test("entrada: na partida só as variantes dos jogadores, uma vez cada; multidão só no menu de teste", function()
		local box = Instance.new("Folder")
		box.Name = "SceneSpecBox"
		box.Parent = Workspace
		local function bodies(n: number, crowd: any?): number
			local list, count = {}, 0
			for i = 1, n do
				local def = ({ V.Tyrant, V.Ember, V.Comet, V.Butcher })[i]
				list[i] = { palette = def.palette, rig = def.rig }
			end
			local scene = Entrance.new(box, SITE, list, crowd)
			scene.set(3, 16 / 9)
			for _, d in box:GetDescendants() do
				count += if d:IsA("Humanoid") then 1 else 0
			end
			scene.destroy()
			return count
		end
		for n = 1, 4 do
			t.eq(bodies(n), n, `{n} jogadores`)
		end
		t.ok(bodies(2, { { palette = V.Comet.palette, rig = V.Comet.rig } }) > 6, "com multidão")
		box:Destroy()
		local source = (game:GetService("StarterPlayer") :: any).StarterPlayerScripts.Controllers.EntranceController.Source :: string
		t.ok(source:find("EntranceController.run(p.list, p.at, onDone)", 1, true), "a partida não pede multidão")
		t.ok(source:find("Cover.giveBackCamera, true)", 1, true), "o menu de teste pede")
	end)

	t.test("fim de partida: os vencedores não se atravessam, a câmera não pula e tudo some", function()
		for n = 1, 5 do
			for i = 1, n do
				for j = i + 1, n do
					t.ok((Result.spot(i, n).Position - Result.spot(j, n).Position).Magnitude > 3, `{i} e {j} de {n}`)
				end
			end
		end
		local box = Instance.new("Folder")
		box.Parent = Workspace
		local set = Result.new(box, { { palette = V.Tyrant.palette, rig = V.Tyrant.rig }, { palette = V.Ember.palette, rig = V.Ember.rig } })
		local before: CFrame? = nil
		for k = 0, 12 * 30 do
			local cf = set.set(k / 30, { device = "pc", w = 1280, h = 720, scale = 1 })
			t.ok(cf.Position.Y > 0.5, "acima do chão")
			t.ok(before == nil or (cf.Position - (before :: CFrame).Position).Magnitude < 2, `sem pulo em {k / 30}`)
			before = cf
		end
		set.destroy()
		t.eq(#box:GetChildren(), 0, "sobrou coisa")
		box:Destroy()
	end)

	t.test("loja: o cenário é liso, preso, sem colisão e com o palco livre", function()
		local box = Instance.new("Folder")
		local room = ShopSet.build(box)
		local n = 0
		for _, p in room:GetDescendants() do
			if p:IsA("BasePart") then
				n += 1
				t.ok(p.Material == Enum.Material.SmoothPlastic or p.Material == Enum.Material.Neon, "material")
				t.ok(p.Anchored and not p.CanCollide and not p.CanQuery, "preso e sem colisão")
				local low = p.Position.Y - p.Size.Y / 2
				local flat = math.max(math.abs(p.Position.X) - p.Size.X / 2, math.abs(p.Position.Z) - p.Size.Z / 2)
				t.ok(low < 0 and p.Position.Y < 0 or flat > 2.6, `peça no lugar do personagem em {p.Position}`)
			end
		end
		t.ok(n > 150 and n <= 420, `{n} peças`)
		box:Destroy()
	end)
end

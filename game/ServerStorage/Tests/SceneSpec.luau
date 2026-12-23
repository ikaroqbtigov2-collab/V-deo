--!strict
-- The scenes that stand outside the match: the variants' landing and the room behind the shop.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local Entrance = t.fresh(Shared.Lobby.VariantEntrance)
	local ShopSet = t.fresh(Shared.Lobby.ShopSet)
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

	t.test("entrada: a queda só desce e acaba no chão", function()
		for i = 1, 3 do
			local last = math.huge
			for k = 0, 60 do
				local h = Entrance.height(k / 60 * Entrance.landsAt(i), i)
				t.ok(h <= last + 1e-6 and h >= -1e-6, `variante {i}, passo {k}`)
				last = h
			end
			t.ok(math.abs(Entrance.height(Entrance.landsAt(i), i)) < 0.01, `variante {i} chega ao chão`)
			t.ok(Entrance.landsAt(i) < Entrance.NAME_AT, `variante {i} cai antes do nome`)
		end
		t.ok(Entrance.DARK_AT < Entrance.SECONDS and Entrance.SECONDS <= 3.5, "cerca de três segundos")
	end)

	t.test("entrada: as variantes não caem uma em cima da outra", function()
		for n = 2, 3 do
			for i = 1, n do
				for j = i + 1, n do
					t.ok((Entrance.spot(i, n).Position - Entrance.spot(j, n).Position).Magnitude > 4.2, `{i} e {j} de {n}`)
				end
			end
		end
	end)

	t.test("entrada: a câmera anda sem pulo, acima do chão, e sem tremor quando pedem", function()
		for n = 1, 3 do
			local before: CFrame? = nil
			for k = 0, math.floor(Entrance.SECONDS * 60) do
				local cf = Entrance.camera(SITE, n, k / 60, 0)
				t.ok(cf.Position.Y > SITE.Y + 0.3, `{n}: acima do chão`)
				if before then
					t.ok((cf.Position - before.Position).Magnitude < 1.2, `{n}: sem pulo no quadro {k}`)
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
		})
		for _, at in { 0, 1, 3, 0.5, 2 } do
			scene.set(at)
		end
		local n, odd = plastic(box)
		t.ok(n > 12 and n < 260, `{n} peças`)
		t.eq(odd, nil, "nada solto")
		scene.destroy()
		t.eq(#box:GetChildren(), 0, "sobrou coisa da entrada")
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

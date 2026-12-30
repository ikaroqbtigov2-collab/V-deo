--!strict
-- The cape in the wind: the sums (CapeSim), the piece on the rigs and the controller that joins them. Edit mode only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local CapeNet = t.fresh(Shared.Combat.CapeNet)
	local CapeSim = t.fresh(Shared.Combat.CapeSim)
	local CharacterBuilder = t.fresh(Shared.Character.CharacterBuilder)
	local SEWN = CapeNet.COLS * CapeNet.PINNED
	local COUNT = #CapeNet.REST
	local HEM = COUNT - CapeNet.COLS // 2
	local FAR = -math.huge

	local function body(torso: CFrame, swing: number): { any }
		local list = { { cf = torso, half = Vector3.new(1, 1, 0.5) } }
		for _, s in { -1, 1 } do
			local hip = torso * CFrame.new(0.5 * s, -1, 0) * CFrame.Angles(swing * s, 0, 0)
			table.insert(list, { cf = hip * CFrame.new(0, -1, 0), half = Vector3.new(0.5, 1, 0.5) })
		end
		return list
	end
	-- `speed` ahead (-Z) for `seconds`; each(cape, torso, blocks, i) after every frame
	local function run(speed: number, seconds: number, wind: number, fps: number, each: ((any, CFrame, { any }, number) -> ())?): (any, CFrame)
		local cape = CapeSim.new()
		local torso = CFrame.new(0, 3, 0)
		for i = 1, math.floor(seconds * fps) do
			local at = i / fps
			torso = CFrame.new(0, 3, -speed * at)
			local blocks = body(torso, if speed > 0 then math.sin(at * 9) * 0.8 else 0)
			CapeSim.step(cape, 1 / fps, torso, blocks, CapeSim.wind(at, torso.Position, 0.6, wind), 0.05)
			if each then
				each(cape, torso, blocks, i)
			end
		end
		return cape, torso
	end
	local function hem(cape: any, torso: CFrame): Vector3
		return torso:PointToObjectSpace(cape.p[HEM])
	end

	t.test("parada e sem vento ela cai reta; os ossos voltam ao lugar", function()
		local cape, torso = run(0, 3, 0, 60)
		local at = hem(cape, torso)
		t.ok(at.Y < -2.4 and at.Z > 0.6 and at.Z < 1.7, `barra em {at}`)
		CapeSim.reset(cape, torso)
		local into = {}
		CapeSim.pose(cape, into)
		t.eq(#into, COUNT - SEWN, "um osso por ponto solto")
		for _, cf in into do
			t.ok(cf.Position.Magnitude < 1e-3 and cf.LookVector.Z < -0.9999, "em repouso o osso não sai do lugar")
		end
	end)

	t.test("quanto mais rápido, mais ela sobe", function()
		local last = -10
		for _, speed in { 0, 10, 26, 52 } do
			local cape, torso = run(speed, 3, 0, 60)
			local high = hem(cape, torso).Y
			t.ok(high > last + 0.1, `a {speed}: barra em {high}, antes {last}`)
			last = high
		end
	end)

	t.test("o vento mexe a capa de quem está parado, sem tremer", function()
		local low, high, jump, before = math.huge, -math.huge, 0, nil :: Vector3?
		run(0, 8, 14, 60, function(cape, torso, _, i)
			local at = hem(cape, torso)
			if i > 60 then
				low, high = math.min(low, at.Z), math.max(high, at.Z)
				if before then
					jump = math.max(jump, (at - before).Magnitude)
				end
			end
			before = at
		end)
		t.ok(high - low > 0.3, `balança {high - low}`)
		t.ok(jump < 0.15, `anda {jump} por quadro`)
	end)

	t.test("não estica, não entra no corpo, não passa do chão", function()
		local long, deep, under = 0, 0, 0
		for _, speed in { 10, 26 } do
			run(speed, 3, 10, 60, function(cape, _, blocks, i)
				if i < 30 then
					return
				end
				for n = SEWN + 1, COUNT do
					local up = n - CapeNet.COLS
					long = math.max(long, (cape.p[n] - cape.p[up]).Magnitude / (CapeNet.REST[n] - CapeNet.REST[up]).Magnitude)
					under = math.max(under, 0.05 - cape.p[n].Y)
					for _, b in blocks do
						local q = b.cf:PointToObjectSpace(cape.p[n])
						deep = math.max(deep, math.min(b.half.X - math.abs(q.X), b.half.Y - math.abs(q.Y), b.half.Z - math.abs(q.Z)))
					end
				end
			end)
		end
		t.ok(long < 1.12, `estica até {long}`)
		t.ok(deep < 0.12, `entra {deep} no corpo`)
		t.ok(under < 0.01, `passa {under} do chão`)
	end)

	t.test("parou de correr: assenta sozinha, sem elástico", function()
		local cape, torso = run(26, 2, 0, 60)
		local turns, before, way = 0, hem(cape, torso).Z, 0
		local late = 0
		for i = 1, 180 do
			CapeSim.step(cape, 1 / 60, torso, body(torso, 0), Vector3.zero, 0.05)
			local z = hem(cape, torso).Z
			local d = z - before
			if math.abs(d) > 0.004 then
				local s = math.sign(d)
				if way ~= 0 and s ~= way then
					turns += 1
				end
				way = s
			end
			if i > 150 then
				late = math.max(late, math.abs(d))
			end
			before = z
		end
		t.ok(turns <= 3, `vai e volta {turns} vezes`)
		t.ok(late < 0.02, `ainda anda {late} por quadro`)
	end)

	t.test("30, 60 ou 144 quadros por segundo dão quase a mesma capa; teleporte recomeça", function()
		local a, ta = run(26, 3, 0, 60)
		for _, fps in { 30, 144 } do
			local b, tb = run(26, 3, 0, fps)
			local far = (hem(a, ta) - hem(b, tb)).Magnitude
			t.ok(far < 0.7, `{fps} quadros: {far} de diferença`)
		end
		local there = CFrame.new(500, 40, 0)
		CapeSim.step(a, 1 / 60, there, body(there, 0), Vector3.zero, FAR)
		t.ok((a.p[HEM] - there * CapeNet.REST[HEM]).Magnitude < 1e-3, "no lugar novo, pendurada")
	end)

	t.test("a peça: nossa malha com 25 ossos no Ímã e no Charlie, e o corpo do jogador a recebe inteira", function()
		for _, name in { "Magnet", "MagnetCharlie" } do
			local template = CharacterBuilder.template(name)
			t.ok(template:FindFirstChild("Accessory (Torso)") == nil, `{name}: a peça antiga saiu`)
			local rig = CharacterBuilder.rig("CapeTest")
			CharacterBuilder.wear(rig, template)
			CharacterBuilder.wear(rig, template) -- twice: it replaces
			local found = 0
			for _, d in rig:GetChildren() do
				if d:HasTag("Cape") then
					found += 1
					t.ok(d:IsA("MeshPart") and d.MeshId ~= "", `{name}: malha enviada`)
					local bones = 0
					for n = SEWN + 1, COUNT do
						local bone = d:FindFirstChild(`Cape{n}`, true)
						if bone and bone:IsA("Bone") and (bone.Position - (CapeNet.REST[n] - CapeNet.CENTRE)).Magnitude < 0.01 then
							bones += 1
						end
					end
					t.eq(bones, COUNT - SEWN, `{name}: ossos no lugar`)
					t.ok((d.CFrame.Position - rig.Torso.CFrame * CapeNet.CENTRE).Magnitude < 0.01, `{name}: nos ombros`)
				end
			end
			t.eq(found, 1, `{name}: uma capa`)
			rig:Destroy()
		end
	end)

	t.test("Sinister: a capa original dele com 25 ossos, no lugar da dura, presa nos ombros, e balança", function()
		local Net = t.fresh(ReplicatedStorage.Shared.Combat.SinisterNet)
		local Capes = t.fresh(StarterPlayer.StarterPlayerScripts.Controllers.CapeController)
		local template = ReplicatedStorage.VariantRigs.Sinister
		t.eq(template:FindFirstChild("Accessory (Meshes/Mark Cape (2))"), nil, "a dura saiu")
		local rig = CharacterBuilder.rig("CapeTest", CFrame.new(0, 2000, 0))
		CharacterBuilder.wear(rig, template)
		CharacterBuilder.wear(rig, template)
		local found = 0
		for _, d in rig:GetDescendants() do
			if d:HasTag("Cape") then
				found += 1
			end
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		rig.Parent = Workspace
		local ok, err = pcall(function()
			t.eq(found, 1, "uma capa")
			local piece = rig.Mantle
			t.ok(piece:IsA("MeshPart") and piece.MeshId ~= "" and piece.TextureID ~= "", "malha e figura")
			t.ok((piece.Position - rig.Torso.CFrame * Net.CENTRE).Magnitude < 0.01, "nos ombros")
			local first = Net.COLS * Net.PINNED + 1
			for n = first, #Net.REST do
				local bone = piece:FindFirstChild(`Cape{n}`, true)
				t.ok(bone and (bone.Position - (Net.REST[n] - Net.CENTRE)).Magnitude < 0.01, `osso {n} no lugar`)
			end
			t.ok(Capes.add(piece), "entrou")
			local hem = piece:FindFirstChild(`Cape{#Net.REST - 2}`, true) :: Bone
			local function lift(speed: number): number
				for i = 1, 90 do
					for _, part in rig:GetChildren() do
						if part:IsA("BasePart") then
							part.CFrame += Vector3.new(0, 0, -speed / 60)
						end
					end
					Capes.step(1 / 60, rig.Torso.Position + Vector3.new(0, 3, 12), 100 + i / 60)
				end
				local at = piece.CFrame * CFrame.new(Net.REST[#Net.REST - 2] - Net.CENTRE) * hem.Transform
				return rig.Torso.Position.Y - at.Position.Y
			end
			local standing, running = lift(0), lift(60)
			t.ok(standing > 2.2, `parada, cai ({standing})`)
			t.ok(running < standing - 0.8, `correndo, sobe ({running})`)
		end)
		rig:Destroy()
		t.ok(ok, tostring(err))
	end)

	t.test("o controlador move os ossos de quem está perto e deixa quieto quem está longe", function()
		local Capes = t.fresh(StarterPlayer.StarterPlayerScripts.Controllers.CapeController)
		local template = CharacterBuilder.template("Magnet")
		t.eq(Capes.add(template:FindFirstChild("Mantle")), false, "molde fica quieto")
		local rigs = {}
		for k, x in { 0, 900 } do
			local rig = CharacterBuilder.rig("CapeTest", CFrame.new(x, 2000, 0))
			CharacterBuilder.wear(rig, template)
			for _, d in rig:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
				end
			end
			rig.Parent = Workspace
			rigs[k] = rig
			t.ok(Capes.add(rig.Mantle), "entrou")
		end
		local ok, err = pcall(function()
			for i = 1, 60 do
				Capes.step(1 / 60, Vector3.new(0, 2003, 12), 100 + i / 60)
			end
			local function moved(rig: any): number
				local m = 0
				for _, b in rig.Mantle:GetDescendants() do
					if b:IsA("Bone") then
						m = math.max(m, b.Transform.Position.Magnitude)
					end
				end
				return m
			end
			t.ok(moved(rigs[1]) > 0.1, "a de perto balança")
			t.eq(moved(rigs[2]), 0, "a de longe não")
			Capes.step(1 / 60, Vector3.new(0, 5000, 0), 102)
			t.eq(moved(rigs[1]), 0, "longe da câmera, volta ao repouso")
			rigs[1].Mantle:Destroy()
			rigs[2]:Destroy()
			Capes.step(1 / 60, Vector3.new(0, 2003, 12), 103)
			t.eq(Capes.count(), 0, "esquece as que saíram")
		end)
		for _, rig in rigs do
			rig:Destroy()
		end
		t.ok(ok, tostring(err))
	end)

	t.test("barata: menos de 1 ms por capa", function()
		local cape = CapeSim.new()
		local into = {}
		local from = os.clock()
		for i = 1, 300 do
			local torso = CFrame.new(0, 3, -i * 0.4)
			CapeSim.step(cape, 1 / 60, torso, body(torso, math.sin(i * 0.15)), Vector3.new(3, 0, 5), 0)
			CapeSim.pose(cape, into)
		end
		local ms = (os.clock() - from) / 300 * 1000
		t.ok(ms < 1, `{ms} ms`)
	end)
end

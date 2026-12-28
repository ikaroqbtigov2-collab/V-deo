--!strict
-- The cloth mask of the Masked variant: the sums (MaskSim), the piece on the rig and the controller. Edit mode only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local MaskNet = t.fresh(Shared.Combat.MaskNet)
	local MaskSim = t.fresh(Shared.Combat.MaskSim)
	local CapeSim = t.fresh(Shared.Combat.CapeSim)
	local CharacterBuilder = t.fresh(Shared.Character.CharacterBuilder)
	local TIGHT = MaskNet.COLS * MaskNet.PINNED
	local COUNT = #MaskNet.REST
	local TIP = COUNT - MaskNet.COLS // 2

	-- head, torso and arms of a body at `at`; the head nods and turns, the arms swing
	local function body(at: CFrame, nod: number, turn: number, swing: number): { CFrame }
		local list = { at * CFrame.new(0, 1, 0) * CFrame.Angles(nod, turn, 0) * CFrame.new(0, 0.5, 0), at }
		for _, s in { 1, -1 } do
			table.insert(list, at * CFrame.new(1.5 * s, 0.5, 0) * CFrame.Angles(swing * s, 0, 0) * CFrame.new(0, -0.5, 0))
		end
		return list
	end
	local function run(speed: number, seconds: number, wind: number, fps: number, moving: boolean, each: ((any, { CFrame }, number) -> ())?): (any, { CFrame })
		local mask = MaskSim.new()
		local bodies: { CFrame } = {}
		for i = 1, math.floor(seconds * fps) do
			local at = i / fps
			local w = if moving then 1 else 0
			bodies = body(CFrame.new(0, 3 + 0.15 * w * math.abs(math.sin(at * 9)), -speed * at), -0.15 * w * math.sin(at * 9), 0.3 * w * math.sin(at * 2), w * math.sin(at * 9))
			MaskSim.step(mask, 1 / fps, bodies, CapeSim.wind(at, bodies[1].Position, 0.6, wind))
			if each then
				each(mask, bodies, i)
			end
		end
		return mask, bodies
	end

	t.test("parada e sem vento ela pende como foi feita; os ossos voltam ao lugar", function()
		local mask, bodies = run(0, 3, 0, 60, false)
		for n = TIGHT + 1, COUNT do
			local off = (bodies[1]:PointToObjectSpace(mask.p[n]) - MaskNet.REST[n]).Magnitude
			t.ok(off < 0.12, `ponto {n} a {off} do lugar`)
		end
		MaskSim.reset(mask, bodies)
		local into = {}
		MaskSim.pose(mask, into)
		t.eq(#into, COUNT - TIGHT, "um osso por ponto solto")
		for _, cf in into do
			t.ok(cf.Position.Magnitude < 1e-3 and cf.LookVector.Z < -0.9999, "em repouso o osso não sai do lugar")
		end
	end)

	t.test("parada não treme; com vento forte mexe sem pular", function()
		for _, wind in { 0, 14 } do
			local jump, reach, before = 0, 0, nil :: Vector3?
			run(0, 6, wind, 60, false, function(mask, bodies, i)
				local at = bodies[1]:PointToObjectSpace(mask.p[TIP])
				if i > 90 and before then
					jump = math.max(jump, (at - before).Magnitude)
					reach = math.max(reach, (at - MaskNet.REST[TIP]).Magnitude)
				end
				before = at
			end)
			t.ok(jump < (if wind == 0 then 0.004 else 0.12), `vento {wind}: anda {jump} por quadro`)
			t.ok(wind == 0 or reach > 0.05, `vento {wind}: só mexe {reach}`)
		end
	end)

	t.test("nunca cobre os olhos, não estica, não entra no rosto nem no peito", function()
		for _, speed in { 0, 26, 52 } do
			local over, long, loose, deep, inside, seen = -math.huge, 0, 0, 0, 0, 0
			run(speed, 4, 10, 60, true, function(mask, bodies, i)
				if i < 20 then
					return
				end
				for n = TIGHT + 1, COUNT do
					local q = bodies[1]:PointToObjectSpace(mask.p[n])
					over = math.max(over, q.Y)
					long = math.max(long, (mask.p[n] - mask.p[n - MaskNet.COLS]).Magnitude / (MaskNet.REST[n] - MaskNet.REST[n - MaskNet.COLS]).Magnitude)
					loose += if (mask.p[n] - mask.p[n - MaskNet.COLS]).Magnitude > 1.15 * (MaskNet.REST[n] - MaskNet.REST[n - MaskNet.COLS]).Magnitude then 1 else 0
					if q.Y > -0.4 then
						deep = math.max(deep, 0.587 - Vector3.new(q.X, 0, q.Z).Magnitude)
					end
					local c = bodies[2]:PointToObjectSpace(mask.p[n])
					seen += 1
					if math.abs(c.X) < 1 and math.abs(c.Y) < 1 and math.abs(c.Z) < 0.5 then
						inside += 1
					end
				end
			end)
			t.ok(over < -0.05, `a {speed}: sobe até {over}`)
			t.ok(long < 2 and loose / seen < 0.025, `a {speed}: estica até {long}, {loose / seen} dos fios`)
			t.ok(deep < 0.1, `a {speed}: entra {deep} no rosto`)
			t.ok(inside / seen < 0.01, `a {speed}: {inside / seen} dentro do peito`)
		end
	end)

	t.test("30, 60 ou 144 quadros por segundo não a quebram; teleporte recomeça", function()
		for _, fps in { 30, 60, 144 } do
			local mask, bodies = run(26, 3, 5, fps, true)
			for n = TIGHT + 1, COUNT do
				local q = bodies[1]:PointToObjectSpace(mask.p[n])
				t.ok(q.X == q.X and q.Magnitude < 1.7, `{fps} quadros: ponto em {q}`)
			end
		end
		local mask = run(26, 1, 0, 60, true)
		local there = body(CFrame.new(500, 40, 0), 0, 0, 0)
		MaskSim.step(mask, 1 / 60, there, Vector3.zero)
		t.ok((mask.p[TIP] - there[1] * MaskNet.REST[TIP]).Magnitude < 1e-3, "no lugar novo, pendurada")
	end)

	local function stand(rig: any): BasePart -- the rig's own cloth mask, or bones alone on a plain block
		for _, d in rig:GetChildren() do
			if d:HasTag("ClothMask") then
				return d
			end
		end
		local piece = Instance.new("Part")
		piece.Name = "ClothMask"
		piece.Transparency = 1
		for n = TIGHT + 1, COUNT do
			local bone = Instance.new("Bone")
			bone.Name = `Mask{n}`
			bone.CFrame = CFrame.new(MaskNet.REST[n] - MaskNet.CENTRE)
			bone.Parent = piece
		end
		piece.CFrame = rig.Head.CFrame * CFrame.new(MaskNet.CENTRE)
		piece.Parent = rig
		return piece
	end

	t.test("a peça: uma máscara só no Mascarado, no rosto, com os ossos no lugar", function()
		local template = CharacterBuilder.template("Comet")
		local cloth, hard = 0, 0
		for _, d in template:GetDescendants() do
			if d:HasTag("ClothMask") then
				cloth += 1
				t.ok(d:IsA("MeshPart") and d.MeshId ~= "", "malha enviada")
				t.ok((d.CFrame.Position - template.Head.CFrame * MaskNet.CENTRE).Magnitude < 0.01, "no rosto")
				for n = TIGHT + 1, COUNT do
					local bone = d:FindFirstChild(`Mask{n}`, true)
					t.ok(bone and (bone.Position - (MaskNet.REST[n] - MaskNet.CENTRE)).Magnitude < 0.01, `osso {n}`)
				end
			elseif d:IsA("SpecialMesh") and d.MeshId:find("92850082903394") then
				hard += 1
			end
		end
		t.eq(cloth + hard, 1, "uma máscara")
	end)

	t.test("o controlador move a de perto, deixa quieta a de longe e esquece a que saiu", function()
		local Masks = t.fresh(StarterPlayer.StarterPlayerScripts.Controllers.MaskController)
		local template = CharacterBuilder.template("Comet")
		local rigs, pieces = {}, {}
		for k, x in { 0, 900 } do
			local rig = CharacterBuilder.rig("MaskTest", CFrame.new(x, 2000, 0))
			CharacterBuilder.wear(rig, template)
			for _, d in rig:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
				end
			end
			pieces[k] = stand(rig)
			pieces[k].Anchored = true
			t.eq(Masks.add(pieces[k]), false, "fora do mundo fica quieta")
			rig.Parent = Workspace
			rigs[k] = rig
			t.ok(Masks.add(pieces[k]), "entrou")
		end
		local ok, err = pcall(function()
			for i = 1, 60 do
				Masks.step(1 / 60, Vector3.new(0, 2003, 12), 100 + i / 60)
			end
			local function moved(piece: any): number
				local m = 0
				for _, b in piece:GetDescendants() do
					if b:IsA("Bone") then
						m = math.max(m, b.Transform.Position.Magnitude)
					end
				end
				return m
			end
			t.ok(moved(pieces[1]) > 0.01, "a de perto balança")
			t.eq(moved(pieces[2]), 0, "a de longe não")
			Masks.look("Simple")
			Masks.step(1 / 60, Vector3.new(0, 2003, 12), 102)
			t.eq(moved(pieces[1]), 0, "em Simples fica parada")
			pieces[1]:Destroy()
			rigs[2]:Destroy()
			Masks.step(1 / 60, Vector3.new(0, 2003, 12), 103)
			t.eq(Masks.count(), 0, "esquece as que saíram")
		end)
		for _, rig in rigs do
			rig:Destroy()
		end
		t.ok(ok, tostring(err))
	end)

	t.test("barata: menos de 2 ms por máscara", function()
		local into = {}
		local ms = math.huge
		for _ = 1, 4 do -- the best of four: the editor does other things too
			local from = os.clock()
			run(26, 1, 5, 60, true, function(mask)
				MaskSim.pose(mask, into)
			end)
			ms = math.min(ms, (os.clock() - from) / 60 * 1000)
		end
		t.ok(ms < 2, `{ms} ms`)
	end)
end

--!strict
-- Destruction on a small tower built for the test, far from the map: holes, criticality, fire,
-- collapse, the work per frame and putting everything back.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local AT = Vector3.new(6000, 0, 6000)
local FLOORS, SIDE = 6, 60

local function tower(): (Folder, Model)
	local folder = Instance.new("Folder")
	folder.Name = "DestructionLab"
	local block = Instance.new("Model")
	block.Name = "Block_lab"
	block.Parent = folder
	local model = Instance.new("Model")
	model.Name = "Tower_lab"
	model:SetAttribute("Hollow", true)
	model.Parent = block
	local function part(name: string, size: Vector3, at: Vector3, kind: string?, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = CFrame.new(AT + at)
		if shape then
			p.Shape = shape
		end
		if kind then
			p:SetAttribute("BreakKind", kind)
		end
		p.Parent = model
		return p
	end
	for f = 0, FLOORS - 1 do
		local y = 2 + f * 12
		part("Slab", Vector3.new(SIDE, 1, SIDE), Vector3.new(0, y + 0.5, 0))
		for _, s in { -1, 1 } do
			part("Wall", Vector3.new(SIDE, 11, 1), Vector3.new(0, y + 6.5, s * SIDE / 2), "Panel")
			part("Glass", Vector3.new(0.4, 11, SIDE), Vector3.new(s * SIDE / 2, y + 6.5, 0), "Glass")
		end
	end
	part("Roof", Vector3.new(SIDE, 1.4, SIDE), Vector3.new(0, 2 + FLOORS * 12 + 0.7, 0))
	part("Tank", Vector3.new(5, 5, 5), Vector3.new(10, 2 + FLOORS * 12 + 4, 10), nil, Enum.PartType.Ball)
	folder.Parent = Workspace
	return folder, model
end

local function parts(root: Instance): { [BasePart]: CFrame }
	local out = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			out[d] = d.CFrame
		end
	end
	return out
end

return function(t: any)
	local BLD = (require(ReplicatedStorage.Shared.Config.CityConfig) :: any).Building
	local CFG = (require(ReplicatedStorage.Shared.Config.CityConfig) :: any).Destruction

	-- Runs `body` with a fresh service on a fresh tower and always cleans up.
	local function lab(body: (D: any, model: Model, sent: { any }, run: (number) -> ()) -> ())
		local folder, model = tower()
		local D = t.fresh(ServerScriptService.Services.DestructionService)
		local sent: { any } = {}
		D.connect({
			send = function(kind: string, payload: any)
				table.insert(sent, { kind = kind, payload = payload })
			end,
		})
		D.index(folder)
		local clock = 0
		local function run(seconds: number)
			for _ = 1, math.ceil(seconds / 0.05) do
				clock += 0.05
				D.step(clock)
			end
		end
		local ok, err = pcall(body, D, model, sent, run)
		folder:Destroy()
		if not ok then
			error(err, 0)
		end
	end

	-- Opens every wall of a floor from side to side.
	local function gut(D: any, floor: number, share: number)
		local y = AT.Y + 2 + (floor - 0.5) * 12
		for i = 0, math.floor(8 * share) do
			local x = -SIDE / 2 + i * SIDE / 8
			D.sweep(AT + Vector3.new(x, y, -SIDE / 2 - 10), AT + Vector3.new(x, y, SIDE / 2 + 10), 9, 60)
			D.sweep(AT + Vector3.new(-SIDE / 2 - 10, y, x), AT + Vector3.new(SIDE / 2 + 10, y, x), 9, 60)
		end
	end

	local function count(sent: { any }, kind: string): number
		local n = 0
		for _, m in sent do
			n += if m.kind == kind then 1 else 0
		end
		return n
	end

	t.test("prédio: o buraco abre só onde bate e o resto fica de pé", function()
		lab(function(D, model, sent, run)
			local before = 0
			for _ in parts(model) do
				before += 1
			end
			local at = AT + Vector3.new(0, 8.5, -SIDE / 2)
			t.ok(D.impact(at, 5, 60) >= 1, "bateu")
			run(0.2)
			local through = Workspace:Raycast(at - Vector3.new(0, 0, 5), Vector3.new(0, 0, 10))
			t.eq(through, nil, "dá para passar pelo buraco")
			local aside = Workspace:Raycast(at + Vector3.new(20, 0, -5), Vector3.new(0, 0, 10))
			t.ok(aside ~= nil, "a parede ao lado continua lá")
			t.eq(D.building(model).state, "Whole", "um buraco não deixa crítico")
			t.eq(count(sent, "Breaks"), 1, "uma mensagem só")
			t.eq(D.impact(at + Vector3.new(20, 0, 0), 4, 2), 0, "toque fraco não quebra")
		end)
	end)

	t.test("especiais das variantes: a Queda meteórica abre o prédio, a Cidade em ruínas derruba", function()
		local Kit = t.fresh(ReplicatedStorage.Shared.Combat.AbilityKit)
		local down = Kit.get({ id = "ButcherRuin", kind = "ruin" }, "G")
		local meteor = Kit.get({ id = "ButcherMeteor", kind = "meteorfall" }, "R")
		lab(function(D, model, sent, run)
			t.ok(D.impact(AT + Vector3.new(0, 5, -SIDE / 2 + 6), meteor.breakRadius, meteor.destroy) >= 2, "abre")
			run(1)
			t.eq(count(sent, "Collapse"), 0, "não derruba sozinho")
			local feet = AT + Vector3.new(0, 3, -SIDE / 2 - 12)
			t.eq(#D.pickBuildings(feet - Vector3.new(0, 0, 60), down.topple, 1), 0, "longe não alcança")
			local near = D.pickBuildings(feet, down.topple, 1)[1]
			t.ok(near and near.model == model, "acha o prédio da frente")
			D.demolish(near.model)
			run(8)
			t.eq(count(sent, "Collapse"), 1, "derruba")
		end)
	end)

	t.test("prédio arrancado: some do lugar, vai para o alvo e volta no fim da partida", function()
		lab(function(D, model, sent, run)
			local before = parts(model)
			local list = D.pickBuildings(AT + Vector3.new(SIDE, 5, 0), 120, 2)
			t.eq(#list, 1, "acha o prédio perto")
			t.eq(list[1].model, model, "é ele")
			t.eq(#D.pickBuildings(AT + Vector3.new(400, 5, 0), 120, 2), 0, "longe não")
			t.eq(#D.pickBuildings(AT + Vector3.new(0, 5, 0), 120, 2), 0, "nem o prédio onde se está")
			local target = AT + Vector3.new(200, 0, 0)
			t.ok(#D.uproot(model, target, 2) > 0, "cores do entulho")
			run(2)
			t.eq(count(sent, "Uproot"), 1, "uma mensagem")
			local left = 0
			for _, d in model:GetDescendants() do
				left += if d:IsA("BasePart") and d.Position.Y > AT.Y + 14 then 1 else 0
			end
			t.eq(left, 0, "nada fica no ar")
			t.eq(#D.uproot(model, target, 2), 0, "não arranca duas vezes")
			D.resetAll()
			run(0.5)
			for p, cf in before do
				t.ok(p.Parent and p.CFrame == cf, `{p.Name} de volta`)
			end
		end)
	end)

	t.test("prédio: tudo quebra, até a caixa-d'água redonda", function()
		lab(function(D, model, _, run)
			local tank = model:FindFirstChild("Tank") :: BasePart
			for _ = 1, 3 do
				D.impact(tank.Position, 6, 80)
			end
			run(0.2)
			t.eq(tank.Parent, nil, "peça redonda some")
			for floor = 1, FLOORS + 1 do
				for x = -2, 2 do
					for z = -2, 2 do
						D.impact(AT + Vector3.new(x * 14, 2 + (floor - 1) * 12 + 1, z * 14), 18, 120)
					end
				end
			end
			run(8)
			local standing = 0
			for p in parts(model) do
				if p.Name ~= "Rubble" and p.Position.Y > 12 then
					standing += 1
				end
			end
			t.eq(standing, 0, "não sobra nada no ar")
		end)
	end)

	t.test("prédio crítico pega fogo, o fogo come mais um pouco e apaga", function()
		local chance, seconds = BLD.FireChance, BLD.FireSeconds
		BLD.FireChance, BLD.FireSeconds = 1, 12
		local ok, err = pcall(lab, function(D, model, sent, run)
			gut(D, 3, 0.13)
			run(0.3)
			local b = D.building(model)
			t.eq(b.state, "Burning", "pegou fogo")
			t.ok(count(sent, "Fire") >= 1, "os clientes sabem onde")
			local broken = D.brokenCount() + D.fragmentCount()
			run(9)
			t.ok(D.brokenCount() + D.fragmentCount() > broken, "o fogo abre mais buracos")
			run(6)
			t.ok(b.state ~= "Burning" and count(sent, "FireOut") >= 1, "o fogo acaba")
		end)
		BLD.FireChance, BLD.FireSeconds = chance, seconds
		t.ok(ok, tostring(err))
	end)

	t.test("andar sem sustentação desaba com o que está em cima; embaixo fica", function()
		lab(function(D, model, sent, run)
			gut(D, 4, 1)
			run(6)
			t.eq(count(sent, "Collapse"), 1, "um desabamento")
			local b = D.building(model)
			local cutY = b.max.Y
			t.ok(math.abs(cutY - (b.min.Y + 36)) < 0.01, "cai do quarto andar para cima")
			local above, below = 0, 0
			for p in parts(model) do
				local top = p.Position.Y + p.Size.Y / 2
				if p.Name ~= "Rubble" then
					if top > cutY + 11 then
						above += 1
					elseif top < cutY then
						below += 1
					end
				end
			end
			t.eq(above, 0, "nada fica flutuando")
			t.ok(below >= 12, `os três andares de baixo continuam ({below})`)
			t.ok(model:FindFirstChild("Rubble") ~= nil, "sobram escombros")
			t.ok(b.state ~= "Whole" and count(sent, "Fire") >= 1, "o que sobrou fumega")
			gut(D, 1, 1)
			run(6)
			t.eq(b.state, "Fallen", "sem o térreo, cai inteiro")
		end)
	end)

	t.test("menu de teste: põe fogo, derruba inteiro, e o consertar traz de volta", function()
		lab(function(D, model, sent, run)
			local was = parts(model)
			t.eq(D.ignite(model), true, "pega fogo")
			t.eq(D.ignite(model), false, "já está queimando")
			t.eq(count(sent, "Fire"), 1, "os jogadores veem o fogo")
			t.eq(D.demolish(model), true, "cai")
			t.eq(D.building(model).state, "Fallen", "inteiro")
			t.eq(count(sent, "Collapse"), 1, "os jogadores veem a queda")
			run(6)
			t.eq(D.demolish(model), false, "já caiu")
			D.resetAll()
			local n = 0
			for part in parts(model) do
				n += if was[part] then 1 else 0
			end
			local all = 0
			for _ in was do
				all += 1
			end
			t.eq(n, all, "voltou inteiro")
		end)
	end)

	t.test("fim da partida: a cidade volta igual, peça por peça", function()
		lab(function(D, model, _, run)
			local original = parts(model)
			gut(D, 2, 1)
			run(0.1) -- in the middle of the fall
			D.impact(AT + Vector3.new(0, 8, -SIDE / 2), 8, 90)
			D.resetAll()
			local now = parts(model)
			for p, cf in original do
				t.ok(now[p] ~= nil, `{p.Name} voltou`)
				t.eq(p.CFrame, cf, `{p.Name} no lugar`)
			end
			for p in now do
				t.ok(original[p] ~= nil, `{p.Name} sobrou`)
			end
			t.eq(D.fragmentCount(), 0, "sem pedaços soltos")
			local b = D.building(model)
			t.eq(b.state, "Whole", "inteiro de novo")
			t.ok(D.impact(AT + Vector3.new(0, 8, -SIDE / 2), 5, 60) >= 1, "e quebra outra vez")
			run(0.1)
		end)
	end)

	t.test("sem travar: o corte tem limite por quadro e as mensagens saem juntas", function()
		lab(function(D, _, sent, run)
			local worst = 0
			for i = 1, 40 do
				local start = os.clock()
				local a = AT + Vector3.new(-SIDE / 2 - 5 + i, 8 + i, -SIDE / 2 + i)
				D.sweep(a, a + Vector3.new(14, 2, 12), 9, 90)
				D.step(i * 0.05)
				worst = math.max(worst, os.clock() - start)
			end
			t.ok(worst < 0.03, string.format("pior quadro %.1f ms", worst * 1000))
			run(3)
			t.ok(count(sent, "Breaks") <= 22, `mensagens: {count(sent, "Breaks")}`)
			for _, m in sent do
				if m.kind == "Breaks" then
					t.ok(#m.payload.list <= CFG.MaxPayload, "lista curta")
				end
			end
			t.ok(D.fragmentCount() <= CFG.MaxFragments * 1.1, "pedaços com teto")
		end)
	end)
end

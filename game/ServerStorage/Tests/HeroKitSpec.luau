--!strict
-- The two heroes' abilities end to end on the server: requests, channels, heat, shots, cars and
-- buildings, with a fake clock, fake remotes and gray bodies far from the map. Nothing presses Play.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local AT = Vector3.new(7000, 200, 7000)
local FRAME = 1 / 30
local LOOK = Vector3.new(0, 0, -1)

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local CombatConfig = require(Shared.Combat.CombatConfig) :: any
	local HeatRules = t.fresh(Shared.Combat.HeatRules)
	local CombatRules = t.fresh(Shared.Combat.CombatRules)
	local AbilityKit = t.fresh(Shared.Combat.AbilityKit)
	local Poses = t.fresh(Shared.Combat.Poses)
	local ClipPlayer = t.fresh(Shared.Combat.ClipPlayer)
	local CharacterBuilder = t.fresh(Shared.Character.CharacterBuilder)
	local HeroData = t.fresh(Shared.Config.HeroData)
	local HEAT = CombatConfig.Heat

	type Lab = {
		S: any, -- CombatService
		folder: Folder,
		sent: { { kind: string, p: any } },
		calls: { { name: string, args: { any } } },
		hooks: { [string]: any },
		body: (id: string, team: string, at: Vector3) -> any,
		run: (seconds: number, each: (() -> ())?) -> (),
		last: (kind: string) -> any,
		count: (kind: string) -> number,
	}

	-- A floor, a clock, a fresh CombatService and everything it would tell clients or other services.
	local function lab(body: (l: Lab) -> ())
		local folder = Instance.new("Folder")
		folder.Name = "HeroKitLab"
		local floor = Instance.new("Part")
		floor.Name = "Floor"
		floor.Anchored = true
		floor.Size = Vector3.new(400, 4, 400)
		floor.Position = AT - Vector3.new(0, 2, 0)
		floor.Parent = folder
		folder.Parent = Workspace
		local hadEffects = Workspace:FindFirstChild("CombatEffects") ~= nil
		local S = t.fresh(ServerScriptService.Services.CombatService)
		local clock = 1000
		local sent: { any }, calls: { any } = {}, {}
		S.prepare({
			FireAllClients = function(_, kind: string, p: any)
				table.insert(sent, { kind = kind, p = p })
			end,
			FireClient = function() end,
		}, function()
			return clock
		end)
		local hooks: { [string]: any } = {
			phase = function()
				return "Match"
			end,
		}
		for _, name in { "impact", "sweep", "heap", "news", "reportHit", "keepCar" } do
			hooks[name] = function(...)
				table.insert(calls, { name = name, args = { ... } })
				return 0
			end
		end
		S.setHooks(hooks)
		local l: Lab = {
			S = S, folder = folder, sent = sent, calls = calls, hooks = hooks,
			body = function(id: string, team: string, at: Vector3)
				local rig = CharacterBuilder.rig(id)
				rig:PivotTo(CFrame.new(AT + at + Vector3.new(0, 3, 0)))
				local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
				root.CFrame = CFrame.new(AT + at + Vector3.new(0, 3, 0))
				root.Anchored = true
				rig.Parent = folder
				local def = (HeroData :: any)[id]
				return S.register(rig, { team = team, kind = team, id = id, abilities = if def then def.abilities else {} })
			end,
			run = function(seconds: number, each: (() -> ())?)
				for _ = 1, math.ceil(seconds / FRAME) do
					clock += FRAME
					S.stepAbilities(FRAME)
					if each then
						each()
					end
				end
			end,
			last = function(kind: string)
				for i = #sent, 1, -1 do
					if sent[i].kind == kind then
						return sent[i].p
					end
				end
				return nil
			end,
			count = function(kind: string)
				local n = 0
				for _, m in sent do
					n += if m.kind == kind then 1 else 0
				end
				return n
			end,
		}
		local ok, err = pcall(body, l)
		S.resetAll()
		folder:Destroy()
		if not hadEffects then
			local made = Workspace:FindFirstChild("CombatEffects")
			if made then
				made:Destroy()
			end
		end
		if not ok then
			error(err, 0)
		end
	end

	local function called(l: Lab, name: string): number
		local n = 0
		for _, c in l.calls do
			n += if c.name == name then 1 else 0
		end
		return n
	end

	-- A stand-in for a street car: one box with a PrimaryPart.
	local function carIn(l: Lab, at: Vector3): Model
		local car = Instance.new("Model")
		car.Name = "Car_lab"
		local body = Instance.new("Part")
		body.Name = "Chassis"
		body.Size = Vector3.new(6, 3, 12)
		body.Anchored = true
		body.Position = AT + at
		body.Parent = car
		car.PrimaryPart = body
		car.Parent = l.folder
		return car
	end

	t.test("calor: usar esquenta, no limite cega e trava, depois esfria", function()
		local h = HeatRules.new()
		t.eq(HeatRules.add(h, 0.6, 10), false, "abaixo do limite")
		HeatRules.cool(h, 10.1, 0.1)
		t.eq(h.value, 0.6, "não esfria logo depois de usar")
		HeatRules.cool(h, 10.01 + HEAT.coolDelay, 1)
		t.ok(math.abs(h.value - (0.6 - HEAT.coolPerSecond)) < 1e-6, "esfria parado")
		t.eq(HeatRules.add(h, 2, 20), true, "passou do limite")
		t.ok(HeatRules.overheated(h, 20 + HEAT.overheatSeconds - 0.01), "travado")
		t.ok(h.blindUntil < h.overheatUntil, "a visão volta antes do laser")
		t.eq(HeatRules.add(h, 1, 21), false, "não superaquece duas vezes")
		HeatRules.cool(h, 20 + HEAT.overheatSeconds + 0.01, 0.1)
		t.ok(not HeatRules.overheated(h, 20 + HEAT.overheatSeconds + 0.01) and h.value <= 0.01, "volta frio")
	end)

	t.test("planar: sobe até a altura, desce sem chão; a cegueira clareia aos poucos", function()
		local T = CombatConfig.Thrust
		t.ok(CombatRules.hoverClimb(2, T.height) > 0, "abaixo da altura, sobe")
		t.ok(math.abs(CombatRules.hoverClimb(T.height, T.height)) < 1e-6, "na altura, para")
		t.eq(CombatRules.hoverClimb(nil, T.height), -T.sink, "longe do chão, desce")
		t.eq(CombatRules.blindness(3, 1.3), 1, "cego")
		t.ok(CombatRules.blindness(-0.5, 1.3) < CombatRules.blindness(-0.1, 1.3), "clareia")
		t.eq(CombatRules.blindness(-2, 1.3), 0, "limpo")
	end)

	t.test("cada canal tem a sua animação e cada golpe novo a sua pose", function()
		for kind, clip in Poses.CHANNEL do
			t.ok(ClipPlayer.exists(clip), `{kind}: {clip}`)
		end
		for id, def in HeroData do
			for slot, ability in def.abilities do
				local spec = AbilityKit.get(ability, slot)
				t.ok(spec.pose or spec.hold or spec.solar or spec.kind == "metalRide", `{id}.{slot}: pose ou canal`)
			end
		end
		t.ok(AbilityKit.get(HeroData.Flare.abilities.E, "E").hold, "o raio dura enquanto segura")
		t.ok(not AbilityKit.get(HeroData.Flare.abilities.G, "G").hold, "o especial não depende de segurar")
	end)

	t.test("rajada: vários tiros seguem a mira, acertam o inimigo e esquentam", function()
		lab(function(l)
			local me = l.body("Flare", "Hero", Vector3.zero)
			local foe = l.body("Foe", "Variant", Vector3.new(0, 0, -30))
			local friend = l.body("Friend", "Hero", Vector3.new(0, 0, -15))
			local hp, friendHp = foe.humanoid.Health, friend.humanoid.Health
			l.S.act(me.character, "Ability", "Q", LOOK)
			t.eq(me.character:GetAttribute("Channel"), "Volley", "canal aberto")
			l.run(1.5)
			local spec = me.specs.Q
			t.eq(l.count("Shot"), spec.count, "tiros")
			t.eq(l.count("ShotEnd"), spec.count, "todos acabam")
			t.ok(foe.humanoid.Health < hp, "feriu o inimigo")
			t.eq(friend.humanoid.Health, friendHp, "atravessa o aliado sem ferir")
			t.ok(me.heat.value > 0, "esquentou")
			t.eq(me.channel, nil, "canal fechado")
			l.S.act(me.character, "Ability", "Q", LOOK)
			t.eq(l.count("Shot"), spec.count, "em recarga não atira")
		end)
	end)

	t.test("raio: dura enquanto segura, para ao soltar e corta a parede", function()
		lab(function(l)
			local me = l.body("Flare", "Hero", Vector3.zero)
			local foe = l.body("Foe", "Variant", Vector3.new(0, 0, -30))
			local hp = foe.humanoid.Health
			l.S.act(me.character, "Ability", "E", LOOK)
			l.run(1)
			t.eq(me.character:GetAttribute("Channel"), "Beam", "ligado")
			t.ok(foe.humanoid.Health < hp, "queima")
			t.eq(called(l, "sweep"), 0, "parou no corpo: não corta nada")
			local wall = Instance.new("Part")
			wall.Anchored = true
			wall.Size = Vector3.new(2, 40, 60)
			wall.Position = AT + Vector3.new(30, 10, 0)
			wall.Parent = l.folder
			l.S.act(me.character, "Aim", Vector3.new(1, 0, 0))
			t.eq(me.character:GetAttribute("AimDir"), Vector3.new(1, 0, 0), "a mira vai para todos")
			l.run(0.3)
			t.ok(called(l, "sweep") > 0, "corta a parede")
			l.S.act(me.character, "Release", "Q", LOOK)
			l.run(FRAME)
			t.eq(me.character:GetAttribute("Channel"), "Beam", "soltar outra tecla não para")
			l.S.act(me.character, "Release", "E", LOOK)
			l.run(FRAME * 2)
			t.eq(me.character:GetAttribute("Channel"), nil, "soltou, parou")
			t.ok(me.state.cooldowns.E > 1000, "recarga começa no fim")
		end)
	end)

	t.test("raio demais: superaquece, cega, trava os lasers e depois volta", function()
		lab(function(l)
			local me = l.body("Flare", "Hero", Vector3.zero)
			for _ = 1, 6 do
				if l.count("Overheat") > 0 then
					break
				end
				me.state.cooldowns = {}
				l.S.act(me.character, "Ability", "E", LOOK)
				l.run(1.2)
				l.S.act(me.character, "Release", "E", LOOK)
				l.run(FRAME * 2)
			end
			t.eq(l.count("Overheat"), 1, "superaqueceu uma vez")
			t.eq(me.character:GetAttribute("Channel"), "Blind", "cego")
			me.state.cooldowns = {}
			for _, slot in { "Q", "E", "R" } do
				l.S.act(me.character, "Ability", slot, LOOK)
				t.eq(me.channel, nil, `{slot} travado`)
			end
			l.run(HEAT.blindSeconds + 0.2)
			t.eq(me.character:GetAttribute("Channel"), nil, "voltou a ver")
			l.S.act(me.character, "Ability", "Q", LOOK)
			t.eq(me.channel, nil, "ainda sem laser")
			l.run(HEAT.overheatSeconds)
			l.S.act(me.character, "Ability", "Q", LOOK)
			t.ok(me.channel, "laser de volta")
		end)
	end)

	t.test("propulsão: explode o chão, plana enquanto segura; atordoado cai", function()
		lab(function(l)
			local me = l.body("Flare", "Hero", Vector3.zero)
			local foe = l.body("Foe", "Variant", Vector3.new(4, 0, 0))
			local hp = foe.humanoid.Health
			l.S.act(me.character, "Ability", "R", LOOK)
			t.eq(l.count("Blast"), 1, "explosão no chão")
			t.ok(foe.humanoid.Health < hp, "fere quem está perto")
			l.run(0.6)
			t.eq(me.character:GetAttribute("Channel"), "Thrust", "planando")
			t.ok(me.heat.value > me.specs.R.heat, "continua esquentando")
			me.state.stunUntil = 1e9
			l.run(FRAME * 2)
			t.eq(me.character:GetAttribute("Channel"), nil, "o golpe corta o voo")
		end)
	end)

	t.test("arremesso: puxa um carro e joga na mira; sem carro joga sucata", function()
		lab(function(l)
			local me = l.body("Magnet", "Hero", Vector3.zero)
			local foe = l.body("Foe", "Variant", Vector3.new(0, 0, -40))
			local car: Model? = carIn(l, Vector3.new(12, 2, 0))
			l.hooks.grabCar = function()
				local c = car
				car = nil
				return c
			end
			l.S.setHooks(l.hooks)
			l.S.act(me.character, "Ability", "Q", LOOK)
			t.eq(#l.last("Metal").cars, 1, "pegou o carro")
			l.run(1)
			l.S.act(me.character, "Release", "Q", LOOK)
			l.run(FRAME * 2)
			t.eq(l.count("CarThrow"), 1, "jogou")
			t.eq(me.channel, nil, "mãos livres")
			-- again, with no car left
			local hp = foe.humanoid.Health
			me.state.cooldowns = {}
			l.S.act(me.character, "Ability", "Q", LOOK)
			l.run(1)
			l.S.act(me.character, "Release", "Q", LOOK)
			l.run(1.5)
			t.eq(l.count("Shot"), me.specs.Q.scraps, "sucata")
			t.eq(l.last("Shot").style, "scrap", "estilo")
			t.ok(foe.humanoid.Health < hp, "a sucata acerta")
		end)
	end)

	t.test("esfera: quanto mais segura, maior; estoura no alvo", function()
		lab(function(l)
			local me = l.body("Magnet", "Hero", Vector3.zero)
			local foe = l.body("Foe", "Variant", Vector3.new(0, 0, -50))
			local function throw(hold: number): (number, number)
				local hp = foe.humanoid.Health
				me.state.cooldowns = {}
				l.S.act(me.character, "Ability", "E", LOOK)
				l.run(hold)
				l.S.act(me.character, "Release", "E", LOOK)
				l.run(2.5)
				return l.last("Shot").size, hp - foe.humanoid.Health
			end
			foe.humanoid.MaxHealth = 5000
			foe.humanoid.Health = 5000
			local small, weak = throw(me.specs.E.minTime)
			local big, strong = throw(me.specs.E.maxTime - 0.1)
			t.ok(big > small + 2, "maior")
			t.ok(weak > 0 and strong > weak, "mais forte")
			t.ok(called(l, "impact") > 0, "quebra o lugar")
		end)
	end)

	t.test("montaria: sobe no carro, voa, aperta de novo e joga o carro", function()
		lab(function(l)
			local me = l.body("Magnet", "Hero", Vector3.zero)
			local car = carIn(l, Vector3.new(8, 2, 0))
			local free = true
			l.hooks.grabCar = function()
				if free then
					free = false
					return car
				end
				return nil
			end
			l.S.setHooks(l.hooks)
			l.S.act(me.character, "Ability", "R", LOOK)
			l.run(1)
			t.eq(l.count("Mount"), 1, "montou")
			t.eq(me.character:GetAttribute("Flying"), true, "voando")
			t.ok(car:FindFirstChild("RideWeld", true), "carro preso aos pés")
			l.S.act(me.character, "Ability", "R", LOOK)
			l.run(FRAME)
			t.eq(me.channel, nil, "desceu")
			t.eq(car:FindFirstChild("RideWeld", true), nil, "carro solto")
			t.eq(l.count("CarThrow"), 1, "jogou o carro")
			t.ok(not me.character:GetAttribute("Flying"), "parou de voar")
			t.ok(not me.character:GetAttribute("CanFly"), "sem carro não voa")
		end)
	end)

	t.test("especial dos prédios: só com carga, arranca e derruba no alvo", function()
		lab(function(l)
			local me = l.body("Magnet", "Hero", Vector3.zero)
			local foe = l.body("Foe", "Variant", Vector3.new(0, 0, -60))
			foe.humanoid.MaxHealth, foe.humanoid.Health = 5000, 5000
			local tower = Instance.new("Model")
			tower.Parent = l.folder
			local torn = 0
			l.hooks.pickBuildings = function(_, _, count: number)
				t.eq(count, 2, "até dois")
				return { { model = tower, min = AT + Vector3.new(60, 0, 0), max = AT + Vector3.new(90, 80, 30) } }
			end
			l.hooks.uproot = function(model: Model, target: Vector3)
				t.eq(model, tower, "o prédio escolhido")
				t.ok((target - AT).Magnitude < 90, "vai para a marca")
				torn += 1
				return { Color3.new(1, 1, 1) }
			end
			l.S.setHooks(l.hooks)
			local down = (Vector3.new(0, -4.5, -60)).Unit
			l.S.act(me.character, "Ability", "G", down)
			t.eq(l.count("Skyfall"), 0, "sem carga não faz")
			me.state.charge = 1
			l.S.act(me.character, "Ability", "G", down)
			t.eq(l.count("Skyfall"), 1, "marcou o lugar")
			t.eq(me.state.charge, 0, "gastou a carga")
			l.run(me.specs.G.rise + FRAME * 2)
			t.eq(torn, 1, "arrancou")
			local hp = foe.humanoid.Health
			task.wait(me.specs.G.impactAt - me.specs.G.rise + 0.25) -- the fall itself runs on task.delay
			t.eq(l.count("SkyfallHit"), 1, "caiu")
			t.ok(foe.humanoid.Health < hp, "esmaga quem ficou")
			t.eq(called(l, "heap"), 1, "deixa entulho")
		end)
	end)

	t.test("fim da partida limpa canais, calor e voo; lixo no pedido não abre nada", function()
		lab(function(l)
			local me = l.body("Flare", "Hero", Vector3.zero)
			for _, bad in { "Z", 5, {}, 0 / 0 } :: { any } do
				l.S.act(me.character, "Ability", bad, LOOK)
				l.S.act(me.character, "Release", bad, bad)
				l.S.act(me.character, "Aim", bad)
			end
			t.eq(me.channel, nil, "pedidos inválidos")
			l.S.act(me.character, "Ability", "E", Vector3.new(0 / 0, 0, 0))
			t.ok(me.aim == me.aim and me.aim.Magnitude > 0.9, "mira inválida vira a frente do corpo")
			l.run(0.5)
			l.S.resetAll()
			t.eq(me.character:GetAttribute("Channel"), nil, "canal fechado")
			t.eq(me.heat.value, 0, "olhos frios")
		end)
	end)
end

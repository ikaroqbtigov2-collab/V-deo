--!strict
-- El Colorado end to end on the server, with a fake clock and fake remotes: the paralysis that keeps every blow and
-- gives them back once, the hammer against fliers, the antennae and the special that a hit interrupts. Then what the
-- client draws: clips, hands on the hammer, the props and the mark of the antennae. Nothing presses Play.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local AT = Vector3.new(7000, 200, -7000)
local FRAME = 1 / 60
local LOOK = Vector3.new(0, 0, -1)

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local FreezeRules = t.fresh(Shared.Combat.FreezeRules)
	local ColoradoRules = t.fresh(Shared.Combat.ColoradoRules)
	local CombatRules = t.fresh(Shared.Combat.CombatRules)
	local AbilityKit = t.fresh(Shared.Combat.AbilityKit)
	local ClipPlayer = t.fresh(Shared.Combat.ClipPlayer)
	local Poses = t.fresh(Shared.Combat.Poses)
	local CharacterBuilder = t.fresh(Shared.Character.CharacterBuilder)
	local HeroData = t.fresh(Shared.Config.HeroData)
	local ABILITIES = HeroData.Colorado.abilities
	local HORN = AbilityKit.get(ABILITIES.E, "E")
	local HAMMER = AbilityKit.get(ABILITIES.Q, "Q")
	local SENSE = AbilityKit.get(ABILITIES.R, "R")
	local SPECIAL = AbilityKit.get(ABILITIES.G, "G")

	local function lab(body: (l: any) -> ())
		local folder = Instance.new("Folder")
		folder.Name = "ColoradoLab"
		local floor = Instance.new("Part")
		floor.Anchored = true
		floor.Size = Vector3.new(500, 4, 500)
		floor.Position = AT - Vector3.new(0, 2, 0)
		floor.Parent = folder
		folder.Parent = Workspace
		local hadEffects = Workspace:FindFirstChild("CombatEffects") ~= nil
		local S = t.fresh(ServerScriptService.Services.CombatService)
		local l: any = { S = S, folder = folder, clock = 1000, sent = {}, told = {}, reports = {}, phase = "Match" }
		S.prepare({
			FireAllClients = function(_, kind: string, p: any)
				table.insert(l.sent, { kind = kind, p = p })
			end,
			FireClient = function(_, who: any, kind: string, p: any)
				table.insert(l.told, { who = who, kind = kind, p = p })
			end,
		}, function()
			return l.clock
		end)
		S.setHooks({
			phase = function()
				return l.phase
			end,
			reportHit = function(a: any, v: any)
				table.insert(l.reports, { by = a, on = v })
			end,
		})
		-- `person`: somebody the server can talk to (a folder stands in for the Player)
		function l.body(id: string, team: string, at: Vector3, person: boolean?): any
			local def = (HeroData :: any)[id]
			local rig = CharacterBuilder.rig(id)
			local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
			root.CFrame = CFrame.new(AT + at + Vector3.new(0, 3, 0))
			root.Anchored = true
			rig.Parent = folder
			local seat = Instance.new("Folder")
			seat.Name = id
			seat.Parent = folder
			local c = S.register(rig, { team = team, kind = team, id = id, seat = seat, abilities = if def then def.abilities else {} })
			c.seat = seat
			if person then
				c.player = seat
			end
			c.humanoid.MaxHealth = 1000
			c.humanoid.Health = 1000
			return c
		end
		function l.run(seconds: number, each: ((number) -> ())?)
			for i = 1, math.ceil(seconds / FRAME) do
				l.clock += FRAME
				S.stepAbilities(FRAME)
				if each then
					each(i * FRAME)
				end
			end
		end
		function l.count(kind: string, list: any?): number
			local n = 0
			for _, m in list or l.sent do
				n += if m.kind == kind then 1 else 0
			end
			return n
		end
		function l.last(kind: string, list: any?): any
			local from = list or l.sent
			for i = #from, 1, -1 do
				if from[i].kind == kind then
					return from[i].p
				end
			end
			return nil
		end
		-- until the horn has caught `v`
		function l.freeze(hero: any, v: any)
			S.act(hero.character, "Ability", "E", (v.root.Position - hero.root.Position).Unit)
			l.run(1)
			t.ok(v.frozen ~= nil, "a buzina pegou")
		end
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

	t.test("golpes guardados: cada um uma vez, a soma sai uma vez, quem mais bateu fica por último", function()
		local hold = FreezeRules.new("dono", 10, 3)
		t.ok(FreezeRules.store(hold, "a", 10) and FreezeRules.store(hold, "b", 30) and FreezeRules.store(hold, "a", 5), "guardou")
		for _, bad in { 0, -5, 0 / 0, math.huge } do
			t.eq(FreezeRules.store(hold, "a", bad), false, `{bad} não entra`)
		end
		t.eq(hold.hits, 3, "três golpes")
		local total, list = FreezeRules.release(hold)
		t.eq(total, 45, "a soma")
		t.eq(#list, 2, "duas pessoas")
		t.eq(list[1].who, "a", "menos dano primeiro")
		t.eq(list[2].who, "b", "mais dano por último")
		t.eq(FreezeRules.store(hold, "a", 10), false, "depois do fim nada entra")
		t.eq(FreezeRules.release(hold), 0, "não sai de novo")
		t.eq(FreezeRules.new("x", 0, 60).untilT, FreezeRules.MAX_SECONDS, "ninguém fica preso mais que o limite")
	end)

	t.test("escolher o alvo: o do meio da mira, perto o cone abre, longe ou atrás não", function()
		local function m(x: number, y: number, z: number)
			return { offset = Vector3.new(x, y, z) }
		end
		t.eq(ColoradoRules.pick({ m(0, 0, -20), m(14, 0, -14) }, LOOK, 36, 0.6), 1, "o do meio")
		t.eq(ColoradoRules.pick({ m(0, 0, -40), m(0, 0, 20) }, LOOK, 36, 0.8), nil, "longe e atrás")
		t.eq(ColoradoRules.pick({ m(3, 0, -1) }, LOOK, 36, 0.8), nil, "de lado")
		t.eq(ColoradoRules.pick({ m(3, 0, -1) }, LOOK, 36, 0.8, 8), 1, "de lado e colado")
		local v = ColoradoRules.chase(Vector3.new(0, 0, 40), Vector3.zero, 3.3, 90)
		t.ok(math.abs(v.Magnitude - 90) < 0.01 and v.Z < 0, "corre até o alvo")
		t.ok(ColoradoRules.chase(Vector3.new(0, 0, 3.3), Vector3.zero, 3.3, 90).Magnitude < 0.01, "para na frente dele")
		t.eq(ColoradoRules.sense({ { dist = 60, seen = true }, { dist = 200, seen = false } }), 2, "primeiro quem está escondido")
		local r = Random.new(4)
		for _ = 1, 40 do
			t.ok((ColoradoRules.blur(Vector3.zero, 18, r) * Vector3.new(1, 0, 1)).Magnitude <= 18.01, "erro dentro do limite")
		end
	end)

	t.test("buzina: a variante que voa fica presa no ar, sem agir, e o dano espera", function()
		lab(function(l)
			local hero = l.body("Colorado", "Hero", Vector3.zero)
			local friend = l.body("Flare", "Hero", Vector3.new(6, 0, 0))
			local v = l.body("Tyrant", "Variant", Vector3.new(0, 14, -22))
			v.root.Anchored = false
			v.character:SetAttribute("Flying", true)
			l.freeze(hero, v)
			t.ok(v.root.Anchored, "parada no ar")
			t.eq(v.character:GetAttribute("Flying"), true, "continua voando depois")
			t.ok(CombatRules.stunned(v.state, l.clock) and not CombatRules.canAct(v.state, l.clock), "não age")
			t.eq(CombatRules.speed(20, v.state, l.clock), 0, "não anda")
			local before = #l.sent
			l.S.act(v.character, "M1", { hero.character }, false, false)
			t.eq(#l.sent, before, "soco dela não sai")
			l.S.hit(friend, v, { amount = 40, stun = 0.5, knock = Vector3.new(90, 0, 0), source = "teste" })
			l.S.hit(hero, v, { amount = 15, stun = 0.5, source = "teste" })
			l.S.hit(friend, v, { amount = 40, stun = 0.5, source = "teste" })
			t.eq(v.humanoid.Health, 1000, "a vida não desce")
			t.eq(v.character:GetAttribute("FrozenHits"), 3, "três guardados")
			t.eq(l.count("Knock", l.told), 0, "nada a empurra")
			local kept = v.frozen.total
			local reports = #l.reports
			l.run(HORN.seconds)
			t.eq(v.frozen, nil, "soltou sozinha")
			t.ok(math.abs(1000 - v.humanoid.Health - kept) < 0.01, `desceu {1000 - v.humanoid.Health} de {kept}`)
			t.ok(kept > 90, "os três contaram")
			t.eq(v.root.Anchored, false, "solta de novo")
			t.eq(v.character:GetAttribute("FrozenUntil"), nil, "sem marca")
			t.eq(l.last("Thaw").hits, 3, "o efeito sabe quantos")
			t.eq(l.reports[#l.reports].by, friend.seat, "quem mais bateu é o último a contar")
			t.eq(#l.reports, reports + 2, "um crédito para cada")
			local health = v.humanoid.Health
			l.run(1.5)
			t.eq(v.humanoid.Health, health, "não desce duas vezes")
			t.ok(CombatRules.canAct(v.state, l.clock), "volta a agir")
		end)
	end)

	t.test("buzina: não cura presa, não prende duas vezes seguidas, e o fim da partida apaga os golpes", function()
		lab(function(l)
			local hero = l.body("Colorado", "Hero", Vector3.zero)
			local v = l.body("Tyrant", "Variant", Vector3.new(0, 0, -16))
			l.freeze(hero, v)
			l.S.hit(hero, v, { amount = 50, stun = 0, source = "teste" })
			l.run(HORN.seconds + 0.1)
			local health = v.humanoid.Health
			t.ok(health < 1000, "levou")
			t.ok(l.clock < v.freezeReady, "imune por um tempo")
			hero.state.cooldowns = {}
			l.S.act(hero.character, "Ability", "E", LOOK)
			l.run(1.6)
			t.eq(v.frozen, nil, "imune")
			l.run(FreezeRules.IMMUNITY)
			hero.state.cooldowns = {}
			l.freeze(hero, v)
			l.S.hit(hero, v, { amount = 200, stun = 0, source = "teste" })
			l.S.resetAll()
			t.eq(v.frozen, nil, "solta")
			t.eq(v.humanoid.Health, health, "sem dano depois do fim")
		end)
		lab(function(l)
			local hero = l.body("Colorado", "Hero", Vector3.zero)
			local v = l.body("Tyrant", "Variant", Vector3.new(0, 0, -16))
			l.freeze(hero, v)
			l.S.hit(hero, v, { amount = 5000, stun = 0, source = "teste" })
			t.eq(v.humanoid.Health, 1000, "ainda viva")
			l.S.register(v.character, { team = "Variant", kind = "Variant", id = "Tyrant", abilities = {} }) -- a new life
			t.eq(v.humanoid.Health, 1000, "quem sai não leva")
		end)
	end)

	t.test("buzina: parede protege, e errar custa menos espera", function()
		lab(function(l)
			local hero = l.body("Colorado", "Hero", Vector3.zero)
			local v = l.body("Tyrant", "Variant", Vector3.new(0, 0, -16))
			local wall = Instance.new("Part")
			wall.Anchored = true
			wall.Size = Vector3.new(30, 30, 2)
			wall.Position = AT + Vector3.new(0, 10, -8)
			wall.Parent = l.folder
			l.S.act(hero.character, "Ability", "E", LOOK)
			l.run(2)
			t.eq(v.frozen, nil, "atrás da parede")
			t.eq(l.count("Horn"), 3, "apertou três vezes")
			t.ok(not CombatRules.cooldownReady(hero.state, "E", l.clock), "esperando")
			l.run(HORN.missCooldown)
			t.ok(CombatRules.cooldownReady(hero.state, "E", l.clock), "volta antes")
		end)
	end)

	t.test("marreta: um golpe, empurra; quem voa baixo cai um pouco, quem voa alto só perde altura", function()
		lab(function(l)
			local hero = l.body("Colorado", "Hero", Vector3.zero)
			local v = l.body("Tyrant", "Variant", Vector3.new(0, 0, -5), true)
			l.S.act(hero.character, "Ability", "Q", LOOK)
			l.run(HAMMER.contact - 0.05)
			t.eq(v.humanoid.Health, 1000, "ainda levantando")
			l.run(1.2)
			local took = 1000 - v.humanoid.Health
			t.ok(took > 5 and took < 40, `dano moderado: {took}`)
			t.eq(l.count("Knock", l.told), 1, "um empurrão")
			t.ok(l.last("Knock", l.told).vel.Z < -30, "para trás")
			t.eq(l.count("Hammer"), 1, "um golpe só")
		end)
		for _, high in { false, true } do
			lab(function(l)
				local y = if high then 40 else 5
				local hero = l.body("Colorado", "Hero", Vector3.new(0, if high then 40 else 0, 0))
				local v = l.body("Tyrant", "Variant", Vector3.new(0, y, -5), true)
				v.character:SetAttribute("CanFly", true)
				v.character:SetAttribute("Flying", true)
				l.S.act(hero.character, "Ability", "Q", (v.root.Position - hero.root.Position).Unit)
				l.run(HAMMER.contact + 0.05)
				t.eq(v.character:GetAttribute("Flying") == true, high, if high then "alto: continua no voo" else "baixo: cai")
				t.ok(l.last("Knock", l.told).vel.Y < -20, "perde altura")
				l.run(1.2)
				t.ok(CombatRules.canAct(v.state, l.clock), "pode voar de novo logo")
			end)
		end
	end)

	t.test("a marreta escolhe: salta em quem a buzina prendeu, bate em quem está perto, joga em quem está longe na mira", function()
		local function m(z: number, x: number?, held: boolean?)
			return { offset = Vector3.new(x or 0, 0, -z), held = held }
		end
		local function what(list: any): (string, number?)
			return ColoradoRules.hammer(list, LOOK, HAMMER)
		end
		local k, i = what({ m(6), m(30, 10, true) })
		t.ok(k == "leap" and i == 2, "presa: salta, mesmo com outra perto")
		k, i = what({ m(34), m(12) })
		t.ok(k == "blow" and i == 2, "perto: bate")
		k, i = what({ m(34) })
		t.ok(k == "throw" and i == 1, "longe: joga")
		k, i = what({ m(34, 30), m(60) })
		t.ok(k == "blow" and i == nil, "fora da mira ou longe demais: bate no ar")
		k, i = what({ m(45, 0, true) })
		t.ok(k == "throw" and i == 1, "presa, mas longe demais para saltar: joga")
	end)

	t.test("salto: espera agachado, sobe em arco e chega na frente da vítima na hora", function()
		for _, high in { 0, 14 } do
			local pos, target = Vector3.zero, Vector3.new(0, high, -28)
			local r = { speed = 58, standoff = 3.3, wait = HAMMER.leapWait, land = HAMMER.leapContact, lift = HAMMER.leapLift }
			local top, stood = 0, 0
			for f = 0, math.ceil(HAMMER.leapContact * 60) - 1 do
				local v, waits = ColoradoRules.rush(pos, target, r, f / 60)
				stood += if waits then 1 else 0
				pos += v / 60
				top = math.max(top, pos.Y - high * f / 42)
				t.ok(v.Magnitude < 140, `velocidade {v.Magnitude}`)
			end
			t.ok(math.abs(stood - HAMMER.leapWait * 60) <= 1, "agachado antes")
			t.ok((pos - (target + Vector3.new(0, 0, 3.3))).Magnitude < 1, `chegou a {(pos - target).Magnitude}`)
			t.ok(top > 2.5, `arco de {top}`)
		end
	end)

	t.test("arremesso: 14 de dano, quem voa cai, a marreta volta, e ele bate sem ela enquanto isso", function()
		lab(function(l)
			local hero = l.body("Colorado", "Hero", Vector3.zero)
			local v = l.body("Tyrant", "Variant", Vector3.new(0, 14, -34), true)
			v.character:SetAttribute("CanFly", true)
			v.character:SetAttribute("Flying", true)
			l.S.act(hero.character, "Ability", "Q", (v.root.Position - hero.root.Position).Unit)
			l.run(HAMMER.throwContact - 0.05)
			t.eq(v.humanoid.Health, 1000, "ainda mirando")
			l.run(0.6)
			local took = 1000 - v.humanoid.Health
			t.ok(took > 8 and took < 22, `dano {took}`)
			t.eq(v.character:GetAttribute("Flying") == true, false, "caiu")
			t.ok(l.last("Knock", l.told).vel.Y < 0, "para baixo")
			t.eq(l.count("HammerBack"), 1, "volta uma vez")
			t.eq(l.last("HammerBack").met, true, "acertou")
			t.eq(hero.channel, nil, "mãos livres")
			local swings = l.count("Swing")
			l.S.act(hero.character, "M1", {}, false, false)
			t.eq(l.count("Swing"), swings + 1, "dá soco sem a marreta")
			l.run(1)
			t.ok(not CombatRules.cooldownReady(hero.state, "Q", l.clock), "recarregando")
			t.eq(took, 1000 - v.humanoid.Health, "não acerta na volta")
		end)
		lab(function(l) -- a wall in between: it stops there
			local hero = l.body("Colorado", "Hero", Vector3.zero)
			local v = l.body("Tyrant", "Variant", Vector3.new(0, 0, -34))
			l.S.act(hero.character, "Ability", "Q", LOOK)
			l.run(HAMMER.throwContact - 0.1)
			local wall = Instance.new("Part")
			wall.Anchored = true
			wall.Size = Vector3.new(40, 40, 2)
			wall.Position = AT + Vector3.new(0, 10, -18)
			wall.Parent = l.folder
			l.run(1)
			t.eq(v.humanoid.Health, 1000, "a parede segura")
			t.eq(l.last("HammerBack").wall, true, "bateu na parede")
		end)
	end)

	t.test("buzina e salto: marreta pronta na hora, pendurado até a buzina soltar, cada acerto dele adianta a buzina, até 4 s", function()
		for _, high in { 0, 13 } do
			lab(function(l)
				local hero = l.body("Colorado", "Hero", Vector3.zero, true)
				local friend = l.body("Flare", "Hero", Vector3.new(6, 0, 0))
				local v = l.body("Tyrant", "Variant", Vector3.new(0, high, -26))
				v.character:SetAttribute("Flying", high > 0)
				hero.state.cooldowns.Q = l.clock + 5
				local look = (v.root.Position - hero.root.Position).Unit
				l.S.act(hero.character, "Ability", "E", look)
				l.run(1, function()
					if v.frozen and hero.state.cooldowns.Q ~= 0 then
						error("a marreta não recarregou")
					end
				end)
				t.ok(v.frozen ~= nil, "presa")
				t.eq(hero.channel, nil, "mãos livres")
				t.eq(v.character:GetAttribute("FrozenBy"), hero.character.Name, "sabe de quem é")
				local ready = hero.state.cooldowns.E
				l.S.act(hero.character, "Ability", "Q", look)
				local r = l.last("Rush", l.told)
				t.ok(r.target == v.character and r.land == HAMMER.leapContact, "salta nela")
				t.eq(l.last("Pose").pose, if high > 0 then "HammerLeapAir" else "HammerLeap", "pose")
				hero.root.CFrame = CFrame.lookAt(v.root.Position + Vector3.new(0, 0, 3.3), v.root.Position) -- his client took him there
				l.run(HAMMER.leapContact + 0.05)
				t.eq(v.character:GetAttribute("FrozenHits"), 1, "marretada guardada")
				t.ok(math.abs(hero.state.cooldowns.E - (ready - 1)) < 1e-6, "um segundo a menos")
				t.eq(hero.character:GetAttribute("Clinging") ~= nil, high > 0, "pendurado só no ar")
				l.S.hit(friend, v, { amount = 10, stun = 0, source = "teste" })
				t.ok(math.abs(hero.state.cooldowns.E - (ready - 1)) < 1e-6, "golpe do amigo não conta")
				for _ = 1, 4 do
					l.S.act(hero.character, "M1", { v.character }, false, high > 0)
					task.wait(0.09) -- the fist lands by the real clock
					l.run(0.33)
				end
				t.eq(l.count("Swing"), 4, "quatro socos")
				if v.frozen then
					t.ok(v.character:GetAttribute("FrozenHits") >= 5, `guardados: {v.character:GetAttribute("FrozenHits")}`)
				end
				t.ok(math.abs(hero.state.cooldowns.E - (ready - 4)) < 1e-6, `até quatro: {ready - hero.state.cooldowns.E}`)
				l.run(HORN.seconds)
				t.eq(v.frozen, nil, "soltou")
				t.eq(hero.character:GetAttribute("Clinging"), nil, "e ele também")
				if high > 0 then
					t.eq(l.last("Rush", l.told).target, nil, "o corpo dele fica livre")
				end
				t.ok(1000 - v.humanoid.Health > 50, `dano do combo: {1000 - v.humanoid.Health}`)
			end)
		end
	end)

	t.test("anteninhas: desvia do próximo golpe uma vez, quem bateu fica aberto; feixe, defesa e agarrão não gastam", function()
		lab(function(l)
			local hero = l.body("Colorado", "Hero", Vector3.zero, true)
			local v = l.body("Tyrant", "Variant", Vector3.new(0, 0, -5), true)
			local function sense()
				hero.state.cooldowns = {}
				l.S.act(hero.character, "Ability", "R", LOOK)
				l.run(SENSE.maxTime + 0.1)
				t.eq(hero.channel, nil, "um segundo parado")
				t.ok((hero.character:GetAttribute("DodgeUntil") or 0) > l.clock, "pronto")
			end
			local blow = { amount = 20, stun = 0.5, melee = true, source = "teste" }
			sense()
			l.S.hit(v, hero, { amount = 1, stun = 0, tick = true, source = "teste" })
			t.ok(hero.evade ~= nil, "feixe não gasta")
			local health = hero.humanoid.Health
			t.eq(l.S.hit(v, hero, blow), false, "não pega")
			t.eq(hero.humanoid.Health, health, "sem dano")
			t.ok(CombatRules.stunned(v.state, l.clock), "ela fica aberta")
			t.eq(l.last("Slip").near, true, "de perto")
			t.eq(l.last("Pose").pose, "Tripped", "tropeça")
			t.ok(typeof(l.last("Rush", l.told).slide) == "Vector3", "ele sai de lado")
			t.ok(CombatRules.canAct(hero.state, l.clock), "e já pode responder")
			l.run(SENSE.open + 0.05)
			t.ok(CombatRules.canAct(v.state, l.clock), "0,9 s e acaba")
			t.eq(l.S.hit(v, hero, blow), true, "o segundo pega")
			l.run(1)
			sense()
			l.run(SENSE.ready)
			t.eq(l.S.hit(v, hero, blow), true, "o tempo passou")
			l.run(1)
			sense()
			v.root.CFrame += Vector3.new(0, 0, -60)
			t.eq(l.S.hit(v, hero, blow), false, "de longe também desvia")
			t.ok(CombatRules.canAct(v.state, l.clock), "mas ela não tropeça")
		end)
	end)

	t.test("anteninhas: uma variante, só para os heróis, por alguns segundos", function()
		lab(function(l)
			local hero = l.body("Colorado", "Hero", Vector3.zero, true)
			local mate = l.body("Flare", "Hero", Vector3.new(20, 0, 0), true)
			local a = l.body("Tyrant", "Variant", Vector3.new(0, 0, -120), true)
			l.body("Comet", "Variant", Vector3.new(90, 0, -200), true)
			l.S.act(hero.character, "Ability", "R", LOOK)
			l.run(SENSE.revealAt + 0.1)
			local ids: { [any]: boolean }, who: { [any]: number } = {}, {}
			for _, m in l.told do
				if m.kind == "Trace" then
					ids[m.p.id] = true
					who[m.who] = (who[m.who] or 0) + 1
				end
			end
			t.eq(who[hero.seat], 1, "ele vê")
			t.eq(who[mate.seat], 1, "o time vê")
			t.eq(who[a.seat], nil, "a variante não sabe")
			local n = 0
			for _ in ids do
				n += 1
			end
			t.eq(n, 1, "uma só")
			local p = l.last("Trace", l.told)
			t.ok(type(p.region) == "string" and p.region ~= "", "diz a região")
			t.ok(typeof(l.last("Sense").dir) == "Vector3", "aponta")
			l.run(SENSE.seconds + 0.2)
			t.eq(l.last("Trace", l.told).gone, true, "some")
			t.ok(not CombatRules.cooldownReady(hero.state, "R", l.clock), "ainda recarregando")
		end)
	end)

	t.test("combo surpresa: sem carga não sai; inteiro lança longe; apanhar no meio para tudo", function()
		lab(function(l)
			local hero = l.body("Colorado", "Hero", Vector3.zero, true)
			local v = l.body("Tyrant", "Variant", Vector3.new(0, 0, -20), true)
			l.S.act(hero.character, "Ability", "G", LOOK)
			t.eq(hero.channel, nil, "sem carga")
			hero.state.charge = 1
			l.S.act(hero.character, "Ability", "G", LOOK)
			t.ok(hero.channel ~= nil, "começou")
			local chased = false
			l.run(6, function()
				local r = l.last("Rush", l.told)
				if r and r.target and not chased then
					chased = true
					hero.root.CFrame = CFrame.new(v.root.Position + Vector3.new(0, 0, 3.3)) -- his client took him there
				end
			end)
			t.ok(chased, "correu até o alvo")
			t.eq(hero.channel, nil, "acabou")
			t.eq(l.count("HammerTap"), #SPECIAL.blows, "todos os golpes")
			t.eq(l.count("SurpriseFinal"), 1, "um golpe final")
			local took = 1000 - v.humanoid.Health
			t.ok(took > 50 and took < 140, `dano do combo: {took}`)
			local fall = l.last("Knock", l.told)
			t.ok(fall.vel.Y < -80, "cai de repente")
			t.eq(l.last("Rush", l.told).target, nil, "solto no fim")
		end)
		lab(function(l)
			local hero = l.body("Colorado", "Hero", Vector3.zero, true)
			local v = l.body("Tyrant", "Variant", Vector3.new(0, 0, -20), true)
			hero.state.charge = 1
			l.S.act(hero.character, "Ability", "G", LOOK)
			l.run(0.4)
			l.S.hit(v, hero, { amount = 5, stun = 0, source = "teste" })
			t.eq(hero.channel, nil, "interrompido")
			t.eq(v.humanoid.Health, 1000, "a variante escapou")
			t.ok(hero.state.charge > 0.2 and hero.state.charge < 1, "uma parte da carga volta")
		end)
	end)

	t.test("clipes dele: mãos juntas no cabo, pés no chão, nada salta de um quadro para o outro", function()
		local own = require(Shared.Combat.ColoradoClips) :: any
		local clip = 0
		for id in own do
			clip += 1
			local info = ClipPlayer.info(id)
			local before: any = nil
			for f = 0, math.floor(info.len) do
				local p = ClipPlayer.sample(id, f)
				for part, cf in p do
					t.ok(cf.Position == cf.Position and cf.Position.Magnitude < 6, `{id} {f}: {part}`)
					if before then
						local d = before[part]:ToObjectSpace(cf)
						local _, angle = d:ToAxisAngle()
						angle = math.min(angle, 2 * math.pi - angle)
						t.ok(math.deg(angle) < 46 and d.Position.Magnitude < 0.62, `{id} {f}: {part} pula {math.floor(math.deg(angle))}° {d.Position.Magnitude}`)
					end
				end
				before = p
			end
		end
		t.ok(clip >= 20, "todos os clipes")
		-- a palm is half an arm under the shoulder joint, 0.84 of the way down
		local function gap(id: string, f: number): number
			local p = ClipPlayer.sample(id, f)
			return (p.RA * Vector3.new(0.5, -1.34, 0) - p.LA * Vector3.new(-0.5, -1.34, 0)).Magnitude
		end
		for id, frames in { colorado_marreta = { 14, 22, 30, 36 }, colorado_combo1 = { 3, 8, 13 }, colorado_combo2 = { 3, 8, 13 }, colorado_combo3 = { 3, 8, 13 }, colorado_final = { 20, 28, 33, 41 } } do
			for _, f in frames do
				t.ok(gap(id, f) < 1.5, `{id} {f}: mãos a {gap(id, f)}`)
			end
		end
		for id, style in Poses.STYLE do
			t.ok(HeroData[id] ~= nil or (require(Shared.Config.VariantData) :: any)[id] ~= nil, id)
			for _, name in style :: any do
				for _, own in if type(name) == "table" then name else { name } do
					t.ok(type(own) == "boolean" or ClipPlayer.exists(own), tostring(own))
				end
			end
			t.eq(ClipPlayer.info(style.walk).len, ClipPlayer.info("andar").len, "mesmo passo")
			t.eq(ClipPlayer.info(style.run).len, ClipPlayer.info("correr").len, "mesma corrida")
		end
	end)

	t.test("no cliente: marreta e buzina nas mãos na hora certa, paralisia com um caco por golpe, tudo some", function()
		local RigAnimator = require(Shared.Combat.RigAnimator) :: any
		local Controller = require(StarterPlayer.StarterPlayerScripts.Controllers.ColoradoController) :: any
		local VfxKit = require(Shared.Vfx.VfxKit) :: any
		local camera = Workspace.CurrentCamera
		local rig = CharacterBuilder.rig("Colorado")
		rig:SetAttribute("CharacterId", "Colorado")
		local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
		root.Anchored = true
		root.CFrame = CFrame.new((if camera then camera.CFrame.Position else Vector3.zero) + Vector3.new(0, 0, 30))
		rig.Parent = Workspace
		local ok, err = pcall(function()
			t.ok(RigAnimator.track(rig), "rig animado")
			local function shown(name: string): Model?
				return VfxKit.folder():FindFirstChild(name)
			end
			local clock = os.clock()
			RigAnimator.play(rig, "colorado_marreta", 0.5, 0.1, clock)
			for _ = 1, 30 do
				clock += 1 / 60
				RigAnimator.step(1 / 60, root.Position, clock)
				Controller.step(1 / 60, clock)
			end
			local hammer = shown("ChipoteChillon")
			t.ok(hammer, "marreta na mão")
			local hand = rig:FindFirstChild("Right Arm") :: BasePart
			t.ok(((hammer :: Model):GetPivot().Position - hand.Position).Magnitude < 2.4, "perto da mão")
			for id, item in Controller.PROPS do
				t.ok(ClipPlayer.exists(id) and item.from < item.to and item.to <= ClipPlayer.info(id).len, id)
			end
			for _ = 1, 90 do
				clock += 1 / 60
				RigAnimator.step(1 / 60, root.Position, clock)
				Controller.step(1 / 60, clock)
			end
			t.eq(shown("ChipoteChillon"), nil, "guardada")
			RigAnimator.play(rig, "colorado_buzina", 0.34, 0.1, clock)
			for _ = 1, 20 do
				clock += 1 / 60
				RigAnimator.step(1 / 60, root.Position, clock)
				Controller.step(1 / 60, clock)
			end
			t.ok(shown("Buzina"), "buzina na mão")
			local now = Workspace:GetServerTimeNow()
			rig:SetAttribute("FrozenAt", now)
			rig:SetAttribute("FrozenUntil", now + 3)
			rig:SetAttribute("FrozenHits", 5)
			Controller.step(1 / 60, clock)
			local hold = shown("Paralysis") :: any
			t.ok(hold, "paralisia aparece")
			local bits = 0
			for _, c in hold:GetChildren() do
				bits += if c.Name == "Hanging" then 1 else 0
			end
			t.eq(bits, 9 + 5, "9 cacos e um por golpe")
			rig:SetAttribute("FrozenUntil", nil)
			Controller.step(1 / 60, clock)
			t.eq(shown("Paralysis"), nil, "some com o fim")
		end)
		RigAnimator.untrack(rig)
		rig:Destroy()
		Controller.step(1 / 60);
		(require(Shared.Audio.SoundKit) :: any).clear()
		local Shapes = require(Shared.Vfx.ShapeFx) :: any
		Shapes.clear()
		VfxKit.folder():Destroy()
		if not ok then
			error(err, 0)
		end
	end)

	t.test("no cliente: a marreta sai da mão, vai, volta e é pega; pendurado até soltar, e cai de pé", function()
		local RigAnimator = require(Shared.Combat.RigAnimator) :: any
		local Controller = require(StarterPlayer.StarterPlayerScripts.Controllers.ColoradoController) :: any
		local VfxKit = require(Shared.Vfx.VfxKit) :: any
		local camera = Workspace.CurrentCamera
		local eye = (if camera then camera.CFrame.Position else Vector3.zero) + Vector3.new(0, 400, 0)
		local rig, target = CharacterBuilder.rig("Colorado"), CharacterBuilder.rig("Tyrant")
		local function place(model: Model, at: Vector3)
			local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
			root.Anchored = true
			root.CFrame = CFrame.lookAt(at, at + LOOK)
			model.Parent = Workspace
		end
		rig:SetAttribute("CharacterId", "Colorado")
		place(rig, eye + Vector3.new(0, 0, 30))
		place(target, eye + Vector3.new(0, 6, -6))
		local floor = Instance.new("Part")
		floor.Anchored = true
		floor.Size = Vector3.new(80, 1, 80)
		floor.Position = eye + Vector3.new(0, -13.5, 10)
		floor.Parent = Workspace
		local ok, err = pcall(function()
			t.ok(RigAnimator.track(rig), "rig animado")
			local clock = os.clock()
			local at: { Vector3 } = {}
			local function run(seconds: number)
				for _ = 1, math.floor(seconds * 60 + 0.5) do
					clock += 1 / 60
					RigAnimator.step(1 / 60, eye, clock)
					Controller.step(1 / 60, clock)
					local prop = VfxKit.folder():FindFirstChild("ChipoteChillon") :: Model?
					if prop then
						table.insert(at, prop:GetPivot().Position)
					end
				end
			end
			local function near(name: string): number
				return ((VfxKit.folder():FindFirstChild("ChipoteChillon") :: Model):GetPivot().Position - (rig:FindFirstChild(name) :: BasePart).Position).Magnitude
			end
			RigAnimator.play(rig, "colorado_arremesso", 0.5, 0, clock)
			Controller.onFx("HammerAim", { who = rig, target = target, seconds = 0.5 }, clock)
			run(0.45)
			t.ok(near("Right Arm") < 2.4, "na mão até soltar")
			local shown = #at
			run(0.15) -- the server's word comes late: it is already flying
			t.ok(near("Right Arm") > 4, "voando")
			t.eq(#at - shown, 9, "sem sumir")
			Controller.onFx("HammerThrow", { who = rig, target = target, dir = LOOK, speed = 105 }, clock)
			run(0.2)
			local tip = target:GetPivot().Position
			Controller.onFx("HammerBack", { who = rig, pos = tip, dir = LOOK, seconds = 0.6, met = true }, clock)
			run(0.58)
			t.eq((RigAnimator.doing(rig, clock)), "colorado_pegar", "ergue as mãos")
			t.ok(near("Right Arm") < 5, `chega na mão: {near("Right Arm")}`)
			run(0.1)
			t.ok(near("Right Arm") < 2.6, "pegou")
			for i = 2, #at do
				t.ok((at[i] - at[i - 1]).Magnitude < 5.5, `pulo de {(at[i] - at[i - 1]).Magnitude} no quadro {i}`)
			end
			run(1.4)
			t.eq(VfxKit.folder():FindFirstChild("ChipoteChillon"), nil, "guardada")

			rig:SetAttribute("Clinging", Workspace:GetServerTimeNow() + 60)
			RigAnimator.play(rig, "colorado_salto_ar", 0.7, 0, clock)
			run(1.6)
			t.eq((RigAnimator.doing(rig, clock)), "colorado_salto_ar", "pendurado")
			RigAnimator.play(rig, "colorado_pendurado1", 0.13, 0, clock)
			run(0.8)
			t.eq((RigAnimator.doing(rig, clock)), "colorado_pendurado1", "continua lá")
			rig:SetAttribute("Clinging", nil)
			run(1 / 60)
			t.eq((RigAnimator.doing(rig, clock)), "colorado_pouso", "cai")
			run(2)
			t.eq((RigAnimator.doing(rig, clock)), nil, "de pé")
		end)
		RigAnimator.untrack(rig)
		rig:Destroy()
		target:Destroy()
		floor:Destroy()
		Controller.step(1 / 60);
		(require(Shared.Audio.SoundKit) :: any).clear();
		(require(Shared.Vfx.ShapeFx) :: any).clear()
		VfxKit.folder():Destroy()
		if not ok then
			error(err, 0)
		end
	end)

	t.test("efeitos: partículas só com as nossas texturas, formas com limite, e tudo volta para a reserva", function()
		local Ids = require(Shared.Config.AssetIds) :: any
		local ours = {}
		for name, id in Ids.Particles do
			t.ok(Ids.has(id), `{name}: id`)
			ours[id] = true
		end
		for name, id in (require(Shared.Vfx.VfxKit) :: any).TEX do
			t.ok(ours[id], `VfxKit.TEX.{name}: nossa`)
		end
		-- written in the place too, or the published game may not show them
		local written = game:GetService("ReplicatedStorage"):FindFirstChild("FxTextures")
		for name, id in Ids.Particles do
			local e, d = written and written:FindFirstChild(name), written and written:FindFirstChild(`{name}Image`)
			t.ok(e and (e :: any).Texture == id and d and (d :: any).Texture == id, `{name}: gravada no lugar`)
		end
		for _, root in { Shared, StarterPlayer.StarterPlayerScripts } do
			for _, d in root:GetDescendants() do
				if d:IsA("LuaSourceContainer") then
					local source = string.gsub((d :: any).Source, "%-%-[^\n]*", "")
					t.ok(string.find(source, "textures/particles", 1, true) == nil, `{d.Name}: textura de partícula do Roblox`)
				end
			end
		end
		local Shapes = require(Shared.Vfx.ShapeFx) :: any
		local Kit = require(Shared.Vfx.VfxKit) :: any
		local own = require(Shared.Vfx.ColoradoVfx) :: any
		for _, name in { "Knock", "Tap", "Wave", "Lock", "Kept", "Release", "Launch", "Pop" } do
			for _ = 1, 8 do
				own.play(name, AT, LOOK)
			end
			t.ok(Shapes.count() <= 220, `{name}: {Shapes.count()} peças`)
			for _ = 1, 90 do
				Shapes.step(1 / 60)
			end
			t.eq(Shapes.count(), 0, `{name}: acabou`)
		end
		for _, d in Kit.folder():GetDescendants() do
			if d:IsA("ParticleEmitter") then
				t.ok(ours[d.Texture], `partícula com textura nossa: {d.Texture}`)
			end
		end
		-- no glowing hoops: the owner finds them cheap
		for _, name in { "LaserVfx", "MagnetVfx", "ColoradoVfx" } do
			t.ok(string.find((Shared.Vfx[name] :: any).Source, "TEX.ring", 1, true) == nil, `{name}: sem anel`)
		end
		local hold = own.newHold(1)
		hold.update(AT, 6, 0.5, 1 / 60)
		for _, d in Kit.folder():GetDescendants() do
			t.ok(not d:IsA("Beam"), `sem anel: {d:GetFullName()}`)
			t.ok(not d:IsA("BasePart") or d.Material ~= Enum.Material.Neon, `sem neon: {d:GetFullName()}`)
		end
		hold.destroy()
		Shapes.clear()
		Kit.folder():Destroy()
	end)

	t.test("virar de repente desequilibra um pouco, uma vez, sem balançar de volta", function()
		local lurched = t.fresh(Shared.Combat.RigAnimator).lurched
		local rest = ClipPlayer.sample("colorado_correr", 0)
		local rig = { root = { CFrame = CFrame.identity }, lurch = { slow = Vector3.zero, x = 0, z = 0 } }
		local function tilt(vel: Vector3): number
			local up = (lurched(rig, rest, vel, 1 / 60).T * rest.T:Inverse()).UpVector
			return math.deg(math.asin(up.X))
		end
		for _ = 1, 120 do
			tilt(Vector3.new(26, 0, 0))
		end
		t.ok(math.abs(tilt(Vector3.new(26, 0, 0))) < 0.5, "correndo reto não inclina")
		local most, least = 0, 0
		for _ = 1, 120 do
			local a = tilt(Vector3.new(-26, 0, 0))
			most, least = math.max(most, a), math.min(least, a)
		end
		t.ok(most > 4 and most < 16, `o peito segue para o lado antigo: {most}`)
		t.ok(least > -0.5, "não volta balançando")
		t.ok(math.abs(tilt(Vector3.new(-26, 0, 0))) < 0.5, "e acaba")
	end)

	t.test("a cabeça da marreta deita em cima do chão, nunca dentro, e quem está no ar não muda", function()
		local V = t.fresh(Shared.Vfx.ColoradoVfx)
		local r = Random.new(9)
		for _ = 1, 200 do
			local cf = CFrame.new(0, r:NextNumber(0.9, 5), 0) * CFrame.Angles(r:NextNumber(-3, 3), r:NextNumber(-3, 3), r:NextNumber(-0.3, 0.3))
			local out = V.overFloor(cf, 0, LOOK)
			local head = out * Vector3.new(0, 1.58 * V.HAMMER, 0)
			t.ok(head.Y > 0.3, `cabeça a {head.Y}`)
			t.ok((out.Position - cf.Position).Magnitude < 1e-3, "as mãos não saem do cabo")
			t.eq(V.overFloor(cf, -50, LOOK), cf, "no ar")
		end
	end)

	t.test("marca das anteninhas: em cima do lugar, ou na borda certa quando está fora da tela", function()
		local Trace = require(StarterPlayer.StarterPlayerScripts.Controllers.TraceController) :: any
		for _, s in { { 1280, 720 }, { 844, 390 }, { 390, 844 } } do
			local size, margin = Vector2.new(s[1], s[2]), Vector2.new(96, 62)
			local at, seen = Trace.place(Vector3.new(s[1] / 2 + 20, s[2] / 2, 50), size, margin)
			t.ok(seen and math.abs(at.X - s[1] / 2 - 20) < 0.01, "na tela")
			local right, out = Trace.place(Vector3.new(s[1] * 3, s[2] / 2, 50), size, margin)
			t.ok(not out and math.abs(right.X - (s[1] - 96)) < 0.01, "à direita")
			local behind = Trace.place(Vector3.new(s[1] * 0.9, s[2] / 2, -50), size, margin)
			t.ok(behind.X < s[1] / 2, "atrás: vira para o outro lado")
			for i = 0, 20 do
				local a = i / 20 * math.pi * 2
				local p = Trace.place(Vector3.new(math.cos(a) * 9000, math.sin(a) * 9000, if i % 2 == 0 then 1 else -1), size, margin)
				t.ok(p.X >= 95 and p.X <= s[1] - 95 and p.Y >= 61 and p.Y <= s[2] - 61, "sempre dentro")
			end
		end
	end)
end

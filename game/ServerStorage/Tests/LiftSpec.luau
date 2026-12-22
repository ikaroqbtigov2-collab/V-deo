--!strict
-- The lift: a hero who flies on a car carries one who does not. The rules, both bodies in every phase, and the whole
-- trip on the server with a fake clock and gray bodies far from the map. Nothing presses Play.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local AT = Vector3.new(7600, 200, 7000)
local FRAME = 1 / 30
local LOOK = Vector3.new(0, 0, -1)

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local Config = t.fresh(Shared.Config.LiftConfig)
	local Rules = t.fresh(Shared.Combat.LiftRules)
	local Pose = t.fresh(Shared.Combat.LiftPose)
	local AbilityKit = t.fresh(Shared.Combat.AbilityKit)
	local ClipPlayer = t.fresh(Shared.Combat.ClipPlayer)
	local RigAnimator = t.fresh(Shared.Combat.RigAnimator)
	local CharacterBuilder = t.fresh(Shared.Character.CharacterBuilder)
	local HeroData = t.fresh(Shared.Config.HeroData)

	local function near(a: number, b: number, eps: number, message: string)
		t.ok(math.abs(a - b) <= eps, `{message}: {a} e {b}`)
	end

	-- Where the two hands of a pose are, in the pose's own space.
	local function fist(p: any, part: string): Vector3
		local side = if part == "RA" then 0.5 else -0.5
		return p.T * p[part] * Vector3.new(side, -1.5, 0)
	end

	local function finite(p: any): boolean
		for _, name in { "T", "H", "RA", "LA", "RL", "LL" } do
			for _, v in { (p[name] :: CFrame):GetComponents() } do
				if v ~= v or math.abs(v) > 60 then
					return false
				end
			end
		end
		return true
	end

	t.test("regras: alcance, altura, lado e batida", function()
		local pilot = Vector3.new(0, 9, 0)
		t.ok(Rules.inReach(pilot, Vector3.new(10, 3, 0), 16), "aliado perto, embaixo")
		t.ok(not Rules.inReach(pilot, Vector3.new(20, 3, 0), 16), "longe demais")
		t.ok(Rules.inReach(pilot, Vector3.new(4, 12, 0), 16), "aliado num telhado, um pouco acima")
		t.ok(not Rules.inReach(pilot, Vector3.new(4, 20, 0), 16), "aliado bem acima do carro")
		t.ok(Rules.inReach(Vector3.new(0, 40, 0), Vector3.new(30, 3, 0), Config.OfferRange), "de longe e do alto o ímã alcança")
		t.ok(not Rules.inReach(Vector3.new(0, 80, 0), Vector3.new(4, 3, 0), Config.OfferRange), "alto demais")
		t.eq(Rules.side(CFrame.identity, Vector3.new(5, 0, 0)), 1, "direita")
		t.eq(Rules.side(CFrame.Angles(0, math.pi, 0), Vector3.new(5, 0, 0)), -1, "esquerda")
		t.ok(Rules.tearsOff(Vector3.new(60, 0, 0)) and not Rules.tearsOff(Vector3.new(20, 0, 0)) and not Rules.tearsOff(nil), "batida")
		t.ok(Rules.runSeconds(0) >= Config.RunMin and Rules.runSeconds(500) <= Config.RunMax, "corrida até o carro")
	end)

	t.test("as poses não saltam, dos dois lados", function()
		for _, side in { 1, -1 } do
			local from = CFrame.new(11 * side, -6, 6)
			local run = 0.4
			local last: any, lastMate: any = nil, nil
			local dt = 1 / 60
			local stop = run + Pose.BOARD + 0.6
			for i = 0, math.floor((stop + Pose.HOP) / dt) do
				local time = i * dt
				local off = if time > stop then time - stop else nil
				local pilot = Pose.pilot(time, run, off, 0, side, nil, time)
				local mate = Pose.mate(time, run, off, from, 0, side, nil, pilot.T, time)
				t.ok(finite(pilot) and finite(mate), `pose inválida em {time}`)
				if last then
					t.ok((pilot.T.Position - last.T.Position).Magnitude < 0.5, `piloto salta em {time} lado {side}`)
					t.ok((mate.T.Position - lastMate.T.Position).Magnitude < 1.1, `passageiro salta em {time} lado {side}`)
					for _, part in { "RA", "LA" } do
						local jump = (fist(mate, part) - fist(lastMate, part)).Magnitude
						t.ok(jump < 1.7, `{part} do passageiro salta {jump} em {time} lado {side}`)
					end
				end
				last, lastMate = pilot, mate
			end
		end
	end)

	t.test("puxado do alto: sobe sem salto e com as pernas soltas, não correndo no ar", function()
		for _, side in { 1, -1 } do
			local from = CFrame.new(30 * side, -40, 8)
			local run = Rules.runSeconds((from.Position - Pose.foot(side)).Magnitude)
			local last: any = nil
			for i = 0, math.floor((run + 0.3) * 60) do
				local pilot = Pose.pilot(i / 60, run, nil, 0, side, nil, 0)
				local mate = Pose.mate(i / 60, run, nil, from, 0, side, nil, pilot.T, 0)
				t.ok(finite(mate), "pose inválida")
				if last then
					t.ok((mate.T.Position - last.T.Position).Magnitude < 2.2, `salta em {i} lado {side}`)
				end
				last = mate
			end
		end
	end)

	t.test("voando, a mão fica nas costas do piloto e os pés no teto", function()
		for _, side in { 1, -1 } do
			for _, s in {
				{ along = 0, across = 0, sink = 0, wind = 0 },
				{ along = 0.24, across = 0, sink = 0.1, wind = 1 },
				{ along = -0.2, across = 0.18, sink = 0, wind = 1 },
				{ along = 0.1, across = -0.2, sink = -0.1, wind = 0.5 },
			} do
				for _, boost in { 0, 1 } do
					local pilot = Pose.pilot(9, 0.3, nil, boost, side, s, 1)
					local mate = Pose.mate(9, 0.3, nil, CFrame.identity, boost, side, s, pilot.T, 1)
					local hold = if side > 0 then "RA" else "LA"
					local onBack = pilot.T:PointToObjectSpace(fist(mate, hold))
					t.ok(math.abs(onBack.X) < 1.05 and math.abs(onBack.Y) < 1.05 and math.abs(onBack.Z) < 1.25, `mão fora das costas: {onBack}`)
					for name, p in { piloto = pilot, passageiro = mate } do
						for _, leg in { "RL", "LL" } do
							local low = math.huge
							for _, x in { -0.5, 0.5 } do
								for _, z in { -0.5, 0.5 } do
									low = math.min(low, ((p[leg] :: CFrame) * Vector3.new(x - ClipPlayer.PIVOT[leg].X, -2, z)).Y + 3)
								end
							end
							t.ok(math.abs(low) < 0.25, `pé do {name} a {low} do teto`)
						end
					end
				end
			end
		end
	end)

	t.test("o espelho é o mesmo movimento do outro lado", function()
		local from = CFrame.new(9, -6, 5)
		for _, time in { 0, 0.2, 0.7, 1.4, 3 } do
			local right = Pose.pilot(time, 0.3, nil, 0, 1, nil, 0)
			local left = Pose.pilot(time, 0.3, nil, 0, -1, nil, 0)
			near(right.T.X, -left.T.X, 1e-3, "piloto")
			local a = Pose.mate(time, 0.3, nil, from, 0, 1, nil, right.T, 0)
			local b = Pose.mate(time, 0.3, nil, ClipPlayer.flip(from), 0, -1, nil, left.T, 0)
			near(a.T.X, -b.T.X, 1e-3, "passageiro X")
			near(a.T.Z, b.T.Z, 1e-3, "passageiro Z")
		end
		near(Pose.seat(1).X, -Pose.seat(-1).X, 1e-6, "lugar")
	end)

	t.test("quem corre até o carro sai de onde estava e dá a volta", function()
		local from = CFrame.new(1, -6, -9) -- in front of the car
		local first = Pose.place(0, 0.5, nil, from, 1)
		t.ok((first.Position - from.Position).Magnitude < 0.05, "começa onde estava")
		for i = 0, 20 do
			local at = Pose.place(i / 20 * 0.5, 0.5, nil, from, 1).Position
			t.ok(math.abs(at.Z) > 7 or at.X > 2.6, `atravessa o carro em {at}`)
		end
	end)

	t.test("na carona só valem tiros e a saída", function()
		for _, kind in { "bolts", "beam", "projectile", "thrust" } do
			t.ok(AbilityKit.onLift(kind), kind)
		end
		for _, kind in { "metalRide", "dash", "aoe", "nope" } do
			t.ok(not AbilityKit.onLift(kind), kind)
		end
	end)

	-- The server ------------------------------------------------------------------------------------------

	local function lab(body: (l: any) -> ())
		local folder = Instance.new("Folder")
		folder.Name = "LiftLab"
		local floor = Instance.new("Part")
		floor.Name = "Floor"
		floor.Anchored = true
		floor.Size = Vector3.new(500, 4, 500)
		floor.Position = AT - Vector3.new(0, 2, 0)
		floor.Parent = folder
		folder.Parent = Workspace
		local hadEffects = Workspace:FindFirstChild("CombatEffects") ~= nil
		local services = ServerScriptService.Services:Clone()
		services.Name = "LiftLabServices"
		services.Parent = ServerScriptService
		local ok, err = pcall(function()
			local S = (require :: any)(services.CombatService)
			local Lift = (require :: any)(services.LiftService)
			local clock = 1000
			local sent: { any } = {}
			local events = {
				FireAllClients = function(_, kind: string, p: any)
					table.insert(sent, { kind = kind, p = p })
				end,
				FireClient = function(_, _, kind: string, p: any)
					table.insert(sent, { kind = kind, p = p })
				end,
			}
			local function now(): number
				return clock
			end
			S.prepare(events, now)
			local hooks: { [string]: any } = {
				phase = function()
					return "Match"
				end,
			}
			for _, name in { "impact", "sweep", "heap", "news", "reportHit", "keepCar" } do
				hooks[name] = function()
					return 0
				end
			end
			S.setHooks(hooks)
			Lift.prepare(events, now)
			local l: any
			l = {
				S = S, Lift = Lift, folder = folder, sent = sent,
				now = now,
				body = function(id: string, team: string, at: Vector3)
					local rig = CharacterBuilder.rig(id)
					rig.Name = `{id}{#folder:GetChildren()}`
					local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
					rig:PivotTo(CFrame.new(AT + at + Vector3.new(0, 3, 0)))
					root.CFrame = CFrame.new(AT + at + Vector3.new(0, 3, 0))
					rig.Parent = folder
					local def = (HeroData :: any)[id]
					return S.register(rig, { team = team, kind = team, id = id, abilities = if def then def.abilities else {} })
				end,
				run = function(seconds: number)
					for _ = 1, math.ceil(seconds / FRAME) do
						clock += FRAME
						S.stepAbilities(FRAME)
						Lift.check()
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
			}
			body(l)
			S.resetAll()
		end)
		services:Destroy()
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

	local function carIn(l: any, at: Vector3): Model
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

	-- Ímã on a real car, low over the street, and Fulgor on foot at its side.
	local function flying(l: any, mateAt: Vector3?, mateId: string?): (any, any)
		local car: Model? = carIn(l, Vector3.new(0, 1.5, -10))
		l.S.setHooks({
			grabCar = function()
				local c = car
				car = nil
				return c
			end,
		})
		local pilot = l.body("Magnet", "Hero", Vector3.zero)
		local mate = l.body(mateId or "Flare", "Hero", mateAt or Vector3.new(9, 0, 4))
		l.S.act(pilot.character, "Ability", "R", LOOK)
		l.run(1.4) -- the car slides under the feet (no physics here: it is taken for arrived after a while)
		t.ok(pilot.channel and pilot.channel.kind == "Ride", "não montou")
		pilot.root.CFrame = CFrame.new(AT + Vector3.new(0, 9, 0))
		pilot.root.AssemblyLinearVelocity = Vector3.zero
		return pilot, mate
	end

	local function together(l: any): (any, any)
		local pilot, mate = flying(l)
		l.S.act(pilot.character, "Grab")
		l.S.act(mate.character, "Drive")
		t.ok(mate.lifted == pilot and pilot.mate == mate, "não embarcou")
		return pilot, mate
	end

	t.test("oferecer, recolher, e a mão que espera sem prazo", function()
		lab(function(l)
			local pilot, mate = flying(l)
			t.eq(pilot.character:GetAttribute("RideCar"), true, "carro de verdade")
			l.S.act(pilot.character, "Grab")
			t.eq(pilot.character:GetAttribute("LiftMode"), "offer", "ofereceu")
			t.eq(l.last("LiftOffer").to, mate.character, "avisa o aliado")
			l.S.act(pilot.character, "Grab")
			t.eq(pilot.character:GetAttribute("LiftMode"), "", "recolheu")
			l.run(0.5)
			l.S.act(pilot.character, "Grab")
			l.run(40)
			t.eq(pilot.character:GetAttribute("LiftMode"), "offer", "continua estendida")
			t.ok(mate.lifted == nil, "ninguém subiu")
			l.S.act(mate.character, "Drive")
			t.ok(mate.lifted == pilot, "e ainda vale")
		end)
	end)

	t.test("o aliado pede primeiro: um toque de cada basta, mesmo de longe", function()
		lab(function(l)
			local pilot, mate = flying(l, Vector3.new(90, 0, 0))
			l.S.act(mate.character, "Drive")
			t.ok(mate.lifted == nil, "só pediu")
			t.eq(l.last("LiftAsk").pilot, pilot.character, "avisa o Ímã")
			l.S.act(pilot.character, "Grab")
			t.eq(pilot.character:GetAttribute("LiftMode"), "offer", "longe: a mão espera")
			l.run(2)
			t.ok(mate.lifted == nil, "ainda longe")
			pilot.root.CFrame = CFrame.new(AT + Vector3.new(60, 38, 5)) -- high over the street, and moving
			pilot.root.AssemblyLinearVelocity = Vector3.new(60, 0, 0)
			l.run(0.2)
			t.ok(mate.lifted == pilot, "puxou sozinho ao chegar perto")
			t.ok(mate.character:GetAttribute("LiftRun") > 0.5, "o caminho leva um tempo")
		end)
		lab(function(l)
			local pilot, mate = flying(l, Vector3.new(30, 0, 0))
			l.S.act(mate.character, "Drive")
			l.S.act(pilot.character, "Grab")
			t.ok(mate.lifted == pilot, "pediu, o Ímã respondeu: subiu na hora")
		end)
		lab(function(l)
			local pilot, mate = flying(l, Vector3.new(30, 0, 0))
			local wall = Instance.new("Part")
			wall.Anchored = true
			wall.Size = Vector3.new(2, 60, 60)
			wall.Position = AT + Vector3.new(18, 30, 0)
			wall.Parent = l.folder
			l.S.act(pilot.character, "Grab")
			l.S.act(mate.character, "Drive")
			t.ok(mate.lifted == nil, "não atravessa parede")
		end)
	end)

	t.test("sem aliado por perto ou sem carro não oferece", function()
		lab(function(l)
			local pilot, mate = flying(l, Vector3.new(Config.NearRange + 20, 0, 0))
			l.S.act(pilot.character, "Grab")
			t.ok(not l.Lift.offering(pilot), "aliado longe")
			mate.root.CFrame = CFrame.new(AT + Vector3.new(8, 3, 0))
			pilot.channel.car = nil
			l.S.act(pilot.character, "Grab")
			t.ok(not l.Lift.offering(pilot), "sucata não leva ninguém")
		end)
	end)

	t.test("variante não pega carona, e ninguém sobe sem convite", function()
		lab(function(l)
			local pilot, mate = flying(l)
			l.S.act(mate.character, "Drive")
			t.ok(mate.lifted == nil, "sem convite")
			local foe = l.body("Titan", "Variant", Vector3.new(-8, 0, 0))
			l.S.act(pilot.character, "Grab")
			l.S.act(foe.character, "Drive")
			t.ok(foe.lifted == nil, "variante")
			l.S.act(mate.character, "Drive")
			t.ok(mate.lifted == pilot, "o aliado sobe")
		end)
	end)

	t.test("embarcar: preso, sem peso, sem colisão, e o voo não tem fim", function()
		lab(function(l)
			local pilot, mate = together(l)
			local weld = mate.root:FindFirstChild("LiftWeld") :: Weld
			t.ok(weld and weld.Part0 == pilot.root and weld.Part1 == mate.root, "solda")
			for _, p in mate.character:GetDescendants() do
				if p:IsA("BasePart") then
					t.ok(p.Massless and not p.CanCollide, `{p.Name} pesa ou bate`)
				end
			end
			t.eq(mate.character:GetAttribute("Lifted"), true, "atributo")
			t.eq(mate.character:GetAttribute("LiftSide"), 1, "lado")
			t.eq(typeof(mate.character:GetAttribute("LiftFrom")), "CFrame", "de onde saiu")
			t.eq(pilot.character:GetAttribute("LiftMode"), "mate", "piloto")
			t.eq(pilot.channel.maxTime, math.huge, "sem limite")
			local started = pilot.channel.startT
			l.run(3)
			l.S.act(mate.character, "Drive")
			l.run(Pose.HOP + 0.2)
			t.ok(mate.lifted == nil, "desceu")
			pilot.root.CFrame = CFrame.new(AT + Vector3.new(0, 9, 0))
			mate.root.CFrame = CFrame.new(AT + Vector3.new(8, 3, 0))
			l.run(1)
			l.S.act(pilot.character, "Grab")
			l.S.act(mate.character, "Drive")
			t.ok(mate.lifted == pilot, "sobe de novo")
			t.eq(pilot.channel.startT, started, "a segunda carona não recomeça o tempo")
		end)
	end)

	t.test("voa por minutos, e quando o voo acaba o passageiro é solto", function()
		lab(function(l)
			local pilot, mate = together(l)
			l.run(240)
			t.ok(mate.lifted == pilot, "ainda voando")
			local foe = l.body("Titan", "Variant", Vector3.new(-6, 0, 0))
			l.S.hit(foe, pilot, { amount = 1, stun = 1, guardCost = 0, source = "m1", knock = Vector3.new(90, 40, 0) })
			l.run(0.3)
			t.ok(pilot.channel == nil and mate.lifted == nil and pilot.mate == nil, "acabou")
			t.ok(mate.root:FindFirstChild("LiftWeld") == nil, "sem solda")
			t.eq(mate.character:GetAttribute("Lifted"), false, "atributo")
			t.ok(pilot.character:GetAttribute("RideCar") == nil, "sem carro")
		end)
	end)

	t.test("soltar: gesto, salto para fora, corpo como era", function()
		lab(function(l)
			local pilot, mate = flying(l)
			local before = {}
			for _, p in mate.character:GetDescendants() do
				if p:IsA("BasePart") then
					before[p] = { p.Massless, p.CanCollide }
				end
			end
			l.S.act(pilot.character, "Grab")
			l.S.act(mate.character, "Drive")
			l.S.act(mate.character, "Drive")
			l.run(0.1)
			t.ok(mate.lifted == pilot and mate.character:GetAttribute("LiftOff") == 0, "não solta no meio da subida")
			l.run(3)
			l.S.act(pilot.character, "Grab") -- the pilot lets them off
			t.ok(mate.character:GetAttribute("LiftOff") > 0 and mate.lifted == pilot, "o gesto vem antes")
			pilot.root.CFrame = CFrame.new(AT + Vector3.new(0, 30, 0))
			l.run(Pose.HOP + 0.1)
			t.ok(mate.lifted == nil, "soltou")
			t.ok(mate.root.Position.X > AT.X + 1, "saiu pelo lado certo")
			t.ok(mate.root.AssemblyLinearVelocity.X > 10, "vai para fora")
			for p, was in before do
				t.ok(p.Massless == was[1] and p.CanCollide == was[2], `{p.Name} não voltou ao normal`)
			end
			t.ok(pilot.channel ~= nil, "o piloto continua voando")
			t.ok(not mate.humanoid.PlatformStand, "de pé")
		end)
	end)

	t.test("o passageiro atira, mas não bate, não bloqueia nem esquiva", function()
		lab(function(l)
			local pilot, mate = together(l)
			l.S.act(mate.character, "Ability", "Q", LOOK)
			t.ok(mate.channel == nil, "as mãos ainda estão ocupadas")
			l.run(2.4)
			l.S.act(mate.character, "Block", true)
			t.ok(not mate.state.blocking, "bloqueou")
			l.S.act(mate.character, "Ability", "G", LOOK)
			t.ok(mate.channel == nil, "definitiva na carona")
			l.S.act(mate.character, "Ability", "E", LOOK)
			t.ok(mate.channel ~= nil, "o raio funciona")
			t.ok(mate.lifted == pilot, "e continua em cima")
			l.S.act(mate.character, "Release", "E")
			l.run(0.3)
		end)
	end)

	t.test("batida forte derruba, fraca não; o R sai por cima", function()
		lab(function(l)
			local pilot, mate = together(l)
			local foe = l.body("Titan", "Variant", Vector3.new(-6, 0, 0))
			l.run(2.4)
			l.S.hit(foe, mate, { amount = 5, stun = 0, guardCost = 0, source = "m1", knock = Vector3.new(20, 5, 0) })
			t.ok(mate.lifted == pilot, "golpe fraco")
			l.S.hit(foe, mate, { amount = 5, stun = 0, guardCost = 0, source = "m1", knock = Vector3.new(80, 30, 0) })
			t.ok(mate.lifted == nil, "golpe forte")
		end)
		lab(function(l)
			local _, mate = together(l)
			l.run(2.4)
			l.S.act(mate.character, "Ability", "R", LOOK)
			t.ok(mate.lifted == nil, "saiu")
			t.ok(mate.root.AssemblyLinearVelocity.Y > 40, "para cima")
		end)
	end)

	t.test("Ímã arremessa o carro, some ou cai: o passageiro sai antes", function()
		for _, how in { "throw", "stun", "gone", "mateGone" } do
			lab(function(l)
				local pilot, mate = together(l)
				local foe = l.body("Titan", "Variant", Vector3.new(-6, 0, 0))
				l.run(2.4)
				if how == "throw" then
					l.S.act(pilot.character, "Ability", "R", LOOK)
				elseif how == "stun" then
					l.S.hit(foe, pilot, { amount = 1, stun = 1, guardCost = 0, source = "m1", knock = Vector3.new(90, 40, 0) })
				elseif how == "gone" then
					pilot.character.Parent = nil
				else
					mate.character.Parent = nil
				end
				l.run(0.3)
				t.ok(mate.lifted == nil and pilot.mate == nil, `{how}: ficou preso`)
				t.ok(mate.root:FindFirstChild("LiftWeld") == nil, `{how}: solda`)
			end)
		end
	end)

	t.test("a solda que some volta sozinha", function()
		lab(function(l)
			local pilot, mate = together(l)
			mate.root.LiftWeld:Destroy()
			l.run(0.1)
			t.ok(mate.root:FindFirstChild("LiftWeld") ~= nil and mate.lifted == pilot, "continua preso")
		end)
	end)

	t.test("no boneco: subir, voar, saltar e pousar sem salto na tela", function()
		lab(function(l)
			local pilot, mate = flying(l)
			local A = RigAnimator
			t.ok(A.track(pilot.character) and A.track(mate.character), "sem animação")
			local last: { [any]: Vector3 } = {}
			local worst = 0
			local function show(seconds: number)
				for _ = 1, math.ceil(seconds / FRAME) do
					l.run(FRAME * 0.9)
					A.step(FRAME, pilot.root.Position, l.now(), l.now())
					for _, c in { mate, pilot } do
						local torso = c.root.CFrame * A.shownAt(c.character)
						local before = last[c]
						if before then
							worst = math.max(worst, (torso - before).Magnitude)
						end
						last[c] = torso
					end
				end
			end
			show(0.6)
			l.S.act(pilot.character, "Grab")
			show(0.8)
			worst = 0
			l.S.act(mate.character, "Drive")
			show(2.6)
			t.ok(worst < 2.4, `corpo salta {worst} ao subir`)
			local onRoof = pilot.root.CFrame:PointToObjectSpace(last[mate])
			t.ok(math.abs(onRoof.Y) < 0.9 and onRoof.Z > 1.2 and onRoof.Z < 3.6, `lugar no teto: {onRoof}`)
			A.untrack(pilot.character)
			A.untrack(mate.character)
		end)
	end)

	t.test("ligado no jogo: servidor, cliente e telas", function()
		t.ok(string.find((ServerScriptService.Main :: any).Source, '"LiftService"', 1, true), "Main")
		local scripts = StarterPlayer.StarterPlayerScripts
		t.ok(string.find((scripts.ClientMain :: any).Source, '"LiftController"', 1, true), "ClientMain")
		local touch = (scripts.Controllers.TouchController :: any).Source
		for _, key in { "offer", "cancel", "release", "accept", "drop" } do
			t.ok(string.find(touch, `{key} = "`, 1, true), `botão do celular sem {key}`)
		end
	end)
end

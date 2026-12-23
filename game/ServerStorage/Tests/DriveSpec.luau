--!strict
-- Driving: the car's movement (DriveRules, pure), and the server side end to end with copies of the services, a
-- fake clock, gray bodies far from the map and a street car. Nothing presses Play.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local AT = Vector3.new(-7000, 200, 7000)

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local DriveConfig = require(Shared.Config.DriveConfig) :: any
	local DriveRules = t.fresh(Shared.City.DriveRules)
	local DrivePose = t.fresh(Shared.Combat.DrivePose)
	local CarVisual = t.fresh(Shared.City.CarVisual)
	local VehicleKit = t.fresh(Shared.City.VehicleKit)
	local CharacterBuilder = t.fresh(Shared.Character.CharacterBuilder)
	local HeroData = t.fresh(Shared.Config.HeroData)
	local FEEL, HIT, CAR = DriveConfig.Feel, DriveConfig.Hit, DriveConfig.Car

	local ROAD = { on = true, road = true }
	local function run(s: any, seconds: number, throttle: number, steer: number, handbrake: boolean?, ground: any?)
		for _ = 1, math.floor(seconds * 60 + 0.5) do
			DriveRules.step(s, { throttle = throttle, steer = steer, handbrake = handbrake == true }, ground or ROAD, 1 / 60)
		end
		return s
	end

	-- Movement --------------------------------------------------------------------------------------

	t.test("acelera forte no começo, chega na máxima e freia curto", function()
		local s = run(DriveRules.new(), 1.5, 1, 0)
		t.ok(s.forward > 45, `1,5 s: {s.forward}`)
		run(s, 6, 1, 0)
		t.ok(s.forward > FEEL.maxSpeed * 0.97 and s.forward <= FEEL.maxSpeed + 0.01, `máxima: {s.forward}`)
		run(s, 1.15, -1, 0)
		t.ok(s.forward < 8, `freou: {s.forward}`)
		run(s, 3, -1, 0)
		t.ok(s.forward < -15 and s.forward >= -FEEL.reverseSpeed - 0.01, `ré: {s.forward}`)
	end)

	t.test("vira para o lado certo, fechado devagar e aberto rápido, e parado não gira", function()
		local slow = run(DriveRules.new(25), 0.8, 0.3, 1)
		local fast = run(DriveRules.new(FEEL.maxSpeed), 0.8, 1, 1)
		t.ok(slow.yaw > 0 and fast.yaw > 0, "direita é positivo")
		t.ok(slow.yaw > fast.yaw * 1.2, "devagar vira mais")
		t.ok(math.abs(run(DriveRules.new(), 1, 0, 1).yaw) < 0.01, "parado não gira")
		t.ok(run(DriveRules.new(-15), 0.5, -1, 1).yaw < 0, "de ré a frente vai para o outro lado")
	end)

	t.test("freio de mão derrapa e o carro se recupera sem balançar", function()
		local s = run(DriveRules.new(60), 0.45, 1, 1, true)
		t.ok(s.sliding and math.abs(s.side) > FEEL.slideAt * 0.6, `de lado: {s.side}`)
		run(s, 2, 1, 0)
		t.ok(not s.sliding and math.abs(s.side) < 2, `voltou: {s.side}`)
		-- the body leans and comes back without crossing over to the other side
		local c = run(DriveRules.new(50), 0.7, 0.5, 1)
		local lean = math.sign(c.roll)
		t.ok(math.abs(c.roll) > 0.01 and math.abs(c.roll) <= FEEL.rollMax + 1e-6, "inclina pouco")
		for _ = 1, 90 do
			run(c, 1 / 60, 0.5, 0)
			t.ok(c.roll * lean > -0.004, "sem efeito de mola")
		end
	end)

	t.test("calçada segura o carro; batida tira só o que ia contra a parede", function()
		local s = run(DriveRules.new(FEEL.maxSpeed), 3, 1, 0, false, { on = true, road = false })
		t.ok(s.forward <= FEEL.maxSpeed * FEEL.offRoad + 1, `fora da rua: {s.forward}`)
		local b = DriveRules.new(60)
		t.ok(DriveRules.bump(b, Vector3.new(0, 0, 1)) > 50, "força da batida de frente")
		t.ok(b.forward < 20, "de frente para")
		local side = DriveRules.new(60)
		DriveRules.bump(side, Vector3.new(1, 0, 0))
		t.ok(side.forward > 50, "raspando de lado continua")
	end)

	t.test("dano: atropelar só acima da velocidade; a lataria divide o golpe", function()
		t.eq(DriveRules.runOver(HIT.fromSpeed - 1), 0, "devagar só empurra")
		t.ok(DriveRules.runOver(50) > 10 and DriveRules.runOver(999) <= HIT.maxDamage, "tem limite")
		local car, driver = DriveRules.share(100, CAR.health)
		t.ok(math.abs(car - 100 * CAR.absorb) < 0.01 and math.abs(car + driver - 100) < 0.01, "divide")
		local last, rest = DriveRules.share(100, 5)
		t.ok(last == 5 and rest == 95, "lataria acabando protege só o que resta")
	end)

	t.test("distância: posições em rajada passam, correr demais ou saltar não", function()
		local full = DriveRules.fullAllowance()
		-- nothing arrives for two seconds, then all of it at once, again and again
		local saved, good = full, true
		for _ = 1, 20 do
			for i = 1, 20 do
				local ok
				ok, saved = DriveRules.allow(saved, if i == 20 then FEEL.maxSpeed * 2 else 0, 0.1)
				good = good and ok
			end
		end
		t.ok(good, "engasgo de 2 s na velocidade máxima")
		local fast, caught = full, false
		for _ = 1, 100 do
			local ok
			ok, fast = DriveRules.allow(fast, FEEL.maxSpeed * 0.2, 0.1) -- twice the top speed
			caught = caught or not ok
		end
		t.ok(caught, "o dobro da máxima não dura")
		t.ok(not DriveRules.allow(full, full + 60, 0.1), "salto grande")
		t.ok(not DriveRules.allow(full, 0 / 0, 0.1), "número inválido")
	end)

	-- The model and the poses --------------------------------------------------------------------------

	t.test("carro: quatro níveis de detalhe, sem material de textura, corpo de física igual", function()
		local far, mid, near = CarVisual.new("car", 1, "far"), CarVisual.new("taxi", 2, "mid"), CarVisual.new("car", 3, "near")
		t.ok(far.count < mid.count and mid.count < 90 and near.count > mid.count * 3 and near.count < 320, `blocos: {far.count}, {mid.count} e {near.count}`)
		t.eq(#near.groups, 5, "carroceria e quatro rodas que giram")
		local parts, places = {}, {}
		CarVisual.frames(near, CFrame.new(AT), {}, parts, places)
		CarVisual.frames(near, CFrame.new(AT), {}, parts, places)
		t.eq(#parts, 5, "parado não é movido de novo")
		for _, v in { far, mid, near } do
			for _, p in v.model:GetDescendants() do
				if p:IsA("BasePart") then
					t.ok(p.Material == Enum.Material.SmoothPlastic or p.Material == Enum.Material.Plastic or p.Material == Enum.Material.Neon, `{p.Name}: {p.Material.Name}`)
					t.ok(not p.CanCollide and not p.CanQuery and not p.CanTouch, "só desenho")
				end
			end
			v.model:Destroy()
		end
		local shell = VehicleKit.build("car", 3)
		t.eq(shell:GetAttribute("Kind"), "car", "Kind")
		t.ok(shell.PrimaryPart and #shell:GetChildren() == 6, "seis blocos invisíveis")
		shell:Destroy()
	end)

	local STILL = { hand = 0, side = 0, pitch = 0, look = 0 }
	t.test("entrar no carro: as poses são contínuas e a porta abre e fecha", function()
		for _, side in { -1, 1 } do
			local before = DrivePose.enter(0, side, STILL)
			for i = 1, 66 do
				local pose = DrivePose.enter(i / 60, side, STILL)
				for name, cf in pose do
					local was = before[name] :: CFrame
					local _, angle = (was:Inverse() * cf):ToAxisAngle()
					t.ok((was.Position - cf.Position).Magnitude < 0.5 and angle < math.rad(26), `lado {side} quadro {i} {name}`)
				end
				before = pose
			end
		end
		local widest = 0
		for i = 0, 66 do
			widest = math.max(widest, math.abs(DrivePose.doorIn(i / 60)))
		end
		t.ok(widest > 0.8 and math.abs(DrivePose.doorIn(DrivePose.ENTER)) < 0.02, "abre e fecha")
	end)

	t.test("roubar o carro: ladrão e motorista contínuos, porta abre e fecha, acaba no volante", function()
		for _, one in { { DrivePose.STEAL, function(x) return DrivePose.steal(x, STILL) end }, { DrivePose.PULLED, DrivePose.pulled } } :: { any } do
			local before = one[2](0)
			for i = 1, math.ceil(one[1] * 60) do
				local pose = one[2](i / 60)
				for name, cf in pose do
					local was = before[name] :: CFrame
					local _, angle = (was:Inverse() * cf):ToAxisAngle()
					t.ok((was.Position - cf.Position).Magnitude < 0.6 and angle < math.rad(30), `quadro {i} {name}: {(was.Position - cf.Position).Magnitude}, {math.deg(angle)}`)
				end
				before = pose
			end
		end
		local seated = DrivePose.seated(STILL)
		for name, cf in DrivePose.steal(DrivePose.STEAL, STILL) do
			t.ok((cf.Position - (seated[name] :: CFrame).Position).Magnitude < 0.02, `{name} no volante`)
		end
		local widest = 0
		for i = 0, 140 do
			widest = math.max(widest, math.abs(DrivePose.doorSteal(i / 60)))
		end
		t.ok(widest > 0.8 and math.abs(DrivePose.doorSteal(DrivePose.STEAL)) < 0.02 and math.abs(DrivePose.doorSteal(0)) < 0.02, "abre e fecha")
		local E = (require(ReplicatedStorage.Shared.Config.DriveConfig) :: any).Enter
		t.ok(E.stealControl > E.control and E.stealControl <= DrivePose.STEAL and E.stealSettle >= E.stealControl, "o volante responde no fim da cena")
	end)

	t.test("sair do carro: do banco até ficar em pé ao lado, sem salto, e a porta abre e fecha", function()
		for _, side in { -1, 1 } do
			local home = DrivePose.spot(side)
			local before = DrivePose.exit(0, side)
			local start = home * before.T
			t.ok((start.Position - (DrivePose.SEAT * DrivePose.seated(STILL).T).Position).Magnitude < 0.35, `lado {side}: começa no banco`)
			for i = 1, 75 do
				local pose = DrivePose.exit(i / 60, side)
				for name, cf in pose do
					local was = before[name] :: CFrame
					local _, angle = (was:Inverse() * cf):ToAxisAngle()
					t.ok((was.Position - cf.Position).Magnitude < 0.5 and angle < math.rad(26), `lado {side} quadro {i} {name}: {(was.Position - cf.Position).Magnitude} {math.deg(angle)}`)
				end
				before = pose
			end
			t.ok(before.T.Position.Magnitude < 0.05 and before.T.UpVector.Y > 0.999, "termina em pé, em cima da raiz")
			t.ok(before.T.LookVector.Z < -0.99, "virado para a frente do carro")
			local free = DrivePose.exit(DrivePose.FREE, side)
			t.ok(math.abs(free.T.Position.Y) < 0.15 and free.T.UpVector.Y > 0.95, "quando pode andar já está de pé")
		end
		t.ok((DriveConfig.Exits[1] - DrivePose.spot(-1).Position).Magnitude < 1e-3 and (DriveConfig.Exits[2] - DrivePose.spot(1).Position).Magnitude < 1e-3, "o servidor põe a raiz onde a animação acaba")
		local widest = 0
		for i = 0, 75 do
			widest = math.max(widest, math.abs(DrivePose.doorOut(i / 60)))
		end
		t.ok(widest > 1 and math.abs(DrivePose.doorOut(0)) < 0.02 and math.abs(DrivePose.doorOut(DrivePose.EXIT)) < 0.02, "a porta")
		t.ok(DrivePose.doorLeap(0.2) > 0.9 and math.abs(DrivePose.doorLeap(DrivePose.LEAP_DOOR)) < 0.02, "a porta no salto")
	end)

	t.test("na tela o corpo sai do banco sem teleportar, mesmo com a raiz chegando atrasada", function()
		local hadDynamic = Workspace:FindFirstChild("CityDynamic")
		local dynamic = hadDynamic or Instance.new("Folder")
		dynamic.Name = "CityDynamic"
		dynamic.Parent = Workspace
		local car = VehicleKit.build("car", 3)
		car:SetAttribute("VehicleId", "teste_sair")
		for _, p in car:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = true
			end
		end
		car.Parent = dynamic
		local rig = CharacterBuilder.rig("Flare")
		rig.Parent = dynamic
		local ok, err = pcall(function()
			local chassis = car.PrimaryPart :: BasePart
			local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
			root.Anchored = true
			for _, case in { { kind = "step", side = -1, late = 0 }, { kind = "step", side = 1, late = 3 }, { kind = "leap", side = -1, late = 2 } } do
				local A = t.fresh(Shared.Combat.RigAnimator)
				local clock, st = 100, 5000
				chassis.CFrame = CFrame.new(AT + Vector3.new(0, 2.35, 0)) * CFrame.Angles(0, 0.7, 0)
				root.CFrame = chassis.CFrame * DrivePose.SEAT
				rig:SetAttribute("ExitAt", nil)
				rig:SetAttribute("DriveAt", 4000)
				rig:SetAttribute("Driving", true)
				t.ok(A.track(rig), "acompanha")
				local entry = A.tracked()[rig]
				local function frame(): Vector3
					clock += 1 / 60
					st += 1 / 60
					A.step(1 / 60, root.Position, clock, st)
					return (root.CFrame * entry.out.T).Position
				end
				for _ = 1, 40 do
					frame()
				end
				local was = frame()
				rig:SetAttribute("ExitKind", case.kind)
				rig:SetAttribute("ExitSide", case.side)
				rig:SetAttribute("ExitCar", "teste_sair")
				rig:SetAttribute("ExitAt", st)
				rig:SetAttribute("Driving", nil)
				local spot = chassis.CFrame * DrivePose.spot(case.side)
				local limit = if case.kind == "leap" then 0.75 else 0.42
				local vy = 22
				local at = spot
				for i = 1, 90 do
					if i > case.late then
						if case.kind == "leap" then
							vy -= Workspace.Gravity / 60
							at = CFrame.new(0, math.max(vy / 60, spot.Position.Y - at.Position.Y), 0) * at
							root.AssemblyLinearVelocity = Vector3.new(0, if at.Position.Y <= spot.Position.Y then 0 else vy, 0)
						end
						root.CFrame = at
					end
					local now = frame()
					t.ok((now - was).Magnitude < limit, `{case.kind} {case.side} quadro {i}: {(now - was).Magnitude}`)
					was = now
				end
				t.ok((was - spot.Position).Magnitude < 0.5, `{case.kind}: acabou no lugar`)
				t.eq(entry.exit, nil, "acabou")
				A.untrack(rig)
			end
		end)
		rig:Destroy()
		car:Destroy()
		if hadDynamic == nil then
			dynamic:Destroy()
		end
		if not ok then
			error(err, 0)
		end
	end)

	-- Server --------------------------------------------------------------------------------------------

	local function lab(body: (l: any) -> ())
		local folder = Instance.new("Folder")
		folder.Name = "DriveLab"
		folder.Parent = Workspace
		local hadState = ReplicatedStorage:FindFirstChild("CityState")
		local hadDynamic = Workspace:FindFirstChild("CityDynamic")
		local hadEffects = Workspace:FindFirstChild("CombatEffects")
		if hadState == nil then
			local f = Instance.new("Folder")
			f.Name = "CityState"
			f.Parent = ReplicatedStorage
		end
		local services = ServerScriptService.Services:Clone()
		services.Name = "ServicesDriveLab"
		services.Parent = ServerScriptService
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
		local time = function()
			return clock
		end
		local ok, err = pcall(function()
			local Combat = (require :: any)(services.CombatService)
			local Traffic = (require :: any)(services.TrafficService)
			local Drive = (require :: any)(services.DriveService)
			local swept: { any } = {}
			Combat.prepare(events, time)
			local phase = "Match"
			local own = {
				phase = function()
					return phase
				end,
				sweep = function(_, _, _, power: number)
					table.insert(swept, power)
					return 1
				end,
			}
			local quiet = function()
				return 0
			end
			Combat.setHooks({ phase = own.phase, grabCar = Traffic.grab, keepCar = Traffic.keep, impact = quiet, sweep = quiet, news = quiet, reportHit = quiet })
			Drive.prepare(events, own, time)
			local l: any
			l = {
				Combat = Combat, Traffic = Traffic, Drive = Drive, sent = sent, swept = swept,
				setPhase = function(p: string)
					phase = p
				end,
				wait = function(seconds: number)
					clock += seconds
				end,
				body = function(id: string, team: string, at: Vector3)
					local rig = CharacterBuilder.rig(id)
					local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
					root.CFrame = CFrame.new(AT + at)
					root.Anchored = true
					rig.Parent = folder
					local def = (HeroData :: any)[id]
					local c = Combat.register(rig, { team = team, kind = team, id = id, abilities = if def then def.abilities else {}, car = def and def.car })
					c.humanoid.MaxHealth, c.humanoid.Health = 500, 500
					return c
				end,
				-- a car taken out of the traffic and put here
				car = function(at: Vector3, big: string?): Model
					local model = Traffic.grab(Vector3.zero, 1e5, function(kind: string, car: Model?)
						return car == nil and (if big then kind == big else VehicleKit.voxel(kind))
					end)
					model:PivotTo(CFrame.new(AT + at))
					model:SetAttribute("DriverAt", nil) -- it has been standing there, empty
					return model
				end,
				-- the driver's machine moves the car `studs` forward over `seconds`
				go = function(c: any, studs: number, seconds: number)
					local steps = math.ceil(seconds / 0.05)
					for _ = 1, steps do
						clock += 0.05
						c.root.CFrame = c.root.CFrame + Vector3.new(0, 0, -studs / steps)
						Drive.check(0.05)
						if not c.driving then
							return
						end
					end
				end,
				got = function(kind: string): any
					for i = #sent, 1, -1 do
						if sent[i].kind == kind then
							return sent[i].p
						end
					end
					return nil
				end,
			}
			local good, problem = pcall(body, l)
			Drive.reset()
			Combat.resetAll()
			Traffic.reset()
			if not good then
				error(problem, 0)
			end
		end)
		folder:Destroy()
		services:Destroy()
		if hadState == nil then
			(ReplicatedStorage :: any).CityState:Destroy()
		end
		if hadDynamic == nil and Workspace:FindFirstChild("CityDynamic") then
			(Workspace :: any).CityDynamic:Destroy()
		end
		if hadEffects == nil and Workspace:FindFirstChild("CombatEffects") then
			(Workspace :: any).CombatEffects:Destroy()
		end
		if not ok then
			error(err, 0)
		end
	end

	t.test("Fulgor entra pela porta do lado dele, dirige e sai do lado do carro", function()
		lab(function(l)
			local me = l.body("Flare", "Hero", Vector3.new(6, 3, 0))
			local car = l.car(Vector3.new(0, 2.35, 0))
			l.Combat.act(me.character, "Grab")
			l.wait(0.1)
			l.Combat.act(me.character, "Grab")
			t.eq(me.driving, car, "um toque comprido no botão não entra e sai")
			t.eq(me.character:GetAttribute("Driving"), true, "Driving")
			t.eq(me.character:GetAttribute("DriveSide"), 1, "porta direita")
			t.ok(car:GetAttribute("Carried") and car:GetAttribute("Driven"), "o carro é dele")
			for _, p in car:GetDescendants() do
				t.ok(not p:IsA("BasePart") or not p.CanCollide, "dirigido não tem colisão física: encostar não arremessa")
			end
			local seat = (car.PrimaryPart :: BasePart).CFrame:ToObjectSpace(me.root.CFrame)
			t.ok((seat.Position - DrivePose.SEAT.Position).Magnitude < 0.05, `no banco: {seat.Position}`)
			local before = (car.PrimaryPart :: BasePart).Position
			l.wait(0.6)
			l.go(me, 40, 1)
			t.ok(((car.PrimaryPart :: BasePart).Position - before - Vector3.new(0, 0, -40)).Magnitude < 0.2, "o carro anda junto")
			t.ok(math.abs(l.Drive.of(me).speed - 40) < 4, "velocidade medida no servidor")
			l.wait(1)
			l.Combat.act(me.character, "Grab")
			t.eq(me.driving, nil, "saiu")
			t.ok(not me.character:GetAttribute("Driving") and not car:GetAttribute("Carried"), "carro livre")
			t.ok((car.PrimaryPart :: BasePart).CanCollide, "e sólido de novo")
			local gap = me.root.Position - (car.PrimaryPart :: BasePart).Position
			t.ok(Vector3.new(gap.X, 0, gap.Z).Magnitude > 5 and gap.Magnitude < 14, `ao lado: {gap}`)
			l.Combat.act(me.character, "Grab")
			t.eq(me.driving, nil, "espera um pouco para entrar de novo")
		end)
	end)

	t.test("sair pelo botão: parado pela porta, correndo salta, porta tapada sai pela outra", function()
		lab(function(l)
			local me = l.body("Flare", "Hero", Vector3.new(-6, 3, 0))
			local car = l.car(Vector3.new(0, 2.35, 0))
			local chassis = car.PrimaryPart :: BasePart
			local function getIn()
				l.wait(5)
				l.Combat.act(me.character, "Drive")
				t.eq(me.driving, car, "entrou")
				t.eq(me.character:GetAttribute("ExitAt"), nil, "limpo ao entrar")
				l.wait(1)
			end
			local function side(): number
				return chassis.CFrame:PointToObjectSpace(me.root.Position).X
			end
			getIn()
			l.Combat.act(me.character, "Drive")
			t.eq(me.character:GetAttribute("ExitKind"), "step", "com calma")
			t.eq(me.character:GetAttribute("ExitSide"), -1, "pela porta dele")
			t.eq(me.character:GetAttribute("ExitCar"), car:GetAttribute("VehicleId"), "deste carro")
			t.ok(math.abs(side() + 6.3) < 0.1 and car:GetAttribute("DoorOut") == "step", "do lado esquerdo")
			t.ok(me.root.AssemblyLinearVelocity.Magnitude < 0.1, "parado")
			l.Combat.act(me.character, "M1")
			t.ok(not l.Combat.free(me.character), "de mãos ocupadas")
			l.wait(DrivePose.FREE + 0.05)
			t.ok(l.Combat.free(me.character), "livre assim que fica de pé")

			getIn()
			l.go(me, 40, 1)
			l.Combat.act(me.character, "Drive")
			t.eq(me.character:GetAttribute("ExitKind"), "leap", "andando salta")
			t.eq(car:GetAttribute("DoorOut"), "leap", "a porta abre rápido")

			getIn()
			local wall = Instance.new("Part")
			wall.Anchored = true
			wall.Size = Vector3.new(4, 10, 16)
			wall.CFrame = chassis.CFrame * CFrame.new(-6.4, 3, 0)
			wall.Parent = car.Parent
			l.Combat.act(me.character, "Drive")
			wall:Destroy()
			t.eq(me.character:GetAttribute("ExitSide"), 1, "a esquerda está tapada")
			t.ok(math.abs(side() - 6.3) < 0.1 and car:GetAttribute("DoorSide") == 1, "sai pela direita")

			getIn()
			l.Combat.act(me.character, "Ability", "R", Vector3.new(0, 0, -1))
			t.eq(me.driving, nil, "pelo teto")
			t.eq(me.character:GetAttribute("ExitAt"), nil, "sem animação de porta")
		end)
	end)

	t.test("carro do trânsito tem motorista, carro parado está vazio", function()
		lab(function(l)
			local rules = (require :: any)(ReplicatedStorage.Shared.City.TrafficRules)
			local moving, still = nil :: string?, nil :: string?
			for _, v in l.Traffic.vehicles() do
				if v.spot then
					still = still or v.id
				elseif rules.driven(v) then
					moving = moving or v.id
				end
			end
			t.ok(moving and still, "os dois existem")
			local car = l.Traffic.take(moving)
			t.eq(typeof(car:GetAttribute("DriverAt")), "CFrame", "alguém desce dele")
			t.eq(type(car:GetAttribute("TakenAt")), "number", "quando")
			local empty = l.Traffic.take(still)
			t.eq(empty:GetAttribute("DriverAt"), nil, "vazio")
			t.ok(empty.PrimaryPart.AssemblyLinearVelocity.Magnitude < 0.1, "e parado")
			local pos = l.Traffic.positionOf(still)
			l.Traffic.reset()
			local me = l.body("Flare", "Hero", Vector3.new(-6, 3, 0))
			me.root.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
			l.Combat.act(me.character, "Drive")
			t.ok(me.driving and me.driving:GetAttribute("VehicleId") == still, "entra no que está estacionado")
		end)
	end)

	t.test("roubar: pela porta do motorista ele é puxado, pela outra é empurrado, carro vazio só abre", function()
		lab(function(l)
			local rules = (require :: any)(ReplicatedStorage.Shared.City.TrafficRules)
			local function try(side: number, spot: boolean): (any, any)
				l.Traffic.reset()
				for _, v in l.Traffic.vehicles() do
					if (v.spot ~= nil) == spot and (spot or rules.driven(v)) then
						local pos, dir = l.Traffic.positionOf(v.id)
						local cf = if dir then CFrame.lookAt(pos, pos + dir) else CFrame.new(pos)
						local me = l.body("Flare", "Hero", Vector3.new(-6, 3, 0))
						me.root.CFrame = CFrame.new((cf * CFrame.new(side * 5, 0, 0)).Position + Vector3.new(0, 2, 0))
						l.Combat.act(me.character, "Drive")
						if me.driving and me.driving:GetAttribute("VehicleId") == v.id then
							local x = me.driving.PrimaryPart.CFrame:PointToObjectSpace(cf * Vector3.new(side * 5, 0, 0)).X
							return me, if x > 0 then 1 else -1
						end
						if me.driving then
							l.Combat.act(me.character, "Drive")
						end
					end
				end
				return nil, nil
			end
			local seen = {}
			for _, side in { -1, 1 } do
				local me, at = try(side, false)
				t.ok(me, `lado {side}: entrou`)
				if me then
					seen[at] = true
					t.eq(me.character:GetAttribute("DriveSide"), at, "pela porta mais perto")
					t.eq(me.character:GetAttribute("DriveSteal"), if at == -1 then true else nil, `lado {at}: cena do roubo`)
					t.eq(me.driving:GetAttribute("DoorOut"), if at == -1 then "steal" else nil, `lado {at}: porta`)
				end
			end
			t.ok(seen[-1] and seen[1], "os dois lados")
			local me = try(-1, true)
			t.ok(me and me.character:GetAttribute("DriveSteal") == nil and me.driving:GetAttribute("DoorOut") == nil, "vazio: entra normal")
		end)
	end)

	-- Vans, trucks and buses --------------------------------------------------------------------------

	local BIG = { "van", "truck", "bus" }

	t.test("van, caminhão e ônibus: cada um mais lento, mais pesado e com curva mais aberta que o carro", function()
		local last, turn, hit, life = FEEL.maxSpeed, math.huge, DriveRules.runOver(50), CAR.health
		for _, kind in { "car", "van", "truck", "bus" } do
			local K = DriveConfig.of(kind)
			local s, c = DriveRules.new(), DriveRules.new(30)
			for _ = 1, 60 * 14 do
				DriveRules.step(s, { throttle = 1, steer = 0, handbrake = false }, ROAD, 1 / 60, K.Feel)
			end
			for _ = 1, 60 do
				DriveRules.step(c, { throttle = 0.4, steer = 1, handbrake = false }, ROAD, 1 / 60, K.Feel)
				t.ok(math.abs(c.roll) <= K.Feel.rollMax + 1e-6, `{kind}: inclina no limite`)
			end
			t.ok(s.forward > K.Feel.maxSpeed * 0.93 and s.forward <= K.Feel.maxSpeed + 0.01, `{kind}: máxima {s.forward}`)
			t.ok(K.Feel.maxSpeed <= last and c.yaw < turn and c.yaw > 0.3, `{kind}: vira {c.yaw}`)
			t.ok(DriveRules.runOver(50, K.Hit) >= hit and K.Car.health >= life, `{kind}: bate e aguenta`)
			last, turn, hit, life = K.Feel.maxSpeed, c.yaw, DriveRules.runOver(50, K.Hit), K.Car.health
		end
		t.eq(DriveConfig.of("nada").Feel.maxSpeed, FEEL.maxSpeed, "tipo desconhecido vale carro")
		local push, keep = DriveRules.meet(4, 1)
		local weak, stopped = DriveRules.meet(1, 4)
		t.ok(push > 1 and keep > 0.9 and weak < 0.6 and stopped < 0.4, "o ônibus empurra o carro, o carro mal move o ônibus")
		for state, text in { enter = "Entrar no caminhão", steal = "Roubar o caminhão", exit = "Sair do caminhão" } do
			t.eq(DriveConfig.say(state, "truck"), text, state)
		end
		t.eq(DriveConfig.say("enter", nil), "Entrar no carro", "carro")
	end)

	t.test("van, caminhão e ônibus: entrar, roubar e sair sem salto, portas abrem e fecham", function()
		for _, kind in BIG do
			local P, K = DrivePose.of(kind), DriveConfig.of(kind)
			local function smoothly(name: string, seconds: number, at: (number) -> any): any
				local before = at(0)
				for i = 1, math.ceil(seconds * 60) do
					local pose = at(i / 60)
					for part, cf in pose do
						local was = before[part] :: CFrame
						local _, angle = (was:Inverse() * cf):ToAxisAngle()
						t.ok((was.Position - cf.Position).Magnitude < 0.62 and angle < math.rad(30), `{kind} {name} quadro {i} {part}: {(was.Position - cf.Position).Magnitude} {math.deg(angle)}`)
					end
					before = pose
				end
				return before
			end
			local function door(name: string, seconds: number, at: (number) -> number)
				local widest = 0
				for i = 0, math.ceil(seconds * 60) do
					widest = math.max(widest, math.abs(at(i / 60)))
				end
				t.ok(widest > 0.8 and math.abs(at(0)) < 0.03 and math.abs(at(seconds)) < 0.03, `{kind} porta {name}: {widest}, {at(0)}, {at(seconds)}`)
			end
			local seated = P.seated(STILL)
			for _, side in if K.Doors == 1 then { P.SIDE } else { -1, 1 } do
				for part, cf in smoothly("entrar", P.ENTER, function(x) return P.enter(x, side, STILL) end) do
					t.ok((cf.Position - (seated[part] :: CFrame).Position).Magnitude < 0.03, `{kind}: {part} acaba no volante`)
				end
				local out = smoothly("sair", P.EXIT, function(x) return P.exit(x, side) end)
				t.ok(out.T.Position.Magnitude < 0.06 and out.T.UpVector.Y > 0.998, `{kind}: sai em pé`)
				local start = P.spot(side) * P.exit(0, side).T
				t.ok((start.Position - (P.SEAT * seated.T).Position).Magnitude < 0.4, `{kind}: sai do banco`)
				local exit = K.Exits[if K.Doors == 1 then 1 elseif side == -1 then 1 else 2]
				t.ok((exit - P.spot(side).Position).Magnitude < 0.02, `{kind}: o servidor põe a raiz onde a animação acaba {exit} {P.spot(side).Position}`)
			end
			for part, cf in smoothly("roubar", P.STEAL, function(x) return P.steal(x, STILL) end) do
				t.ok((cf.Position - (seated[part] :: CFrame).Position).Magnitude < 0.03, `{kind}: {part} no volante depois do roubo`)
			end
			smoothly("puxado", P.PULLED, P.pulled)
			door("entrar", P.ENTER, P.doorIn)
			door("sair", P.EXIT, P.doorOut)
			door("roubar", P.STEAL, P.doorSteal)
			t.ok(K.Enter.control <= P.ENTER and K.Enter.stealControl <= P.STEAL and K.Enter.stealSettle >= K.Enter.stealControl, `{kind}: o volante responde no fim da cena`)
			t.ok(P.STEAL > DrivePose.STEAL and P.ENTER > DrivePose.ENTER, `{kind}: não é a cena do carro`)
			local v = VehicleKit.Specs[kind].size
			t.ok(math.abs(P.SEAT.X) < v.X / 2 - 0.5 and math.abs(P.SEAT.Z) < v.Z / 2, `{kind}: banco dentro da cabine`)
		end
	end)

	t.test("van, caminhão e ônibus: entra pela porta, dirige, sai do lado certo", function()
		for _, kind in BIG do
			lab(function(l)
				local P, K = DrivePose.of(kind), DriveConfig.of(kind)
				local model = l.car(Vector3.new(0, VehicleKit.Specs[kind].pivotY, 0), kind)
				local chassis = model.PrimaryPart :: BasePart
				local back = l.body("Flare", "Hero", Vector3.new(0, 3, VehicleKit.Specs[kind].size.Z / 2 + 9))
				l.Combat.act(back.character, "Drive")
				t.eq(back.driving, nil, `{kind}: pela traseira não entra`)
				local door = K.board[1]
				local me = l.body("Flare", "Hero", Vector3.new(door.X * 1.25, 3, door.Z))
				l.Combat.act(me.character, "Drive")
				t.eq(me.driving, model, `{kind}: entrou`)
				t.eq(me.character:GetAttribute("CarKind"), kind, "CarKind")
				t.eq(me.character:GetAttribute("DriveSide"), P.SIDE, `{kind}: porta`)
				t.ok((chassis.CFrame:ToObjectSpace(me.root.CFrame).Position - P.SEAT.Position).Magnitude < 0.05, `{kind}: no banco`)
				l.wait(P.ENTER)
				l.go(me, 40, 1)
				t.eq(me.driving, model, `{kind}: continua dirigindo`)
				t.ok(math.abs(l.Drive.of(me).speed - 40) < 4, `{kind}: velocidade {l.Drive.of(me).speed}`)
				l.wait(2)
				l.go(me, 0.01, 0.5)
				l.Combat.act(me.character, "Drive")
				t.eq(me.driving, nil, `{kind}: saiu`)
				t.eq(me.character:GetAttribute("ExitKind"), "step", "com calma")
				t.eq(me.character:GetAttribute("ExitSide"), P.SIDE, `{kind}: lado`)
				t.ok((chassis.CFrame:PointToObjectSpace(me.root.Position) - P.spot(P.SIDE).Position).Magnitude < 0.2, `{kind}: ao lado da porta`)
				t.eq(me.character:GetAttribute("CarKind"), kind, "a animação de sair sabe de onde ele saiu")
				l.Combat.act(me.character, "M1")
				t.ok(not l.Combat.free(me.character), "de mãos ocupadas")
				l.wait(P.FREE + 0.05)
				t.ok(l.Combat.free(me.character), "livre de pé")
			end)
		end
	end)

	t.test("van, caminhão e ônibus: no trânsito dá para roubar pela porta do motorista", function()
		lab(function(l)
			local rules = (require :: any)(ReplicatedStorage.Shared.City.TrafficRules)
			for _, kind in BIG do
				l.Traffic.reset()
				local P, K = DrivePose.of(kind), DriveConfig.of(kind)
				local done, tried = false, 0
				for _, v in l.Traffic.vehicles() do
					if v.kind == kind and rules.driven(v) and not done then
						tried += 1
						local pos, dir = l.Traffic.positionOf(v.id)
						local cf = CFrame.lookAt(pos, pos + dir)
						local me = l.body("Flare", "Hero", Vector3.new(0, 3, 0))
						me.root.CFrame = CFrame.new((cf * CFrame.new(K.board[1])).Position + Vector3.new(0, 1, 0))
						l.Combat.act(me.character, "Drive")
						if me.driving and me.driving:GetAttribute("VehicleId") == v.id then
							done = true
							t.eq(me.character:GetAttribute("DriveSteal"), true, `{kind}: cena do roubo`)
							t.eq(me.driving:GetAttribute("DoorOut"), "steal", `{kind}: porta`)
							t.eq(me.character:GetAttribute("DriveSide"), P.SIDE, `{kind}: lado`)
							l.wait(0.5)
							l.Combat.act(me.character, "Drive")
							t.ok(me.driving, `{kind}: no meio da cena o botão não faz sair`)
						end
						me.root.CFrame = CFrame.new(AT) -- out of the way of the next try
					end
				end
				t.ok(done, `{kind}: roubado ({tried} tentativas)`)
			end
		end)
	end)

	t.test("van, caminhão e ônibus: o golpe na traseira acerta o motorista, e o carro voa quando batem nele", function()
		lab(function(l)
			local model = l.car(Vector3.new(0, VehicleKit.Specs.bus.pivotY, 0), "bus")
			local door = DriveConfig.of("bus").board[1]
			local me = l.body("Flare", "Hero", Vector3.new(door.X, 3, door.Z))
			l.Combat.act(me.character, "Drive")
			t.eq(me.driving, model, "no ônibus")
			local function hits(z: number): boolean
				for _, x in l.Combat.inBox(CFrame.new(AT + Vector3.new(6.5, 3, z)), Vector3.new(5, 5, 5)) do
					if x == me then
						return true
					end
				end
				return false
			end
			t.ok(hits(14), "golpe na traseira do ônibus")
			t.ok(not hits(30), "longe dele não")
			local other = l.car(Vector3.new(0, 2.35, -48))
			l.wait(2)
			l.go(me, 40, 1)
			t.ok((other.PrimaryPart :: BasePart).AssemblyLinearVelocity.Magnitude > 30, "o carro da frente voa")
			t.eq(me.driving, model, "e o ônibus segue")
		end)
	end)

	t.test("na tela a van abre a porta, gira o volante e as rodas; tudo finito", function()
		local Block = t.fresh(Shared.City.BlockVisual)
		local Visual = t.fresh(Shared.City.HeavyVisual)
		local Models = require(Shared.City.HeavyModel) :: any
		for _, kind in BIG do
			local v = Block.new(kind, Models[kind].near, true)
			local function at(pose: any): { [string]: CFrame }
				local parts, places, out = {}, {}, {}
				Visual.frames(v, kind, CFrame.new(AT), pose, parts, places)
				t.eq(#parts, #v.groups, "um lugar para cada peça")
				for i, g in v.groups do
					local cf = places[i]
					t.ok(cf.Position == cf.Position and (cf.Position - AT).Magnitude < 22, `{kind} {g.name}`)
					out[g.name] = cf
				end
				return out
			end
			local shut = at({})
			local P = DrivePose.of(kind)
			local open = at({ hand = 1, steer = 0.4, spin = 1, tilt = P.TILT, doors = { frontLeft = 1, frontRight = 1 } })
			for name, cf in open do
				local _, angle = (shut[name]:Inverse() * cf):ToAxisAngle()
				t.ok(name == "body" or angle > 0.3 or not (name:find("wheel") or name:find("door") or name:find("leafA") or name == "steer"), `{kind}: {name} se mexe ({angle})`)
			end
			-- a door that opens goes away from the vehicle, not into it
			local swung = if kind == "bus" then "leafA0" else "door"
			local moved = (AT - open[swung].Position):Dot(Vector3.xAxis) - (AT - shut[swung].Position):Dot(Vector3.xAxis)
			t.ok(kind == "bus" or moved > 0.2, `{kind}: a porta abre para fora ({moved})`)
			v.model:Destroy()
		end
	end)

	t.test("quem levanta carro arranca o inimigo do volante", function()
		lab(function(l)
			local me = l.body("Flare", "Hero", Vector3.new(6, 3, 0))
			l.car(Vector3.new(0, 2.35, 0))
			l.Combat.act(me.character, "Grab")
			local foe = l.body("Magnet", "Variant", Vector3.new(-8, 3, 0))
			t.eq(foe.car, "lift", "o Ímã levanta")
			l.wait(1)
			l.Combat.act(foe.character, "Grab")
			t.eq(me.driving, nil, "caiu do carro")
			t.ok(foe.carrying ~= nil, "e o carro está nas mãos dele")
			t.ok(me.humanoid.Health < 500, "a queda dói")
		end)
	end)

	t.test("quem levanta carro também dirige: um botão para erguer, outro para entrar e sair", function()
		lab(function(l)
			local me = l.body("Magnet", "Hero", Vector3.new(6, 3, 0))
			local car = l.car(Vector3.new(0, 2.35, 0))
			l.Combat.act(me.character, "Drive")
			t.eq(me.driving, car, "entrou")
			t.eq(me.carrying, nil, "sem erguer")
			l.Combat.act(me.character, "Drive")
			t.eq(me.driving, car, "um toque comprido não entra e sai")
			l.wait(1)
			for _, slot in { "Q", "E", "R" } do
				l.Combat.act(me.character, "Ability", slot, Vector3.new(0, 0, -1))
				t.eq(me.channel, nil, `{slot} do Ímã não funciona ao volante`)
			end
			t.eq(me.driving, car, "e não tira do carro")
			l.Combat.act(me.character, "Drive")
			t.eq(me.driving, nil, "saiu")
			l.wait(3)
			l.Combat.act(me.character, "Grab")
			t.eq(me.carrying and me.carrying.model, car, "e ainda ergue")
			l.Combat.act(me.character, "Drive")
			t.eq(me.driving, nil, "com um carro nas mãos não entra em outro")
		end)
	end)

	t.test("voando ou atordoado ninguém entra no carro", function()
		lab(function(l)
			local me = l.body("Magnet", "Variant", Vector3.new(6, 3, 0))
			l.car(Vector3.new(0, 2.35, 0))
			me.character:SetAttribute("Flying", true)
			l.Combat.act(me.character, "Drive")
			t.eq(me.driving, nil, "voando")
			me.character:SetAttribute("Flying", nil)
			me.state.stunUntil = 1e9
			l.Combat.act(me.character, "Drive")
			t.eq(me.driving, nil, "atordoado")
			me.state.stunUntil = 0
			l.Combat.act(me.character, "Drive")
			t.ok(me.driving ~= nil, "no chão e livre, entra")
		end)
	end)

	t.test("celular: os botões do carro ficam no topo, fora dos polegares e da câmera", function()
		local Touch = t.fresh(StarterPlayer.StarterPlayerScripts.Controllers.TouchController)
		local gui = game:GetService("StarterGui") :: any
		local touch, bar = gui.TouchControls, gui.HUD:FindFirstChild("MatchTop", true)
		for _, size in { Vector2.new(432, 283), Vector2.new(568, 320), Vector2.new(667, 375), Vector2.new(844, 390), Vector2.new(1024, 768) } do
			local s = Touch.scaleFor(size)
			local at = Touch.carSpots(size)
			local w, h = touch.DriveGroup.Size.X.Offset * s, touch.DriveGroup.Size.Y.Offset * s
			local name = `{size.X}x{size.Y}`
			local bottom = at.top + h
			t.ok(bottom < size.Y * 0.18, `{name}: só na beira de cima ({math.floor(bottom)})`)
			t.ok(at.seat >= 8 + bar.Size.X.Offset * math.max(math.min(size.X / 1280, size.Y / 720), 0.46), `{name}: ao lado do placar`)
			t.ok(at.lift >= at.seat + w + 4 and at.lift + w <= size.X - 8, `{name}: um ao lado do outro, dentro da tela`)
			t.ok(size.Y - 200 * s - bottom > 60, `{name}: longe do direcional`)
			t.ok(Touch.underCarRow(size) >= bottom + 4, `{name}: a notícia fica embaixo`)
			for _, b in touch.Pad:GetChildren() do
				if b:IsA("TextButton") then
					t.ok(size.Y + b.Position.Y.Offset * s - bottom > 60, `{name}: longe de {b.Name}`)
				end
			end
		end
		t.ok(Touch.isTap(3, 0.1), "toque")
		t.ok(not Touch.isTap(30, 0.1), "arrastar é virar a câmera, não apertar")
		t.ok(not Touch.isTap(2, 1.5), "dedo descansando também não")
	end)

	t.test("dirigindo: soco, bloqueio e raio contínuo não; tiros sim; R salta pelo teto", function()
		lab(function(l)
			local me = l.body("Flare", "Hero", Vector3.new(6, 3, 0))
			l.car(Vector3.new(0, 2.35, 0))
			l.Combat.act(me.character, "Grab")
			l.wait(1)
			local look = Vector3.new(0, 0, -1)
			l.Combat.act(me.character, "Block", true)
			t.ok(not me.state.blocking, "sem bloqueio")
			l.Combat.act(me.character, "Ability", "E", look)
			t.eq(me.channel, nil, "sem raio")
			l.Combat.act(me.character, "Ability", "Q", look)
			for _ = 1, 90 do
				l.wait(1 / 30)
				l.Combat.stepAbilities(1 / 30)
			end
			t.ok(l.got("Shot") ~= nil, "atira")
			t.ok(me.driving, "continua no volante")
			t.eq(me.channel, nil, "terminou os tiros")
			l.Combat.act(me.character, "Ability", "R", look)
			t.eq(me.driving, nil, "saiu")
			t.ok(me.root.Position.Y > AT.Y + 7, `por cima: {me.root.Position.Y - AT.Y}`)
			t.ok(me.channel ~= nil, "e já propulsiona")
		end)
	end)

	t.test("a lataria aguenta parte do golpe, sem empurrão, e no fim o carro acaba", function()
		lab(function(l)
			local me = l.body("Flare", "Hero", Vector3.new(6, 3, 0))
			local foe = l.body("Magnet", "Variant", Vector3.new(0, 3, 30))
			local car = l.car(Vector3.new(0, 2.35, 0))
			l.Combat.act(me.character, "Grab")
			l.wait(1)
			l.Combat.hit(foe, me, { amount = 100, stun = 1, knock = Vector3.new(0, 20, 60), guardCost = 0, heavy = true })
			local his, its = 500 - me.humanoid.Health, (1 - car:GetAttribute("Life")) * CAR.health
			t.ok(his > 20 and math.abs(its / (his + its) - CAR.absorb) < 0.02, `lataria {its}, ele {his}`)
			t.ok(me.driving and (me.state.stunUntil or 0) <= 1001, "continua dirigindo")
			for _ = 1, 4 do
				l.Combat.hit(foe, me, { amount = 100, stun = 0, guardCost = 0, heavy = true })
				task.wait()
			end
			t.eq(me.driving, nil, "jogado para fora")
			t.eq(car:GetAttribute("Broken"), true, "carro destruído")
			t.ok(l.got("CarBroken") ~= nil, "avisou")
			me.root.CFrame = CFrame.new(AT + Vector3.new(6, 3, 0))
			l.wait(10)
			l.Combat.act(me.character, "Grab")
			t.eq(me.driving, nil, "não dá para dirigir um carro destruído")
		end)
	end)

	t.test("atropela inimigo uma vez, bate em outro carro e quebra parede correndo", function()
		lab(function(l)
			local me = l.body("Flare", "Hero", Vector3.new(6, 3, 0))
			l.car(Vector3.new(0, 2.35, 0))
			l.Combat.act(me.character, "Grab")
			local foe = l.body("Magnet", "Variant", Vector3.new(0, 3, -40))
			local friend = l.body("Flare", "Hero", Vector3.new(2, 3, -48))
			local other = l.car(Vector3.new(0, 2.35, -90))
			l.wait(0.6)
			l.go(me, 60, 1)
			local lost = 500 - foe.humanoid.Health
			t.ok(lost > 10 and lost <= HIT.maxDamage + 0.5, `dano: {lost}`)
			t.eq(friend.humanoid.Health, 500, "aliado não apanha")
			t.ok(#l.swept > 0 and l.swept[#l.swept] >= HIT.minPower, "abre caminho")
			l.go(me, 24, 0.4)
			t.ok((other.PrimaryPart :: BasePart).AssemblyLinearVelocity.Magnitude > 20, "o outro carro voa")
		end)
	end)

	t.test("ninguém cai do carro sozinho: engasgo, solda perdida, um minuto batendo", function()
		lab(function(l)
			local me = l.body("Flare", "Hero", Vector3.new(6, 3, 0))
			local car = l.car(Vector3.new(0, 2.35, 0))
			l.Combat.act(me.character, "Grab")
			l.wait(1)
			local random = Random.new(7)
			local owed = 0
			for i = 1, 600 do -- top speed for a minute, positions arriving in bursts of up to 1.5 s
				l.wait(0.1)
				owed += FEEL.maxSpeed * 0.1
				if random:NextNumber() < 0.35 or owed > FEEL.maxSpeed * 1.5 then
					-- there and back, so it stays by the lab
					me.root.CFrame += Vector3.new(0, 0, if math.floor(i / 100) % 2 == 0 then -owed else owed)
					owed = 0
				end
				if i == 200 then
					l.Drive.of(me).weld:Destroy()
				end
				l.Drive.check(0.1)
				if not me.driving then
					break
				end
			end
			t.eq(me.driving, car, "continua no volante")
			t.eq(l.got("CarBack"), nil, "e o servidor não mexeu nele")
			t.ok(#l.swept > 50, "bateu bastante")
			local life = car:GetAttribute("Life")
			t.ok(math.abs(life - CAR.wornTo) < 0.01, `lataria gasta, mas inteira: {life}`)
			t.ok((car.PrimaryPart :: BasePart).Position.Y > AT.Y - 5 and l.Drive.of(me).weld.Parent ~= nil, "preso ao carro de novo")
		end)
	end)

	t.test("salto impossível: o carro volta, e só quem insiste sai; fim da partida também", function()
		lab(function(l)
			local me = l.body("Flare", "Hero", Vector3.new(6, 3, 0))
			local first = l.car(Vector3.new(0, 2.35, 0))
			l.Combat.act(me.character, "Grab")
			l.wait(1)
			local before = (first.PrimaryPart :: BasePart).Position
			l.go(me, 600, 0.05)
			t.ok(me.driving, "não cai na primeira")
			t.ok(((first.PrimaryPart :: BasePart).Position - before).Magnitude < 1, "voltou para onde estava")
			for _ = 1, 6 do
				l.wait(2)
				l.go(me, 600, 0.05)
			end
			t.eq(me.driving, nil, "insistiu")
			me.root.CFrame = CFrame.new(AT + Vector3.new(6, 3, 200))
			l.car(Vector3.new(0, 2.35, 200))
			l.wait(5)
			l.Combat.act(me.character, "Grab")
			t.ok(me.driving, "entrou no outro")
			l.setPhase("Result")
			l.wait(0.1)
			l.Drive.check(0.1)
			t.eq(me.driving, nil, "acabou a partida")
		end)
	end)

	-- The driver's own machine: the body on screen takes 0.6 s to come out of the car. Solid or heavy in the
	-- meantime, the engine kicks it out and it falls over (it happened to the owner on every exit).
	t.test("ao sair o jogador fica de pé: sem bater no próprio carro, sem peso torto e sem tombar", function()
		local rig = CharacterBuilder.rig("Flare")
		local car = VehicleKit.build("car", 5)
		local bus = VehicleKit.build("bus", 5)
		local root = (rig :: any).HumanoidRootPart :: BasePart
		local humanoid = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
		local attrs: { [string]: any } = { InMatch = true, Team = "Hero", CharacterId = "Flare" }
		local fake: any = { Character = rig, Name = "lab" }
		function fake:GetAttribute(k: string)
			return attrs[k]
		end
		function fake:SetAttribute(k: string, v: any)
			attrs[k] = v
		end
		function fake:FindFirstChild()
			return nil
		end
		fake.FindFirstChildOfClass = fake.FindFirstChild
		local controllers = (StarterPlayer.StarterPlayerScripts :: any).Controllers:Clone()
		controllers.Name = "Controllers_TestClone"
		for _, m in controllers:GetChildren() do
			if m:IsA("ModuleScript") then
				m.Source = m.Source:gsub("Players%.LocalPlayer", "(shared :: any).DriveSpecPlayer")
			end
		end
		local folder = Instance.new("Folder")
		folder.Name = "DriveSpecLab"
		folder.Parent = Workspace
		local camera = Workspace.CurrentCamera :: Camera
		local cameraWas = { camera.CameraType, camera.CameraSubject, camera.FieldOfView, camera.CFrame } :: { any }
		local hadDynamic, hadFx = Workspace:FindFirstChild("CityDynamic"), Workspace:FindFirstChild("HeroFx")
		local dynamic: Instance = hadDynamic or Instance.new("Folder")
		dynamic.Name = "CityDynamic"
		dynamic.Parent = Workspace;
		(shared :: any).DriveSpecPlayer = fake
		local control: any = nil
		local ok, err = pcall(function()
			controllers.Parent = game:GetService("ServerStorage")
			control = (require(controllers.DriveController) :: any).test
			local heavy = 0
			for _, p in rig:GetDescendants() do
				heavy += if p:IsA("BasePart") and not p.Massless then 1 else 0
			end
			rig.Parent = folder
			root.Anchored = true
			for id, m in { spec = car, specBus = bus } do
				for _, p in m:GetDescendants() do
					if p:IsA("BasePart") then
						p.Anchored = true
					end
				end
				m:SetAttribute("VehicleId", id)
				m:SetAttribute("Driven", true)
				m:PivotTo(CFrame.new(AT + Vector3.new(if m == bus then 60 else 0, VehicleKit.Specs[if m == bus then "bus" else "car"].pivotY, 900)))
				m.Parent = dynamic
			end
			for _, case in { "step", "leap", "hit", "ônibus" } do
				local big = case == "ônibus"
				local vehicle = if big then bus else car
				local chassis = vehicle.PrimaryPart :: BasePart
				local pose = DrivePose.of(if big then "bus" else "car")
				root.CFrame = chassis.CFrame * pose.SEAT
				local weld = Instance.new("Weld")
				weld.Name = "DriveWeld"
				weld.Parent = chassis
				rig:SetAttribute("DriveCar", vehicle:GetAttribute("VehicleId"))
				rig:SetAttribute("CarKind", if big then "bus" else "car")
				rig:SetAttribute("DriveAt", Workspace:GetServerTimeNow() - 5)
				rig:SetAttribute("Driving", true)
				local t0 = os.clock()
				repeat
					task.wait()
					control.step(1 / 60)
				until control.current() or os.clock() - t0 > 2
				t.ok(control.current(), `{case}: no volante`)
				weld:Destroy()
				local spot = chassis.CFrame * pose.spot(pose.SIDE)
				local kind = if case == "leap" then "leap" else "step"
				rig:SetAttribute("Driving", nil)
				control.step(1 / 60)
				control.fx("CarExit", { at = spot, vel = if kind == "leap" then Vector3.new(-12, 22, 0) else Vector3.zero, kind = kind })
				t.ok(humanoid.PlatformStand and attrs.GettingOut, `{case}: seguro enquanto sai`)
				t0 = os.clock()
				local hit, tilt, clash = false, 0, 0
				while os.clock() - t0 < (if case == "step" or big then pose.EXIT + 0.5 else 0.8) do
					task.wait()
					control.step(1 / 60)
					local e = os.clock() - t0
					tilt = math.max(tilt, 1 - root.CFrame.UpVector.Y)
					if kind == "step" and e < pose.FREE and not hit then
						clash += if (rig :: any).Torso.CanCollide or (rig :: any).Head.CanCollide then 1 else 0
						t.ok((rig :: any).Torso.Massless, `{case}: sem peso fora do lugar`)
					end
					if case == "hit" and not hit and e > 0.25 then
						hit = true
						humanoid.PlatformStand = true -- what CombatController does for a knockout
						control.fx("Knock", { vel = Vector3.new(0, 20, 0), ragdoll = true })
						t.ok(humanoid.PlatformStand and not attrs.GettingOut, "derrubado de verdade: o golpe manda")
						t.ok(not (rig :: any).Torso.CanCollide, "e o corpo ainda sai do carro sem bater nele")
						humanoid.PlatformStand = false
					end
				end
				t.eq(clash, 0, `{case}: não bate no próprio carro`)
				t.ok(tilt < 1e-3, `{case}: não tomba ({tilt})`)
				t.ok(not humanoid.PlatformStand and not attrs.GettingOut and control.leaving() == nil, `{case}: solto no fim`)
				t.ok(humanoid:GetStateEnabled(Enum.HumanoidStateType.Jumping) and humanoid:GetStateEnabled(Enum.HumanoidStateType.FallingDown), `{case}: estados devolvidos`)
				t.ok((rig :: any).Torso.CanCollide and (rig :: any).Head.CanCollide and root.CanCollide, `{case}: sólido de novo`)
				local now = 0
				for _, p in rig:GetDescendants() do
					now += if p:IsA("BasePart") and not p.Massless then 1 else 0
				end
				t.eq(now, heavy, `{case}: peso devolvido`)
			end
		end)
		if control then
			control.stop()
		end
		camera.CameraType, camera.CameraSubject, camera.FieldOfView, camera.CFrame = cameraWas[1], cameraWas[2], cameraWas[3], cameraWas[4]
		controllers:Destroy()
		folder:Destroy()
		car:Destroy()
		bus:Destroy()
		if not hadDynamic then
			dynamic:Destroy()
		end
		local madeFx = Workspace:FindFirstChild("HeroFx")
		if madeFx and not hadFx then
			madeFx:Destroy()
		end;
		(shared :: any).DriveSpecPlayer = nil
		if not ok then
			error(err, 0)
		end
	end)

	-- Wiring -------------------------------------------------------------------------------------------

	t.test("tudo ligado: serviço, controladores, botão do celular e painel", function()
		local main = (ServerScriptService :: any).Main.Source :: string
		t.ok(string.find(main, '"DriveService"', 1, true), "Main inicia o DriveService")
		local client = (StarterPlayer.StarterPlayerScripts :: any).ClientMain.Source :: string
		t.ok(string.find(client, '"CarController"', 1, true) and string.find(client, '"DriveController"', 1, true), "ClientMain")
		t.eq(HeroData.Flare.car, "drive", "Fulgor dirige")
		local hud = (game:GetService("StarterGui") :: any).HUD
		for _, name in { "DrivePlate", "DriveSpeed", "DriveLifeFill", "DriveHints", "WalkHints", "CarHint", "ShootHint", "RoofHint" } do
			t.ok(hud:FindFirstChild(name, true), name)
		end
	end)
end

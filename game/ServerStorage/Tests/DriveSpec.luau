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
		local shell = VehicleKit.build("car", 3, true)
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
				car = function(at: Vector3): Model
					local model = Traffic.grab(Vector3.zero, 1e5, function(kind: string, car: Model?)
						return VehicleKit.voxel(kind) and car == nil
					end)
					model:PivotTo(CFrame.new(AT + at))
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

	t.test("celular: entrar longe do direcional, sair longe dos ataques", function()
		local spots = t.fresh(StarterPlayer.StarterPlayerScripts.Controllers.TouchController).CAR_SPOTS
		local touch = (game:GetService("StarterGui") :: any).TouchControls
		local W, H = 600, 390 -- the narrowest phone, design px
		local function rect(g: GuiObject, ax: number, ay: number): { number }
			return { ax, ay, ax + g.Size.X.Offset, ay + g.Size.Y.Offset }
		end
		local function gap(a: { number }, b: { number }): number
			local dx = math.max(a[1] - b[3], b[1] - a[3], 0)
			local dy = math.max(a[2] - b[4], b[2] - a[4], 0)
			return math.sqrt(dx * dx + dy * dy)
		end
		local function spot(name: string, group: GuiObject): { number }
			local s = spots[name]
			local w, h = group.Size.X.Offset, group.Size.Y.Offset
			return rect(group, if s.side == 1 then W - s.x - w else s.x, H - s.y - h)
		end
		local enter, exit, lift = spot("enter", touch.DriveGroup), spot("exit", touch.DriveGroup), spot("lift", touch.GrabGroup)
		local zone = { 0, H - 200, 200, H }
		t.ok(gap(enter, zone) > 100, `entrar a {math.floor(gap(enter, zone))} do direcional`)
		t.ok(gap(exit, zone) > 10, "sair fora da área do direcional")
		t.ok(gap(enter, lift) >= 6, "entrar e erguer separados")
		local pad = touch.Pad
		for _, b in pad:GetChildren() do
			if b:IsA("TextButton") then
				local r = rect(b, W + b.Position.X.Offset, H + b.Position.Y.Offset)
				t.ok(gap(exit, r) > 180, `sair a {math.floor(gap(exit, r))} de {b.Name}`)
				t.ok(gap(enter, r) >= 6 and gap(lift, r) >= 6, `{b.Name} não encosta nos botões do carro`)
			end
		end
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

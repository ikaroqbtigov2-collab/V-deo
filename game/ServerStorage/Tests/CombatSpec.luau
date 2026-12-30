--!strict
-- Combat, R6 and phone controls: the pure rules, every ability's numbers, the R6 rig and the
-- pieces the client needs. Edit mode only (nothing here presses Play).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local CombatConfig = t.fresh(Shared.Combat.CombatConfig)
	local CombatRules = t.fresh(Shared.Combat.CombatRules)
	local AbilityKit = t.fresh(Shared.Combat.AbilityKit)
	local Poses = t.fresh(Shared.Combat.Poses)
	local ClipPlayer = t.fresh(Shared.Combat.ClipPlayer)
	local RigAnimator = t.fresh(Shared.Combat.RigAnimator)
	local CharacterBuilder = t.fresh(Shared.Character.CharacterBuilder)
	local HeroData = t.fresh(Shared.Config.HeroData)
	local VariantData = t.fresh(Shared.Config.VariantData)
	local VariantReserve = t.fresh(Shared.Config.VariantReserve)
	local Net = t.fresh(Shared.Util.Net)
	local M1 = CombatConfig.M1
	local function near(a: number, b: number, eps: number, message: string)
		t.ok(math.abs(a - b) <= eps, `{message}: {a} em vez de {b}`)
	end

	t.test("M1: quatro golpes, ritmo, pausa recomeça, fim de combo espera mais", function()
		local s = CombatRules.newState()
		t.eq(CombatRules.m1(s, 10), 1, "primeiro golpe")
		t.eq(CombatRules.m1(s, 10.1), nil, "rápido demais")
		local early = CombatRules.newState()
		CombatRules.m1(early, 0)
		t.eq(CombatRules.m1(early, M1.interval - 0.05, M1.timingSlack), 2, "o servidor tolera um pedido um pouco adiantado")
		local t0 = 10
		for step = 2, 4 do
			t0 += M1.interval
			t.eq(CombatRules.m1(s, t0), step, `golpe {step}`)
		end
		t.eq(CombatRules.m1(s, t0 + M1.interval), nil, "depois do 4º há espera extra")
		t.eq(CombatRules.m1(s, t0 + M1.interval + M1.endLag + 0.01), 1, "recomeça no 1")
		local s2 = CombatRules.newState()
		CombatRules.m1(s2, 0)
		t.eq(CombatRules.m1(s2, M1.chainWindow + 0.5), 1, "pausa longa recomeça o combo")
		s2.stunUntil = 100
		t.eq(CombatRules.m1(s2, 50), nil, "atordoado não bate")
	end)

	t.test("finalizador: empurra no chão, gancho com pulo, joga para baixo no ar", function()
		local look = Vector3.new(0, 0, -1)
		t.eq(CombatRules.finisherMode(false, false), "knock", "chão")
		t.eq(CombatRules.finisherMode(false, true), "uppercut", "pulo segurado")
		t.eq(CombatRules.finisherMode(true, true), "slam", "no ar")
		t.ok(CombatRules.m1Knock(4, "uppercut", look).Y > 40, "gancho sobe")
		t.ok(CombatRules.m1Knock(4, "slam", look).Y < -40, "no ar desce")
		t.ok(CombatRules.m1Knock(4, "knock", look).Z < -40, "empurra para frente do atacante")
		t.ok(CombatRules.m1Knock(2, "knock", look).Magnitude < 10, "golpes 1-3 empurram pouco")
	end)

	t.test("bloqueio: corta dano de frente, não de costas, quebra a guarda", function()
		local s = CombatRules.newState()
		t.ok(CombatRules.setBlocking(s, true, 0), "bloqueia")
		local r = CombatRules.resolveHit(s, 1, { amount = 10, stun = 0.5, guardCost = 1, fromFront = true })
		t.ok(r.blocked and math.abs(r.damage - 10 * (1 - CombatConfig.Block.reduction)) < 1e-6, "dano reduzido")
		t.eq(r.stun, 0, "bloqueado não atordoa")
		local back = CombatRules.resolveHit(s, 1.1, { amount = 10, stun = 0.5, guardCost = 1, fromFront = false })
		t.eq(back.damage, 10, "pelas costas passa")
		local s2 = CombatRules.newState()
		CombatRules.setBlocking(s2, true, 0)
		local broke = false
		for i = 1, CombatConfig.Block.guard do
			local res = CombatRules.resolveHit(s2, i * 0.1, { amount = 5, stun = 0.5, guardCost = 1, fromFront = true })
			broke = broke or res.guardBroken
		end
		t.ok(broke, "a guarda quebra")
		t.ok(not s2.blocking and CombatRules.stunned(s2, 0.6), "quebrou: sem bloqueio e atordoado")
		local s3 = CombatRules.newState()
		s3.stunUntil = 5
		t.eq(CombatRules.setBlocking(s3, true, 1), false, "atordoado não bloqueia")
	end)

	t.test("esquiva, escudo, contra-ataque, carga do especial e velocidade", function()
		local s = CombatRules.newState()
		s.iframeUntil = 2
		t.ok(CombatRules.resolveHit(s, 1, { amount = 10, stun = 1, guardCost = 1, fromFront = true }).dodged, "invencível na esquiva")
		local sh = CombatRules.newState()
		sh.shieldUntil, sh.shieldReduction = 5, 0.5
		t.eq(CombatRules.resolveHit(sh, 1, { amount = 10, stun = 0, guardCost = 1, fromFront = true }).damage, 5, "escudo")
		local co = CombatRules.newState()
		co.counterUntil = 5
		t.ok(CombatRules.resolveHit(co, 1, { amount = 10, stun = 0, guardCost = 1, fromFront = true }).countered, "contra-ataque")
		local c = CombatRules.newState()
		t.eq(CombatRules.addCharge(c, 0.7), 0.7, "carga")
		t.eq(CombatRules.addCharge(c, 0.7), 1, "carga para em 1")
		local v = CombatRules.newState()
		t.eq(CombatRules.speed(20, v, 0), 20, "velocidade base")
		v.blocking = true
		t.ok(CombatRules.speed(20, v, 0) < 20, "bloqueando anda devagar")
		v.blocking = false
		v.stunUntil = 1
		t.ok(CombatRules.speed(20, v, 0) <= 20 * CombatConfig.Speed.stunMult + 1e-6, "atordoado quase parado")
	end)

	t.test("esquiva por direção e alvo de soco validado pelo servidor", function()
		t.eq(CombatRules.dashDirection(Vector3.zero), "F", "parado = frente")
		t.eq(CombatRules.dashDirection(Vector3.new(0, 0, 1)), "B", "trás")
		t.eq(CombatRules.dashDirection(Vector3.new(-1, 0, 0)), "L", "esquerda")
		t.eq(CombatRules.dashDirection(Vector3.new(1, 0, 0.2)), "R", "direita")
		local look = Vector3.new(0, 0, -1)
		t.ok(CombatRules.validMeleeTarget(Vector3.zero, look, Vector3.new(0, 0, -5), M1.range), "na frente, perto")
		t.ok(not CombatRules.validMeleeTarget(Vector3.zero, look, Vector3.new(0, 0, -40), M1.range), "longe demais")
		t.ok(not CombatRules.validMeleeTarget(Vector3.zero, look, Vector3.new(0, 0, 6), M1.range), "atrás")
	end)

	t.test("voo: impulso que cai, ganha velocidade voando reto, dois toques", function()
		local F = CombatConfig.Fly
		local start = CombatRules.flightSpeed(0, 0)
		t.ok(math.abs(start - (F.cruise + F.boost)) < 1e-6, "começa com impulso")
		t.ok(CombatRules.flightSpeed(1.5, 0) < F.cruise + 2, "o impulso acaba")
		t.ok(CombatRules.flightSpeed(10, F.buildUpSeconds) >= F.cruiseMax - 1e-6, "voando reto chega na máxima")
		t.ok(CombatRules.flightSpeed(10, F.buildUpSeconds / 2) > F.cruise, "vai ganhando velocidade")
		t.ok(CombatRules.isDoubleTap(1, 1.2), "dois toques")
		t.ok(not CombatRules.isDoubleTap(1, 1.6), "toques separados")
		t.ok(not CombatRules.isDoubleTap(1, 1.01), "o mesmo toque repetido não conta")
		t.ok(F.maxServerSpeed > F.cruiseMax + F.boost, "o servidor não corta um voo normal")
	end)

	t.test("toda habilidade tem números e pose; nenhum ajuste aponta para um id inexistente", function()
		local ids = {}
		for _, list in { HeroData, VariantData, VariantReserve } do
			for _, def in list do
				for slot, ability in def.abilities do
					ids[ability.id] = true
					local spec = AbilityKit.get(ability, slot)
					t.ok(AbilityKit.KINDS[spec.kind] ~= nil, `{ability.id}: tipo {spec.kind}`)
					t.ok(type(spec.windup) == "number" and spec.windup >= 0, `{ability.id}: windup`)
					t.ok(spec.pose == nil or Poses.ABILITY[spec.pose] ~= nil, `{ability.id}: pose {tostring(spec.pose)}`)
					t.ok(ClipPlayer.exists(Poses.ability(spec.pose or "Point")), `{ability.id}: animação`)
					if slot ~= "G" then
						t.ok((spec.cooldown or 0) >= 3, `{ability.id}: recarga`)
					end
					t.ok(AbilityKit.has(ability.id), `{ability.id}: sem ajuste próprio`)
				end
			end
		end
		local src = (Shared.Combat.AbilityKit :: ModuleScript).Source
		local block = string.match(src, "local OVERRIDES[^\n]*\n(.-)\n}") or ""
		for id in string.gmatch(block, "\n\t(%u%w+) = {") do
			t.ok(ids[id], `AbilityKit ajusta '{id}', que não existe nos dados`)
		end
		-- without its own numbers, the special slot scales the kind's defaults up
		local plain = { id = "Plain", kind = "area" }
		t.ok(AbilityKit.get(plain, "G").damage > AbilityKit.get(plain, "Q").damage, "o especial bate mais forte")
	end)

	t.test("R6: o rig tem as juntas padrão e o StarterCharacter força R6", function()
		local rig = CharacterBuilder.rig("Teste")
		t.ok(CharacterBuilder.isR6(rig), "é R6")
		for _, name in CharacterBuilder.JOINT_NAMES do
			local m = rig:FindFirstChild(name, true)
			t.ok(m and m:IsA("Motor6D"), `junta {name}`)
		end
		local hrp = rig:FindFirstChild("HumanoidRootPart") :: BasePart
		local leg = rig:FindFirstChild("Left Leg") :: BasePart
		t.ok(math.abs((leg.Position.Y - leg.Size.Y / 2)) < 0.05, "pés no chão")
		t.ok(math.abs(hrp.Position.Y - 3) < 0.05, "raiz a 3 studs")
		CharacterBuilder.dress(rig, HeroData.Flare.palette, true)
		t.ok(rig:FindFirstChild("Cape") and rig:FindFirstChild("Mask"), "roupa de quem voa")
		CharacterBuilder.dress(rig, HeroData.Magnet.palette, false)
		t.ok(rig:FindFirstChild("Cape") == nil, "vestir de novo troca a roupa")
		for _, p in rig:GetDescendants() do
			if p:IsA("BasePart") then
				t.ok(p.Material == Enum.Material.SmoothPlastic or p.Material == Enum.Material.Plastic, `{p.Name}: material`)
			end
		end
		rig:Destroy()
		local starter = StarterPlayer:FindFirstChild("StarterCharacter")
		t.ok(starter and CharacterBuilder.isR6(starter :: Model), "StarterPlayer.StarterCharacter R6")
		t.eq(StarterPlayer.DevTouchMovementMode, Enum.DevTouchMovementMode.Scriptable, "toque feito pelo jogo")
		for _, d in (Workspace :: any).Lobby.Training.Dummies:GetChildren() do
			t.ok(CharacterBuilder.isR6(d) and d:FindFirstChild("Right Shoulder", true), `boneco {d.Name} R6 com juntas`)
		end
	end)

	t.test("animações: todo golpe, dash e habilidade tem clipe; laços fecham sem tranco", function()
		for step = 1, 4 do
			for _, mode in { "knock", "uppercut", "slam", "air" } do
				t.ok(ClipPlayer.exists(Poses.m1(step, mode)), `golpe {step} {mode}`)
			end
		end
		for _, id in Poses.DASH do
			t.ok(ClipPlayer.exists(id), id)
		end
		for _, id in Poses.ABILITY do
			t.ok(ClipPlayer.exists(id), id)
		end
		for id in Poses.FULL_BODY do
			t.ok(ClipPlayer.exists(id), id)
		end
		for _, id in { "parado", "andar", "correr", "queda", "guarda", "levitar", "voar", "impulso", "voo_lado", "bloquear", "carregar", "nocaute" } do
			local len = ClipPlayer.info(id).len
			t.ok(ClipPlayer.info(id).loop, `{id} é laço`)
			local a, b = ClipPlayer.sample(id, len - 0.01), ClipPlayer.sample(id, 0)
			for _, part in ClipPlayer.PARTS do
				t.ok(((a :: any)[part].Position - (b :: any)[part].Position).Magnitude < 0.03, `{id} {part}: emenda`)
			end
		end
	end)

	t.test("animações: braço é antebraço e perna é canela — deslizam pouco, nunca soltam", function()
		local socket = { RA = Vector3.new(1, 0.5, 0), LA = Vector3.new(-1, 0.5, 0), RL = Vector3.new(1, -1, 0), LL = Vector3.new(-1, -1, 0) }
		for _, id in { "andar", "correr", "soco1", "soco2", "soco3", "gancho", "martelo", "investida", "voar", "bloquear" } do
			local clip = ClipPlayer.info(id)
			local slid = 0
			for f = 0, math.floor(clip.len), 4 do
				local p = ClipPlayer.sample(id, f)
				for _, part in { "RA", "LA" } do
					slid = math.max(slid, ((p :: any)[part].Position - (socket :: any)[part]).Magnitude)
				end
				for _, part in { "RL", "LL" } do
					t.ok((p.T:PointToObjectSpace((p :: any)[part].Position) - (socket :: any)[part]).Magnitude < 1.9, `{id} {part} q{f}: perna solta`)
				end
			end
			t.ok(slid > 0.1 and slid < 1.2, `{id}: braço desliza {math.round(slid * 100) / 100}`)
		end
		-- mirror twice = the same pose
		local p = ClipPlayer.sample("soco1", 13)
		local q = ClipPlayer.mirror(ClipPlayer.mirror(p))
		t.ok((p.RA.Position - q.RA.Position).Magnitude < 1e-4 and p.T.LookVector:Dot(q.T.LookVector) > 0.9999, "espelhar duas vezes volta ao mesmo")
	end)

	t.test("animações: o punho chega na hora certa e o tempo nunca anda para trás", function()
		for _, id in { "soco1", "soco2", "soco3", "chute", "gancho", "martelo", "investida", "apontar", "puxar", "poder", "pancada_chao", "dash_frente" } do
			for _, contact in { 0.08, M1.contact, 0.42 } do
				local a = RigAnimator.plan(id, contact, 0.3, 0)
				t.ok(math.abs(RigAnimator.frameAt(a, contact) - a.hit) < 0.01, `{id}: contato em {contact}`)
				local last = -1
				for e = 0, a.length, 1 / 60 do
					local f = RigAnimator.frameAt(a, e)
					t.ok(f >= last, `{id}: volta no tempo`)
					last = f
				end
				t.ok(math.abs(RigAnimator.frameAt(a, a.length) - ClipPlayer.info(id).len) < 0.01, `{id}: termina a recuperação`)
			end
		end
		-- on a real rig the jab's fist ends in front of the chest
		local rig = CharacterBuilder.rig("Pose")
		local hrp = rig:FindFirstChild("HumanoidRootPart") :: BasePart
		hrp.Anchored = true
		rig.Parent = Workspace
		local ok = RigAnimator.still(rig, "soco1", ClipPlayer.info("soco1").hit :: number)
		local arm = rig:FindFirstChild("Left Arm") :: BasePart
		local fist = hrp.CFrame:PointToObjectSpace(arm.CFrame * Vector3.new(0, -1, 0))
		RigAnimator.untrack(rig)
		rig:Destroy()
		t.ok(ok, "pose aplicada nas juntas")
		t.ok(fist.Z < -2, `punho na frente ({math.round(fist.Z * 10) / 10})`)
	end)

	t.test("animações: trocar de estado nunca dá tranco; no voo só deita quando vai para a frente", function()
		local rig = CharacterBuilder.rig("Pose")
		local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
		rig.Parent = Workspace
		root.CFrame = CFrame.new(0, 500, 0)
		t.ok(RigAnimator.track(rig), "rig animado")
		local state = RigAnimator.tracked()[rig]
		local limbs = { "Torso", "Right Arm", "Left Arm", "Right Leg", "Left Leg" }
		local clock, vel = os.clock(), Vector3.zero
		local last: { [string]: CFrame } = {}
		local function run(name: string, seconds: number, goal: Vector3, limit: number)
			local worst = 0
			for _ = 1, math.floor(seconds * 60) do
				clock += 1 / 60
				vel = vel:Lerp(goal, 0.25)
				root.AssemblyLinearVelocity = vel
				RigAnimator.step(1 / 60, root.Position, clock)
				for _, limb in limbs do
					local cf = root.CFrame:ToObjectSpace((rig:FindFirstChild(limb) :: BasePart).CFrame)
					if last[limb] then
						local _, angle = last[limb]:ToObjectSpace(cf):ToAxisAngle()
						worst = math.max(worst, math.deg(math.abs(angle)))
					end
					last[limb] = cf
				end
			end
			t.ok(worst < limit, `{name}: {math.floor(worst)} graus num quadro`)
		end
		run("parado", 0.3, Vector3.zero, 5)
		run("andar", 0.8, Vector3.new(0, 0, -16), 26)
		run("correr", 0.8, Vector3.new(0, 0, -28), 26)
		run("de lado", 0.6, Vector3.new(16, 0, 0), 26)
		for step = 1, 4 do
			RigAnimator.play(rig, Poses.m1(step), M1.contact, 0, clock)
			run(`golpe {step}`, M1.interval, Vector3.zero, 45)
		end
		run("recuperar", 1, Vector3.zero, 26)
		RigAnimator.play(rig, "dash_frente", 0, 0.22, clock)
		run("dash", 0.3, Vector3.new(0, 0, -72), 60)
		run("sair do dash", 0.5, Vector3.new(0, 0, -16), 35)
		rig:SetAttribute("Flying", true)
		run("levitar", 0.6, Vector3.zero, 26)
		t.eq(state.base, "hover", "parado no ar levita")
		run("de lado no ar", 0.6, Vector3.new(28, 0, 0), 26)
		t.eq(state.base, "hover", "de lado levita em pé")
		run("voar", 0.8, Vector3.new(0, 0, -60), 26)
		t.eq(state.base, "cruise", "para a frente deita")
		run("impulso", 0.6, Vector3.new(0, 0, -200), 26)
		t.eq(state.base, "boost", "impulso")
		RigAnimator.untrack(rig)
		rig:Destroy()
	end)

	t.test("remotes, serviços e controles de celular ligados", function()
		t.eq(Net.Remotes.Combat, "C2S", "Combat")
		t.eq(Net.Remotes.CombatFx, "S2C", "CombatFx")
		local main = (ServerScriptService:FindFirstChild("Main") :: any).Source :: string
		for _, name in { "CombatService", "CharacterService", "setHooks" } do
			t.ok(string.find(main, name, 1, true), `Main liga {name}`)
		end
		local ms = (ServerScriptService.Services.MatchService :: any).Source :: string
		t.ok(string.find(ms, "CharacterService.prepare(", 1, true), "todo spawn passa pelo CharacterService")
		local client = (StarterPlayer.StarterPlayerScripts:FindFirstChild("ClientMain") :: any).Source :: string
		for _, name in { "TouchController", "FlightController", "CombatController" } do
			t.ok(string.find(client, name, 1, true), `ClientMain inicia {name}`)
		end
		local touch = StarterGui:FindFirstChild("TouchControls")
		t.ok(touch, "StarterGui.TouchControls")
		for _, name in { "StickZone", "StickBase", "Knob", "TouchJump", "TouchM1", "TouchBlock", "TouchDash", "TouchQ", "TouchE", "TouchR", "TouchG" } do
			t.ok(touch and touch:FindFirstChild(name, true), `controle {name}`)
		end
		for _, b in (touch :: Instance):GetDescendants() do
			if b:IsA("GuiButton") and b.Name ~= "StickZone" then
				t.ok(b.Size.X.Offset >= 56 and b.Size.Y.Offset >= 56, `{b.Name}: botão de toque grande o bastante`)
			end
		end
		-- the pad must fit a small phone: 390 px tall screen at the smallest TouchFit
		local pad = touch and touch:FindFirstChild("Pad") :: Frame?
		t.ok(pad and pad.Size.Y.Offset * 0.62 < 390 * 0.6, "botões cabem num celular pequeno")
	end)

	t.test("correr só para a frente; Impulso rápido de verdade; mergulho e inclinação", function()
		local fwd = Vector3.new(0, 0, -1)
		t.ok(CombatRules.isRunning(Vector3.new(0, 0, -1), fwd), "para a frente corre")
		t.ok(CombatRules.isRunning(Vector3.new(0.4, 0, -1).Unit, fwd), "frente na diagonal corre")
		t.ok(not CombatRules.isRunning(Vector3.new(1, 0, 0), fwd), "de lado anda")
		t.ok(not CombatRules.isRunning(Vector3.new(0, 0, 1), fwd), "para trás anda")
		t.ok(not CombatRules.isRunning(Vector3.new(0, 0, -0.2), fwd), "stick quase parado anda")
		t.ok(CombatConfig.Speed.Hero * CombatConfig.Speed.runMult >= 26, "correr é bem mais rápido")
		local F = CombatConfig.Fly
		t.eq(CombatRules.impulseSpeed(0.1, 60), F.impulse, "Impulso no pico")
		t.ok(CombatRules.impulseSpeed(F.impulseHold + F.impulseDecay * 5, 60) < 62, "Impulso volta ao cruzeiro")
		t.ok(F.impulse >= 2 * F.cruiseMax, "Impulso pelo menos o dobro da velocidade máxima normal")
		t.ok(F.maxServerSpeed > F.impulse, "o servidor deixa o Impulso passar")
		local dive = CombatRules.flightGoalSpeed(10, 0, math.huge, -1)
		local climb = CombatRules.flightGoalSpeed(10, 0, math.huge, 1)
		t.ok(dive > climb + 30, "mergulhar é mais rápido que subir")
		t.ok(CombatRules.flightGoalSpeed(10, 0, 0.1, 0) >= F.impulse, "Impulso manda na velocidade")
		t.ok(math.abs(CombatRules.bank(100)) <= F.bankMax + 1e-6, "inclinação tem limite")
		t.ok(CombatRules.bank(2) > 0 and CombatRules.bank(-2) < 0, "inclina para o lado da curva")
	end)

	t.test("mira no ar: o mais perto e mais no centro; nada atrás ou longe", function()
		local o, look = Vector3.zero, Vector3.new(0, 0, -1)
		local targets = { Vector3.new(0, 0, 30), Vector3.new(0, 0, -60), Vector3.new(6, 4, -14), Vector3.new(0, 2, -12) }
		t.eq(CombatRules.airAssistPick(o, look, targets), 4, "pega o da frente, perto e no centro")
		t.eq(CombatRules.airAssistPick(o, look, { Vector3.new(0, 0, 30) }), nil, "atrás não")
		t.eq(CombatRules.airAssistPick(o, look, { Vector3.new(0, 0, -60) }), nil, "longe não")
		t.ok(CombatRules.airAssistPick(o, look, { Vector3.new(0, -12, -14) }) ~= nil, "pega alvo abaixo")
		t.ok(CombatRules.validMeleeTarget(o, look, Vector3.new(0, 9, -3), M1.range), "o servidor aceita soco em alvo acima")
	end)

	t.test("socos prendem o alvo na frente; no voo o último arremessa", function()
		local look = Vector3.new(0, 0, -1)
		local hold = CombatRules.holdPoint(Vector3.new(10, 5, 0), look)
		t.ok((hold - Vector3.new(10, 5, -M1.holdDistance)).Magnitude < 1e-6, "ponto de segurar na frente")
		t.eq(CombatRules.finisherMode(false, false, true), "air", "voando = arremesso no ar")
		local dir = Vector3.new(0, 0.6, -0.8)
		local k = CombatRules.m1Knock(4, "air", dir)
		t.ok(k.Magnitude > M1.airFinisher * 0.95 and k:Dot(dir) > 0, "arremessa na direção do soco")
		local src = (ServerScriptService.Services.CombatService :: any).Source :: string
		local _, falls = string.gsub(src, "setFlying%(v, false%)", "")
		t.eq(falls, 1, "apanhar não derruba do voo: só quem é cravado no chão (lay)")
		t.ok(string.find(src, "hold = if finisher then nil", 1, true) ~= nil, "golpes 1 a 3 seguram")
	end)

	t.test("heróis e variantes: cada um veste o seu rig inteiro e tem as suas habilidades", function()
		local all = table.clone(VariantData) :: any
		for id, def in HeroData do
			all[id] = def
		end
		for id, def in all do
			local template = CharacterBuilder.template((def :: any).rig)
			t.ok(template, `{id}: rig em ReplicatedStorage (HeroRigs / VariantRigs)`)
			local source = template :: Model
			for _, d in source:GetDescendants() do
				t.ok(not d:IsA("LuaSourceContainer"), `{id}: rig sem script`)
			end
			local rig = CharacterBuilder.rig(id)
			CharacterBuilder.wear(rig, source)
			CharacterBuilder.wear(rig, source) -- twice: nothing doubles
			local worn, wanted = 0, 0
			for _, d in source:GetChildren() do
				wanted += if d:IsA("Accessory") or (d:IsA("BasePart") and d:GetAttribute("Costume")) then 1 else 0
			end
			local shoulders = rig:FindFirstChild("Torso") :: BasePart
			for _, d in rig:GetChildren() do
				if d:IsA("BasePart") and d:GetAttribute("Costume") then
					worn += 1
					local w = d:FindFirstChildWhichIsA("Weld") :: Weld
					local onto = if w.Part0 == d then w.Part1 else w.Part0 -- accessories weld to the body, drawn clothes from it
					t.ok((w.Part0 == d or w.Part1 == d) and onto and onto ~= d and onto.Parent == rig, `{id}.{d.Name}: preso no corpo certo`)
					t.ok(not d.CanCollide and d.Massless, `{id}.{d.Name}: sem peso nem colisão`)
					t.ok((d.Position - shoulders.Position).Magnitude < 4, `{id}.{d.Name}: no lugar`)
				end
			end
			t.eq(worn, wanted, `{id}: acessórios e roupa de peças`)
			t.ok(rig:FindFirstChild("Belt") or (rig:FindFirstChildOfClass("Shirt") and rig:FindFirstChildOfClass("Pants")), `{id}: roupa`)
			t.eq(#rig.Head:GetChildren() > 0 and rig.Head:FindFirstChildWhichIsA("DataModelMesh") ~= nil, true, `{id}: cabeça`)
			for _, slot in { "Q", "E", "R", "G" } do
				t.ok(string.sub(def.abilities[slot].id, 1, #id) == id, `{id}: golpe {slot} mantido`)
			end
			rig:Destroy()
		end
	end)

	t.test("skins com corpo próprio: o rig existe e veste inteiro, cada peça no lugar em que o dono pôs", function()
		local SkinData = t.fresh(Shared.Config.SkinData)
		local n = 0
		for _, skin in SkinData.List do
			if skin.rig then
				n += 1
				local def = HeroData[skin.owner] or VariantData[skin.owner]
				t.eq(CharacterBuilder.rigOf(def, skin, 1), skin.rig, `{skin.id}: rig`)
				local template = CharacterBuilder.template(skin.rig)
				t.ok(template, `{skin.id}: falta o rig {skin.rig}`)
				local rig = CharacterBuilder.rig("Match")
				CharacterBuilder.wear(rig, template)
				for _, d in template:GetChildren() do
					if d:IsA("Accessory") and d:FindFirstChild("Handle") then -- one that came empty has nothing to show
						local worn = rig:FindFirstChild(d.Name) :: BasePart
						t.ok(worn, `{skin.id}: {d.Name} ficou de fora`)
						local was = (template :: any).Head.CFrame:ToObjectSpace((d :: any).Handle.CFrame)
						local is = (rig :: any).Head.CFrame:ToObjectSpace(worn.CFrame)
						t.ok((was.Position - is.Position).Magnitude < 0.02, `{skin.id}: {d.Name} fora do lugar`)
					end
				end
				rig:Destroy()
			end
		end
		t.ok(n > 0, "há pelo menos uma")
	end)

	t.test("Prison Bean Hair: a cabeça nova no lugar da antiga, e quem troca de skin volta ao normal", function()
		local template = CharacterBuilder.template("PrisonBean") :: Model
		local rig = CharacterBuilder.rig("Match") :: any
		CharacterBuilder.wear(rig, CharacterBuilder.template("Butcher") :: Model)
		CharacterBuilder.wear(rig, template)
		local head = rig:FindFirstChild("PrisonBeanHair")
		t.ok(head, "o item")
		t.eq(rig.Head.Transparency, 1, "o bloco escondido")
		t.eq(rig.Head:FindFirstChildWhichIsA("Decal"), nil, "sem o rosto antigo")
		local bottom = head.Position.Y - head.Size.Y / 2 - (rig.Torso.Position.Y + 1)
		t.ok(bottom < 0 and bottom > -0.3, `encosta no pescoço: {bottom}`)
		CharacterBuilder.wear(rig, CharacterBuilder.template("Butcher") :: Model) -- the usual look again
		t.ok(rig.Head.Transparency == 0 and rig:FindFirstChild("PrisonBeanHair") == nil, "volta ao normal")
		rig:Destroy()
	end)

	t.test("Pim: corpo menor e cabeça maior, mesma área de acerto, pés no chão, e quem troca de skin volta ao tamanho normal", function()
		local template = CharacterBuilder.template("PimFlare") :: Model
		local small: number = template:GetAttribute("BodyScale") or 1
		t.ok(small < 0.75, "baixinho")
		local rig = CharacterBuilder.rig("Match", CFrame.new(0, 900, 0))
		for _, d in rig:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		rig.Parent = workspace
		local ok, err = pcall(function()
			CharacterBuilder.wear(rig, template)
			local r = rig :: any
			t.eq(r.HumanoidRootPart.Size, Vector3.new(2, 2, 1), "área de acerto")
			near(r.Torso.Size.Y, 2 * small, 1e-3, "tronco")
			t.ok(r.Head.Size.Y > 1.2, "cabeçudo")
			near(r.Humanoid.HipHeight + r["Left Leg"].Size.Y, 2, 1e-3, "a raiz fica na altura de sempre")
			t.eq(typeof(r.Head:GetAttribute("Eyes")), "Vector3", "o laser sai dos olhos dele")
			t.ok(RigAnimator.track(rig), "anima")
			for _, clip in { "parado", "correr", "soco1" } do
				local floor = {}
				for _, scale in { small, 1 } do
					local p = ClipPlayer.fit(ClipPlayer.sample(clip, 0), scale)
					local low = math.huge
					for part, x in { RL = -0.5, LL = 0.5 } do
						for _, c in { Vector3.new(0.5, 0, 0.5), Vector3.new(-0.5, 0, 0.5), Vector3.new(0.5, 0, -0.5), Vector3.new(-0.5, 0, -0.5) } do
							low = math.min(low, ((p :: any)[part] * ((Vector3.new(x, -2, 0) + c) * scale)).Y)
						end
					end
					table.insert(floor, low)
				end
				near(floor[1] + 3, (floor[2] + 3) * small, 1e-3, `{clip}: pés no mesmo chão`)
			end
			local seat = ClipPlayer.sample("parado", 0)
			local far = { T = CFrame.new(-4, 1, 2) * seat.T, H = seat.H, RA = seat.RA, LA = seat.LA, RL = CFrame.new(-4, 1, 2) * seat.RL, LL = CFrame.new(-4, 1, 2) * seat.LL }
			local at = ClipPlayer.fit(far :: any, small, 1).T.Position
			t.ok(math.abs(at.X - far.T.X) < 0.01 and math.abs(at.Z - far.T.Z) < 0.01, "ao lado do carro, fica onde a animação o pôs")
			t.eq(ClipPlayer.fit(seat, 1, 1, 1), seat, "corpo normal: nada muda")
			CharacterBuilder.wear(rig, CharacterBuilder.template("Flare"))
			t.eq(rig:GetAttribute("BodyScale"), nil, "volta ao normal")
			t.eq(r.Torso.Size, Vector3.new(2, 2, 1), "tronco normal")
			t.eq(r.Humanoid.HipHeight, 0, "altura normal")
			near(r.Torso["Left Hip"].C1.Position.Y, 1, 1e-3, "quadril normal")
			t.eq(r.Head:GetAttribute("Eyes"), nil, "olhos normais")
			CharacterBuilder.wear(rig, template)
			CharacterBuilder.plain(rig)
			t.eq(r["Left Leg"].Size, Vector3.new(1, 2, 1), "no lobby, o corpo normal")
		end)
		RigAnimator.untrack(rig)
		rig:Destroy()
		t.ok(ok, tostring(err))
	end)

	t.test("Mystic Bê: malhas próprias presas a cada membro, blocos escondidos, e quem troca de skin volta a aparecer", function()
		local template = CharacterBuilder.template("MysticBe") :: Model
		local rig = CharacterBuilder.rig("Match", CFrame.new(0, 900, 0))
		for _, d in rig:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		rig.Parent = workspace
		local limbs = { Torso = "BeeTorso", Head = "BeeHead", ["Left Arm"] = "BeeLeftArm", ["Right Arm"] = "BeeRightArm", ["Left Leg"] = "BeeLeftLeg", ["Right Leg"] = "BeeRightLeg" }
		local ok, err = pcall(function()
			CharacterBuilder.wear(rig, template)
			local r = rig :: any
			local floor = r.HumanoidRootPart.CFrame * CFrame.new(0, -3, 0)
			local low, high = math.huge, -math.huge
			for limb, name in limbs do
				t.eq(r[limb].Transparency, 1, `{limb}: bloco escondido`)
				local mesh = rig:FindFirstChild(name) :: MeshPart
				t.ok(mesh and mesh:IsA("MeshPart") and mesh.MeshId ~= "" and mesh.TextureID ~= "", `{name}: malha e textura`)
				t.eq((mesh :: any).Weld.Part0, r[limb], `{name}: presa em {limb}`)
				t.ok(mesh.CanCollide == false and mesh.CanQuery == false and mesh.Massless, `{name}: só visual`)
				local y = floor:PointToObjectSpace(mesh.Position).Y
				low, high = math.min(low, y - mesh.Size.Y / 2), math.max(high, y + mesh.Size.Y / 2)
			end
			near(low, 0, 0.03, "pés no chão")
			t.ok(high > 3.8 and high < 4.4, `baixinho: {high}`)
			t.eq(r.HumanoidRootPart.Size, Vector3.new(2, 2, 1), "área de acerto igual à dos outros")
			local function shown(what: string)
				for limb, name in limbs do
					t.eq(r[limb].Transparency, 0, `{what}: {limb} aparece`)
					t.eq(rig:FindFirstChild(name), nil, `{what}: {name} saiu`)
				end
			end
			CharacterBuilder.wear(rig, CharacterBuilder.template("Flare"))
			shown("outra skin")
			CharacterBuilder.wear(rig, template)
			CharacterBuilder.plain(rig)
			shown("lobby")
			CharacterBuilder.wear(rig, template)
			CharacterBuilder.dress(rig, HeroData.Flare.palette)
			shown("traje desenhado")
		end)
		rig:Destroy()
		t.ok(ok, tostring(err))
	end)

	t.test("Yourself: o corpo da partida, da loja e das cenas veste o avatar do jogador", function()
		local SkinData = t.fresh(Shared.Config.SkinData)
		local uid = -77001 -- nobody's
		local name = CharacterBuilder.avatarName(uid)
		local had = ReplicatedStorage:FindFirstChild("Avatars") ~= nil
		local ok, err = pcall(function()
			for _, skin in SkinData.List do
				if not skin.avatar then
					continue
				end
				local def = HeroData[skin.owner] or VariantData[skin.owner]
				t.eq(CharacterBuilder.rigOf(def, skin, uid), def.rig, `{skin.id}: sem o avatar, o visual do personagem`)
			end
			-- a lobby body as the engine leaves it: clothes, a hat welded by the handle, a face, scripts, not clonable
			local body = CharacterBuilder.rig("Lobby")
			for _, d in body:GetChildren() do
				if d:IsA("BasePart") and d:GetAttribute("Costume") then
					d:Destroy()
				end
			end
			CharacterBuilder.setHead(body, true)
			local green = Color3.fromRGB(10, 200, 30);
			(body:FindFirstChild("Torso") :: BasePart).Color = green
			local head = body:FindFirstChild("Head") :: BasePart
			local face = Instance.new("Decal")
			face.Name = "face"
			face.Parent = head
			Instance.new("Shirt", body)
			Instance.new("LocalScript", body)
			local hat = Instance.new("Accessory")
			hat.Name = "Hat"
			local handle = Instance.new("Part")
			handle.Name = "Handle"
			handle.Size = Vector3.new(1, 1, 1)
			handle.Parent = hat
			local weld = Instance.new("Weld")
			weld.Name = "AccessoryWeld"
			weld.Part0, weld.Part1, weld.C1 = handle, head, CFrame.new(0, 0.6, 0)
			weld.Parent = handle
			hat.Parent = body
			body:SetAttribute("Team", "Lobby")
			body.Archivable = false
			local kept = CharacterBuilder.keepAvatar(body, uid)
			t.ok(kept and kept.Name == name, "guardado")
			t.eq(body.Archivable, false, "o corpo do jogador fica como estava")
			t.eq((kept :: any):FindFirstChildWhichIsA("LuaSourceContainer", true), nil, "sem script")
			t.eq((kept :: any):FindFirstChildOfClass("Humanoid"), nil, "só o visual")
			t.eq((kept :: any):GetAttribute("Team"), nil, "sem os atributos da partida")
			CharacterBuilder.keepAvatar(body, uid)
			local n = 0
			for _, d in (kept :: any).Parent and {} or (ReplicatedStorage :: any).Avatars:GetChildren() do
				n += if d.Name == name then 1 else 0
			end
			t.eq(n, 1, "o novo toma o lugar do velho")
			for _, skin in SkinData.List do
				if not skin.avatar then
					continue
				end
				local def = HeroData[skin.owner] or VariantData[skin.owner]
				t.eq(CharacterBuilder.rigOf(def, skin, uid), name, `{skin.id}: com o avatar`)
				t.eq(CharacterBuilder.rigOf(def, nil, uid), def.rig, `{skin.owner}: sem skin, o dele`)
				local rig = CharacterBuilder.rig("Match")
				CharacterBuilder.wear(rig, CharacterBuilder.template(def.rig)) -- as if they had worn the character first
				CharacterBuilder.wear(rig, CharacterBuilder.template(name))
				t.ok((rig:FindFirstChild("Torso") :: BasePart).Color == green, `{skin.id}: cor`)
				t.ok(rig:FindFirstChildOfClass("Shirt") and (rig:FindFirstChild("Head") :: any):FindFirstChild("face"), `{skin.id}: roupa e rosto`)
				local worn = rig:FindFirstChild("Hat") :: BasePart
				local at = (rig:FindFirstChild("Head") :: BasePart).CFrame * CFrame.new(0, 0.6, 0)
				t.ok(worn and (worn.Position - at.Position).Magnitude < 0.01, `{skin.id}: chapéu na cabeça`)
				local costume = 0
				for _, d in rig:GetChildren() do
					costume += if d:GetAttribute("Costume") then 1 else 0
				end
				t.eq(costume, 1, `{skin.id}: nada do traje do personagem sobra`)
				rig:Destroy()
			end
			body:Destroy()
		end)
		CharacterBuilder.forgetAvatar(uid)
		local folder = ReplicatedStorage:FindFirstChild("Avatars")
		t.eq(folder and folder:FindFirstChild(name), nil, "quem sai leva o avatar")
		if folder and not had then
			folder:Destroy()
		end
		t.ok(ok, tostring(err))
		local cs = (ServerScriptService.Services.CharacterService :: any).Source :: string
		t.ok(string.find(cs, "Skin_", 1, true) and string.find(cs, "rigOf", 1, true), "o personagem veste a skin equipada")
	end)

	t.test("shift lock e marca de mira prontos", function()
		local lock = StarterGui:FindFirstChild("ShiftLock")
		t.ok(lock and lock:FindFirstChild("Toggle", true) and lock:FindFirstChild("LockFit", true), "StarterGui.ShiftLock")
		local icon = lock and lock:FindFirstChild("Icon", true) :: ImageLabel?
		t.ok(icon and icon.Image == "rbxasset://textures/ui/mouseLock_off.png", "ícone do shift lock")
		local toggle = lock and lock:FindFirstChild("Toggle", true) :: GuiButton?
		t.ok(toggle and toggle.Size.X.Offset == 52, "botão da câmera")
		local emote = lock and lock:FindFirstChild("EmoteToggle", true) :: GuiButton?
		t.ok(emote and emote.Size.X.Offset == 52 and emote:FindFirstChild("Key"), "botão da roleta ao lado")
		local marker = StarterGui:FindFirstChild("AimMarker")
		t.ok(marker and marker:IsA("BillboardGui") and marker.AlwaysOnTop, "AimMarker")
		local client = (StarterPlayer.StarterPlayerScripts:FindFirstChild("ClientMain") :: any).Source :: string
		t.ok(string.find(client, "MovementController", 1, true), "ClientMain inicia MovementController")
		local mc = (StarterPlayer.StarterPlayerScripts.Controllers:FindFirstChild("MovementController") :: any).Source :: string
		t.ok(string.find(mc, "LeftShift", 1, true) and string.find(mc, "runMult", 1, true), "Shift trava; correr usa runMult")
	end)

	t.test("carros: pegar, segurar sobre a cabeça e arremessar", function()
		local C = CombatConfig.Car
		local v = CombatRules.carThrow(Vector3.new(0, 0, -1))
		t.ok(v.Z < -C.throwSpeed * 0.95 and v.Y > 0, "arremesso para a frente e um pouco para cima")
		t.ok(CombatRules.carThrow(Vector3.zero).Magnitude > 100, "direção vazia ainda arremessa")
		t.ok(C.damage > M1.damage[1] * 2 and C.smashPower >= 35, "carro dói e quebra paredes")
		local hand = ClipPlayer.sample("carregar", 0)
		t.ok((hand.T * hand.RA * Vector3.new(0.5, -1.5, 0)).Y > 1.9, "mãos acima da cabeça para segurar o carro")
		local src = (ServerScriptService.Services.CombatService :: any).Source :: string
		t.ok(string.find(src, '"Grab"', 1, true) and string.find(src, "releaseCar(c, CombatRules.carThrow", 1, true), "Grab pega e arremessa")
		t.ok(string.find(src, "a hard hit makes you drop the car", 1, true) ~= nil, "apanhar forte larga o carro")
		local traffic = (ServerScriptService.Services.TrafficService :: any).Source :: string
		t.ok(string.find(traffic, "function TrafficService.grab", 1, true) and string.find(traffic, "Carried", 1, true), "TrafficService.grab")
		local main = (ServerScriptService:FindFirstChild("Main") :: any).Source :: string
		t.ok(string.find(main, "grabCar = TrafficService.grab", 1, true) and string.find(main, "sweep = DestructionService.sweep", 1, true), "Main liga os ganchos")
		local touch = StarterGui:FindFirstChild("TouchControls")
		t.ok(touch and touch:FindFirstChild("TouchGrab", true), "botão Pegar carro no celular")
	end)

	t.test("atravessar prédios: corpo arremessado e voo rápido quebram paredes", function()
		local S = CombatConfig.Smash
		t.eq(CombatRules.smashPower(S.knockedSpeed + 1, true, false), S.power, "arremessado quebra")
		t.eq(CombatRules.smashPower(S.knockedSpeed - 5, true, false), 0, "devagar não quebra")
		t.eq(CombatRules.smashPower(CombatConfig.Fly.impulse, false, true), S.power, "Impulso atravessa")
		t.eq(CombatRules.smashPower(CombatConfig.Fly.cruise, false, true), S.power, "voando reto contra o prédio quebra")
		t.eq(CombatRules.smashPower(CombatConfig.Fly.hoverSpeed - 1, false, true), 0, "levitando devagar não quebra")
		t.eq(CombatRules.smashPower(200, false, false), 0, "correr não quebra")
		t.ok(S.power >= 35, "força passa dos painéis (35)")
		t.ok(CombatRules.m1Knock(4, "air", Vector3.new(0, 0, -1)).Magnitude >= S.knockedSpeed, "o soco final no ar arremessa rápido o bastante para quebrar")
		t.ok(CombatRules.m1Knock(4, "ground", Vector3.new(0, 0, -1)).Magnitude >= S.knockedSpeed, "o soco final no chão também")
	end)

	t.test("lobby: o jogador normal, sem voo e sem habilidades", function()
		local cs = (ServerScriptService.Services.CharacterService :: any).Source :: string
		t.ok(string.find(cs, "wearAvatar(player, character)", 1, true) and string.find(cs, "GetHumanoidDescriptionFromUserId", 1, true), "lobby veste o avatar")
		t.ok(string.find(cs, "local flies = not lobby", 1, true) ~= nil, "lobby não voa")
		t.ok(string.find(cs, "if lobby or def == nil then {}", 1, true) ~= nil, "lobby sem habilidades")
		t.ok(string.find(cs, "stripAvatar(character)", 1, true) ~= nil, "a partida tira o avatar e põe o herói")
		local fc = (StarterPlayer.StarterPlayerScripts.Controllers:FindFirstChild("FlightController") :: any).Source :: string
		t.ok(string.find(fc, "Só dá para voar durante a partida", 1, true) ~= nil, "aviso ao tentar voar no lobby")
		local hud = (StarterPlayer.StarterPlayerScripts.Controllers:FindFirstChild("HudController") :: any).Source :: string
		t.ok(string.find(hud, "function HudController.notice", 1, true) ~= nil, "HudController.notice")
		t.ok(string.find(cs, "catchFalls", 1, true) ~= nil, "quem cai do mapa volta para a rua")
	end)

	t.test("buraco de verdade: corta só onde bate, maior com mais velocidade", function()
		local Carve = t.fresh(Shared.City.Carve)
		-- a 20 x 10 x 1 wall hit in the middle by a 2-stud cube: 4 pieces around a 4 x 4 hole
		local pieces, removed = Carve.subtract(Vector3.new(20, 10, 1), Vector3.zero, Vector3.new(2, 2, 2))
		t.ok(removed and (removed.size - Vector3.new(4, 4, 1)).Magnitude < 1e-6, "o buraco é a parte atingida")
		t.eq(#pieces, 4, "sobram os quatro lados")
		local volume = 0
		for _, piece in pieces do
			volume += piece.size.X * piece.size.Y * piece.size.Z
		end
		t.ok(math.abs(volume + 16 - 200) < 1e-6, "nada some além do buraco")
		local edge = Carve.subtract(Vector3.new(20, 10, 1), Vector3.new(9.5, 0, 0), Vector3.new(2, 2, 2))
		t.eq(#edge, 3, "na beirada sobram três pedaços")
		local none, miss = Carve.subtract(Vector3.new(4, 4, 4), Vector3.new(20, 0, 0), Vector3.new(1, 1, 1))
		t.ok(#none == 0 and miss == nil, "longe não corta")
		t.ok(Carve.radiusFor(CombatConfig.Fly.impulse) > Carve.radiusFor(CombatConfig.Fly.cruise) + 3, "Impulso abre um buraco bem maior")
		local city = Workspace:FindFirstChild("City")
		local ground = city and city:FindFirstChild("Ground")
		local grass = ground and ground:FindFirstChild("Grass")
		t.ok(grass and not Carve.eligible(grass), "o chão não quebra")
		local regions = city and city:FindFirstChild("Regions")
		local solids, floors = 0, 0
		for _, d in (regions :: Instance):GetDescendants() do
			if d:IsA("BasePart") then
				if Carve.eligible(d) then
					solids += 1
				elseif d.Position.Y < 1.5 then
					floors += 1
				end
			end
		end
		t.ok(solids > 5000, `qualquer parte dos prédios quebra ({solids})`)
		local cs = (ServerScriptService.Services.CombatService :: any).Source :: string
		t.ok(string.find(cs, "Carve.radiusFor(vel.Magnitude)", 1, true) ~= nil, "buraco do tamanho da velocidade")
	end)

	t.test("voo: deita e aponta para onde voa; de lado e para trás levita em pé", function()
		local fc = (StarterPlayer.StarterPlayerScripts.Controllers:FindFirstChild("FlightController") :: any).Source :: string
		t.ok(string.find(fc, "math.asin(math.clamp(dir.Y", 1, true) ~= nil, "o corpo inclina para cima e para baixo com o voo")
		t.ok(string.find(fc, "cruising = (f > FLY.cruiseCone", 1, true) ~= nil, "só para a frente deita")
		t.ok(string.find(fc, "math.min(speed, FLY.hoverSpeed)", 1, true) ~= nil, "levitando é mais devagar")
		t.ok(CombatConfig.Fly.hoverSpeed < CombatConfig.Fly.cruise, "levitar < cruzeiro")
	end)

	t.test("golpes das variantes quebram a cidade: força na escala da destruição", function()
		local Kit = t.fresh(ReplicatedStorage.Shared.Combat.AbilityKit)
		local Variants = t.fresh(ReplicatedStorage.Shared.Config.VariantData)
		local special = 0
		for id, def in Variants do
			for slot, ability in def.abilities do
				local spec = Kit.get(ability, slot)
				if spec.destroy then
					t.ok(spec.destroy >= 20 and spec.destroy <= 80, `{id}.{slot}: força {spec.destroy}`)
					t.ok((spec.breakRadius or spec.radius or 0) <= 24, `{id}.{slot}: raio não apaga o bairro`)
					if slot == "G" and spec.destroy >= 60 then
						special += 1
					end
				end
			end
		end
		t.eq(special, 3, "Supremacia, Cidade em ruínas e Execução derrubam parede")
	end)

	t.test("lobby limpo: corpo base sem fantasia, eliminado volta como jogador", function()
		local starter = StarterPlayer:FindFirstChild("StarterCharacter")
		t.ok(starter and starter:GetAttribute("StarterVersion") == CharacterBuilder.STARTER_VERSION, "corpo base novo")
		local costume = 0
		for _, d in (starter :: Instance):GetChildren() do
			if d:IsA("BasePart") and d:GetAttribute("Costume") and d.Name ~= "EyeL" and d.Name ~= "EyeR" then
				costume += 1
			end
		end
		t.eq(costume, 0, "sem peças de herói no corpo base")
		local head = (starter :: Instance):FindFirstChild("Head")
		t.ok(head and head:FindFirstChild("HatAttachment") and (starter :: Instance):FindFirstChild("BodyFrontAttachment", true), "encaixes para acessórios do avatar")
		local mesh = head and head:FindFirstChildWhichIsA("SpecialMesh")
		t.ok(mesh and (mesh :: SpecialMesh).MeshType == Enum.MeshType.Head and (head :: BasePart).Size == Vector3.new(2, 1, 1), "cabeça redonda no lobby")
		local ms = (ServerScriptService.Services.MatchService :: any).Source :: string
		t.ok(string.find(ms, 'character:SetAttribute("Team", "Lobby")', 1, true) ~= nil, "voltar ao lobby marca o corpo como lobby")
		local cs = (ServerScriptService.Services.CharacterService :: any).Source :: string
		t.ok(string.find(cs, 'if character:GetAttribute("Team") == "Lobby" then', 1, true) ~= nil, "corpo de lobby nunca veste o herói")
	end)
end

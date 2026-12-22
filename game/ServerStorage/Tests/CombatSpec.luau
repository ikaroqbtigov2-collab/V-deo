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
	local CharacterBuilder = t.fresh(Shared.Character.CharacterBuilder)
	local HeroData = t.fresh(Shared.Config.HeroData)
	local VariantData = t.fresh(Shared.Config.VariantData)
	local Net = t.fresh(Shared.Util.Net)
	local M1 = CombatConfig.M1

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
		for _, list in { HeroData, VariantData } do
			for _, def in list do
				for slot, ability in def.abilities do
					ids[ability.id] = true
					local spec = AbilityKit.get(ability, slot)
					t.ok(AbilityKit.KINDS[spec.kind] ~= nil, `{ability.id}: tipo {spec.kind}`)
					t.ok(type(spec.windup) == "number" and spec.windup >= 0, `{ability.id}: windup`)
					local wind, pose = Poses.ability(spec.pose or "Point")
					t.ok(Poses.Library[wind] and Poses.Library[pose], `{ability.id}: pose {tostring(spec.pose)}`)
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
		CharacterBuilder.dress(rig, HeroData.Skylark.palette, true)
		t.ok(rig:FindFirstChild("Cape") and rig:FindFirstChild("Mask"), "roupa de quem voa")
		CharacterBuilder.dress(rig, HeroData.Dash.palette, false)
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

	t.test("poses: dobrar uma junta gira em volta do ombro, sem soltar o braço", function()
		local rig = CharacterBuilder.rig("Pose")
		local hrp = rig:FindFirstChild("HumanoidRootPart") :: BasePart
		hrp.Anchored = true
		rig.Parent = Workspace
		local motor = rig:FindFirstChild("Right Shoulder", true) :: Motor6D
		local arm = rig:FindFirstChild("Right Arm") :: BasePart
		local before = arm.Position
		motor.C0 = Poses.bend(motor.C0, Vector3.new(90, 0, 0))
		local after = arm.Position
		rig:Destroy()
		t.ok(after.Z < before.Z - 0.4, "braço vai para a frente")
		t.ok(after.Y > before.Y + 0.4, "e sobe")
		for _, name in Poses.JOINTS do
			t.ok(table.find(CharacterBuilder.JOINT_NAMES, name), `junta {name} existe no rig`)
		end
		for step = 1, 4 do
			for _, mode in { "knock", "uppercut", "slam" } do
				local w, p = Poses.m1(step, mode)
				t.ok(Poses.Library[w] and Poses.Library[p], `pose do golpe {step} {mode}`)
			end
		end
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
end

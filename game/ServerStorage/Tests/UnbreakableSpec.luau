--!strict
-- Unbreakable end to end on the server (FightLab: fake clock, fake remotes, bodies that follow their legs): the four
-- moves on the street and in the air, what a miss costs, the bar of "Sangue quente", the clips, and what the client
-- knows about it. Nothing presses Play.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local AT = Vector3.new(-7000, 200, 7000)
local ID = "Unbreakable"

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local AbilityKit = t.fresh(Shared.Combat.AbilityKit)
	local ClipPlayer = t.fresh(Shared.Combat.ClipPlayer)
	local GrabPaths = t.fresh(Shared.Combat.GrabPaths)
	local HeroData = t.fresh(Shared.Config.HeroData)
	local Passives = t.fresh(Shared.Combat.Passives)
	local Poses = t.fresh(Shared.Combat.Poses)
	local Rules = t.fresh(Shared.Combat.UnbreakableRules)
	local UnbreakableClips = t.fresh(Shared.Combat.UnbreakableClips)
	local lab = t.fresh(ServerStorage.Tests.FightLab)(t)
	local def = HeroData[ID]

	local function clean(l: any, c: any)
		t.eq(c.channel, nil, "o golpe acabou")
		t.eq(c.character:GetAttribute("Channel"), nil, "sem marca de golpe")
		for _, b in l.bodies do
			t.eq(b.c.character:GetAttribute("Grabbed"), nil, "ninguém ficou preso")
			t.eq(b.c.root:FindFirstChild("GrabWeld"), nil, "sem solda sobrando")
			t.eq(b.c.humanoid.PlatformStand, false, "de pé")
		end
		t.eq(c.b.leg, nil, "o corpo é dele de novo")
	end
	local function pair(l: any, sky: boolean, apart: number): (any, any)
		local high = Vector3.new(0, if sky then 45 else 0, 0)
		return l.body(ID, high, sky), l.body("Tyrant", high + Vector3.new(0, 0, -apart), sky)
	end

	t.test("os quatro golpes, no chão e no ar: acertam, soltam e terminam no tempo", function()
		for slot, ability in def.abilities do
			for _, sky in { false, true } do
				lab(function(l)
					local where = if sky then "no ar" else "no chão"
					local spec = AbilityKit.get(ability, slot)
					local c, v = pair(l, sky, 14)
					l.cast(c, slot, v)
					t.ok(c.channel ~= nil, `{ability.id} {where}: começou`)
					l.run(spec.maxTime + 0.4)
					local hurt = l.hurt(v)
					local least, most = if slot == "G" then 50 else 10, if slot == "G" then 130 else 45
					t.ok(hurt >= least and hurt <= most, `{ability.id} {where}: dano {math.floor(hurt)}`)
					t.eq(l.hurt(c), 0, `{ability.id} {where}: não se machuca`)
					clean(l, c)
				end)
			end
		end
	end)

	t.test("o mesmo golpe manda para lados diferentes: para cima na rua, para longe ou para baixo no ar", function()
		for slot, want in { Q = { true, false }, R = { true, false } } do
			for i, sky in { false, true } do
				lab(function(l)
					local c, v = pair(l, sky, 9)
					l.cast(c, slot, v)
					local vel = nil
					l.run(2.2, function()
						vel = vel or (if v.b.last and not v.b.last.hold and v.b.last.vel.Magnitude > 60 then v.b.last.vel else nil)
					end)
					t.ok(vel, `{slot}: jogou`)
					if want[i] then
						t.ok(vel.Y > 70, `{slot} no chão: para cima ({math.floor(vel.Y)})`)
					elseif slot == "Q" then
						t.ok(Vector3.new(vel.X, 0, vel.Z).Magnitude > 90, "Q no ar: longe")
					else
						t.ok(vel.Y < -100, "R no ar: para baixo")
					end
				end)
			end
		end
	end)

	t.test("sozinho: nada trava, errar custa a pausa e o especial devolve parte da carga", function()
		for slot, ability in def.abilities do
			for _, sky in { false, true } do
				lab(function(l)
					local spec = AbilityKit.get(ability, slot)
					local c = l.body(ID, Vector3.new(0, if sky then 45 else 0, 0), sky)
					l.cast(c, slot, AT + Vector3.new(0, 3, -40))
					l.run(0.5)
					if slot ~= "G" then
						t.ok(c.channel ~= nil, `{ability.id}: ainda se recompondo`)
					end
					l.run(spec.maxTime + 0.3)
					clean(l, c)
					if spec.refund then
						t.ok(math.abs(c.state.charge - spec.refund) <= 0.02, "carga de volta")
					end
				end)
			end
		end
	end)

	t.test("atordoado no meio de qualquer golpe: para na hora e solta quem segurava", function()
		for slot, ability in def.abilities do
			for _, sky in { false, true } do
				for _, at in { 0.05, 0.4, 0.8, 1.2, 1.7 } do
					lab(function(l)
						local c, v = pair(l, sky, 8)
						local other = l.body("Ember", Vector3.new(60, 0, 0))
						l.cast(c, slot, v)
						l.run(at)
						c.state.iframeUntil = 0
						l.S.hit(other, c, { amount = 1, stun = 0.5, guardCost = 1, source = "teste" })
						l.run(0.05)
						t.eq(c.channel, nil, `{ability.id} aos {at}: parou`)
						t.eq(v.character:GetAttribute("Grabbed"), nil, `{ability.id} aos {at}: soltou`)
						t.eq(c.b.leg, nil, `{ability.id} aos {at}: não segue andando`)
					end)
				end
			end
		end
	end)

	t.test("Perseguição: dá para desviar no fim, e quem erra segue reto antes de parar", function()
		for _, sky in { false, true } do
			lab(function(l)
				local c, v = pair(l, sky, 40)
				l.cast(c, "E", v)
				local gone = false
				local at = v.root.Position
				l.run(2.5, function()
					if not gone and (c.root.Position - v.root.Position).Magnitude < AbilityKit.get(def.abilities.E, "E").speed * (if sky then 1 else 0.63) * 0.16 then
						gone = true
						v.b.leg = { dir = Vector3.xAxis, speed = 90, seconds = 0.25 } -- a dash to the side
						v.b.untilT = l.clock + 0.25
					end
				end)
				t.ok(gone, "chegou perto")
				t.eq(l.hurt(v), 0, "passou direto")
				t.ok(c.root.Position.Z < at.Z - 3, `seguiu em frente ({math.floor(at.Z - c.root.Position.Z)})`)
				clean(l, c)
			end)
		end
	end)

	t.test("Perseguição: a tecla de novo dá só um golpe a mais", function()
		local once, twice = 0, 0
		for i = 1, 2 do
			lab(function(l)
				local c, v = pair(l, false, 14)
				l.cast(c, "E", v)
				l.run(1.6, function()
					if i == 2 and l.hurt(v) > 0 then
						l.cast(c, "E", v)
					end
				end)
				if i == 1 then
					once = l.hurt(v)
				else
					twice = l.hurt(v)
				end
				clean(l, c)
			end)
		end
		local spec = AbilityKit.get(def.abilities.E, "E")
		t.ok(once > 0 and twice > once, `{once} e {twice}`)
		t.ok(math.abs((twice - once) / once - spec.extraDamage / spec.damage) < 0.05, "um só")
	end)

	t.test("Devolução: vence bloqueio, qualquer golpe na preparação para, e chegar rápido bate mais, com limite", function()
		lab(function(l)
			local c, v = pair(l, false, 9)
			v.state.blocking = true
			v.root.CFrame = CFrame.lookAt(v.root.Position, c.root.Position)
			l.cast(c, "R", v)
			l.run(2)
			t.ok(l.hurt(v) > 10, "pegou")
		end)
		lab(function(l)
			local c, v = pair(l, false, 9)
			l.cast(c, "R", v)
			l.run(0.1)
			l.S.hit(v, c, { amount = 1, stun = 0, guardCost = 0, tick = true, source = "teste" })
			l.run(0.6)
			t.eq(l.hurt(v), 0, "parou na preparação")
		end)
		t.eq(Rules.rush(16, 85), 0, "andando não conta")
		t.eq(Rules.rush(500, 85), 1, "tem teto")
		t.eq(Rules.rush(0 / 0, 85), 0, "número inválido")
		t.ok(Rules.rush(50, 85) > 0.3 and Rules.rush(50, 85) < 0.7, "no meio")
	end)

	t.test("Sangue quente: enche acertando, não apanhando; errar e parar esvaziam; cheio, vence o bloqueio sem dar mais dano", function()
		local m, M = Passives.new(), Passives.MOMENTUM
		Passives.struck("momentum", m, {}, 0)
		t.eq(m.momentum, 0, "apanhar não enche")
		for i = 1, 20 do
			Passives.landed("momentum", m, i * 0.1)
		end
		t.eq(m.momentum, 1, "tem teto")
		Passives.rest("momentum", m, 2 + M.rest - 0.1, 1)
		t.eq(m.momentum, 1, "ainda quente")
		Passives.rest("momentum", m, 2 + M.rest + 0.1, 1)
		t.ok(m.momentum < 1 and m.momentum > 0.7, "esfria")
		t.eq(Passives.spend("momentum", m), false, "só cheia")
		Passives.missed("momentum", m)
		t.ok(m.momentum < 0.6, "errar custa")
		t.eq(Passives.outgoing("momentum", m, 0), 1, "sem dano a mais")
		local plain, full = 0, 0
		for i = 1, 2 do
			lab(function(l)
				local c, v = pair(l, false, 6)
				local near = l.body("Ember", Vector3.new(4, 0, -7))
				if i == 2 then
					c.memo.momentum, c.memo.landedAt = 1, l.clock
					v.state.blocking = true
					v.root.CFrame = CFrame.lookAt(v.root.Position, c.root.Position)
				end
				l.cast(c, "Q", v)
				l.run(1.4)
				if i == 1 then
					plain = l.hurt(v)
					t.ok((c.character:GetAttribute("Momentum") or 0) > 0, "a barra aparece")
				else
					full = l.hurt(v)
					t.ok((c.character:GetAttribute("Momentum") or 0) < 0.4, "gastou a barra")
					t.ok(near.b.last ~= nil, "empurra quem está perto")
				end
			end)
		end
		t.ok(plain > 0 and full > 0 and full <= plain + 0.5, `dano {plain} e {full}`)
	end)

	t.test("combo próprio no chão, e quem está no ar usa o combo do ar", function()
		t.eq(Poses.style(ID).idle, "unb_parado", "parado do jeito dele")
		lab(function(l)
			local c, v = pair(l, false, 5)
			l.combo(c, v, false)
			t.ok(l.hurt(v) > 28, `dano {math.floor(l.hurt(v))}`)
			t.ok((c.character:GetAttribute("Momentum") or 0) >= 0.45, "quatro golpes, meia barra")
		end)
	end)

	t.test("animações: sem pulos, todas ligadas a um golpe", function()
		local used = {}
		for _, map in { Poses.ABILITY, Poses.CHANNEL, Poses.STYLE[ID] } :: { any } do
			for _, id in map do
				used[id] = true
			end
		end
		for _, id in { "unb_soco1", "unb_gancho", "unb_ombro", "unb_voador" } do
			used[id] = true
		end
		for id, c in UnbreakableClips do
			t.ok(used[id], `{id}: ninguém usa`)
			local before = nil
			for f = 0, c.len do
				local p = ClipPlayer.sample(id, f)
				if before then
					for _, part in { "T", "RA", "LA", "RL", "LL" } do
						local a, b = before[part], p[part]
						local jump = (a.Position - b.Position).Magnitude
						local _, turn = (a:Inverse() * b):ToAxisAngle()
						t.ok(jump < 1.05, `{id} quadro {f} {part}: {math.floor(jump * 100) / 100} studs`)
						t.ok(math.abs(turn) < math.rad(56), `{id} quadro {f} {part}: {math.floor(math.deg(math.abs(turn)))} graus`)
					end
				end
				before = p
			end
		end
	end)

	t.test("agarrou, agora arrasta: a pegada dá lugar ao trecho seguinte do golpe", function()
		local RigAnimator = t.fresh(Shared.Combat.RigAnimator)
		local rig = t.fresh(Shared.Character.CharacterBuilder).rig(ID)
		rig.Parent = workspace
		local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
		root.Anchored = true
		root.CFrame = CFrame.new(AT)
		local ok, err = pcall(function()
			t.ok(RigAnimator.track(rig), "rig animado")
			local state = RigAnimator.tracked()[rig]
			local clock = os.clock()
			local function step(n: number)
				for _ = 1, n do
					clock += 1 / 60
					RigAnimator.step(1 / 60, root.Position, clock)
				end
			end
			rig:SetAttribute("Channel", "Express")
			RigAnimator.play(rig, Poses.ability("ExpressReach"), 0.233, 0.3, clock)
			step(14)
			t.ok(string.find(state.top, "action", 1, true) ~= nil, `abre os braços ({state.top})`)
			rig:SetAttribute("Channel", "Drag")
			step(2)
			t.eq(state.top, "channelDrag", "arrasta")
			RigAnimator.play(rig, Poses.ability("ExpressUp"), 0.233, 0.3, clock)
			step(2)
			t.ok(string.find(state.top, "action", 1, true) ~= nil, `devolve ({state.top})`)
		end)
		RigAnimator.untrack(rig)
		rig:Destroy()
		if not ok then
			error(err, 0)
		end
	end)

	t.test("quem é segurado: nunca entra no chão nem dá pulos", function()
		for _, id in { "scrape", "yank", "spin", "spin_down", "clinch", "hurl", "collar" } do
			local low = id == "scrape" or id == "yank" or id == "spin"
			local before = nil
			for i = 0, math.ceil(GrabPaths.seconds(id) * 60) do
				local cf = GrabPaths.at(id, i / 60)
				if low then
					t.ok(cf.Y > -2.6, `{id}: {math.floor(cf.Y * 10) / 10}`)
				end
				if before then
					t.ok((cf.Position - before.Position).Magnitude < 2, `{id} quadro {i}: {math.floor((cf.Position - before.Position).Magnitude * 10) / 10} studs`)
				end
				before = cf
			end
		end
	end)

	t.test("curva e virada: nunca viram mais do que podem", function()
		local dir = Vector3.zAxis
		t.ok(math.abs(math.deg(math.acos(Rules.turn(dir, Vector3.xAxis, 10):Dot(dir))) - 10) < 0.1, "10 graus")
		t.ok((Rules.turn(dir, Vector3.xAxis, 120) - Vector3.xAxis).Magnitude < 1e-3, "chega")
		t.ok(math.abs(Rules.turn(dir, -dir, 10).Magnitude - 1) < 1e-3, "atrás: escolhe um lado")
		t.ok(Rules.curve(dir, 1, 0).Y > 0.4 and Rules.curve(dir, 1, 1).Y < -0.2, "sobe e desce")
	end)

	t.test("no jogador: os controles conhecem os golpes, a barra tem lugar na tela", function()
		local C = StarterPlayer.StarterPlayerScripts.Controllers
		local channel, hud = (C.ChannelController :: any).Source, (C.HudController :: any).Source
		for _, a in def.abilities do
			t.ok(string.find(channel, `{a.kind} = true`, 1, true) ~= nil, a.kind)
			t.ok(utf8.len(a.text) <= 120, `{a.id}: texto com {utf8.len(a.text)}`)
		end
		t.ok(utf8.len(def.passive.text) <= 120, `passiva com {utf8.len(def.passive.text)}`)
		t.ok(string.find(hud, 'GetAttribute("Momentum")', 1, true) ~= nil, "barra")
	end)
end

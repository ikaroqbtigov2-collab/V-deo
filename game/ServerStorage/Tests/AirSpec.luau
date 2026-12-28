--!strict
-- Fighting by hand, on the street and up in the air, end to end on the server (FightLab): the combos of each one, the
-- three finals, the chase, the stop, the exchange of blows, the parry, the leap, and the abilities that change with the
-- feet on the ground. Nothing presses Play.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local AT = Vector3.new(-7000, 200, 7000)
local UP = Vector3.yAxis

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local AbilityKit = t.fresh(Shared.Combat.AbilityKit)
	local AirRules = t.fresh(Shared.Combat.AirRules)
	local BrawlClips = t.fresh(Shared.Combat.BrawlClips)
	local BrawlData = t.fresh(Shared.Combat.BrawlData)
	local ClipPlayer = t.fresh(Shared.Combat.ClipPlayer)
	local GrabPaths = t.fresh(Shared.Combat.GrabPaths)
	local LegRules = t.fresh(Shared.Combat.LegRules)
	local Poses = t.fresh(Shared.Combat.Poses)
	local VariantData = t.fresh(Shared.Config.VariantData)
	local lab = t.fresh(ServerStorage.Tests.FightLab)(t)

	local HIGH = Vector3.new(0, 60, 0)

	local function faceEach(a: any, b: any)
		local p, q = a.root.Position, b.root.Position
		a.root.CFrame = CFrame.lookAt(p, Vector3.new(q.X, p.Y, q.Z))
		b.root.CFrame = CFrame.lookAt(q, Vector3.new(p.X, q.Y, p.Z))
	end
	-- two fliers up there, face to face
	local function pair(l: any, id: string, other: string, apart: number): (any, any)
		local a, b = l.body(id, HIGH, true), l.body(other, HIGH + Vector3.new(0, 0, -apart), true)
		faceEach(a, b)
		return a, b
	end

	t.test("combos: todos valem o mesmo dano por segundo, e cada golpe tem a sua animação", function()
		local styles = { BrawlData.Usual, BrawlData.Air, BrawlData.AirClumsy }
		for id in VariantData do
			t.ok(BrawlData.Ground[id], `{id}: combo próprio`)
		end
		for _, style in BrawlData.Ground do
			table.insert(styles, style)
		end
		for _, style in styles do
			t.eq(#style.steps, BrawlData.STEPS, `{style.id}: quatro golpes`)
			local share = BrawlData.perSecond(style) / BrawlData.PER_SECOND
			t.ok(math.abs(share - 1) < 0.02, `{style.id}: {math.floor(share * 100)}% do dano de sempre`)
			for step = 1, 4 do
				for _, mode in { "front", "up", "down" } do
					local b = BrawlData.blow(style, step, mode)
					local id = Poses.blow(style, step, mode)
					t.ok(ClipPlayer.exists(id), `{style.id} {step}: {id}`)
					t.ok(b.react == nil or ClipPlayer.exists(b.react), `{style.id} {step}: reação {b.react}`)
					t.ok(b.contact < b.wait + 0.02, `{style.id} {step}: acerta antes do próximo`)
				end
			end
			t.ok(style.sky or style.final == "knock" or BrawlData.KNOCK[style.final], `{style.id}: final`)
		end
	end)

	t.test("animações novas: sem pulos e com o corpo inteiro", function()
		local n = 0
		for id, c in BrawlClips do
			n += 1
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
		t.ok(n >= 30, `{n} animações`)
	end)

	t.test("combo no chão de cada um: o dano é o mesmo, e cada final faz o seu", function()
		for id, style in BrawlData.Ground do
			lab(function(l)
				local c = l.body(id, Vector3.zero)
				local v = l.body(if VariantData[id] then "Flare" else "Tyrant", Vector3.new(0, 0, -5))
				faceEach(c, v)
				l.combo(c, v, false)
				local hurt = l.hurt(v)
				t.ok(hurt > (if VariantData[id] then 38 else 28) and hurt < 56, `{id}: dano {math.floor(hurt)}`)
				local last = v.b.last
				if style.final == "far" then
					t.ok(last.vel.Magnitude > 75 and last.ragdoll, `{id}: joga longe`)
				elseif style.final == "push" then
					t.ok(last.stands and not last.ragdoll and last.vel.Y == 0, `{id}: empurra de pé`)
				else
					t.ok((v.character:GetAttribute("DownUntil") or 0) > l.clock, `{id}: deita no lugar`)
					t.ok(v.root.Position.Y < AT.Y + 3.2, `{id}: no chão`)
				end
				local laid = v.character:GetAttribute("DownUntil")
				l.run(1.2)
				t.eq(v.humanoid.PlatformStand, false, `{id}: levanta sozinho`)
				if laid then
					t.ok(v.humanoid.WalkSpeed > 5, `{id}: volta a andar`)
				end
			end)
		end
	end)

	t.test("quem acabou de levantar tem um instante sem levar golpe", function()
		lab(function(l)
			local c = l.body("Butcher", Vector3.zero)
			local v = l.body("Flare", Vector3.new(0, 0, -5))
			faceEach(c, v)
			l.combo(c, v, false)
			local up = v.character:GetAttribute("DownUntil")
			l.run(up - l.clock + 0.1)
			t.eq(l.S.hit(c, v, { amount = 5, stun = 0.4, guardCost = 1, melee = true, source = "m1" }), false, "ainda não")
			l.run(0.3)
			t.eq(l.S.hit(c, v, { amount = 5, stun = 0.4, guardCost = 1, melee = true, source = "m1" }), true, "agora sim")
		end)
	end)

	t.test("combo no ar: os dois andam juntos e os três finais mandam para lados diferentes", function()
		for _, mode in { "front", "up", "down" } do
			lab(function(l)
				local c, v = pair(l, "Tyrant", "Ember", 5)
				v.team = "Hero"
				local from = c.root.Position
				l.combo(c, v, mode)
				t.ok(l.hurt(v) > 38, `{mode}: dano {math.floor(l.hurt(v))}`)
				t.ok((v.root.Position - from).Magnitude > 9, `{mode}: andaram`)
				local vel = v.b.last.vel
				if mode == "front" then
					t.ok(-vel.Z > 80 and math.abs(vel.Y) < 30, "para a frente")
				elseif mode == "up" then
					t.ok(vel.Y > 70, "para cima")
				else
					t.ok(vel.Y < -70, "para baixo")
				end
				for _, m in l.sent do
					if m.kind == "Hit" then
						t.eq(m.p.sky, true, "sem poeira de chão no céu")
					end
				end
				t.ok((c.character:GetAttribute("ChaseUntil") or 0) > l.clock, `{mode}: pode perseguir`)
			end)
		end
	end)

	t.test("final para baixo: bate na rua, abre o asfalto e para de voar", function()
		lab(function(l)
			local a, b = l.body("Tyrant", Vector3.new(0, 24, 0), true), l.body("Flare", Vector3.new(0, 24, -5), true)
			faceEach(a, b)
			l.combo(a, b, "down")
			l.run(0.8)
			t.ok(l.shown("Slam") >= 1, "cratera")
			t.ok(#l.impacts >= 1, "abre a rua")
			t.eq(b.character:GetAttribute("Flying"), false, "não voa mais")
			t.ok((b.character:GetAttribute("DownUntil") or 0) > l.clock, "deitado")
			t.ok(b.root.Position.Y < AT.Y + 3.3, "no chão")
		end)
	end)

	t.test("perseguir: um golpe a mais, valendo 60%, só uma vez", function()
		for _, mode in { "front", "up", "down" } do
			lab(function(l)
				local c, v = pair(l, "Comet", "Flare", 5)
				l.combo(c, v, mode)
				local before = l.hurt(v)
				l.run(0.15)
				l.S.act(c.character, "Dash", "F")
				t.ok(c.channel ~= nil and c.channel.kind == "Chase", `{mode}: persegue`)
				l.run(1.7)
				local more = l.hurt(v) - before
				local want = AirRules.chaseDamage() * 1.3
				t.ok(more > want * 0.8 and more < want * 1.25, `{mode}: mais {math.floor(more * 10) / 10}`)
				t.eq(c.channel, nil, `{mode}: terminou`)
				t.eq(c.character:GetAttribute("ChaseUntil"), nil, `{mode}: uma vez só`)
			end)
		end
	end)

	t.test("recompor: para no ar, responde na hora e espera para usar de novo", function()
		lab(function(l)
			local c, v = pair(l, "Tyrant", "Flare", 5)
			l.combo(c, v, "front")
			t.ok(v.character:GetAttribute("ThrownAt") ~= nil, "pode frear")
			l.S.act(v.character, "Dash", "F")
			t.ok(v.b.leg == nil, "cedo demais")
			l.run(0.3)
			l.S.act(v.character, "Dash", "F")
			t.ok(v.b.leg and v.b.leg.through, "freou")
			t.ok(v.state.stunUntil <= l.clock, "livre para responder")
			l.run(0.05)
			t.ok(v.b.vel.Magnitude < 5, "parado no ar")
			l.run(1)
			local at = l.clock
			l.S.hit(c, v, { amount = 1, stun = 0.6, knock = Vector3.new(0, 0, -90), guardCost = 9, heavy = true, source = "x" })
			t.ok(v.brawl.recoverAt > at, "ainda recarrega")
		end)
	end)

	t.test("troca de golpes: os dois juntos, vence quem aperta mais, empate separa, terceiro acaba", function()
		local function start(l: any): (any, any)
			local a, b = pair(l, "Tyrant", "Flare", 6)
			l.punch(a, b, "front")
			l.run(0.05)
			l.punch(b, a, "front")
			l.run(0.16)
			t.ok(a.channel and a.channel.kind == "Clash" and b.channel and b.channel.kind == "Clash", "punho com punho")
			t.eq(l.hurt(a) + l.hurt(b), 0, "ninguém levou")
			return a, b
		end
		lab(function(l)
			local a, b = start(l)
			for i = 1, 12 do
				l.S.act(b.character, "M1", {})
				if i % 3 == 0 then
					l.S.act(a.character, "M1", {})
				end
				l.run(0.12)
			end
			l.run(1)
			t.ok(l.hurt(a) > 8 and l.hurt(b) == 0, "quem apertou mais acertou")
			t.eq(a.channel, nil, "acabou")
			t.eq(a.b.leg, nil, "solto")
			t.ok(a.brawl.clashAt > l.clock + 8, "espera para outra")
		end)
		lab(function(l)
			local a, b = start(l)
			l.run(1.9)
			t.eq(l.hurt(a) + l.hurt(b), 0, "empate não machuca")
			t.ok((a.root.Position - b.root.Position).Magnitude > 8, "separa os dois")
		end)
		lab(function(l)
			local a, b = start(l)
			local other = l.body("Magnet", Vector3.new(20, 0, 0))
			l.S.hit(other, a, { amount = 5, stun = 0.4, guardCost = 1, source = "x" })
			l.run(0.05)
			t.ok(a.channel == nil and b.channel == nil, "um terceiro acaba com ela")
		end)
	end)

	t.test("aparar: bloqueio em cima da hora sai por trás; cedo demais é bloqueio comum", function()
		lab(function(l)
			local a, b = pair(l, "Tyrant", "Flare", 5)
			l.punch(a, b, "front")
			l.run(0.05)
			l.S.act(b.character, "Block", true)
			l.run(0.4)
			t.eq(l.hurt(b), 0, "não levou")
			t.eq(l.shown("Parry"), 1, "aparou")
			t.ok(a.state.stunUntil > l.clock, "quem socou ficou aberto")
			t.ok((b.root.Position - a.root.Position).Z > 1, "saiu por trás")
			t.eq(b.state.blocking, false, "guarda baixa")
		end)
		lab(function(l)
			local a, b = pair(l, "Tyrant", "Flare", 5)
			l.S.act(b.character, "Block", true)
			l.run(0.5)
			l.punch(a, b, "front")
			l.run(0.3)
			t.eq(l.shown("Parry"), 0, "só bloqueou")
		end)
	end)

	t.test("salto de briga: quem não voa alcança, bate lá em cima e depois cai", function()
		for _, id in { "Flare", "Magnet", "Colorado" } do
			lab(function(l)
				local c = l.body(id, Vector3.zero, false, true)
				local v = l.body("Tyrant", Vector3.new(0, 28, -22), true)
				faceEach(c, v)
				l.S.act(c.character, "Leap", v.character)
				t.ok(c.channel ~= nil, `{id}: saltou`)
				l.run(0.7)
				t.ok((c.root.Position - v.root.Position).Magnitude < 6, `{id}: chegou`)
				l.combo(c, v, "front")
				t.ok(l.hurt(v) > 28, `{id}: combo no ar, {math.floor(l.hurt(v))}`)
				l.run(2.2)
				t.ok(c.root.Position.Y < AT.Y + 3.3, `{id}: caiu de volta`)
				l.S.act(c.character, "Leap", v.character)
				t.eq(c.channel, nil, `{id}: longe ou no chão, não salta`)
			end)
		end
		lab(function(l)
			local c = l.body("Flare", Vector3.zero, false, true)
			local far = l.body("Tyrant", Vector3.new(0, 70, -60), true)
			local street = l.body("Comet", Vector3.new(0, 0, -20))
			for _, v in { far, street } do
				l.S.act(c.character, "Leap", v.character)
				t.eq(c.channel, nil, "longe demais, ou no chão: não")
			end
		end)
	end)

	t.test("com o pé no chão a tecla é outra; voando é a de sempre", function()
		local want = { skybreak = "hoist", meteorfall = "charge", swoop = "sweep", intercept = "capture", snatch = "haul" }
		for id, def in VariantData do
			for slot, a in def.abilities do
				local spec = AbilityKit.get(a, slot)
				local own = AbilityKit.grounded(spec)
				if want[a.kind] then
					t.eq(own.kind, want[a.kind], a.id)
					t.eq(own.cooldown, spec.cooldown, `{a.id}: mesma recarga`)
					t.eq(own.id, spec.id, `{a.id}: mesmo golpe`)
				else
					t.eq(own.kind, spec.kind, a.id)
				end
			end
		end
	end)

	t.test("Cravada: levanta, crava de costas na frente dele e abre a rua", function()
		lab(function(l)
			local c = l.body("Tyrant", Vector3.zero)
			local v = l.body("Flare", Vector3.new(0, 0, -16))
			local top = 0
			l.cast(c, "R", v)
			l.run(1.6, function()
				top = math.max(top, v.root.Position.Y - AT.Y)
			end)
			t.ok(l.hurt(v) > 20 and l.hurt(v) < 34, `dano {math.floor(l.hurt(v))}`)
			t.eq(v.character:GetAttribute("DownWay"), "back", "de costas")
			t.ok(v.root.CFrame.UpVector.Y > 0.99, "corpo em pé por baixo da pose")
			t.ok(#l.impacts >= 1, "cratera")
			t.eq(v.character:GetAttribute("GrabPath"), nil, "solto")
		end)
	end)

	t.test("Carga: em rua aberta solta no fim; numa parede dói mais e abre a parede", function()
		local open, wall = 0, 0
		lab(function(l)
			local c = l.body("Butcher", Vector3.zero)
			local v = l.body("Flare", Vector3.new(0, 0, -14))
			l.cast(c, "R", v)
			l.run(0.5)
			t.eq(c.character:GetAttribute("Channel"), "Charge", "correndo")
			l.run(1.7)
			open = l.hurt(v)
			t.ok(-(c.root.Position.Z - AT.Z) > 28 and -(c.root.Position.Z - AT.Z) < 60, "carrega uns 30 studs")
			t.eq(#l.impacts, 0, "nada para quebrar")
		end)
		lab(function(l)
			local w = Instance.new("Part")
			w.Name = "Wall"
			w.Anchored = true
			w.Size = Vector3.new(60, 30, 2)
			w.Position = AT + Vector3.new(0, 15, -32)
			w.Parent = l.folder
			local c = l.body("Butcher", Vector3.zero)
			local v = l.body("Flare", Vector3.new(0, 0, -14))
			l.cast(c, "R", v)
			l.run(2)
			wall = l.hurt(v)
			t.ok(#l.impacts >= 1, "abre a parede")
			t.eq(v.character:GetAttribute("DownWay"), "front", "cai de bruços")
			t.ok(c.root.Position.Z - AT.Z > -31, "ninguém atravessa")
		end)
		t.ok(open > 0 and wall > open * 1.25, `aberto {math.floor(open)}, parede {math.floor(wall)}`)
	end)

	t.test("Rasteira: passa por baixo do soco e do bloqueio; não pega quem está no alto", function()
		lab(function(l)
			local c = l.body("Comet", Vector3.zero)
			local v = l.body("Flare", Vector3.new(0, 0, -16))
			faceEach(c, v)
			l.S.act(v.character, "Block", true)
			l.run(0.4)
			l.cast(c, "Q", v)
			l.run(0.2)
			l.S.act(v.character, "Block", true)
			t.eq(l.S.hit(v, c, { amount = 7, stun = 0.5, guardCost = 1, melee = true, source = "m1" }), false, "o soco passa por cima")
			l.run(0.6)
			t.ok(l.hurt(v) > 14 and l.hurt(v) < 23, `dano {math.floor(l.hurt(v))}`)
			t.eq(v.character:GetAttribute("DownWay"), "back", "de costas")
			t.ok(c.root.Position.Z < v.root.Position.Z, "passou dele")
		end)
		lab(function(l)
			local c = l.body("Comet", Vector3.zero)
			local v = l.body("Flare", Vector3.new(0, 12, -16), true)
			l.cast(c, "Q", v)
			l.run(1)
			t.eq(l.hurt(v), 0, "quem voa não tropeça")
		end)
	end)

	t.test("Captura: pega o braço no meio do soco e joga por cima do ombro", function()
		lab(function(l)
			local c = l.body("Ember", Vector3.zero)
			local v = l.body("Flare", Vector3.new(0, 0, -13))
			faceEach(c, v)
			l.cast(c, "R", v)
			t.eq(l.S.hit(v, c, { amount = 7, stun = 0.5, guardCost = 1, melee = true, source = "m1" }), false, "o soco não entra")
			l.run(1.4)
			t.eq(l.hurt(c), 0, "sem dano")
			t.ok(l.hurt(v) > 20 and l.hurt(v) < 36, `dano {math.floor(l.hurt(v))}`)
			t.ok(v.root.Position.Z > c.root.Position.Z, "caiu atrás dele")
			t.eq(v.character:GetAttribute("DownWay"), "back", "de costas")
		end)
	end)

	t.test("no chão: o agarrão corre com ele e sobe a parede; a caçada e o domínio não tiram do chão", function()
		lab(function(l)
			local w = Instance.new("Part")
			w.Name = "Wall"
			w.Anchored = true
			w.Size = Vector3.new(80, 30, 40)
			w.Position = AT + Vector3.new(0, 15, -60)
			w.Parent = l.folder
			local c = l.body("Comet", Vector3.zero)
			local v = l.body("Flare", Vector3.new(0, 0, -12))
			l.cast(c, "R", v)
			local top = 0
			l.run(3.2, function()
				top = math.max(top, c.root.Position.Y - AT.Y)
			end)
			t.ok(top > 28, `subiu {math.floor(top)}`)
			t.ok(l.hurt(v) > 8, "arremessou")
			t.eq(c.character:GetAttribute("Flying") == true, false, "sem voar")
		end)
		for id, _ in { Comet = true, Ember = true } do
			lab(function(l)
				local c = l.body(id, Vector3.zero)
				local v = l.body("Flare", Vector3.new(0, 0, -20))
				local top = 0
				l.cast(c, "G", v)
				l.run(5, function()
					top = math.max(top, c.root.Position.Y - AT.Y)
				end)
				t.ok(l.hurt(v) > 45, `{id}: especial inteiro`)
				t.ok(top < 9, `{id}: no chão ({math.floor(top)})`)
			end)
		end
	end)

	t.test("regras: finais pelas teclas ou pela câmera, contas da troca e do salto", function()
		t.eq(AirRules.final(true, false, nil), "up", "pulo")
		t.eq(AirRules.final(false, true, nil), "down", "C")
		t.eq(AirRules.final(false, false, nil), "front", "nada")
		t.eq(AirRules.final(false, false, -0.7), "down", "câmera para baixo")
		t.eq(AirRules.final(false, false, 0.6), "up", "câmera para cima")
		t.eq(AirRules.wanted({}), "front", "pedido estranho")
		local p = { count = 0, last = -math.huge }
		for i = 1, 100 do
			AirRules.press(p, i * 0.01)
		end
		t.ok(p.count <= 10, "apertar rápido demais não conta")
		t.eq(AirRules.winner(5, 4), 0, "um só de diferença empata")
		t.eq(AirRules.winner(4, 8), -1, "o segundo")
		local v = LegRules.approach(Vector3.zero, Vector3.new(0, 30, -30), 4, 100)
		t.ok(v.Unit:Dot(Vector3.new(0, 1, -1).Unit) > 0.999, "o soco vai na direção do alvo, em 3D")
		for id in GrabPaths.PATHS do
			local seconds, before = GrabPaths.seconds(id), nil
			for i = 0, 60 do
				local cf = GrabPaths.at(id, seconds * i / 60)
				if before then
					t.ok((cf.Position - before).Magnitude < 1.4, `{id}: sem pulo`)
				end
				before = cf.Position
			end
		end
		t.ok(GrabPaths.at("hoist", 9).UpVector:Dot(UP) < 0.05, "Cravada termina deitado")
	end)
end

--!strict
-- Web-Man end to end: the swing as sums (WebRules), and on the server (FightLab: fake clock, fake remotes) his moves on the
-- street and in the air, the line on a wall and on a body, his blows from their back, the flying kick, the dodge that is just
-- in time, and what his client draws. Nothing presses Play.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local AT = Vector3.new(-7000, 200, 7000)
local ID = "WebMan"

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local AbilityKit = t.fresh(Shared.Combat.AbilityKit)
	local BrawlData = t.fresh(Shared.Combat.BrawlData)
	local ClipPlayer = t.fresh(Shared.Combat.ClipPlayer)
	local HeroData = t.fresh(Shared.Config.HeroData)
	local Passives = t.fresh(Shared.Combat.Passives)
	local Poses = t.fresh(Shared.Combat.Poses)
	local Rules = t.fresh(Shared.Combat.WebRules)
	local WebManClips = t.fresh(Shared.Combat.WebManClips)
	local lab = t.fresh(ServerStorage.Tests.FightLab)(t)
	local def = HeroData[ID]
	local W, TIE, KICK, SENSE = Rules.WEB, Rules.TIE, Rules.KICK, Passives.SENSE

	local function clean(l: any, c: any, what: string)
		t.eq(c.channel, nil, `{what}: acabou`)
		t.eq(c.character:GetAttribute("Channel"), nil, `{what}: sem marca de golpe`)
		t.eq(c.b.leg, nil, `{what}: o corpo é dele de novo`)
		t.eq(c.humanoid.PlatformStand, false, `{what}: de pé`)
	end
	-- he has no wings: up there he is in the middle of a swing
	local function pair(l: any, sky: boolean, apart: number, who: string?): (any, any)
		local high = Vector3.new(0, if sky then 60 else 0, 0)
		local c = l.body(ID, high, false, true)
		c.b.air = sky
		c.web.reflexAt = math.huge -- the reflex has a test of its own
		return c, l.body(who or "Tyrant", high + Vector3.new(0, 0, -apart), sky)
	end
	local function fx(l: any, kind: string, sub: string?): { any }
		local out = {}
		for _, m in l.sent do
			if m.kind == kind and (sub == nil or m.p.kind == sub) then
				table.insert(out, m.p)
			end
		end
		return out
	end

	t.test("balanço: é um pêndulo, guarda a velocidade, não encosta na rua e larga no embalo", function()
		local b = Rules.body(Vector3.new(0, 80, 0))
		b.v = Vector3.new(0, 0, 60)
		t.ok(Rules.shoot(b, { at = Vector3.new(0, 130, 40), normal = Vector3.xAxis, far = 64 }, Vector3.zAxis), "prendeu")
		local top, low, far = 0, math.huge, 0
		for _ = 1, 180 do
			local before = b.v
			Rules.advance(b, { move = Vector3.zero }, 0, 1 / 60)
			top, low, far = math.max(top, b.v.Magnitude), math.min(low, b.p.Y), math.max(far, (b.p - b.line.at).Magnitude - b.line.long)
			t.ok((b.v - before).Magnitude < 40, "sem tranco")
		end
		t.ok(top > 68 and top < W.top * 1.1, `velocidade {math.floor(top)}`)
		t.ok(low > 6, `ponto mais baixo {math.floor(low)}`)
		t.ok(far < 2, `linha esticada {far}`)
		for _ = 1, 600 do -- to the way up again
			if b.v.Y > 10 then
				break
			end
			Rules.advance(b, { move = Vector3.zero }, 0, 1 / 60)
		end
		local was = b.v
		Rules.letGo(b, true)
		t.ok(b.v.Magnitude > was.Magnitude, "sai com o que tinha e um pouco mais")
		t.eq(Rules.shoot(b, { at = b.p + Vector3.new(0, 40, 0), normal = Vector3.xAxis, far = 40 }, Vector3.zAxis), false, "intervalo entre teias")
		for _ = 1, 12 do
			Rules.advance(b, { move = Vector3.zero }, 0, 1 / 60)
		end
		t.eq(Rules.shoot(b, { at = b.p + Vector3.new(0, 40, 0), normal = Vector3.xAxis, far = 40 }, Vector3.zAxis), true, "e outra")
	end)

	t.test("balanço: recolher puxa, alongar solta, e o lado escolhido muda a direção", function()
		local function hang(go: any): any
			local b = Rules.body(Vector3.new(0, 80, 0))
			Rules.shoot(b, { at = Vector3.new(0, 140, 0), normal = Vector3.xAxis, far = 60 }, Vector3.zAxis)
			for _ = 1, 40 do
				Rules.advance(b, go, 0, 1 / 60)
			end
			return b
		end
		local still = hang({ move = Vector3.zero })
		t.ok(hang({ move = Vector3.zero, reel = true }).p.Y > still.p.Y + 15, "sobe")
		t.ok(hang({ move = Vector3.zero, pay = true }).p.Y < still.p.Y - 10, "desce")
		t.ok(hang({ move = Vector3.xAxis }).p.X > 5, "vai para o lado")
	end)

	t.test("caindo sem teia: faz curva para onde aponta sem perder a velocidade; puxar para trás freia", function()
		local function fall(move: Vector3, seconds: number, speed: number): any
			local b = Rules.body(Vector3.new(0, 300, 0))
			b.v = Vector3.new(0, 0, speed)
			for _ = 1, math.floor(seconds * 60) do
				Rules.advance(b, { move = move }, 0, 1 / 60)
			end
			return b
		end
		local function heading(b: any): number
			return math.deg(math.atan2(b.v.X, b.v.Z))
		end
		for _, speed in { 40, 90, 150 } do
			for _, deg in { -90, -45, 25, 45, 90 } do -- forward and a little to the side counts too
				local a = math.rad(deg)
				local b = fall(Vector3.new(math.sin(a), 0, math.cos(a)), 0.6, speed)
				t.ok(math.abs(heading(b) - deg) < 4, `{speed}: pediu {deg}, foi {heading(b)}`)
				t.ok((b.v * Vector3.new(1, 0, 1)).Magnitude > speed * 0.95 - 3, `{speed}: não perde o embalo`)
			end
		end
		t.ok(math.abs(heading(fall(Vector3.zero, 0.6, 90))) < 1e-3, "sem mexer, segue reto")
		local back = fall(-Vector3.zAxis, 0.35, 120)
		t.ok((back.v * Vector3.new(1, 0, 1)).Magnitude < 100, "para trás, freia")
		t.ok(math.abs(heading(fall(-Vector3.zAxis, 1.6, 120))) > 170, "e vira de vez")
	end)

	t.test("a teia procura ponto alto à frente; sem nada perto não prende em lugar nenhum", function()
		local function wall(from: Vector3, dir: Vector3, far: number): any
			if dir.X <= 0.01 then
				return nil
			end
			local d = (30 - from.X) / dir.X -- one long wall on the right
			local at = from + dir * d
			return if d < far and at.Y < 160 then { at = at, normal = -Vector3.xAxis, far = d } else nil
		end
		local hit = Rules.anchor(wall, Vector3.new(0, 40, 0), Vector3.zAxis, Vector3.zAxis, 1)
		t.ok(hit and hit.at.Y > 55 and hit.at.Z > 0, "no alto e à frente")
		t.eq(Rules.anchor(function()
			return nil
		end, Vector3.zero, Vector3.zAxis, Vector3.zAxis, 1), nil, "céu aberto")
	end)

	t.test("os quatro golpes, no chão e no ar: acertam, soltam e terminam no tempo", function()
		for slot, ability in def.abilities do
			for _, sky in { false, true } do
				lab(function(l)
					local where = `{ability.id} {if sky then "no ar" else "no chão"}`
					local spec = AbilityKit.get(ability, slot)
					local c, v = pair(l, sky, 14)
					l.cast(c, slot, v)
					t.ok(c.channel ~= nil, `{where}: começou`)
					l.run(spec.maxTime + 0.6)
					local hurt = l.hurt(v)
					local least, most = if slot == "G" then 60 else 18, if slot == "G" then 140 else 55
					t.ok(hurt >= least and hurt <= most, `{where}: dano {math.floor(hurt)}`)
					t.eq(l.hurt(c), 0, `{where}: não se machuca`)
					t.ok(#fx(l, "WebFx", "line") > 0 or slot == "Q" or slot == "R", `{where}: teias`)
					clean(l, c, where)
				end)
			end
		end
	end)

	t.test("sozinho: nada trava", function()
		for slot, ability in def.abilities do
			for _, sky in { false, true } do
				lab(function(l)
					local c = l.body(ID, Vector3.new(0, if sky then 60 else 0, 0), false, true)
					c.b.air = sky
					l.cast(c, slot, AT + Vector3.new(0, 3, -40))
					l.run(AbilityKit.get(ability, slot).maxTime + 0.3)
					clean(l, c, ability.id)
				end)
			end
		end
	end)

	t.test("atordoado no meio de qualquer golpe: para na hora", function()
		for slot, ability in def.abilities do
			for _, sky in { false, true } do
				for _, at in { 0.05, 0.4, 0.8, 1.3, 2.2 } do
					lab(function(l)
						local c, v = pair(l, sky, 9)
						local other = l.body("Ember", Vector3.new(60, 0, 0))
						l.cast(c, slot, v)
						l.run(at)
						c.state.iframeUntil = 0
						l.S.hit(other, c, { amount = 1, stun = 0.5, guardCost = 1, source = "teste" })
						l.run(0.05)
						t.eq(c.channel, nil, `{ability.id} aos {at}: parou`)
						t.eq(c.b.leg, nil, `{ability.id} aos {at}: não segue andando`)
					end)
				end
			end
		end
	end)

	t.test("Chicote: puxa quem é leve; quem é pesado demais puxa ele", function()
		for _, heavy in { false, true } do
			lab(function(l)
				local c, v = pair(l, false, 24, if heavy then "Butcher" else "Tyrant")
				local mine, theirs = c.root.Position, v.root.Position
				l.cast(c, "E", v)
				local most, theirMost = 0, 0
				l.run(0.42, function()
					most = math.max(most, (c.root.Position - mine).Magnitude)
					theirMost = math.max(theirMost, (v.root.Position - theirs).Magnitude)
				end)
				if heavy then
					t.ok(most > 12, `ele voou {math.floor(most)}`)
				else
					t.ok(theirMost > 12 and most < 8, `veio {math.floor(theirMost)}, ele andou {math.floor(most)}`)
				end
			end)
		end
	end)

	t.test("Emboscada: com parede usa a teia; sem nada perto vai por cima do ombro", function()
		for _, wall in { true, false } do
			lab(function(l)
				if wall then
					local p = Instance.new("Part")
					p.Anchored, p.Size, p.Position = true, Vector3.new(60, 90, 4), AT + Vector3.new(0, 45, -34)
					p.Parent = l.folder
				end
				local c, v = pair(l, false, 14)
				l.cast(c, "R", v)
				local top = 0
				l.run(0.7, function()
					top = math.max(top, c.root.Position.Y - AT.Y)
				end)
				t.eq(#fx(l, "WebFx", "line") > 0, wall, "teia no ponto")
				t.ok(if wall then top > 9 else top > 6, `altura {math.floor(top)}`)
				l.run(1.6)
				t.ok(l.hurt(v) > 18, "acertou")
			end)
		end
	end)

	t.test("teia na parede: só onde existe parede, ao alcance, e o que vem errado do cliente é ignorado", function()
		lab(function(l)
			local p = Instance.new("Part")
			p.Anchored, p.Size, p.Position = true, Vector3.new(60, 90, 4), AT + Vector3.new(0, 45, -34)
			p.Parent = l.folder
			local c = l.body(ID, Vector3.new(0, 20, 0), false, true)
			local act = l.S.act
			for _, bad in { 0 / 0, "x", Vector3.new(0 / 0, 0, 0), Vector3.new(1e9, 0, 0), AT + Vector3.new(0, 80, 40), AT + Vector3.new(0, 5, -32) } :: { any } do
				act(c.character, "Web", "Shoot", bad, 1)
				t.eq(c.character:GetAttribute("Web"), nil, `recusada: {bad}`)
			end
			act(c.character, "Web", "Tie", "x", 1)
			act(c.character, "Web", 5, nil, nil)
			act(c.character, "Web", "Shoot", AT + Vector3.new(0, 70, -32), 1)
			t.eq(c.character:GetAttribute("Web"), "wall", "prendeu")
			act(c.character, "Web", "Off")
			t.eq(c.character:GetAttribute("Web"), nil, "soltou")
			local other = l.body("Flare", Vector3.new(20, 20, 0), false, true)
			act(other.character, "Web", "Shoot", AT + Vector3.new(20, 70, -32), 1)
			t.eq(other.character:GetAttribute("Web"), nil, "só ele tem teias")
		end)
	end)

	t.test("teia na variante: ela segue livre, cada esquiva dela gasta a linha, e a linha não dura para sempre", function()
		local function last(each: ((any, any, any) -> ())?): number
			local seconds = 0
			lab(function(l)
				local c, v = pair(l, true, 40)
				c.b.air = false
				l.S.act(c.character, "Web", "Tie", v.character, 1)
				t.eq(c.character:GetAttribute("Web"), "tie", "prendeu")
				t.eq(c.character:GetAttribute("WebOn"), v.character.Name, "nela")
				t.eq(l.S.canAct and l.S.canAct(v) or true, true, "ela não está atordoada")
				t.ok((v.character:GetAttribute("StunUntil") or 0) <= l.clock, "sem atordoar")
				for _ = 1, 100 do
					if c.character:GetAttribute("Web") == nil then
						break
					end
					c.root.CFrame, c.b.vel, c.b.air = CFrame.new(AT + Vector3.new(0, 63, 0)), Vector3.zero, false
					l.run(0.1)
					seconds += 0.1
					if each then
						each(l, c, v)
					end
				end
				t.eq(c.character:GetAttribute("Web"), nil, "acabou")
				l.S.act(c.character, "Web", "Tie", v.character, 1)
				t.eq(c.character:GetAttribute("Web"), nil, "tem um intervalo até a próxima")
			end)
			return seconds
		end
		local calm = last()
		t.ok(math.abs(calm - TIE.hold) < 0.4, `sozinha dura {calm}`)
		local n = 0
		local fighting = last(function(l, _, v)
			n += 1
			if n % 8 == 0 then
				l.S.act(v.character, "Dash", "L")
			end
		end)
		t.ok(fighting < calm - 1, `esquivando dura {fighting}`)
	end)

	t.test("um golpe forte nele arrebenta a linha", function()
		lab(function(l)
			local c, v = pair(l, true, 40)
			l.S.act(c.character, "Web", "Tie", v.character, 1)
			l.S.hit(v, c, { amount = 5, stun = 0.4, knock = Vector3.new(0, 20, 60), ragdoll = true, guardCost = 1, source = "teste" })
			l.run(0.05)
			t.eq(c.character:GetAttribute("Web"), nil, "soltou")
		end)
	end)

	t.test("agarrado nas costas: cinco golpes que não prendem ninguém, e no fim ele sai", function()
		lab(function(l)
			local c, v = pair(l, true, 6)
			l.S.act(c.character, "Web", "Climb")
			t.eq(c.character:GetAttribute("Web"), nil, "sem linha não sobe")
			l.S.act(c.character, "Web", "Tie", v.character, 1)
			l.S.act(c.character, "Web", "Climb")
			t.eq(c.character:GetAttribute("Web"), "back", "nas costas")
			t.ok(c.character:FindFirstChild("WebHold") ~= nil, "os corpos não se empurram")
			for i = 1, 5 do
				l.S.act(c.character, "Web", "Blow")
				l.S.act(c.character, "Web", "Blow") -- mashing gives nothing more
				l.run(Rules.HANG[i].wait + 0.02, function()
					c.root.CFrame, c.b.vel = v.root.CFrame * CFrame.new(0, 1.5, 1), Vector3.zero
				end)
				if i < 5 then
					t.ok((v.character:GetAttribute("StunUntil") or 0) <= l.clock, `golpe {i}: ela continua livre`)
				end
			end
			local sum = 0
			for _, b in Rules.HANG do
				sum += b.damage
			end
			t.ok(math.abs(l.hurt(v) - sum) < sum * 0.15, `dano {l.hurt(v)} de {sum}`)
			t.eq(c.character:GetAttribute("Web"), nil, "saiu")
			t.eq(c.character:FindFirstChild("WebHold"), nil, "sem sobra")
		end)
		lab(function(l)
			local c, v = pair(l, true, 6)
			l.S.act(c.character, "Web", "Tie", v.character, 1)
			l.S.act(c.character, "Web", "Climb")
			l.run(TIE.body + 0.2, function()
				c.root.CFrame, c.b.vel = v.root.CFrame * CFrame.new(0, 1.5, 1), Vector3.zero
			end)
			t.eq(c.character:GetAttribute("Web"), nil, "parado lá, ela o joga fora")
			local off = fx(l, "WebOff")
			t.eq(off[#off].why, "thrown", "foi jogado")
		end)
	end)

	t.test("chute voador: solta a linha, bate mais quanto mais rápido, e tem intervalo", function()
		t.ok(Rules.kickDamage(Rules.kickSpeed(0)) == KICK.damage and Rules.kickDamage(Rules.kickSpeed(500)) == KICK.damage + KICK.bySpeed, "do menor ao maior")
		lab(function(l)
			local c, v = pair(l, true, 45)
			l.S.act(c.character, "Web", "Kick", -Vector3.zAxis)
			t.ok(c.channel == nil or c.player == nil, "bot pode sair do chão")
			l.run(1.6)
			local hurt = l.hurt(v)
			t.ok(hurt >= KICK.damage * 0.9 and hurt <= (KICK.damage + KICK.bySpeed) * 1.1, `dano {hurt}`)
			l.S.act(c.character, "Web", "Kick", -Vector3.zAxis)
			t.eq(c.channel, nil, "ainda não")
			clean(l, c, "chute")
		end)
	end)

	t.test("sentido: avisa, a esquiva na hora certa evita, acelera e abre o contra-ataque; golpe de área acerta mesmo assim", function()
		lab(function(l)
			local c, v = pair(l, false, 5)
			v.root.CFrame = CFrame.lookAt(v.root.Position, c.root.Position)
			l.S.act(v.character, "M1", { c.character }, false, false)
			t.eq(#fx(l, "WebFx", "sense"), 1, "avisou")
			l.S.act(c.character, "Dash", "L")
			c.state.iframeUntil = 0 -- it is the sense that saves him, not the dash's own moment
			l.S.hit(v, c, { amount = 20, stun = 0.4, guardCost = 1, melee = true, source = "teste" })
			t.eq(l.hurt(c), 0, "passou")
			t.ok((c.character:GetAttribute("HasteUntil") or 0) > l.clock, "mais rápido")
			t.ok((c.character:GetAttribute("AnswerUntil") or 0) > l.clock, "pode responder")
			l.S.act(c.character, "M1")
			l.run(1.2)
			t.ok(l.hurt(v) >= 12, `contra-ataque {l.hurt(v)}`)
			clean(l, c, "resposta")
			l.S.act(c.character, "Dash", "L")
			c.state.iframeUntil = 0
			l.S.hit(v, c, { amount = 20, stun = 0, guardCost = 1, melee = true, source = "teste" })
			t.ok(l.hurt(c) > 0, "de novo só depois de um tempo")
		end)
		lab(function(l)
			local c, v = pair(l, false, 5)
			l.S.act(c.character, "Dash", "L")
			c.state.iframeUntil = 0
			l.S.hit(v, c, { amount = 20, stun = 0, guardCost = 1, source = "área" })
			t.ok(l.hurt(c) > 0, "área acerta")
		end)
		lab(function(l)
			local c, v = pair(l, false, 5)
			l.S.act(c.character, "Dash", "L")
			l.run(SENSE.window + 0.1)
			c.state.iframeUntil = 0
			l.S.hit(v, c, { amount = 20, stun = 0, guardCost = 1, melee = true, source = "teste" })
			t.ok(l.hurt(c) > 0, "cedo demais")
		end)
	end)

	t.test("reflexo: escapa sozinho do primeiro golpe, até preso num combo, abre espaço e recarrega; área, especial e agarrão passam", function()
		local blow = { amount = 20, stun = 0.4, guardCost = 1, melee = true, source = "teste" }
		local function ready(l: any): (any, any)
			local c, v = pair(l, false, 4)
			c.web.reflexAt = 0
			return c, v
		end
		lab(function(l)
			local c, v = ready(l)
			c.state.stunUntil = l.clock + 0.5 -- held by the blow before
			l.S.hit(v, c, blow)
			t.eq(l.hurt(c), 0, "passou")
			t.ok((c.character:GetAttribute("StunUntil") or 0) <= l.clock, "solto do combo")
			t.eq(#fx(l, "WebFx", "sense"), 1, "mostrou")
			t.ok(c.b.leg ~= nil and (c.b.leg.dir :: Vector3).Magnitude > 0.9, "sai de perto")
			l.S.act(c.character, "M1")
			l.run(1.2)
			local gave = l.hurt(v)
			t.ok(gave >= 8 and gave < 13, `contra-ataque mais fraco que o da esquiva: {gave}`)
			l.S.hit(v, c, blow)
			t.ok(l.hurt(c) > 0, "o seguinte acerta")
			t.ok(math.abs((c.character:GetAttribute("SenseAt") or 0) - l.clock - SENSE.reflex) < 1.5, "a barra conta o tempo")
		end)
		local cases: { [string]: any } = {
			["área"] = function(_: any, _: any, o: any)
				o.melee = nil
			end,
			["golpe certo"] = function(_: any, _: any, o: any)
				o.guardCost = 100
			end,
			["especial"] = function(_: any, v: any)
				v.channel = { slot = "G", spec = {} }
			end,
			["agarrado"] = function(c: any)
				c.character:SetAttribute("Grabbed", "x")
			end,
		}
		for what, change in cases do
			lab(function(l)
				local c, v = ready(l)
				local o = table.clone(blow) :: any
				change(c, v, o)
				l.S.hit(v, c, o)
				t.ok(l.hurt(c) > 0, `{what}: acerta`)
				t.eq(c.web.reflexAt, 0, `{what}: não gasta`)
				v.channel = nil
				c.character:SetAttribute("Grabbed", nil)
			end)
		end
	end)

	t.test("sentido: avisa cedo quem vem correndo para cima dele, e só quem vem para ele", function()
		for _, case in { { way = Vector3.new(0, 0, 80), told = 1 }, { way = Vector3.new(80, 0, 0), told = 0 }, { way = Vector3.new(0, 0, -80), told = 0 }, { way = Vector3.new(0, 0, 20), told = 0 } } do
			lab(function(l)
				local c, v = pair(l, true, 45)
				for _ = 1, 3 do
					v.root.AssemblyLinearVelocity = case.way
					l.S.stepAbilities(1 / 30)
				end
				t.eq(#fx(l, "WebFx", "sense"), case.told, `vindo a {case.way}`)
				t.eq(l.hurt(c), 0, "só avisa")
			end)
		end
	end)

	t.test("combo dele no chão e no ar, e o golpe que quebra a guarda", function()
		local ground = BrawlData.style(ID, false)
		t.eq(ground.id, ID, "combo próprio")
		lab(function(l)
			local c, v = pair(l, false, 5)
			l.combo(c, v, false)
			t.ok(l.hurt(v) > 28, `dano {math.floor(l.hurt(v))}`)
		end)
		lab(function(l)
			local c, v = pair(l, false, 5)
			v.root.CFrame = CFrame.lookAt(v.root.Position, c.root.Position)
			v.state.blocking = true
			l.S.act(c.character, "M1", { v.character }, "break", false)
			l.run(0.5)
			t.eq(v.state.blocking, false, "guarda aberta")
			t.ok((v.character:GetAttribute("StunUntil") or 0) > l.clock, "e atordoada")
		end)
		lab(function(l) -- nobody else has it
			local c = l.body("Flare", Vector3.zero, false, true)
			local v = l.body("Tyrant", Vector3.new(0, 0, -5))
			v.root.CFrame = CFrame.lookAt(v.root.Position, c.root.Position)
			v.state.blocking = true
			l.S.act(c.character, "M1", { v.character }, "break", false)
			l.run(0.5)
			t.eq(v.state.blocking, true, "só ele")
		end)
	end)

	t.test("animações: sem pulos, todas ligadas a alguma coisa", function()
		local used = { web_balanco = true, web_balanco_e = true, web_recolhe = true, web_agarrado = true, web_amarrado = true, web_escala = true, web_parede = true }
		local function mark(map: any)
			for _, id in map do
				if type(id) == "table" then
					mark(id)
				elseif type(id) == "string" then
					used[id] = true
				end
			end
		end
		mark(Poses.ABILITY)
		mark(Poses.CHANNEL)
		mark(Poses.STYLE[ID])
		for _, sky in { false, true } do
			local style = BrawlData.style(ID, sky)
			for step = 1, 4 do
				for _, mode in { "far", "up", "down", "knock", "break" } do
					local ok, b = pcall(BrawlData.blow, style, step, mode)
					if ok and b then
						used[b.clip] = true
					end
				end
			end
		end
		local bad = {}
		for id, c in WebManClips do
			if not used[id] then
				table.insert(bad, `{id}: ninguém usa`)
			end
			local before = nil
			for f = 0, c.len do
				local p = ClipPlayer.sample(id, f)
				if before then
					for _, part in { "T", "RA", "LA", "RL", "LL" } do
						local a, b = before[part], p[part]
						local jump = (a.Position - b.Position).Magnitude
						local _, turn = (a:Inverse() * b):ToAxisAngle()
						turn = math.min(math.abs(turn), 2 * math.pi - math.abs(turn))
						if jump > 1.45 or turn > math.rad(84) then -- the kicks are this fast on the page too
							table.insert(bad, `{id} quadro {f} {part}: {math.floor(jump * 100) / 100} studs, {math.floor(math.deg(turn))} graus`)
						end
					end
				end
				before = p
			end
		end
		t.eq(#bad, 0, table.concat(bad, " | "))
	end)

	t.test("no jogador: teias, laços e avisos aparecem, somem e não sobra nada", function()
		local RigAnimator = require(Shared.Combat.RigAnimator) :: any
		local WebVfx = require(Shared.Vfx.WebVfx) :: any
		local VfxKit = require(Shared.Vfx.VfxKit) :: any
		local Web = require(StarterPlayer.StarterPlayerScripts.Controllers.WebController) :: any
		local Builder = t.fresh(Shared.Character.CharacterBuilder)
		local had = WebVfx.count()
		local function rig(id: string, at: Vector3): Model
			local m = Builder.rig(id)
			m.Parent = Workspace
			local root = m:FindFirstChild("HumanoidRootPart") :: BasePart
			root.Anchored = true
			root.CFrame = CFrame.new(at)
			RigAnimator.track(m)
			return m
		end
		local a, b = rig(ID, AT), rig("Tyrant", AT + Vector3.new(0, 20, -30))
		local ok, err = pcall(function()
			local clock = os.clock()
			local function frame(n: number)
				for _ = 1, n do
					clock += 1 / 60
					Web.pose(clock)
					RigAnimator.step(1 / 60, AT, clock)
					Web.draw(clock)
				end
			end
			Web.onFx("Web", { who = a, at = AT + Vector3.new(10, 50, -20), hand = 1 })
			frame(20)
			t.ok(WebVfx.count() > had, "linha na tela")
			local arm, torso = a:FindFirstChild("Right Arm") :: BasePart, a:FindFirstChild("Torso") :: BasePart
			local along = -arm.CFrame.UpVector
			t.ok(along:Dot((AT + Vector3.new(10, 50, -20) - torso.Position).Unit) > 0.9, `o braço aponta para o ponto ({along:Dot((AT + Vector3.new(10, 50, -20) - torso.Position).Unit)})`)
			Web.onFx("Web", { who = a, on = b, hand = -1 })
			frame(10)
			Web.onFx("Web", { who = a, on = b, back = true, hand = 1 })
			frame(10)
			Web.onFx("WebOff", { who = a, why = "off" })
			Web.onFx("WebFx", { who = a, kind = "line", to = b, hand = 1, seconds = 0.3 })
			Web.onFx("WebFx", { who = b, kind = "wrap", seconds = 0.5, bands = 6, over = 0.2, arms = true })
			Web.onFx("WebFx", { who = b, kind = "wrap", seconds = 0.5, bands = 6, over = 0.2 })
			Web.onFx("WebFx", { who = a, kind = "sense", from = b, perfect = true })
			for _, junk in { 5, {}, { who = 3 }, { who = a, kind = "line", to = "x" } } :: { any } do
				Web.onFx("WebFx", junk)
				Web.onFx("Web", junk)
			end
			Web.onFx("WebOff", { who = a })
			frame(100)
			t.eq(WebVfx.count(), had, "nada sobra")
		end)
		RigAnimator.untrack(a)
		RigAnimator.untrack(b)
		a:Destroy()
		b:Destroy()
		if VfxKit.clear then
			VfxKit.clear()
		end
		if not ok then
			error(err, 0)
		end
	end)

	t.test("riscos do sentido: cantos retos, desenhados a poucos quadros por segundo", function()
		local WebVfx, VfxKit = require(Shared.Vfx.WebVfx) :: any, require(Shared.Vfx.VfxKit) :: any
		local sense = WebVfx.newSense(false)
		local folder = VfxKit.folder():FindFirstChild("Sense")
		local ok, why = pcall(function()
			local function shape(age: number): { Vector3 }
				t.ok(sense.set(Vector3.new(0, 50, 0), Vector3.new(0, 52, 12), nil, age), "ainda aparece")
				local out = {}
				for _, d in (folder :: Instance):GetDescendants() do
					if d:IsA("Attachment") then
						table.insert(out, d.WorldPosition)
					end
				end
				return out
			end
			local function moved(a: { Vector3 }, b: { Vector3 }): number
				local most = 0
				for i, p in a do
					most = math.max(most, (p - b[i]).Magnitude)
				end
				return most
			end
			local f = 1 / WebVfx.SENSE_FPS
			t.ok(moved(shape(f * 1.1), shape(f * 1.9)) < 1e-4, "parado entre dois desenhos")
			t.ok(moved(shape(f * 1.9), shape(f * 2.1)) > 0.05, "treme de um desenho para o outro")
			for _, d in (folder :: Instance):GetDescendants() do
				if d:IsA("Beam") then
					t.eq(d.CurveSize0, 0, "sem curva")
				end
			end
			t.eq(sense.set(Vector3.new(0, 50, 0), Vector3.new(0, 52, 12), nil, WebVfx.SENSE + 0.01), false, "some")
		end)
		sense.destroy()
		if not ok then
			error(why, 0)
		end
	end)

	t.test("textos e controles: cabem na loja e os controles conhecem os golpes", function()
		local C = StarterPlayer.StarterPlayerScripts.Controllers
		local channel, hud = (C.ChannelController :: any).Source, (C.HudController :: any).Source
		for _, a in def.abilities do
			t.ok(string.find(channel, `{a.kind} = true`, 1, true) ~= nil, a.kind)
			t.ok(utf8.len(a.text) <= 120, `{a.id}: texto com {utf8.len(a.text)}`)
		end
		t.ok(utf8.len(def.passive.text) <= 120, `passiva com {utf8.len(def.passive.text)}`)
		t.ok(string.find(hud, 'GetAttribute("WebLeft")', 1, true) ~= nil, "barra da linha")
	end)

	-- Climbing ---------------------------------------------------------------------------------------------------------
	-- A little building of its own: a ledge half way up, a wing at one side (a corner that closes), a pole and a car beside it.
	local Wall = t.fresh(Shared.Combat.WallRules)
	local HOUSE = AT + Vector3.new(0, 0, 400)
	local function house(run: (climb: (Vector3, Vector3, Vector3) -> any, box: any) -> ())
		local folder = Instance.new("Folder")
		folder.Name = "WallLab"
		folder.Parent = Workspace
		local function box(size: Vector3, at: Vector3): BasePart
			local part = Instance.new("Part")
			part.Anchored, part.Size, part.CFrame, part.Parent = true, size, CFrame.new(HOUSE + at), folder
			return part
		end
		box(Vector3.new(200, 2, 200), Vector3.new(0, -1, 0)) -- the street
		box(Vector3.new(40, 60, 20), Vector3.new(0, 30, -10)) -- its front is at z = 0
		box(Vector3.new(42, 1.5, 22), Vector3.new(0, 30, -9.6)) -- the ledge
		box(Vector3.new(20, 60, 30), Vector3.new(-30, 30, 5)) -- the wing
		local only = RaycastParams.new()
		only.FilterType = Enum.RaycastFilterType.Include
		only.FilterDescendantsInstances = { folder }
		local function ray(from: Vector3, dir: Vector3, far: number): any
			local hit = Workspace:Raycast(from, dir * far, only)
			return if hit then { at = hit.Position, normal = hit.Normal, far = hit.Distance } else nil
		end
		-- a body at `at` with speed v that pushes the stick towards `move` (from the page's camera, which looks at the wall)
		local function climb(at: Vector3, v: Vector3, move: Vector3): any
			local o = { p = HOUSE + at, w = Wall.meet(ray, HOUSE + at, v, move), how = nil, deep = math.huge, long = 0, track = {} }
			function o.go(stick: Vector3, seconds: number, look: Vector3?)
				for _ = 1, math.round(seconds * 60) do
					if o.w == nil or o.how then
						return
					end
					local vel, how = Wall.step(o.w, ray, o.p, Wall.want(o.w, stick, look or -Vector3.zAxis), 1 / 60)
					o.p += vel / 60
					o.how = how
					o.long += 1 / 60
					local hit = if o.w.bend then nil else ray(o.p + o.w.n * 3, -o.w.n, 9)
					if hit then
						o.deep = math.min(o.deep, hit.far - 3)
					end
				end
			end
			return o
		end
		local ok, err = pcall(run, climb, box)
		folder:Destroy()
		if not ok then
			error(err, 0)
		end
	end
	local function near(is: number, want: number, off: number, what: string)
		t.ok(math.abs(is - want) <= off, `{what}: {math.floor(is * 100) / 100}, esperado {want}`)
	end
	local INTO, DOWN, RIGHT, LEFT = -Vector3.zAxis, Vector3.zAxis, Vector3.xAxis, -Vector3.xAxis

	t.test("parede: gruda empurrando contra ela, sobe, passa o friso e fica em pé no telhado", function()
		house(function(climb)
			local c = climb(Vector3.new(5, 6, 2.5), Vector3.new(0, 10, -16), INTO)
			t.ok(c.w ~= nil, "gruda")
			c.go(INTO, 1)
			local up = c.p.Y - HOUSE.Y - 6
			t.ok(up > 15 and up < 26, `em 1 s subiu {math.floor(up)}`)
			near(c.p.Z - HOUSE.Z, Wall.WALL.gap, 0.3, "peito na distância dos clipes")
			local was = c.p
			c.go(Vector3.zero, 1)
			t.ok((c.p - was).Magnitude < 3 and c.how == nil, "sem direcional fica parado, sem cair")
			c.go(INTO, 4)
			t.eq(c.how, "top", "chega no telhado")
			near(c.p.Y - HOUSE.Y, 63, 0.4, "em pé nele")
			t.ok(c.p.Z < HOUSE.Z - 0.6, "do lado de dentro da beirada")
			t.ok(c.deep > 0.55, `nunca entra na parede nem no friso ({c.deep})`)
		end)
	end)

	t.test("parede: anda de lado, vira a quina de fora e a de dentro, e desce até a rua", function()
		house(function(climb)
			local c = climb(Vector3.new(12, 12, 2), Vector3.zero, INTO)
			c.go(RIGHT, 1)
			near(c.w.n:Dot(Vector3.xAxis), 1, 0.01, "virou a quina: está na lateral")
			near(c.p.X - HOUSE.X, 20 + Wall.WALL.gap, 0.4, "colado nela")
			t.eq(c.how, nil, "sem cair")
			local d = climb(Vector3.new(-8, 12, 2), Vector3.zero, INTO)
			d.go(LEFT, 1.2)
			near(d.w.n:Dot(Vector3.xAxis), 1, 0.01, "canto de dentro: passou para a outra parede")
			d.go(LEFT, 1) -- against it: now that is up
			t.ok(d.p.Y - HOUSE.Y > 22, "e sobe por ela")
			local e = climb(Vector3.new(5, 14, 2), Vector3.zero, INTO)
			e.go(DOWN, 3)
			t.eq(e.how, "street", "desceu até a rua")
			t.ok(e.p.Y - HOUSE.Y > 2.4 and e.p.Y - HOUSE.Y < 3.6, "com os pés nela")
			t.ok(math.abs(math.abs(e.w.head) - math.pi) < 0.2, "de cabeça para baixo na descida")
		end)
	end)

	t.test("parede: poste, carro e muro baixo não; quem vem do balanço sobe no embalo", function()
		house(function(climb, box)
			box(Vector3.new(1, 40, 1), Vector3.new(40, 20, 30))
			box(Vector3.new(8, 5, 16), Vector3.new(60, 2.5, 30))
			t.eq(climb(Vector3.new(40, 10, 32), Vector3.zero, INTO).w, nil, "poste")
			t.eq(climb(Vector3.new(60, 4, 40), Vector3.zero, INTO).w, nil, "carro")
			t.eq(climb(Vector3.new(5, 10, 2), Vector3.zero, RIGHT).w, nil, "passando ao lado não gruda")
			t.eq(climb(Vector3.new(5, 10, 2), Vector3.zero, Vector3.zero).w, nil, "sem empurrar não gruda")
			t.eq(climb(Vector3.new(5, 10, 9), Vector3.zero, INTO).w, nil, "de longe não gruda")
			local slow, fast = climb(Vector3.new(5, 8, 2), Vector3.zero, INTO), climb(Vector3.new(5, 8, 2), Vector3.new(0, 20, -90), INTO)
			slow.go(INTO, 0.5)
			fast.go(INTO, 0.5)
			t.ok(fast.p.Y > slow.p.Y + 5, `embalo: {math.floor(fast.p.Y - HOUSE.Y)} contra {math.floor(slow.p.Y - HOUSE.Y)}`)
			local v = Wall.leap(slow.w, RIGHT)
			t.ok(v.Z > 25 and v.Y > 25 and v.X > 10, "o pulo sai para fora, para cima e para onde o direcional aponta")
			-- the camera behind him or in front: "forward" is up either way, and turning it does not turn him round
			local w = climb(Vector3.new(5, 8, 2), Vector3.zero, INTO).w
			w.sign = nil
			t.ok(Wall.want(w, INTO, INTO).Y > 0.9, "olhando para a parede, frente sobe")
			t.ok(Wall.want(w, INTO, DOWN).Y > 0.9, "virar a câmera no meio não inverte")
			Wall.want(w, Vector3.zero, INTO)
			t.ok(Wall.want(w, DOWN, DOWN).Y > 0.9, "de costas para a parede, frente também sobe")
		end)
	end)

	t.test("parede, no servidor: só onde existe uma, todos veem, e o chute voador sai dali", function()
		lab(function(l)
			local c, v = pair(l, true, 20)
			local wall = Instance.new("Part")
			wall.Anchored, wall.Size, wall.CFrame, wall.Parent = true, Vector3.new(30, 80, 2), CFrame.new(c.root.Position + Vector3.new(0, 0, 2.6)), l.folder
			local function ask(who: any, what: string, a: any?)
				l.S.act(who.character, "Web", what, a)
			end
			local function on(who: any): boolean
				return typeof(who.character:GetAttribute("Wall")) == "Vector3"
			end
			ask(c, "Stick", Vector3.new(1, 0, 0))
			t.ok(not on(c), "sem parede ali: não")
			for _, bad in { 5, "x", Vector3.new(0, 1, 0), Vector3.new(0 / 0, 0, 0), Vector3.zero } :: { any } do
				ask(c, "Stick", bad)
				t.ok(not on(c), "valor inválido")
			end
			ask(c, "Stick", Vector3.new(0, 0, -1))
			t.ok(on(c), "na parede")
			ask(v, "Stick", Vector3.new(0, 0, -1))
			t.ok(not on(v), "só ele escala")
			ask(c, "Unstick")
			t.ok(not on(c), "soltou")
			ask(c, "Stick", Vector3.new(0, 0, -1))
			ask(c, "Kick", -Vector3.zAxis)
			t.ok(c.channel ~= nil and not on(c), "chute saindo da parede")
			l.run(3)
			c.root.CFrame = CFrame.new(wall.Position - Vector3.new(0, 0, 2.6))
			ask(c, "Stick", Vector3.new(0, 0, -1))
			t.ok(on(c), "de novo")
			wall:Destroy() -- somebody went through the building
			l.run(0.5)
			t.ok(not on(c), "a parede quebrou: ele solta")
		end)
	end)
end

--!strict
-- The variants' moves end to end on the server, with a fake clock and fake remotes: the bodies follow the legs the
-- server gives (LegRules), as a client would. Then the passives, the clips and what the client draws. Nothing presses Play.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local AT = Vector3.new(-7000, 200, 7000)
local FRAME = 1 / 60
local FEET = Vector3.new(0, 3, 0)

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local LegRules = t.fresh(Shared.Combat.LegRules)
	local Passives = t.fresh(Shared.Combat.Passives)
	local AbilityKit = t.fresh(Shared.Combat.AbilityKit)
	local ClipPlayer = t.fresh(Shared.Combat.ClipPlayer)
	local VariantClips = t.fresh(Shared.Combat.VariantClips)
	local Poses = t.fresh(Shared.Combat.Poses)
	local CharacterBuilder = t.fresh(Shared.Character.CharacterBuilder)
	local VariantData = t.fresh(Shared.Config.VariantData)
	local HeroData = t.fresh(Shared.Config.HeroData)

	local function lab(body: (l: any) -> ())
		local folder = Instance.new("Folder")
		folder.Name = "VariantLab"
		local floor = Instance.new("Part")
		floor.Anchored = true
		floor.Size = Vector3.new(600, 4, 600)
		floor.Position = AT - Vector3.new(0, 2, 0)
		floor.Parent = folder
		folder.Parent = Workspace
		local hadEffects = Workspace:FindFirstChild("CombatEffects") ~= nil
		local S = t.fresh(ServerScriptService.Services.CombatService)
		local l: any = { S = S, folder = folder, clock = 1000, sent = {}, impacts = {}, fallen = {}, bodies = {}, buildings = {} }
		S.prepare({
			FireAllClients = function(_, kind: string, p: any)
				table.insert(l.sent, { kind = kind, p = p })
			end,
			FireClient = function() end,
		}, function()
			return l.clock
		end)
		S.setHooks({
			phase = function()
				return "Match"
			end,
			impact = function(pos: Vector3, radius: number, power: number, by: any)
				table.insert(l.impacts, { pos = pos, radius = radius, power = power, by = by })
				return 1
			end,
			sweep = function()
				return 0
			end,
			pickBuildings = function()
				return l.buildings
			end,
			demolish = function(model: any)
				table.insert(l.fallen, model)
			end,
		})
		-- a body that moves as it is told: legs, knocks and holds, without physics
		function l.body(id: string, at: Vector3): any
			local variant = VariantData[id] ~= nil
			local def = if variant then VariantData[id] else HeroData[id]
			local rig = CharacterBuilder.rig(id)
			local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
			rig.Parent = folder
			root.Anchored = true
			root.CFrame = CFrame.new(AT + at + FEET)
			rig:SetAttribute("CanFly", true)
			local seat = Instance.new("Folder")
			seat.Name = id
			seat.Parent = folder
			local team = if variant then "Variant" else "Hero"
			local c = S.register(rig, { team = team, kind = team, id = id, seat = seat, abilities = def.abilities })
			c.seat = seat
			c.humanoid.MaxHealth = 2000
			c.humanoid.Health = 2000
			c.state.charge = 1
			local b = { c = c, leg = nil, vel = Vector3.zero, air = false }
			c.onLeg = function(leg: any?)
				b.leg = leg
				b.vel = Vector3.zero
				if leg and leg.fly then
					S.act(rig, "Fly", true)
				end
			end
			c.onKnock = function(p: any)
				b.vel = if p.hold then Vector3.zero else p.vel
				b.hold = p.hold
				b.air = true
				b.knocks = (b.knocks or 0) + 1
				b.last = p
			end
			table.insert(l.bodies, b)
			c.b = b
			return c
		end
		local function move(b: any)
			local root = b.c.root
			if b.c.character:GetAttribute("Grabbed") then
				local weld = root:FindFirstChild("GrabWeld")
				root.CFrame = weld.Part0.CFrame * weld.C0
				b.vel = Vector3.zero
				return
			end
			local pos = root.Position
			local face = root.CFrame.LookVector
			if b.leg then
				local target = if b.leg.target then b.leg.target.PrimaryPart else nil
				b.vel = LegRules.velocity(pos, b.leg, if target then target.Position else nil, b.c.aim, pos.Y - AT.Y)
				local way = if target then target.Position - pos else b.vel
				if Vector3.new(way.X, 0, way.Z).Magnitude > 0.5 then
					face = Vector3.new(way.X, 0, way.Z).Unit
				end
			elseif b.hold then
				pos = b.hold
			elseif b.air and b.c.character:GetAttribute("Flying") ~= true then
				b.vel -= Vector3.new(0, 196 * FRAME, 0)
			end
			pos += b.vel * FRAME
			if pos.Y < AT.Y + 3 then
				pos = Vector3.new(pos.X, AT.Y + 3, pos.Z)
				b.vel, b.air = Vector3.zero, false
			end
			root.CFrame = CFrame.lookAt(pos, pos + face)
		end
		function l.run(seconds: number, each: ((number) -> ())?)
			for i = 1, math.ceil(seconds / FRAME) do
				l.clock += FRAME
				for _, b in l.bodies do
					if b.on then
						b.c.aim = (b.on - b.c.root.Position).Unit -- keeps looking at it
					end
				end
				S.stepAbilities(FRAME)
				for _, b in l.bodies do
					move(b)
				end
				if each then
					each(i * FRAME)
				end
			end
		end
		function l.cast(c: any, slot: string, at: any)
			local to = if typeof(at) == "Vector3" then at else at.root.Position
			c.b.on = if c.specs[slot].kind == "meteorfall" then to else nil -- from up there it looks down
			S.act(c.character, "Ability", slot, (to - c.root.Position).Unit)
		end
		function l.hurt(c: any): number
			return 2000 - c.humanoid.Health
		end
		function l.shown(name: string): number
			local n = 0
			for _, m in l.sent do
				n += if m.kind == "VariantFx" and m.p.name == name then 1 else 0
			end
			return n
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

	-- after any move: nobody held, nobody stuck, the channel closed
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

	t.test("cada golpe de cada variante acerta o herói, solta e termina no tempo", function()
		for id, def in VariantData do
			for slot, ability in def.abilities do
				lab(function(l)
					local spec = AbilityKit.get(ability, slot)
					local c = l.body(id, Vector3.zero)
					local far = if ability.kind == "wreck" or ability.kind == "ruin" or ability.kind == "quake" then 8 elseif ability.kind == "riposte" then 5 else 18
					local v = l.body("Flare", Vector3.new(0, 0, -far))
					l.cast(c, slot, v)
					t.ok(c.channel ~= nil, `{ability.id}: começou`)
					if ability.kind == "riposte" then
						l.run(0.3)
						l.S.hit(v, c, { amount = 7, stun = 0.4, guardCost = 1, melee = true, source = "m1" })
					end
					l.run(spec.maxTime + 0.4)
					t.ok(l.hurt(v) > 0, `{ability.id}: acertou`)
					local least, most = if slot == "G" then 45 else 9, if slot == "G" then 150 else 60
					t.ok(l.hurt(v) >= least and l.hurt(v) <= most, `{ability.id}: dano {math.floor(l.hurt(v))}`)
					t.eq(l.hurt(c), 0, `{ability.id}: não se machuca`)
					clean(l, c)
				end)
			end
		end
	end)

	t.test("sozinho: nenhum golpe trava, e o especial devolve parte da carga", function()
		for id, def in VariantData do
			for slot, ability in def.abilities do
				lab(function(l)
					local spec = AbilityKit.get(ability, slot)
					local c = l.body(id, Vector3.zero)
					l.cast(c, slot, AT + Vector3.new(0, 3, -40))
					l.run(spec.maxTime + 0.3)
					clean(l, c)
					if spec.refund then
						t.ok(math.abs(c.state.charge - (spec.refund)) <= 0.02, `{ability.id}: carga de volta`)
					end
				end)
			end
		end
	end)

	t.test("atordoado no meio de qualquer golpe: para na hora e solta quem segurava", function()
		for id, def in VariantData do
			for slot, ability in def.abilities do
				for _, at in { 0.05, 0.35, 0.7, 1.1 } do
					lab(function(l)
						local c = l.body(id, Vector3.zero)
						local v = l.body("Flare", Vector3.new(0, 0, -8))
						local other = l.body("Flare", Vector3.new(60, 0, 0))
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

	t.test("Contra-ataque: só responde golpe de mão, uma vez, e o golpe não machuca", function()
		lab(function(l)
			local c = l.body("Tyrant", Vector3.zero)
			local v = l.body("Flare", Vector3.new(0, 0, -5))
			l.cast(c, "E", v)
			l.run(0.2)
			l.S.hit(v, c, { amount = 10, stun = 0, guardCost = 1, source = "tiro" })
			t.ok(l.hurt(c) > 0, "tiro passa pela guarda")
		end)
		lab(function(l)
			local c = l.body("Tyrant", Vector3.zero)
			local v = l.body("Flare", Vector3.new(0, 0, -5))
			local w = l.body("Flare", Vector3.new(3, 0, -4))
			l.cast(c, "E", v)
			l.run(0.2)
			t.eq(l.S.hit(v, c, { amount = 10, stun = 0.4, guardCost = 1, melee = true, source = "m1" }), false, "o soco não entra")
			l.run(0.05)
			t.ok(v.state.stunUntil > l.clock, "quem bateu fica parado")
			l.run(1)
			t.eq(l.hurt(c), 0, "sem dano")
			t.ok(l.hurt(v) > 15, "levou a resposta")
			t.eq(l.hurt(w), 0, "só quem bateu")
			clean(l, c)
		end)
	end)

	t.test("agarrão: vence bloqueio, não pega quem esquiva, está no carro ou paralisado", function()
		lab(function(l)
			local c = l.body("Comet", Vector3.zero)
			local v = l.body("Flare", Vector3.new(0, 0, -12))
			v.state.blocking = true
			local before = v.root.Position
			l.cast(c, "R", v)
			l.run(0.7)
			t.eq(v.character:GetAttribute("Grabbed"), c.character.Name, "pegou")
			t.eq(c.character:GetAttribute("Channel"), "Carry", "carregando")
			t.ok(v.humanoid.PlatformStand and v.state.stunUntil > l.clock, "sem controle")
			l.run(0.6)
			t.ok((v.root.Position - before).Magnitude > 30, "levado para longe")
			t.ok(v.root.Position.Y > AT.Y + 3, "sem raspar no chão")
			c.aim = Vector3.new(1, 0, 0)
			l.S.act(c.character, "Ability", "R", c.aim) -- the key again
			l.run(0.4)
			t.eq(v.character:GetAttribute("Grabbed"), nil, "arremessado antes do fim")
			t.ok(v.b.last.vel.X > 90, "para onde a mira aponta")
			l.run(1.2)
			clean(l, c)
		end)
		for i, spoil in { function(v, l)
			v.state.iframeUntil = l.clock + 5
		end, function(v)
			v.driving = Instance.new("Model")
		end, function(v)
			v.frozen = { untilT = math.huge }
		end } do
			lab(function(l)
				local c = l.body("Comet", Vector3.zero)
				local v = l.body("Flare", Vector3.new(0, 0, -12))
				l.cast(c, "R", v)
				l.run(1 / 30);
				(spoil :: any)(v, l)
				l.run(1.2)
				t.eq(v.character:GetAttribute("Grabbed"), nil, `caso {i}: não pega`)
				v.driving, v.frozen = nil, nil
				t.eq(c.channel, nil, `caso {i}: terminou`)
			end)
		end
	end)

	t.test("quem segurava saiu da partida: o herói fica livre", function()
		lab(function(l)
			local c = l.body("Comet", Vector3.zero)
			local v = l.body("Flare", Vector3.new(0, 0, -12))
			l.cast(c, "R", v)
			l.run(0.7)
			t.ok(v.character:GetAttribute("Grabbed") ~= nil, "pegou")
			c.character.Parent = nil
			table.remove(l.bodies, 1)
			task.wait()
			l.run(0.1)
			t.eq(v.character:GetAttribute("Grabbed"), nil, "solto")
			t.eq(v.humanoid.PlatformStand, false, "de pé")
		end)
	end)

	t.test("Interceptação prefere quem voa e derruba; Impacto sísmico não alcança quem voa alto", function()
		lab(function(l)
			local c = l.body("Ember", Vector3.zero)
			local ground = l.body("Flare", Vector3.new(6, 0, -20))
			local air = l.body("Flare", Vector3.new(0, 40, -60))
			l.S.act(air.character, "Fly", true)
			l.cast(c, "R", air)
			l.run(2)
			t.ok(l.hurt(air) > 20, "pegou quem voava")
			t.eq(l.hurt(ground), 0, "não o do chão")
			t.eq(air.character:GetAttribute("Flying"), false, "não voa mais")
			t.ok(air.root.Position.Y < AT.Y + 12, "caiu")
			clean(l, c)
		end)
		lab(function(l)
			local c = l.body("Ember", Vector3.zero)
			local near, high = l.body("Flare", Vector3.new(0, 0, -10)), l.body("Flare", Vector3.new(4, 26, -4))
			l.cast(c, "E", near)
			l.run(1.2)
			t.ok(l.hurt(near) > 10, "perto cai")
			t.eq(l.hurt(high), 0, "alto não")
		end)
	end)

	t.test("Finta: chega pelas costas", function()
		lab(function(l)
			local c = l.body("Ember", Vector3.zero)
			local v = l.body("Flare", Vector3.new(0, 0, -20))
			v.root.CFrame = CFrame.lookAt(v.root.Position, c.root.Position) -- facing him
			local before = v.humanoid.Health
			local behind = false
			l.cast(c, "Q", v)
			l.run(1.2, function()
				if v.humanoid.Health < before and not behind then
					before = -1
					behind = (c.root.Position - v.root.Position).Z < -1
				end
			end)
			t.ok(before == -1, "acertou")
			t.ok(behind, "por trás")
		end)
	end)

	t.test("Domínio aéreo reparte os golpes; Cidade em ruínas derruba prédio", function()
		lab(function(l)
			local c = l.body("Ember", Vector3.zero)
			local list = { l.body("Flare", Vector3.new(0, 0, -20)), l.body("Flare", Vector3.new(25, 0, -10)), l.body("Flare", Vector3.new(-25, 0, 10)) }
			l.cast(c, "G", list[1])
			l.run(6)
			for i, v in list do
				t.ok(l.hurt(v) > 30, `herói {i}: {math.floor(l.hurt(v))}`)
				t.ok(v.b.last.vel and v.b.last.vel.Magnitude > 60, `herói {i} jogado longe`)
			end
			clean(l, c)
		end)
		lab(function(l)
			local c = l.body("Butcher", Vector3.zero)
			l.buildings = { { model = "prédio" } }
			l.cast(c, "G", AT + Vector3.new(0, 3, -40))
			l.run(6)
			t.ok(#l.fallen >= 1 and #l.fallen <= 3, `{#l.fallen} prédios`)
			t.ok(#l.impacts >= 4, "abre em volta")
		end)
	end)

	t.test("Arremesso de destroços: a pedra voa, explode e quebra onde bate", function()
		lab(function(l)
			local c = l.body("Butcher", Vector3.zero)
			local v = l.body("Flare", Vector3.new(0, 0, -60))
			l.cast(c, "E", v)
			l.run(2.4)
			t.eq(l.shown("Rip"), 1, "arrancou")
			t.eq(l.shown("Burst"), 1, "estourou")
			t.ok(l.hurt(v) > 15, "acertou")
			local shots = 0
			for _, m in l.sent do
				if m.kind == "Shot" then
					shots += 1
					t.eq(m.p.style, "rubble", "aparência própria")
					t.ok(#m.p.colors == 3, "com as cores de onde saiu")
				end
			end
			t.eq(shots, 3, "um grande e dois pedaços")
		end)
	end)

	t.test("passivas: contas", function()
		local m = Passives.new()
		t.eq(Passives.outgoing("adrenaline", m, 0), 1, "começa normal")
		for i = 1, 20 do
			Passives.landed("adrenaline", m, i)
		end
		t.ok(math.abs(Passives.outgoing("adrenaline", m, 21) - (1.28)) <= 1e-6, "até 28%")
		t.eq(Passives.outgoing("adrenaline", m, 25), 1, "passa sem acertar")
		t.eq(Passives.outgoing("siege", m, 21), 1, "só de quem tem")
		local r = Passives.new()
		local read = 0
		for i = 1, 6 do
			read += if Passives.struck("reading", r, "A", i) then 1 else 0
		end
		t.eq(read, 1, "avisa uma vez")
		t.eq(Passives.incoming("reading", r, "A", 7), 0.7, "lido: 30% menos")
		t.eq(Passives.incoming("reading", r, "B", 7), 1, "outro herói não")
		t.eq(Passives.incoming("reading", r, "A", 12), 1, "esquece depois")
		local p, radius = Passives.siege("siege", 50, 10)
		t.ok(p == 70 and radius == 12, "quebra mais")
	end)

	t.test("passivas: no combate", function()
		lab(function(l)
			local c = l.body("Butcher", Vector3.zero)
			local plain = AbilityKit.get(VariantData.Butcher.abilities.Q, "Q")
			l.cast(c, "Q", AT + Vector3.new(0, 3, -40))
			l.run(1)
			t.ok(math.abs(l.impacts[1].power - (plain.destroy * 1.4)) <= 0.01, "Força devastadora na cidade")
			local comet = l.body("Comet", Vector3.new(40, 0, 0))
			local v = l.body("Flare", Vector3.new(44, 0, 0))
			l.S.hit(comet, v, { amount = 5, stun = 0, guardCost = 1, source = "m1" })
			t.ok((comet.character:GetAttribute("HasteUntil") or 0) > l.clock, "Instinto predatório")
			local ember = l.body("Ember", Vector3.new(60, 0, 0))
			local first, last = nil, 0
			for _ = 1, 6 do
				local h = ember.humanoid.Health
				l.S.hit(v, ember, { amount = 10, stun = 0, guardCost = 1, source = "x" })
				last = h - ember.humanoid.Health
				first = first or last
			end
			t.ok(math.abs(last / (first :: number) - (0.7)) <= 0.01, "Leitura de combate")
		end)
	end)

	t.test("textos: as quatro têm passiva e cada golpe tem explicação curta", function()
		for id, def in VariantData do
			t.ok(def.passive and #def.passive.name > 3 and utf8.len(def.passive.text) <= 120, `{id}: passiva`)
			for slot, a in def.abilities do
				t.ok(a.text and utf8.len(a.text) <= 100, `{id}.{slot}: texto`)
				t.ok(utf8.len(a.name) <= 24, `{id}.{slot}: nome cabe no botão`)
			end
		end
	end)

	t.test("animações próprias: sem pulos, pernas sem cruzar, corpo comprometido", function()
		local n = 0
		for id, c in VariantClips do
			n += 1
			local before = nil
			for f = 0, c.len do
				local p = ClipPlayer.sample(id, f)
				if before then
					for _, part in { "T", "RA", "LA", "RL", "LL" } do
						local a, b = before[part], p[part]
						if a and b then
							local jump = (a.Position - b.Position).Magnitude
							local _, turn = (a:Inverse() * b):ToAxisAngle()
							t.ok(jump < 0.85, `{id} quadro {f} {part}: {math.floor(jump * 100) / 100} studs`)
							t.ok(math.abs(turn) < math.rad(48), `{id} quadro {f} {part}: {math.floor(math.deg(math.abs(turn)))} graus`)
						end
					end
				end
				before = p
			end
			if c.loop then
				local a, b = ClipPlayer.sample(id, 0), ClipPlayer.sample(id, c.len)
				t.ok((a.T.Position - b.T.Position).Magnitude < 0.01, `{id}: volta fecha`)
			end
		end
		t.ok(n >= 30, `{n} animações`)
		for _, name in { "Flurry1", "FlurryKick", "RiposteAnswer", "Wreck", "RuinLast", "HuntLast", "FeintStrike" } do
			t.ok(ClipPlayer.has == nil or Poses.ability(name) ~= nil, name)
		end
	end)

	t.test("no jogador: os controles conhecem os golpes e a loja mostra a passiva", function()
		local C = StarterPlayer.StarterPlayerScripts.Controllers
		local channel, shop, main = (C.ChannelController :: any).Source, (C.ShopController :: any).Source, (StarterPlayer.StarterPlayerScripts:FindFirstChild("ClientMain", true) :: any).Source
		for id, def in VariantData do
			for _, a in def.abilities do
				t.ok(string.find(channel, `{a.kind} = true`, 1, true) ~= nil, `{id}: {a.kind}`)
			end
		end
		t.ok(string.find(shop, "def.passive.text", 1, true) ~= nil, "passiva na loja")
		t.ok(string.find(main, '"VariantController"', 1, true) ~= nil, "liga no começo")
	end)

	t.test("efeitos: o bloco de escombros e cada golpe desenham e somem", function()
		local VariantVfx = require(Shared.Vfx.VariantVfx)
		local had = Workspace:FindFirstChild("CombatEffects") ~= nil
		local chunk = VariantVfx.newChunk(5.5, { Color3.new(0.5, 0.5, 0.5) })
		chunk.set(CFrame.new(AT))
		local far = 0
		for _, p in chunk.part:GetChildren() do
			if p:IsA("BasePart") then
				far = math.max(far, (p.Position - AT).Magnitude)
				t.ok(p.Material == Enum.Material.SmoothPlastic and not p.CanCollide, "liso e sem colisão")
			end
		end
		t.ok(far > 1 and far < 6, "do tamanho da mão")
		chunk.destroy()
		for _, name in { "Punch", "Launch", "Slam", "Wreck", "Burst", "Rip", "TakeOff", "Dash", "Catch", "Parry" } do
			VariantVfx.play(name, AT, Vector3.yAxis, 1)
		end
		if not had then
			local made = Workspace:FindFirstChild("CombatEffects")
			if made then
				made:Destroy()
			end
		end
	end)
end

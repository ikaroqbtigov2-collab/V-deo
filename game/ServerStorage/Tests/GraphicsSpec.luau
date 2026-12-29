--!strict
-- "Gráficos avançados": the signs in six sizes of screen, the test dummy's moves, the stage opened and closed for real in
-- edit mode, and what each choice changes in the game (draw distance, detail, dust, shadows, capes). Edit mode only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local SCREENS = { { 1280, 720, false }, { 1920, 1080, false }, { 844, 390, true }, { 667, 375, true }, { 390, 844, true }, { 360, 640, true } } :: { { any } }

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local Controllers = StarterPlayer.StarterPlayerScripts.Controllers
	local Config = t.fresh(Shared.Config.GraphicsConfig)
	local Kit = require(Shared.Ui.Kit) :: any

	t.test("cada ajuste existe no perfil, aceita todos os valores da placa e recusa o resto", function()
		local Schema = t.fresh(ServerScriptService.Rules.ProfileSchema)
		local defaults = Schema.default({}, 0).settings
		for _, s in Config.SIGNS do
			t.eq(defaults[s.key], Config.DEFAULT[s.key], `padrão de {s.key}`)
			local rule = Schema.SETTINGS[s.key]
			t.ok(rule, `{s.key} não está no perfil`)
			for _, o in s.options or {} do
				t.ok(if rule.kind == "enum" then table.find(rule.values, o.value) else type(o.value) == rule.kind, `{s.key} recusa {o.value}`)
				t.ok(#o.note > 10, `{s.key}: {o.name} sem explicação`)
			end
			if s.options == nil then
				t.ok(rule.min == s.min and rule.max == s.max, `{s.key}: limites diferentes`)
				t.eq((s.max - s.min) % s.step, 0, "passos inteiros")
				t.eq((Config.DEFAULT[s.key] - s.min) % s.step, 0, "o padrão é um passo")
			end
		end
	end)

	t.test("peso: menos escolhas pesadas, menos peso", function()
		local light = { capeQuality = "Simple", carDistance = 20, drawDistance = 100, shadows = false, particles = "Low" }
		local heavy = { capeQuality = "Detailed", carDistance = 160, drawDistance = 700, shadows = true, particles = "High" }
		local a, low = Config.weight(light)
		local b = Config.weight(Config.DEFAULT)
		local c, high = Config.weight(heavy)
		t.ok(a < b and b < c and a >= 0 and c <= 1, `{a} {b} {c}`)
		t.ok(low == "Leve" and high == "Pesado", "nomes")
	end)

	t.test("a linha de explicação fala da última escolha, e avisa que o Leve não tem sombra", function()
		local G = t.fresh(Controllers.GraphicsController)
		t.eq(G.note(nil, nil, false), Config.START, "antes de mexer")
		for _, s in Config.SIGNS do
			for _, o in s.options or ({ { value = s.min } } :: any) do
				local text = G.note(s.key, o.value, false)
				t.ok(type(text) == "string" and #text > 10 and text ~= Config.START, `{s.key} {o.value} sem explicação`)
			end
		end
		t.eq(G.note("shadows", true, true), Config.LOW_SHADOWS, "aviso")
		t.ok(not G.isOpen(), "nada abre sozinho")
	end)

	t.test("placas: seis tamanhos de tela, botões de 44 e tudo dentro, sem cobrir umas às outras", function()
		local Post = t.fresh(Shared.Ui.GraphicsPost)
		local gui = Instance.new("ScreenGui")
		gui.Enabled = false
		gui.Parent = StarterGui
		local ok, err = pcall(function()
			for _, s in SCREENS do
				local name = `{s[1]}x{s[2]}`
				local f = Instance.new("Frame")
				f.Size = UDim2.fromOffset(s[1], s[2])
				f.Parent = gui
				local view = Kit.view(s[1], s[2], s[3])
				local picked = 0
				local post = Post.new(f, view, s[3], { pick = function()
					picked += 1
				end, reset = function() end, done = function() end })
				for _, now in { "capeQuality", "drawDistance" } do
					post.render(Config.DEFAULT, now, "explicação")
				end
				local rects: { { any } } = {}
				local buttons = 0
				local function visit(o: Instance, x: number, y: number)
					for _, c in o:GetChildren() do
						if c:IsA("GuiObject") then
							local cx, cy = x + c.Position.X.Offset, y + c.Position.Y.Offset
							if c:IsA("TextButton") then
								buttons += 1
								local w, h = c.Size.X.Offset, c.Size.Y.Offset
								t.ok(w >= 44 and h >= 44, `{name}: {c.Name} tem {w} x {h}`)
								t.ok(cx >= -0.5 and cy >= -0.5 and cx + w <= view.w + 0.5 and cy + h <= view.h + 0.5, `{name}: {c.Name} sai da tela ({cx}, {cy}, {w} x {h})`)
								for _, r in rects do
									t.ok(cx >= r[1] + r[3] - 0.5 or r[1] >= cx + w - 0.5 or cy >= r[2] + r[4] - 0.5 or r[2] >= cy + h - 0.5, `{name}: {c.Name} em cima de {r[5]}`)
								end
								table.insert(rects, { cx, cy, w, h, c.Name })
							end
							visit(c, cx, cy)
						end
					end
				end
				visit(post.root, 0, 0)
				t.eq(buttons, 3 + 3 + 2 + 2 + 2, `{name}: botões`)
				t.eq(picked, 0, "montar não escolhe nada")
				local ax, ay, aw, ah = Post.area(view)
				t.ok(aw > 100 and ah > 120 and ax - aw / 2 >= -0.5 and ay + ah / 2 <= s[2] + 0.5, `{name}: sobra {aw} x {ah} para o boneco`)
				post.destroy()
			end
		end)
		gui:Destroy()
		t.ok(ok, tostring(err))
	end)

	t.test("boneco: nenhum gesto dá salto, nem na troca de um para outro, e os pés não entram no chão", function()
		local DummyPlayer = t.fresh(Shared.Lobby.DummyPlayer)
		local DummyClips = require(Shared.Lobby.DummyClips) :: any
		local Show = t.fresh(Shared.Lobby.GraphicsShow)
		for id, clip in DummyClips.clips do
			local cues = 0
			local act = DummyPlayer.new(function()
				cues += 1
			end)
			for _ = 1, 40 do
				act.step(1 / 60)
			end
			act.play(id, false)
			local last: any = nil
			for i = 1, math.min(clip.len, 420) + 40 do
				act.step(1 / 60)
				local root = CFrame.new(0, 3 + act.state.up, 0) * CFrame.Angles(0, math.rad(act.state.yaw), 0)
				local at = Show.places(act.state.pose, root)
				for part, cf in at do
					t.ok(cf.Position == cf.Position, `{id}: {part} sem lugar`)
					if last then
						local moved = (cf.Position - last[part].Position).Magnitude
						t.ok(moved < 0.95, `{id} quadro {i}: {part} anda {moved}`)
					end
				end
				if id ~= "poeira" then
					for _, part in { "RL", "LL" } do
						t.ok((at[part] * CFrame.new(0, -1, 0)).Position.Y > -0.35, `{id} quadro {i}: pé dentro do chão`)
					end
				end
				last = at
			end
			t.eq(cues, #(DummyClips.acts[id].cues or {}), `{id}: avisos`)
		end
	end)

	t.test("toque: cada parte tem a sua resposta, e todos os gestos existem", function()
		local Show = t.fresh(Shared.Lobby.GraphicsShow)
		local clips = (require(Shared.Lobby.DummyClips) :: any).clips
		local seen = {}
		for _, part in { "H", "T", "RA", "LA", "RL", "LL" } do
			local id = Show.answer(part, false)
			t.ok(clips[id], `gesto {id} não existe`)
			seen[id] = true
			t.eq(Show.answer(part, true), "susto", "de costas ele se assusta")
		end
		t.ok(seen.cabeca and seen.musculo and seen.acenar and seen.soco and seen.pulinho, "respostas repetidas")
		for _, s in Config.SIGNS do
			for _, o in s.options or ({ { value = s.min } } :: any) do
				t.ok(clips[Show.moveOf(s.key, o.value)], `{s.key} {o.value} sem gesto`)
			end
		end
	end)

	t.test("câmera: o boneco cai no meio da parte livre da tela", function()
		local Show = t.fresh(Shared.Lobby.GraphicsShow)
		local area = { w = 1280, h = 720, x = 400, y = 300, aw = 800, ah = 600 }
		local to = Vector3.new(0, 2.75, 0)
		local cf = Show.camera(Vector3.new(0, 4, -13), to, area)
		local p = cf:PointToObjectSpace(to)
		local k = 360 / math.tan(math.rad(Show.FOV / 2))
		t.ok(math.abs(640 + p.X / -p.Z * k - 400) < 12, `x {640 + p.X / -p.Z * k}`)
		t.ok(math.abs(360 - p.Y / -p.Z * k - 300) < 12, `y {360 - p.Y / -p.Z * k}`)
		t.ok(Show.far({ w = 390, h = 844, x = 195, y = 190, aw = 390, ah = 380 }) > Show.far(area), "mais longe quando sobra menos tela")
	end)

	t.test("palco: abre, mostra cada placa, vai embora e não deixa nada para trás", function()
		local Show = t.fresh(Shared.Lobby.GraphicsShow)
		local before = #Workspace:GetChildren()
		local area = { w = 1280, h = 720, x = 402, y = 360, aw = 804, ah = 720 }
		local set = table.clone(Config.DEFAULT)
		local s = Show.new(Workspace, Show.SITE, set, { phone = true, calm = false })
		local ok, err = pcall(function()
			local function run(seconds: number): any
				local look
				for _ = 1, math.floor(seconds * 30) do
					look = s.step(1 / 30, area, false, false)
				end
				return look
			end
			run(Show.MENU_AT)
			s.poke("H")
			t.eq(s.act.id, "subir", "antes da hora ele não responde")
			s.mode = "menu"
			run(1.8)
			t.eq(s.act.id, "parado", "subiu e ficou parado")
			t.ok(s.tip(), "dica")
			for _, d in s.folder:GetDescendants() do
				if d:IsA("BasePart") then
					t.ok(d.Anchored and not d.CanCollide and not d.CanTouch, `{d.Name} solta ou sólida`)
				end
			end
			for _, sign in Config.SIGNS do
				s.change(sign.key, false)
				local look = run(0.5)
				t.eq(s.act.id, Show.moveOf(sign.key, set[sign.key]), `gesto de {sign.key}`)
				t.ok(look.cf.Position == look.cf.Position and look.light > 0, "câmera")
			end
			run(6)
			s.poke("LA")
			t.eq(s.act.id, "soco", "resposta")
			t.ok(not s.tip(), "a dica sai depois do primeiro toque")
			for _ = 1, 8 do
				run(0.5)
				s.poke("T")
			end
			t.eq(s.act.id, "bravo", "toque demais")
			run(8)
			local hits = 0
			for part, name in s.body.hits do
				hits += 1
				t.ok(part.CanQuery and part.Transparency == 1, `alvo {name}`)
			end
			t.eq(hits, 6, "alvos do toque")
			t.ok(s.body.cape and not s.body.cape:HasTag("Cape"), "a capa dele é só dele")
			s.leave()
			run(Show.DOWN)
			t.ok(s.body.hits and s.mode == "out", "saindo")
		end)
		s.destroy()
		t.ok(ok, tostring(err))
		task.wait()
		task.wait()
		t.eq(#Workspace:GetChildren(), before, "sobrou coisa no Workspace")
	end)

	t.test("avenida: tudo tem modelo, o que está perto da pista não a fecha, e o celular desenha menos", function()
		local Road = t.fresh(Shared.Lobby.GraphicsRoad)
		local pc, phone = Road.boxes(false), Road.boxes(true)
		t.ok(#phone < #pc and #pc < 4200, `{#pc} blocos no computador, {#phone} no celular`)
		for i, b in pc do
			t.ok(b.x1 > b.x0 and b.y1 > b.y0 and b.z1 > b.z0, `bloco {i} sem tamanho`)
			t.ok(i == 1 or b.z0 >= pc[i - 1].z0, "do mais perto para o mais longe")
		end
		for _, thing in Road.THINGS do
			t.ok(math.abs(thing.x) >= 10, `{thing.k} no meio da pista`)
		end
		local near, far = Road.lit(Color3.new(0.5, 0.5, 0.5), 0, 0, 30), Road.lit(Color3.new(0.5, 0.5, 0.5), 0, 0, 1430)
		t.ok(near.R > far.R, "o fim da avenida é mais escuro")
	end)

	t.test("distância de desenho: só carros e pessoas, nunca o mapa; valor antigo volta para o limite", function()
		t.ok(Controllers:FindFirstChild("DrawDistanceController") == nil, "o que escondia o mapa saiu")
		local Schema = t.fresh(ServerScriptService.Rules.ProfileSchema)
		local CityConfig = require(Shared.Config.CityConfig) :: any
		local PedRules = require(Shared.City.PedRules) :: any
		t.eq(Config.DEFAULT.drawDistance, CityConfig.Traffic.RenderDistance, "no padrão, os carros vão até onde iam")
		t.ok(Config.DEFAULT.drawDistance >= CityConfig.Pedestrians.Range, "e as pessoas também")
		local old = Schema.migrate({ version = Schema.CURRENT_VERSION, settings = { drawDistance = 1200, shadows = false, quality = 3 } }, {}, 0)
		t.eq(old.settings.drawDistance, 700, "1200 vira 700")
		t.eq(old.settings.shadows, false, "o resto fica")
		t.eq(old.settings.quality, Schema.default({}, 0).settings.quality, "estragado vira o padrão")

		local folder = Instance.new("Folder")
		folder.Parent = Workspace
		local Peds = t.fresh(Controllers.PedestrianController)
		local camera = Workspace.CurrentCamera :: Camera
		local was, how = camera.CFrame, camera.CameraType
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.new(108, 12, 108) -- on the sidewalk
		local at = camera.CFrame.Position
		local ok, err = pcall(function()
			local function around(far: number): (number, number)
				Peds.test.begin(folder, 400, 0, function()
					return 5000
				end, far)
				Peds.test.fill()
				local n, most = 0, 0
				for id in Peds.test.drawn do
					n += 1
					most = math.max(most, ((PedRules.where(id, nil, 5000)) - at).Magnitude)
				end
				return n, most
			end
			local many, wide = around(250)
			local few, short = around(100)
			t.ok(few > 0 and few < many and short <= 109 and wide <= 259, `{few} até {short}, {many} até {wide}`)
		end)
		folder:Destroy()
		camera.CFrame = was
		camera.CameraType = how
		t.ok(ok, tostring(err))
	end)

	t.test("detalhe, partículas e sombras fazem o que a placa diz", function()
		local Street = t.fresh(Controllers.StreetPropController)
		local a, few = Street.reach("High", 20)
		local b, many = Street.reach("High", 160)
		t.ok(b > a * 7 and many > few, "mais longe, mais peças")
		local Q = t.fresh(Shared.Util.Quality)
		t.ok(Q.share("Low") < Q.share("Medium") and Q.share("Medium") < Q.share("High") and Q.share(nil) == 1, "partes")
		Q.set("High")
		Q.dress("Low", false)
		t.ok(Q.dust(10) == 3.5 and Q.dust(1) == 1 and not Q.shadows(), "poucas e sem sombra")
		Q.dress("High", true)
		t.ok(Q.dust(10) == 10 and Q.shadows(), "tudo")
		Q.set("Low")
		t.ok(not Q.shadows(), "no Leve não há sombra")
	end)

	t.test("capa: simples fica dura, detalhada ganha dobras", function()
		local Sim = t.fresh(Shared.Combat.CapeSim)
		local Net = require(Shared.Combat.CapeNet) :: any
		local cape, torso = Sim.new(), CFrame.new(0, 3, 0)
		for i = 1, 120 do
			torso = CFrame.new(0, 3, -i * 0.4)
			Sim.step(cape, 1 / 60, torso, {}, Sim.wind(i / 60, torso.Position, 0.6, 1), 0.05)
		end
		local function off(list: { CFrame }): number
			local sum = 0
			for _, cf in list do
				sum += cf.Position.Magnitude
			end
			return sum
		end
		local plain, folds, hard = {}, {}, {}
		Sim.pose(cape, plain, false, 0)
		Sim.pose(cape, folds, true, 0)
		Sim.pose(cape, hard, false, 1)
		t.ok(off(plain) > 5, "a normal balança")
		t.ok(off(hard) < 0.01, `a simples não sai do lugar ({off(hard)})`)
		local differs = 0
		for i, cf in plain do
			differs += (cf.Position - folds[i].Position).Magnitude
		end
		t.ok(differs > 0.05, "as dobras aparecem")
		t.ok(#plain <= #Net.REST, "ossos")
	end)
end

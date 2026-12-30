--!strict
-- The screens that build themselves (Ui/Kit): every state of the shop, the draw, the result, the names of the arrival and
-- the tips, built for real in a throw-away frame, on a PC, a phone lying down and a phone standing. Nothing is played.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local SCREENS = { { 1280, 720, false }, { 1920, 1080, false }, { 844, 390, true }, { 667, 375, true }, { 390, 844, true }, { 360, 640, true } } :: { { any } }

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local Controllers = StarterPlayer.StarterPlayerScripts.Controllers
	local Kit = require(Shared.Ui.Kit) :: any

	-- Builds in a frame of the size of the screen, looks, and takes it away.
	local function onEach(run: (parent: Frame, view: any, name: string) -> ())
		local gui = Instance.new("ScreenGui")
		gui.Name = "ScreenSpec"
		gui.Enabled = false
		gui.Parent = StarterGui
		local ok, err = pcall(function()
			for _, s in SCREENS do
				local f = Instance.new("Frame")
				f.Size = UDim2.fromOffset(s[1], s[2])
				f.Parent = gui
				run(f, Kit.view(s[1], s[2], s[3]), `{s[1]}x{s[2]}`)
				f:Destroy()
			end
		end)
		gui:Destroy()
		if not ok then
			error(err, 0)
		end
	end

	-- Every button is big enough and whole on the stage (what scrolls is only checked for its size).
	local function look(root: Instance, view: any, name: string): number
		local n = 0
		local function visit(f: Instance, x: number, y: number, scrolls: boolean)
			for _, c in f:GetChildren() do
				if not c:IsA("GuiObject") then
					continue
				end
				local cx, cy = x + c.Position.X.Offset, y + c.Position.Y.Offset
				if c:IsA("TextButton") and c.Name ~= "Tap" then
					n += 1
					local w, h = c.Size.X.Offset, c.Size.Y.Offset
					t.ok(w >= 44 and h >= 44, `{name}: {c.Name} tem {w} x {h}`)
					if not scrolls and c.Visible then
						t.ok(cx >= -0.5 and cy >= -0.5 and cx + w <= view.w + 0.5 and cy + h <= view.h + 0.5, `{name}: {c.Name} sai da tela ({cx}, {cy}, {w} x {h})`)
					end
				end
				visit(c, cx, cy, scrolls or c:IsA("ScrollingFrame"))
			end
		end
		visit(root, 0, 0, false)
		return n
	end

	t.test("palcos: cada tela recebe o seu, sem esticar", function()
		t.eq(Kit.view(1280, 720).device, "pc", "pc")
		t.eq(Kit.view(844, 390, true).device, "land", "celular deitado")
		t.eq(Kit.view(390, 844, true).device, "port", "celular em pé")
		t.eq(Kit.view(1180, 820, true).device, "land", "tablet")
		for _, s in SCREENS do
			local v = Kit.view(s[1], s[2], s[3])
			t.ok(math.abs(v.w * v.scale - s[1]) < 0.01 and math.abs(v.h * v.scale - s[2]) < 0.01, "cobre a tela toda")
		end
	end)

	t.test("sorteio: a fita só freia, para no personagem certo e cabe antes do trem", function()
		local Draw = t.fresh(Controllers.DrawController)
		local Timeline = require(Shared.Lobby.TrainTimeline) :: any
		t.ok(Draw.STAY < Timeline.CAM0, "acaba antes da câmera do trem")
		local last, speed = Draw.at(0), math.huge
		for k = 1, math.floor(Draw.SPIN * 60) do
			local at = Draw.at(k / 60)
			t.ok(at >= last and at - last <= speed + 1e-6, `freia no quadro {k}`)
			last, speed = at, at - last
		end
		for _, id in { "Tyrant", "Butcher", "Comet", "Ember", "Sinister" } do
			t.eq(Draw.card(math.floor(Draw.at(Draw.SPIN) + 0.5), id), id, "para no sorteado")
		end
		onEach(function(parent, view)
			local s = Draw.build(parent, view, "Ember", function()
				return nil
			end)
			s.set(0)
			s.set(Draw.SPIN)
			s.stopped(true)
			t.ok(parent:FindFirstChild("MoveG", true), "golpes do sorteado")
		end)
	end)

	t.test("entrada: nomes do servidor são conferidos e as placas cabem", function()
		local Entrance = t.fresh(Controllers.EntranceController)
		local faces = Entrance.faces({ { uid = 1, name = "A", id = "Ember" }, { uid = 2, name = "B", id = "Nada" }, "x", { uid = 3, id = "Tyrant", skin = 4 } })
		t.eq(#faces, 2, "só as que existem")
		t.eq(faces[2].skin, nil, "skin inválida")
		t.eq(#Entrance.faces(nil), 0, "nada")
		local list = {}
		for i, id in { "Ember", "Tyrant", "Comet", "Butcher", "Ember" } do
			list[i] = { uid = i, name = `Nome comprido {i}`, id = id }
		end
		onEach(function(parent, view, name)
			local root = Kit.root(parent, view, "Stage")
			local plates = Entrance.plates(root, view, list, 2)
			t.eq(#plates, 5, "uma placa para cada")
			for _, p in plates do
				t.ok(p.Position.X.Offset >= 0 and p.Position.Y.Offset >= 0 and p.Position.X.Offset + p.Size.X.Offset <= view.w + 0.5 and p.Position.Y.Offset + p.Size.Y.Offset <= view.h + 0.5, `{name}: placa fora da tela`)
			end
		end)
	end)

	t.test("fim de partida: destaques, linhas do que ganhou e tela em todos os tamanhos", function()
		local Result = t.fresh(Controllers.ResultController)
		local rows = Result.rows({
			{ uid = 7, name = "Eu", team = "Hero", id = "Flare", character = "Fulgor", earned = 370, eliminations = 2, saves = 3, pay = { { key = "Participation", count = 1, paid = 50 }, { key = "Elimination", count = 2, paid = 120 }, { key = "Broken", count = 9, paid = 40 }, 5 } },
			{ uid = 8, name = "Outro", team = "Variant", id = "Ember", character = "Invasor", earned = "muito", eliminations = 1, buildings = 2, broken = 80 },
			"lixo",
		})
		t.eq(#rows, 2, "só linhas válidas")
		t.eq(rows[2].earned, 0, "número inválido vira zero")
		local best = Result.best(rows, 7)
		t.eq(best[1].who, "Você", "mais eliminações")
		t.eq(best[3].who, "Outro", "mais estrago")
		t.eq(#Result.best(Result.rows({ { uid = 1 } }), 1), 0, "ninguém fez nada: sem destaque")
		t.eq(Result.line("Elimination", 1), "1 eliminação", "singular")
		t.eq(Result.line("SavePedestrian", 3), "3 civis salvos", "plural")
		for i = 3, 10 do
			rows[i] = table.clone(rows[2])
			rows[i].uid = 100 + i
		end
		onEach(function(parent, view, name)
			Result.draw(parent, view, "Hero", "TimeUp", rows, 7, true)
			t.ok(look(parent:FindFirstChild("Stage"), view, name) >= 1, "botão de voltar")
			t.eq((parent:FindFirstChild("Sum", true) :: any).Text, "210", "soma")
		end)
	end)

	t.test("dicas: textos por aparelho e o cartão nunca sai da tela nem cobre o botão", function()
		local Tips = t.fresh(Controllers.TipsController)
		t.eq(#Tips.list(true, true), 4, "quatro para quem dirige")
		t.eq(#Tips.list(false, false), 3, "sem carros para quem não dirige")
		t.eq(Tips.list(true, false, true)[4].title, "Luta no ar", "e a luta no ar para quem voa")
		local size = Vector2.new(844, 390)
		for _, r in { Rect.new(18, 236, 154, 372), Rect.new(652, 282, 756, 386), Rect.new(756, 160, 824, 228), Rect.new(430, 6, 550, 62) } do
			local at = Tips.place(r, Vector2.new(290, 142), size)
			t.ok(at.X >= 0 and at.Y >= 0 and at.X + 290 <= size.X and at.Y + 142 <= size.Y, "na tela")
			t.ok(at.X >= r.Max.X or at.X + 290 <= r.Min.X or at.Y >= r.Max.Y or at.Y + 142 <= r.Min.Y, `cobre o botão em {r}`)
		end
		onEach(function(parent, view, name)
			local root = Kit.root(parent, view, "Stage")
			Tips.card(root, view, Tips.list(true, true)[4], 4, 4)
			t.eq(look(root, view, name), 2, "dois botões")
			for _, touch in { true, false } do -- the longest text of all
				local air = Kit.root(parent, view, "Air")
				Tips.card(air, view, Tips.list(touch, false, true)[4], 4, 4)
				t.eq(look(air, view, name), 2, "dois botões")
				air:Destroy()
			end
		end)
	end)

	t.test("loja: uma janela em todos os tamanhos, cada aba e as skins de cada um, com saldo e sem", function()
		local Heroes, Variants = require(Shared.Config.HeroData) :: any, require(Shared.Config.VariantData) :: any
		local Shop = t.fresh(Controllers.ShopController)
		onEach(function(parent, view, name)
			Shop.mount(parent, view)
			local x, y, w, h = Shop.window(view)
			local clear = y * view.scale
			t.ok(clear >= 52, `{name}: a janela fica embaixo dos botões do Roblox ({clear})`)
			t.ok(x >= 8 and x + w <= view.w - 8 and y + h + 4 <= view.h, `{name}: sobra tela em volta ({x}, {y}, {w}, {h})`)
			t.ok(w * h <= view.w * view.h * 0.86, `{name}: não ocupa a tela inteira`)
			for _, credits in { 0, 5000 } do
				Shop.feed({ credits = credits, ownedHeroes = { "Flare" }, equippedHero = "Flare", ownedSkins = {}, equippedSkins = {}, ownedEmotes = {}, emoteWheel = {} }, nil)
				for _, tab in { "Hero", "Variant", "Emote" } do
					Shop.show(tab)
					local root = parent:FindFirstChild("Shop") :: any
					t.ok(look(root, view, `{name} {tab}`) >= 5, "botões")
					t.eq(root:FindFirstChild("TabSkin", true), nil, "sem aba de skins")
					local skins, action = root:FindFirstChild("Skins", true) :: any, root:FindFirstChild("Action", true) :: any
					t.eq(skins ~= nil, tab ~= "Emote", `{name} {tab}: botão Skins`)
					if skins then
						t.ok(skins.Parent == action.Parent and skins.Position.X.Offset + skins.Size.X.Offset <= action.Position.X.Offset and skins.Position.Y == action.Position.Y, `{name}: logo antes de equipar`)
						local moves, last = root:FindFirstChild("Moves", true) :: any, root:FindFirstChild("MoveG", true) :: any
						t.ok(if moves then moves.Position.X.Offset + moves.Size.X.Offset <= skins.Position.X.Offset else last.Position.Y.Offset + last.Size.Y.Offset <= skins.Position.Y.Offset, `{name}: depois dos golpes`)
					end
				end
				for tab, data in { Hero = Heroes, Variant = Variants } do
					for id, def in data do
						Shop.show(tab, id, true)
						local root = parent:FindFirstChild("Shop") :: any
						look(root, view, `{name} skins de {id}`)
						t.eq((root:FindFirstChild("SkinsTitle", true) :: any).Text, `Skins de {def.name}`, "de quem são")
						local seen = {}
						for _, d in root:GetDescendants() do
							if d:IsA("TextLabel") then
								seen[d.Text] = true
							end
						end
						t.ok(seen["Padrão"] and seen["Yourself"], `{name} {id}: a padrão e a Yourself`)
					end
				end
			end
			Shop.step(1 / 60)
			Shop.close()
			t.eq(parent:FindFirstChild("Shop"), nil, "fechou inteira")
		end)
	end)

	t.test("animações do menu: nenhuma falta, todas tocam do começo ao fim e cabem na janela", function()
		local Groups = require(Shared.Config.AnimationData) :: any
		local Stage = t.fresh(Shared.Lobby.AnimationStage)
		local listed: { [string]: boolean } = {}
		for _, g in Groups do
			for _, move in g.list do
				t.eq(listed[move.id], nil, `{move.id} repetida`)
				listed[move.id] = true
				local act = Stage.act(move)
				t.ok(act.seconds > 0.5 and act.seconds < 60, `{move.name}: {act.seconds} s`)
				local cam = Stage.camera(act, 358 / 200, 0) :: CFrame
				local tan = math.tan(math.rad(15))
				for i = 0, 60 do
					local m = act.at(act.seconds * i / 60)
					for _, p in { m.self, if act.leaves then nil else m.mate } do
						local at = CFrame.new(0, 3, 0) * p.T
						t.ok(at.Position == at.Position and at.Y > 0.4, `{move.name}: corpo em {at.Position}`)
						local seen = cam:PointToObjectSpace(at.Position)
						t.ok(seen.Z < 0 and math.abs(seen.Y) < -seen.Z * tan and math.abs(seen.X) < -seen.Z * tan * 358 / 200, `{move.name}: sai da janela em {i}/60`)
					end
					-- slow enough to be a movement, not a jump: compared with a moment just after
					local b = act.at(math.min(act.seconds * i / 60 + 1 / 120, act.seconds))
					t.ok((b.self.T.Position - m.self.T.Position).Magnitude < 0.75, `{move.name}: salto em {i}/60`)
				end
			end
		end
		for id in require(Shared.Combat.Clips) :: any do
			t.ok(listed[id], `clipe {id} fora do menu`)
		end
	end)

	t.test("ajustes: a janela cabe embaixo dos botões do Roblox, e o que não cabe rola", function()
		local Settings = t.fresh(Controllers.SettingsController)
		for _, s in SCREENS do
			local W, H = s[1], s[2]
			local scale, w, h, down = Settings.layout(W, H)
			local top, bottom = H / 2 + down - h * scale / 2, H / 2 + down + h * scale / 2
			t.ok(top >= 52 and bottom <= H - 6, `{W}x{H}: de {top} a {bottom}`)
			t.ok(w * scale <= W - 16, `{W}x{H}: largura {w * scale}`)
			t.ok(44 * scale >= 31, `{W}x{H}: botões grandes o bastante ({44 * scale})`)
			local copy = StarterGui.Settings:Clone()
			copy.Enabled = false
			copy.Name = "SettingsSpec"
			copy.Parent = StarterGui
			Settings.place(copy, W, H)
			local list = copy:FindFirstChild("Rows", true) :: ScrollingFrame
			local taken: { [string]: boolean } = {}
			for _, row in list:GetChildren() do
				if row:IsA("Frame") then
					local at = `{row.Position.X.Offset} {row.Position.Y.Offset}`
					t.ok(not taken[at], `{W}x{H}: {row.Name} por cima de outra`)
					taken[at] = true
					t.ok(row.Position.X.Offset + row.Size.X.Offset <= w and row.Position.Y.Offset + row.Size.Y.Offset <= list.CanvasSize.Y.Offset, `{W}x{H}: {row.Name} dentro`)
				end
			end
			copy:Destroy()
		end
	end)
end

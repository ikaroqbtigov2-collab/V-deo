--!strict
-- Builds ReplicatedStorage.AdminMenu, the test menu. DebugController clones it into the
-- PlayerGui only after the server answered as DebugService (AdminRules decides who).
-- Same look as builders/menus.luau (Theme). A panel on the right, so the game stays visible while testing.
-- The body scrolls; every button is at least 44 px. Run in edit mode; replaces the old one.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function fresh(module: any): any
	local copy = module:Clone()
	copy.Parent = module.Parent -- its relative requires need a parent
	local value = (require :: any)(copy)
	copy:Destroy()
	return value
end
local shared = (ReplicatedStorage :: any).Shared
local Theme = fresh(shared.Ui.Theme)
local HeroData = fresh(shared.Config.HeroData)
local VariantData = fresh(shared.Config.VariantData)
local EconomyConfig = fresh(shared.Config.EconomyConfig)
local Format = fresh(shared.Util.Format)
local AnimationData = fresh(shared.Config.AnimationData)
local Kit = fresh(shared.Ui.Kit)
local C = Theme.color
local SZ = Theme.size
local W = Theme.weight
local LEFT, CENTER = Enum.TextXAlignment.Left, Enum.TextXAlignment.Center

local old = ReplicatedStorage:FindFirstChild("AdminMenu")
if old then
	old:Destroy()
end

local WIDTH = 400
local PAD = 16
local INNER = WIDTH - PAD * 2 - 10 -- room for the scroll bar
local GAP = 8

local function corner(parent: Instance)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, Theme.radius)
	c.Parent = parent
end

local function lip(f: GuiObject, h: number)
	local g = Instance.new("UIGradient")
	g.Name = "Lip"
	g.Rotation = 90
	g.Color = Theme.lipSequence(h)
	g.Parent = f
end

local function box(parent: Instance, name: string, pos: UDim2, size: UDim2, color: Color3?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Position = pos
	f.Size = size
	f.BorderSizePixel = 0
	f.BackgroundTransparency = if color then 0 else 1
	if color then
		f.BackgroundColor3 = color
	end
	f.Parent = parent
	return f
end

local function text(parent: Instance, name: string, value: string, pos: UDim2, size: UDim2, px: number, color: Color3, x: Enum.TextXAlignment, weight: Enum.FontWeight): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.Text = value
	l.FontFace = Font.new(Theme.font, weight)
	l.TextSize = px
	l.TextColor3 = color
	l.TextXAlignment = x
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.Parent = parent
	return l
end

local function button(parent: Instance, name: string, pos: UDim2, size: UDim2, label: string): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Position = pos
	b.Size = size
	b.Text = ""
	b.AutoButtonColor = false
	b.BorderSizePixel = 0
	b.BackgroundColor3 = C.well
	corner(b)
	lip(b, size.Y.Offset)
	text(b, "Label", label, UDim2.fromOffset(0, 0), UDim2.new(1, 0, 1, -Theme.lip), SZ.body, C.cream, CENTER, W.label)
	b.Parent = parent
	return b
end

local gui = Instance.new("ScreenGui")
gui.Name = "AdminMenu"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 18 -- above the HUD, under the settings and the full screens
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function()
	(gui :: any).ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
end)

-- the button that opens it (DebugController moves it on a phone)
local open = button(gui, "Open", UDim2.new(0, 20, 1, -20), UDim2.fromOffset(112, 44), "Teste (F2)")
open.AnchorPoint = Vector2.new(0, 1)
open.BackgroundColor3 = C.enamel

local panel = box(gui, "Panel", UDim2.new(1, -12, 0, 12), UDim2.fromOffset(WIDTH, 690), C.enamel)
panel.AnchorPoint = Vector2.new(1, 0)
panel.Active = true
panel.Visible = false
corner(panel)
local fit = Instance.new("UIScale")
fit.Name = "Fit"
fit.Parent = panel

text(panel, "Title", "Menu de teste", UDim2.fromOffset(PAD, 0), UDim2.fromOffset(260, 40), SZ.title + 3, C.cream, LEFT, W.number)
text(panel, "Status", "", UDim2.fromOffset(PAD, 34), UDim2.new(1, -PAD * 2 - 52, 0, 20), SZ.caption, C.muted, LEFT, W.body)
button(panel, "Close", UDim2.new(1, -56, 0, 8), UDim2.fromOffset(44, 44), "X")
box(panel, "Rule", UDim2.fromOffset(0, 60), UDim2.new(1, 0, 0, 2), C.lip)

local body = Instance.new("ScrollingFrame")
body.Name = "Body"
body.Position = UDim2.fromOffset(0, 62)
body.Size = UDim2.new(1, 0, 1, -62 - 40)
body.BackgroundTransparency = 1
body.BorderSizePixel = 0
body.ScrollBarThickness = 6
body.ScrollBarImageColor3 = C.muted
body.ScrollingDirection = Enum.ScrollingDirection.Y
body.Parent = panel

-- the last answer of the server
box(panel, "FootRule", UDim2.new(0, 0, 1, -40), UDim2.new(1, 0, 0, 2), C.lip)
text(panel, "Answer", "", UDim2.new(0, PAD, 1, -38), UDim2.new(1, -PAD * 2, 0, 36), SZ.caption + 1, C.cream, LEFT, W.body)

local y = 12
local function heading(value: string)
	text(body, "Heading", value, UDim2.fromOffset(PAD, y), UDim2.fromOffset(INNER, 24), SZ.body + 1, C.cream, LEFT, W.label)
	y += 30
end

local function row(names: { { string } }, h: number?): { TextButton }
	local height = h or 44
	local w = (INNER - GAP * (#names - 1)) / #names
	local out = {}
	for i, n in names do
		table.insert(out, button(body, n[1], UDim2.fromOffset(PAD + (i - 1) * (w + GAP), y), UDim2.fromOffset(w, height), n[2]))
	end
	y += height + GAP
	return out
end

-- on/off rows: what it is on the left, its state on the right
local function switches(list: { { string } })
	for _, spec in list do
		local b = button(body, spec[1], UDim2.fromOffset(PAD, y), UDim2.fromOffset(INNER, 44), spec[2])
		local label = b:FindFirstChild("Label") :: TextLabel
		label.TextXAlignment = LEFT
		label.Position = UDim2.fromOffset(14, 0)
		label.Size = UDim2.new(1, -110, 1, -Theme.lip)
		text(b, "Value", "Desligado", UDim2.new(1, -96, 0, 0), UDim2.new(0, 82, 1, -Theme.lip), SZ.body, C.muted, Enum.TextXAlignment.Right, W.label)
		y += 44 + GAP
	end
end

-- every character, heroes first; the square in front is the team's line badge
local people = {}
for team, data in { Hero = HeroData, Variant = VariantData } do
	for id, def in data do
		table.insert(people, { team = team, id = id, name = def.name })
	end
end
table.sort(people, function(a, b)
	if a.team ~= b.team then
		return a.team == "Hero"
	end
	return a.name < b.name
end)

-- Two characters a row; for the bots one, with the button of its skin at its side.
local function characters(role: string)
	local each = if role == "Bot" then 1 else 2
	for i = 1, #people, each do
		local pair = { people[i], if each == 2 then people[i + 1] else nil }
		local names = {}
		for k, p in pair do
			names[k] = { `{role}_{p.id}`, p.name }
		end
		local w = (INNER - GAP) / 2
		for k, p in pair do
			local b = button(body, names[k][1], UDim2.fromOffset(PAD + (k - 1) * (w + GAP), y), UDim2.fromOffset(w, 44), p.name)
			b:SetAttribute("Role", role)
			b:SetAttribute("Team", p.team)
			b:SetAttribute("Id", p.id)
			local badge = box(b, "Badge", UDim2.fromOffset(12, 14), UDim2.fromOffset(14, 14), if p.team == "Hero" then C.hero else C.variant)
			badge.ZIndex = 2
			local label = b:FindFirstChild("Label") :: TextLabel
			label.TextXAlignment = LEFT
			label.Position = UDim2.fromOffset(36, 0)
			label.Size = UDim2.new(1, -40, 1, -Theme.lip)
			if role == "Bot" then
				local skin = button(body, `Skin_{p.id}`, UDim2.fromOffset(PAD + w + GAP, y), UDim2.fromOffset(w, 44), "Skin: Padrão")
				skin:SetAttribute("Role", "Skin")
				skin:SetAttribute("Id", p.id)
			end
		end
		y += 44 + GAP
	end
end

local function note(value: string)
	text(body, "Note", value, UDim2.fromOffset(PAD, y - 6), UDim2.fromOffset(INNER, 22), SZ.caption, C.muted, LEFT, W.body)
	y += 20
end

heading("Seu personagem")
characters("Me")
switches({ { "Neutral", "Time neutro" } })
note("Os bots ignoram você. Vale com herói e com variante")
y += 8
row({ { "Door", "Entrar sozinho na partida" } })
row({ { "Respawn", "Renascer" }, { "GoTo", "Ir até alguém" } })
row({ { "StartNow", "Chamar o trem agora" } })
row({ { "Stop", "Encerrar para todos" } })
y += 12

heading("Guerra bot")
note("A câmera filma ao vivo os bots brigando entre si")
y += 4
row({ { "BotWar", "Assistir às brigas" } })
y += 12

heading("Animações, só para você")
note("Cenas em tela cheia")
row({ { "SeeEntrance", "Entrada das variantes" }, { "SeeDraw", "Roleta do sorteio" } })
row({ { "SeeTrain", "Trem chegando" }, { "SeeBoarding", "Embarque" }, { "SeeTrainLeave", "Trem saindo" } })
row({ { "SeeResult", "Fim de partida" }, { "SeeWheel", "Roleta de emotes" } })
row({ { "SeeTips", "Dicas do começo" } })
y += 10
note("Personagens e veículos. Arraste para virar")
local groups, kinds = {}, #AnimationData
for i, g in AnimationData do
	table.insert(groups, { `Anim_{g.id}`, g.name })
	if #groups == 3 or i == kinds then
		row(groups)
		groups = {}
	end
end
local view = Kit.window(body, "AnimView", PAD, y, INNER, 200) -- with its buttons it fits the menu of a phone lying down
corner(view)
view.BackgroundColor3 = Color3.fromRGB(70, 84, 90) -- dark costumes must show
y += 200 + GAP
text(view, "AnimName", "", UDim2.fromOffset(12, 6), UDim2.fromOffset(INNER - 24, 24), SZ.body, C.cream, LEFT, W.label)
row({ { "AnimBack", "Anterior" }, { "AnimPlay", "Repetir" }, { "AnimNext", "Próxima" } })
row({ { "Speed_Full", "Normal" }, { "Speed_Half", "Metade" }, { "Speed_Quarter", "Um quarto" } })
row({ { "AnimWho", "Boneco" } })
y += 12

heading("Créditos e loja")
text(body, "Balance", "", UDim2.fromOffset(PAD, y - 6), UDim2.fromOffset(INNER, 22), SZ.caption, C.muted, LEFT, W.body)
y += 22
local gifts = {}
for _, amount in EconomyConfig.TestGifts do
	table.insert(gifts, { `Give{amount}`, `+{Format.number(amount)}` })
end
for i, b in row(gifts) do
	b:SetAttribute("Amount", EconomyConfig.TestGifts[i])
end
switches({ { "ShopFree", "Loja de graça" } })
row({ { "Unlock", "Pegar tudo da loja" } })
row({ { "StartOver", "Zerar créditos e compras" } })
y += 12

heading("Colocar um bot")
text(body, "Note", "Toque no nome para colocar. Ao lado, a skin que ele vai usar", UDim2.fromOffset(PAD, y - 6), UDim2.fromOffset(INNER, 22), SZ.caption, C.muted, LEFT, W.body)
y += 22
characters("Bot")
text(body, "BotCount", "Nenhum bot na partida", UDim2.fromOffset(PAD, y - 2), UDim2.fromOffset(INNER, 22), SZ.caption, C.muted, LEFT, W.body)
y += 26
text(body, "BotPicked", "", UDim2.fromOffset(PAD, y), UDim2.fromOffset(INNER, 22), SZ.caption + 1, C.cream, LEFT, W.body)
y += 28
row({ { "BotOther", "Outro bot" }, { "BotDress", "Trocar a skin" } })
row({ { "Mode_Still", "Parados" }, { "Mode_Walk", "Andando" }, { "Mode_Fight", "Lutando" } })
row({ { "Gather", "Trazer aqui" }, { "RemoveOne", "Tirar um" }, { "RemoveAll", "Tirar todos" } })
switches({ { "BotsImmortal", "Bots não morrem" } })
y += 12

heading("Ajudas")
switches({
	{ "Immortal", "Vida infinita" },
	{ "Strong", "Um golpe derruba" },
	{ "Free", "Sem recarga, especial cheio" },
	{ "Endless", "Partida sem fim" },
})
row({ { "Heal", "Encher a vida" } })
y += 12

heading("Cidade")
row({ { "Time_Day", "Dia" }, { "Time_Sunset", "Entardecer" }, { "Time_Night", "Noite" } })
row({ { "Bring_car", "Carro" }, { "Bring_van", "Van" }, { "Bring_truck", "Caminhão" }, { "Bring_bus", "Ônibus" } })
row({ { "Civilian", "Chamar um civil" } })
row({ { "Ignite", "Incendiar um prédio" }, { "Demolish", "Derrubar um prédio" } })
row({ { "Repair", "Consertar os prédios" } })
y += 12

heading("Som")
text(body, "SoundName", "", UDim2.fromOffset(PAD, y), UDim2.fromOffset(INNER, 22), SZ.caption + 1, C.cream, LEFT, W.body)
y += 28
row({ { "SoundBack", "Anterior" }, { "SoundPlay", "Tocar" }, { "SoundNext", "Próximo" } })
body.CanvasSize = UDim2.fromOffset(0, y + 8)

gui.Parent = ReplicatedStorage
return { height = y, instances = #gui:GetDescendants() }

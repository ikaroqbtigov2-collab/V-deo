--!strict
-- Builds StarterGui.HUD and StarterGui.Transition.
-- HudController / CityHudController / SpectateController / TrainController bind to these names.
-- Look: station enamel signs (see ReplicatedStorage.Shared.Ui.Theme). Opaque green-black plates
-- with a darker bottom lip, cream sentence-case lettering, amber only for live numbers (like the
-- departures board), hero blue / variant red as solid "line badges". One family: Builder Sans.
-- Laid out in 1280x720 offsets; every top-level group has a UIScale named "Fit" that HudController
-- sets from the screen size. Mobile: ScreenInsets = CoreUISafeInsets, every button >= 44 px.
-- Run in edit mode (run_luau); it replaces any HUD / Transition already in StarterGui.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

-- a clone, so an edited Theme is read fresh (edit-mode require caches modules)
local themeModule = (ReplicatedStorage :: any).Shared.Ui.Theme:Clone()
local Theme = require(themeModule) :: any
themeModule:Destroy()
local C = Theme.color
local SZ = Theme.size
local W = Theme.weight

for _, n in { "HUD", "Transition" } do
	local old = StarterGui:FindFirstChild(n)
	if old then
		old:Destroy()
	end
end

local gui = Instance.new("ScreenGui")
gui.Name = "HUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 5
pcall(function()
	(gui :: any).ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
end)

-- Kit -------------------------------------------------------------------------------------------

local LEFT, RIGHT, CENTER = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right, Enum.TextXAlignment.Center

local function corner(parent: Instance, px: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = parent
end

local function box(parent: Instance, name: string, pos: UDim2, size: UDim2, color: Color3?, alpha: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Position = pos
	f.Size = size
	f.BorderSizePixel = 0
	if color then
		f.BackgroundColor3 = color
		f.BackgroundTransparency = alpha or 0
	else
		f.BackgroundTransparency = 1
	end
	f.Parent = parent
	return f
end

-- the darker bottom lip of a plate `h` px tall (multiplies the plate colour)
local function lip(f: GuiObject, h: number)
	local g = Instance.new("UIGradient")
	g.Name = "Lip"
	g.Rotation = 90
	g.Color = Theme.lipSequence(h)
	g.Parent = f
end

-- an enamel sign plate
local function plate(parent: Instance, name: string, pos: UDim2, size: UDim2, h: number, color: Color3?): Frame
	local f = box(parent, name, pos, size, color or C.enamel)
	corner(f, Theme.radius)
	lip(f, h)
	return f
end

-- a solid square mark (team, key, category)
local function badge(parent: Instance, name: string, pos: UDim2, px: number, color: Color3): Frame
	return box(parent, name, pos, UDim2.fromOffset(px, px), color)
end

-- top-level group, anchored to a screen edge, with its own "Fit" scale
local function group(name: string, anchor: Vector2, pos: UDim2, size: UDim2): Frame
	local f = box(gui, name, pos, size)
	f.AnchorPoint = anchor
	local s = Instance.new("UIScale")
	s.Name = "Fit"
	s.Parent = f
	return f
end

type TextOpts = { size: number?, color: Color3?, x: Enum.TextXAlignment?, weight: Enum.FontWeight?, wrap: boolean? }

local function text(parent: Instance, name: string, value: string, pos: UDim2, size: UDim2, o: TextOpts): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.Text = value
	l.FontFace = Font.new(Theme.font, o.weight or W.body)
	l.TextSize = o.size or SZ.body
	l.TextColor3 = o.color or C.cream
	l.TextXAlignment = o.x or LEFT
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.TextWrapped = o.wrap == true
	l.TextTruncate = if o.wrap then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd
	l.Parent = parent
	return l
end

local function t(size: number, color: Color3?, x: Enum.TextXAlignment?, weight: Enum.FontWeight?): TextOpts
	return { size = size, color = color, x = x, weight = weight }
end

local function button(parent: Instance, name: string, pos: UDim2, size: UDim2, h: number, color: Color3?): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Position = pos
	b.Size = size
	b.Text = ""
	b.AutoButtonColor = false
	b.BorderSizePixel = 0
	b.BackgroundColor3 = color or C.enamel
	corner(b, Theme.radius)
	lip(b, h)
	b.Parent = parent
	return b
end

local function list(parent: Instance, dir: Enum.FillDirection, padding: number, h: Enum.HorizontalAlignment?, v: Enum.VerticalAlignment?): UIListLayout
	local l = Instance.new("UIListLayout")
	l.FillDirection = dir
	l.Padding = UDim.new(0, padding)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.HorizontalAlignment = h or Enum.HorizontalAlignment.Left
	l.VerticalAlignment = v or Enum.VerticalAlignment.Top
	l.Parent = parent
	return l
end

-- Pictograms, drawn with frames (no image uploads, no emoji) --------------------------------------

local function outline(f: GuiObject, ink: Color3)
	local st = Instance.new("UIStroke")
	st.Color = ink
	st.Thickness = 1.5
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = f
end

local function iconTicket(parent: Instance, ink: Color3)
	local body = box(parent, "Ticket", UDim2.fromOffset(6, 11), UDim2.fromOffset(22, 13))
	outline(body, ink)
	box(body, "Perf", UDim2.fromOffset(14, 2), UDim2.fromOffset(1, 9), ink)
end

local function iconLocker(parent: Instance, ink: Color3)
	local door = box(parent, "Locker", UDim2.fromOffset(10, 7), UDim2.fromOffset(14, 20))
	outline(door, ink)
	for i = 1, 2 do
		box(door, `Vent{i}`, UDim2.fromOffset(4, 3 + (i - 1) * 3), UDim2.fromOffset(6, 1), ink)
	end
	box(door, "Handle", UDim2.fromOffset(10, 11), UDim2.fromOffset(1, 4), ink)
end

local function iconSliders(parent: Instance, ink: Color3)
	for i, knobX in { 3, 12, 7 } do
		local y = 9 + (i - 1) * 7
		box(parent, `Rail{i}`, UDim2.fromOffset(6, y + 2), UDim2.fromOffset(22, 1), ink)
		box(parent, `Knob{i}`, UDim2.fromOffset(6 + knobX, y), UDim2.fromOffset(3, 5), ink)
	end
end

-- Lobby: departures board (top centre) ------------------------------------------------------------

local status = group("LobbyStatus", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 14), UDim2.fromOffset(400, 72))
local sp = plate(status, "Panel", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 72)
local led = box(sp, "Board", UDim2.fromOffset(8, 8), UDim2.fromOffset(84, 53), C.well)
corner(led, Theme.radius - 1)
text(led, "StatusCount", "1/2", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), t(SZ.number, C.amber, CENTER, W.number))
text(sp, "StatusLabel", "Esperando mais gente", UDim2.fromOffset(106, 11), UDim2.fromOffset(282, 24), t(SZ.title, C.cream, LEFT, W.label))
text(sp, "StatusHint", "A partida sai com 2 jogadores", UDim2.fromOffset(106, 35), UDim2.fromOffset(282, 18), t(SZ.caption, C.muted, LEFT))
local bar = box(sp, "StatusBar", UDim2.fromOffset(106, 57), UDim2.fromOffset(282, 4), C.well)
box(bar, "StatusFill", UDim2.fromScale(0, 0), UDim2.fromScale(0.5, 1), C.amber)

-- Match: scoreboard (top centre) -------------------------------------------------------------------

local top = group("MatchTop", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 12), UDim2.fromOffset(392, 56))
local board = plate(top, "Board", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 56)
local function teamSide(prefix: string, color: Color3, title: string, right: boolean)
	local x = if right then 392 - 48 - 6 else 6
	local b = badge(board, `{prefix}Badge`, UDim2.fromOffset(x, 4), 45, color)
	text(b, `{prefix}Value`, "0", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), t(SZ.number, C.cream, CENTER, W.number))
	local lx = if right then 392 - 60 - 92 else 60
	local align = if right then RIGHT else LEFT
	text(board, `{prefix}Label`, title, UDim2.fromOffset(lx, 9), UDim2.fromOffset(92, 18), t(SZ.body, C.cream, align, W.label))
	text(board, `{prefix}Total`, "de 0", UDim2.fromOffset(lx, 27), UDim2.fromOffset(92, 16), t(SZ.caption, C.muted, align))
end
teamSide("Heroes", C.hero, "Heróis", false)
teamSide("Variants", C.variant, "Variantes", true)
local center = box(board, "Center", UDim2.fromOffset(152, 0), UDim2.fromOffset(88, 53))
text(center, "TimerLabel", "--:--", UDim2.fromOffset(0, 6), UDim2.new(1, 0, 0, 28), t(SZ.number, C.amber, CENTER, W.number))
text(center, "PhaseLabel", "Partida", UDim2.fromOffset(0, 33), UDim2.new(1, 0, 0, 14), t(SZ.caption, C.muted, CENTER))

-- News (match, under the scoreboard; CityHudController). A cream service notice. -------------------

local news = group("NewsBanner", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 76), UDim2.fromOffset(540, 36))
local np = box(news, "Panel", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), C.cream)
corner(np, Theme.radius)
np.ClipsDescendants = true
local kind = box(np, "NewsKickerBox", UDim2.fromScale(0, 0), UDim2.new(0, 8, 1, 0), C.variant)
kind.BorderSizePixel = 0
text(np, "NewsKicker", "Centro", UDim2.fromOffset(20, 0), UDim2.new(0, 110, 1, 0), t(SZ.caption, C.inkMuted, LEFT, W.label))
text(np, "NewsText", "", UDim2.fromOffset(132, 0), UDim2.new(1, -144, 1, 0), t(SZ.body, C.ink, LEFT, W.label))
news.Visible = false

-- Credits (top right) ----------------------------------------------------------------------------

local credits = group("CreditsPanel", Vector2.new(1, 0), UDim2.new(1, -16, 0, 14), UDim2.fromOffset(148, 44))
local cp = plate(credits, "Panel", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 44)
text(cp, "CreditsValue", "...", UDim2.fromOffset(12, 3), UDim2.new(1, -24, 0, 24), t(SZ.number - 2, C.amber, LEFT, W.number))
text(cp, "CreditsLabel", "créditos", UDim2.fromOffset(12, 24), UDim2.new(1, -24, 0, 15), t(SZ.caption, C.muted, LEFT))

-- Lobby: wayfinding sign (left). One plate, three rows: Loja is the primary. ----------------------

local nav = group("Nav", Vector2.new(0, 0.5), UDim2.new(0, 20, 0.46, 0), UDim2.fromOffset(212, 3 * 56 + 2 * 2 + 3))
local navPlate = plate(nav, "Sign", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 3 * 56 + 7)
local function navRow(name: string, i: number, title: string, primary: boolean, draw: (Frame) -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.AutoButtonColor = false
	b.BorderSizePixel = 0
	b.BackgroundColor3 = C.enamel
	b.BackgroundTransparency = 1
	b.Position = UDim2.fromOffset(0, (i - 1) * 58)
	b.Size = UDim2.fromOffset(212, 56)
	corner(b, Theme.radius)
	b.Parent = navPlate
	local mark = box(b, "Mark", UDim2.fromOffset(12, 10), UDim2.fromOffset(34, 36))
	draw(mark)
	text(b, "Title", title, UDim2.fromOffset(58, 0), UDim2.new(1, -66, 1, 0), t(SZ.title, if primary then C.cream else C.muted, LEFT, W.label))
	if i > 1 then
		box(navPlate, `Divider{i}`, UDim2.fromOffset(10, (i - 1) * 58 - 2), UDim2.fromOffset(192, 2), C.lip)
	end
	return b
end
navRow("ShopButton", 1, "Loja", true, function(m)
	iconTicket(m, C.amber)
end)
navRow("InventoryButton", 2, "Inventário", false, function(m)
	iconLocker(m, C.muted)
end)
navRow("SettingsButton", 3, "Ajustes", false, function(m)
	iconSliders(m, C.muted)
end)

-- Character: name, health, charge, 4 ability slots (bottom centre) --------------------------------

local SLOT_W, SLOT_H, SLOT_GAP = 110, 90, 8
local CHAR_W = 4 * SLOT_W + 3 * SLOT_GAP
local char = group("Character", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -16), UDim2.fromOffset(CHAR_W, 200))
list(char, Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Bottom)

local nameRow = box(char, "NameRow", UDim2.new(), UDim2.fromOffset(CHAR_W, 30))
nameRow.LayoutOrder = 1
local charName = text(nameRow, "CharName", "Fulgor", UDim2.fromOffset(0, 0), UDim2.fromOffset(300, 30), t(SZ.number - 2, C.cream, LEFT, W.number))
charName.TextStrokeColor3 = C.lip
charName.TextStrokeTransparency = 0.55
charName.AutomaticSize = Enum.AutomaticSize.X
charName.Size = UDim2.fromOffset(0, 30)
-- the role is a small line badge after the name (HudController moves it and sets its colour)
local role = text(nameRow, "CharRole", "Herói", UDim2.fromOffset(0, 5), UDim2.fromOffset(60, 22), t(SZ.caption, C.cream, CENTER, W.label))
role.BackgroundTransparency = 0
role.BackgroundColor3 = C.hero
role.AutomaticSize = Enum.AutomaticSize.X
local rolePad = Instance.new("UIPadding")
rolePad.PaddingLeft = UDim.new(0, 8)
rolePad.PaddingRight = UDim.new(0, 8)
rolePad.Parent = role
corner(role, 1)
role:SetAttribute("Gap", 10) -- HudController places it after CharName
local livesRow = box(nameRow, "LivesRow", UDim2.new(1, -110, 0, 0), UDim2.fromOffset(110, 30))
local livesLabel = text(livesRow, "LivesLabel", "Vidas", UDim2.fromOffset(0, 0), UDim2.fromOffset(50, 30), t(SZ.caption, C.cream, RIGHT, W.label))
livesLabel.TextStrokeColor3 = C.lip
livesLabel.TextStrokeTransparency = 0.55
for i = 1, 3 do
	local heart = badge(livesRow, `Heart{i}`, UDim2.fromOffset(58 + (i - 1) * 18, 8), 14, C.cream)
	local s = Instance.new("UIStroke")
	s.Name = "Stroke"
	s.Color = C.cream
	s.Thickness = 2
	s.Transparency = 1
	s.Parent = heart
end
livesRow.Visible = false

local health = box(char, "HealthBar", UDim2.new(), UDim2.fromOffset(CHAR_W, 16), C.well)
health.LayoutOrder = 2
corner(health, 2)
-- the ghost shows the size of a hit, then drains (HudController)
local ghost = box(health, "HealthGhost", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), C.variantText)
corner(ghost, 2)
local fill = box(health, "HealthFill", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), C.cream)
corner(fill, 2)
text(health, "HealthText", "", UDim2.fromOffset(8, 0), UDim2.new(0, 80, 1, 0), t(SZ.caption, C.ink, LEFT, W.number))
health.Visible = false

local reveal = box(char, "RevealRow", UDim2.new(), UDim2.fromOffset(CHAR_W, 18))
reveal.LayoutOrder = 3
text(reveal, "RevealLabel", "", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), t(SZ.caption, C.variantText, LEFT, W.label))
reveal.Visible = false

local charge = box(char, "ChargeRow", UDim2.new(), UDim2.fromOffset(CHAR_W, 16))
charge.LayoutOrder = 4
local chargeLabel = text(charge, "ChargeLabel", "Carga do especial", UDim2.fromOffset(0, 0), UDim2.fromOffset(130, 16), t(SZ.caption, C.cream, LEFT, W.label))
chargeLabel.TextStrokeColor3 = C.lip
chargeLabel.TextStrokeTransparency = 0.55
local track = box(charge, "ChargeTrack", UDim2.fromOffset(136, 5), UDim2.new(1, -186, 0, 6), C.well)
corner(track, 1)
box(track, "ChargeFill", UDim2.fromScale(0, 0), UDim2.fromScale(0, 1), C.amber)
local chargeText = text(charge, "ChargeText", "0%", UDim2.new(1, -44, 0, 0), UDim2.fromOffset(44, 16), t(SZ.caption, C.amber, RIGHT, W.number))
chargeText.TextStrokeColor3 = C.lip
chargeText.TextStrokeTransparency = 0.55
charge.Visible = false

-- laser heroes only: how hot the eyes are (HudController; the tick marks where they start to smoke)
local heat = box(char, "HeatRow", UDim2.new(), UDim2.fromOffset(CHAR_W, 16))
heat.LayoutOrder = 5
local heatLabel = text(heat, "HeatLabel", "Calor dos olhos", UDim2.fromOffset(0, 0), UDim2.fromOffset(130, 16), t(SZ.caption, C.cream, LEFT, W.label))
heatLabel.TextStrokeColor3 = C.lip
heatLabel.TextStrokeTransparency = 0.55
local heatTrack = box(heat, "HeatTrack", UDim2.fromOffset(136, 5), UDim2.new(1, -186, 0, 6), C.well)
corner(heatTrack, 1)
box(heatTrack, "HeatFill", UDim2.fromScale(0, 0), UDim2.fromScale(0, 1), C.variant)
box(heatTrack, "HeatMark", UDim2.new(0.7, -1, 0, -2), UDim2.new(0, 2, 1, 4), C.cream, 0.35)
local heatText = text(heat, "HeatText", "0%", UDim2.new(1, -44, 0, 0), UDim2.fromOffset(44, 16), t(SZ.caption, C.variantText, RIGHT, W.number))
heatText.TextStrokeColor3 = C.lip
heatText.TextStrokeTransparency = 0.55
heat.Visible = false

local slots = box(char, "Slots", UDim2.new(), UDim2.fromOffset(CHAR_W, SLOT_H))
slots.LayoutOrder = 6
list(slots, Enum.FillDirection.Horizontal, SLOT_GAP, Enum.HorizontalAlignment.Center)
for i, key in { "Q", "E", "R", "G" } do
	local ult = i == 4
	local s = plate(slots, `Slot{i}`, UDim2.new(), UDim2.fromOffset(SLOT_W, SLOT_H), SLOT_H)
	s.LayoutOrder = i
	s.ClipsDescendants = true
	-- cooldown shade drops from the top (HudController sets its height); the special fills amber
	local cd = box(s, "Cooldown", UDim2.fromScale(0, if ult then 1 else 0), UDim2.fromScale(1, 0), if ult then C.amber else C.scrim, if ult then 0.8 else 0.35)
	cd.AnchorPoint = Vector2.new(0, if ult then 1 else 0)
	local keyBadge = box(s, "KeyBadge", UDim2.fromOffset(8, 8), UDim2.fromOffset(24, 22), C.well)
	text(keyBadge, "Num", key, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), t(SZ.caption, if ult then C.amber else C.muted, CENTER, W.label))
	local cdt = text(s, "CooldownText", "", UDim2.new(1, -60, 0, 6), UDim2.fromOffset(52, 30), t(SZ.number, C.amber, RIGHT, W.number))
	cdt.Visible = false
	-- name sits low; HudController lifts it when the "Só na partida" note shows
	local nm = text(s, "AbilityName", "", UDim2.fromOffset(10, 44), UDim2.new(1, -20, 0, 38), t(SZ.body, C.cream, LEFT, W.label))
	nm.TextWrapped = true
	nm.TextTruncate = Enum.TextTruncate.None
	nm.TextYAlignment = Enum.TextYAlignment.Bottom
	if ult then
		local note = text(s, "Note", "Só na partida", UDim2.new(0, 10, 1, -21), UDim2.new(1, -20, 0, 14), t(SZ.caption, C.muted, LEFT))
		note.Visible = false
	end
end

-- Match: PC control hints (bottom right) ---------------------------------------------------------

local controls = group("Controls", Vector2.new(1, 1), UDim2.new(1, -18, 1, -20), UDim2.fromOffset(204, 208))
local cpan = plate(controls, "Panel", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 208)
-- two lists on the same plate: on foot, and at the wheel
local function hints(name: string, list: { { string } })
	local holder = box(cpan, name, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
	for i, pair in list do
		local row = box(holder, `Hint{i}`, UDim2.fromOffset(10, 10 + (i - 1) * 24), UDim2.fromOffset(184, 21))
		local chip = box(row, "Chip", UDim2.fromOffset(0, 0), UDim2.fromOffset(62, 21), C.well)
		corner(chip, 2)
		text(chip, "Key", pair[1], UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), t(SZ.caption, C.cream, CENTER, W.label))
		text(row, pair[3] or "Action", pair[2], UDim2.fromOffset(70, 0), UDim2.fromOffset(114, 21), t(SZ.caption, C.cream, LEFT))
	end
	return holder
end
hints("WalkHints", {
	{ "M1", "Golpe" },
	{ "F", "Bloquear" },
	{ "Ctrl", "Esquivar · no ar, Impulso" },
	{ "Shift", "Travar câmera" },
	{ "2× Espaço", "Voar" },
	{ "C", "Descer voando" },
	{ "T", "Entrar no carro" },
	{ "V", "Pegar e jogar carro", "CarHint" },
})
hints("DriveHints", {
	{ "W S", "Acelerar, frear e ré" },
	{ "A D", "Virar" },
	{ "Espaço", "Freio de mão" },
	{ "Botão dir.", "Olhar em volta" },
	{ "T", "Sair do carro" },
	{ "Q", "Atirar da janela", "ShootHint" },
	{ "R", "Saltar pelo teto", "RoofHint" },
}).Visible = false
hints("LiftHints", {
	{ "Q", "Atirar", "LiftShootHint" },
	{ "E", "Raio", "LiftBeamHint" },
	{ "R", "Saltar para cima", "LiftJumpHint" },
	{ "T", "Soltar e saltar" },
}).Visible = false
controls.Visible = false

-- Match: the key for what can be done right here (HudController.prompt), over the character block ---------

local prompt = group("KeyPrompt", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -226), UDim2.fromOffset(216, 40))
local ppan = plate(prompt, "PromptPlate", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 40)
local pchip = box(ppan, "Chip", UDim2.fromOffset(6, 6), UDim2.fromOffset(34, 28), C.well)
corner(pchip, 2)
text(pchip, "PromptKey", "T", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), t(SZ.body, C.amber, CENTER, W.label))
text(ppan, "PromptText", "Aceitar carona", UDim2.fromOffset(52, 0), UDim2.new(1, -60, 1, 0), t(SZ.body, C.cream, LEFT, W.label))
prompt.Visible = false

-- Match, at the wheel: speed and bodywork (bottom left; on phones between the thumbs) ------------------

local drivePlate = group("DrivePlate", Vector2.new(0, 1), UDim2.new(0, 18, 1, -20), UDim2.fromOffset(168, 74))
local dpan = plate(drivePlate, "Panel", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 74)
text(dpan, "DriveSpeed", "0", UDim2.fromOffset(12, 6), UDim2.fromOffset(62, 38), t(SZ.number + 8, C.cream, RIGHT, W.number))
text(dpan, "DriveUnit", "km/h", UDim2.fromOffset(80, 18), UDim2.fromOffset(50, 22), t(SZ.body, C.muted, LEFT, W.label))
local dlife = box(dpan, "DriveLife", UDim2.fromOffset(12, 52), UDim2.fromOffset(144, 8), C.well)
box(dlife, "DriveLifeFill", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), C.cream)
drivePlate.Visible = false

-- Lobby: last match (bottom right) -----------------------------------------------------------------

local last = group("LastMatch", Vector2.new(1, 1), UDim2.new(1, -20, 1, -24), UDim2.fromOffset(250, 66))
local lp = plate(last, "Panel", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 66)
box(lp, "Team", UDim2.fromOffset(0, 0), UDim2.new(0, 6, 1, 0), C.hero)
text(lp, "LastMatchTitle", "Última partida", UDim2.fromOffset(18, 8), UDim2.fromOffset(220, 16), t(SZ.caption, C.muted, LEFT))
text(lp, "LastMatchText", "", UDim2.fromOffset(18, 24), UDim2.fromOffset(220, 20), t(SZ.title, C.cream, LEFT, W.label))
text(lp, "LastMatchSub", "", UDim2.fromOffset(18, 44), UDim2.fromOffset(220, 16), t(SZ.caption, C.amber, LEFT, W.label))
last.Visible = false

-- Minimap (match, left; CityHudController builds the cells and tweens the size) -------------------

local minimap = group("Minimap", Vector2.zero, UDim2.fromOffset(12, 58), UDim2.fromOffset(160, 176))
local mm = minimap
mm.BackgroundColor3 = C.enamel
mm.BackgroundTransparency = 0
corner(mm, Theme.radius)
lip(mm, 176)
text(mm, "MapTitle", "Centro", UDim2.fromOffset(8, 3), UDim2.new(1, -16, 0, 18), t(SZ.caption, C.cream, LEFT, W.label))
local cells = box(mm, "MapCells", UDim2.fromOffset(7, 23), UDim2.new(1, -14, 1, -31), C.well)
local aspect = Instance.new("UIAspectRatioConstraint")
aspect.AspectRatio = 1
aspect.Parent = cells
local dot = badge(cells, "MapPlayerDot", UDim2.fromScale(0.5, 0.5), 8, C.amber)
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.ZIndex = 4
local mapButton = Instance.new("TextButton")
mapButton.Name = "MapButton"
mapButton.BackgroundTransparency = 1
mapButton.Text = ""
mapButton.Size = UDim2.fromScale(1, 1)
mapButton.ZIndex = 5
mapButton.Parent = mm
minimap.Visible = false

-- Toasts (right; they slide in from the edge) -----------------------------------------------------

local toasts = group("Toasts", Vector2.new(1, 0), UDim2.new(1, -16, 0, 140), UDim2.fromOffset(260, 230))
list(toasts, Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Right)
local toastSlot = box(toasts, "ToastTemplate", UDim2.new(), UDim2.fromOffset(260, 36))
toastSlot.ClipsDescendants = false
local toast = plate(toastSlot, "Plate", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 36)
box(toast, "Stripe", UDim2.fromScale(0, 0), UDim2.new(0, 6, 1, 0), C.amber)
text(toast, "Text", "", UDim2.fromOffset(18, 0), UDim2.new(1, -26, 1, 0), t(SZ.body, C.cream, LEFT, W.label))
toastSlot.Visible = false

-- Phase banner (centre): a cream sign that drops in -------------------------------------------------

local banner = group("Banner", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.4), UDim2.fromOffset(520, 94))
local pop = Instance.new("UIScale") -- HudController animates this one; "Fit" stays for the screen size
pop.Name = "Pop"
local bp = plate(banner, "Panel", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 94)
pop.Parent = bp
box(bp, "Rule", UDim2.fromScale(0, 0), UDim2.new(0, 6, 1, 0), C.amber)
text(bp, "BannerText", "Intervalo", UDim2.fromOffset(28, 14), UDim2.new(1, -52, 0, 40), t(SZ.display, C.cream, LEFT, W.number))
text(bp, "BannerSub", "", UDim2.fromOffset(28, 54), UDim2.new(1, -52, 0, 22), t(SZ.body, C.muted, LEFT))
banner.Visible = false

-- Variant roulette (centre) ----------------------------------------------------------------------

local roulette = group("Roulette", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(400, 128))
local rp = plate(roulette, "Panel", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 128)
box(rp, "Rule", UDim2.fromScale(0, 0), UDim2.new(0, 6, 1, 0), C.variant)
text(rp, "RouletteTitle", "Sua variante", UDim2.fromOffset(32, 14), UDim2.new(1, -56, 0, 18), t(SZ.body, C.muted, LEFT, W.label))
local rname = text(rp, "RouletteName", "...", UDim2.fromOffset(32, 36), UDim2.new(1, -56, 0, 46), t(SZ.display + 4, C.cream, LEFT, W.number))
rname.ClipsDescendants = true
text(rp, "RouletteStyle", "", UDim2.fromOffset(32, 86), UDim2.new(1, -56, 0, 22), t(SZ.body, C.cream, LEFT))
roulette.Visible = false

-- Result (centre, Result phase) ------------------------------------------------------------------

local result = group("ResultPanel", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(540, 384))
local rs = plate(result, "Panel", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 384)
box(rs, "ResultRule", UDim2.fromOffset(0, 0), UDim2.new(0, 6, 1, 0), C.amber)
text(rs, "ResultTitle", "Heróis venceram", UDim2.fromOffset(34, 18), UDim2.new(1, -58, 0, 40), t(SZ.display, C.cream, LEFT, W.number))
text(rs, "ResultReason", "", UDim2.fromOffset(34, 58), UDim2.new(1, -58, 0, 20), t(SZ.body, C.muted, LEFT))
text(rs, "ResultEarned", "", UDim2.fromOffset(34, 84), UDim2.new(1, -58, 0, 24), t(SZ.title, C.amber, LEFT, W.number))
local header = box(rs, "ResultHeader", UDim2.fromOffset(34, 122), UDim2.new(1, -58, 0, 18))
text(header, "H1", "Jogador", UDim2.fromOffset(16, 0), UDim2.fromOffset(180, 18), t(SZ.caption, C.muted, LEFT))
text(header, "H2", "Personagem", UDim2.fromOffset(204, 0), UDim2.fromOffset(150, 18), t(SZ.caption, C.muted, LEFT))
text(header, "H3", "Créditos", UDim2.new(1, -100, 0, 0), UDim2.fromOffset(92, 18), t(SZ.caption, C.muted, RIGHT))
local rows = box(rs, "ResultRows", UDim2.fromOffset(34, 144), UDim2.new(1, -58, 1, -162))
rows.ClipsDescendants = true
list(rows, Enum.FillDirection.Vertical, 4)
local row = box(rows, "ResultRowTemplate", UDim2.new(), UDim2.new(1, 0, 0, 26), C.well)
corner(row, 2)
box(row, "Team", UDim2.fromScale(0, 0), UDim2.new(0, 6, 1, 0), C.hero)
text(row, "RowName", "", UDim2.fromOffset(16, 0), UDim2.fromOffset(180, 26), t(SZ.body, C.cream, LEFT, W.label))
text(row, "RowChar", "", UDim2.fromOffset(204, 0), UDim2.fromOffset(150, 26), t(SZ.caption, C.muted, LEFT))
text(row, "RowEarned", "", UDim2.new(1, -100, 0, 0), UDim2.fromOffset(92, 26), t(SZ.body, C.amber, RIGHT, W.number))
row.Visible = false
result.Visible = false

-- Profile / server warning (top centre, under the status) ----------------------------------------

local warning = group("Warning", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 96), UDim2.fromOffset(520, 54))
local wp = plate(warning, "Panel", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 54)
box(wp, "Stripe", UDim2.fromScale(0, 0), UDim2.new(0, 6, 1, 0), C.amber)
local wt = text(wp, "WarningText", "", UDim2.fromOffset(18, 4), UDim2.new(1, -78, 1, -8), t(SZ.body, C.cream, LEFT))
wt.TextWrapped = true
wt.TextTruncate = Enum.TextTruncate.None
local close = button(wp, "WarningClose", UDim2.new(1, -50, 0.5, -22), UDim2.fromOffset(44, 44), 44, C.well)
text(close, "X", "X", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), t(SZ.title, C.cream, CENTER, W.label))
warning.Visible = false

-- Respawn countdown --------------------------------------------------------------------------------

local respawnGroup = group("Respawn", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.36), UDim2.fromOffset(420, 40))
local respawnLabel = text(respawnGroup, "RespawnLabel", "Você volta em 15s", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), t(SZ.number + 2, C.cream, CENTER, W.number))
respawnLabel.Visible = false
local rstroke = Instance.new("UIStroke")
rstroke.Color = C.lip
rstroke.Transparency = 0.2
rstroke.Thickness = 2
rstroke.Parent = respawnLabel

-- Spectate bar (eliminated players, bottom centre) -------------------------------------------------

local spectate = group("Spectate", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -124), UDim2.fromOffset(440, 54))
local spp = plate(spectate, "Panel", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 54)
local prev = button(spp, "PrevButton", UDim2.fromOffset(5, 5), UDim2.fromOffset(48, 44), 44, C.well)
text(prev, "Arrow", "<", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), t(SZ.title, C.cream, CENTER, W.label))
local tl = text(spp, "TargetLabel", "Assistindo", UDim2.fromOffset(60, 6), UDim2.new(1, -120, 1, -12), t(SZ.body, C.cream, CENTER, W.label))
tl.TextWrapped = true
local nextB = button(spp, "NextButton", UDim2.new(1, -53, 0, 5), UDim2.fromOffset(48, 44), 44, C.well)
text(nextB, "Arrow", ">", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), t(SZ.title, C.cream, CENTER, W.label))
spectate.Visible = false

gui.Parent = StarterGui

-- Transition: the boarding black (TrainController) -------------------------------------------------

local tr = Instance.new("ScreenGui")
tr.Name = "Transition"
tr.ResetOnSpawn = false
tr.IgnoreGuiInset = true
tr.DisplayOrder = 50
tr.Enabled = false
tr.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local black = box(tr, "Black", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Color3.fromRGB(5, 7, 6), 1)
local card = box(black, "Card", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(520, 120))
card.AnchorPoint = Vector2.new(0.5, 0.5)
local fit = Instance.new("UIScale")
fit.Name = "Fit"
fit.Parent = card
local title = text(card, "Title", "Partida", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 64), t(54, C.cream, CENTER, W.number))
title.TextTransparency = 1
local cardRule = box(card, "Rule", UDim2.new(0.5, -40, 0, 70), UDim2.fromOffset(80, 4), C.amber, 1)
cardRule.BorderSizePixel = 0
local sub = text(card, "Sub", "Herói", UDim2.fromOffset(0, 82), UDim2.new(1, 0, 0, 22), t(SZ.title, C.muted, CENTER, W.label))
sub.TextTransparency = 1
tr.Parent = StarterGui

-- TouchControls: stick, jump and fight buttons for phones (TouchController) ---------------------
-- Laid out for a 390 px tall phone screen; TouchController sets "TouchFit" from the real height.
-- Squares with the plate lip, like every other sign; only the stick is round.

local old = StarterGui:FindFirstChild("TouchControls")
if old then
	old:Destroy()
end
local touch = Instance.new("ScreenGui")
touch.Name = "TouchControls"
touch.ResetOnSpawn = false
touch.IgnoreGuiInset = true
touch.DisplayOrder = 6
touch.Enabled = false
touch.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function()
	(touch :: any).ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
end)

local function touchGroup(name: string, anchor: Vector2, pos: UDim2, size: UDim2): Frame
	local f = box(touch, name, pos, size)
	f.AnchorPoint = anchor
	local sc = Instance.new("UIScale")
	sc.Name = "TouchFit"
	sc.Parent = f
	return f
end

-- one square control: plate, pressed face, key / title
local function touchButton(parent: Instance, name: string, right: number, bottom: number, px: number, title: string, key: string?, primary: boolean?): TextButton
	local b = button(parent, name, UDim2.new(1, -right - px, 1, -bottom - px), UDim2.fromOffset(px, px), px, if primary then C.amber else C.enamel)
	b.BackgroundTransparency = if primary then 0.08 else 0.2
	local face = box(b, "Face", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), C.cream, 1)
	corner(face, Theme.radius)
	local ink = if primary then C.ink else C.cream
	if key then
		text(b, "Key", key, UDim2.fromOffset(6, 3), UDim2.fromOffset(20, 16), t(SZ.caption, if primary then C.ink else C.amber, LEFT, W.number))
		local nm = text(b, "AbilityName", title, UDim2.new(0, 4, 1, -26), UDim2.new(1, -8, 0, 24), t(11, ink, CENTER, W.label))
		nm.TextWrapped = true
		nm.TextTruncate = Enum.TextTruncate.None
		nm.TextYAlignment = Enum.TextYAlignment.Bottom
		local shade = box(b, "Shade", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), C.scrim, 0.45)
		corner(shade, Theme.radius)
		shade.Visible = false
		text(b, "Count", "", UDim2.fromScale(0, 0.18), UDim2.fromScale(1, 0.42), t(SZ.title, C.amber, CENTER, W.number))
	else
		text(b, "Title", title, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), t(if px >= 80 then SZ.title else SZ.body, ink, CENTER, W.label))
	end
	return b
end

-- movement stick, bottom-left
local stickGroup = touchGroup("StickGroup", Vector2.new(0, 1), UDim2.new(0, 0, 1, 0), UDim2.fromOffset(200, 200))
local zone = Instance.new("TextButton")
zone.Name = "StickZone"
zone.Text = ""
zone.AutoButtonColor = false
zone.BackgroundTransparency = 1
zone.Size = UDim2.fromScale(1, 1)
zone.Parent = stickGroup
local stickBase = box(zone, "StickBase", UDim2.fromOffset(22, 58), UDim2.fromOffset(120, 120), C.enamel, 0.45)
local round = Instance.new("UICorner")
round.CornerRadius = UDim.new(0.5, 0)
round.Parent = stickBase
local ring = Instance.new("UIStroke")
ring.Color = C.cream
ring.Transparency = 0.6
ring.Thickness = 1.5
ring.Parent = stickBase
local knob = box(stickBase, "Knob", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(52, 52), C.cream, 0.15)
knob.AnchorPoint = Vector2.new(0.5, 0.5)
local kr = Instance.new("UICorner")
kr.CornerRadius = UDim.new(0.5, 0)
kr.Parent = knob

-- fight pad, bottom-right: the punch under the thumb, jump beside it, the four abilities in an
-- arc above (offsets are from the pad's bottom-right corner)
local pad = touchGroup("Pad", Vector2.new(1, 1), UDim2.new(1, 0, 1, 0), UDim2.fromOffset(266, 232))
touchButton(pad, "TouchJump", 10, 12, 76, "Pular")
touchButton(pad, "TouchM1", 94, 10, 92, "Golpe", nil, true)
touchButton(pad, "TouchDash", 196, 12, 60, "Esquivar")
touchButton(pad, "TouchBlock", 18, 98, 60, "Bloquear")
local abilitySpot = { Q = { 206, 84 }, E = { 150, 124 }, R = { 90, 148 }, G = { 26, 168 } }
for _, slot in { "Q", "E", "R", "G" } do
	local spot = abilitySpot[slot]
	local b = touchButton(pad, `Touch{slot}`, spot[1], spot[2], 56, "", slot)
	if slot == "G" then
		local charge = box(b, "Charge", UDim2.fromScale(0, 1), UDim2.fromScale(1, 0), C.amber, 0.55)
		charge.AnchorPoint = Vector2.new(0, 1)
		charge.ZIndex = 0
	end
end
-- the flight hint sits in the gap between the stick and the pad
local hintGroup = touchGroup("HintGroup", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -10), UDim2.fromOffset(100, 44))
local hint = text(hintGroup, "FlyHint", "Dois toques em Pular para voar", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), t(SZ.caption, C.cream, CENTER, W.label))
hint.TextWrapped = true
hint.TextYAlignment = Enum.TextYAlignment.Bottom
hint.TextStrokeColor3 = C.lip
hint.TextStrokeTransparency = 0.5
-- context buttons near a car: get in / get out (DriveGroup), lift / throw (GrabGroup). TouchController.carSpots says
-- where they go on every screen (its CAR_W and CAR_H are this size).
for _, spec in { { "DriveGroup", "TouchDrive", "Entrar no carro" }, { "GrabGroup", "TouchGrab", "Pegar carro" } } do
	local group = touchGroup(spec[1], Vector2.new(1, 1), UDim2.new(1, -154, 1, -190), UDim2.fromOffset(120, 56))
	group.Visible = false
	local main = spec[1] == "DriveGroup"
	local b = button(group, spec[2], UDim2.fromOffset(0, 0), UDim2.fromOffset(120, 56), 56, if main then C.amber else C.enamel)
	b.BackgroundTransparency = if main then 0.08 else 0.2
	local face = box(b, "Face", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), C.cream, 1)
	corner(face, Theme.radius)
	text(b, "Title", spec[3], UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), t(SZ.body, if main then C.ink else C.cream, CENTER, W.label))
end
touch.Parent = StarterGui

-- ShiftLock: two square buttons, the emote wheel (EmoteController) and the engine's shift lock icon
-- (MovementController places and scales them: under the car buttons' row on a phone, above the bottom-right hints on a computer).

local oldLock = StarterGui:FindFirstChild("ShiftLock")
if oldLock then
	oldLock:Destroy()
end
local lockGui = Instance.new("ScreenGui")
lockGui.Name = "ShiftLock"
lockGui.ResetOnSpawn = false
lockGui.IgnoreGuiInset = true
lockGui.DisplayOrder = 6
lockGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function()
	(lockGui :: any).ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
end)
local holder = box(lockGui, "Holder", UDim2.new(1, -18, 1, -124), UDim2.fromOffset(112, 52))
holder.AnchorPoint = Vector2.new(1, 1)
local lockFit = Instance.new("UIScale")
lockFit.Name = "LockFit"
lockFit.Parent = holder
local emote = button(holder, "EmoteToggle", UDim2.fromOffset(0, 0), UDim2.fromOffset(52, 52), 52)
emote.BackgroundTransparency = 0.2
local dancer = box(emote, "Dancer", UDim2.fromOffset(26, 26), UDim2.fromOffset(0, 0)) -- an R6 body in the dance's own pose
for i, p in { { 0, -13, 7, 7, 0 }, { 0, -3, 9, 11, 0 }, { -9, -6, 4, 11, 118 }, { 8, -8, 4, 11, 38 }, { -4, 9, 4, 12, 16 }, { 4, 9, 4, 12, -8 } } do
	local limb = box(dancer, `Block{i}`, UDim2.fromOffset(p[1], p[2]), UDim2.fromOffset(p[3], p[4]), C.cream)
	limb.AnchorPoint = Vector2.new(0.5, 0.5)
	limb.Rotation = p[5]
end
text(emote, "Key", "B", UDim2.new(1, -16, 1, -20), UDim2.fromOffset(12, 14), t(13, C.amber, RIGHT, W.label))
local toggle = button(holder, "Toggle", UDim2.fromOffset(60, 0), UDim2.new(0, 52, 1, 0), 52)
toggle.BackgroundTransparency = 0.2
local lockIcon = Instance.new("ImageLabel")
lockIcon.Name = "Icon"
lockIcon.BackgroundTransparency = 1
lockIcon.Image = "rbxasset://textures/ui/mouseLock_off.png"
lockIcon.AnchorPoint = Vector2.new(0.5, 0.5)
lockIcon.Position = UDim2.fromScale(0.5, 0.5)
lockIcon.Size = UDim2.fromScale(0.78, 0.78)
lockIcon.ScaleType = Enum.ScaleType.Fit
lockIcon.Parent = toggle
lockGui.Parent = StarterGui

-- EmoteWheel: a station clock with eight plates where the hours are (EmoteController). ---------------

local oldWheel = StarterGui:FindFirstChild("EmoteWheel")
if oldWheel then
	oldWheel:Destroy()
end
local wheelGui = Instance.new("ScreenGui")
wheelGui.Name = "EmoteWheel"
wheelGui.ResetOnSpawn = false
wheelGui.IgnoreGuiInset = true
wheelGui.DisplayOrder = 15 -- over the HUD, under the shop
wheelGui.Enabled = false
wheelGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local back = Instance.new("TextButton")
back.Name = "Back"
back.Size = UDim2.fromScale(1, 1)
back.Text = ""
back.AutoButtonColor = false
back.Selectable = false
back.BorderSizePixel = 0
back.BackgroundColor3 = C.scrim
back.BackgroundTransparency = 0.58
back.Parent = wheelGui
local wheelFitBox = box(wheelGui, "WheelBox", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(460, 440))
wheelFitBox.AnchorPoint = Vector2.new(0.5, 0.5)
local wheelFit = Instance.new("UIScale")
wheelFit.Name = "WheelFit"
wheelFit.Parent = wheelFitBox
local wheel = box(wheelFitBox, "Wheel", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
wheel.AnchorPoint = Vector2.new(0.5, 0.5)
for i = 1, 8 do
	local a = math.rad((i - 1) * 45)
	local slot = button(wheel, `Slot{i}`, UDim2.fromOffset(230 + math.round(math.sin(a) * 176), 220 - math.round(math.cos(a) * 176)), UDim2.fromOffset(104, 88), 88)
	slot.AnchorPoint = Vector2.new(0.5, 0.5)
	local view = Instance.new("ViewportFrame")
	view.Name = "SlotView"
	view.Position = UDim2.fromOffset(4, 4)
	view.Size = UDim2.fromOffset(96, 58)
	view.BackgroundColor3 = C.well
	view.BorderSizePixel = 0
	view.Ambient = Color3.fromRGB(150, 154, 148)
	view.LightColor = Color3.fromRGB(255, 246, 228)
	view.LightDirection = Vector3.new(-0.5, -1, 0.6)
	corner(view, 1)
	view.Parent = slot
	text(slot, "SlotName", "", UDim2.fromOffset(4, 64), UDim2.fromOffset(96, 19), t(SZ.caption, C.cream, CENTER, W.label))
	text(slot, "SlotEmpty", "Vazio", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 1, -Theme.lip), t(SZ.caption, C.muted, CENTER))
end
local hand = box(wheel, "Hand", UDim2.fromOffset(230, 220), UDim2.fromOffset(6, 200)) -- turns about the dial's centre
hand.AnchorPoint = Vector2.new(0.5, 0.5)
box(hand, "Tip", UDim2.fromOffset(0, 0), UDim2.fromOffset(6, 18), C.amber)
hand.Visible = false
local rim = box(wheel, "Rim", UDim2.fromOffset(230, 220), UDim2.fromOffset(162, 162), C.lip)
rim.AnchorPoint = Vector2.new(0.5, 0.5)
corner(rim, 81)
local dial = Instance.new("TextButton")
dial.Name = "Dial"
dial.AnchorPoint = Vector2.new(0.5, 0.5)
dial.Position = UDim2.fromOffset(230, 220)
dial.Size = UDim2.fromOffset(156, 156)
dial.Text = ""
dial.AutoButtonColor = false
dial.BorderSizePixel = 0
dial.BackgroundColor3 = C.enamel
corner(dial, 78)
for i = 1, 8 do
	local a = math.rad((i - 1) * 45)
	local tick = box(dial, `Tick{i}`, UDim2.fromOffset(78 + math.round(math.sin(a) * 70), 78 - math.round(math.cos(a) * 70)), UDim2.fromOffset(2, 8), C.muted)
	tick.AnchorPoint = Vector2.new(0.5, 0.5)
	tick.Rotation = (i - 1) * 45
end
local dialName = text(dial, "DialName", "Emotes", UDim2.fromOffset(18, 44), UDim2.fromOffset(120, 44), { size = SZ.title, color = C.cream, x = CENTER, weight = W.label, wrap = true })
dialName.TextYAlignment = Enum.TextYAlignment.Bottom
text(dial, "DialSub", "Escolha um", UDim2.fromOffset(14, 91), UDim2.fromOffset(128, 18), t(SZ.caption, C.muted, CENTER))
dial.Parent = wheel
wheelGui.Parent = StarterGui

-- AimMarker: brackets on the target the air aim help picked (CombatController moves it).

local oldMarker = StarterGui:FindFirstChild("AimMarker")
if oldMarker then
	oldMarker:Destroy()
end
local marker = Instance.new("BillboardGui")
marker.Name = "AimMarker"
marker.AlwaysOnTop = true
marker.LightInfluence = 0
marker.Size = UDim2.fromOffset(54, 54)
marker.ResetOnSpawn = false
marker.Enabled = false
for i, c in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
	local bracket = box(marker, `Bracket{i}`, UDim2.fromScale(c[1], c[2]), UDim2.fromOffset(14, 14))
	bracket.AnchorPoint = Vector2.new(c[1], c[2])
	local h = box(bracket, "H", UDim2.fromScale(0, c[2]), UDim2.new(1, 0, 0, 3), C.amber)
	h.AnchorPoint = Vector2.new(0, c[2])
	local v = box(bracket, "V", UDim2.fromScale(c[1], 0), UDim2.new(0, 3, 1, 0), C.amber)
	v.AnchorPoint = Vector2.new(c[1], 0)
end
local dot = box(marker, "Dot", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(6, 6), C.cream)
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.Rotation = 45
marker.Parent = StarterGui

local n = 0
for _ in gui:GetDescendants() do
	n += 1
end
return { hudInstances = n, transition = #tr:GetDescendants(), touch = #touch:GetDescendants(), shiftLock = #lockGui:GetDescendants(), emoteWheel = #wheelGui:GetDescendants(), marker = #marker:GetDescendants() }

--!strict
-- Builds StarterGui.HUD and StarterGui.Transition, following ui/mockups (Main, Partida, Variante).
-- HudController / CityHudController / SpectateController / TrainController bind to these names.
-- Style: dark translucent panels (#0F1116 ~80%), hairline strokes, 3 px corners, Oswald for titles
-- and numbers, Montserrat for text, bronze #C4B07C as the one accent, team colours as thin rules.
-- Laid out in 1280x720 offsets; every top-level group has a UIScale named "Fit" that HudController
-- sets from the screen size. Mobile: ScreenInsets = CoreUISafeInsets, every button >= 44 px.
-- Run in edit mode (run_luau); it replaces any HUD / Transition already in StarterGui.

local StarterGui = game:GetService("StarterGui")

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local C = {
	panel = rgb(15, 17, 22),
	text = rgb(236, 234, 228),
	muted = rgb(154, 156, 162),
	soft = rgb(184, 186, 192),
	dim = rgb(106, 108, 114),
	bronze = rgb(196, 176, 124),
	blue = rgb(70, 120, 180),
	blueText = rgb(143, 176, 216),
	red = rgb(170, 40, 45),
	redText = rgb(214, 120, 116),
	bar = rgb(216, 212, 200),
	ink = rgb(21, 23, 28),
	well = rgb(30, 32, 36),
}

local OSWALD = "rbxasset://fonts/families/Oswald.json"
local MONTSERRAT = "rbxasset://fonts/families/Montserrat.json"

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

local function corner(parent: Instance, px: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, transparency: number, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Name = "Stroke"
	s.Color = color
	s.Transparency = transparency
	s.Thickness = thickness or 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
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

-- dark panel with hairline stroke
local function panel(parent: Instance, name: string, pos: UDim2, size: UDim2, alpha: number?): Frame
	local f = box(parent, name, pos, size, C.panel, alpha or 0.2)
	corner(f, 3)
	stroke(f, Color3.new(1, 1, 1), 0.88)
	return f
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

type TextOpts = {
	font: string?,
	weight: Enum.FontWeight?,
	size: number?,
	color: Color3?,
	x: Enum.TextXAlignment?,
	y: Enum.TextYAlignment?,
	wrap: boolean?,
}

local function text(parent: Instance, name: string, value: string, pos: UDim2, size: UDim2, o: TextOpts): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.Text = value
	l.FontFace = Font.new(o.font or MONTSERRAT, o.weight or Enum.FontWeight.Medium)
	l.TextSize = o.size or 13
	l.TextColor3 = o.color or C.text
	l.TextXAlignment = o.x or Enum.TextXAlignment.Left
	l.TextYAlignment = o.y or Enum.TextYAlignment.Center
	l.TextWrapped = o.wrap == true
	l.TextTruncate = if o.wrap then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd
	l.Parent = parent
	return l
end

local function oswald(size: number, color: Color3?, x: Enum.TextXAlignment?, weight: Enum.FontWeight?): TextOpts
	return { font = OSWALD, weight = weight or Enum.FontWeight.Medium, size = size, color = color, x = x }
end

local function mont(size: number, color: Color3?, x: Enum.TextXAlignment?, weight: Enum.FontWeight?): TextOpts
	return { font = MONTSERRAT, weight = weight or Enum.FontWeight.Medium, size = size, color = color, x = x }
end

local LEFT, RIGHT, CENTER = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right, Enum.TextXAlignment.Center

local function button(parent: Instance, name: string, pos: UDim2, size: UDim2, accent: boolean?): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Position = pos
	b.Size = size
	b.Text = ""
	b.AutoButtonColor = false
	b.BorderSizePixel = 0
	b.BackgroundColor3 = C.panel
	b.BackgroundTransparency = 0.18
	corner(b, 3)
	stroke(b, if accent then C.bronze else Color3.new(1, 1, 1), if accent then 0.3 else 0.88)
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

local function dotCircle(parent: Instance, name: string, pos: UDim2, px: number, color: Color3): Frame
	local d = box(parent, name, pos, UDim2.fromOffset(px, px), color)
	corner(d, px)
	return d
end

local function coin(parent: Instance, pos: UDim2, px: number)
	local c = box(parent, "Coin", pos, UDim2.fromOffset(px, px))
	corner(c, px)
	stroke(c, C.bronze, 0, 1.5)
	text(c, "Symbol", "C", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), oswald(math.floor(px * 0.55), C.bronze, CENTER))
end

-- Lobby: status (top centre) ---------------------------------------------------------------------

local status = group("LobbyStatus", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 14), UDim2.fromOffset(380, 76))
local sp = panel(status, "Panel", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 0.22)
text(sp, "StatusKicker", "LOBBY", UDim2.fromOffset(16, 9), UDim2.fromOffset(170, 16), oswald(13, C.bronze, LEFT))
text(sp, "StatusHint", "Mínimo 2 jogadores", UDim2.fromOffset(186, 9), UDim2.fromOffset(178, 16), mont(12, C.muted, RIGHT))
text(sp, "StatusLabel", "Aguardando jogadores", UDim2.fromOffset(16, 28), UDim2.fromOffset(260, 28), mont(16, C.text, LEFT, Enum.FontWeight.SemiBold))
text(sp, "StatusCount", "1 / 2", UDim2.fromOffset(264, 26), UDim2.fromOffset(100, 30), oswald(24, C.text, RIGHT))
local bar = box(sp, "StatusBar", UDim2.fromOffset(16, 62), UDim2.new(1, -32, 0, 3), Color3.new(1, 1, 1), 0.88)
box(bar, "StatusFill", UDim2.fromScale(0, 0), UDim2.fromScale(0.5, 1), C.bronze)

-- Match: team counts + timer (top centre) --------------------------------------------------------

local top = group("MatchTop", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 12), UDim2.fromOffset(374, 54))
local function teamBox(name: string, x: number, title: string, color: Color3, align: Enum.TextXAlignment, prefix: string)
	local b = panel(top, name, UDim2.fromOffset(x, 0), UDim2.fromOffset(108, 54))
	box(b, "Rule", UDim2.new(0, 0, 1, -2), UDim2.new(1, 0, 0, 2), color)
	text(b, `{prefix}Label`, title, UDim2.fromOffset(10, 5), UDim2.fromOffset(88, 14), mont(10, C.muted, align))
	local value = text(b, `{prefix}Value`, "0", UDim2.fromOffset(10, 19), UDim2.fromOffset(88, 28), oswald(24, C.text, align))
	value.RichText = true
end
teamBox("HeroCount", 0, "HERÓIS", C.blue, LEFT, "Heroes")
local center = panel(top, "Center", UDim2.fromOffset(112, 0), UDim2.fromOffset(150, 54))
text(center, "PhaseLabel", "PARTIDA", UDim2.fromOffset(0, 5), UDim2.new(1, 0, 0, 14), mont(10, C.bronze, CENTER))
text(center, "TimerLabel", "--:--", UDim2.fromOffset(0, 18), UDim2.new(1, 0, 0, 30), oswald(26, C.text, CENTER, Enum.FontWeight.Regular))
teamBox("VariantCount", 266, "VARIANTES", C.red, RIGHT, "Variants")

-- News (match, under the top bar; CityHudController) --------------------------------------------

local news = group("NewsBanner", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 76), UDim2.fromOffset(520, 32))
local np = panel(news, "Panel", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
np.ClipsDescendants = true
local kick = box(np, "NewsKickerBox", UDim2.fromScale(0, 0), UDim2.new(0, 86, 1, 0), C.red)
text(kick, "NewsKicker", "URGENTE", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), oswald(13, C.text, CENTER))
text(np, "NewsText", "", UDim2.fromOffset(98, 0), UDim2.new(1, -108, 1, 0), mont(13, C.text, LEFT))
news.Visible = false

-- Credits (top right) ----------------------------------------------------------------------------

local credits = group("CreditsPanel", Vector2.new(1, 0), UDim2.new(1, -16, 0, 14), UDim2.fromOffset(150, 46))
local cp = panel(credits, "Panel", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 0.22)
coin(cp, UDim2.fromOffset(10, 10), 26)
text(cp, "CreditsValue", "...", UDim2.fromOffset(46, 5), UDim2.fromOffset(96, 22), oswald(20, C.text, LEFT, Enum.FontWeight.Regular))
text(cp, "CreditsLabel", "Créditos", UDim2.fromOffset(46, 26), UDim2.fromOffset(96, 14), mont(11, C.muted, LEFT))

-- Lobby: menu buttons (left) -----------------------------------------------------------------------

local nav = group("Nav", Vector2.new(0, 0.5), UDim2.new(0, 20, 0.44, 0), UDim2.fromOffset(232, 200))
list(nav, Enum.FillDirection.Vertical, 10)
local function navButton(name: string, order: number, title: string, sub: string?, accent: boolean): TextButton
	local b = button(nav, name, UDim2.new(), UDim2.fromOffset(232, 60), accent)
	b.LayoutOrder = order
	b.BackgroundTransparency = if accent then 0.18 else 0.22
	local mark = box(b, "Mark", UDim2.fromOffset(16, 22), UDim2.fromOffset(4, 16), if accent then C.bronze else C.dim)
	corner(mark, 1)
	if sub then
		text(b, "Title", title, UDim2.fromOffset(32, 9), UDim2.fromOffset(160, 24), oswald(20, C.text, LEFT, Enum.FontWeight.Regular))
		text(b, "Sub", sub, UDim2.fromOffset(32, 33), UDim2.fromOffset(180, 16), mont(11, C.muted, LEFT))
	else
		text(b, "Title", title, UDim2.fromOffset(32, 0), UDim2.new(0, 160, 1, 0), oswald(20, C.text, LEFT, Enum.FontWeight.Regular))
	end
	return b
end
local shop = navButton("ShopButton", 1, "LOJA", "Heróis e visuais", true)
text(shop, "Tag", "NOVO", UDim2.new(1, -60, 0, 0), UDim2.new(0, 46, 1, 0), mont(11, C.bronze, RIGHT, Enum.FontWeight.SemiBold))
navButton("InventoryButton", 2, "INVENTÁRIO", "Equipar heróis e visuais", false)
navButton("SettingsButton", 3, "AJUSTES", nil, false)

-- Character: name, health, charge, 4 ability slots (bottom centre) --------------------------------

local char = group("Character", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -16), UDim2.fromOffset(472, 176))
list(char, Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Bottom)

local nameRow = box(char, "NameRow", UDim2.new(), UDim2.fromOffset(472, 34))
nameRow.LayoutOrder = 1
local charName = text(nameRow, "CharName", "DISPARO", UDim2.fromOffset(0, 0), UDim2.fromOffset(300, 34), oswald(26, C.text, LEFT))
charName.AutomaticSize = Enum.AutomaticSize.X
charName.Size = UDim2.fromOffset(0, 34)
local role = text(nameRow, "CharRole", "HERÓI", UDim2.fromOffset(0, 4), UDim2.fromOffset(260, 30), mont(11, C.blueText, LEFT, Enum.FontWeight.SemiBold))
role:SetAttribute("Gap", 10) -- HudController places it after CharName
local livesRow = box(nameRow, "LivesRow", UDim2.new(1, -120, 0, 0), UDim2.fromOffset(120, 34))
text(livesRow, "LivesLabel", "VIDAS", UDim2.fromOffset(0, 0), UDim2.fromOffset(60, 34), mont(11, C.muted, RIGHT))
for i = 1, 3 do
	local heart = dotCircle(livesRow, `Heart{i}`, UDim2.fromOffset(66 + (i - 1) * 16, 12), 10, C.text)
	stroke(heart, C.dim, 1, 1.5)
end
livesRow.Visible = false

local health = box(char, "HealthBar", UDim2.new(), UDim2.fromOffset(472, 16), C.panel, 0.15)
health.LayoutOrder = 2
corner(health, 2)
stroke(health, Color3.new(1, 1, 1), 0.82)
box(health, "HealthFill", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), C.bar)
text(health, "HealthText", "", UDim2.fromOffset(6, 0), UDim2.new(0, 80, 1, 0), oswald(12, C.ink, LEFT))
health.Visible = false

local reveal = box(char, "RevealRow", UDim2.new(), UDim2.fromOffset(472, 16))
reveal.LayoutOrder = 3
text(reveal, "RevealLabel", "", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), mont(11, C.redText, LEFT, Enum.FontWeight.SemiBold))
reveal.Visible = false

local charge = box(char, "ChargeRow", UDim2.new(), UDim2.fromOffset(472, 14))
charge.LayoutOrder = 4
text(charge, "ChargeLabel", "CARGA", UDim2.fromOffset(0, 0), UDim2.fromOffset(46, 14), mont(10, C.bronze, LEFT, Enum.FontWeight.SemiBold))
local track = box(charge, "ChargeTrack", UDim2.fromOffset(54, 5), UDim2.new(1, -100, 0, 4), Color3.new(1, 1, 1), 0.88)
box(track, "ChargeFill", UDim2.fromScale(0, 0), UDim2.fromScale(0, 1), C.bronze)
text(charge, "ChargeText", "0%", UDim2.new(1, -40, 0, 0), UDim2.fromOffset(40, 14), oswald(12, C.bronze, RIGHT))
charge.Visible = false

local slots = box(char, "Slots", UDim2.new(), UDim2.fromOffset(472, 92))
slots.LayoutOrder = 5
list(slots, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Center)
for i, key in { "Q", "E", "R", "G" } do
	local s = panel(slots, `Slot{i}`, UDim2.new(), UDim2.fromOffset(112, 92))
	s.LayoutOrder = i
	s.ClipsDescendants = true
	s.BackgroundTransparency = 0.2
	local st = s:FindFirstChild("Stroke") :: UIStroke
	st.Transparency = 0.86
	if i == 4 then
		st.Color = C.bronze
		st.Transparency = 0.45
	end
	-- cooldown shade rises from the bottom (HudController sets its height); ultimate charge in bronze
	local cd = box(s, "Cooldown", UDim2.fromScale(0, 1), UDim2.fromScale(1, 0), if i == 4 then C.bronze else Color3.new(0, 0, 0), if i == 4 then 0.84 else 0.45)
	cd.AnchorPoint = Vector2.new(0, 1)
	text(s, "Num", tostring(i), UDim2.fromOffset(8, 4), UDim2.fromOffset(30, 28), oswald(24, if i == 4 then C.bronze else C.text, LEFT, Enum.FontWeight.Regular))
	text(s, "Key", key, UDim2.new(1, -38, 0, 8), UDim2.fromOffset(30, 16), mont(11, C.muted, RIGHT))
	local cdt = text(s, "CooldownText", "", UDim2.fromOffset(0, 30), UDim2.new(1, 0, 0, 26), oswald(22, C.text, CENTER, Enum.FontWeight.Regular))
	cdt.Visible = false
	-- name sits low; HudController lifts it (y 40) when the "SÓ NA PARTIDA" note shows
	local nm = text(s, "AbilityName", "", UDim2.fromOffset(6, 50), UDim2.new(1, -12, 0, 34), mont(14, C.text, CENTER, Enum.FontWeight.SemiBold))
	nm.TextWrapped = true
	nm.TextTruncate = Enum.TextTruncate.None
	if i == 4 then
		local note = text(s, "Note", "SÓ NA PARTIDA", UDim2.new(0, 0, 1, -16), UDim2.new(1, 0, 0, 12), mont(10, C.bronze, CENTER, Enum.FontWeight.SemiBold))
		note.Visible = false
	end
end

-- Match: PC control hints (bottom right) ---------------------------------------------------------

local controls = group("Controls", Vector2.new(1, 1), UDim2.new(1, -18, 1, -20), UDim2.fromOffset(136, 86))
local cpan = panel(controls, "Panel", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 0.3)
for i, pair in { { "M1", "Golpe" }, { "F", "Bloquear" }, { "CTRL", "Esquiva" } } do
	local row = box(cpan, `Hint{i}`, UDim2.fromOffset(10, 10 + (i - 1) * 24), UDim2.fromOffset(116, 18))
	local chip = box(row, "Chip", UDim2.fromOffset(0, 0), UDim2.fromOffset(40, 18))
	corner(chip, 2)
	stroke(chip, Color3.new(1, 1, 1), 0.7)
	text(chip, "Key", pair[1], UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), oswald(12, C.text, CENTER))
	text(row, "Action", pair[2], UDim2.fromOffset(50, 0), UDim2.fromOffset(66, 18), mont(12, C.soft, LEFT))
end
controls.Visible = false

-- Lobby: last match card (bottom right) ------------------------------------------------------------

local last = group("LastMatch", Vector2.new(1, 1), UDim2.new(1, -20, 1, -24), UDim2.fromOffset(250, 70))
local lp = panel(last, "Panel", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 0.22)
text(lp, "LastMatchTitle", "ÚLTIMA PARTIDA", UDim2.fromOffset(14, 10), UDim2.fromOffset(222, 16), oswald(13, C.muted, LEFT))
text(lp, "LastMatchText", "", UDim2.fromOffset(14, 28), UDim2.fromOffset(222, 18), mont(15, C.text, LEFT, Enum.FontWeight.SemiBold))
text(lp, "LastMatchSub", "", UDim2.fromOffset(14, 47), UDim2.fromOffset(222, 14), mont(12, C.muted, LEFT))
last.Visible = false

-- Minimap (match, left; CityHudController builds the cells and tweens the size) -------------------

local minimap = group("Minimap", Vector2.zero, UDim2.fromOffset(12, 58), UDim2.fromOffset(160, 176))
local mm = minimap
mm.BackgroundColor3 = C.panel
mm.BackgroundTransparency = 0.2
corner(mm, 3)
stroke(mm, Color3.new(1, 1, 1), 0.88)
text(mm, "MapTitle", "Centro", UDim2.fromOffset(7, 4), UDim2.new(1, -14, 0, 16), mont(11, C.text, LEFT))
local cells = box(mm, "MapCells", UDim2.fromOffset(7, 23), UDim2.new(1, -14, 1, -30), C.well)
local aspect = Instance.new("UIAspectRatioConstraint")
aspect.AspectRatio = 1
aspect.Parent = cells
local dot = dotCircle(cells, "MapPlayerDot", UDim2.fromScale(0.5, 0.5), 8, C.text)
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.ZIndex = 4
stroke(dot, C.ink, 0, 1.5)
local mapButton = Instance.new("TextButton")
mapButton.Name = "MapButton"
mapButton.BackgroundTransparency = 1
mapButton.Text = ""
mapButton.Size = UDim2.fromScale(1, 1)
mapButton.ZIndex = 5
mapButton.Parent = mm
minimap.Visible = false

-- Toasts (right) ---------------------------------------------------------------------------------

local toasts = group("Toasts", Vector2.new(1, 0), UDim2.new(1, -16, 0, 140), UDim2.fromOffset(240, 220))
list(toasts, Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Right)
local toast = panel(toasts, "ToastTemplate", UDim2.new(), UDim2.fromOffset(240, 34), 0.18)
box(toast, "Stripe", UDim2.fromScale(0, 0), UDim2.new(0, 3, 1, 0), C.bronze)
text(toast, "Text", "", UDim2.fromOffset(13, 0), UDim2.new(1, -20, 1, 0), mont(13, C.text, LEFT))
toast.Visible = false

-- Phase banner (centre) --------------------------------------------------------------------------

local banner = group("Banner", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.42), UDim2.fromOffset(520, 92))
local pop = Instance.new("UIScale") -- HudController pops this one; "Fit" stays for the screen size
pop.Name = "Pop"
local bp = panel(banner, "Panel", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 0.15)
pop.Parent = bp
box(bp, "Rule", UDim2.new(0, 0, 1, -2), UDim2.new(1, 0, 0, 2), C.bronze)
text(bp, "BannerText", "INTERVALO", UDim2.fromOffset(20, 10), UDim2.new(1, -40, 0, 46), oswald(36, C.text, CENTER))
text(bp, "BannerSub", "", UDim2.fromOffset(20, 56), UDim2.new(1, -40, 0, 22), mont(14, C.soft, CENTER))
banner.Visible = false

-- Variant roulette (centre) ----------------------------------------------------------------------

local roulette = group("Roulette", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(380, 132))
local rp = panel(roulette, "Panel", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 0.12)
box(rp, "Rule", UDim2.new(0, 0, 1, -2), UDim2.new(1, 0, 0, 2), C.red)
text(rp, "RouletteTitle", "SUA VARIANTE", UDim2.fromOffset(20, 14), UDim2.new(1, -40, 0, 18), mont(11, C.muted, CENTER, Enum.FontWeight.SemiBold))
text(rp, "RouletteName", "???", UDim2.fromOffset(20, 40), UDim2.new(1, -40, 0, 50), oswald(38, C.text, CENTER))
text(rp, "RouletteStyle", "", UDim2.fromOffset(20, 92), UDim2.new(1, -40, 0, 20), mont(12, C.soft, CENTER))
roulette.Visible = false

-- Result (centre, Result phase) ------------------------------------------------------------------

local result = group("ResultPanel", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(520, 380))
local rs = panel(result, "Panel", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 0.08)
local resultRule = box(rs, "ResultRule", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 3), C.bronze)
resultRule.BorderSizePixel = 0
text(rs, "ResultKicker", "RESULTADO", UDim2.fromOffset(24, 16), UDim2.fromOffset(300, 16), mont(11, C.muted, LEFT, Enum.FontWeight.SemiBold))
text(rs, "ResultTitle", "HERÓIS VENCERAM", UDim2.fromOffset(24, 32), UDim2.new(1, -48, 0, 40), oswald(32, C.text, LEFT))
text(rs, "ResultReason", "", UDim2.fromOffset(24, 72), UDim2.new(1, -48, 0, 18), mont(13, C.soft, LEFT))
text(rs, "ResultEarned", "", UDim2.fromOffset(24, 96), UDim2.new(1, -48, 0, 20), oswald(16, C.bronze, LEFT, Enum.FontWeight.Regular))
local header = box(rs, "ResultHeader", UDim2.fromOffset(24, 126), UDim2.new(1, -48, 0, 16))
text(header, "H1", "JOGADOR", UDim2.fromOffset(14, 0), UDim2.fromOffset(180, 16), mont(10, C.muted, LEFT, Enum.FontWeight.SemiBold))
text(header, "H2", "PERSONAGEM", UDim2.fromOffset(200, 0), UDim2.fromOffset(150, 16), mont(10, C.muted, LEFT, Enum.FontWeight.SemiBold))
text(header, "H3", "CRÉDITOS", UDim2.new(1, -90, 0, 0), UDim2.fromOffset(90, 16), mont(10, C.muted, RIGHT, Enum.FontWeight.SemiBold))
local rows = box(rs, "ResultRows", UDim2.fromOffset(24, 146), UDim2.new(1, -48, 1, -164))
rows.ClipsDescendants = true
list(rows, Enum.FillDirection.Vertical, 4)
local row = box(rows, "ResultRowTemplate", UDim2.new(), UDim2.new(1, 0, 0, 24), Color3.new(1, 1, 1), 0.96)
corner(row, 2)
box(row, "Team", UDim2.fromScale(0, 0), UDim2.new(0, 3, 1, 0), C.blue)
text(row, "RowName", "", UDim2.fromOffset(14, 0), UDim2.fromOffset(180, 24), mont(13, C.text, LEFT, Enum.FontWeight.SemiBold))
text(row, "RowChar", "", UDim2.fromOffset(200, 0), UDim2.fromOffset(150, 24), mont(12, C.soft, LEFT))
text(row, "RowEarned", "", UDim2.new(1, -90, 0, 0), UDim2.fromOffset(84, 24), oswald(14, C.bronze, RIGHT, Enum.FontWeight.Regular))
row.Visible = false
result.Visible = false

-- Profile / server warning (top centre, under the status) ----------------------------------------

local warning = group("Warning", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 100), UDim2.fromOffset(520, 52))
local wp = panel(warning, "Panel", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 0.1)
box(wp, "Stripe", UDim2.fromScale(0, 0), UDim2.new(0, 3, 1, 0), C.bronze)
local wt = text(wp, "WarningText", "", UDim2.fromOffset(16, 4), UDim2.new(1, -76, 1, -8), mont(13, C.text, LEFT))
wt.TextWrapped = true
wt.TextTruncate = Enum.TextTruncate.None
local close = button(wp, "WarningClose", UDim2.new(1, -48, 0.5, -22), UDim2.fromOffset(44, 44))
text(close, "X", "X", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), oswald(18, C.text, CENTER))
warning.Visible = false

-- Respawn countdown --------------------------------------------------------------------------------

local respawnGroup = group("Respawn", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.36), UDim2.fromOffset(420, 40))
text(respawnGroup, "RespawnLabel", "Você volta em 15s", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), oswald(26, C.text, CENTER))
local respawnLabel = respawnGroup:FindFirstChild("RespawnLabel") :: TextLabel
respawnLabel.Visible = false
local rstroke = Instance.new("UIStroke")
rstroke.Color = C.ink
rstroke.Transparency = 0.3
rstroke.Thickness = 1.5
rstroke.Parent = respawnLabel

-- Spectate bar (eliminated players, bottom centre) -------------------------------------------------

local spectate = group("Spectate", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -124), UDim2.fromOffset(440, 52))
local spp = panel(spectate, "Panel", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 0.15)
local prev = button(spp, "PrevButton", UDim2.fromOffset(4, 4), UDim2.fromOffset(48, 44))
text(prev, "Arrow", "<", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), oswald(20, C.text, CENTER))
local tl = text(spp, "TargetLabel", "Assistindo", UDim2.fromOffset(60, 6), UDim2.new(1, -120, 1, -12), mont(14, C.text, CENTER, Enum.FontWeight.SemiBold))
tl.TextWrapped = true
local nextB = button(spp, "NextButton", UDim2.new(1, -52, 0, 4), UDim2.fromOffset(48, 44))
text(nextB, "Arrow", ">", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), oswald(20, C.text, CENTER))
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
local black = box(tr, "Black", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), rgb(6, 7, 9), 1)
local card = box(black, "Card", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(520, 120))
card.AnchorPoint = Vector2.new(0.5, 0.5)
local fit = Instance.new("UIScale")
fit.Name = "Fit"
fit.Parent = card
local title = text(card, "Title", "PARTIDA", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 64), oswald(54, C.text, CENTER))
title.TextTransparency = 1
local cardRule = box(card, "Rule", UDim2.new(0.5, -40, 0, 70), UDim2.fromOffset(80, 2), C.bronze, 1)
cardRule.BorderSizePixel = 0
local sub = text(card, "Sub", "HERÓI", UDim2.fromOffset(0, 80), UDim2.new(1, 0, 0, 22), mont(13, C.soft, CENTER, Enum.FontWeight.SemiBold))
sub.TextTransparency = 1
tr.Parent = StarterGui

local n = 0
for _ in gui:GetDescendants() do
	n += 1
end
return { hudInstances = n, transition = #tr:GetDescendants() }

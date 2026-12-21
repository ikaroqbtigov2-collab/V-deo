--!strict
-- Builds StarterGui.HUD. HudController / SpectateController bind to these names.
-- One sober style: dark translucent panels, hairline strokes, small corners, medium-weight type,
-- muted team colours used as thin accents (not as fills).
-- Mobile: ScreenInsets = CoreUISafeInsets, every button >= 44 px.

local StarterGui = game:GetService("StarterGui")

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local C = {
	panel = rgb(15, 17, 22),
	panelAlpha = 0.25,
	outline = rgb(255, 255, 255),
	outlineAlpha = 0.86,
	white = rgb(236, 234, 228),
	muted = rgb(150, 152, 158),
	blue = rgb(70, 120, 180),
	red = rgb(170, 40, 45),
	yellow = rgb(196, 176, 124), -- bronze accent
	warning = rgb(40, 36, 26),
}

local old = StarterGui:FindFirstChild("HUD")
if old then
	old:Destroy()
end

local gui = Instance.new("ScreenGui")
gui.Name = "HUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function()
	(gui :: any).ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
end)

local function style(frame: GuiObject, color: Color3, stroke: number?)
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = if color == C.panel then C.panelAlpha else 0
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 3)
	corner.Parent = frame
	local s = Instance.new("UIStroke")
	s.Color = C.outline
	s.Transparency = C.outlineAlpha
	s.Thickness = stroke or 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = frame
end

-- thin coloured rule along the bottom of a panel (team / accent marker)
local function rule(parent: Instance, color: Color3)
	local r = Instance.new("Frame")
	r.Name = "Rule"
	r.AnchorPoint = Vector2.new(0, 1)
	r.Position = UDim2.fromScale(0, 1)
	r.Size = UDim2.new(1, 0, 0, 2)
	r.BackgroundColor3 = color
	r.BorderSizePixel = 0
	r.Parent = parent
end

local function frame(parent: Instance, name: string, anchor: Vector2, pos: UDim2, size: UDim2, color: Color3?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = anchor
	f.Position = pos
	f.Size = size
	if color then
		style(f, color)
	else
		f.BackgroundTransparency = 1
	end
	f.Parent = parent
	return f
end

local function label(parent: Instance, name: string, text: string, pos: UDim2, size: UDim2, color: Color3, maxSize: number, heavy: boolean): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.Text = text
	l.TextColor3 = color
	l.Font = if heavy then Enum.Font.GothamBold else Enum.Font.GothamMedium
	l.TextScaled = true
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = maxSize
	c.MinTextSize = 10
	c.Parent = l
	l.Parent = parent
	return l
end

local function button(parent: Instance, name: string, text: string, pos: UDim2, size: UDim2, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Position = pos
	b.Size = size
	b.Text = text
	b.TextColor3 = C.white
	b.Font = Enum.Font.GothamMedium
	b.TextScaled = true
	b.AutoButtonColor = true
	style(b, color)
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = 28
	c.Parent = b
	b.Parent = parent
	return b
end

-- Top bar: heroes | phase + timer | variants
local top = frame(gui, "TopBar", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 6), UDim2.new(0.46, 0, 0, 52), nil)
local topLimit = Instance.new("UISizeConstraint")
topLimit.MinSize = Vector2.new(300, 52)
topLimit.MaxSize = Vector2.new(480, 52)
topLimit.Parent = top
local heroBox = frame(top, "HeroCount", Vector2.zero, UDim2.fromScale(0, 0), UDim2.fromScale(0.25, 1), C.panel)
rule(heroBox, C.blue)
label(heroBox, "HeroesLabel", "HERÓIS", UDim2.fromScale(0.05, 0.06), UDim2.fromScale(0.9, 0.3), C.muted, 13, false)
label(heroBox, "HeroesValue", "0", UDim2.fromScale(0.05, 0.36), UDim2.fromScale(0.9, 0.56), C.white, 28, true)
local center = frame(top, "Center", Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0), UDim2.new(0.5, -8, 1, 0), C.panel)
label(center, "PhaseLabel", "INTERVALO", UDim2.fromScale(0.05, 0.06), UDim2.fromScale(0.9, 0.3), C.yellow, 13, false)
label(center, "TimerLabel", "--:--", UDim2.fromScale(0.05, 0.36), UDim2.fromScale(0.9, 0.56), C.white, 28, true)
local variantBox = frame(top, "VariantCount", Vector2.new(1, 0), UDim2.fromScale(1, 0), UDim2.fromScale(0.25, 1), C.panel)
rule(variantBox, C.red)
label(variantBox, "VariantsLabel", "VARIANTES", UDim2.fromScale(0.05, 0.06), UDim2.fromScale(0.9, 0.3), C.muted, 13, false)
label(variantBox, "VariantsValue", "0", UDim2.fromScale(0.05, 0.36), UDim2.fromScale(0.9, 0.56), C.white, 28, true)

local status = label(gui, "StatusLabel", "Aguardando jogadores", UDim2.new(0.5, 0, 0, 64), UDim2.new(0.6, 0, 0, 20), C.white, 15, false)
status.AnchorPoint = Vector2.new(0.5, 0)

-- Credits (top right)
local credits = frame(gui, "CreditsPanel", Vector2.new(1, 0), UDim2.new(1, -8, 0, 6), UDim2.fromOffset(150, 44), C.panel)
local coin = frame(credits, "Coin", Vector2.new(0, 0.5), UDim2.new(0, 8, 0.5, 0), UDim2.fromOffset(26, 26), C.panel)
local coinStroke = coin:FindFirstChildOfClass("UIStroke") :: UIStroke
coinStroke.Color = C.yellow
coinStroke.Transparency = 0.2
label(coin, "Symbol", "C", UDim2.fromScale(0.15, 0.15), UDim2.fromScale(0.7, 0.7), C.yellow, 16, true)
local cv = label(credits, "CreditsValue", "...", UDim2.new(0, 42, 0, 4), UDim2.new(1, -48, 0, 22), C.white, 22, true)
cv.TextXAlignment = Enum.TextXAlignment.Left
local cl = label(credits, "CreditsLabel", "Créditos", UDim2.new(0, 42, 0, 26), UDim2.new(1, -48, 0, 14), C.muted, 12, false)
cl.TextXAlignment = Enum.TextXAlignment.Left

-- Lives (top left, heroes only)
local lives = frame(gui, "LivesPanel", Vector2.zero, UDim2.new(0, 8, 0, 6), UDim2.fromOffset(150, 44), C.panel)
label(lives, "LivesLabel", "VIDAS", UDim2.new(0, 8, 0, 0), UDim2.new(0, 46, 1, 0), C.muted, 12, false)
for i = 1, 3 do
	label(lives, `Heart{i}`, "●", UDim2.new(0, 58 + (i - 1) * 26, 0, 10), UDim2.fromOffset(22, 24), C.white, 18, false)
end
lives.Visible = false

-- Role (bottom centre)
local role = frame(gui, "RolePanel", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -10), UDim2.fromOffset(320, 36), C.panel)
label(role, "RoleLabel", "", UDim2.fromScale(0.04, 0.16), UDim2.fromScale(0.92, 0.68), C.white, 16, false)
role.Visible = false

-- Respawn countdown
local respawn = label(gui, "RespawnLabel", "Você volta em 15s", UDim2.fromScale(0.5, 0.36), UDim2.fromOffset(420, 36), C.white, 24, false)
respawn.AnchorPoint = Vector2.new(0.5, 0.5)
respawn.Visible = false

-- Phase banner
local banner = frame(gui, "Banner", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.new(0.7, 0, 0, 96), C.panel)
local bannerScale = Instance.new("UIScale")
bannerScale.Parent = banner
local bannerLimit = Instance.new("UISizeConstraint")
bannerLimit.MaxSize = Vector2.new(560, 96)
bannerLimit.Parent = banner
label(banner, "BannerText", "INTERVALO", UDim2.fromScale(0.04, 0.12), UDim2.fromScale(0.92, 0.48), C.white, 36, true)
label(banner, "BannerSub", "", UDim2.fromScale(0.04, 0.64), UDim2.fromScale(0.92, 0.24), C.muted, 16, false)
rule(banner, C.yellow)
banner.Visible = false

-- Variant roulette
local roulette = frame(gui, "Roulette", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.52), UDim2.fromOffset(360, 130), C.panel)
local rstroke = roulette:FindFirstChildOfClass("UIStroke") :: UIStroke
rstroke.Color = C.red
rstroke.Transparency = 0.3
label(roulette, "RouletteTitle", "SUA VARIANTE", UDim2.fromScale(0.05, 0.1), UDim2.fromScale(0.9, 0.2), C.muted, 14, false)
label(roulette, "RouletteName", "???", UDim2.fromScale(0.05, 0.38), UDim2.fromScale(0.9, 0.44), C.white, 34, true)
rule(roulette, C.red)
roulette.Visible = false

-- Temporary profile / server warnings
local warning = frame(gui, "Warning", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 148), UDim2.new(0.62, 0, 0, 52), C.warning)
local wt = label(warning, "WarningText", "", UDim2.new(0, 10, 0, 4), UDim2.new(1, -64, 1, -8), C.white, 15, false)
wt.TextXAlignment = Enum.TextXAlignment.Left
rule(warning, C.yellow)
button(warning, "WarningClose", "×", UDim2.new(1, -48, 0.5, -22), UDim2.fromOffset(44, 44), C.panel)
warning.Visible = false

-- City news ticker (CityHudController): short kicker + headline, under the status line
local news = frame(gui, "NewsBanner", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 96), UDim2.new(0.66, 0, 0, 44), C.panel)
local newsLimit = Instance.new("UISizeConstraint")
newsLimit.MaxSize = Vector2.new(620, 44)
newsLimit.Parent = news
local kickerBox = frame(news, "NewsKickerBox", Vector2.zero, UDim2.fromScale(0, 0), UDim2.new(0, 96, 1, 0), C.red)
local kb = kickerBox:FindFirstChildOfClass("UIStroke")
if kb then
	kb:Destroy()
end
label(kickerBox, "NewsKicker", "URGENTE", UDim2.new(0, 8, 0, 10), UDim2.new(1, -16, 1, -20), C.white, 14, true)
local nt = label(news, "NewsText", "", UDim2.new(0, 106, 0, 6), UDim2.new(1, -114, 1, -12), C.white, 15, false)
nt.TextXAlignment = Enum.TextXAlignment.Left
nt.TextWrapped = true
news.Visible = false

-- Minimap (CityHudController): region cells are built at runtime from CityLayout; tap to enlarge
local minimap = frame(gui, "Minimap", Vector2.zero, UDim2.new(0, 8, 0, 56), UDim2.fromOffset(150, 150), C.panel)
local mapTitle = label(minimap, "MapTitle", "Praça da Prefeitura", UDim2.new(0, 6, 0, 3), UDim2.new(1, -12, 0, 16), C.white, 12, false)
mapTitle.TextXAlignment = Enum.TextXAlignment.Left
local cellsFrame = frame(minimap, "MapCells", Vector2.zero, UDim2.new(0, 6, 0, 22), UDim2.new(1, -12, 1, -28), rgb(30, 32, 36))
local aspect = Instance.new("UIAspectRatioConstraint")
aspect.AspectRatio = 1
aspect.Parent = cellsFrame
local dot = frame(cellsFrame, "MapPlayerDot", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(8, 8), C.white)
dot.ZIndex = 4
local dotCorner = dot:FindFirstChildOfClass("UICorner") :: UICorner
dotCorner.CornerRadius = UDim.new(1, 0)
local mapButton = Instance.new("TextButton")
mapButton.Name = "MapButton"
mapButton.BackgroundTransparency = 1
mapButton.Text = ""
mapButton.Size = UDim2.fromScale(1, 1)
mapButton.ZIndex = 5
mapButton.Parent = minimap

-- Toasts (right side), pooled by HudController
local toasts = frame(gui, "Toasts", Vector2.new(1, 0), UDim2.new(1, -8, 0, 60), UDim2.fromOffset(300, 200), nil)
local list = Instance.new("UIListLayout")
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Padding = UDim.new(0, 6)
list.HorizontalAlignment = Enum.HorizontalAlignment.Right
list.Parent = toasts
local toast = frame(toasts, "ToastTemplate", Vector2.zero, UDim2.new(), UDim2.fromOffset(300, 36), C.panel)
local stripe = frame(toast, "Stripe", Vector2.zero, UDim2.fromScale(0, 0), UDim2.new(0, 3, 1, 0), C.yellow)
local ss = stripe:FindFirstChildOfClass("UIStroke")
if ss then
	ss:Destroy()
end
local tt = label(toast, "Text", "", UDim2.new(0, 12, 0, 6), UDim2.new(1, -18, 1, -12), C.white, 14, false)
tt.TextXAlignment = Enum.TextXAlignment.Left
toast.Visible = false

-- Spectate bar (eliminated players)
local spectate = frame(gui, "Spectate", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -54), UDim2.fromOffset(440, 52), C.panel)
button(spectate, "PrevButton", "◀", UDim2.new(0, 4, 0.5, -22), UDim2.fromOffset(48, 44), C.panel)
local tl = label(spectate, "TargetLabel", "Assistindo", UDim2.new(0, 58, 0, 8), UDim2.new(1, -116, 1, -16), C.white, 16, false)
tl.TextWrapped = true
button(spectate, "NextButton", "▶", UDim2.new(1, -52, 0.5, -22), UDim2.fromOffset(48, 44), C.panel)
spectate.Visible = false

gui.Parent = StarterGui
local n = 0
for _ in gui:GetDescendants() do
	n += 1
end
return { hudInstances = n }

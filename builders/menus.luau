--!strict
-- Builds StarterGui.Shop (loja + inventário, one window) and StarterGui.Settings (ajustes).
-- ShopController / SettingsController bind to these names. Same look as builders/hud.luau: station
-- enamel plates from ReplicatedStorage.Shared.Ui.Theme. Character pictures are ViewportFrames with
-- a still, whole figure (RigPreview); nothing spins.
-- Laid out in 1280x720 offsets; each window has a UIScale "Fit" set from the screen size.
-- Run in edit mode (run_luau); it replaces any Shop / Settings already in StarterGui.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local themeModule = (ReplicatedStorage :: any).Shared.Ui.Theme:Clone()
local Theme = require(themeModule) :: any
themeModule:Destroy()
local C = Theme.color
local SZ = Theme.size
local W = Theme.weight
local LEFT, RIGHT, CENTER = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right, Enum.TextXAlignment.Center

for _, n in { "Shop", "Settings" } do
	local old = StarterGui:FindFirstChild(n)
	if old then
		old:Destroy()
	end
end

-- Kit -------------------------------------------------------------------------------------------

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

local function lip(f: GuiObject, h: number)
	local g = Instance.new("UIGradient")
	g.Name = "Lip"
	g.Rotation = 90
	g.Color = Theme.lipSequence(h)
	g.Parent = f
end

local function text(parent: Instance, name: string, value: string, pos: UDim2, size: UDim2, px: number, color: Color3, x: Enum.TextXAlignment, weight: Enum.FontWeight?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.Text = value
	l.FontFace = Font.new(Theme.font, weight or W.body)
	l.TextSize = px
	l.TextColor3 = color
	l.TextXAlignment = x
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.Parent = parent
	return l
end

local function wrapped(l: TextLabel): TextLabel
	l.TextWrapped = true
	l.TextTruncate = Enum.TextTruncate.None
	l.TextYAlignment = Enum.TextYAlignment.Top
	return l
end

-- a plate button; `kind` = "primary" (amber, ink text), "quiet" (well) or "plain" (enamel)
local function button(parent: Instance, name: string, pos: UDim2, size: UDim2, label: string, kind: string?): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Position = pos
	b.Size = size
	b.Text = ""
	b.AutoButtonColor = false
	b.BorderSizePixel = 0
	local primary = kind == "primary"
	b.BackgroundColor3 = if primary then C.amber elseif kind == "plain" then C.enamel else C.well
	b:SetAttribute("Kind", kind or "quiet")
	corner(b, Theme.radius)
	lip(b, size.Y.Offset)
	text(b, "Label", label, UDim2.fromOffset(0, 0), UDim2.new(1, 0, 1, -Theme.lip), SZ.body, if primary then C.ink else C.cream, CENTER, W.label)
	b.Parent = parent
	return b
end

local function screen(name: string, order: number): ScreenGui
	local g = Instance.new("ScreenGui")
	g.Name = name
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = order
	g.Enabled = false
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	return g
end

local function scrim(parent: Instance, name: string, alpha: number): Frame
	local s = box(parent, name, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), C.scrim, alpha)
	s.Active = true -- swallows clicks behind the window
	return s
end

local function window(parent: Instance, name: string, w: number, h: number): Frame
	local f = box(parent, name, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(w, h), C.enamel)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Active = true
	corner(f, Theme.radius)
	lip(f, h)
	local fit = Instance.new("UIScale")
	fit.Name = "Fit"
	fit.Parent = f
	return f
end

-- a still 3D figure (ShopController fills it with RigPreview)
local function rigView(parent: Instance, name: string, pos: UDim2, size: UDim2): ViewportFrame
	local v = Instance.new("ViewportFrame")
	v.Name = name
	v.Position = pos
	v.Size = size
	v.BackgroundColor3 = C.well
	v.BorderSizePixel = 0
	v.Ambient = Color3.fromRGB(150, 154, 148)
	v.LightColor = Color3.fromRGB(255, 246, 228)
	v.LightDirection = Vector3.new(-0.5, -1, 0.6)
	corner(v, 1)
	v.Parent = parent
	return v
end

local function grid(parent: Instance, name: string, pos: UDim2, size: UDim2, cell: Vector2): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.Name = name
	s.Position = pos
	s.Size = size
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.ScrollBarThickness = 4
	s.ScrollBarImageColor3 = C.muted
	s.CanvasSize = UDim2.new()
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.fromOffset(cell.X, cell.Y)
	g.CellPadding = UDim2.fromOffset(12, 12)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.Parent = s
	s.Parent = parent
	return s
end

local function backRow(parent: Instance, prefix: string): Frame
	local row = box(parent, `{prefix}Top`, UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 44))
	button(row, `{prefix}Back`, UDim2.fromOffset(0, 0), UDim2.fromOffset(100, 44), "Voltar")
	text(row, `{prefix}Title`, "", UDim2.fromOffset(116, 0), UDim2.fromOffset(380, 44), SZ.title + 2, C.cream, LEFT, W.label)
	return row
end

-- a card: picture, name, one line, status (price in amber)
local function cardTemplate(parent: Instance, name: string, w: number, h: number, viewH: number): TextButton
	local card = Instance.new("TextButton")
	card.Name = name
	card.Text = ""
	card.Size = UDim2.fromOffset(w, h) -- the grid sets it too; kept for the 44 px check
	card.AutoButtonColor = false
	card.BackgroundColor3 = C.well
	card.BorderSizePixel = 0
	corner(card, Theme.radius)
	local sel = Instance.new("UIStroke") -- selection only: the one job strokes have in this UI
	sel.Name = "Stroke"
	sel.Color = C.cream
	sel.Thickness = 2
	sel.Transparency = 1
	sel.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	sel.Parent = card
	rigView(card, "CardView", UDim2.fromOffset(6, 6), UDim2.new(1, -12, 0, viewH))
	card.Visible = false
	card.Parent = parent
	return card
end

-- Shop ------------------------------------------------------------------------------------------

local shop = screen("Shop", 20)
scrim(shop, "Scrim", 0.3)
local win = window(shop, "Window", 1120, 640)

-- header: title, team tabs (line badges), credits, the other window, close
local header = box(win, "Header", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 64))
text(header, "Title", "Loja", UDim2.fromOffset(24, 0), UDim2.fromOffset(150, 64), SZ.number + 4, C.cream, LEFT, W.number)
for i, tab in { { "TabHeroes", "Heróis", 120, C.hero }, { "TabVariants", "Variantes", 140, C.variant }, { "TabEmotes", "Emotes", 120, C.cream } } do
	local b = Instance.new("TextButton")
	b.Name = tab[1] :: string
	b.Position = UDim2.fromOffset(if i == 1 then 178 elseif i == 2 then 306 else 454, 10)
	b.Size = UDim2.fromOffset(tab[3] :: number, 44)
	b.BackgroundTransparency = 1
	b.Text = ""
	b.AutoButtonColor = false
	box(b, "Mark", UDim2.fromOffset(10, 16), UDim2.fromOffset(10, 12), tab[4] :: Color3)
	text(b, "Label", tab[2] :: string, UDim2.fromOffset(32, 0), UDim2.new(1, -36, 1, 0), SZ.title, C.cream, LEFT, W.label)
	b.Parent = header
end
-- one marker slides under the active tab (ShopController)
box(header, "TabMarker", UDim2.fromOffset(178, 56), UDim2.fromOffset(120, 3), C.cream)
local credits = box(header, "Credits", UDim2.fromOffset(760, 0), UDim2.fromOffset(136, 64))
text(credits, "ShopCredits", "0", UDim2.fromOffset(0, 10), UDim2.fromOffset(136, 26), SZ.number, C.amber, RIGHT, W.number)
text(credits, "CreditsCaption", "créditos", UDim2.fromOffset(0, 34), UDim2.fromOffset(136, 16), SZ.caption, C.muted, RIGHT)
button(header, "OtherButton", UDim2.fromOffset(912, 10), UDim2.fromOffset(140, 44), "Inventário")
button(header, "CloseButton", UDim2.fromOffset(1062, 10), UDim2.fromOffset(44, 44), "X")
box(win, "HeaderRule", UDim2.fromOffset(0, 64), UDim2.new(1, 0, 0, 2), C.lip)

-- left: list / details / skins
local left = box(win, "Left", UDim2.fromOffset(20, 82), UDim2.fromOffset(664, 540))

local listView = box(left, "ListView", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
local notice = box(listView, "Notice", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 40), C.cream)
corner(notice, 1)
box(notice, "Edge", UDim2.fromScale(0, 0), UDim2.new(0, 6, 1, 0), C.variant)
text(notice, "NoticeText", "", UDim2.fromOffset(18, 0), UDim2.new(1, -28, 1, 0), SZ.caption + 1, C.ink, LEFT, W.label)
notice.Visible = false
local cards = grid(listView, "Cards", UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), Vector2.new(157, 176))
local card = cardTemplate(cards, "CardTemplate", 157, 176, 92)
text(card, "CardName", "", UDim2.fromOffset(12, 102), UDim2.new(1, -24, 0, 22), SZ.title, C.cream, LEFT, W.label)
text(card, "CardTag", "", UDim2.fromOffset(12, 124), UDim2.new(1, -24, 0, 16), SZ.caption, C.muted, LEFT)
text(card, "CardStatus", "", UDim2.fromOffset(12, 144), UDim2.new(1, -24, 0, 22), SZ.body, C.cream, LEFT, W.number)

local details = box(left, "DetailsView", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
local dtop = backRow(details, "Details")
text(dtop, "HealthCaption", "Vida", UDim2.new(1, -130, 0, 0), UDim2.fromOffset(60, 44), SZ.caption, C.muted, RIGHT)
text(dtop, "HealthValue", "", UDim2.new(1, -64, 0, 0), UDim2.fromOffset(64, 44), SZ.number, C.amber, RIGHT, W.number)
local moves = box(details, "Moves", UDim2.fromOffset(0, 56), UDim2.new(1, 0, 1, -56))
local ml = Instance.new("UIListLayout")
ml.Padding = UDim.new(0, 8)
ml.SortOrder = Enum.SortOrder.LayoutOrder
ml.Parent = moves
local move = box(moves, "MoveTemplate", UDim2.new(), UDim2.new(1, 0, 0, 96), C.well)
corner(move, Theme.radius)
local slotBox = box(move, "SlotBox", UDim2.fromOffset(14, 14), UDim2.fromOffset(52, 52), C.enamel)

text(slotBox, "MoveKey", "Q", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), SZ.number, C.cream, CENTER, W.number)
text(slotBox, "MoveNum", "", UDim2.fromScale(0, 0), UDim2.fromScale(0, 0), SZ.caption, C.muted, LEFT) -- kept for the controller; empty
text(move, "MoveName", "", UDim2.fromOffset(82, 14), UDim2.fromOffset(300, 26), SZ.title + 2, C.cream, LEFT, W.label)
local kind = box(move, "MoveKind", UDim2.fromOffset(400, 18), UDim2.fromOffset(90, 20), C.enamel)
corner(kind, 2)
text(kind, "KindLabel", "", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), SZ.caption, C.cream, CENTER, W.label)
wrapped(text(move, "MoveText", "", UDim2.fromOffset(82, 44), UDim2.new(1, -96, 0, 44), SZ.body, C.muted, LEFT))
move.Visible = false
details.Visible = false

local skins = box(left, "SkinsView", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
local stop = backRow(skins, "Skins")
text(stop, "SkinCount", "", UDim2.new(1, -200, 0, 0), UDim2.fromOffset(200, 44), SZ.caption, C.muted, RIGHT)
local skinGrid = grid(skins, "SkinGrid", UDim2.fromOffset(0, 56), UDim2.new(1, 0, 1, -56), Vector2.new(213, 222))
local skinCard = cardTemplate(skinGrid, "SkinCardTemplate", 213, 222, 104)
text(skinCard, "Rarity", "", UDim2.fromOffset(12, 114), UDim2.new(1, -24, 0, 16), SZ.caption, C.muted, LEFT, W.label)
text(skinCard, "SkinName", "", UDim2.fromOffset(12, 130), UDim2.new(1, -24, 0, 24), SZ.title, C.cream, LEFT, W.label)
wrapped(text(skinCard, "SkinTheme", "", UDim2.fromOffset(12, 154), UDim2.new(1, -24, 0, 34), SZ.caption, C.muted, LEFT))
text(skinCard, "SkinStatus", "", UDim2.fromOffset(12, 192), UDim2.new(1, -24, 0, 22), SZ.body, C.cream, LEFT, W.number)
local empty = box(skins, "EmptyNote", UDim2.fromOffset(0, 56), UDim2.new(1, 0, 0, 72), C.well)
corner(empty, Theme.radius)
wrapped(text(empty, "EmptyText", "Nenhuma skin deste personagem ainda. A loja tem as que faltam.", UDim2.fromOffset(16, 18), UDim2.new(1, -190, 0, 40), SZ.body, C.cream, LEFT))
button(empty, "GoShopButton", UDim2.new(1, -156, 0, 14), UDim2.fromOffset(140, 44), "Ver na loja", "primary")
empty.Visible = false
skins.Visible = false

-- right: the still 3D figure and the actions
local aside = box(win, "Aside", UDim2.fromOffset(702, 82), UDim2.fromOffset(398, 540), C.well)
corner(aside, Theme.radius)
local view = rigView(aside, "RigView", UDim2.fromOffset(12, 12), UDim2.fromOffset(374, 240))
view.BackgroundColor3 = C.enamel
local shade = box(view, "Floor", UDim2.new(0.5, -90, 1, -30), UDim2.fromOffset(180, 22), C.lip, 0.4)
corner(shade, 2)
local teamChip = text(aside, "TeamLine", "Herói", UDim2.fromOffset(12, 266), UDim2.fromOffset(60, 22), SZ.caption, C.cream, CENTER, W.label)
teamChip.BackgroundTransparency = 0
teamChip.BackgroundColor3 = C.hero
teamChip.AutomaticSize = Enum.AutomaticSize.X
local chipPad = Instance.new("UIPadding")
chipPad.PaddingLeft = UDim.new(0, 8)
chipPad.PaddingRight = UDim.new(0, 8)
chipPad.Parent = teamChip
corner(teamChip, 2)
text(aside, "AsideName", "", UDim2.fromOffset(12, 292), UDim2.fromOffset(374, 40), SZ.display, C.cream, LEFT, W.number)
wrapped(text(aside, "AsideDesc", "", UDim2.fromOffset(12, 334), UDim2.fromOffset(374, 44), SZ.body, C.muted, LEFT))
text(aside, "SkinLine", "", UDim2.fromOffset(12, 380), UDim2.fromOffset(374, 18), SZ.caption, C.cream, LEFT, W.label)
button(aside, "DetailsButton", UDim2.fromOffset(12, 408), UDim2.fromOffset(183, 48), "Golpes", "plain")
button(aside, "SkinsButton", UDim2.fromOffset(203, 408), UDim2.fromOffset(183, 48), "Skins", "plain")
local action = Instance.new("TextButton")
action.Name = "ActionButton"
action.Position = UDim2.fromOffset(12, 466)
action.Size = UDim2.fromOffset(374, 62)
action.Text = ""
action.AutoButtonColor = false
action.BackgroundColor3 = C.amber
action.BorderSizePixel = 0
corner(action, Theme.radius)
lip(action, 62)
text(action, "ActionLabel", "Comprar", UDim2.fromOffset(0, 8), UDim2.new(1, 0, 0, 26), SZ.title + 2, C.ink, CENTER, W.number)
text(action, "ActionSub", "", UDim2.fromOffset(0, 34), UDim2.new(1, 0, 0, 18), SZ.caption, C.ink, CENTER, W.label)
action.Parent = aside

-- right, on the Emotes tab: the emote's figure, "Ver a dança" and the wheel (ShopEmotes)
local ea = box(win, "EmoteAside", UDim2.fromOffset(702, 82), UDim2.fromOffset(398, 540), C.well)
corner(ea, Theme.radius)
local ev = rigView(ea, "EmoteView", UDim2.fromOffset(12, 12), UDim2.fromOffset(374, 288))
ev.BackgroundColor3 = C.enamel
text(ea, "EmoteName", "", UDim2.fromOffset(12, 308), UDim2.fromOffset(374, 40), SZ.display, C.cream, LEFT, W.number)
wrapped(text(ea, "EmoteDesc", "", UDim2.fromOffset(12, 350), UDim2.fromOffset(374, 42), SZ.body, C.muted, LEFT))
text(ea, "EmoteCredit", "", UDim2.fromOffset(12, 394), UDim2.fromOffset(374, 18), SZ.caption, C.muted, LEFT)
button(ea, "EmotePlay", UDim2.fromOffset(12, 422), UDim2.fromOffset(374, 48), "Ver a dança", "plain")
button(ea, "EmoteAction", UDim2.fromOffset(12, 478), UDim2.fromOffset(374, 50), "Pôr na roleta", "primary")
ea.Visible = false

-- toast (top centre, drops in)
local toast = Instance.new("TextButton")
toast.Name = "ShopToast"
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, 56)
toast.Size = UDim2.fromOffset(460, 46)
toast.Text = ""
toast.AutoButtonColor = false
toast.BackgroundColor3 = C.cream
toast.BorderSizePixel = 0
corner(toast, Theme.radius)
box(toast, "Edge", UDim2.fromScale(0, 0), UDim2.new(0, 6, 1, 0), C.amber)
text(toast, "ToastText", "", UDim2.fromOffset(20, 0), UDim2.new(1, -36, 1, 0), SZ.body, C.ink, LEFT, W.label)
local tfit = Instance.new("UIScale")
tfit.Name = "Fit"
tfit.Parent = toast
toast.Visible = false
toast.Parent = shop

-- confirm purchase
local confirm = scrim(shop, "Confirm", 0.35)
local cbox = window(confirm, "ConfirmBox", 420, 204)
text(cbox, "ConfirmWhat", "Comprar herói", UDim2.fromOffset(24, 20), UDim2.fromOffset(372, 18), SZ.caption, C.muted, LEFT, W.label)
text(cbox, "ConfirmTitle", "", UDim2.fromOffset(24, 38), UDim2.fromOffset(372, 36), SZ.display - 4, C.cream, LEFT, W.number)
text(cbox, "ConfirmPrice", "", UDim2.fromOffset(24, 80), UDim2.fromOffset(150, 30), SZ.number, C.amber, LEFT, W.number)
text(cbox, "ConfirmLeft", "", UDim2.fromOffset(170, 80), UDim2.fromOffset(226, 30), SZ.caption, C.muted, RIGHT)
button(cbox, "CancelButton", UDim2.fromOffset(24, 128), UDim2.fromOffset(182, 50), "Cancelar")
button(cbox, "ConfirmButton", UDim2.fromOffset(214, 128), UDim2.fromOffset(182, 50), "Comprar", "primary")
confirm.Visible = false

shop.Parent = StarterGui

-- Settings --------------------------------------------------------------------------------------

local settings = screen("Settings", 21)
scrim(settings, "Scrim", 0.3)
local swin = window(settings, "SettingsWindow", 912, 408)
text(swin, "Title", "Ajustes", UDim2.fromOffset(24, 0), UDim2.fromOffset(300, 64), SZ.number + 4, C.cream, LEFT, W.number)
button(swin, "SettingsClose", UDim2.new(1, -56, 0, 10), UDim2.fromOffset(44, 44), "X")
box(swin, "Rule", UDim2.fromOffset(0, 64), UDim2.new(1, 0, 0, 2), C.lip)
-- two columns, so the window stays readable on a phone lying down.
-- key, label, kind: "step" (- value +) or "toggle" (one button that cycles)
for column, specs in {
	{
		{ "musicVolume", "Música", "step" },
		{ "sfxVolume", "Efeitos sonoros", "step" },
		{ "cameraShake", "Tremor da câmera", "step" },
		{ "sensitivity", "Sensibilidade do mouse", "step" },
		{ "touchControls", "Controles de toque", "toggle" },
	},
	{
		{ "quality", "Gráficos", "toggle" },
		{ "carDetail", "Detalhe dos carros", "toggle" },
		{ "carDistance", "Distância do detalhe", "step" },
		{ "reduceFlashes", "Menos clarões na tela", "toggle" },
	},
} do
	local x = 24 + (column - 1) * 440
	for i, spec in specs do
		local row = box(swin, `Row_{spec[1]}`, UDim2.fromOffset(x, 84 + (i - 1) * 60), UDim2.fromOffset(424, 52), C.well)
		corner(row, Theme.radius)
		text(row, "RowLabel", spec[2], UDim2.fromOffset(16, 0), UDim2.fromOffset(230, 52), SZ.body, C.cream, LEFT, W.label)
		if spec[3] == "step" then
			button(row, "Minus", UDim2.new(1, -170, 0, 4), UDim2.fromOffset(44, 44), "-", "plain")
			text(row, "Value", "", UDim2.new(1, -122, 0, 0), UDim2.fromOffset(70, 52), SZ.title, C.amber, CENTER, W.number)
			button(row, "Plus", UDim2.new(1, -48, 0, 4), UDim2.fromOffset(44, 44), "+", "plain")
		else
			button(row, "Toggle", UDim2.new(1, -170, 0, 4), UDim2.fromOffset(166, 44), "", "plain")
		end
	end
	if column == 2 then
		wrapped(text(swin, "CarNote", "Distância em studs até onde os carros ficam detalhados. Mais longe pesa mais no celular.", UDim2.fromOffset(x + 16, 328), UDim2.fromOffset(392, 48), SZ.caption, C.muted, LEFT))
	end
end
settings.Parent = StarterGui

local n = 0
for _ in shop:GetDescendants() do
	n += 1
end
return { shop = n, settings = #settings:GetDescendants() }

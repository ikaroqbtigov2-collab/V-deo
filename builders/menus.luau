--!strict
-- Builds StarterGui.Shop (loja + inventário, one window) and StarterGui.Settings (ajustes),
-- following ui/mockups (Loja, LojaDetalhes, LojaSkins, LojaConfirmar, Inventario*).
-- ShopController / SettingsController bind to these names. Same style as builders/hud.luau.
-- Laid out in 1280x720 offsets; each window has a UIScale "Fit" set from the screen size.
-- Run in edit mode (run_luau); it replaces any Shop / Settings already in StarterGui.

local StarterGui = game:GetService("StarterGui")

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local C = {
	panel = rgb(15, 17, 22),
	window = rgb(18, 20, 24),
	aside = rgb(27, 29, 35),
	well = rgb(31, 33, 39),
	text = rgb(236, 234, 228),
	muted = rgb(154, 156, 162),
	soft = rgb(184, 186, 192),
	notice = rgb(207, 203, 191),
	bronze = rgb(196, 176, 124),
	ink = rgb(21, 22, 26),
	scrim = rgb(8, 9, 12),
}

local OSWALD = "rbxasset://fonts/families/Oswald.json"
local MONTSERRAT = "rbxasset://fonts/families/Montserrat.json"
local LEFT, RIGHT, CENTER = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right, Enum.TextXAlignment.Center
local WHITE = Color3.new(1, 1, 1)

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

local function text(parent: Instance, name: string, value: string, pos: UDim2, size: UDim2, font: string, px: number, color: Color3, x: Enum.TextXAlignment, weight: Enum.FontWeight?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.Text = value
	l.FontFace = Font.new(font, weight or Enum.FontWeight.Medium)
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

-- outlined button with an Oswald label
local function button(parent: Instance, name: string, pos: UDim2, size: UDim2, label: string, px: number?, accent: boolean?): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Position = pos
	b.Size = size
	b.Text = ""
	b.AutoButtonColor = false
	b.BorderSizePixel = 0
	b.BackgroundColor3 = C.window
	b.BackgroundTransparency = 1
	corner(b, 3)
	stroke(b, if accent then C.bronze else WHITE, if accent then 0.4 else 0.82)
	text(b, "Label", label, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), OSWALD, px or 15, C.text, CENTER)
	b.Parent = parent
	return b
end

local function coin(parent: Instance, pos: UDim2, px: number): Frame
	local c = box(parent, "Coin", pos, UDim2.fromOffset(px, px))
	corner(c, px)
	stroke(c, C.bronze, 0, 1.3)
	text(c, "Symbol", "C", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), OSWALD, math.max(8, math.floor(px * 0.56)), C.bronze, CENTER)
	return c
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
	local f = box(parent, name, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(w, h), C.window, 0.03)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Active = true
	corner(f, 4)
	stroke(f, WHITE, 0.88)
	local fit = Instance.new("UIScale")
	fit.Name = "Fit"
	fit.Parent = f
	return f
end

-- tiny blocky figure in the palette colours (cards); the aside shows a real 3D preview
local function figure(parent: Instance, px: number)
	local fig = box(parent, "Figure", UDim2.new(0.5, 0, 1, -6), UDim2.fromOffset(px, px * 1.5))
	fig.AnchorPoint = Vector2.new(0.5, 1)
	local u = px / 10
	local function block(name: string, x: number, y: number, w: number, h: number)
		local b = box(fig, name, UDim2.fromOffset(x * u, y * u), UDim2.fromOffset(w * u, h * u), C.muted)
		corner(b, 1)
	end
	block("Head", 3, 0, 4, 4)
	block("Band", 3, 1.6, 4, 0.8)
	block("Torso", 2, 4.4, 6, 5)
	block("ArmL", 0.4, 4.4, 1.4, 5)
	block("ArmR", 8.2, 4.4, 1.4, 5)
	block("Belt", 2, 8.4, 6, 0.8)
	block("Legs", 2, 9.4, 6, 5.4)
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
	g.CellPadding = UDim2.fromOffset(10, 10)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.Parent = s
	s.Parent = parent
	return s
end

local function backRow(parent: Instance, prefix: string): Frame
	local row = box(parent, `{prefix}Top`, UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 44))
	button(row, `{prefix}Back`, UDim2.fromOffset(0, 0), UDim2.fromOffset(110, 44), "< VOLTAR")
	text(row, `{prefix}Title`, "", UDim2.fromOffset(126, 0), UDim2.fromOffset(380, 44), OSWALD, 20, C.text, LEFT)
	return row
end

-- Shop ------------------------------------------------------------------------------------------

local shop = screen("Shop", 20)
scrim(shop, "Scrim", 0.26)
local win = window(shop, "Window", 1120, 640)

-- header
local header = box(win, "Header", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 60))
text(header, "Title", "LOJA", UDim2.fromOffset(24, 0), UDim2.fromOffset(150, 60), OSWALD, 26, C.text, LEFT)
for i, tab in { { "TabHeroes", "HERÓIS", 110 }, { "TabVariants", "VARIANTES", 130 } } do
	local b = Instance.new("TextButton")
	b.Name = tab[1] :: string
	b.Position = UDim2.fromOffset(if i == 1 then 180 else 294, 0)
	b.Size = UDim2.fromOffset(tab[3] :: number, 60)
	b.BackgroundTransparency = 1
	b.Text = ""
	b.AutoButtonColor = false
	text(b, "Label", tab[2] :: string, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), OSWALD, 16, C.text, CENTER)
	box(b, "Underline", UDim2.new(0, 0, 1, -2), UDim2.new(1, 0, 0, 2), C.bronze)
	b.Parent = header
end
local credits = box(header, "Credits", UDim2.fromOffset(780, 0), UDim2.fromOffset(110, 60))
coin(credits, UDim2.fromOffset(0, 19), 22)
text(credits, "ShopCredits", "0", UDim2.fromOffset(30, 0), UDim2.fromOffset(80, 60), OSWALD, 20, C.text, LEFT, Enum.FontWeight.Regular)
button(header, "OtherButton", UDim2.fromOffset(906, 8), UDim2.fromOffset(150, 44), "INVENTÁRIO")
button(header, "CloseButton", UDim2.fromOffset(1064, 8), UDim2.fromOffset(44, 44), "X", 20)
box(win, "HeaderRule", UDim2.fromOffset(0, 60), UDim2.new(1, 0, 0, 1), WHITE, 0.9)

-- left: list / details / skins
local left = box(win, "Left", UDim2.fromOffset(18, 78), UDim2.fromOffset(666, 544))

local listView = box(left, "ListView", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
local notice = box(listView, "Notice", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 40), C.bronze, 0.93)
box(notice, "Edge", UDim2.fromScale(0, 0), UDim2.new(0, 2, 1, 0), C.bronze)
text(notice, "NoticeText", "", UDim2.fromOffset(14, 0), UDim2.new(1, -24, 1, 0), MONTSERRAT, 12, C.notice, LEFT)
notice.Visible = false
local cards = grid(listView, "Cards", UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), Vector2.new(159, 172))
local card = Instance.new("TextButton")
card.Name = "CardTemplate"
card.Text = ""
card.Size = UDim2.fromOffset(159, 172) -- the grid sets it too; kept for the 44 px check
card.AutoButtonColor = false
card.BackgroundColor3 = C.aside
card.BorderSizePixel = 0
corner(card, 3)
stroke(card, WHITE, 0.9)
local cardPreview = box(card, "Preview", UDim2.fromOffset(8, 8), UDim2.new(1, -16, 0, 88), C.well)
cardPreview.ClipsDescendants = true
corner(cardPreview, 2)
figure(cardPreview, 40)
text(card, "CardName", "", UDim2.fromOffset(10, 100), UDim2.new(1, -20, 0, 24), OSWALD, 18, C.text, LEFT)
text(card, "CardTag", "", UDim2.fromOffset(10, 123), UDim2.new(1, -20, 0, 14), MONTSERRAT, 11, C.muted, LEFT)
coin(card, UDim2.fromOffset(10, 147), 14)
text(card, "CardStatus", "", UDim2.fromOffset(30, 142), UDim2.new(1, -40, 0, 24), MONTSERRAT, 12, C.text, LEFT, Enum.FontWeight.SemiBold)
card.Visible = false
card.Parent = cards

local details = box(left, "DetailsView", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
local dtop = backRow(details, "Details")
text(dtop, "HealthCaption", "VIDA", UDim2.new(1, -120, 0, 0), UDim2.fromOffset(60, 44), MONTSERRAT, 11, C.muted, RIGHT)
text(dtop, "HealthValue", "", UDim2.new(1, -54, 0, 0), UDim2.fromOffset(54, 44), OSWALD, 20, C.text, RIGHT, Enum.FontWeight.Regular)
local moves = box(details, "Moves", UDim2.fromOffset(0, 56), UDim2.new(1, 0, 1, -56))
local ml = Instance.new("UIListLayout")
ml.Padding = UDim.new(0, 8)
ml.SortOrder = Enum.SortOrder.LayoutOrder
ml.Parent = moves
local move = box(moves, "MoveTemplate", UDim2.new(), UDim2.new(1, 0, 0, 96), C.aside)
corner(move, 3)
stroke(move, WHITE, 0.9)
local slotBox = box(move, "SlotBox", UDim2.fromOffset(16, 16), UDim2.fromOffset(64, 64), C.panel, 0.2)
corner(slotBox, 3)
stroke(slotBox, WHITE, 0.86)
text(slotBox, "MoveNum", "1", UDim2.fromOffset(8, 4), UDim2.fromOffset(30, 30), OSWALD, 26, C.text, LEFT, Enum.FontWeight.Regular)
text(slotBox, "MoveKey", "Q", UDim2.new(1, -30, 0, 6), UDim2.fromOffset(24, 16), OSWALD, 13, C.muted, RIGHT)
text(move, "MoveName", "", UDim2.fromOffset(96, 16), UDim2.fromOffset(300, 26), OSWALD, 19, C.text, LEFT)
local kind = box(move, "MoveKind", UDim2.fromOffset(400, 20), UDim2.fromOffset(90, 18))
corner(kind, 2)
stroke(kind, C.bronze, 0.5)
text(kind, "KindLabel", "", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), MONTSERRAT, 10, C.bronze, CENTER, Enum.FontWeight.Bold)
wrapped(text(move, "MoveText", "", UDim2.fromOffset(96, 46), UDim2.new(1, -112, 0, 40), MONTSERRAT, 12, C.soft, LEFT))
move.Visible = false
details.Visible = false

local skins = box(left, "SkinsView", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
local stop = backRow(skins, "Skins")
text(stop, "SkinCount", "", UDim2.new(1, -200, 0, 0), UDim2.fromOffset(200, 44), MONTSERRAT, 12, C.muted, RIGHT)
local skinGrid = grid(skins, "SkinGrid", UDim2.fromOffset(0, 56), UDim2.new(1, 0, 1, -56), Vector2.new(215, 214))
local skinCard = Instance.new("TextButton")
skinCard.Name = "SkinCardTemplate"
skinCard.Text = ""
skinCard.Size = UDim2.fromOffset(215, 214) -- the grid sets it too; kept for the 44 px check
skinCard.AutoButtonColor = false
skinCard.BackgroundColor3 = C.aside
skinCard.BorderSizePixel = 0
corner(skinCard, 3)
stroke(skinCard, WHITE, 0.9)
local skinPreview = box(skinCard, "Preview", UDim2.fromOffset(8, 8), UDim2.new(1, -16, 0, 100), C.well)
skinPreview.ClipsDescendants = true
corner(skinPreview, 2)
figure(skinPreview, 44)
text(skinCard, "Rarity", "", UDim2.fromOffset(10, 114), UDim2.new(1, -20, 0, 14), MONTSERRAT, 10, C.muted, LEFT, Enum.FontWeight.Bold)
text(skinCard, "SkinName", "", UDim2.fromOffset(10, 128), UDim2.new(1, -20, 0, 24), OSWALD, 19, C.text, LEFT)
wrapped(text(skinCard, "SkinTheme", "", UDim2.fromOffset(10, 152), UDim2.new(1, -20, 0, 32), MONTSERRAT, 11, C.muted, LEFT))
coin(skinCard, UDim2.fromOffset(10, 191), 14)
text(skinCard, "SkinStatus", "", UDim2.fromOffset(30, 186), UDim2.new(1, -40, 0, 24), MONTSERRAT, 12, C.text, LEFT, Enum.FontWeight.SemiBold)
skinCard.Visible = false
skinCard.Parent = skinGrid
local empty = box(skins, "EmptyNote", UDim2.fromOffset(0, 56), UDim2.new(1, 0, 0, 72))
corner(empty, 3)
stroke(empty, WHITE, 0.82)
wrapped(text(empty, "EmptyText", "Você ainda não tem skins para este personagem.", UDim2.fromOffset(16, 28), UDim2.new(1, -190, 0, 20), MONTSERRAT, 12, C.soft, LEFT))
button(empty, "GoShopButton", UDim2.new(1, -156, 0, 14), UDim2.fromOffset(140, 44), "VER NA LOJA", 15, true)
empty.Visible = false
skins.Visible = false

-- right: 3D preview and actions
local aside = box(win, "Aside", UDim2.fromOffset(702, 78), UDim2.fromOffset(400, 544), C.aside)
corner(aside, 3)
stroke(aside, WHITE, 0.9)
local view = Instance.new("ViewportFrame")
view.Name = "RigView"
view.Position = UDim2.fromOffset(14, 14)
view.Size = UDim2.fromOffset(372, 236)
view.BackgroundColor3 = rgb(30, 32, 38)
view.BorderSizePixel = 0
view.Ambient = rgb(150, 152, 160)
view.LightColor = rgb(255, 250, 240)
view.LightDirection = Vector3.new(-0.6, -1, -0.5)
corner(view, 2)
view.Parent = aside
local shade = box(view, "Floor", UDim2.new(0.5, -100, 0.86, -17), UDim2.fromOffset(200, 34), rgb(0, 0, 0), 0.6)
corner(shade, 17)
text(view, "DragHint", "ARRASTE PARA GIRAR", UDim2.fromOffset(12, 8), UDim2.fromOffset(200, 16), MONTSERRAT, 10, rgb(110, 113, 120), LEFT, Enum.FontWeight.SemiBold)
local rotL = button(view, "RotateLeft", UDim2.new(0, 8, 1, -52), UDim2.fromOffset(44, 44), "<", 18)
rotL.BackgroundTransparency = 0.3
rotL.BackgroundColor3 = C.panel
local rotR = button(view, "RotateRight", UDim2.new(1, -52, 1, -52), UDim2.fromOffset(44, 44), ">", 18)
rotR.BackgroundTransparency = 0.3
rotR.BackgroundColor3 = C.panel
text(aside, "TeamLine", "", UDim2.fromOffset(14, 260), UDim2.fromOffset(372, 16), MONTSERRAT, 11, C.muted, LEFT, Enum.FontWeight.Bold)
text(aside, "AsideName", "", UDim2.fromOffset(14, 276), UDim2.fromOffset(372, 36), OSWALD, 30, C.text, LEFT)
wrapped(text(aside, "AsideDesc", "", UDim2.fromOffset(14, 316), UDim2.fromOffset(372, 58), MONTSERRAT, 13, C.soft, LEFT))
text(aside, "SkinLine", "", UDim2.fromOffset(14, 380), UDim2.fromOffset(372, 16), MONTSERRAT, 12, C.bronze, LEFT)
button(aside, "DetailsButton", UDim2.fromOffset(14, 418), UDim2.fromOffset(182, 48), "MAIS DETALHES")
button(aside, "SkinsButton", UDim2.fromOffset(204, 418), UDim2.fromOffset(182, 48), "SKINS")
local action = Instance.new("TextButton")
action.Name = "ActionButton"
action.Position = UDim2.fromOffset(14, 474)
action.Size = UDim2.fromOffset(372, 56)
action.Text = ""
action.AutoButtonColor = false
action.BackgroundColor3 = C.bronze
action.BorderSizePixel = 0
corner(action, 3)
stroke(action, C.bronze, 0)
text(action, "ActionLabel", "COMPRAR", UDim2.fromOffset(0, 8), UDim2.new(1, 0, 0, 24), OSWALD, 17, C.ink, CENTER)
text(action, "ActionSub", "", UDim2.fromOffset(0, 31), UDim2.new(1, 0, 0, 16), MONTSERRAT, 11, rgb(60, 54, 40), CENTER, Enum.FontWeight.SemiBold)
action.Parent = aside

-- toast (top centre)
local toast = Instance.new("TextButton")
toast.Name = "ShopToast"
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, 56)
toast.Size = UDim2.fromOffset(440, 44)
toast.Text = ""
toast.AutoButtonColor = false
toast.BackgroundColor3 = C.panel
toast.BackgroundTransparency = 0.05
toast.BorderSizePixel = 0
corner(toast, 3)
stroke(toast, C.bronze, 0.4)
text(toast, "ToastText", "", UDim2.fromOffset(16, 0), UDim2.new(1, -32, 1, 0), MONTSERRAT, 13, C.text, CENTER, Enum.FontWeight.SemiBold)
local tfit = Instance.new("UIScale")
tfit.Name = "Fit"
tfit.Parent = toast
toast.Visible = false
toast.Parent = shop

-- confirm purchase
local confirm = scrim(shop, "Confirm", 0.3)
local cbox = window(confirm, "ConfirmBox", 420, 196)
cbox.BackgroundColor3 = C.aside
text(cbox, "ConfirmWhat", "COMPRAR HERÓI", UDim2.fromOffset(24, 22), UDim2.fromOffset(372, 14), MONTSERRAT, 11, C.muted, LEFT, Enum.FontWeight.Bold)
text(cbox, "ConfirmTitle", "", UDim2.fromOffset(24, 38), UDim2.fromOffset(372, 34), OSWALD, 26, C.text, LEFT)
coin(cbox, UDim2.fromOffset(24, 82), 18)
text(cbox, "ConfirmPrice", "", UDim2.fromOffset(50, 76), UDim2.fromOffset(120, 30), OSWALD, 22, C.text, LEFT, Enum.FontWeight.Regular)
text(cbox, "ConfirmLeft", "", UDim2.fromOffset(170, 76), UDim2.fromOffset(226, 30), MONTSERRAT, 12, C.muted, LEFT)
button(cbox, "CancelButton", UDim2.fromOffset(24, 124), UDim2.fromOffset(182, 48), "CANCELAR", 16)
local ok = button(cbox, "ConfirmButton", UDim2.fromOffset(214, 124), UDim2.fromOffset(182, 48), "CONFIRMAR", 16)
ok.BackgroundColor3 = C.bronze
ok.BackgroundTransparency = 0;
(ok:FindFirstChild("Label") :: TextLabel).TextColor3 = C.ink
confirm.Visible = false

shop.Parent = StarterGui

-- Settings --------------------------------------------------------------------------------------

local settings = screen("Settings", 21)
scrim(settings, "Scrim", 0.3)
local swin = window(settings, "SettingsWindow", 560, 452)
text(swin, "Title", "AJUSTES", UDim2.fromOffset(24, 0), UDim2.fromOffset(300, 60), OSWALD, 26, C.text, LEFT)
button(swin, "SettingsClose", UDim2.new(1, -56, 0, 8), UDim2.fromOffset(44, 44), "X", 20)
box(swin, "Rule", UDim2.fromOffset(0, 60), UDim2.new(1, 0, 0, 1), WHITE, 0.9)
local rows = box(swin, "Rows", UDim2.fromOffset(24, 76), UDim2.new(1, -48, 1, -92))
local rl = Instance.new("UIListLayout")
rl.Padding = UDim.new(0, 8)
rl.SortOrder = Enum.SortOrder.LayoutOrder
rl.Parent = rows
-- key, label, kind: "step" (- value +) or "toggle" (one button that cycles)
for i, spec in {
	{ "musicVolume", "Música", "step" },
	{ "sfxVolume", "Efeitos sonoros", "step" },
	{ "cameraShake", "Tremor da câmera", "step" },
	{ "sensitivity", "Sensibilidade", "step" },
	{ "quality", "Qualidade gráfica", "toggle" },
	{ "reduceFlashes", "Reduzir clarões", "toggle" },
} do
	local row = box(rows, `Row_{spec[1]}`, UDim2.new(), UDim2.new(1, 0, 0, 52), C.aside)
	row.LayoutOrder = i
	corner(row, 3)
	text(row, "RowLabel", spec[2], UDim2.fromOffset(16, 0), UDim2.fromOffset(240, 52), MONTSERRAT, 14, C.text, LEFT, Enum.FontWeight.SemiBold)
	if spec[3] == "step" then
		button(row, "Minus", UDim2.new(1, -170, 0, 4), UDim2.fromOffset(44, 44), "-", 20)
		text(row, "Value", "", UDim2.new(1, -122, 0, 0), UDim2.fromOffset(70, 52), OSWALD, 18, C.text, CENTER, Enum.FontWeight.Regular)
		button(row, "Plus", UDim2.new(1, -48, 0, 4), UDim2.fromOffset(44, 44), "+", 20)
	else
		button(row, "Toggle", UDim2.new(1, -170, 0, 4), UDim2.fromOffset(166, 44), "", 15)
	end
end
settings.Parent = StarterGui

local n = 0
for _ in shop:GetDescendants() do
	n += 1
end
return { shop = n, settings = #settings:GetDescendants() }

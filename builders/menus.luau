--!strict
-- Builds StarterGui.Settings (ajustes); SettingsController binds to these names. Same look as builders/hud.luau:
-- station enamel plates from ReplicatedStorage.Shared.Ui.Theme. The window has a UIScale "Fit" set from the screen size.
-- (The shop, the draw, the result, the arrival and the tips build themselves: Shared/Ui/Kit and their controllers.)
-- Run in edit mode (run_luau); it replaces what is already in StarterGui.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local themeModule = (ReplicatedStorage :: any).Shared.Ui.Theme:Clone()
local Theme = require(themeModule) :: any
themeModule:Destroy()
local C = Theme.color
local SZ = Theme.size
local W = Theme.weight
local LEFT, CENTER = Enum.TextXAlignment.Left, Enum.TextXAlignment.Center

for _, n in { "Shop", "Settings" } do -- "Shop": the window of an older version; the shop now builds itself (ShopController)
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

-- Settings --------------------------------------------------------------------------------------

local settings = screen("Settings", 21)
scrim(settings, "Scrim", 0.3)
local swin = window(settings, "SettingsWindow", 912, 420)
text(swin, "Title", "Ajustes", UDim2.fromOffset(24, 0), UDim2.fromOffset(300, 64), SZ.number + 4, C.cream, LEFT, W.number)
button(swin, "SettingsClose", UDim2.new(1, -56, 0, 10), UDim2.fromOffset(44, 44), "X")
box(swin, "Rule", UDim2.fromOffset(0, 64), UDim2.new(1, 0, 0, 2), C.lip)
-- two columns; SettingsController puts them under each other on a phone standing, and the list scrolls when it is short.
local list = Instance.new("ScrollingFrame")
list.Name = "Rows"
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.Position = UDim2.fromOffset(0, 66)
list.Size = UDim2.new(1, 0, 1, -66 - Theme.lip)
list.CanvasSize = UDim2.fromOffset(0, 350)
list.ScrollBarThickness = 4
list.ScrollBarImageColor3 = C.muted
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.Parent = swin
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
		{ "tips", "Dicas do começo", "toggle" }, -- a button: TipsController.again
	},
} do
	local x = 24 + (column - 1) * 440
	for i, spec in specs do
		local row = box(list, `Row_{spec[1]}`, UDim2.fromOffset(x, 18 + (i - 1) * 60), UDim2.fromOffset(424, 52), C.well)
		row:SetAttribute("Column", column)
		row:SetAttribute("Place", i)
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
		wrapped(text(list, "CarNote", "Distância em studs até onde os carros ficam detalhados. Mais longe pesa mais no celular.", UDim2.fromOffset(40, 320), UDim2.fromOffset(832, 20), SZ.caption, C.muted, LEFT))
	end
end
settings.Parent = StarterGui

return { settings = #settings:GetDescendants() }

--!strict
-- The parts full screens are made of (entrance plates, draw, result, tips, shop): plates, text and buttons with the
-- look of Theme, laid out on one of three stages. A stage is the size a screen is designed at; the frame is scaled to the
-- real screen and grows with it, so nothing is stretched.
--   pc    1280 x 720      land   844 x 390 (phone lying down)      port   390 x 844 (phone standing)

local Theme = require(script.Parent:WaitForChild("Theme"))
local Motion = require(script.Parent:WaitForChild("Motion"))

local Kit = {}

local C, W, SZ = Theme.color, Theme.weight, Theme.size
local LEFT = Enum.TextXAlignment.Left

export type View = { device: string, w: number, h: number, scale: number }

local STAGE: { [string]: { number } } = { pc = { 1280, 720 }, land = { 844, 390 }, port = { 390, 844 } }

-- Which stage a screen of `x` by `y` pixels gets, and its size in stage units (tested).
function Kit.view(x: number, y: number, touch: boolean?): View
	x, y = math.max(x, 1), math.max(y, 1)
	local device = if x < y * 0.9 then "port" elseif touch or y < 520 then "land" else "pc"
	local s = STAGE[device]
	local scale = math.clamp(math.min(x / s[1], y / s[2]), 0.4, 1.6)
	return { device = device, w = x / scale, h = y / scale, scale = scale }
end

-- A ScreenGui that covers everything under `order`, in the player's own PlayerGui.
function Kit.screen(name: string, order: number): ScreenGui
	local guis = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	local old = guis:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = order
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	pcall(function()
		-- the layout stays clear of a notch; backgrounds go on under it (Kit.bleed)
		(gui :: any).ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets;
		(gui :: any).ClipToDeviceSafeArea = false
	end)
	gui.Parent = guis
	return gui
end

Kit.BLEED = 160 -- px: more than any notch

-- Makes a background cover the whole screen, also outside the safe area.
function Kit.bleed(f: GuiObject)
	f.Position = UDim2.fromOffset(-Kit.BLEED, -Kit.BLEED)
	f.Size = UDim2.new(1, Kit.BLEED * 2, 1, Kit.BLEED * 2)
end

-- The view of the real screen, or of the part of it `gui` (a Kit.screen) may use.
function Kit.now(gui: ScreenGui?): View
	local camera = game:GetService("Workspace").CurrentCamera
	local size = if gui and gui.AbsoluteSize.X > 1 then gui.AbsoluteSize elseif camera then camera.ViewportSize else Vector2.new(1280, 720)
	return Kit.view(size.X, size.Y, game:GetService("UserInputService").TouchEnabled)
end

-- One value per stage.
function Kit.by<T>(view: View, pc: T, land: T, port: T): T
	return if view.device == "pc" then pc elseif view.device == "land" then land else port
end

function Kit.root(gui: Instance, view: View, name: string): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromOffset(view.w, view.h)
	local s = Instance.new("UIScale")
	s.Name = "Stage"
	s.Scale = view.scale
	s.Parent = f
	f.Parent = gui
	return f
end

function Kit.box(parent: Instance, name: string, x: number, y: number, w: number, h: number, color: Color3?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.BorderSizePixel = 0
	f.BackgroundTransparency = if color then 0 else 1
	f.BackgroundColor3 = color or C.enamel
	f.Parent = parent
	return f
end

function Kit.round(f: Instance, px: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px or Theme.radius)
	c.Parent = f
end

-- An enamel plate: the box with the darker lip on its bottom edge.
function Kit.plate(parent: Instance, name: string, x: number, y: number, w: number, h: number, color: Color3?): Frame
	local f = Kit.box(parent, name, x, y, w, h, color or C.enamel)
	Kit.round(f)
	local lip = Instance.new("Frame")
	lip.Name = "Lip"
	lip.BorderSizePixel = 0
	lip.BackgroundColor3 = (color or C.enamel):Lerp(Color3.new(), 0.45)
	lip.AnchorPoint = Vector2.new(0, 1)
	lip.Position = UDim2.fromScale(0, 1)
	lip.Size = UDim2.new(1, 0, 0, Theme.lip)
	lip.Parent = f
	return f
end

export type Text = { px: number?, color: Color3?, bold: boolean?, align: Enum.TextXAlignment?, wrap: boolean?, top: boolean? }

function Kit.text(parent: Instance, name: string, value: string, x: number, y: number, w: number, h: number, o: Text?): TextLabel
	local t: Text = o or {}
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromOffset(x, y)
	l.Size = UDim2.fromOffset(w, h)
	l.Text = value
	l.FontFace = Font.new(Theme.font, if t.bold then W.label else W.body)
	l.TextSize = t.px or SZ.body
	l.TextColor3 = t.color or C.cream
	l.TextXAlignment = t.align or LEFT
	l.TextWrapped = t.wrap == true
	l.TextTruncate = if t.wrap then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd
	l.TextYAlignment = if t.top or t.wrap then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center
	l.Parent = parent
	return l
end

local KIND: { [string]: { idle: Color3, hover: Color3, text: Color3 } } = {
	primary = { idle = C.amber, hover = C.amberHi, text = C.ink },
	plain = { idle = C.enamel, hover = C.enamelHi, text = C.cream },
	quiet = { idle = C.well, hover = C.enamelHi, text = C.cream },
	on = { idle = C.cream, hover = C.cream, text = C.ink },
	off = { idle = C.well, hover = C.well, text = C.muted }, -- cannot be pressed
}

-- Sets the look of a button made by Kit.button.
function Kit.dress(b: TextButton, kind: string, label: string?)
	local k = KIND[kind]
	b:SetAttribute("Kind", kind)
	b.BackgroundColor3 = k.idle
	b.Active = kind ~= "off"
	local l = b:FindFirstChild("Label") :: TextLabel
	l.TextColor3 = k.text
	if label then
		l.Text = label
	end
	(b:FindFirstChild("Lip") :: Frame).BackgroundColor3 = k.idle:Lerp(Color3.new(), 0.4)
end

-- Never smaller than 44 by 44 on its stage.
function Kit.button(parent: Instance, name: string, label: string, x: number, y: number, w: number, h: number, kind: string?, onTap: (() -> ())?, px: number?): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.AutoButtonColor = false
	b.BorderSizePixel = 0
	b.Position = UDim2.fromOffset(x, y)
	b.Size = UDim2.fromOffset(math.max(w, 44), math.max(h, 44))
	Kit.round(b)
	local lip = Instance.new("Frame")
	lip.Name = "Lip"
	lip.BorderSizePixel = 0
	lip.AnchorPoint = Vector2.new(0, 1)
	lip.Position = UDim2.fromScale(0, 1)
	lip.Size = UDim2.new(1, 0, 0, Theme.lip)
	lip.Parent = b
	local l = Kit.text(b, "Label", label, 0, 0, 0, 0, { px = px or SZ.body, bold = true, align = Enum.TextXAlignment.Center })
	l.Size = UDim2.new(1, 0, 1, -Theme.lip)
	Kit.dress(b, kind or "quiet")
	Motion.button(b, nil, function()
		local k = KIND[b:GetAttribute("Kind") or "quiet"]
		return { idle = k.idle, hover = k.hover }
	end)
	if onTap then
		b.Activated:Connect(function()
			if b.Active then
				onTap()
			end
		end)
	end
	b.Parent = parent
	return b
end

-- One move of a character: its key in a square, its name beside it. The special (G) has a brass square.
function Kit.move(parent: Instance, name: string, key: string, label: string, x: number, y: number, w: number, h: number, px: number?): Frame
	local f = Kit.box(parent, name, x, y, w, h, C.well)
	Kit.round(f)
	local s = h - 10
	local k = Kit.box(f, "Key", 5, 5, s, s, if key == "G" then C.amber else C.enamel)
	Kit.round(k)
	Kit.text(k, "Letter", key, 0, 0, s, s, { px = math.floor(s * 0.56), bold = true, color = if key == "G" then C.ink else C.cream, align = Enum.TextXAlignment.Center })
	Kit.text(f, "MoveName", label, h + 4, 0, w - h - 10, h, { px = px or SZ.body })
	return f
end

-- Slides `f` into its place from `dx, dy` away and shows it, after `wait` seconds. `f` starts hidden.
function Kit.arrive(f: GuiObject, wait: number, dx: number, dy: number)
	local home = f.Position
	f.Visible = false
	task.delay(wait, function()
		if f.Parent == nil then
			return
		end
		f.Position = home + UDim2.fromOffset(dx, dy)
		f.Visible = true
		Motion.to(f, 0.3, { Position = home }, Enum.EasingStyle.Quint)
	end)
end

-- A window onto a 3D figure (RigPreview fills it).
function Kit.window(parent: Instance, name: string, x: number, y: number, w: number, h: number, color: Color3?): ViewportFrame
	local v = Instance.new("ViewportFrame")
	v.Name = name
	v.Position = UDim2.fromOffset(x, y)
	v.Size = UDim2.fromOffset(w, h)
	v.BackgroundColor3 = color or C.well
	v.BorderSizePixel = 0
	v.Ambient = Color3.fromRGB(118, 122, 120)
	v.LightColor = Color3.fromRGB(255, 246, 228)
	v.LightDirection = Vector3.new(-0.5, -1, 0.6)
	v.Parent = parent
	return v
end

-- The empty strip at the top that Roblox's own buttons take: how far in the first and the last free points are, in pixels.
function Kit.topbar(screenWidth: number): (number, number)
	local ok, rect = pcall(function()
		return (game:GetService("GuiService") :: any).TopbarInset
	end)
	if ok and typeof(rect) == "Rect" and rect.Width > 0 then
		return rect.Min.X, math.max(screenWidth - rect.Max.X, 0)
	end
	return 104, 0
end

return Kit

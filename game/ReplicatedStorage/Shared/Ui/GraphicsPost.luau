--!strict
-- The post of "Gráficos avançados": five enamel signs that point at the test dummy, the estimated weight, a line that
-- explains the last change, and the two buttons. Three layouts (Kit.view): beside him on a computer and on a phone lying
-- down (each sign in one row), under him on a phone standing. It only shows and reports; GraphicsController decides.
-- Same as docs/animacoes/graficos.html. Pixels here are stage units.

local UserInputService = game:GetService("UserInputService")

local Shared = script.Parent.Parent
local GraphicsConfig = require(Shared:WaitForChild("Config"):WaitForChild("GraphicsConfig"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Motion = require(script.Parent:WaitForChild("Motion"))
local Theme = require(script.Parent:WaitForChild("Theme"))

local GraphicsPost = {}

local C = Theme.color
local CENTER, RIGHT = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local NIGHT = Color3.fromRGB(5, 6, 6)
local TIP = 26 -- how long the point of a sign is
local BARS = 16
local OUT = 60

type Layout = {
	x: number, y: number, w: number, h: number, -- the post
	left: number, title: number, sign: number, gap: number, px: number, name: number, opt: number, row: boolean, col: number, note: number,
}

local function layoutOf(view: Kit.View): Layout
	if view.device == "pc" then
		local w = math.min(476, view.w * 0.46)
		return { x = view.w - w, y = 0, w = w, h = view.h, left = 46, title = 34, sign = 86, gap = 7, px = 30, name = 19, opt = 16, row = false, col = 0, note = 42 }
	elseif view.device == "land" then
		local w = math.min(476, view.w * 0.55)
		return { x = view.w - w, y = 0, w = w, h = view.h, left = 38, title = 26, sign = 49, gap = 4, px = 21, name = 15, opt = 15, row = true, col = 126, note = 0 }
	end
	local h = 448
	return { x = 0, y = view.h - h, w = view.w, h = h, left = 34, title = 30, sign = 51, gap = 4, px = 24, name = 14, opt = 14, row = true, col = 116, note = 36 }
end

-- The part of the screen that is left for him, in pixels of the screen: { middle x, middle y, width, height } (tested).
function GraphicsPost.area(view: Kit.View): (number, number, number, number)
	local l, k = layoutOf(view), view.scale
	if view.device == "port" then
		local free = view.h - l.h
		return view.w / 2 * k, free / 2 * k, view.w * k, free * k
	end
	local free = view.w - l.w
	return free / 2 * k, view.h / 2 * k, free * k, view.h * k
end

export type Post = {
	root: Frame,
	render: (set: { [string]: any }, now: string?, note: string) -> (),
	tip: (on: boolean) -> (),
	arrive: () -> (),
	away: () -> (),
	busy: () -> boolean,
	first: () -> GuiObject,
	destroy: () -> (),
}
export type Doing = { pick: (key: string, value: any) -> (), reset: () -> (), done: () -> () }

function GraphicsPost.new(parent: Instance, view: Kit.View, touch: boolean, on: Doing): Post
	local l = layoutOf(view)
	local root = Kit.root(parent, view, "Post")
	local conns: { RBXScriptConnection } = {}
	local dragging: ((x: number) -> ())? = nil

	-- a soft dark side, so that the signs read over the avenue
	local shade = Kit.box(root, "Shade", l.x, l.y, l.w + Kit.BLEED, l.h + Kit.BLEED, NIGHT)
	local veil = Instance.new("UIGradient")
	veil.Rotation = if view.device == "port" then 90 else 0
	veil.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(if view.device == "port" then 0.06 else 0.24, if view.device == "port" then 0.05 else 0.28), NumberSequenceKeypoint.new(1, if view.device == "port" then 0 else 0.2) })
	veil.Parent = shade
	local pole = Kit.box(root, "Pole", view.w - (if view.device == "port" then 26 else 32), l.y - Kit.BLEED, 12, l.h + Kit.BLEED * 2, Color3.fromRGB(131, 138, 134))
	local metal = Instance.new("UIGradient")
	metal.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(0.62, 0.64, 0.64)), ColorSequenceKeypoint.new(0.35, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(1, Color3.new(0.5, 0.52, 0.52)) })
	metal.Parent = pole

	local list = Instance.new("Frame") -- everything that slides in
	list.Name = "Signs"
	list.BackgroundTransparency = 1
	list.Size = UDim2.fromOffset(view.w, view.h)
	list.Parent = root
	local moving: { { f: GuiObject, home: UDim2 } } = {}
	local function mind(f: GuiObject)
		table.insert(moving, { f = f, home = f.Position })
	end

	local weightH = if l.row then 20 else 24
	local total = l.title + 6 + (l.sign + l.gap) * 5 + 4 + weightH + 6 + (if l.note > 0 then l.note + 6 else 0) + 44
	local y = if view.device == "port" then l.y + 4 else math.max((view.h - total) / 2, 4)
	local signX = l.x + (if view.device == "port" then 12 else 0)
	local signW = view.w - signX - (if view.device == "port" then 6 else 14)
	local textX = signX + (if view.device == "port" then 4 else 30)
	local textW = view.w - textX - (if view.device == "port" then 34 else 42)
	mind(Kit.text(list, "Title", "Gráficos avançados", textX, y, textW, l.title, { px = l.px, bold = true }))
	y += l.title + 6

	type Row = { frame: Frame, home: number, tint: { Frame }, options: { TextButton }, set: ((any) -> ())? }
	local rows: { [string]: Row } = {}
	local firstButton: GuiObject? = nil
	for _, s in GraphicsConfig.SIGNS do
		local f = Kit.box(list, `Sign_{s.key}`, signX, y, signW, l.sign)
		f.Active = true
		local tint: { Frame } = {}
		local plate = Kit.box(f, "Plate", TIP, 0, signW - TIP, l.sign, C.enamel)
		table.insert(tint, plate)
		for i = 0, TIP - 1, 2 do -- the point of the sign, in thin steps
			local h = l.sign * (i + 1) / TIP
			table.insert(tint, Kit.box(f, "Tip", i, (l.sign - h) / 2, TIP - i + 1, h, C.enamel))
		end
		Kit.box(f, "Lip", TIP, l.sign - Theme.lip, signW - TIP, Theme.lip, C.lip)
		for _, by in { -13, 13 } do -- its two bolts
			local bolt = Kit.box(f, "Bolt", signW - 16, l.sign / 2 + by - 3, 6, 6, Color3.fromRGB(153, 161, 156))
			Kit.round(bolt, 3)
		end
		local right = signW - (if view.device == "port" then 30 else 34)
		local nameW = if l.row then l.col else right - l.left
		local ruler = s.options == nil
		Kit.text(f, "SignName", s.name, l.left, if l.row then (if ruler then 5 else 0) else 9, nameW, if l.row then (if ruler then 20 else l.sign - 3) else 22, { px = l.name, bold = true })
		local x0 = if l.row then l.left + l.col + 6 else l.left
		local w = right - x0
		local row: Row = { frame = f, home = signX, tint = tint, options = {}, set = nil }
		local options = s.options
		if options then
			local each = (w - 5 * (#options - 1)) / #options
			for i, o in options do
				local b = Kit.button(f, `Option{i}`, o.name, x0 + (i - 1) * (each + 5), if l.row then (l.sign - 47) / 2 else 34, each, 44, "quiet", function()
					on.pick(s.key, o.value)
				end, l.opt)
				table.insert(row.options, b)
				firstButton = firstButton or b
			end
		else
			local value = Kit.text(f, "Value", "", if l.row then l.left else l.left + 180, if l.row then 24 else 8, if l.row then l.col else nameW - 180, if l.row then 18 else 24, { px = if l.row then 17 else 22, bold = true, color = C.amber, align = if l.row then nil else RIGHT })
			local ry = if l.row then (l.sign - 47) / 2 else 34
			local hit = Instance.new("TextButton")
			hit.Name = "Ruler"
			hit.Text = ""
			hit.AutoButtonColor = false
			hit.BackgroundTransparency = 1
			hit.Position = UDim2.fromOffset(x0, ry)
			hit.Size = UDim2.fromOffset(w, 44)
			hit.Parent = f
			local steps = math.floor((s.max - s.min) / s.step + 0.5)
			local from, long = 8, w - 16
			for i = 0, steps do
				Kit.box(hit, "Mark", from + long * i / steps - 0.5, 7, 1, 8, Color3.fromRGB(107, 117, 111))
			end
			Kit.box(hit, "Track", from, 18, long, 8, C.well)
			local fill = Kit.box(hit, "Fill", from, 18, 0, 8, C.cream)
			local thumb = Kit.plate(hit, "Thumb", 0, 7, 15, 30, C.cream)
			local now = s.min
			row.set = function(v: any)
				now = v
				local k = (v - s.min) / (s.max - s.min)
				fill.Size = UDim2.fromOffset(long * k, 8)
				thumb.Position = UDim2.fromOffset(from + long * k - 7.5, 7)
				value.Text = `{v} studs`
			end
			local function go(v: number)
				v = math.clamp(math.floor((v - s.min) / s.step + 0.5) * s.step + s.min, s.min, s.max)
				if v ~= now then
					on.pick(s.key, v)
				end
			end
			local function toward(px: number)
				go(s.min + math.clamp((px - hit.AbsolutePosition.X) / view.scale - from, 0, long) / long * (s.max - s.min))
			end
			table.insert(conns, hit.InputBegan:Connect(function(input: InputObject)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					dragging = toward
					toward(input.Position.X)
				elseif input.KeyCode == Enum.KeyCode.Left or input.KeyCode == Enum.KeyCode.DPadLeft then
					go(now - s.step)
				elseif input.KeyCode == Enum.KeyCode.Right or input.KeyCode == Enum.KeyCode.DPadRight then
					go(now + s.step)
				end
			end))
			hit.NextSelectionLeft, hit.NextSelectionRight = hit, hit -- the arrows move the ruler
		end
		rows[s.key] = row
		mind(f)
		y += l.sign + l.gap
	end
	y += 4

	local weight = Kit.box(list, "Weight", textX, y, textW, weightH)
	local labelW = if l.row then 92 else 108
	Kit.text(weight, "WeightName", "Peso estimado", 0, 0, labelW, weightH, { px = if l.row then 14 else 16, bold = true })
	local word = Kit.text(weight, "Word", "", textW - 60, 0, 60, weightH, { px = if l.row then 16 else 18, bold = true, color = C.amber, align = RIGHT })
	local bars: { Frame } = {}
	local barW = (textW - labelW - 64) / BARS
	for i = 1, BARS do
		table.insert(bars, Kit.box(weight, "Bar", labelW + (i - 1) * barW, weightH / 2 - 5, barW - 3, 10, C.well))
	end
	mind(weight)
	y += weightH + 6

	-- on a phone lying down the explanation goes under him, on the other side
	local note: TextLabel
	if l.note > 0 then
		note = Kit.text(list, "Note", "", textX, y, textW, l.note, { px = if l.row then 14 else 15, color = C.muted, wrap = true })
		mind(note)
		y += l.note + 6
	else
		note = Kit.text(list, "Note", "", 12, view.h - 44, l.x - 8, 38, { px = 15, align = CENTER, wrap = true })
		note.TextYAlignment = Enum.TextYAlignment.Bottom
	end
	local bw = (textW - 8) / 2
	mind(Kit.button(list, "Reset", "Voltar ao padrão", textX, y, bw, 44, "plain", on.reset, l.opt))
	mind(Kit.button(list, "Done", "Pronto", textX + bw + 8, y, bw, 44, "primary", on.done, l.opt))

	local freeW = if view.device == "port" then view.w else l.x
	local tip = Kit.text(list, "Tip", if touch then "Toque nele ou arraste para girar" else "Clique nele ou arraste para girar", 0, if view.device == "port" then 58 elseif view.device == "land" then 40 else 26, freeW, 24, { px = 16, color = C.muted, align = CENTER })
	tip.TextTransparency = 1
	local tipOn = false

	table.insert(conns, UserInputService.InputChanged:Connect(function(input: InputObject)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			dragging(input.Position.X)
		end
	end))
	table.insert(conns, UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = nil
		end
	end))

	local active: string? = nil
	return {
		root = root,
		render = function(set: { [string]: any }, now: string?, says: string)
			for _, s in GraphicsConfig.SIGNS do
				local r = rows[s.key]
				if r.set then
					r.set(set[s.key])
				end
				for i, b in r.options do
					Kit.dress(b, if (s.options :: { GraphicsConfig.Option })[i].value == set[s.key] then "on" else "quiet")
				end
				if s.key == now or s.key == active then
					local lit = s.key == now
					for _, f in r.tint do
						f.BackgroundColor3 = if lit then C.enamelHi else C.enamel
					end
					if r.frame.Visible then
						Motion.to(r.frame, 0.28, { Position = UDim2.fromOffset(r.home - (if lit then 14 else 0), r.frame.Position.Y.Offset) }, Enum.EasingStyle.Quint)
					end
				end
			end
			active = now
			note.Text = says
			local w, name = GraphicsConfig.weight(set)
			word.Text = name
			local full = math.max(1, math.floor(w * BARS + 0.5))
			for i, b in bars do
				b.BackgroundColor3 = if i <= full then C.cream else C.well
			end
		end,
		tip = function(show: boolean)
			if show ~= tipOn then
				tipOn = show
				Motion.to(tip, 0.5, { TextTransparency = if show then 0 else 1 })
			end
		end,
		-- the pole comes down from above, then the signs slide in one after the other
		arrive = function()
			root.Visible = true
			shade.BackgroundTransparency = 1
			Motion.to(shade, 0.5, { BackgroundTransparency = 0 })
			local home = pole.Position
			pole.Position = home - UDim2.fromOffset(0, view.h + Kit.BLEED * 2)
			Motion.to(pole, 0.6, { Position = home }, Enum.EasingStyle.Quint)
			note.Visible = false
			for i, m in moving do
				m.f.Position = m.home
				Kit.arrive(m.f, 0.1 + i * 0.05, 70, 0)
			end
			task.delay(0.6, function()
				note.Visible = true
			end)
		end,
		away = function()
			Motion.to(shade, 0.3, { BackgroundTransparency = 1 })
			Motion.to(pole, 0.5, { Position = pole.Position - UDim2.fromOffset(0, view.h + Kit.BLEED * 2) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			for _, m in moving do
				Motion.to(m.f, 0.3, { Position = m.f.Position + UDim2.fromOffset(l.w + OUT, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end
			note.Visible = false
		end,
		busy = function()
			return dragging ~= nil
		end,
		first = function()
			return firstButton :: GuiObject
		end,
		destroy = function()
			for _, c in conns do
				c:Disconnect()
			end
			root:Destroy()
		end,
	}
end

return GraphicsPost

--!strict
-- Draws the models of HeavyModel and PropModel: many small blocks with no collision, made by each client on its own.
-- Two ways to put one together:
--   joined  a vehicle: the blocks of a group hang on its first one, the only anchored one, so it moves as a few parts
--   loose   something that stands still: every block anchored; BlockVisual.place moves it once and can change its size
-- Models are reused: paint, write and lamp turn one into another of its kind.

local BlockVisual = {}

export type Text = { size: Vector2, at: Vector3, turn: number, text: string, color: string, back: string?, led: boolean?, left: boolean? }
export type Source = { groups: { { name: string, at: Vector3, blocks: string } }, texts: { Text } }
type Lamp = { part: BasePart, color: Color3, dark: Color3 }
export type Group = { name: string, at: Vector3, root: BasePart, offset: CFrame }
export type Visual = {
	model: Model,
	key: string, -- which pool it goes back to
	count: number,
	groups: { Group }, -- joined
	parts: { BasePart }, -- loose, with their place and size at scale 1
	offsets: { CFrame },
	sizes: { Vector3 },
	scale: number,
	painted: { [BasePart]: number }, -- percent of the paint
	color: Color3?,
	inks: { TextLabel }, -- written on the paint: dark or light, whichever can be read
	labels: { TextLabel },
	lamps: { [string]: { Lamp } },
	lit: { [string]: boolean },
}
type Block = { size: Vector3, offset: CFrame, tone: string, extra: string }

local GLASS = Color3.fromRGB(26, 36, 42)
local parsed: { [string]: { Block } } = {}

local function blocksOf(source: string): { Block }
	local list = parsed[source]
	if list == nil then
		local new: { Block } = {}
		for line in source:gmatch("[^\n]+") do
			local n = line:split(" ")
			local v: { number } = {}
			for i, word in n do
				v[i] = tonumber(word) or 0
			end
			local tone = n[7]:split("/")
			table.insert(new, {
				size = Vector3.new(v[1], v[2], v[3]),
				offset = if #n >= 11 then CFrame.new(v[4], v[5], v[6], v[8], v[9], v[10], v[11]) else CFrame.new(v[4], v[5], v[6]),
				tone = tone[1],
				extra = tone[2] or "",
			})
		end
		parsed[source] = new
		list = new
	end
	return list
end

local function scaled(color: Color3, m: number): Color3
	return Color3.new(math.min(color.R * m, 1), math.min(color.G * m, 1), math.min(color.B * m, 1))
end

-- How a lamp looks when it is off. A signal must be clearly dark; the glass of a headlamp stays pale.
local function dark(name: string, color: Color3): Color3
	return scaled(color, if name:find("%.") then 0.26 elseif name == "inside" or name == "night" then 0.72 else 0.84)
end

local function part(b: Block): BasePart
	local p = Instance.new("Part")
	if b.extra == "o" then
		p.Shape = Enum.PartType.Cylinder
	end
	p.Size = b.size
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.CastShadow = b.size.Magnitude > 2.6 and b.tone ~= "g"
	if b.tone == "g" then
		p.Color = GLASS
		p.Transparency = 0.5
	elseif b.tone:sub(1, 1) ~= "p" then
		p.Color = Color3.fromHex(b.tone)
	end
	return p
end

local function sign(t: Text): (BasePart, TextLabel)
	local p = Instance.new("Part")
	p.Name = "Text"
	p.Size = Vector3.new(t.size.X, t.size.Y, 0.02)
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = 1
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.CastShadow = false
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = if t.size.Y < 0.6 then 90 else 40
	g.LightInfluence = if t.led then 0 else 0.8
	g.Parent = p
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = if t.back then 0 else 1
	label.BackgroundColor3 = Color3.fromHex(t.back or "000000")
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamMedium
	label.Text = t.text
	label.TextColor3 = if t.color == "auto" then Color3.fromRGB(47, 59, 70) else Color3.fromHex(t.color)
	label.TextScaled = true
	label.TextXAlignment = if t.left then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	label.Parent = g
	return p, label
end

-- `smallest`: blocks whose biggest face is under this many square studs are left out (a phone draws fewer), but never the
-- steering wheel: somebody holds it.
-- `pace` is called for every block, for whoever builds a little per frame.
function BlockVisual.new(key: string, source: Source, joined: boolean, smallest: number?, pace: (() -> ())?): Visual
	local model = Instance.new("Model")
	model.Name = key
	local v: Visual = {
		model = model, key = key, count = 0, groups = {}, parts = {}, offsets = {}, sizes = {}, scale = 1,
		painted = {}, color = nil, inks = {}, labels = {}, lamps = {}, lit = {},
	}
	local root: BasePart? = nil
	local from = CFrame.identity
	local function add(p: BasePart, offset: CFrame)
		p.CFrame = offset
		if not joined then
			p.Anchored = true
			table.insert(v.parts, p)
			table.insert(v.offsets, offset)
			table.insert(v.sizes, p.Size)
		elseif root == nil then
			root, from = p, offset
			p.Anchored = true
		else
			p.Anchored = false
			local weld = Instance.new("Weld")
			weld.Part0 = root
			weld.Part1 = p
			weld.C0 = from:ToObjectSpace(offset)
			weld.Parent = p
		end
		p.Parent = model
		v.count += 1
		if pace then
			pace()
		end
	end
	for _, g in source.groups do
		root = nil
		for _, b in blocksOf(g.blocks) do
			local s = b.size
			local face = math.max(s.X * s.Y, s.Y * s.Z, s.X * s.Z)
			if smallest and face < smallest and g.name ~= "steer" and b.tone ~= "g" and (b.extra == "" or b.extra == "o") then
				continue
			end
			local p = part(b)
			p.Name = g.name
			if b.tone:sub(1, 1) == "p" then
				v.painted[p] = (tonumber(b.tone:sub(2)) or 100) / 100
			end
			if b.extra ~= "" and b.extra ~= "o" then
				local list = v.lamps[b.extra] or {}
				v.lamps[b.extra] = list
				local off = dark(b.extra, p.Color)
				table.insert(list, { part = p, color = p.Color, dark = off })
				p.Color = off
			end
			add(p, if joined then b.offset else CFrame.new(g.at) * b.offset)
		end
		if joined and root then
			table.insert(v.groups, { name = g.name, at = g.at, root = root, offset = from })
		end
	end
	if joined then -- the writing belongs to the first group
		root, from = v.groups[1].root, v.groups[1].offset
	end
	for _, t in source.texts do
		local p, label = sign(t)
		add(p, CFrame.new(t.at) * CFrame.Angles(0, t.turn, 0))
		table.insert(v.labels, label)
		if t.color == "auto" then
			table.insert(v.inks, label)
		end
	end
	model.PrimaryPart = if joined then v.groups[1].root else v.parts[1]
	return v
end

function BlockVisual.paint(v: Visual, color: Color3)
	if v.color == color then
		return
	end
	v.color = color
	for p, m in v.painted do
		p.Color = scaled(color, m)
	end
	local light = color.R * 0.3 + color.G * 0.59 + color.B * 0.11
	for _, label in v.inks do
		label.TextColor3 = if light > 0.42 then Color3.fromRGB(47, 59, 70) else Color3.fromRGB(207, 203, 189)
	end
end

function BlockVisual.lamp(v: Visual, name: string, on: boolean)
	local list = v.lamps[name]
	if list == nil or v.lit[name] == on or (not on and v.lit[name] == nil) then
		return
	end
	v.lit[name] = on
	for _, l in list do
		l.part.Color = if on then l.color else l.dark
		l.part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

-- Stands a loose model somewhere.
function BlockVisual.place(v: Visual, at: CFrame, scale: number)
	local places: { CFrame } = table.create(#v.parts)
	for i, o in v.offsets do
		places[i] = at * (if scale == 1 then o else CFrame.new(o.Position * scale) * o.Rotation)
		if v.scale ~= scale then
			v.parts[i].Size = v.sizes[i] * scale
		end
	end
	v.scale = scale
	BlockVisual.move(v.parts, places)
end

-- Moves all of them in one call.
function BlockVisual.move(parts: { BasePart }, places: { CFrame })
	if #parts == 0 then
		return
	end
	local ok = pcall(function()
		workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
	end)
	if not ok then
		for i, p in parts do
			p.CFrame = places[i]
		end
	end
end

return BlockVisual

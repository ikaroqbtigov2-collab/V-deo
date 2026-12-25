--!strict
-- The variant the vinyl antennae found (ColoradoKit "Trace", sent to the hero side only): a small mark on the screen where
-- it more or less is, or on the edge towards it, with the region and the distance; and a dot on the minimap. The place is
-- only approximate and comes every second or so: the mark glides there. It goes away by itself.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityLayout = require(Shared:WaitForChild("City"):WaitForChild("CityLayout"))
local Theme = require(Shared:WaitForChild("Ui"):WaitForChild("Theme"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))

local player = Players.LocalPlayer
local TraceController = {}

local C = Theme.color
local FACE = Font.new(Theme.font, Theme.weight.label)
local MAX = 3 -- as many El Colorados may be searching

export type Mark = { root: Frame, pin: Frame, plate: Frame, title: TextLabel, detail: TextLabel, dot: Frame? }
type Trace = { mark: Mark, goal: Vector3, pos: Vector3, untilT: number, region: string, threat: boolean, bornT: number }

local gui: ScreenGui? = nil
local traces: { [number]: Trace } = {}

-- Where the mark goes on a screen of `size`: over the point, or on the edge towards it (pure; tested). `at` comes from
-- the camera: X, Y pixels and Z the depth (negative = behind).
function TraceController.place(at: Vector3, size: Vector2, margin: Vector2): (Vector2, boolean)
	local middle = size / 2
	local v = Vector2.new(at.X, at.Y) - middle
	if at.Z < 0 then
		v = -v
		if math.abs(v.X) + math.abs(v.Y) < 1 then
			v = Vector2.new(0, 1)
		end
	end
	local room = middle - margin
	local out = math.max(math.abs(v.X) / room.X, math.abs(v.Y) / room.Y)
	if at.Z >= 0 and out <= 1 then
		return middle + v, true
	end
	return middle + v / math.max(out, 1e-4), false
end

function TraceController.build(parent: Instance): Mark
	local root = Instance.new("Frame")
	root.Name = "Trace"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromOffset(0, 0)
	local pin = Instance.new("Frame")
	pin.Name = "Pin"
	pin.AnchorPoint = Vector2.new(0.5, 0.5)
	pin.Size = UDim2.fromOffset(12, 12)
	pin.Rotation = 45
	pin.BorderSizePixel = 0
	pin.BackgroundColor3 = C.variant
	pin.Parent = root
	local core = Instance.new("Frame")
	core.AnchorPoint = Vector2.new(0.5, 0.5)
	core.Position = UDim2.fromScale(0.5, 0.5)
	core.Size = UDim2.fromOffset(4, 4)
	core.BorderSizePixel = 0
	core.BackgroundColor3 = C.cream
	core.Parent = pin
	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.AnchorPoint = Vector2.new(0.5, 0)
	plate.Position = UDim2.fromOffset(0, 13)
	plate.AutomaticSize = Enum.AutomaticSize.XY
	plate.Size = UDim2.fromOffset(0, 0)
	plate.BorderSizePixel = 0
	plate.BackgroundColor3 = C.enamel
	plate.BackgroundTransparency = 0.12
	plate.Parent = root
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, Theme.radius)
	corner.Parent = plate
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 3), UDim.new(0, 4)
	pad.Parent = plate
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = plate
	local function text(name: string, order: number, size: number, color: Color3): TextLabel
		local l = Instance.new("TextLabel")
		l.Name = name
		l.LayoutOrder = order
		l.BackgroundTransparency = 1
		l.AutomaticSize = Enum.AutomaticSize.XY
		l.Size = UDim2.fromOffset(0, 0)
		l.FontFace = FACE
		l.TextSize = size
		l.TextColor3 = color
		l.Text = ""
		l.Parent = plate
		return l
	end
	local title = text("Title", 1, 16, C.cream)
	local detail = text("Detail", 2, 14, C.muted)
	root.Parent = parent
	return { root = root, pin = pin, plate = plate, title = title, detail = detail, dot = nil }
end

function TraceController.write(mark: Mark, region: string, threat: boolean, distance: number?)
	mark.title.Text = region
	mark.detail.Text = (if distance then `Variante a uns {math.max(math.floor(distance / 10 + 0.5) * 10, 10)} m` else "Variante") .. (if threat then ", área em alerta" else "")
	mark.detail.TextColor3 = if threat then C.variantText else C.muted
end

local function screen(): ScreenGui?
	if gui and gui.Parent then
		return gui
	end
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		return nil
	end
	local g = Instance.new("ScreenGui")
	g.Name = "Traces"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = -5 -- under the HUD and its buttons
	g.Parent = playerGui
	gui = g
	return g
end

-- A dot in the minimap of the HUD, in the variants' red.
local function mapDot(): Frame?
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local own = playerGui and playerGui:FindFirstChild("MapPlayerDot", true)
	if own == nil or own.Parent == nil then
		return nil
	end
	local d = Instance.new("Frame")
	d.Name = "MapTraceDot"
	d.AnchorPoint = Vector2.new(0.5, 0.5)
	d.Size = UDim2.fromOffset(9, 9)
	d.Rotation = 45
	d.BorderSizePixel = 0
	d.BackgroundColor3 = C.variant
	d.ZIndex = 4
	d.Parent = own.Parent
	return d
end

local function drop(id: number)
	local tr = traces[id]
	if tr then
		traces[id] = nil
		tr.mark.root:Destroy()
		if tr.mark.dot then
			tr.mark.dot:Destroy()
		end
	end
end

function TraceController.onFx(kind: string, p: any)
	if kind ~= "Trace" or type(p) ~= "table" or type(p.id) ~= "number" then
		return
	end
	if p.gone or typeof(p.pos) ~= "Vector3" then
		drop(p.id)
		return
	end
	local tr = traces[p.id]
	if tr == nil then
		local g = screen()
		local n = 0
		for _ in traces do
			n += 1
		end
		if g == nil or n >= MAX then
			return
		end
		local mark = TraceController.build(g)
		mark.dot = mapDot()
		tr = { mark = mark, goal = p.pos, pos = p.pos, untilT = 0, region = "", threat = false, bornT = os.clock() }
		traces[p.id] = tr
	end
	tr.goal = p.pos
	tr.untilT = tonumber(p.untilT) or 0
	tr.region = tostring(p.region or "")
	tr.threat = p.threat == true
end

function TraceController.step(dt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil or next(traces) == nil then
		return
	end
	local now = Workspace:GetServerTimeNow()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local from = if root then root.Position else camera.CFrame.Position
	local size = camera.ViewportSize
	local small = math.min(size.X, size.Y) < 500
	for id, tr in traces do
		if now > tr.untilT or player:GetAttribute("InMatch") ~= true then
			drop(id)
			continue
		end
		tr.pos = tr.pos:Lerp(tr.goal, 1 - math.exp(-dt * 4))
		local at = camera:WorldToViewportPoint(tr.pos)
		local where = TraceController.place(at, size, if small then Vector2.new(96, 62) else Vector2.new(110, 90))
		tr.mark.root.Position = UDim2.fromOffset(where.X, where.Y)
		tr.mark.plate.Position = UDim2.fromOffset(0, if where.Y > size.Y * 0.72 then -52 else 13)
		TraceController.write(tr.mark, tr.region, tr.threat, (tr.pos - from).Magnitude)
		-- it comes in quickly and leaves in the last second
		local shown = math.min((os.clock() - tr.bornT) / 0.18, (tr.untilT - now) / 0.8, 1)
		tr.mark.pin.BackgroundTransparency = 1 - shown
		tr.mark.plate.BackgroundTransparency = 1 - 0.88 * shown
		tr.mark.title.TextTransparency, tr.mark.detail.TextTransparency = 1 - shown, 1 - shown
		local dot = tr.mark.dot
		if dot then
			local e = CityLayout.EXTENT
			dot.Position = UDim2.fromScale(math.clamp((tr.pos.X + e) / (2 * e), 0, 1), math.clamp((tr.pos.Z + e) / (2 * e), 0, 1))
			dot.BackgroundTransparency = 1 - shown
		end
	end
end

function TraceController.start()
	Net.get("CombatFx").OnClientEvent:Connect(TraceController.onFx)
	RunService.RenderStepped:Connect(TraceController.step)
end

return TraceController

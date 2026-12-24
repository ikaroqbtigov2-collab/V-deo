--!strict
-- City part of the HUD: the news notice ("Centro: ..."), the minimap with the 11 regions
-- (tap to enlarge; the alerted region blinks) and hero-only rescue prompts.
-- News comes from CityState attributes set by the server's NewsService. Variants do not get the
-- banner (the news is for heroes and spectators), but everyone sees the minimap.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local City = Shared:WaitForChild("City")
local SoundKit = require(Shared:WaitForChild("Audio"):WaitForChild("SoundKit"))
local CityConfig = require(Shared:WaitForChild("Config"):WaitForChild("CityConfig"))
local CityLayout = require(City:WaitForChild("CityLayout"))
local Teams = require(Shared:WaitForChild("Combat"):WaitForChild("Teams"))
local TouchController = require(script.Parent:WaitForChild("TouchController"))

local player = Players.LocalPlayer

local CityHudController = {}

local gui: ScreenGui
local state: Instance
local cells: { [string]: { Frame } } = {}
local labels: { TextLabel } = {}
local enlarged = false
local newsToken = 0

local SMALL = UDim2.fromOffset(160, 176)
local BIG = UDim2.fromOffset(320, 336)
local FAST = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function find(name: string): any
	local found = gui:FindFirstChild(name, true)
	assert(found, `HUD element missing: {name}`)
	return found
end

-- News banner ------------------------------------------------------------------------------------

local function showNews()
	local text = state:GetAttribute("NewsText")
	if type(text) ~= "string" or text == "" then
		return
	end
	if player:GetAttribute("Team") == "Variant" and player:GetAttribute("InMatch") == true then
		return
	end
	newsToken += 1
	SoundKit.play("News")
	local token = newsToken
	local banner = find("NewsBanner") :: Frame
	local label = find("NewsText") :: TextLabel
	local kicker = find("NewsKicker") :: TextLabel
	local kind = state:GetAttribute("NewsKind")
	-- "Centro: x" -> kicker "Centro" (the place), text "x"; the edge says whose news it is
	local head, rest = string.match(text, "^([^:]+): (.+)$")
	kicker.Text = head or "Cidade"
	label.Text = if rest then (string.upper(string.sub(rest, 1, 1)) .. string.sub(rest, 2)) else text
	local edge = find("NewsKickerBox") :: Frame
	edge.BackgroundColor3 = if kind == "Rescue" then Color3.fromRGB(52, 104, 170) else Color3.fromRGB(172, 44, 48)
	banner.Visible = true
	local home = UDim2.new(0.5, 0, 0, 76)
	local camera = Workspace.CurrentCamera
	if TouchController.isActive() and camera then
		home = UDim2.new(1, -8, 0, TouchController.underCarRow(camera.ViewportSize)) -- the car buttons are above it
	end
	banner.Position = home - UDim2.fromOffset(0, 14)
	TweenService:Create(banner, FAST, { Position = home }):Play()
	task.delay(CityConfig.News.BannerSeconds, function()
		if token == newsToken then
			banner.Visible = false
		end
	end)
end

-- Minimap --------------------------------------------------------------------------------------

local function buildMap()
	local map = find("MapCells") :: Frame
	for _, c in map:GetChildren() do
		if c:IsA("GuiObject") and (string.sub(c.Name, 1, 5) == "Cell_" or string.sub(c.Name, 1, 5) == "Name_") then
			c:Destroy()
		end
	end
	table.clear(cells)
	table.clear(labels)
	local n = CityLayout.N
	local size = 1 / (2 * n + 1)
	for _, b in CityLayout.blocks() do
		local def = CityLayout.Regions[b.region]
		local cell = Instance.new("Frame")
		cell.Name = `Cell_{b.i}_{b.j}`
		cell.BorderSizePixel = 0
		cell.BackgroundColor3 = def.map
		cell.Position = UDim2.fromScale((b.i + n) * size + size * 0.06, (b.j + n) * size + size * 0.06)
		cell.Size = UDim2.fromScale(size * 0.88, size * 0.88)
		cell.Parent = map
		cell:SetAttribute("BaseColor", cell.BackgroundColor3)
		local list = cells[b.region]
		if list == nil then
			list = {}
			cells[b.region] = list
		end
		table.insert(list, cell)
	end
	-- region names (only shown when the map is enlarged)
	for _, id in CityLayout.RegionOrder do
		local list = cells[id]
		if list then
			local sx, sy = 0, 0
			for _, cell in list do
				sx += cell.Position.X.Scale + cell.Size.X.Scale / 2
				sy += cell.Position.Y.Scale + cell.Size.Y.Scale / 2
			end
			local label = Instance.new("TextLabel")
			label.Name = `Name_{id}`
			label.BackgroundTransparency = 1
			label.AnchorPoint = Vector2.new(0.5, 0.5)
			label.Position = UDim2.fromScale(sx / #list, sy / #list)
			label.Size = UDim2.fromScale(0.3, 0.07)
			label.Text = CityLayout.Regions[id].name
			label.TextScaled = true
			label.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)
			label.TextColor3 = Color3.new(1, 1, 1)
			label.ZIndex = 3
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = 1
			stroke.Color = Color3.fromRGB(12, 14, 20)
			stroke.Parent = label
			label.Visible = false
			label.Parent = map
			table.insert(labels, label)
		end
	end
end

local function setEnlarged(value: boolean)
	enlarged = value
	local frame = find("Minimap") :: Frame
	TweenService:Create(frame, FAST, { Size = if value then BIG else SMALL }):Play()
	for _, label in labels do
		label.Visible = value
	end
end

local function updateMap()
	local dot = find("MapPlayerDot") :: Frame
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = Workspace.CurrentCamera
	local pos = if root then root.Position elseif camera then camera.CFrame.Position else Vector3.zero
	local extent = CityLayout.EXTENT
	local u = math.clamp((pos.X + extent) / (2 * extent), 0, 1)
	local v = math.clamp((pos.Z + extent) / (2 * extent), 0, 1)
	dot.Position = UDim2.fromScale(u, v)
	-- alert blink
	local region = state:GetAttribute("AlertRegion")
	local untilT = state:GetAttribute("AlertUntil")
	local alerting = type(region) == "string" and region ~= "" and type(untilT) == "number" and Workspace:GetServerTimeNow() < untilT
	local on = math.floor(os.clock() * 3) % 2 == 0
	for id, list in cells do
		local blink = alerting and id == region and on
		for _, cell in list do
			cell.BackgroundColor3 = if blink then Color3.fromRGB(170, 40, 45) else cell:GetAttribute("BaseColor") :: Color3
		end
	end
	local title = find("MapTitle") :: TextLabel
	title.Text = if alerting then `Alerta: {CityLayout.Regions[region :: string].name}` else CityLayout.Regions[CityLayout.regionAt(pos)].name
end

-- Rescue prompts: only heroes in a match can see them (the server checks again on trigger).
local function syncPrompt(prompt: Instance)
	if prompt:IsA("ProximityPrompt") then
		prompt.Enabled = Teams.of(player) == "Hero" and player:GetAttribute("Alive") == true
	end
end

local function syncPrompts()
	for _, prompt in CollectionService:GetTagged("HeroOnlyPrompt") do
		syncPrompt(prompt)
	end
end

function CityHudController.start()
	gui = player:WaitForChild("PlayerGui"):WaitForChild("HUD") :: ScreenGui
	state = ReplicatedStorage:WaitForChild("CityState")
	buildMap()
	local button = find("MapButton") :: TextButton
	button.Activated:Connect(function()
		setEnlarged(not enlarged)
	end)
	state:GetAttributeChangedSignal("NewsAt"):Connect(showNews)
	CollectionService:GetInstanceAddedSignal("HeroOnlyPrompt"):Connect(syncPrompt)
	player:GetAttributeChangedSignal("Team"):Connect(syncPrompts)
	player:GetAttributeChangedSignal("Kind"):Connect(syncPrompts)
	player:GetAttributeChangedSignal("Alive"):Connect(syncPrompts)
	syncPrompts()
	task.spawn(function()
		while true do
			task.wait(0.15)
			updateMap()
		end
	end)
end

return CityHudController

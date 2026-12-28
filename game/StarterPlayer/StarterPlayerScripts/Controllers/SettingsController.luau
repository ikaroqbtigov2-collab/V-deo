--!strict
-- The Ajustes window (StarterGui.Settings, built by builders/menus.luau).
-- Starts from the profile's settings (MatchEvent "Profile"), changes them locally and asks the
-- server to save each one (SetSetting; ProfileService validates the key, type and range).
-- Other client code reads values with SettingsController.get(key) and .changed.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserGameSettings = nil :: any
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local Theme = require(Shared:WaitForChild("Ui"):WaitForChild("Theme"))
local Motion = require(Shared:WaitForChild("Ui"):WaitForChild("Motion"))

local player = Players.LocalPlayer

local SettingsController = {}

local ADVANCED = require(Shared:WaitForChild("Config"):WaitForChild("GraphicsConfig")).DEFAULT
local SAVE_AFTER = 0.35 -- seconds a value has to rest before it goes to the server (a ruler being dragged)
local values: { [string]: any } = {
	musicVolume = 0.6,
	sfxVolume = 0.8,
	quality = "Auto",
	cameraShake = 1,
	sensitivity = 1,
	reduceFlashes = false,
	touchControls = "Auto",
	carDetail = "Auto",
	-- "Gráficos avançados" (GraphicsController)
	carDistance = ADVANCED.carDistance,
	capeQuality = ADVANCED.capeQuality,
	drawDistance = ADVANCED.drawDistance,
	shadows = ADVANCED.shadows,
	particles = ADVANCED.particles,
}

-- step settings: min, max, step, how the value is shown
local STEPS: { [string]: { min: number, max: number, step: number, show: (number) -> string } } = {
	musicVolume = { min = 0, max = 1, step = 0.1, show = function(v) return `{math.floor(v * 100 + 0.5)}%` end },
	sfxVolume = { min = 0, max = 1, step = 0.1, show = function(v) return `{math.floor(v * 100 + 0.5)}%` end },
	cameraShake = { min = 0, max = 1, step = 0.25, show = function(v) return `{math.floor(v * 100 + 0.5)}%` end },
	sensitivity = { min = 0.2, max = 3, step = 0.1, show = function(v) return string.format("%.1fx", v) end },
}
-- settings with one button that goes through the options in order
local CYCLES: { [string]: { { value: any, name: string } } } = {
	quality = { { value = "Auto", name = "Automático" }, { value = "Low", name = "Leve" }, { value = "High", name = "Bonito" } },
	touchControls = { { value = "Auto", name = "Automático" }, { value = "On", name = "Ligados" }, { value = "Off", name = "Desligados" } },
	reduceFlashes = { { value = false, name = "Desligado" }, { value = true, name = "Ligado" } },
	carDetail = {
		{ value = "Auto", name = "Automático" }, { value = "Low", name = "Leve" },
		{ value = "Medium", name = "Médio" }, { value = "High", name = "Máximo" },
	},
}

local gui: ScreenGui
local changedEvent = Instance.new("BindableEvent")
SettingsController.changed = changedEvent.Event
SettingsController.tips = nil :: (() -> string)?
SettingsController.graphics = nil :: (() -> ())? -- opens "Gráficos avançados" (set by GraphicsController)

local function sel(name: string): any
	local found = gui:FindFirstChild(name, true)
	assert(found, `Settings element missing: {name}`)
	return found
end

function SettingsController.get(key: string): any
	return values[key]
end

local function render()
	for key, spec in STEPS do
		local row = sel(`Row_{key}`) :: Frame;
		(row:FindFirstChild("Value") :: TextLabel).Text = spec.show(values[key])
	end
	for key, options in CYCLES do
		local label = sel(`Row_{key}`):FindFirstChild("Toggle"):FindFirstChild("Label") :: TextLabel
		label.Text = options[1].name
		for _, option in options do
			if option.value == values[key] then
				label.Text = option.name
			end
		end
	end
end

local saves: { [string]: number } = {}
local function save(key: string)
	saves[key] = (saves[key] or 0) + 1
	local turn = saves[key]
	task.delay(SAVE_AFTER, function()
		if saves[key] == turn then
			Net.get("SetSetting"):FireServer(key, values[key])
		end
	end)
end

function SettingsController.set(key: string, value: any)
	if values[key] == nil or values[key] == value then
		return
	end
	values[key] = value
	render()
	save(key)
	changedEvent:Fire(key, value)
	if key == "sensitivity" and UserGameSettings then
		pcall(function()
			UserGameSettings.MouseSensitivity = value
		end)
	end
end

-- A window under Roblox's own buttons with the game around it, on any screen of `x` by `y` pixels: its scale, its size in
-- its own units, and how far under the middle of the screen it stands (pure; tested).
function SettingsController.layout(x: number, y: number): (number, number, number, number)
	local one = (x - 64) / 912 < 0.78 -- too narrow for two columns that fingers can use
	local top, bottom = 60, 14 -- pixels kept free
	local w = if one then 472 else 912
	local scale = math.clamp(math.min((x - (if one then 20 else 64)) / w, if one then (if x > y then 0.9 else 1.3) else math.max((y - top - bottom) / 400, 0.86)), 0.5, 1.3)
	local h = math.min(if one then 640 else 400, (y - top - bottom) / scale)
	return scale, w, math.floor(h), math.floor((top - bottom) / 2)
end

local home = UDim2.fromScale(0.5, 0.5)

-- Puts the window of `root` (the Settings gui) in its place on a screen of `x` by `y`; returns where it stands.
function SettingsController.place(root: Instance, x: number, y: number): UDim2
	local function part(name: string): any
		return root:FindFirstChild(name, true)
	end
	local window = part("SettingsWindow") :: Frame
	local list = part("Rows") :: ScrollingFrame
	local scale, w, h, down = SettingsController.layout(x, y);
	(window:FindFirstChild("Fit") :: UIScale).Scale = scale
	window.Size = UDim2.fromOffset(w, h)
	local at = UDim2.new(0.5, 0, 0.5, down)
	window.Position = at
	local one = w < 912 -- one column
	for _, row in list:GetChildren() do
		if row:IsA("Frame") then
			local column, place = row:GetAttribute("Column") :: number, row:GetAttribute("Place") :: number
			row.Position = UDim2.fromOffset(24 + (if one then 0 else (column - 1) * 440), 18 + (place - 1 + (if one then (column - 1) * 5 else 0)) * 60)
		end
	end
	list.CanvasSize = UDim2.fromOffset(0, if one then 566 else 326)
	return at
end

local function fit()
	local camera = Workspace.CurrentCamera
	if camera and gui then
		home = SettingsController.place(gui, camera.ViewportSize.X, camera.ViewportSize.Y)
	end
end

function SettingsController.open()
	if gui == nil then
		return
	end
	local wasOpen = gui.Enabled
	gui.Enabled = true
	fit()
	render()
	if not wasOpen then
		Motion.open(sel("SettingsWindow") :: Frame, home)
	end
end

local closing = 0
function SettingsController.close()
	if gui == nil or not gui.Enabled then
		return
	end
	closing += 1
	local token = closing
	Motion.close(sel("SettingsWindow") :: Frame, home, function()
		if token == closing then
			gui.Enabled = false
		end
	end)
end

function SettingsController.start()
	gui = player:WaitForChild("PlayerGui"):WaitForChild("Settings") :: ScreenGui
	gui.Enabled = false
	pcall(function()
		UserGameSettings = (UserSettings() :: any):GetService("UserGameSettings")
	end)
	;(sel("SettingsClose") :: TextButton).Activated:Connect(SettingsController.close)
	;(sel("SettingsGraphics") :: TextButton).Activated:Connect(function()
		if SettingsController.graphics then
			SettingsController.graphics()
		end
	end)
	for _, d in gui:GetDescendants() do
		if d:IsA("TextButton") then
			local kind = d:GetAttribute("Kind")
			local idle = if kind == "plain" then Theme.color.enamel else Theme.color.well
			local cream = kind == "cream"
			Motion.button(d, nil, { idle = if cream then Theme.color.cream else idle, hover = if cream then Color3.fromRGB(243, 238, 226) else Theme.color.enamelHi })
		end
	end
	for key, spec in STEPS do
		local row = sel(`Row_{key}`) :: Frame
		local function step(dir: number)
			local v = math.clamp(values[key] + dir * spec.step, spec.min, spec.max)
			SettingsController.set(key, math.floor(v / spec.step + 0.5) * spec.step)
		end
		(row:FindFirstChild("Minus") :: TextButton).Activated:Connect(function()
			step(-1)
		end)
		;(row:FindFirstChild("Plus") :: TextButton).Activated:Connect(function()
			step(1)
		end)
	end
	for key, options in CYCLES do
		(sel(`Row_{key}`):FindFirstChild("Toggle") :: TextButton).Activated:Connect(function()
			local at = 1
			for i, option in options do
				if option.value == values[key] then
					at = i
				end
			end
			SettingsController.set(key, options[at % #options + 1].value)
		end)
	end
	-- not a setting: the tips of the first match, again (TipsController sets SettingsController.tips)
	local tips = sel("Row_tips"):FindFirstChild("Toggle") :: TextButton
	local tipsLabel = tips:FindFirstChild("Label") :: TextLabel
	tipsLabel.Text = "Rever"
	tips.Activated:Connect(function()
		if SettingsController.tips == nil then
			return
		elseif SettingsController.tips() == "now" then
			SettingsController.close()
		else
			tipsLabel.Text = "Na partida"
			task.delay(2, function()
				tipsLabel.Text = "Rever"
			end)
		end
	end)
	Net.get("MatchEvent").OnClientEvent:Connect(function(kind: string, payload: any)
		if kind == "Profile" and type(payload) == "table" and type(payload.settings) == "table" then
			for key, value in payload.settings do
				if values[key] ~= nil and type(value) == type(values[key]) then
					values[key] = value
					changedEvent:Fire(key, value)
				end
			end
			if gui.Enabled then
				render()
			end
		end
	end)
	render()
end

return SettingsController

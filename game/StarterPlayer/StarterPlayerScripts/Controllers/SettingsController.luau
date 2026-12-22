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

local values: { [string]: any } = {
	musicVolume = 0.6,
	sfxVolume = 0.8,
	quality = "Auto",
	cameraShake = 1,
	sensitivity = 1,
	reduceFlashes = false,
	touchControls = "Auto",
}

-- step settings: min, max, step, how the value is shown
local STEPS: { [string]: { min: number, max: number, step: number, show: (number) -> string } } = {
	musicVolume = { min = 0, max = 1, step = 0.1, show = function(v) return `{math.floor(v * 100 + 0.5)}%` end },
	sfxVolume = { min = 0, max = 1, step = 0.1, show = function(v) return `{math.floor(v * 100 + 0.5)}%` end },
	cameraShake = { min = 0, max = 1, step = 0.25, show = function(v) return `{math.floor(v * 100 + 0.5)}%` end },
	sensitivity = { min = 0.2, max = 3, step = 0.1, show = function(v) return string.format("%.1fx", v) end },
}
local QUALITY = { "Auto", "Low", "High" }
local QUALITY_NAME = { Auto = "Automático", Low = "Leve", High = "Bonito" }
local TOUCH = { "Auto", "On", "Off" }
local TOUCH_NAME = { Auto = "Automático", On = "Ligados", Off = "Desligados" }

local gui: ScreenGui
local changedEvent = Instance.new("BindableEvent")
SettingsController.changed = changedEvent.Event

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
	local q = (sel("Row_quality") :: Frame):FindFirstChild("Toggle") :: TextButton;
	(q:FindFirstChild("Label") :: TextLabel).Text = QUALITY_NAME[values.quality] or "Automático"
	local f = (sel("Row_reduceFlashes") :: Frame):FindFirstChild("Toggle") :: TextButton;
	(f:FindFirstChild("Label") :: TextLabel).Text = if values.reduceFlashes then "Ligado" else "Desligado"
	local tc = (sel("Row_touchControls") :: Frame):FindFirstChild("Toggle") :: TextButton;
	(tc:FindFirstChild("Label") :: TextLabel).Text = TOUCH_NAME[values.touchControls] or "Automático"
end

local function set(key: string, value: any)
	if values[key] == value then
		return
	end
	values[key] = value
	render()
	Net.get("SetSetting"):FireServer(key, value)
	changedEvent:Fire(key, value)
	if key == "sensitivity" and UserGameSettings then
		pcall(function()
			UserGameSettings.MouseSensitivity = value
		end)
	end
end

local function fit()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local size = camera.ViewportSize
	local fitScale = sel("SettingsWindow"):FindFirstChild("Fit") :: UIScale
	fitScale.Scale = math.clamp(math.min(size.X / 1200, size.Y / 700), 0.6, 1.3)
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
		Motion.open(sel("SettingsWindow") :: Frame, UDim2.fromScale(0.5, 0.5))
	end
end

local closing = 0
function SettingsController.close()
	if gui == nil or not gui.Enabled then
		return
	end
	closing += 1
	local token = closing
	Motion.close(sel("SettingsWindow") :: Frame, UDim2.fromScale(0.5, 0.5), function()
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
	for _, d in gui:GetDescendants() do
		if d:IsA("TextButton") then
			local kind = d:GetAttribute("Kind")
			local idle = if kind == "plain" then Theme.color.enamel else Theme.color.well
			Motion.button(d, nil, { idle = idle, hover = Theme.color.enamelHi })
		end
	end
	for key, spec in STEPS do
		local row = sel(`Row_{key}`) :: Frame
		local function step(dir: number)
			local v = math.clamp(values[key] + dir * spec.step, spec.min, spec.max)
			set(key, math.floor(v / spec.step + 0.5) * spec.step)
		end
		(row:FindFirstChild("Minus") :: TextButton).Activated:Connect(function()
			step(-1)
		end)
		;(row:FindFirstChild("Plus") :: TextButton).Activated:Connect(function()
			step(1)
		end)
	end
	((sel("Row_quality") :: Frame):FindFirstChild("Toggle") :: TextButton).Activated:Connect(function()
		local i = table.find(QUALITY, values.quality) or 1
		set("quality", QUALITY[i % #QUALITY + 1])
	end)
	;((sel("Row_reduceFlashes") :: Frame):FindFirstChild("Toggle") :: TextButton).Activated:Connect(function()
		set("reduceFlashes", not values.reduceFlashes)
	end)
	;((sel("Row_touchControls") :: Frame):FindFirstChild("Toggle") :: TextButton).Activated:Connect(function()
		local i = table.find(TOUCH, values.touchControls) or 1
		set("touchControls", TOUCH[i % #TOUCH + 1])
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

--!strict
-- Per-match time of day: Day, Sunset (orange) or Night (blue, lit windows and lamps), drawn when
-- the match starts and back to Day after it. Soft lighting style. Clients read CityState.TimeOfDay
-- to switch windows / street lamps (NightController).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared:WaitForChild("Config"):WaitForChild("CityConfig"))

local LightingService = {}

local rng = Random.new()

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function child(className: string): Instance
	local found = Lighting:FindFirstChildOfClass(className)
	if found == nil then
		found = Instance.new(className)
		found.Parent = Lighting
	end
	return found :: Instance
end

function LightingService.draw(r: Random): string
	local w = CityConfig.Lighting.Weights
	local roll = r:NextNumber() * (w.Day + w.Sunset + w.Night)
	if roll < w.Day then
		return "Day"
	elseif roll < w.Day + w.Sunset then
		return "Sunset"
	end
	return "Night"
end

function LightingService.apply(name: string)
	local preset = (CityConfig.Lighting.Presets :: any)[name]
	if preset == nil then
		return
	end
	pcall(function()
		(Lighting :: any).LightingStyle = Enum.LightingStyle.Soft
	end)
	Lighting.ClockTime = preset.ClockTime
	Lighting.GeographicLatitude = preset.Latitude
	Lighting.Brightness = preset.Brightness
	Lighting.ExposureCompensation = preset.Exposure
	Lighting.EnvironmentDiffuseScale = preset.Diffuse
	Lighting.EnvironmentSpecularScale = preset.Specular
	Lighting.Ambient = rgb(preset.Ambient)
	Lighting.OutdoorAmbient = rgb(preset.OutdoorAmbient)
	Lighting.ColorShift_Top = rgb(preset.ColorShiftTop)
	local atmosphere = child("Atmosphere") :: Atmosphere
	atmosphere.Color = rgb(preset.AtmosphereColor)
	atmosphere.Decay = rgb(preset.AtmosphereDecay)
	atmosphere.Density = preset.AtmosphereDensity
	atmosphere.Offset = preset.AtmosphereOffset
	atmosphere.Haze = preset.Haze
	atmosphere.Glare = preset.Glare
	local bloom = child("BloomEffect") :: BloomEffect
	bloom.Intensity = preset.Bloom
	bloom.Size = 24
	bloom.Threshold = 1.6
	local terrain = Workspace.Terrain
	local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = preset.CloudCover
	clouds.Density = 0.5
	clouds.Color = rgb(preset.CloudColor)
	clouds.Parent = terrain
	local cc = child("ColorCorrectionEffect") :: ColorCorrectionEffect
	cc.TintColor = rgb(preset.Tint)
	cc.Saturation = preset.Saturation
	cc.Contrast = preset.Contrast
	local state = ReplicatedStorage:FindFirstChild("CityState")
	if state then
		state:SetAttribute("TimeOfDay", name)
	end
end

function LightingService.start()
	local MatchService = require(script.Parent:WaitForChild("MatchService")) :: any
	LightingService.apply("Day")
	MatchService.onPhase(function(phase: string)
		if phase == "Match" then
			LightingService.apply(LightingService.draw(rng))
		elseif phase == "Cleanup" then
			LightingService.apply("Day")
		end
	end)
end

return LightingService

--!strict
-- The city's light at a time of day ("Day", "Sunset", "Night": CityConfig.Lighting.Presets), put into Lighting. The server
-- does it for everybody (LightingService); a client that changed the light for a scene of its own (EditLight) gets the
-- city's back with the same call.

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local CityConfig = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("CityConfig"))

local CityLook = {}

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

-- Whether there is such a time of day.
function CityLook.apply(name: string): boolean
	local preset = (CityConfig.Lighting.Presets :: any)[name]
	if preset == nil then
		return false
	end
	pcall(function()
		(Lighting :: any).LightingStyle = Enum.LightingStyle.Soft
	end)
	Lighting.ClockTime = preset.ClockTime
	Lighting.GeographicLatitude = preset.Latitude
	Lighting.Brightness = preset.Brightness
	Lighting.ShadowSoftness = 0.2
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
	return true
end

return CityLook

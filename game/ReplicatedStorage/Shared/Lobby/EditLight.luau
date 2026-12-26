--!strict
-- The light of the emote "Edit" on this screen alone: each set has its own sun (height, strength, colour), and nothing of
-- the city's weather. The sun's side cannot be chosen, so apply() answers which way it falls and the set is turned to it.
-- giveBack() is the city's light at its present hour (CityLook), whatever happened meanwhile.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityLook = require(script.Parent.Parent:WaitForChild("City"):WaitForChild("CityLook"))

local EditLight = {}

export type Light = { key: Vector3, sun: number, tone: Color3, air: Color3 }

local SUN, AIR = 0.72, 0.68 -- matte plastic under the engine's light burns out sooner than on the page
local CRISP = 0.06 -- how soft the shadows on the wall are
local LOW = 36 -- degrees: lower than this the engine's sun turns orange

function EditLight.hour(): string
	local state = ReplicatedStorage:FindFirstChild("CityState")
	local name = state and state:GetAttribute("TimeOfDay")
	return if type(name) == "string" then name else "Day"
end

-- Returns how far (radians) a set with this light is turned about y.
function EditLight.apply(light: Light): number
	local key = light.key
	local high = math.max(math.deg(math.atan2(key.Y, math.sqrt(key.X ^ 2 + key.Z ^ 2))), LOW)
	Lighting.GeographicLatitude = 0
	Lighting.ClockTime = 6 + high / 15
	Lighting.Brightness = light.sun * SUN
	Lighting.ExposureCompensation = 0
	Lighting.ShadowSoftness = CRISP
	Lighting.EnvironmentDiffuseScale = 0
	Lighting.EnvironmentSpecularScale = 0.1
	local shade = Color3.new():Lerp(light.air, AIR)
	Lighting.Ambient = shade
	Lighting.OutdoorAmbient = shade
	Lighting.ColorShift_Top = light.tone
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		air.Density, air.Haze, air.Glare, air.Offset = 0, 0, 0, 0
	end
	local grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if grade then
		grade.TintColor, grade.Saturation, grade.Contrast = Color3.new(1, 1, 1), -0.2, 0.1
	end
	local sun = Lighting:GetSunDirection()
	return math.atan2(sun.X, sun.Z) - math.atan2(key.X, key.Z)
end

function EditLight.giveBack()
	CityLook.apply(EditLight.hour())
end

return EditLight

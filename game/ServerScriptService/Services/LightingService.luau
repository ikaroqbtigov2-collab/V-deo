--!strict
-- Per-match time of day: Day, Sunset (orange) or Night (blue, lit windows and lamps), drawn when
-- the match starts and back to Day after it. Soft lighting style. Clients read CityState.TimeOfDay
-- to switch windows / street lamps (NightController).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared:WaitForChild("Config"):WaitForChild("CityConfig"))
local CityLook = require(Shared:WaitForChild("City"):WaitForChild("CityLook"))

local LightingService = {}

local rng = Random.new()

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
	if not CityLook.apply(name) then
		return
	end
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

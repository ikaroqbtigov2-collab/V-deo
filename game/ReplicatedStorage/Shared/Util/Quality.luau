--!strict
-- How much this machine draws (setting "Gráficos"). One place answers; the effects ask it when they run.
--   Low     "Leve": no sun shadows or rays, few particles and pieces, fewer people
--   Medium  a phone on "Automático"
--   High    "Bonito", or a computer on "Automático"
-- On "Automático", a machine that cannot keep up goes to Low by itself (QualityController measures).

local UserInputService = game:GetService("UserInputService")

local Quality = {}

export type Level = "Low" | "Medium" | "High"

local mobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local setting = "Auto"
local tired = false -- the machine did not keep up in this session

-- Pure (tested): what a setting means on a machine.
function Quality.resolve(value: any, phone: boolean, slow: boolean): Level
	if value == "Low" or value == "High" then
		return value
	end
	return if slow then "Low" elseif phone then "Medium" else "High"
end

function Quality.level(): Level
	return Quality.resolve(setting, mobile, tired)
end

function Quality.auto(): boolean
	return setting ~= "Low" and setting ~= "High"
end

-- One of three values, for the present level.
function Quality.pick<T>(low: T, medium: T, high: T): T
	local level = Quality.level()
	return if level == "Low" then low elseif level == "Medium" then medium else high
end

function Quality.set(value: any)
	setting = if type(value) == "string" then value else "Auto"
end

function Quality.tire()
	tired = true
end

return Quality

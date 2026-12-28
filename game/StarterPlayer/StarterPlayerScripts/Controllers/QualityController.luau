--!strict
-- The settings "Gráficos", "Sombras" and "Partículas" on this client: tells Quality what was chosen, switches the sun's shadows and rays,
-- and on "Automático" steps down to "Leve" when the frame rate stays low. It never climbs back by itself in the
-- same session: going up and down would be worse than either.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Quality = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Util"):WaitForChild("Quality"))
local SettingsController = require(script.Parent:WaitForChild("SettingsController"))

local QualityController = {}

local SLOW_FPS = 26
local SLOW_WINDOWS = 4 -- of WINDOW seconds in a row
local WINDOW = 3
local SETTLE = 20 -- seconds after joining: loading is always slow

function QualityController.apply()
	local low = Quality.level() == "Low"
	Lighting.GlobalShadows = Quality.shadows()
	for _, e in Lighting:GetChildren() do
		if e:IsA("SunRaysEffect") or e:IsA("BloomEffect") then
			e.Enabled = not low
		end
	end
end

local function read()
	Quality.set(SettingsController.get("quality"))
	Quality.dress(SettingsController.get("particles"), SettingsController.get("shadows"))
	QualityController.apply()
end

function QualityController.start()
	read()
	SettingsController.changed:Connect(function(key: string)
		if key == "quality" or key == "particles" or key == "shadows" then
			read()
		end
	end)
	local frames, since, bad = 0, os.clock() + SETTLE, 0
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now < since then
			return
		end
		frames += 1
		if now - since < WINDOW then
			return
		end
		bad = if Quality.auto() and frames / (now - since) < SLOW_FPS then bad + 1 else 0
		frames, since = 0, now
		if bad >= SLOW_WINDOWS then
			Quality.tire()
			QualityController.apply()
			conn:Disconnect()
		end
	end)
end

return QualityController

--!strict
-- Client entry point. Start order: HudController (owns the HUD), SpectateController.
-- Then tells the server the client is ready so it can send the profile snapshot.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Util"):WaitForChild("Net"))
local Controllers = script.Parent:WaitForChild("Controllers")

for _, name in { "HudController", "SpectateController" } do
	local controller = require(Controllers:WaitForChild(name)) :: any
	local ok, err = pcall(controller.start)
	if not ok then
		warn(`[ClientMain] {name} failed to start: {err}`)
	end
end

Net.get("ClientReady"):FireServer()

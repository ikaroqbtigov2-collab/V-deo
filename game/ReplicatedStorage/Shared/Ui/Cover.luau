--!strict
-- Something fills the screen (the boarding shot, the arrival of the variants, the result, the shop): while anybody
-- asks for it, the HUD and the fight's buttons are away. Client only. Player attribute "Covered" tells the others.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Cover = {}

local UNDER = { "HUD", "ShiftLock", "AdminMenu" } -- TouchController and EmoteController read the attribute themselves
local reasons: { [string]: boolean } = {}

-- `but` = a reason that does not count (whoever asks is that one).
function Cover.on(but: string?): boolean
	for reason in reasons do
		if reason ~= but then
			return true
		end
	end
	return false
end

function Cover.set(reason: string, on: boolean)
	reasons[reason] = if on then true else nil
	local player = Players.LocalPlayer
	if player == nil then
		return -- edit mode
	end
	local covered = Cover.on()
	if player:GetAttribute("Covered") ~= covered then
		player:SetAttribute("Covered", covered)
	end
	local guis = player:FindFirstChildOfClass("PlayerGui")
	for _, name in UNDER do
		local gui = guis and guis:FindFirstChild(name)
		if gui and gui:IsA("ScreenGui") and gui.Enabled == covered then
			gui.Enabled = not covered
		end
	end
end

-- The camera goes back to the player's own body.
function Cover.giveBackCamera()
	local camera = Workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if camera then
		camera.CameraType = Enum.CameraType.Custom
		if humanoid then
			camera.CameraSubject = humanoid
		end
	end
end

return Cover

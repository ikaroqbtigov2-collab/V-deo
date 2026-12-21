--!strict
-- Eliminated players watch living teammates. ◀ ▶ (or Q / E) cycle targets.
-- If no teammate is alive, it falls back to any living participant.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer

local SpectateController = {}

local panel: Frame
local targetLabel: TextLabel
local state: Instance
local targetIndex = 1
local watching = false
local ACTION = "HvVSpectateCycle"

local function livingTargets(): { Player }
	local myTeam = player:GetAttribute("Team")
	local mates, others = {}, {}
	for _, other in Players:GetPlayers() do
		if other ~= player and other:GetAttribute("InMatch") == true and other:GetAttribute("Alive") == true then
			local humanoid = other.Character and other.Character:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health > 0 then
				if other:GetAttribute("Team") == myTeam then
					table.insert(mates, other)
				else
					table.insert(others, other)
				end
			end
		end
	end
	local function byName(a: Player, b: Player)
		return a.Name < b.Name
	end
	table.sort(mates, byName)
	table.sort(others, byName)
	return if #mates > 0 then mates else others
end

local function ownSubject()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local camera = Workspace.CurrentCamera
	if camera and humanoid then
		camera.CameraSubject = humanoid
	end
end

local function apply()
	local targets = livingTargets()
	local camera = Workspace.CurrentCamera
	if #targets == 0 or camera == nil then
		targetLabel.Text = "Ninguém para assistir"
		ownSubject()
		return
	end
	targetIndex = ((targetIndex - 1) % #targets) + 1
	local target = targets[targetIndex]
	local humanoid = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
	local mate = target:GetAttribute("Team") == player:GetAttribute("Team")
	targetLabel.Text = `{if mate then "Aliado" else "Rival"}: {target.DisplayName} ({target:GetAttribute("CharacterName") or ""})`
end

local function cycle(step: number)
	if watching then
		targetIndex += step
		apply()
	end
end

local function shouldWatch(): boolean
	return state:GetAttribute("Phase") == "Match"
		and player:GetAttribute("InMatch") == true
		and player:GetAttribute("Eliminated") == true
end

local function update()
	local want = shouldWatch()
	if want and not watching then
		watching = true
		targetIndex = 1
		panel.Visible = true
		ContextActionService:BindAction(ACTION, function(_, inputState, input)
			if inputState == Enum.UserInputState.Begin then
				cycle(if input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonL1 then -1 else 1)
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.KeyCode.Q, Enum.KeyCode.E, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1)
		apply()
	elseif not want and watching then
		watching = false
		panel.Visible = false
		ContextActionService:UnbindAction(ACTION)
		ownSubject()
	end
end

function SpectateController.start()
	local gui = player:WaitForChild("PlayerGui"):WaitForChild("HUD")
	panel = gui:FindFirstChild("Spectate", true) :: Frame
	targetLabel = panel:FindFirstChild("TargetLabel", true) :: TextLabel
	state = ReplicatedStorage:WaitForChild("MatchState")
	panel.Visible = false
	local elPrevButton = panel:FindFirstChild("PrevButton", true) :: TextButton
	elPrevButton.Activated:Connect(function()
		cycle(-1)
	end)
	local elNextButton = panel:FindFirstChild("NextButton", true) :: TextButton
	elNextButton.Activated:Connect(function()
		cycle(1)
	end)
	state:GetAttributeChangedSignal("Phase"):Connect(update)
	player:GetAttributeChangedSignal("Eliminated"):Connect(update)
	player:GetAttributeChangedSignal("InMatch"):Connect(update)
	player.CharacterAdded:Connect(function()
		task.defer(function()
			if watching then
				apply()
			end
		end)
	end)
	-- Re-target when the watched player dies or a hero respawns.
	task.spawn(function()
		while true do
			task.wait(1)
			if watching then
				local camera = Workspace.CurrentCamera
				local subject = camera and camera.CameraSubject
				local dead = subject == nil or (subject:IsA("Humanoid") and subject.Health <= 0)
				local own = player.Character ~= nil and subject ~= nil and subject:IsDescendantOf(player.Character)
				if dead or own then
					apply()
				end
			end
		end
	end)
	update()
end

return SpectateController

--!strict
-- Training dummies in the lobby: show health, come back 3 s after being knocked out.
-- Slice 3 combat damages them through Humanoid:TakeDamage like any other target.

local Workspace = game:GetService("Workspace")

local RESPAWN_SECONDS = 3

local DummyService = {}

local function watch(dummy: Model, template: Model, parent: Instance)
	local humanoid = dummy:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		return
	end
	local hpLabel = dummy:FindFirstChild("HP", true) :: TextLabel?
	local function show()
		if hpLabel then
			hpLabel.Text = `{math.ceil(humanoid.Health)} / {math.floor(humanoid.MaxHealth)}`
		end
	end
	show()
	humanoid.HealthChanged:Connect(show)
	humanoid.Died:Once(function()
		task.delay(RESPAWN_SECONDS, function()
			local fresh = template:Clone()
			dummy:Destroy() -- also disconnects the connections above
			fresh.Parent = parent
			watch(fresh, template, parent)
		end)
	end)
end

function DummyService.start()
	local training = Workspace:WaitForChild("Lobby"):WaitForChild("Training")
	local folder = training:WaitForChild("Dummies")
	for _, dummy in folder:GetChildren() do
		if dummy:IsA("Model") then
			local template = dummy:Clone()
			watch(dummy, template, folder)
		end
	end
end

return DummyService

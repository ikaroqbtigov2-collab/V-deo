--!strict
-- "Civilian in danger" events, server controlled. During a match a civilian appears stuck on a
-- rooftop (tag RescueSpot) and shouts for help; the news names the region. A hero who reaches them
-- and holds the prompt saves them (+SavePedestrian credits). Unsaved civilians leave after a
-- timeout. Every trigger is re-checked on the server: phase, team, alive, distance, rate.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local City = Shared:WaitForChild("City")
local CityConfig = require(Shared:WaitForChild("Config"):WaitForChild("CityConfig"))
local EconomyConfig = require(Shared:WaitForChild("Config"):WaitForChild("EconomyConfig"))
local PedKit = require(City:WaitForChild("PedKit"))
local RateLimiter = require(Shared:WaitForChild("Util"):WaitForChild("RateLimiter"))

local CFG = CityConfig.Rescue

local RescueService = {}

type Civilian = { model: Model, expires: number, spot: Attachment, saved: boolean }
local active: { [Model]: Civilian } = {}
local rng = Random.new()
local limiter = RateLimiter.new(2, 0.5)

local function dynamicFolder(): Folder
	local f = Workspace:FindFirstChild("CityDynamic")
	if f == nil then
		f = Instance.new("Folder")
		f.Name = "CityDynamic"
		f.Parent = Workspace
	end
	return f :: Folder
end

local function activeCount(): number
	local n = 0
	for _ in active do
		n += 1
	end
	return n
end

-- Builds the civilian figure with a help bubble and the prompt (prompt wired by the caller).
function RescueService.buildCivilian(at: Vector3, look: PedKit.Look): (Model, ProximityPrompt)
	local model, parts = PedKit.build(look)
	model.Name = "Civilian"
	local root = CFrame.new(at + Vector3.new(0, PedKit.FEET, 0))
	local cfs = {}
	PedKit.pose(root, "panic", 0, cfs)
	for k, p in parts do
		p.CFrame = cfs[k]
	end
	local torso = parts[1]
	local bubble = Instance.new("BillboardGui")
	bubble.Name = "HelpBubble"
	bubble.Size = UDim2.fromScale(6, 2)
	bubble.StudsOffset = Vector3.new(0, 4.5, 0)
	bubble.AlwaysOnTop = true
	bubble.MaxDistance = 400
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	text.TextColor3 = Color3.fromRGB(220, 40, 45)
	text.Font = Enum.Font.GothamBlack
	text.TextScaled = true
	text.Text = "SOCORRO!"
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = text
	text.Parent = bubble
	bubble.Parent = torso
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SavePrompt"
	prompt.ActionText = "Salvar"
	prompt.ObjectText = "Civil em perigo"
	prompt.HoldDuration = CFG.HoldSeconds
	prompt.MaxActivationDistance = CFG.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = torso
	CollectionService:AddTag(prompt, "HeroOnlyPrompt")
	CollectionService:AddTag(model, "Civilian")
	return model, prompt
end

local hooks: {
	news: ((kind: string, pos: Vector3, detail: string?) -> ())?,
	reward: ((player: Player) -> ())?,
	notify: ((player: Player, text: string) -> ())?,
	phase: () -> string,
} = { phase = function()
	return "Intermission"
end }

local function remove(civ: Civilian)
	active[civ.model] = nil
	civ.model:Destroy()
end

-- Server-side validation of a save attempt. Returns true when the save counts.
function RescueService.trySave(player: Player, model: Model): boolean
	local civ = active[model]
	if civ == nil or civ.saved then
		return false
	end
	if hooks.phase() ~= "Match" then
		return false
	end
	if player:GetAttribute("Team") ~= "Hero" or player:GetAttribute("Alive") ~= true then
		return false
	end
	if not limiter:allow(player) then
		return false
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local torso = model.PrimaryPart
	if root == nil or torso == nil then
		return false
	end
	if (root.Position - torso.Position).Magnitude > CFG.ServerCheckDistance then
		return false
	end
	civ.saved = true
	local pos = torso.Position
	if hooks.reward then
		hooks.reward(player)
	end
	if hooks.notify then
		hooks.notify(player, `+{EconomyConfig.Rewards.SavePedestrian} Créditos: civil salvo!`)
	end
	if hooks.news then
		local who = player:GetAttribute("CharacterName")
		hooks.news("Rescue", pos, if type(who) == "string" and who ~= "" then who else player.DisplayName)
	end
	remove(civ)
	return true
end

function RescueService.spawnOne(): Model?
	local spots = CollectionService:GetTagged("RescueSpot")
	if #spots == 0 then
		return nil
	end
	for _ = 1, 8 do
		local spot = spots[rng:NextInteger(1, #spots)]
		if spot:IsA("Attachment") and spot.Parent and spot:IsDescendantOf(Workspace) then
			local taken = false
			for _, civ in active do
				if civ.spot == spot then
					taken = true
				end
			end
			if not taken then
				local model, prompt = RescueService.buildCivilian(spot.WorldPosition, PedKit.randomLook(rng))
				local civ = { model = model, expires = os.clock() + CFG.TimeoutSeconds, spot = spot, saved = false }
				active[model] = civ
				prompt.Triggered:Connect(function(player: Player)
					RescueService.trySave(player, model)
				end)
				model.Parent = dynamicFolder()
				if hooks.news then
					hooks.news("Danger", spot.WorldPosition, nil)
				end
				return model
			end
		end
	end
	return nil
end

-- A building comes down: whoever waited there is gone from it (nobody is left standing on air).
function RescueService.evacuate(min: Vector3, max: Vector3)
	local list = {}
	for _, civ in active do
		local at = civ.model:GetPivot().Position
		if at.X >= min.X and at.X <= max.X and at.Z >= min.Z and at.Z <= max.Z and at.Y >= min.Y - 2 then
			table.insert(list, civ)
		end
	end
	for _, civ in list do
		remove(civ)
	end
end

function RescueService.clear()
	local list = {}
	for _, civ in active do
		table.insert(list, civ)
	end
	for _, civ in list do
		remove(civ)
	end
end

function RescueService.start()
	local Services = script.Parent
	local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
	local MatchService = require(Services:WaitForChild("MatchService")) :: any
	local EconomyService = require(Services:WaitForChild("EconomyService")) :: any
	local NewsService = require(Services:WaitForChild("NewsService")) :: any
	hooks = {
		news = NewsService.report,
		reward = function(player: Player)
			EconomyService.reward(player, "SavePedestrian")
		end,
		notify = function(player: Player, text: string)
			Net.get("Notify"):FireClient(player, "Reward", text)
		end,
		phase = MatchService.getPhase,
	}
	MatchService.onPhase(function(phase: string)
		if phase == "Cleanup" then
			RescueService.clear()
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		limiter:forget(player)
	end)
	task.spawn(function()
		local nextAt = os.clock() + rng:NextNumber(CFG.IntervalSeconds[1], CFG.IntervalSeconds[2])
		while true do
			task.wait(1)
			local t = os.clock()
			for _, civ in active do
				if t >= civ.expires then
					task.defer(remove, civ)
				end
			end
			if hooks.phase() == "Match" then
				if t >= nextAt then
					nextAt = t + rng:NextNumber(CFG.IntervalSeconds[1], CFG.IntervalSeconds[2])
					if activeCount() < CFG.MaxActive then
						RescueService.spawnOne()
					end
				end
			else
				nextAt = t + CFG.IntervalSeconds[1]
			end
		end
	end)
end

return RescueService

--!strict
-- City news. Destruction, fights, civilians in danger and variants that stand still too long
-- become short news items naming the REGION (never the exact spot), at most one every
-- CityConfig.News.MinInterval seconds. Published as CityState attributes (NewsText, NewsKind,
-- NewsRegion, NewsAt, AlertRegion, AlertUntil) plus the lobby big screen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local City = Shared:WaitForChild("City")
local CityConfig = require(Shared:WaitForChild("Config"):WaitForChild("CityConfig"))
local CityLayout = require(City:WaitForChild("CityLayout"))
local NewsRules = require(City:WaitForChild("NewsRules"))

local CFG = CityConfig.News

local NewsService = {}

local feed = NewsRules.newFeed(CFG.MinInterval, CFG.QueueMaxAge)
local still: { [Player]: NewsRules.Still } = {}
local getPhase: () -> string = function()
	return "Intermission"
end
local setLobbyNews: ((string) -> ())? = nil

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function publish(item: NewsRules.Item)
	local state = ReplicatedStorage:FindFirstChild("CityState")
	if state then
		state:SetAttribute("NewsText", item.text)
		state:SetAttribute("NewsKind", item.kind)
		state:SetAttribute("NewsRegion", item.region)
		state:SetAttribute("AlertRegion", item.region)
		state:SetAttribute("AlertUntil", now() + CFG.AlertSeconds)
		state:SetAttribute("NewsAt", now()) -- last: clients react to this one
	end
	if setLobbyNews then
		setLobbyNews(item.text)
	end
end

-- kind: Destruction | Fight | Danger | Reveal | Rescue. `detail` fills the sentence.
function NewsService.report(kind: string, pos: Vector3, detail: string?)
	if getPhase() ~= "Match" then
		return
	end
	if typeof(pos) ~= "Vector3" or pos ~= pos then
		return
	end
	local region = CityLayout.regionAt(pos)
	local t = now()
	local item = { kind = kind, region = region, text = NewsRules.message(kind, region, detail), at = t }
	local out = NewsRules.offer(feed, item, t)
	if out then
		publish(out)
	end
end

function NewsService.reset()
	feed = NewsRules.newFeed(CFG.MinInterval, CFG.QueueMaxAge)
	table.clear(still)
	local state = ReplicatedStorage:FindFirstChild("CityState")
	if state then
		state:SetAttribute("NewsText", "")
		state:SetAttribute("AlertRegion", "")
		state:SetAttribute("AlertUntil", 0)
	end
end

local function checkVariants()
	local t = now()
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Team") == "Variant" and player:GetAttribute("Alive") == true then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local s = still[player]
				if s == nil then
					s = NewsRules.newStill()
					still[player] = s
				end
				if NewsRules.updateStill(s, root.Position, t, CFG.RevealMoveThreshold, CFG.RevealAfter) then
					NewsService.report("Reveal", root.Position)
				end
			end
		else
			still[player] = nil
		end
	end
end

function NewsService.start()
	local Services = script.Parent
	local MatchService = require(Services:WaitForChild("MatchService")) :: any
	local LobbyService = require(Services:WaitForChild("LobbyService")) :: any
	getPhase = MatchService.getPhase
	setLobbyNews = LobbyService.setNews
	MatchService.onPhase(function(phase: string)
		if phase == "Cleanup" or phase == "Match" then
			NewsService.reset()
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		still[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			if getPhase() == "Match" then
				local out = NewsRules.flush(feed, now())
				if out then
					publish(out)
				end
				checkVariants()
			end
		end
	end)
end

return NewsService

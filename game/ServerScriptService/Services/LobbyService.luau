--!strict
-- Drives the lobby props: the big screen (telão), the podiums and the scoreboard.
-- Reads match state from ReplicatedStorage.MatchState attributes, so it never depends on MatchService.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MatchConfig = require(Shared:WaitForChild("Config"):WaitForChild("MatchConfig"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))

local LobbyService = {}

local lobby: Model
local boardGui: SurfaceGui
local scoreGui: SurfaceGui
local news = "Bem-vindo à cidade! Prepare-se para a próxima partida."
local rng = Random.new()

local function label(gui: Instance, name: string): TextLabel
	return gui:FindFirstChild(name, true) :: TextLabel
end

local function podium(team: string, index: number): Model?
	local folder = lobby:FindFirstChild("Podiums")
	return folder and folder:FindFirstChild(`{team}{index}`) :: Model?
end

function LobbyService.lobbySpawnCFrame(): CFrame
	local spawns = (lobby:FindFirstChild("Spawns") :: Folder):GetChildren()
	local part = spawns[rng:NextInteger(1, #spawns)] :: BasePart
	local offset = Vector3.new(rng:NextNumber(-4, 4), 3.5, rng:NextNumber(-4, 4))
	return CFrame.new(part.Position + offset) * part.CFrame.Rotation
end

function LobbyService.podiumCFrame(team: string, index: number): CFrame?
	local model = podium(team, index)
	local top = model and model:FindFirstChild("Top") :: BasePart?
	if top == nil then
		return nil
	end
	return top.CFrame * CFrame.new(0, top.Size.Y / 2 + 3, 0)
end

function LobbyService.setNews(text: string)
	news = text
	label(boardGui, "News").Text = text
end

-- names[i] = player shown on podium i (nil = empty podium)
function LobbyService.setPodiums(heroes: { string }, variants: { string })
	for i = 1, MatchConfig.TeamSize do
		for _, pair in { { "Hero", heroes }, { "Variant", variants } } do
			local model = podium(pair[1] :: string, i)
			if model then
				local nameLabel = model:FindFirstChild("Label", true) :: TextLabel?
				if nameLabel then
					nameLabel.Text = (pair[2] :: { string })[i] or ""
				end
			end
		end
	end
end

function LobbyService.clearPodiums()
	LobbyService.setPodiums({}, {})
end

function LobbyService.setScoreboard(title: string, lines: { string })
	label(scoreGui, "Title").Text = title
	label(scoreGui, "Lines").Text = table.concat(lines, "\n")
end

local function refreshBoard(state: Instance)
	local phase = state:GetAttribute("Phase") :: string?
	local endsAt = state:GetAttribute("PhaseEndsAt") :: number?
	local phaseName = phase and (MatchConfig.PhaseNames :: any)[phase] or "Intervalo"
	label(boardGui, "Phase").Text = string.upper(phaseName)
	if endsAt and endsAt > 0 then
		label(boardGui, "Timer").Text = Format.clock(endsAt - Workspace:GetServerTimeNow())
	else
		label(boardGui, "Timer").Text = "--:--"
	end
	label(boardGui, "Status").Text = (state:GetAttribute("StatusText") :: string?) or ""
	label(boardGui, "News").Text = news
end

function LobbyService.start()
	lobby = Workspace:WaitForChild("Lobby") :: Model
	boardGui = lobby:WaitForChild("Board"):FindFirstChild("BoardGui", true) :: SurfaceGui
	scoreGui = lobby:WaitForChild("Scoreboard"):FindFirstChild("ScoreGui", true) :: SurfaceGui
	assert(boardGui and scoreGui, "Lobby board or scoreboard missing")
	local state = ReplicatedStorage:WaitForChild("MatchState")
	LobbyService.clearPodiums()
	LobbyService.setScoreboard("Placar", { "Nenhuma partida ainda.", "O primeiro trem sai quando chegar gente." })
	task.spawn(function()
		while true do
			refreshBoard(state)
			task.wait(0.5)
		end
	end)
end

return LobbyService

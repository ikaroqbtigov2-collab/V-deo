--!strict
-- Binds the HUD ScreenGui (StarterGui.HUD) to replicated state.
-- Shows: phase + timer, alive counts per team, hero lives, Créditos, phase banner,
-- toasts, the temporary-profile warning, the variant roulette and the respawn countdown.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MatchConfig = require(Shared:WaitForChild("Config"):WaitForChild("MatchConfig"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))

local player = Players.LocalPlayer

local HudController = {}

local gui: ScreenGui
local state: Instance
local toastPool: { Frame } = {}
local activeToasts = 0
local bannerToken = 0
local rouletteToken = 0
local warningToken = 0

local MAX_TOASTS = 4
local FAST = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function find(name: string): any
	local found = gui:FindFirstChild(name, true)
	assert(found, `HUD element missing: {name}`)
	return found
end

-- Banner ---------------------------------------------------------------------------------------

local function showBanner(title: string, subtitle: string, color: Color3?, seconds: number)
	bannerToken += 1
	local token = bannerToken
	local banner = find("Banner") :: Frame
	local titleLabel = find("BannerText") :: TextLabel
	local subLabel = find("BannerSub") :: TextLabel
	titleLabel.Text = title
	subLabel.Text = subtitle
	titleLabel.TextColor3 = color or Color3.new(1, 1, 1)
	local scale = banner:FindFirstChildOfClass("UIScale") :: UIScale?
	banner.Visible = true
	if scale then
		scale.Scale = 0.8
		TweenService:Create(scale, FAST, { Scale = 1 }):Play()
	end
	task.delay(seconds, function()
		if token == bannerToken then
			banner.Visible = false
		end
	end)
end

-- Toasts (pooled) ------------------------------------------------------------------------------

local function showToast(text: string, color: Color3?)
	local list = find("Toasts") :: Frame
	local template = find("ToastTemplate") :: Frame
	if activeToasts >= MAX_TOASTS then
		return
	end
	local toast = table.remove(toastPool) or template:Clone()
	toast.Name = "Toast"
	toast.Visible = true
	toast.LayoutOrder = os.clock() * 1000 // 1
	local label = toast:FindFirstChild("Text") :: TextLabel
	label.Text = text
	local stripe = toast:FindFirstChild("Stripe") :: Frame?
	if stripe then
		stripe.BackgroundColor3 = color or Color3.fromRGB(196, 176, 124)
	end
	toast.Parent = list
	activeToasts += 1
	task.delay(4, function()
		toast.Visible = false
		toast.Parent = nil
		activeToasts -= 1
		table.insert(toastPool, toast)
	end)
end

local function showWarning(text: string)
	warningToken += 1
	local token = warningToken
	local panel = find("Warning") :: Frame
	local elWarningText = find("WarningText") :: TextLabel
	elWarningText.Text = text
	panel.Visible = true
	task.delay(10, function()
		if token == warningToken then
			panel.Visible = false
		end
	end)
end

-- Roulette -------------------------------------------------------------------------------------

local function playRoulette(reel: { string }, result: string)
	rouletteToken += 1
	local token = rouletteToken
	local panel = find("Roulette") :: Frame
	local nameLabel = find("RouletteName") :: TextLabel
	panel.Visible = true
	nameLabel.TextColor3 = Color3.new(1, 1, 1)
	task.spawn(function()
		for i, name in reel do
			if token ~= rouletteToken then
				return
			end
			nameLabel.Text = string.upper(name)
			task.wait(0.06 + (i / #reel) ^ 3 * 0.35) -- slows down near the end
		end
		nameLabel.Text = string.upper(result)
		nameLabel.TextColor3 = MatchConfig.TeamColors.Variant
		task.wait(2.5)
		if token == rouletteToken then
			panel.Visible = false
		end
	end)
end

-- Continuous refresh ---------------------------------------------------------------------------

local function refreshCounts()
	local elHeroesValue = find("HeroesValue") :: TextLabel
	elHeroesValue.Text = tostring(state:GetAttribute("HeroesAlive") or 0)
	local elVariantsValue = find("VariantsValue") :: TextLabel
	elVariantsValue.Text = tostring(state:GetAttribute("VariantsAlive") or 0)
end

local function refreshCredits()
	local credits = player:GetAttribute("Credits")
	local elCreditsValue = find("CreditsValue") :: TextLabel
	elCreditsValue.Text = if type(credits) == "number" then Format.number(credits) else "..."
end

local function refreshRole()
	local inMatch = player:GetAttribute("InMatch") == true
	local team = player:GetAttribute("Team")
	local lives = player:GetAttribute("Lives")
	local livesPanel = find("LivesPanel") :: Frame
	livesPanel.Visible = inMatch and team == "Hero"
	for i = 1, MatchConfig.HeroLives do
		local heart = livesPanel:FindFirstChild(`Heart{i}`, true) :: TextLabel?
		if heart then
			heart.TextTransparency = if type(lives) == "number" and i <= lives then 0 else 0.75
		end
	end
	local rolePanel = find("RolePanel") :: Frame
	local roleLabel = find("RoleLabel") :: TextLabel
	if inMatch and (team == "Hero" or team == "Variant") then
		local teamName = if team == "Hero" then "Herói" else "Variante"
		local status = if player:GetAttribute("Eliminated") == true then " · ELIMINADO" else ""
		roleLabel.Text = `{player:GetAttribute("CharacterName") or ""} ({teamName}){status}`
		roleLabel.TextColor3 = (MatchConfig.TeamColors :: any)[team]
		rolePanel.Visible = true
	else
		rolePanel.Visible = false
	end
end

local function refreshClock()
	local endsAt = state:GetAttribute("PhaseEndsAt")
	local phase = state:GetAttribute("Phase")
	local now = Workspace:GetServerTimeNow()
	local timer = find("TimerLabel") :: TextLabel
	if type(endsAt) == "number" and endsAt > 0 then
		local left = endsAt - now
		timer.Text = Format.clock(left)
		timer.TextColor3 = if phase == "Match" and left <= 60 then MatchConfig.TeamColors.Variant else Color3.new(1, 1, 1)
	else
		timer.Text = "--:--"
	end
	local respawnAt = player:GetAttribute("RespawnAt")
	local respawnLabel = find("RespawnLabel") :: TextLabel
	if type(respawnAt) == "number" and respawnAt > now then
		respawnLabel.Text = `Você volta em {math.ceil(respawnAt - now)}s`
		respawnLabel.Visible = true
	else
		respawnLabel.Visible = false
	end
end

local function refreshPhase()
	local phase = state:GetAttribute("Phase")
	local name = if type(phase) == "string" then (MatchConfig.PhaseNames :: any)[phase] else nil
	local elPhaseLabel = find("PhaseLabel") :: TextLabel
	elPhaseLabel.Text = string.upper(name or "Intervalo")
	local elStatusLabel = find("StatusLabel") :: TextLabel
	elStatusLabel.Text = (state:GetAttribute("StatusText") :: string?) or ""
end

-- Server events --------------------------------------------------------------------------------

local function onMatchEvent(kind: string, payload: any)
	if type(payload) ~= "table" then
		return
	end
	if kind == "Phase" then
		local phase = payload.phase
		if phase == "Match" then
			local team = player:GetAttribute("Team")
			if team == "Variant" then
				showBanner("DESTRUA A CIDADE", "Sobreviva até o tempo acabar.", MatchConfig.TeamColors.Variant, 3)
			elseif team == "Hero" then
				showBanner("PROTEJA A CIDADE", "Elimine todas as variantes.", MatchConfig.TeamColors.Hero, 3)
			else
				showBanner("PARTIDA COMEÇOU", "Acompanhe pelo telão do lobby.", nil, 3)
			end
		elseif phase == "Intermission" then
			showBanner("INTERVALO", "A próxima partida começa em instantes.", nil, 2)
		end
	elseif kind == "Draft" then
		local team = player:GetAttribute("Team")
		if team == "Hero" then
			showBanner("VOCÊ É HERÓI", `Com {player:GetAttribute("CharacterName") or "seu herói"}`, MatchConfig.TeamColors.Hero, 4)
		elseif team ~= "Variant" then
			showBanner("SORTEIO", "Você assiste desta vez.", nil, 3)
		end
	elseif kind == "Roulette" then
		if type(payload.reel) == "table" and type(payload.result) == "string" then
			playRoulette(payload.reel, payload.result)
		end
	elseif kind == "Result" then
		local winner = payload.winner
		local title = if winner == "Hero" then "HERÓIS VENCERAM" elseif winner == "Variant" then "VARIANTES VENCERAM" else "FIM DE PARTIDA"
		local color = if winner then (MatchConfig.TeamColors :: any)[winner] else nil
		local earned = 0
		if type(payload.players) == "table" then
			for _, row in payload.players do
				if type(row) == "table" and row.name == player.DisplayName then
					earned = tonumber(row.earned) or 0
				end
			end
		end
		local subtitle = if earned > 0 then `+{Format.credits(earned)}` else "Obrigado por jogar."
		showBanner(title, subtitle, color, MatchConfig.ResultSeconds - 1)
	end
end

local function onNotify(kind: string, text: string)
	if type(text) ~= "string" then
		return
	end
	if kind == "Warning" then
		showWarning(text)
	elseif kind == "Elimination" then
		showToast(text, MatchConfig.TeamColors.Variant)
	else
		showToast(text, nil)
	end
end

function HudController.start()
	local playerGui = player:WaitForChild("PlayerGui")
	gui = playerGui:WaitForChild("HUD") :: ScreenGui
	state = ReplicatedStorage:WaitForChild("MatchState")
	local elToastTemplate = find("ToastTemplate") :: Frame
	elToastTemplate.Visible = false
	local elBanner = find("Banner") :: Frame
	elBanner.Visible = false
	local elRoulette = find("Roulette") :: Frame
	elRoulette.Visible = false
	local elWarning = find("Warning") :: Frame
	elWarning.Visible = false
	local elWarningClose = find("WarningClose") :: TextButton
	elWarningClose.Activated:Connect(function()
		warningToken += 1
		local elWarning = find("Warning") :: Frame
		elWarning.Visible = false
	end)

	for _, name in { "HeroesAlive", "VariantsAlive" } do
		state:GetAttributeChangedSignal(name):Connect(refreshCounts)
	end
	for _, name in { "Phase", "StatusText" } do
		state:GetAttributeChangedSignal(name):Connect(refreshPhase)
	end
	player:GetAttributeChangedSignal("Credits"):Connect(refreshCredits)
	for _, name in { "InMatch", "Team", "Lives", "Eliminated", "CharacterName" } do
		player:GetAttributeChangedSignal(name):Connect(refreshRole)
	end
	Net.get("MatchEvent").OnClientEvent:Connect(onMatchEvent)
	Net.get("Notify").OnClientEvent:Connect(onNotify)

	refreshCounts()
	refreshCredits()
	refreshRole()
	refreshPhase()
	task.spawn(function()
		while gui.Parent do
			refreshClock()
			task.wait(0.2)
		end
	end)
end

return HudController

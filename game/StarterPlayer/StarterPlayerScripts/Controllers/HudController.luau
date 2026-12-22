--!strict
-- Binds the HUD ScreenGui (StarterGui.HUD, built by builders/hud.luau) to replicated state.
-- Lobby: status panel, Créditos, LOJA / INVENTÁRIO / AJUSTES, the equipped hero's 4 slots, last match.
-- Match: team counts + timer, minimap, the character block (health, lives, charge, 4 slots), hints.
-- Always: phase banner, toasts, warnings, roulette, result table, respawn countdown.
--
-- Contract for Slice 3 (combat), read here when present (player attributes):
--   Cooldown_Q / Cooldown_E / Cooldown_R = server time the ability is ready again
--   Charge = 0..1, the G ability's charge;  RevealAt = server time a still variant gets revealed

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local MatchConfig = require(Config:WaitForChild("MatchConfig"))
local HeroData = require(Config:WaitForChild("HeroData"))
local VariantData = require(Config:WaitForChild("VariantData"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Maid = require(Shared:WaitForChild("Util"):WaitForChild("Maid"))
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
local phaseStartedAt = 0
local characterMaid = Maid.new()
local health = { now = 0, max = 0 }

local MAX_TOASTS = 4
local FAST = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SLOT_KEYS = { "Q", "E", "R", "G" }

local C = {
	text = Color3.fromRGB(236, 234, 228),
	muted = Color3.fromRGB(154, 156, 162),
	dim = Color3.fromRGB(106, 108, 114),
	faded = Color3.fromRGB(138, 140, 146),
	bronze = Color3.fromRGB(196, 176, 124),
	blueText = Color3.fromRGB(143, 176, 216),
	redText = Color3.fromRGB(214, 120, 116),
}

local function find(name: string): any
	local found = gui:FindFirstChild(name, true)
	assert(found, `HUD element missing: {name}`)
	return found
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function inMatch(): boolean
	return player:GetAttribute("InMatch") == true
end

-- Screen fit ------------------------------------------------------------------------------------

local function fit()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local size = camera.ViewportSize
	-- laid out for 1280x720; shrinks on small screens, never below what keeps text readable
	local scale = math.clamp(math.min(size.X / 1280, size.Y / 720), 0.7, 1.35)
	for _, d in gui:GetDescendants() do
		if d:IsA("UIScale") and d.Name == "Fit" then
			d.Scale = scale
		end
	end
	local transition = player:FindFirstChild("PlayerGui") and (player :: any).PlayerGui:FindFirstChild("Transition")
	local fitCard = transition and transition:FindFirstChild("Fit", true) :: UIScale?
	if fitCard then
		fitCard.Scale = scale
	end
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
	titleLabel.TextColor3 = color or C.text
	local pop = banner:FindFirstChild("Pop", true) :: UIScale?
	banner.Visible = true
	if pop then
		pop.Scale = 0.85
		TweenService:Create(pop, FAST, { Scale = 1 }):Play()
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
		stripe.BackgroundColor3 = color or C.bronze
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

local function playRoulette(reel: { string }, result: string, resultId: string?)
	rouletteToken += 1
	local token = rouletteToken
	local panel = find("Roulette") :: Frame
	local nameLabel = find("RouletteName") :: TextLabel
	local styleLabel = find("RouletteStyle") :: TextLabel
	panel.Visible = true
	nameLabel.TextColor3 = C.text
	styleLabel.Text = ""
	task.spawn(function()
		for i, name in reel do
			if token ~= rouletteToken then
				return
			end
			nameLabel.Text = string.upper(name)
			task.wait(0.06 + (i / #reel) ^ 3 * 0.35) -- slows down near the end
		end
		nameLabel.Text = string.upper(result)
		nameLabel.TextColor3 = C.redText
		local def = resultId and (VariantData :: any)[resultId]
		styleLabel.Text = if def then def.style else ""
		task.wait(2.5)
		if token == rouletteToken then
			panel.Visible = false
		end
	end)
end

-- Character block ------------------------------------------------------------------------------

local function currentDef(): (any, string?)
	if inMatch() then
		local id = player:GetAttribute("CharacterId")
		local team = player:GetAttribute("Team")
		if type(id) == "string" then
			if team == "Variant" then
				return (VariantData :: any)[id], "Variant"
			end
			return (HeroData :: any)[id], "Hero"
		end
	end
	local equipped = player:GetAttribute("EquippedHero")
	return (HeroData :: any)[if type(equipped) == "string" then equipped else "Rookie"] or HeroData.Rookie, nil
end

local function placeRole()
	local nameLabel = find("CharName") :: TextLabel
	local role = find("CharRole") :: TextLabel
	role.Position = UDim2.fromOffset(nameLabel.TextBounds.X + ((role:GetAttribute("Gap") :: number?) or 10), 4)
end

local function refreshCharacter()
	local def, team = currentDef()
	local matchMode = team ~= nil
	local nameLabel = find("CharName") :: TextLabel
	local role = find("CharRole") :: TextLabel
	nameLabel.Text = string.upper(if def then def.name else "")
	if team == "Hero" then
		role.Text = "HERÓI"
		role.TextColor3 = C.blueText
	elseif team == "Variant" then
		role.Text = `VARIANTE · {string.upper(def and def.style or "")}`
		role.TextColor3 = C.redText
	else
		role.Text = "TREINO LIVRE · USE OS BONECOS"
		role.TextColor3 = C.muted
	end
	task.defer(placeRole)

	for i, key in SLOT_KEYS do
		local slot = find(`Slot{i}`) :: Frame
		local ability = def and def.abilities and def.abilities[key]
		local nm = slot:FindFirstChild("AbilityName") :: TextLabel
		nm.Text = if ability then ability.name else ""
		local note = slot:FindFirstChild("Note") :: TextLabel?
		if note then
			note.Visible = not matchMode
			nm.Position = UDim2.fromOffset(6, if matchMode then 50 else 36)
		end
	end

	local eliminated = player:GetAttribute("Eliminated") == true
	local charFrame = find("Character") :: Frame
	charFrame.Visible = not (matchMode and eliminated)
	local livesRow = find("LivesRow") :: Frame
	livesRow.Visible = team == "Hero"
	local lives = player:GetAttribute("Lives")
	for i = 1, MatchConfig.HeroLives do
		local heart = livesRow:FindFirstChild(`Heart{i}`) :: Frame?
		if heart then
			local full = type(lives) == "number" and i <= lives
			heart.BackgroundTransparency = if full then 0 else 1
			local s = heart:FindFirstChild("Stroke") :: UIStroke?
			if s then
				s.Transparency = if full then 1 else 0
			end
		end
	end
	local healthBar = find("HealthBar") :: Frame
	healthBar.Visible = matchMode
	local chargeRow = find("ChargeRow") :: Frame
	chargeRow.Visible = matchMode
end

local function refreshHealth()
	local fill = find("HealthFill") :: Frame
	local label = find("HealthText") :: TextLabel
	local frac = if health.max > 0 then math.clamp(health.now / health.max, 0, 1) else 0
	fill.Size = UDim2.fromScale(frac, 1)
	label.Text = tostring(math.ceil(health.now))
end

local function bindCharacter(character: Model)
	characterMaid:clean()
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if humanoid == nil then
		return
	end
	local function read()
		health.now = humanoid.Health
		health.max = humanoid.MaxHealth
		refreshHealth()
	end
	characterMaid:give(humanoid.HealthChanged:Connect(read))
	characterMaid:give(humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(read))
	read()
end

local function refreshSlots()
	if not inMatch() then
		for i = 1, 4 do
			local slot = find(`Slot{i}`) :: Frame
			(slot:FindFirstChild("Cooldown") :: Frame).Size = UDim2.fromScale(1, 0);
			(slot:FindFirstChild("CooldownText") :: TextLabel).Visible = false
		end
		return
	end
	local t = now()
	for i = 1, 3 do
		local slot = find(`Slot{i}`) :: Frame
		local readyAt = player:GetAttribute(`Cooldown_{SLOT_KEYS[i]}`)
		local left = if type(readyAt) == "number" then readyAt - t else 0
		local cooling = left > 0
		local shade = slot:FindFirstChild("Cooldown") :: Frame
		shade.Size = UDim2.fromScale(1, if cooling then 0.58 else 0)
		local cdText = slot:FindFirstChild("CooldownText") :: TextLabel
		cdText.Visible = cooling
		cdText.Text = if left >= 10 then tostring(math.ceil(left)) else string.format("%.1f", left)
		local num = slot:FindFirstChild("Num") :: TextLabel
		num.TextColor3 = if cooling then C.dim else C.text
		local nm = slot:FindFirstChild("AbilityName") :: TextLabel
		nm.TextColor3 = if cooling then C.faded else C.text
	end
	local charge = player:GetAttribute("Charge")
	local frac = if type(charge) == "number" then math.clamp(charge, 0, 1) else 0
	local ult = find("Slot4") :: Frame
	(ult:FindFirstChild("Cooldown") :: Frame).Size = UDim2.fromScale(1, frac)
	local stroke = ult:FindFirstChild("Stroke") :: UIStroke
	stroke.Transparency = if frac >= 1 then 0.05 else 0.45
	local fill = find("ChargeFill") :: Frame
	fill.Size = UDim2.fromScale(frac, 1)
	local chargeText = find("ChargeText") :: TextLabel
	chargeText.Text = `{math.floor(frac * 100)}%`

	local revealRow = find("RevealRow") :: Frame
	local revealAt = player:GetAttribute("RevealAt")
	if player:GetAttribute("Team") == "Variant" and type(revealAt) == "number" and revealAt > t then
		revealRow.Visible = true
		local elRevealLabel = find("RevealLabel") :: TextLabel
		elRevealLabel.Text = `Revelado em {Format.clock(revealAt - t)} se ficar parado`
	else
		revealRow.Visible = false
	end
end

-- Lobby status / match top ---------------------------------------------------------------------

local function teamValue(alive: any, total: any): string
	return `{tonumber(alive) or 0} <font size="13" color="#9A9CA2">/ {tonumber(total) or 0}</font>`
end

local function refreshCounts()
	local elHeroesValue = find("HeroesValue") :: TextLabel
	elHeroesValue.Text = teamValue(state:GetAttribute("HeroesAlive"), state:GetAttribute("HeroesTotal"))
	local elVariantsValue = find("VariantsValue") :: TextLabel
	elVariantsValue.Text = teamValue(state:GetAttribute("VariantsAlive"), state:GetAttribute("VariantsTotal"))
end

local function refreshCredits()
	local credits = player:GetAttribute("Credits")
	local elCreditsValue = find("CreditsValue") :: TextLabel
	elCreditsValue.Text = if type(credits) == "number" then Format.number(credits) else "..."
end

local function refreshStatus()
	local phase = state:GetAttribute("Phase")
	local statusText = (state:GetAttribute("StatusText") :: string?) or ""
	local endsAt = state:GetAttribute("PhaseEndsAt")
	local t = now()
	local kicker = find("StatusKicker") :: TextLabel
	local hint = find("StatusHint") :: TextLabel
	local label = find("StatusLabel") :: TextLabel
	local count = find("StatusCount") :: TextLabel
	local fill = find("StatusFill") :: Frame

	local clock = if type(endsAt) == "number" and endsAt > 0 then Format.clock(endsAt - t) else "--:--"
	local progress = 0
	if type(endsAt) == "number" and endsAt > phaseStartedAt then
		progress = math.clamp((t - phaseStartedAt) / (endsAt - phaseStartedAt), 0, 1)
	end
	hint.Text = `Mínimo {MatchConfig.MinPlayers} jogadores`
	if phase == "Draft" then
		kicker.Text = "SORTEIO"
		label.Text = statusText
		count.Text = clock
		fill.Size = UDim2.fromScale(progress, 1)
	elseif phase == "Match" then
		kicker.Text = "PARTIDA EM ANDAMENTO"
		label.Text = `Heróis {state:GetAttribute("HeroesAlive") or 0} · Variantes {state:GetAttribute("VariantsAlive") or 0}`
		count.Text = clock
		fill.Size = UDim2.fromScale(progress, 1)
	elseif phase == "Result" then
		kicker.Text = "RESULTADO"
		label.Text = statusText
		count.Text = clock
		fill.Size = UDim2.fromScale(progress, 1)
	else
		kicker.Text = "LOBBY"
		-- "Aguardando jogadores (1/2)" -> label + "1 / 2" and a bar of players
		local a, b = string.match(statusText, "%((%d+)/(%d+)%)")
		local plain = string.gsub(statusText, "%s*%(%d+/%d+%)", "")
		label.Text = if plain ~= "" then plain else "Próxima partida em breve"
		if a and b then
			count.Text = `{a} / {b}`
			fill.Size = UDim2.fromScale(math.clamp(tonumber(a) :: number / math.max(1, tonumber(b) :: number), 0, 1), 1)
		else
			count.Text = clock
			fill.Size = UDim2.fromScale(progress, 1)
		end
	end
end

local function refreshClock()
	local endsAt = state:GetAttribute("PhaseEndsAt")
	local phase = state:GetAttribute("Phase")
	local t = now()
	local timer = find("TimerLabel") :: TextLabel
	if type(endsAt) == "number" and endsAt > 0 then
		local left = endsAt - t
		timer.Text = Format.clock(left)
		timer.TextColor3 = if phase == "Match" and left <= 60 then C.redText else C.text
	else
		timer.Text = "--:--"
	end
	local respawnAt = player:GetAttribute("RespawnAt")
	local respawnLabel = find("RespawnLabel") :: TextLabel
	if type(respawnAt) == "number" and respawnAt > t then
		respawnLabel.Text = `Você volta em {math.ceil(respawnAt - t)}s`
		respawnLabel.Visible = true
	else
		respawnLabel.Visible = false
	end
	refreshStatus()
	refreshSlots()
end

local function refreshPhase()
	local phase = state:GetAttribute("Phase")
	local name = if type(phase) == "string" then (MatchConfig.PhaseNames :: any)[phase] else nil
	local elPhaseLabel = find("PhaseLabel") :: TextLabel
	elPhaseLabel.Text = string.upper(name or "Partida")
	if phase ~= "Result" then
		local elResultPanel = find("ResultPanel") :: Frame
		elResultPanel.Visible = false
	end
	refreshStatus()
end

-- Layout: lobby vs match -----------------------------------------------------------------------

local function refreshMode()
	local match = inMatch()
	local hasLast = (find("LastMatchText") :: TextLabel).Text ~= ""
	for name, visible in {
		LobbyStatus = not match,
		Nav = not match,
		LastMatch = not match and hasLast,
		MatchTop = match,
		Minimap = match,
		Controls = match and UserInputService.KeyboardEnabled,
	} do
		local frame = find(name) :: GuiObject
		frame.Visible = visible
	end
	refreshCharacter()
end

-- Result -----------------------------------------------------------------------------------------

local function showResult(payload: any)
	local winner = payload.winner
	local reason = payload.reason
	local title = if winner == "Hero" then "HERÓIS VENCERAM" elseif winner == "Variant" then "VARIANTES VENCERAM" else "FIM DE PARTIDA"
	local reasonText = if reason == "AllVariantsDown"
		then "Todas as variantes foram derrotadas."
		elseif reason == "AllHeroesOut" then "Os heróis ficaram sem vidas."
		elseif reason == "TimeUp" then "O tempo acabou com variantes de pé."
		else "A partida foi encerrada."
	local color = if winner == "Hero" then C.blueText elseif winner == "Variant" then C.redText else C.text
	local rule = find("ResultRule") :: Frame
	rule.BackgroundColor3 = if winner then (MatchConfig.TeamColors :: any)[winner] else C.bronze
	local elResultTitle = find("ResultTitle") :: TextLabel
	elResultTitle.Text = title
	elResultTitle.TextColor3 = color
	local elResultReason = find("ResultReason") :: TextLabel
	elResultReason.Text = reasonText

	local rows = find("ResultRows") :: Frame
	local template = find("ResultRowTemplate") :: Frame
	for _, c in rows:GetChildren() do
		if c:IsA("Frame") and c ~= template then
			c:Destroy()
		end
	end
	local earned, played = 0, false
	if type(payload.players) == "table" then
		for i, r in payload.players do
			if type(r) ~= "table" then
				continue
			end
			if r.name == player.DisplayName then
				earned = tonumber(r.earned) or 0
				played = true
			end
			if i <= 10 then
				local row = template:Clone()
				row.Name = `Row{i}`
				row.LayoutOrder = i
				row.Visible = true;
				(row:FindFirstChild("Team") :: Frame).BackgroundColor3 = (MatchConfig.TeamColors :: any)[r.team] or C.bronze;
				(row:FindFirstChild("RowName") :: TextLabel).Text = tostring(r.name or "");
				(row:FindFirstChild("RowChar") :: TextLabel).Text = tostring(r.character or "") .. (if r.left then " · saiu" else "");
				(row:FindFirstChild("RowEarned") :: TextLabel).Text = `+{Format.number(tonumber(r.earned) or 0)}`
				row.Parent = rows
			end
		end
	end
	local elResultEarned = find("ResultEarned") :: TextLabel
	elResultEarned.Text = if played then `Você ganhou +{Format.number(earned)} créditos` else "Você assistiu desta vez."
	local elResultPanel = find("ResultPanel") :: Frame
	elResultPanel.Visible = true

	local elLastMatchText = find("LastMatchText") :: TextLabel
	elLastMatchText.Text = if winner == "Hero" then "Heróis venceram" elseif winner == "Variant" then "Variantes venceram" else "Sem vencedor"
	local elLastMatchSub = find("LastMatchSub") :: TextLabel
	elLastMatchSub.Text = if played then `Você ganhou +{Format.number(earned)} créditos` else "Você assistiu desta vez"
	refreshMode()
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
				showBanner("DESTRUA A CIDADE", "Sobreviva até o tempo acabar.", C.redText, 3)
			elseif team == "Hero" then
				showBanner("PROTEJA A CIDADE", "Elimine todas as variantes.", C.blueText, 3)
			else
				showBanner("PARTIDA COMEÇOU", "Acompanhe pelo telão do lobby.", nil, 3)
			end
		end
	elseif kind == "Draft" then
		local team = player:GetAttribute("Team")
		if team == "Hero" then
			showBanner("VOCÊ É HERÓI", `Com {player:GetAttribute("CharacterName") or "seu herói"}. Vá para o trem.`, C.blueText, 4)
		elseif team ~= "Variant" then
			showBanner("SORTEIO", "Você assiste desta vez.", nil, 3)
		end
	elseif kind == "Roulette" then
		if type(payload.reel) == "table" and type(payload.result) == "string" then
			playRoulette(payload.reel, payload.result, if type(payload.resultId) == "string" then payload.resultId else nil)
		end
	elseif kind == "Result" then
		showResult(payload)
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

local function openMenu(controllerName: string, arg: string?)
	local module = script.Parent:FindFirstChild(controllerName)
	if module and module:IsA("ModuleScript") then
		local controller = require(module) :: any
		controller.open(arg)
	end
end

function HudController.start()
	local playerGui = player:WaitForChild("PlayerGui")
	gui = playerGui:WaitForChild("HUD") :: ScreenGui
	state = ReplicatedStorage:WaitForChild("MatchState")
	for _, name in { "ToastTemplate", "Banner", "Roulette", "Warning", "ResultPanel", "ResultRowTemplate" } do
		local el = find(name) :: GuiObject
		el.Visible = false
	end
	local elWarningClose = find("WarningClose") :: TextButton
	elWarningClose.Activated:Connect(function()
		warningToken += 1
		local elWarning = find("Warning") :: Frame
		elWarning.Visible = false
	end)
	local elShopButton = find("ShopButton") :: TextButton
	elShopButton.Activated:Connect(function()
		openMenu("ShopController", "Shop")
	end)
	local elInventoryButton = find("InventoryButton") :: TextButton
	elInventoryButton.Activated:Connect(function()
		openMenu("ShopController", "Inventory")
	end)
	local elSettingsButton = find("SettingsButton") :: TextButton
	elSettingsButton.Activated:Connect(function()
		openMenu("SettingsController")
	end)

	for _, name in { "HeroesAlive", "VariantsAlive", "HeroesTotal", "VariantsTotal" } do
		state:GetAttributeChangedSignal(name):Connect(refreshCounts)
	end
	state:GetAttributeChangedSignal("Phase"):Connect(function()
		phaseStartedAt = now()
		refreshPhase()
	end)
	state:GetAttributeChangedSignal("StatusText"):Connect(refreshStatus)
	player:GetAttributeChangedSignal("Credits"):Connect(refreshCredits)
	for _, name in { "InMatch", "Team", "Eliminated" } do
		player:GetAttributeChangedSignal(name):Connect(refreshMode)
	end
	for _, name in { "Lives", "CharacterName", "CharacterId", "EquippedHero" } do
		player:GetAttributeChangedSignal(name):Connect(refreshCharacter)
	end
	Net.get("MatchEvent").OnClientEvent:Connect(onMatchEvent)
	Net.get("Notify").OnClientEvent:Connect(onNotify)

	player.CharacterAdded:Connect(bindCharacter)
	if player.Character then
		task.spawn(bindCharacter, player.Character)
	end
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	UserInputService.LastInputTypeChanged:Connect(function()
		local controls = find("Controls") :: Frame
		controls.Visible = inMatch() and UserInputService.KeyboardEnabled
	end)

	phaseStartedAt = now()
	fit()
	refreshCounts()
	refreshCredits()
	refreshMode()
	refreshPhase()
	task.spawn(function()
		while gui.Parent do
			refreshClock()
			task.wait(0.2)
		end
	end)
end

return HudController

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
local EconomyConfig = require(Config:WaitForChild("EconomyConfig"))
local HeroData = require(Config:WaitForChild("HeroData"))
local VariantData = require(Config:WaitForChild("VariantData"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Maid = require(Shared:WaitForChild("Util"):WaitForChild("Maid"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local AbilityKit = require(Shared:WaitForChild("Combat"):WaitForChild("AbilityKit"))
local Teams = require(Shared:WaitForChild("Combat"):WaitForChild("Teams"))
local CombatConfig = require(Shared:WaitForChild("Combat"):WaitForChild("CombatConfig"))
local Passives = require(Shared:WaitForChild("Combat"):WaitForChild("Passives"))
local Theme = require(Shared:WaitForChild("Ui"):WaitForChild("Theme"))
local Motion = require(Shared:WaitForChild("Ui"):WaitForChild("Motion"))

local player = Players.LocalPlayer

local HudController = {}

local gui: ScreenGui
local state: Instance
local toastPool: { Frame } = {}
local activeToasts = 0
local bannerToken = 0
local warningToken = 0
local phaseStartedAt = 0
local characterMaid = Maid.new()
local health = { now = 0, max = 0 }
local cooldownTotal: { [string]: number } = {} -- seconds each running cooldown started with
local shownCredits: number? = nil
local stopCount: () -> () = function() end
local ultPulse: Tween? = nil

local MAX_TOASTS = 4
local SLOT_KEYS = { "Q", "E", "R", "G" }

local T = Theme.color
local C = {
	text = T.cream,
	muted = T.muted,
	dim = T.muted,
	faded = T.muted,
	amber = T.amber,
	ink = T.ink,
	blueText = T.heroText,
	redText = T.variantText,
}

local function find(name: string): any
	local found = gui:FindFirstChild(name, true)
	assert(found, `HUD element missing: {name}`)
	return found
end

-- The ability the player's character has on `key`, in a match.
local function myAbility(key: string): any
	local id = player:GetAttribute("CharacterId") or ""
	local def: any = if Teams.of(player) == "Variant" then (VariantData :: any)[id] else (HeroData :: any)[id]
	return def and def.abilities[key]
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
	-- laid out for 1280x720; shrinks on small screens. Phones go smaller (their controls take the
	-- corners), but never below what keeps the numbers readable.
	local floor = if player:GetAttribute("TouchControls") then 0.46 else 0.7
	local scale = math.clamp(math.min(size.X / 1280, size.Y / 720), floor, 1.35)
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

-- Phone layout: the stick and fight pad take both bottom corners, so the character block goes to
-- the top-left under the match bar, news and toasts move right, the minimap goes away.
local TOUCH_LAYOUT: { [string]: { anchor: Vector2, pos: UDim2, size: UDim2? } } = {
	MatchTop = { anchor = Vector2.new(0, 0), pos = UDim2.fromOffset(8, 8) },
	Character = { anchor = Vector2.new(0, 0), pos = UDim2.fromOffset(8, 40) },
	NewsBanner = { anchor = Vector2.new(1, 0), pos = UDim2.new(1, -8, 0, 40), size = UDim2.fromOffset(400, 36) }, -- CityHudController places it when it shows
	Toasts = { anchor = Vector2.new(0, 0), pos = UDim2.fromOffset(8, 80) }, -- the right side holds the shift lock
	Nav = { anchor = Vector2.new(0, 0), pos = UDim2.fromOffset(8, 52) },
	LastMatch = { anchor = Vector2.new(1, 0), pos = UDim2.new(1, -8, 0, 44) },
	Spectate = { anchor = Vector2.new(0.5, 0), pos = UDim2.new(0.5, 0, 0, 44) },
	DrivePlate = { anchor = Vector2.new(0.5, 1), pos = UDim2.new(0.5, 0, 1, -8) }, -- between the thumbs
}
local desktopLayout: { [string]: { anchor: Vector2, pos: UDim2, size: UDim2 } } = {}

local function touchLayout()
	local on = player:GetAttribute("TouchControls") == true
	for name, spot in TOUCH_LAYOUT do
		local frame = find(name) :: GuiObject?
		if frame == nil then
			continue
		end
		if desktopLayout[name] == nil then
			desktopLayout[name] = { anchor = frame.AnchorPoint, pos = frame.Position, size = frame.Size }
		end
		local base = desktopLayout[name]
		frame.AnchorPoint = if on then spot.anchor else base.anchor
		frame.Position = if on then spot.pos else base.pos
		frame.Size = if on and spot.size then spot.size else base.size
	end
	local char = find("Character") :: Frame
	local layout = char:FindFirstChildOfClass("UIListLayout")
	if layout then
		layout.VerticalAlignment = if on then Enum.VerticalAlignment.Top else Enum.VerticalAlignment.Bottom
		layout.HorizontalAlignment = if on then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Center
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
	local rule = banner:FindFirstChild("Rule", true) :: Frame?
	if rule then
		rule.BackgroundColor3 = color or C.amber
	end
	local pop = banner:FindFirstChild("Pop", true) :: UIScale?
	local panel = banner:FindFirstChild("Panel") :: Frame
	banner.Visible = true
	if pop then
		pop.Scale = 0.92
		Motion.to(pop, Theme.motion.open, { Scale = 1 }, Enum.EasingStyle.Quint)
	end
	panel.Position = UDim2.fromOffset(0, -18)
	Motion.to(panel, Theme.motion.open, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Quint)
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
	local label = toast:FindFirstChild("Text", true) :: TextLabel
	label.Text = text
	local stripe = toast:FindFirstChild("Stripe", true) :: Frame?
	if stripe then
		stripe.BackgroundColor3 = color or C.amber
	end
	local plate = toast:FindFirstChild("Plate") :: Frame
	plate.Position = UDim2.fromOffset(300, 0)
	toast.Parent = list
	activeToasts += 1
	Motion.to(plate, Theme.motion.toastIn, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Quint)
	task.delay(4, function()
		Motion.to(plate, Theme.motion.toastOut, { Position = UDim2.fromOffset(300, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In, function()
			toast.Visible = false
			toast.Parent = nil
			activeToasts -= 1
			table.insert(toastPool, toast)
		end)
	end)
end

-- A short notice from another controller (e.g. "Só dá para voar na partida"). Same look as a toast.
local lastNotice, lastNoticeText = -math.huge, ""
function HudController.notice(text: string)
	local t = os.clock()
	if text == lastNoticeText and t - lastNotice < 2.5 then
		return -- pressing again does not stack copies
	end
	lastNotice, lastNoticeText = t, text
	showToast(text, C.amber)
end

-- The key for what can be done right here (LiftController); nil hides it. On a phone the button itself says so.
local prompted: string? = nil
function HudController.prompt(key: string?, text: string?)
	prompted = text
	local frame = find("KeyPrompt") :: Frame?
	if frame == nil then
		return
	end
	if key and text and player:GetAttribute("TouchControls") ~= true then
		(find("PromptKey") :: TextLabel).Text = key;
		(find("PromptText") :: TextLabel).Text = text
		if not frame.Visible then
			frame.Visible = true
			local plate = find("PromptPlate") :: Frame
			plate.Position = UDim2.fromOffset(0, 10)
			Motion.to(plate, 0.18, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end
	else
		frame.Visible = false
	end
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

-- Character block ------------------------------------------------------------------------------

local function currentDef(): (any, string?)
	if inMatch() then
		local id = player:GetAttribute("CharacterId")
		local team = Teams.of(player)
		if type(id) == "string" then
			if team == "Variant" then
				return (VariantData :: any)[id], "Variant"
			end
			return (HeroData :: any)[id], "Hero"
		end
	end
	local equipped = player:GetAttribute("EquippedHero")
	return HeroData[if type(equipped) == "string" then equipped else ""] or HeroData[EconomyConfig.DefaultHero], nil
end

local function placeRole()
	local nameLabel = find("CharName") :: TextLabel
	local role = find("CharRole") :: TextLabel
	role.Position = UDim2.fromOffset(nameLabel.TextBounds.X + ((role:GetAttribute("Gap") :: number?) or 10), 5)
end

local function refreshCharacter()
	local def, team = currentDef()
	local matchMode = team ~= nil
	local nameLabel = find("CharName") :: TextLabel
	local role = find("CharRole") :: TextLabel
	nameLabel.Text = if def then def.name else ""
	local neutral = matchMode and player:GetAttribute("Team") == Teams.Neutral -- the test menu's third team
	if neutral then
		role.Text = if team == "Hero" then "Herói neutro" else "Variante neutra"
		role.BackgroundColor3 = T.well
	elseif team == "Hero" then
		role.Text = "Herói"
		role.BackgroundColor3 = T.hero
	elseif team == "Variant" then
		role.Text = if def and def.style then `Variante, {string.lower(def.style)}` else "Variante"
		role.BackgroundColor3 = T.variant
	else
		role.Text = "Treino livre"
		role.BackgroundColor3 = T.well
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
			nm.Position = UDim2.fromOffset(10, if matchMode then 44 else 28)
		end
	end

	local eliminated = player:GetAttribute("Eliminated") == true
	local charFrame = find("Character") :: Frame
	charFrame.Visible = not (matchMode and eliminated)
	local livesRow = find("LivesRow") :: Frame
	livesRow.Visible = team == "Hero" and not neutral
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
	-- on phones the ability slots live on the touch buttons (TouchController)
	local slots = find("Slots") :: Frame
	slots.Visible = player:GetAttribute("TouchControls") ~= true
end

local function refreshHealth()
	local fill = find("HealthFill") :: Frame
	local label = find("HealthText") :: TextLabel
	local ghost = find("HealthGhost") :: Frame
	local frac = if health.max > 0 then math.clamp(health.now / health.max, 0, 1) else 0
	local before = fill.Size.X.Scale
	fill.Size = UDim2.fromScale(frac, 1)
	label.Text = tostring(math.ceil(health.now))
	if frac < before then
		local token = os.clock()
		ghost:SetAttribute("Token", token)
		task.delay(Theme.motion.ghostDelay, function()
			if ghost:GetAttribute("Token") == token then
				Motion.to(ghost, Theme.motion.ghost, { Size = UDim2.fromScale(frac, 1) })
			end
		end)
	else
		ghost.Size = UDim2.fromScale(frac, 1)
	end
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
		local key = SLOT_KEYS[i]
		local readyAt = player:GetAttribute(`Cooldown_{key}`)
		local left = if type(readyAt) == "number" then readyAt - t else 0
		local cooling = left > 0
		if cooling and (cooldownTotal[key] == nil or left > cooldownTotal[key]) then
			cooldownTotal[key] = left
		elseif not cooling then
			cooldownTotal[key] = nil
		end
		local shade = slot:FindFirstChild("Cooldown") :: Frame
		shade.Size = UDim2.fromScale(1, if cooling then math.clamp(left / (cooldownTotal[key] or left), 0, 1) else 0)
		local cdText = slot:FindFirstChild("CooldownText") :: TextLabel
		cdText.Visible = cooling
		cdText.Text = if left >= 10 then tostring(math.ceil(left)) else string.format("%.1f", left)
		local num = slot:FindFirstChild("Num", true) :: TextLabel
		if player:GetAttribute("AtWheel") == true then
			local ability = myAbility(key)
			cooling = cooling or ability == nil or not AbilityKit.atWheel(AbilityKit.get(ability, key).kind) -- not from a car
		elseif player:GetAttribute("Lifted") == true then
			local ability = myAbility(key)
			cooling = cooling or ability == nil or not AbilityKit.onLift(AbilityKit.get(ability, key).kind)
		end
		num.TextColor3 = if cooling then C.dim else C.text
		local nm = slot:FindFirstChild("AbilityName") :: TextLabel
		nm.TextColor3 = if cooling then C.faded else C.text
	end
	local charge = player:GetAttribute("Charge")
	local frac = if type(charge) == "number" then math.clamp(charge, 0, 1) else 0
	local ult = find("Slot4") :: Frame
	(ult:FindFirstChild("Cooldown") :: Frame).Size = UDim2.fromScale(1, frac)
	-- the one idle loop on the HUD: the special's key badge breathes while it is ready
	local keyBadge = ult:FindFirstChild("KeyBadge") :: Frame
	local ready = frac >= 1
	if ready and ultPulse == nil and not Motion.reduced() then
		local scale = Motion.scaleOf(keyBadge)
		ultPulse = TweenService:Create(scale, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.15 })
		;(ultPulse :: Tween):Play()
	elseif not ready and ultPulse then
		(ultPulse :: Tween):Cancel()
		ultPulse = nil
		Motion.scaleOf(keyBadge).Scale = 1
	end
	local fill = find("ChargeFill") :: Frame
	fill.Size = UDim2.fromScale(frac, 1)
	local chargeText = find("ChargeText") :: TextLabel
	chargeText.Text = `{math.floor(frac * 100)}%`

	-- how hot the eyes are (laser heroes), or how full the bar of "Sangue quente" is: the same row, nobody has both
	local heatRow = find("HeatRow") :: Frame
	local body = player.Character
	local heat = body and body:GetAttribute("Heat")
	local momentum = body and body:GetAttribute("Momentum")
	local line = body and body:GetAttribute("WebLeft") -- how much the line on somebody still holds
	local senseAt = body and body:GetAttribute("SenseAt") -- Web-Man: when the next blow misses him by itself
	heatRow.Visible = (type(heat) == "number" or type(momentum) == "number" or type(line) == "number" or type(senseAt) == "number") and player:GetAttribute("InMatch") == true
	local heatMark = find("HeatMark") :: Frame
	heatMark.Visible = type(heat) == "number"
	if heatRow.Visible and type(line) == "number" then
		local bar, name, share = find("HeatFill") :: Frame, find("HeatLabel") :: TextLabel, find("HeatText") :: TextLabel
		local worn = line <= 0.3
		bar.Size = UDim2.fromScale(math.clamp(line, 0, 1), 1)
		bar.BackgroundColor3 = if worn then T.variantText else T.hero
		name.Text = if (body :: Model):GetAttribute("Web") == "back" then "Agarrado nele" else "Linha"
		name.TextColor3 = if worn then C.redText else C.text
		share.TextColor3 = C.text
		share.Text = `{math.floor(line * 100 + 0.5)}%`
	elseif heatRow.Visible and type(senseAt) == "number" then
		local left = math.max(senseAt - t, 0)
		local bar, name, share = find("HeatFill") :: Frame, find("HeatLabel") :: TextLabel, find("HeatText") :: TextLabel
		bar.Size = UDim2.fromScale(1 - math.clamp(left / Passives.SENSE.reflex, 0, 1), 1)
		bar.BackgroundColor3 = if left <= 0 then C.text else T.hero
		name.Text = if left <= 0 then "Reflexo pronto" else "Reflexo"
		name.TextColor3 = C.text
		share.TextColor3 = C.text
		share.Text = if left <= 0 then "" else `{math.ceil(left)} s`
	elseif heatRow.Visible and type(heat) ~= "number" then
		local full = (momentum :: number) >= 0.999
		local bar, name, share = find("HeatFill") :: Frame, find("HeatLabel") :: TextLabel, find("HeatText") :: TextLabel
		bar.Size = UDim2.fromScale(math.clamp(momentum :: number, 0, 1), 1)
		bar.BackgroundColor3 = if full then C.text else T.hero
		name.Text = if full then "Golpe forte pronto" else "Impulso"
		name.TextColor3 = C.text
		share.TextColor3 = C.text
		share.Text = `{math.floor((momentum :: number) * 100 + 0.5)}%`
	elseif heatRow.Visible then
		local over = ((body :: Model):GetAttribute("OverheatUntil") or 0) > t
		local hot = over or heat >= CombatConfig.Heat.warnAt
		local heatFill = find("HeatFill") :: Frame
		heatFill.Size = UDim2.fromScale(math.clamp(heat, 0, 1), 1)
		heatFill.BackgroundColor3 = if hot then T.variantText else T.variant
		local heatLabel = find("HeatLabel") :: TextLabel
		heatLabel.Text = if over then "Superaquecido" else "Calor dos olhos"
		heatLabel.TextColor3 = if hot then C.redText else C.text
		local heatText = find("HeatText") :: TextLabel
		heatText.Text = `{math.floor(heat * 100 + 0.5)}%`
		heatText.TextColor3 = T.variantText
	end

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

local function refreshCounts()
	for _, side in { "Heroes", "Variants" } do
		local value = find(`{side}Value`) :: TextLabel
		local alive = tonumber(state:GetAttribute(`{side}Alive`)) or 0
		if value.Text ~= tostring(alive) then
			value.Text = tostring(alive)
			local scale = Motion.scaleOf(value)
			scale.Scale = 1.3
			Motion.to(scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Quint)
		end
		local total = find(`{side}Total`) :: TextLabel
		total.Text = `de {tonumber(state:GetAttribute(`{side}Total`)) or 0}`
	end
end

local function refreshCredits()
	local credits = player:GetAttribute("Credits")
	local elCreditsValue = find("CreditsValue") :: TextLabel
	if type(credits) ~= "number" then
		elCreditsValue.Text = "..."
		return
	end
	stopCount()
	local from = shownCredits or credits
	shownCredits = credits
	-- the number rolls to its new value (the server already decided it)
	stopCount = Motion.count(from, credits, Theme.motion.count, function(v: number)
		elCreditsValue.Text = Format.number(math.round(v))
	end)
end

local function refreshStatus()
	local phase = state:GetAttribute("Phase")
	local statusText = (state:GetAttribute("StatusText") :: string?) or ""
	local endsAt = state:GetAttribute("PhaseEndsAt")
	local t = now()
	local hint = find("StatusHint") :: TextLabel
	local label = find("StatusLabel") :: TextLabel
	local count = find("StatusCount") :: TextLabel
	local fill = find("StatusFill") :: Frame

	local clock = if type(endsAt) == "number" and endsAt > 0 then Format.clock(endsAt - t) else "--:--"
	local progress = 0
	if type(endsAt) == "number" and endsAt > phaseStartedAt then
		progress = math.clamp((t - phaseStartedAt) / (endsAt - phaseStartedAt), 0, 1)
	end
	hint.Text = `A partida sai com {MatchConfig.MinPlayers} jogadores`
	if phase == "Draft" then
		label.Text = "Embarque: o trem está na plataforma"
		hint.Text = statusText
		count.Text = clock
		fill.Size = UDim2.fromScale(progress, 1)
	elseif phase == "Match" then
		label.Text = "Partida na cidade"
		hint.Text = `{state:GetAttribute("HeroesAlive") or 0} heróis contra {state:GetAttribute("VariantsAlive") or 0} variantes`
		count.Text = clock
		fill.Size = UDim2.fromScale(progress, 1)
	elseif phase == "Result" then
		label.Text = statusText
		hint.Text = "O trem volta em instantes"
		count.Text = clock
		fill.Size = UDim2.fromScale(progress, 1)
	else
		-- "Esperando mais gente (1/2)" -> label + "1/2" and a bar of players
		local a, b = string.match(statusText, "%((%d+)/(%d+)%)")
		local plain = string.gsub(statusText, "%s*%(%d+/%d+%)", "")
		label.Text = if plain ~= "" then plain else "Próximo trem em instantes"
		if a and b then
			count.Text = `{a} / {b}`
			local goal = UDim2.fromScale(math.clamp(tonumber(a) :: number / math.max(1, tonumber(b) :: number), 0, 1), 1)
			if fill.Size ~= goal then
				Motion.to(fill, 0.3, { Size = goal })
			end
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
		local left = if phase == "Match" then math.min(endsAt - t, MatchConfig.MatchSeconds) else endsAt - t -- still during the arrival
		timer.Text = Format.clock(left)
		timer.TextColor3 = if phase == "Match" and left <= 60 then C.redText else C.amber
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
	elPhaseLabel.Text = name or "Partida"
	refreshStatus()
end

-- Layout: lobby vs match -----------------------------------------------------------------------

local function atWheel(): boolean
	return player:GetAttribute("AtWheel") == true
end

-- Riding along on a flying hero's car.
local function lifted(): boolean
	return player:GetAttribute("Lifted") == true
end

local function refreshMode()
	local match = inMatch()
	local liftHints = find("LiftHints") :: Frame
	liftHints.Visible = lifted()
	local walkHints = find("WalkHints") :: Frame
	local driveHints = find("DriveHints") :: Frame
	walkHints.Visible = not atWheel() and not lifted()
	driveHints.Visible = atWheel()
	local carHint = find("CarHint") :: TextLabel
	local def = HeroData[player:GetAttribute("CharacterId") or ""]
	-- who cannot lift cars only gets into them
	local carRow = carHint.Parent :: Frame
	carRow.Visible = not (def and def.car == "drive")
	-- at the wheel: the rows of what this character can still do there
	for name, key in { ShootHint = "Q", RoofHint = "R" } do
		local ability = myAbility(key)
		local label = find(name) :: TextLabel
		local hintRow = label.Parent :: Frame
		hintRow.Visible = ability ~= nil and AbilityKit.atWheel(AbilityKit.get(ability, key).kind)
	end
	for name, key in { LiftShootHint = "Q", LiftBeamHint = "E", LiftJumpHint = "R" } do
		local ability = myAbility(key)
		local label = find(name) :: TextLabel
		local hintRow = label.Parent :: Frame
		hintRow.Visible = ability ~= nil and AbilityKit.onLift(AbilityKit.get(ability, key).kind)
	end
	local hasLast = (find("LastMatchText") :: TextLabel).Text ~= ""
	for name, visible in {
		LobbyStatus = not match,
		Nav = not match,
		LastMatch = not match and hasLast,
		MatchTop = match,
		DrivePlate = match and atWheel(),
		Minimap = match and player:GetAttribute("TouchControls") ~= true,
		Controls = match and UserInputService.KeyboardEnabled and player:GetAttribute("TouchControls") ~= true,
	} do
		local frame = find(name) :: GuiObject
		frame.Visible = visible
	end
	refreshCharacter()
end

-- Last match -------------------------------------------------------------------------------------

-- The lobby's plate about the match that just ended (the full result screen: ResultController).
local function showLastMatch(payload: any)
	local winner, mine = payload.winner, nil
	if type(payload.players) == "table" then
		for _, r in payload.players do
			if type(r) == "table" and r.uid == player.UserId then
				mine = tonumber(r.earned) or 0
			end
		end
	end
	local lastTeam = find("LastMatch"):FindFirstChild("Team", true) :: Frame?
	if lastTeam then
		lastTeam.BackgroundColor3 = if winner == "Variant" then T.variant else T.hero
	end
	local elLastMatchText = find("LastMatchText") :: TextLabel
	elLastMatchText.Text = if winner == "Hero" then "Heróis venceram" elseif winner == "Variant" then "Variantes venceram" else "Sem vencedor"
	local elLastMatchSub = find("LastMatchSub") :: TextLabel
	elLastMatchSub.Text = if mine then `Você ganhou +{Format.number(mine)} créditos` else "Você assistiu desta vez"
	refreshMode()
end

-- Server events --------------------------------------------------------------------------------

local onMatchEvent: (kind: string, payload: any) -> ()
onMatchEvent = function(kind: string, payload: any)
	if type(payload) ~= "table" then
		return
	end
	if kind == "Phase" then
		local phase = payload.phase
		if phase == "Match" then
			-- after the arrival of the variants, not under it
			local starts = tonumber(payload.starts) or 0
			if starts > now() + 0.05 then
				local again = table.clone(payload)
				again.starts = 0
				task.delay(starts - now(), function()
					if state:GetAttribute("Phase") == "Match" and state:GetAttribute("PhaseEndsAt") == payload.endsAt then
						onMatchEvent(kind, again)
					end
				end)
				return
			end
			local team = player:GetAttribute("Team")
			if team == "Variant" then
				showBanner("Destrua a cidade", "Resista até o fim do tempo.", T.variant, 3)
			elseif team == "Hero" then
				showBanner("Proteja a cidade", "Derrube todas as variantes antes do fim do tempo.", T.hero, 3)
			elseif team == Teams.Neutral then
				showBanner("Time neutro", "Os bots ignoram você.", nil, 3)
			else
				showBanner("Partida em andamento", "Acompanhe pelo telão do saguão.", nil, 3)
			end
		end
	elseif kind == "Draft" then
		local team = player:GetAttribute("Team")
		if team == "Hero" then
			showBanner(`Herói: {player:GetAttribute("CharacterName") or "sorteado"}`, "Embarque no trem.", T.hero, 4)
		elseif team ~= "Variant" then
			showBanner("Partida completa", "Você assiste a esta rodada.", nil, 3)
		end
	elseif kind == "Result" then
		showLastMatch(payload)
	end
end

local function onNotify(kind: string, text: string)
	if type(text) ~= "string" then
		return
	end
	if kind == "Warning" then
		showWarning(text)
	elseif kind == "Elimination" then
		showToast(text, T.variant)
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
	for _, name in { "ToastTemplate", "Banner", "Warning" } do
		local el = find(name) :: GuiObject
		el.Visible = false
	end
	local elWarningClose = find("WarningClose") :: TextButton
	elWarningClose.Activated:Connect(function()
		warningToken += 1
		local elWarning = find("Warning") :: Frame
		elWarning.Visible = false
	end)
	for _, name in { "ShopButton", "InventoryButton", "SettingsButton" } do
		local b = find(name) :: TextButton
		b.BackgroundTransparency = 0
		Motion.button(b, nil, { idle = T.enamel, hover = T.enamelHi })
	end
	Motion.button(find("WarningClose") :: TextButton, nil, { idle = T.well, hover = T.enamelHi })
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
	for _, name in { "InMatch", "Team", "Eliminated", "AtWheel", "Lifted", "CharacterId" } do
		player:GetAttributeChangedSignal(name):Connect(refreshMode)
	end
	for _, name in { "Lives", "CharacterName", "CharacterId", "EquippedHero" } do
		player:GetAttributeChangedSignal(name):Connect(refreshCharacter)
	end
	player:GetAttributeChangedSignal("TouchControls"):Connect(function()
		if prompted and player:GetAttribute("TouchControls") then
			HudController.prompt(nil, nil)
		end
		fit()
		touchLayout()
		refreshMode()
	end)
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
		controls.Visible = inMatch() and UserInputService.KeyboardEnabled and player:GetAttribute("TouchControls") ~= true
	end)

	phaseStartedAt = now()
	fit()
	touchLayout()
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

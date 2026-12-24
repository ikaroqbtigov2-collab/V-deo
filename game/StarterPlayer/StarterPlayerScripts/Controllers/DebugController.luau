--!strict
-- The test menu, client side. Asks the server once (Debug "Sync"); only who may use it gets an answer
-- (DebugState; in the beta that is everyone), and only then the menu (ReplicatedStorage.AdminMenu, builders/adminmenu.luau) is put on the
-- screen. It only shows what the server says and sends requests; DebugService decides.
-- Opens with the "Teste" button or F2. What cannot be undone, or ends the match for others, asks for a second press.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local Theme = require(Shared:WaitForChild("Ui"):WaitForChild("Theme"))
local Motion = require(Shared:WaitForChild("Ui"):WaitForChild("Motion"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local SkinData = require(Shared:WaitForChild("Config"):WaitForChild("SkinData"))
local HeroData = require(Shared:WaitForChild("Config"):WaitForChild("HeroData")) :: any
local VariantData = require(Shared:WaitForChild("Config"):WaitForChild("VariantData")) :: any
local SoundData = require(Shared:WaitForChild("Config"):WaitForChild("SoundData"))
local SoundKit = require(Shared:WaitForChild("Audio"):WaitForChild("SoundKit"))
local TrainTimeline = require(Shared:WaitForChild("Lobby"):WaitForChild("TrainTimeline"))
local Kit = require(Shared:WaitForChild("Ui"):WaitForChild("Kit"))
local Cover = require(Shared:WaitForChild("Ui"):WaitForChild("Cover"))
local MovementController = require(script.Parent:WaitForChild("MovementController"))
local AnimationController = require(script.Parent:WaitForChild("AnimationController"))
local EmoteController = require(script.Parent:WaitForChild("EmoteController"))
local HudController = require(script.Parent:WaitForChild("HudController"))
local TrainController = require(script.Parent:WaitForChild("TrainController"))
local EntranceController = require(script.Parent:WaitForChild("EntranceController"))
local DrawController = require(script.Parent:WaitForChild("DrawController"))
local ResultController = require(script.Parent:WaitForChild("ResultController"))
local TipsController = require(script.Parent:WaitForChild("TipsController"))
local WarCamController = require(script.Parent:WaitForChild("WarCamController"))

local player = Players.LocalPlayer
local C = Theme.color
local KEY = Enum.KeyCode.F2
local home = UDim2.new(1, -12, 0, 12)

local DebugController = {}

export type State = {
	phase: string,
	playing: boolean,
	endless: boolean,
	team: string?,
	id: string?,
	bots: { Hero: number, Variant: number },
	botList: { { name: string, id: string, skin: string } }, -- oldest first; skin "" = the usual look
	admin: boolean, -- has the skins marked `admin` (AdminRules.hasSkins): the menu also offers them for bots
	botMode: string,
	neutral: boolean, -- plays (or will play) in the neutral team
	botsImmortal: boolean,
	eliminated: boolean,
	credits: number,
	shopFree: boolean,
	strong: boolean,
	immortal: boolean,
	free: boolean,
	time: string?,
}

local gui: ScreenGui? = nil
local heard = 1 -- which sound the "Som" section is at
local trial: SoundKit.Loop? = nil
local trialToken = 0
local TRIAL_SECONDS = 6
local parts: { [string]: any } = {}
local buttons: { TextButton } = {}
local state: State? = nil
local picked = { team = "Hero", id = "" } -- who to be in the next match
local answerToken = 0
local botSkins: { [string]: string } = {} -- character id -> what the next bot of it wears
local pickedBot = "" -- the one in the match whose skin is being changed
local armed: { [string]: number } = {} -- buttons waiting for the second press, until when
local ARM_SECONDS = 3
local TWICE = { Stop = "Encerrar para todos", StartOver = "Zerar créditos e compras" }
local FAR, LOAD_SECONDS = 500, 6

-- A scene far from here: that part of the map is loaded first, behind a black screen.
local function there(place: Vector3, run: () -> string?)
	local function go()
		local problem = run()
		if problem then
			HudController.notice(problem)
		end
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if Cover.on() then
		return -- another scene is on the screen
	elseif root and (root.Position - place).Magnitude < FAR then
		go()
		return
	end
	local black = Kit.screen("SceneLoading", 58)
	local f = Kit.box(black, "Black", 0, 0, 0, 0, Color3.fromRGB(5, 7, 6))
	Kit.bleed(f)
	local text = Kit.text(f, "Text", "Carregando a cena", 0, 0, 0, 0, { align = Enum.TextXAlignment.Center })
	text.Size = UDim2.fromScale(1, 1)
	Cover.set("loading", true)
	pcall(function()
		(player :: any):RequestStreamAroundAsync(place, LOAD_SECONDS)
	end)
	Cover.set("loading", false)
	go()
	task.wait(0.1) -- the scene's own black is up by now
	black:Destroy()
end

local function train(which: string): () -> ()
	return function()
		there(TrainTimeline.LOBBY_ORIGIN.Position, function()
			return TrainController.preview(which)
		end)
	end
end

-- The full scenes, played here for this player only.
local SCREENS: { [string]: () -> () } = {
	SeeEntrance = function()
		there(EntranceController.SITE.Position, function()
			EntranceController.preview()
			return nil
		end)
	end,
	SeeTrain = train("Arrive"),
	SeeBoarding = train("Board"),
	SeeTrainLeave = train("Leave"),
	SeeWheel = EmoteController.open,
	SeeDraw = function()
		DrawController.play(({ "Tyrant", "Butcher", "Comet", "Ember" })[math.random(1, 4)])
	end,
	SeeResult = ResultController.preview,
	SeeTips = TipsController.again,
}
local TOGGLES = { "Neutral", "Immortal", "Free", "Strong", "Endless", "BotsImmortal", "ShopFree" }

-- What the big button does in this state: go in alone, go into the running match, or leave it (pure; tested).
function DebugController.door(s: State): (string, string)
	if s.phase == "Intermission" then
		return "Start", "Entrar sozinho na partida"
	elseif s.playing and not s.eliminated then
		return "Leave", "Sair da partida"
	end
	return "Join", "Entrar na partida"
end

local function ask(action: string, a: any?, b: any?, c: any?)
	Net.get("Debug"):FireServer(action, a, b, c)
end

local function plural(n: number, one: string, many: string): string
	return `{n} {if n == 1 then one else many}`
end

-- The skins a character has, as the menu goes round them: the usual look first (pure; tested).
-- The administrator's skins only come up for them; the server checks it again.
function DebugController.nextSkin(id: string, now: string, admin: boolean?): string
	local list = { "" }
	for _, skin in SkinData.List do
		if skin.owner == id and (admin or not skin.admin) then
			table.insert(list, skin.id)
		end
	end
	return list[(table.find(list, now) or 1) % #list + 1]
end

function DebugController.skinName(skin: string?): string
	local def = if skin then SkinData.ById[skin] else nil
	return if def then def.name else "Padrão"
end

-- Which bot of the match is picked (the newest, if that one left), and its place in the list (pure; tested).
function DebugController.botAt(s: State, name: string): (any, number)
	for i, bot in s.botList do
		if bot.name == name then
			return bot, i
		end
	end
	return s.botList[#s.botList], #s.botList
end

-- What the menu says, from a state (pure; tested).
function DebugController.lines(s: State): (string, string)
	local status = if s.playing
		then (if s.endless then "Na partida de teste, sem fim" else "Na partida, com as regras valendo")
		elseif s.phase == "Intermission" then "No lobby"
		elseif s.phase == "Result" then "Partida terminando"
		else "Partida em andamento sem você"
	local total = s.bots.Hero + s.bots.Variant
	local count = if total == 0
		then "Nenhum bot na partida"
		else `{plural(total, "bot", "bots")}: {plural(s.bots.Hero, "herói", "heróis")} e {plural(s.bots.Variant, "variante", "variantes")}`
	return status, count
end

-- Is this button the current choice?
local function chosen(b: TextButton): boolean
	local s = state
	if s == nil then
		return false
	end
	if b:GetAttribute("Role") == "Me" then
		local id = if s.playing then s.id else picked.id
		return b:GetAttribute("Id") == id
	end
	local group, value = string.match(b.Name, "^(%a+)_(%a+)$")
	if group == "Mode" then
		return value == s.botMode
	elseif group == "Time" then
		return value == s.time
	elseif group == "Anim" then
		return value == AnimationController.group
	elseif group == "Speed" then
		return value == AnimationController.speed
	end
	return b.Name == "Door" and DebugController.door(s) ~= "Leave"
end

local function colorsOf(b: TextButton): Motion.Colors
	if chosen(b) then
		return { idle = C.amber, hover = C.amberHi }
	end
	return { idle = if b.Name == "Open" then C.enamel else C.well, hover = C.enamelHi }
end

-- The "Som" section: plays one sound of SoundData, here and for this player only.
local function hear(move: number)
	local n = #SoundData.Order
	heard = (heard - 1 + move) % n + 1
	local name = SoundData.Order[heard]
	trialToken += 1
	local token = trialToken
	if trial then
		SoundKit.finish(trial, 0.15)
		trial = nil
	end
	local where = SoundKit.ear() + Vector3.new(0, 0, -4)
	if SoundData.List[name].loop then
		local l = SoundKit.loop(name)
		SoundKit.place(l, where)
		SoundKit.fade(l, 1, 0.2)
		trial = l
		task.delay(TRIAL_SECONDS, function()
			if token == trialToken and trial then
				SoundKit.finish(trial, 0.6)
				trial = nil
			end
		end)
	else
		SoundKit.play(name, where)
	end
end

local function render()
	local s = state
	if s == nil or gui == nil then
		return
	end
	local status, count = DebugController.lines(s)
	local _, door = DebugController.door(s)
	parts.Status.Text = status
	parts.Door.Label.Text = door
	parts.Balance.Text = `Você tem {Format.number(s.credits)} créditos. Fica salvo no seu perfil.`
	parts.BotCount.Text = count
	local bot = DebugController.botAt(s, pickedBot)
	local who: any = if bot then HeroData[bot.id] or VariantData[bot.id] else nil
	parts.BotPicked.Text = if bot and who then `{bot.name}, {who.name}. Skin: {DebugController.skinName(bot.skin)}` else "Coloque um bot para trocar a skin dele aqui"
	parts.SoundName.Text = `{heard} de {#SoundData.Order}: {SoundData.List[SoundData.Order[heard]].label}`
	parts.AnimName.Text, parts.AnimWho.Label.Text = AnimationController.lines()
	for name, text in TWICE do
		parts[name].Label.Text = if (armed[name] or 0) > os.clock() then "Toque de novo para confirmar" else text
	end
	for _, name in TOGGLES do
		local on = (s :: any)[string.lower(string.sub(name, 1, 1)) .. string.sub(name, 2)]
		parts[name].Value.Text = if on then "Ligado" else "Desligado"
		parts[name].Value.TextColor3 = if on then C.amber else C.muted
	end
	for _, b in buttons do
		b.BackgroundColor3 = colorsOf(b).idle
		local label = b:FindFirstChild("Label") :: TextLabel?
		if label and b:GetAttribute("Role") == "Skin" then
			label.Text = `Skin: {DebugController.skinName(botSkins[b:GetAttribute("Id") :: string])}`
		end
		if label then
			label.TextColor3 = if chosen(b) then C.ink else C.cream
		end
	end
end

local function answer(text: string, ok: boolean)
	if text == "" then
		return
	end
	answerToken += 1
	local token = answerToken
	parts.Answer.Text = text
	parts.Answer.TextColor3 = if ok then C.cream else C.variantText
	task.delay(5, function()
		if token == answerToken then
			parts.Answer.Text = ""
		end
	end)
end

local function fit()
	local camera = Workspace.CurrentCamera
	if camera == nil or gui == nil then
		return
	end
	local size = camera.ViewportSize
	-- shorter screens get a shorter panel (it scrolls) before they get a smaller one
	local touch = player:GetAttribute("TouchControls") == true
	local scale = math.clamp(size.Y / 720, if touch then 1 else 0.85, 1.3) -- fingers need the full size
	scale = math.min(scale, (size.X - 24) / 400) -- a phone standing is narrower than the panel
	local top = if size.X < size.Y then 60 else 12 -- there it would lie under Roblox's own buttons
	home = UDim2.new(1, -12, 0, top)
	parts.Panel.Fit.Scale = scale
	parts.Panel.Size = UDim2.fromOffset(400, math.min(690, (size.Y - top - 12) / scale))
	if parts.Panel:GetAttribute("Closing") == nil then
		parts.Panel.Position = home
	end
	-- a phone has the stick in the bottom left corner: the button goes to the middle
	parts.Open.AnchorPoint = Vector2.new(if touch then 0.5 else 0, 1)
	parts.Open.Position = if touch then UDim2.new(0.5, 0, 1, -6) else UDim2.new(0, 20, 1, -20)
	parts.Open.Size = UDim2.fromOffset(if touch then 72 else 112, 44)
	parts.Open.Visible = player:GetAttribute("AtWheel") ~= true -- the car's dial sits there
	parts.Open.Label.Text = if touch then "Teste" else "Teste (F2)"
end

local closing = 0
function DebugController.toggle()
	if gui == nil then
		return
	end
	closing += 1
	local panel = parts.Panel :: Frame
	if panel.Visible and not panel:GetAttribute("Closing") then
		local token = closing
		AnimationController.show(false)
		panel:SetAttribute("Closing", true)
		Motion.close(panel, home, function()
			if token == closing then
				panel.Visible = false
				panel:SetAttribute("Closing", nil)
			end
		end)
		return
	end
	panel:SetAttribute("Closing", nil)
	fit()
	render()
	panel.Visible = true
	MovementController.setLocked(false) -- the mouse is needed now
	Motion.open(panel, home)
	AnimationController.show(true)
	ask("Sync")
end

local function press(b: TextButton)
	local s = state
	if s == nil then
		return
	end
	local role, team, id = b:GetAttribute("Role"), b:GetAttribute("Team"), b:GetAttribute("Id")
	if role == "Me" then
		picked = { team = team :: any, id = id :: any }
		if s.playing then
			ask("Character", team, id)
		else
			render()
		end
		return
	elseif role == "Bot" then
		pickedBot = "" -- the newest
		ask("AddBot", team, id, botSkins[id :: string] or "")
		return
	elseif role == "Skin" then
		botSkins[id :: string] = DebugController.nextSkin(id :: string, botSkins[id :: string] or "", s.admin)
		render()
		return
	end
	local group, value = string.match(b.Name, "^(%a+)_(%a+)$")
	if group == "Mode" then
		ask("BotMode", value)
	elseif group == "Time" then
		ask("Time", value)
	elseif group == "Anim" then
		AnimationController.pickGroup(value :: string)
		render()
	elseif group == "Speed" then
		AnimationController.speed = value :: string
		render()
	elseif b.Name == "AnimBack" or b.Name == "AnimPlay" or b.Name == "AnimNext" then
		AnimationController.move(if b.Name == "AnimBack" then -1 elseif b.Name == "AnimNext" then 1 else 0)
		render()
	elseif b.Name == "AnimWho" then
		AnimationController.nextBody()
		render()
	elseif b:GetAttribute("Amount") then
		ask("Give", b:GetAttribute("Amount"))
	elseif b.Name == "Door" then
		local action = DebugController.door(s)
		if action == "Start" then
			ask("Start", picked.team, picked.id)
		elseif action == "Join" then
			ask("Join", picked.team, picked.id)
		else
			ask("Leave")
		end
	elseif TWICE[b.Name] then
		if (armed[b.Name] or 0) > os.clock() then
			armed[b.Name] = nil
			if b.Name == "Stop" then
				ask("Stop")
			else
				ask("StartOver")
			end
		else
			armed[b.Name] = os.clock() + ARM_SECONDS
			task.delay(ARM_SECONDS + 0.05, render)
		end
		render()
	elseif b.Name == "SoundBack" or b.Name == "SoundPlay" or b.Name == "SoundNext" then
		hear(if b.Name == "SoundBack" then -1 elseif b.Name == "SoundNext" then 1 else 0)
		render()
	elseif SCREENS[b.Name] then
		DebugController.toggle() -- it would sit on top of the picture
		SCREENS[b.Name]()
	elseif b.Name == "StartNow" then
		ask("StartNow")
	elseif b.Name == "Respawn" then
		ask("Respawn")
	elseif b.Name == "GoTo" then
		ask("GoTo")
	elseif b.Name == "Unlock" then
		ask("Unlock")
	elseif b.Name == "ShopFree" then
		ask("ShopFree", not s.shopFree)
	elseif b.Name == "Neutral" then
		ask("Neutral", not s.neutral)
	elseif b.Name == "BotWar" then
		DebugController.toggle()
		ask("BotWar", true, if s.playing then s.team else picked.team, if s.playing then s.id else picked.id)
	elseif b.Name == "Strong" then
		ask("Strong", not s.strong)
	elseif b.Name == "BotsImmortal" then
		ask("BotsImmortal", not s.botsImmortal)
	elseif b.Name == "Demolish" then
		ask("Demolish")
	elseif b.Name == "Ignite" then
		ask("Ignite")
	elseif b.Name == "Civilian" then
		ask("Civilian")
	elseif b.Name == "Gather" then
		ask("Gather")
	elseif b.Name == "BotOther" then
		local _, i = DebugController.botAt(s, pickedBot)
		if i > 0 then
			pickedBot = s.botList[(i - 2) % #s.botList + 1].name
		end
		render()
	elseif b.Name == "BotDress" then
		local bot = DebugController.botAt(s, pickedBot)
		if bot then
			pickedBot = bot.name
			ask("BotSkin", bot.name, DebugController.nextSkin(bot.id, bot.skin, s.admin))
		end
	elseif b.Name == "RemoveOne" then
		ask("RemoveBots", 1)
	elseif b.Name == "RemoveAll" then
		ask("RemoveBots", 99)
	elseif group == "Bring" then
		ask("Car", value)
	elseif b.Name == "Immortal" then
		ask("Immortal", not s.immortal)
	elseif b.Name == "Free" then
		ask("Free", not s.free)
	elseif b.Name == "Endless" then
		ask("Endless", not s.endless)
	elseif b.Name == "Heal" then
		ask("Heal")
	elseif b.Name == "Repair" then
		ask("RepairCity")
	end
end

-- The server has answered: this player may use the menu.
local function build()
	local made = ReplicatedStorage:WaitForChild("AdminMenu"):Clone() :: ScreenGui
	gui = made
	for _, d in made:GetDescendants() do
		if d:IsA("GuiObject") and parts[d.Name] == nil and d.Name ~= "Label" and d.Name ~= "Value" then
			parts[d.Name] = d
		end
		if d:IsA("TextButton") then
			table.insert(buttons, d)
			Motion.button(d, nil, function()
				return colorsOf(d)
			end)
			if d.Name == "Open" or d.Name == "Close" then
				d.Activated:Connect(DebugController.toggle)
			else
				d.Activated:Connect(function()
					press(d)
				end)
			end
			if picked.id == "" and d:GetAttribute("Role") == "Me" then
				picked = { team = d:GetAttribute("Team") :: any, id = d:GetAttribute("Id") :: any }
			end
		end
	end
	made.Parent = player:WaitForChild("PlayerGui")
	AnimationController.mount(parts.AnimView)
	fit()
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	player:GetAttributeChangedSignal("TouchControls"):Connect(fit)
	player:GetAttributeChangedSignal("AtWheel"):Connect(fit)
	player:GetAttributeChangedSignal("Credits"):Connect(function() -- spent in the shop, earned in a match
		if state then
			state.credits = player:GetAttribute("Credits") or 0
			render()
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if input.KeyCode == KEY and not processed then
			if WarCamController.on() then
				WarCamController.leave() -- the menu is under the picture
				return
			end
			DebugController.toggle()
		end
	end)
end

-- An answer from the server (DebugState).
function DebugController.show(snapshot: any, text: any, ok: any)
	if type(snapshot) ~= "table" then
		return
	end
	state = snapshot
	if gui == nil then
		build()
	end
	render()
	answer(if type(text) == "string" then text else "", ok == true)
end

function DebugController.start()
	Net.get("DebugState").OnClientEvent:Connect(DebugController.show)
	ask("Sync")
end

return DebugController

--!strict
-- The Emotes tab of the shop and the inventory (ShopController calls it). The figure stands still in the
-- emote's best moment; "Ver a dança" makes it dance, with the music, until told to stop.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared:WaitForChild("Config"):WaitForChild("EconomyConfig"))
local EmoteData = require(Shared:WaitForChild("Config"):WaitForChild("EmoteData"))
local HeroData = require(Shared:WaitForChild("Config"):WaitForChild("HeroData"))
local EmotePose = require(Shared:WaitForChild("Combat"):WaitForChild("EmotePose"))
local EmoteSound = require(Shared:WaitForChild("Lobby"):WaitForChild("EmoteSound"))
local RigPreview = require(Shared:WaitForChild("Lobby"):WaitForChild("RigPreview"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Theme = require(Shared:WaitForChild("Ui"):WaitForChild("Theme"))
local Motion = require(Shared:WaitForChild("Ui"):WaitForChild("Motion"))

local SettingsController = require(script.Parent:WaitForChild("SettingsController"))

local ShopEmotes = {}

export type State = {
	credits: number,
	free: boolean,
	owned: { [string]: boolean },
	wheel: { string },
	onlyOwned: boolean,
	hero: string,
	send: (action: string, kind: string, id: string) -> (),
	buy: (def: EmoteData.EmoteDef) -> (),
}

local T = Theme.color
local gui: ScreenGui? = nil
local state: State? = nil
local selected: string? = nil
local figure: RigPreview.Posed? = nil
local yaw = RigPreview.YAW
local figureOf = "" -- emote and hero the figure was made for
local action: (() -> ())? = nil
local playing: { conn: RBXScriptConnection, sound: Sound? }? = nil

local function part(name: string): any
	local found = (gui :: ScreenGui):FindFirstChild(name, true)
	assert(found, `Shop element missing: {name}`)
	return found
end

-- The body emotes are shown on: the hero the player uses.
function ShopEmotes.body(hero: any): any
	return (HeroData :: any)[hero] or (HeroData :: any)[EconomyConfig.DefaultHero]
end

local function stop()
	local p = playing
	playing = nil
	if p then
		p.conn:Disconnect()
		if p.sound then
			p.sound:Destroy()
		end
	end
	local def = if selected then EmoteData.ById[selected] else nil
	if gui then
		(part("EmotePlay"):FindFirstChild("Label") :: TextLabel).Text = "Ver a dança"
	end
	if def and figure then
		figure.set(EmotePose.at(def.clip, def.still))
	end
end

-- A finger turns the figure, dancing or not.
function ShopEmotes.turn(by: number)
	local def = if selected then EmoteData.ById[selected] else nil
	if figure and def then
		yaw += by
		figure.turn(yaw)
		if playing == nil then
			figure.set(EmotePose.at(def.clip, def.still))
		end
	end
end

function ShopEmotes.toggle()
	local def = if selected then EmoteData.ById[selected] else nil
	local body = figure
	if playing then
		stop()
		return
	elseif def == nil or body == nil then
		return
	end
	local began = os.clock()
	local sound = EmoteSound.new(def, Players.LocalPlayer:WaitForChild("PlayerGui"))
	playing = {
		sound = sound,
		conn = RunService.RenderStepped:Connect(function()
			local elapsed = os.clock() - began
			body.set(EmotePose.at(def.clip, elapsed))
			if sound then
				EmoteSound.follow(sound, def, elapsed, SettingsController.get("musicVolume"))
			end
		end),
	};
	(part("EmotePlay"):FindFirstChild("Label") :: TextLabel).Text = "Parar"
end

function ShopEmotes.act()
	if action then
		action()
	end
end

function ShopEmotes.hide(own: ScreenGui)
	gui = own
	stop();
	(part("EmoteAside") :: Frame).Visible = false
end

local function statusOf(s: State, def: EmoteData.EmoteDef): (string, Color3)
	if table.find(s.wheel, def.id) then
		return "Na roleta", T.cream
	elseif s.owned[def.id] or def.price <= 0 then
		return if def.price <= 0 then "Grátis" else "Comprado", T.cream
	end
	if s.free then
		return "De graça", T.amber
	end
	return `{Format.number(def.price)} créditos`, if s.credits >= def.price then T.amber else T.muted
end

local function renderAction(s: State, def: EmoteData.EmoteDef)
	local button = part("EmoteAction") :: TextButton
	local label = button:FindFirstChild("Label") :: TextLabel
	local primary, enabled = true, true
	if s.owned[def.id] then
		if table.find(s.wheel, def.id) then
			label.Text, primary = "Tirar da roleta", false
			action = function()
				s.send("Equip", "EmoteOff", def.id)
			end
		else
			label.Text = "Pôr na roleta"
			action = function()
				s.send("Equip", "Emote", def.id)
			end
		end
	else
		local short = if s.free then 0 else def.price - s.credits
		enabled = short <= 0
		label.Text = if s.free then "Pegar de graça" elseif enabled then `Comprar por {Format.number(def.price)}` else `Faltam {Format.number(short)} créditos`
		primary = enabled
		action = if enabled then function()
			s.buy(def)
		end else nil
	end
	button.Active = enabled
	button.BackgroundColor3 = if primary then T.amber else T.enamel
	button:SetAttribute("Kind", if primary then "primary" else "plain")
	label.TextColor3 = if primary then T.ink elseif enabled then T.cream else T.muted
end

function ShopEmotes.render(own: ScreenGui, s: State)
	gui, state = own, s
	local list: { EmoteData.EmoteDef } = {}
	for _, def in EmoteData.List do
		if not s.onlyOwned or s.owned[def.id] then
			table.insert(list, def)
		end
	end
	if selected == nil or EmoteData.ById[selected] == nil then
		selected = if list[1] then list[1].id else nil
	end
	local body = ShopEmotes.body(s.hero)

	local cards = part("Cards") :: ScrollingFrame
	local template = part("CardTemplate") :: TextButton
	for _, c in cards:GetChildren() do
		if c:IsA("TextButton") and c ~= template then
			c:Destroy()
		end
	end
	for _, def in list do
		local card = template:Clone()
		card.Name = `Card_{def.id}`
		card.LayoutOrder = def.order
		card.Visible = true;
		(card:FindFirstChild("CardName") :: TextLabel).Text = def.name;
		(card:FindFirstChild("CardTag") :: TextLabel).Text = `{math.floor(def.seconds)} s{if def.sound then ", com música" else ""}`
		local status = card:FindFirstChild("CardStatus") :: TextLabel
		status.Text, status.TextColor3 = statusOf(s, def);
		(card:FindFirstChild("Stroke") :: UIStroke).Transparency = if def.id == selected then 0 else 1
		Motion.button(card, nil, { idle = T.well, hover = T.enamelHi })
		card.Activated:Connect(function()
			if selected ~= def.id and state then
				stop()
				selected = def.id
				ShopEmotes.render(own, state)
			end
		end)
		card.Parent = cards
		RigPreview.showPosed(card:FindFirstChild("CardView") :: ViewportFrame, body.palette, body.rig).set(EmotePose.at(def.clip, def.still))
	end

	local def = if selected then EmoteData.ById[selected] else nil
	local aside = part("EmoteAside") :: Frame
	aside.Visible = def ~= nil
	if def == nil then
		return
	end
	(part("EmoteName") :: TextLabel).Text = def.name;
	(part("EmoteDesc") :: TextLabel).Text = def.description;
	(part("EmoteCredit") :: TextLabel).Text = def.credit or ""
	local key = `{def.id} {body.id}`
	if figure == nil or figureOf ~= key or figure.rig.Parent == nil then
		stop()
		figure = RigPreview.showPosed(part("EmoteView") :: ViewportFrame, body.palette, body.rig)
		figureOf = key
		yaw = RigPreview.YAW;
		(figure :: RigPreview.Posed).set(EmotePose.at(def.clip, def.still))
	end
	renderAction(s, def)
end

return ShopEmotes

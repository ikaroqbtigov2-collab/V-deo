--!strict
-- The shop, full screen: on one side the character in the tailor's room (ShopSet), who can be turned and looked at up
-- close, with the four moves and the one button that matters; on the other side what there is to choose from.
-- Heróis, Variantes (they come from the draw: only their skins are sold), Skins (by character, by price), Emotes (in and
-- out of the wheel). "Inventory" is the same screen with only what the player owns.
-- The client only asks (ShopAction); prices, ownership and balance are decided by ShopService.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local EconomyConfig = require(Config:WaitForChild("EconomyConfig"))
local EmoteData = require(Config:WaitForChild("EmoteData"))
local HeroData = require(Config:WaitForChild("HeroData")) :: any
local SkinData = require(Config:WaitForChild("SkinData")) :: any
local VariantData = require(Config:WaitForChild("VariantData")) :: any
local EmotePose = require(Shared:WaitForChild("Combat"):WaitForChild("EmotePose"))
local EmoteSound = require(Shared:WaitForChild("Lobby"):WaitForChild("EmoteSound"))
local RigPreview = require(Shared:WaitForChild("Lobby"):WaitForChild("RigPreview"))
local ShopSet = require(Shared:WaitForChild("Lobby"):WaitForChild("ShopSet"))
local Cover = require(Shared:WaitForChild("Ui"):WaitForChild("Cover"))
local Kit = require(Shared:WaitForChild("Ui"):WaitForChild("Kit"))
local Motion = require(Shared:WaitForChild("Ui"):WaitForChild("Motion"))
local Theme = require(Shared:WaitForChild("Ui"):WaitForChild("Theme"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local SettingsController = require(script.Parent:WaitForChild("SettingsController"))

local player = Players.LocalPlayer
local C = Theme.color
local CENTER, RIGHT = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right

local ShopController = {}

type Tab = "Hero" | "Variant" | "Skin" | "Emote"
type Snapshot = {
	credits: number,
	free: boolean, -- the test menu's free shop
	ownedHeroes: { [string]: boolean },
	ownedSkins: { [string]: boolean },
	equippedHero: string,
	equippedSkins: { [string]: string },
	ownedEmotes: { [string]: boolean },
	emoteWheel: { string },
}
type Item = { id: string, name: string, sub: string, status: string, bright: boolean, credits: boolean, palette: any, look: { string }?, rig: string?, flies: boolean, emote: any? }

-- What a move does, by kind; a move with its own `text` says that instead.
local KINDS: { [string]: string } = {
	dash = "Avança rápido para fechar a distância ou escapar.",
	area = "Acerta todos que estiverem perto de você.",
	projectile = "Ataque à distância na direção da mira.",
	pull = "Puxa o alvo para perto e abre a defesa dele.",
	shield = "Segura o dano por um instante.",
	bolts = "Vários lasers seguidos, na direção da mira. Esquenta os olhos.",
	beam = "Segure para manter. Corta prédios e, mirando no chão, faz planar. Esquenta muito os olhos.",
	thrust = "Toque: explode o chão e salta. Segure: plana em cima do laser. Esquenta os olhos.",
	metalThrow = "Segure para puxar um carro e mirar, solte para jogar. Sem carro por perto, joga sucata.",
	metalBall = "Segure para juntar carros e sucata. Quanto mais tempo, maior a esfera e o dano.",
	metalRide = "Sobe em um carro e voa. Aperte de novo para jogar o carro.",
	skyfall = "Arranca até dois prédios próximos e derruba no lugar marcado.",
	status = "Muda o ritmo da luta por alguns segundos.",
}
local KEYS = { "Q", "E", "R", "G" }
local TABS: { { id: Tab, name: string, color: Color3 } } = {
	{ id = "Hero", name = "Heróis", color = C.hero },
	{ id = "Variant", name = "Variantes", color = C.variant },
	{ id = "Skin", name = "Skins", color = C.amber },
	{ id = "Emote", name = "Emotes", color = C.muted },
}

local snapshot: Snapshot = { credits = 0, free = false, ownedHeroes = {}, ownedSkins = {}, equippedHero = "", equippedSkins = {}, ownedEmotes = {}, emoteWheel = {} }
local inventory = false
local tab: Tab = "Hero"
local selected: { [string]: string } = {} -- by tab
local ofWho: string? = nil -- skins of one character only
local onlyMine = false
local cheapFirst = true
local yaw, wantedYaw = RigPreview.YAW, RigPreview.YAW
local zoom, wantedZoom = 1, 1
local ZOOM_MAX = 2.1

local function sorted(data: any): { any }
	local out = {}
	for _, def in data do
		table.insert(out, def)
	end
	table.sort(out, function(a, b)
		return a.order < b.order
	end)
	return out
end

local HEROES, VARIANTS = sorted(HeroData), sorted(VariantData)

local function defOf(id: string?): any
	return if id then HeroData[id] or VariantData[id] else nil
end

-- The body emotes are shown on: the hero the player uses.
function ShopController.emoteBody(hero: any): any
	return HeroData[hero] or HeroData[EconomyConfig.DefaultHero]
end

local function travelOf(def: any): string
	return def.travel or (if def.flies then "Voa" else "Anda no chão")
end

local function moveText(def: any, key: string, short: boolean?): string
	local a = def.abilities[key]
	return (a.text or KINDS[a.kind] or "") .. (if key == "G" and not short then " Precisa da carga cheia." else "")
end

-- What there is on the open tab ------------------------------------------------------------------------

-- The price tag of something: text, and whether it stands out.
local function priceTag(price: number): (string, boolean, boolean)
	if snapshot.free or price <= 0 then
		return "De graça", true, false
	elseif snapshot.credits < price then
		return `Faltam {Format.number(price - snapshot.credits)}`, false, false
	end
	return Format.number(price), true, true
end

local function items(): { Item }
	local out: { Item } = {}
	local function add(id: string, name: string, sub: string, status: string, bright: boolean, credits: boolean, body: any, skin: any?, emote: any?)
		table.insert(out, {
			id = id, name = name, sub = sub, status = status, bright = bright, credits = credits,
			palette = if skin and skin.palette then skin.palette else body.palette,
			look = if skin then skin.look else nil,
			rig = if skin and skin.rig then skin.rig else body.rig,
			flies = HeroData[body.id] == nil or body.flies == true, emote = emote,
		})
	end
	local function worn(def: any): any
		local id = snapshot.equippedSkins[def.id]
		return if id then SkinData.ById[id] else nil
	end
	if tab == "Hero" then
		for _, def in HEROES do
			local mine = snapshot.ownedHeroes[def.id] == true
			if mine or not inventory then
				local status, bright, credits = "Seu", false, false
				if snapshot.equippedHero == def.id then
					status, bright = "Equipado", true
				elseif not mine then
					status, bright, credits = priceTag(def.price)
				end
				add(def.id, def.name, travelOf(def), status, bright, credits, def, worn(def))
			end
		end
	elseif tab == "Variant" then
		for _, def in VARIANTS do
			add(def.id, def.name, def.style, "Vem no sorteio", false, false, def, worn(def))
		end
	elseif tab == "Skin" then
		local list = {}
		for _, skin in SkinData.List do
			if (ofWho == nil or skin.owner == ofWho) and (snapshot.ownedSkins[skin.id] or not (onlyMine or inventory)) and defOf(skin.owner) then
				table.insert(list, skin)
			end
		end
		table.sort(list, function(a, b)
			if a.price ~= b.price then
				return (a.price < b.price) == cheapFirst
			end
			return a.name < b.name
		end)
		for _, skin in list do
			local def = defOf(skin.owner)
			local rarity = SkinData.RarityName[skin.rarity] or ""
			local status, bright, credits = "Sua", false, false
			if snapshot.equippedSkins[skin.owner] == skin.id then
				status, bright = "Equipada", true
			elseif not snapshot.ownedSkins[skin.id] then
				status, bright, credits = priceTag(skin.price)
			end
			add(skin.id, skin.name, if rarity ~= "" then `{def.name}, {string.lower(rarity)}` else def.name, status, bright, credits, def, skin)
		end
	else
		local body = ShopController.emoteBody(snapshot.equippedHero)
		for _, def in EmoteData.List do
			local mine = snapshot.ownedEmotes[def.id] == true
			if mine or not inventory then
				local status, bright, credits = "Seu", false, false
				if table.find(snapshot.emoteWheel, def.id) then
					status, bright = "Na roleta", true
				elseif not mine then
					status, bright, credits = priceTag(def.price)
				end
				add(def.id, def.name, `{math.floor(def.seconds)} s{if def.sound then ", com música" else ""}`, status, bright, credits, body, nil, def)
			end
		end
	end
	return out
end

-- The one button ----------------------------------------------------------------------------------------

type Action = { label: string, sub: string?, kind: string, run: (() -> ())? }

local ask: (kind: string, name: string, price: number, onYes: () -> ()) -> ()

local function send(action: string, kind: string, id: string)
	Net.get("ShopAction"):FireServer(action, kind, id)
end

local function buying(kind: string, what: string, def: any): Action
	local short = if snapshot.free then 0 else def.price - snapshot.credits
	if short > 0 then
		return { label = `Faltam {Format.number(short)} créditos`, kind = "off" }
	end
	return {
		label = if snapshot.free or def.price <= 0 then "Pegar de graça" else `Comprar por {Format.number(def.price)}`,
		kind = "primary",
		run = function()
			ask(what, def.name, def.price, function()
				send("Buy", kind, def.id)
			end)
		end,
	}
end

local function actionFor(id: string): Action
	if tab == "Emote" then
		local def = EmoteData.ById[id]
		if not snapshot.ownedEmotes[id] then
			return buying("Emote", "Emote", def)
		end
		local on = table.find(snapshot.emoteWheel, id) ~= nil
		return {
			label = if on then "Tirar da roleta" else "Pôr na roleta",
			kind = if on then "quiet" else "primary",
			run = function()
				send("Equip", if on then "EmoteOff" else "Emote", id)
			end,
		}
	elseif tab == "Skin" then
		local skin = SkinData.ById[id]
		local def = defOf(skin.owner)
		if snapshot.equippedSkins[skin.owner] == id then
			return {
				label = "Usar o visual padrão",
				kind = "quiet",
				run = function()
					send("Equip", "SkinDefault", skin.owner)
				end,
			}
		elseif snapshot.ownedSkins[id] then
			return {
				label = "Equipar",
				kind = "primary",
				run = function()
					send("Equip", "Skin", id)
				end,
			}
		elseif HeroData[skin.owner] and not snapshot.ownedHeroes[skin.owner] then
			return { label = `Precisa do herói {def.name}`, kind = "off" }
		end
		return buying("Skin", `Skin de {def.name}`, skin)
	elseif tab == "Variant" then
		return { label = "Vem no sorteio", sub = "As skins dela você pode comprar", kind = "off" }
	end
	local def = HeroData[id]
	if not snapshot.ownedHeroes[id] then
		return buying("Hero", "Herói", def)
	elseif snapshot.equippedHero == id then
		return { label = "Equipado", kind = "off" }
	end
	return {
		label = "Equipar",
		sub = "Vale a partir da próxima partida",
		kind = "primary",
		run = function()
			send("Equip", "Hero", id)
		end,
	}
end

-- The screen --------------------------------------------------------------------------------------------

type Figure = { view: ViewportFrame, posed: RigPreview.Posed, emote: any? }
type Screen = {
	root: Frame, view: Kit.View, cash: TextLabel, marker: Frame, tabs: { [string]: TextButton },
	room: ViewportFrame, camera: Camera, dark: Frame, info: Frame, side: Frame, grid: ScrollingFrame, sheet: Frame, askBox: Frame, toast: Frame,
}
local gui: ScreenGui? = nil
local screen: Screen? = nil
local star: Figure? = nil -- who stands in the room
local starKey = ""
local cards: { Figure } = {}
local outlines: { [string]: UIStroke } = {}
local tokens = { toast = 0, dark = 0 }
local playing: { began: number, sound: Sound?, def: any }? = nil
local shownCash: number? = nil
local render: () -> ()

local function stopDance()
	local p = playing
	playing = nil
	if p and p.sound then
		p.sound:Destroy()
	end
end

local function say(text: string)
	local s = screen
	if s == nil then
		return
	end
	tokens.toast += 1
	local token = tokens.toast
	local label = s.toast:FindFirstChild("ToastText") :: TextLabel
	label.Text = text
	local w = math.min(s.view.w - 24, math.max(200, label.TextBounds.X / s.view.scale + 52))
	local y = Kit.by(s.view, 76, 58, 108)
	s.toast.Size = UDim2.fromOffset(w, 46)
	label.Size = UDim2.fromOffset(w - 32, 46)
	s.toast.Position = UDim2.fromOffset((s.view.w - w) / 2, y - 12)
	s.toast.Visible = true
	Motion.to(s.toast, 0.22, { Position = UDim2.fromOffset((s.view.w - w) / 2, y) }, Enum.EasingStyle.Quint)
	task.delay(2.6, function()
		if token == tokens.toast then
			s.toast.Visible = false
		end
	end)
end

ask = function(what, name, price, onYes)
	local s = screen
	if s == nil then
		return
	elseif snapshot.free or price <= 0 then
		onYes() -- nothing to spend, nothing to confirm
		return
	end
	s.askBox:ClearAllChildren()
	s.askBox.Visible = true
	local w, h = math.min(420, s.view.w - 24), 258
	local box = Kit.plate(s.askBox, "AskPlate", (s.view.w - w) / 2, (s.view.h - h) / 2, w, h)
	local inner = w - 48
	Kit.text(box, "AskWhat", what, 24, 18, inner, 22, { px = 16, color = C.muted })
	Kit.text(box, "AskName", name, 24, 40, inner, 36, { px = 30, bold = true })
	for i, line in { { "Preço", price, C.cream }, { "Você tem", snapshot.credits, C.cream }, { "Sobra", snapshot.credits - price, C.amber } } :: { { any } } do
		local y = 84 + (i - 1) * 26
		Kit.text(box, `AskLine{i}`, line[1], 24, y, inner / 2, 26, { px = 17, color = C.muted })
		Kit.text(box, `AskValue{i}`, Format.number(line[2]), 24 + inner / 2, y, inner / 2, 26, { px = 17, bold = true, align = RIGHT, color = line[3] })
	end
	local bw = (inner - 8) / 2
	Kit.button(box, "Cancel", "Cancelar", 24, h - 74, bw, 50, "quiet", function()
		s.askBox.Visible = false
	end, 18)
	Kit.button(box, "Buy", "Comprar", 24 + bw + 8, h - 74, bw, 50, "primary", function()
		s.askBox.Visible = false
		onYes()
	end, 18)
	Kit.arrive(box, 0, 0, 12)
end

-- How the room is seen: closer = a narrower lens that also looks higher, at the face.
function ShopController.lens(aspect: number, at: number): (CFrame, number)
	local tall = math.max(8.2, 6.4 / aspect) -- studs from the top to the bottom of the picture at zoom 1
	local u = (at - 1) / (ZOOM_MAX - 1)
	local target = Vector3.new(0, 2.85 + 1.35 * u, 0)
	return CFrame.lookAt(target + Vector3.new(0, 1.7, -17), target), 2 * math.deg(math.atan(tall / 2 / 17 / at))
end

local function aim()
	local s = screen
	if s then
		s.camera.CFrame, s.camera.FieldOfView = ShopController.lens(s.room.Size.X.Offset / math.max(s.room.Size.Y.Offset, 1), zoom)
	end
end

local function stand(item: Item, key: string)
	local s = screen :: Screen
	local world = s.room:FindFirstChild("World") or s.room
	if star then
		star.posed.rig:Destroy()
	end
	local rig = RigPreview.build(item.palette, CFrame.Angles(0, yaw, 0), item.look, item.flies, item.rig)
	rig.Parent = world
	star = { view = s.room, posed = RigPreview.poser(rig, CFrame.Angles(0, yaw, 0)), emote = item.emote }
	starKey = key
end

-- The figure changes in a blink of dark, and the new one turns into place.
local function showStar(item: Item)
	local s = screen :: Screen
	local key = `{tab == "Emote"} {item.rig} {item.id}`
	if star and starKey == key and star.posed.rig.Parent then
		star.emote = item.emote
		return
	end
	stopDance()
	if star == nil or star.posed.rig.Parent == nil or Motion.reduced() then
		stand(item, key)
		return
	end
	tokens.dark += 1
	local token = tokens.dark
	Motion.to(s.dark, 0.11, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, function()
		if token ~= tokens.dark or screen ~= s then
			return
		end
		yaw, wantedYaw = RigPreview.YAW + 0.9, RigPreview.YAW
		stand(item, key)
		Motion.to(s.dark, 0.24, { BackgroundTransparency = 1 })
	end)
end

local function dance(button: TextButton)
	local s = star
	if playing or s == nil or s.emote == nil then
		stopDance()
		Kit.dress(button, "quiet", "Ver a dança")
		return
	end
	playing = { began = os.clock(), def = s.emote, sound = EmoteSound.new(s.emote, player:WaitForChild("PlayerGui")) }
	Kit.dress(button, "quiet", "Parar")
end

local function renderInfo(item: Item?)
	local s = screen :: Screen
	local v = s.view
	local f = s.info
	f:ClearAllChildren()
	if item == nil then
		return
	end
	local pc = v.device == "pc"
	local pad = Kit.by(v, 16, 10, 10)
	local w = f.Size.X.Offset - pad * 2
	local def = if tab == "Skin" then defOf(SkinData.ById[item.id].owner) elseif tab == "Emote" then nil else defOf(item.id)
	local px = Kit.by(v, 34, 24, 28)
	local name = Kit.text(f, "Name", item.name, pad, Kit.by(v, 12, 6, 8), w, Kit.by(v, 40, 32, 36), { px = px, bold = true })
	local chip = if tab == "Emote" then "Emote" elseif tab == "Skin" then `Skin de {def.name}` elseif tab == "Hero" then "Herói" else "Variante"
	local plate = Kit.box(f, "Chip", 0, 0, 10, 24, if tab == "Emote" then C.enamelHi elseif def and HeroData[def.id] then C.hero else C.variant)
	Kit.round(plate)
	local label = Kit.text(plate, "ChipText", chip, 0, 0, 10, 24, { px = 15, bold = true, align = CENTER })
	local function place()
		local cw = label.TextBounds.X / v.scale + 18
		local life = if def then 100 else 0
		local nw = math.min(name.TextBounds.X / v.scale + 2, w - cw - life - 12)
		name.Size = UDim2.fromOffset(nw, name.Size.Y.Offset)
		plate.Position = UDim2.fromOffset(pad + nw + 12, name.Position.Y.Offset + name.Size.Y.Offset / 2 - 11)
		plate.Size = UDim2.fromOffset(cw, 24)
		label.Size = UDim2.fromOffset(cw, 24)
		plate.Visible = nw > 40
	end
	place()
	task.defer(place) -- the text is only measured once it has been drawn
	if def then
		local h = name.Size.Y.Offset
		Kit.text(f, "Life", "vida", pad + w - 120, name.Position.Y.Offset, 58, h, { px = 16, color = C.muted, align = RIGHT })
		Kit.text(f, "LifeValue", Format.number(def.health), pad + w - 58, name.Position.Y.Offset, 58, h, { px = Kit.by(v, 24, 19, 22), bold = true, align = RIGHT })
	end
	local act = actionFor(item.id)
	local bottom = f.Size.Y.Offset - Kit.by(v, 16, 12, 12)
	local bh = Kit.by(v, 54, 48, 48)
	local function main(x: number, bw: number)
		local b = Kit.button(f, "Action", act.label, x, bottom - bh, bw, bh, act.kind, act.run, Kit.by(v, 20, 17, 18))
		if act.sub and pc then
			local l = b:FindFirstChild("Label") :: TextLabel
			l.Size = UDim2.new(1, 0, 0, 30)
			l.Position = UDim2.fromOffset(0, 3)
			local sub = Kit.text(b, "Sub", act.sub, 0, 28, 0, 18, { px = 14, color = l.TextColor3, align = CENTER })
			sub.Size = UDim2.new(1, 0, 0, 18)
		end
	end
	if tab == "Emote" then
		local e = EmoteData.ById[item.id]
		if pc then
			Kit.text(f, "About", `{e.description}{if e.credit then ` {e.credit}` else ""}`, pad, 62, w, 110, { px = 17, color = C.muted, wrap = true })
		end
		local dw = Kit.by(v, 170, 118, 130)
		local d: TextButton
		d = Kit.button(f, "Dance", if playing then "Parar" else "Ver a dança", pad, bottom - bh, dw, bh, "quiet", function()
			dance(d)
		end, Kit.by(v, 18, 16, 16))
		main(pad + dw + 6, w - dw - 6)
	elseif pc then
		local mw = (w - 6) / 2
		local text = Kit.text(f, "About", `{def.description or ""} Toque em um golpe para saber o que ele faz.`, pad, 166, w, 64, { px = 16, color = C.muted, wrap = true })
		for i, key in KEYS do
			local m = Kit.move(f, `Move{key}`, key, def.abilities[key].name, pad + ((i - 1) % 2) * (mw + 6), 62 + ((i - 1) // 2) * 50, mw, 44, 17)
			local tap = Instance.new("TextButton")
			tap.Name = "Tap"
			tap.Text = ""
			tap.BackgroundTransparency = 1
			tap.Size = UDim2.fromScale(1, 1)
			tap.ZIndex = 3
			tap.Activated:Connect(function()
				text.Text = moveText(def, key)
			end)
			tap.Parent = m
		end
		main(pad, w)
	else
		local mw = 100
		Kit.button(f, "Moves", "Golpes", pad, bottom - bh, mw, bh, "quiet", function()
			s.sheet.Visible = not s.sheet.Visible
		end, 17)
		main(pad + mw + 6, w - mw - 6)
		-- what each move does, over the list
		s.sheet:ClearAllChildren()
		local sw = s.sheet.Size.X.Offset
		local rh = (s.sheet.Size.Y.Offset - 12 - 56) / 4
		for i, key in KEYS do
			local y = 8 + (i - 1) * rh
			local row = Kit.box(s.sheet, `Row{key}`, 10, y, sw - 20, rh - 6, C.well)
			Kit.round(row)
			local k = Kit.box(row, "Key", 6, 6, 30, 30, if key == "G" then C.amber else C.enamel)
			Kit.round(k)
			Kit.text(k, "Letter", key, 0, 0, 30, 30, { px = 17, bold = true, align = CENTER, color = if key == "G" then C.ink else C.cream })
			Kit.text(row, "MoveName", def.abilities[key].name, 44, 3, sw - 72, 20, { px = 16, bold = true })
			Kit.text(row, "MoveText", moveText(def, key, true), 44, 23, sw - 72, rh - 30, { px = 14, color = C.muted, wrap = true })
		end
		Kit.button(s.sheet, "Shut", "Fechar", 10, s.sheet.Size.Y.Offset - 54, sw - 20, 44, "quiet", function()
			s.sheet.Visible = false
		end)
	end
end

local function face(parent: Instance, def: any)
	local view = Kit.window(parent, "Face", 5, 4, 34, 34, C.enamel)
	view.Active = false
	RigPreview.showPosed(view, def.palette, def.rig, true).set(RigPreview.idle(0));
	(view:FindFirstChild("PreviewCamera") :: Camera).CFrame = RigPreview.fit(Vector3.new(0, 4.55, 0), Vector3.new(1.7, 1.7, 1.2), 1, RigPreview.FOV)
end

-- Filters of the skins: whose, only mine, which price first.
local function renderFilters(w: number): number
	local s = screen :: Screen
	local old = s.side:FindFirstChild("Filters")
	if old then
		old:Destroy()
	end
	if tab ~= "Skin" or #SkinData.List == 0 then
		return 0
	end
	local v = s.view
	local bar = Kit.box(s.side, "Filters", Kit.by(v, 16, 8, 10), Kit.by(v, 14, 8, 10), w, 44)
	local x = 0
	local function pick(id: string?)
		return function()
			ofWho = id
			render()
		end
	end
	local all = Kit.by(v, 70, 56, 52)
	Kit.button(bar, "All", "Todos", x, 0, all, 44, if ofWho == nil then "on" else "quiet", pick(nil), 15)
	x += all + 4
	for _, list in { HEROES, VARIANTS } do
		for _, def in list do
			local on = ofWho == def.id
			local bw = if on and v.device == "pc" then 128 else 44
			local b = Kit.button(bar, `Of{def.id}`, if bw > 44 then def.name else "", x, 0, bw, 44, if on then "on" else "quiet", pick(def.id), 15)
			if bw > 44 then
				(b:FindFirstChild("Label") :: TextLabel).Position = UDim2.fromOffset(20, 0)
			end
			face(b, def)
			x += bw + 4
		end
	end
	local function toggles(y: number)
		local mw, pw = Kit.by(v, 112, 84, 118), Kit.by(v, 112, 92, 118)
		local right = w
		Kit.button(bar, "Order", if cheapFirst then "Mais baratas" else "Mais caras", right - pw, y, pw, 44, "quiet", function()
			cheapFirst = not cheapFirst
			render()
		end, Kit.by(v, 15, 13, 15))
		if not inventory then
			Kit.button(bar, "Mine", if v.device == "land" then "Minhas" else "Só as minhas", right - pw - 6 - mw, y, mw, 44, if onlyMine then "on" else "quiet", function()
				onlyMine = not onlyMine
				render()
			end, 15)
		end
	end
	if x + Kit.by(v, 230, 182, 242) > w then
		toggles(50)
		bar.Size = UDim2.fromOffset(w, 94)
		return 94
	end
	toggles(0)
	return 44
end

local function renderCards(list: { Item })
	local s = screen :: Screen
	local v = s.view
	local grid = s.grid
	local keep = grid.CanvasPosition
	grid:ClearAllChildren()
	table.clear(cards)
	table.clear(outlines)
	local pad, gap = Kit.by(v, 16, 8, 10), Kit.by(v, 10, 8, 8)
	local w = s.side.Size.X.Offset - pad * 2
	local top = renderFilters(w)
	local y = pad + (if top > 0 then top + gap else 0)
	grid.Position = UDim2.fromOffset(pad - 2, y - 2)
	grid.Size = UDim2.fromOffset(w + 4, s.side.Size.Y.Offset - y + 2)
	if #list == 0 then
		local f = Kit.box(grid, "None", 2, 2, w, 64, C.well)
		Kit.round(f)
		local text = if tab == "Skin" and #SkinData.List == 0
			then "As skins ainda não chegaram à loja."
			elseif tab == "Skin" then "Você ainda não tem skins deste personagem."
			else "Você ainda não tem nada aqui."
		Kit.text(f, "NoneText", text, 18, 0, w - 36, 64, { px = 17 })
		grid.CanvasSize = UDim2.new()
		return
	end
	local cols, pic, whole = Kit.by(v, 4, 4, 3), Kit.by(v, 128, 92, 100), false
	if tab == "Variant" then
		cols, pic, whole = Kit.by(v, 2, 4, 2), Kit.by(v, 200, 200, 130), true
	elseif #list <= 2 then
		cols, pic, whole = 2, Kit.by(v, 400, 210, 190), true
	end
	local cw = (w - (cols - 1) * gap - 6) / cols
	local ch = pic + 5 + 8 + 66 + 6
	for i, item in list do
		local col, row = (i - 1) % cols, (i - 1) // cols
		local on = selected[tab] == item.id
		local b = Instance.new("TextButton")
		b.Name = `Card_{item.id}`
		b.Text = ""
		b.AutoButtonColor = false
		b.BorderSizePixel = 0
		b.BackgroundColor3 = C.well
		b.Position = UDim2.fromOffset(2 + col * (cw + gap), 2 + row * (ch + gap))
		b.Size = UDim2.fromOffset(cw, ch)
		Kit.round(b)
		local line = Instance.new("UIStroke")
		line.Color = C.cream
		line.Thickness = 2 * v.scale
		line.Enabled = on
		line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		line.Parent = b
		outlines[item.id] = line
		b.Parent = grid
		local view = Kit.window(b, "Picture", 5, 5, cw - 10, pic, Color3.fromRGB(51, 65, 61))
		local posed = if whole and not item.emote
			then RigPreview.live(view, item.palette, item.look, item.flies, item.rig)
			else RigPreview.showPosed(view, item.palette, item.rig, not item.emote)
		posed.set(if item.emote then EmotePose.at(item.emote.clip, item.emote.still) else RigPreview.idle(i * 0.7))
		if whole and not item.emote then
			table.insert(cards, { view = view, posed = posed })
		end
		local ty = pic + 12
		Kit.text(b, "CardName", item.name, 12, ty, cw - 24, 22, { px = Kit.by(v, 19, 17, 17), bold = true })
		Kit.text(b, "CardSub", item.sub, 12, ty + 22, cw - 24, 18, { px = 14, color = C.muted })
		Kit.text(b, "CardStatus", if item.credits and cw > 150 then `{item.status} créditos` else item.status, 12, ty + 42, cw - 24, 20, {
			px = 16, bold = true, color = if item.credits then C.amber elseif item.bright then C.cream else C.muted,
		})
		Motion.button(b, nil, { idle = C.well, hover = C.enamelHi })
		b.Activated:Connect(function()
			if selected[tab] ~= item.id then
				selected[tab] = item.id -- only what changes: the pictures stay
				for id, o in outlines do
					o.Enabled = id == item.id
				end
				s.sheet.Visible = false
				showStar(item)
				renderInfo(item)
			end
		end)
	end
	local rows = math.ceil(#list / cols)
	grid.CanvasSize = UDim2.fromOffset(0, rows * (ch + gap) + 12)
	grid.CanvasPosition = keep
end

render = function()
	local s = screen
	if s == nil then
		return
	end
	local list = items()
	local item: Item? = nil
	for _, i in list do
		if i.id == selected[tab] then
			item = i
		end
	end
	if item == nil then
		-- start at what the player uses
		for _, i in list do
			if i.id == snapshot.equippedHero then
				item = i
			end
		end
		item = item or list[1]
		if item then
			selected[tab] = item.id
		end
	end
	if shownCash == nil or shownCash == snapshot.credits then
		s.cash.Text = Format.number(snapshot.credits)
	else
		Motion.count(shownCash, snapshot.credits, 0.5, function(n)
			s.cash.Text = Format.number(math.floor(n + 0.5))
		end)
	end
	shownCash = snapshot.credits
	for id, b in s.tabs do
		(b:FindFirstChild("Label") :: TextLabel).TextColor3 = if id == tab then C.cream else C.muted
	end
	local t = s.tabs[tab]
	Motion.to(s.marker, 0.2, {
		Position = UDim2.fromOffset(t.Position.X.Offset, s.marker.Position.Y.Offset),
		Size = UDim2.fromOffset(t.Size.X.Offset, 3),
	}, Enum.EasingStyle.Quint)
	s.sheet.Visible = false
	if item then
		showStar(item)
	end
	renderInfo(item)
	renderCards(list)
end

-- Fingers on the room: one turns the figure, two (or the wheel) come closer.
local function bindRoom(room: GuiObject): { RBXScriptConnection }
	local fingers: { [InputObject]: Vector3 } = {}
	local mouse: Vector3? = nil
	local apart = 0
	local function turn(by: number)
		wantedYaw += by / math.max(room.AbsoluteSize.X, 1) * math.pi * 1.5
	end
	local function moved(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseMovement and mouse then
			turn(input.Position.X - mouse.X)
			mouse = input.Position
		elseif fingers[input] then
			local list = {}
			for f in fingers do
				table.insert(list, f)
			end
			if #list == 1 then
				turn(input.Position.X - fingers[input].X)
			end
			fingers[input] = input.Position
			if #list == 2 then
				local d = (fingers[list[1]] - fingers[list[2]]).Magnitude
				if apart > 0 then
					wantedZoom = math.clamp(wantedZoom * d / apart, 1, ZOOM_MAX)
				end
				apart = d
			end
		end
	end
	return {
		room.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				fingers[input], apart = input.Position, 0
			elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
				mouse = input.Position
			end
		end),
		room.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseWheel then
				wantedZoom = math.clamp(wantedZoom * (if input.Position.Z > 0 then 1.12 else 1 / 1.12), 1, ZOOM_MAX)
			end
		end),
		UserInputService.InputChanged:Connect(moved),
		UserInputService.InputEnded:Connect(function(input)
			if fingers[input] then
				fingers[input], apart = nil :: any, 0
			elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
				mouse = nil
			end
		end),
	}
end

local conns: { RBXScriptConnection } = {}

local function unmount()
	stopDance()
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	table.clear(cards)
	star, starKey = nil, ""
	if screen then
		screen.root:Destroy()
		screen = nil
	end
end

-- Builds the whole screen under `parent` for this view, and fills it. `margin`: stage units kept free at the top left
-- and right for Roblox's own buttons.
function ShopController.mount(parent: Instance, v: Kit.View, marginLeft: number, marginRight: number)
	unmount()
	local root = Kit.root(parent, v, "Shop")
	local back = Kit.box(root, "Back", -Kit.BLEED, -Kit.BLEED, v.w + Kit.BLEED * 2, v.h + Kit.BLEED * 2, C.enamel)
	back.Active = true -- nothing behind the shop is pressed through it
	local port = v.device == "port"
	local headH = Kit.by(v, 64, 50, 100)
	local rowH = Kit.by(v, 64, 50, 54)

	-- top: name, tabs, credits, X
	local title = if inventory then "Inventário" else "Loja"
	local x = math.max(Kit.by(v, 24, 12, 14), marginLeft + 8)
	local xw = 44
	local xx = v.w - Kit.by(v, 16, 4, 6) - xw - marginRight
	local tabW = Kit.by(v, 126, 90, v.w / #TABS)
	local titleW = Kit.by(v, if inventory then 158 else 84, if inventory then 108 else 58, 150)
	if not port and x + titleW + tabW * #TABS + 120 > xx then
		titleW = 0 -- a very narrow phone: the tabs matter more
	end
	if titleW > 0 then
		Kit.text(root, "Title", title, x, 0, titleW, rowH, { px = Kit.by(v, 30, 22, 26), bold = true })
	end
	local tabs = {}
	local tx, ty = if port then 0 else x + titleW + 4, if port then rowH else 0
	for i, spec in TABS do
		local b = Instance.new("TextButton")
		b.Name = `Tab{spec.id}`
		b.Text = ""
		b.BackgroundTransparency = 1
		b.Position = UDim2.fromOffset(tx + (i - 1) * tabW, ty)
		b.Size = UDim2.fromOffset(tabW, headH - ty)
		b.Parent = root
		local size = Kit.by(v, 19, 16, 16)
		local dot = Kit.by(v, 14, 8, 8)
		Kit.box(b, "Square", dot, (headH - ty) / 2 - 5, 9, 9, spec.color)
		Kit.text(b, "Label", spec.name, dot + 16, 0, tabW - dot - 16, headH - ty - 2, { px = size, bold = true })
		b.Activated:Connect(function()
			if tab ~= spec.id then
				tab = spec.id
				render()
			end
		end)
		tabs[spec.id] = b
	end
	local marker = Kit.box(root, "Marker", tx, headH - 3, tabW, 3, C.cream)
	marker.ZIndex = 3
	Kit.box(root, "HeadLine", -Kit.BLEED, headH, v.w + Kit.BLEED * 2, 3, C.lip)
	local cash = Kit.text(root, "Cash", "", xx - 172, rowH / 2 - Kit.by(v, 24, 20, 21), 160, Kit.by(v, 28, 24, 24), { px = Kit.by(v, 26, 20, 22), bold = true, color = C.amber, align = RIGHT })
	Kit.text(root, "CashWord", "créditos", xx - 172, rowH / 2 + Kit.by(v, 4, 3, 3), 160, 16, { px = 14, color = C.muted, align = RIGHT })
	Kit.button(root, "Close", "X", xx, (rowH - 44) / 2, xw, 44, "quiet", ShopController.close)

	-- left (top, on a standing phone): the room and what is said about who stands in it
	local leftW = Kit.by(v, 520, 300, v.w)
	local infoH = Kit.by(v, 306, 106, 112)
	local y0 = headH + 3
	local roomH = if port then math.floor(math.min(290, v.h * 0.36)) else v.h - y0 - infoH
	local bleedL = if port then 0 else Kit.BLEED -- the room goes on under a notch
	local room = Kit.window(root, "Room", -bleedL, y0, leftW + bleedL, roomH, Color3.fromRGB(12, 16, 15))
	room.Active = true
	room.Ambient = Color3.fromRGB(132, 130, 124)
	room.LightDirection = Vector3.new(-0.45, -1, 0.75)
	local world = Instance.new("WorldModel")
	world.Name = "World"
	world.Parent = room
	ShopSet.build(world)
	RigPreview.stand(world)
	local cam = Instance.new("Camera")
	cam.Name = "PreviewCamera"
	cam.Parent = room
	room.CurrentCamera = cam
	local dark = Kit.box(root, "Dark", -bleedL, y0, leftW + bleedL, roomH, C.well)
	dark.BackgroundTransparency = 1
	dark.ZIndex = 2
	for i, sign in { "-", "+" } do
		local b = Kit.button(root, `Zoom{i}`, sign, leftW - 10 - 44 * (3 - i) - (2 - i) * 4, y0 + roomH - 54, 44, 44, "plain", function()
			wantedZoom = math.clamp(wantedZoom * (if i == 2 then 1.25 else 0.8), 1, ZOOM_MAX)
		end, 22)
		b.ZIndex = 3
	end
	local info = Kit.box(root, "Info", 0, y0 + roomH, leftW, infoH)

	-- right: what there is
	local sx, sy = if port then 0 else leftW + 3, if port then y0 + roomH + infoH + 3 else y0
	Kit.box(root, "SideLine", if port then 0 else leftW, if port then sy - 3 else y0, if port then v.w else 3, if port then 3 else v.h, C.lip)
	local side = Kit.box(root, "Side", sx, sy, v.w - sx, v.h - sy)
	local grid = Instance.new("ScrollingFrame")
	grid.Name = "Grid"
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.ScrollBarThickness = 4
	grid.ScrollBarImageColor3 = C.muted
	grid.ScrollingDirection = Enum.ScrollingDirection.Y
	grid.Parent = side

	local sheetH = if port then v.h - y0 - roomH - 46 else v.h - y0 -- standing: under the name
	local sheet = Kit.box(root, "Sheet", 0, v.h - sheetH, leftW, sheetH, C.enamel)
	sheet.Active = true
	sheet.ZIndex = 5
	sheet.Visible = false
	local askBox = Kit.box(root, "Ask", 0, 0, v.w, v.h, C.scrim)
	askBox.BackgroundTransparency = 0.28
	askBox.Active = true
	askBox.ZIndex = 8
	askBox.Visible = false
	local toast = Kit.box(root, "Toast", 0, 0, 200, 46, C.cream)
	Kit.box(toast, "Mark", 0, 0, 6, 46, C.amber)
	Kit.text(toast, "ToastText", "", 20, 0, 160, 46, { px = 17, bold = true, color = C.ink })
	toast.ZIndex = 9
	toast.Visible = false

	screen = {
		root = root, view = v, cash = cash, marker = marker, tabs = tabs, room = room, camera = cam, dark = dark,
		info = info, side = side, grid = grid, sheet = sheet, askBox = askBox, toast = toast,
	}
	shownCash = nil
	zoom, wantedZoom, yaw, wantedYaw = 1, 1, RigPreview.YAW, RigPreview.YAW
	for _, c in bindRoom(room) do
		table.insert(conns, c)
	end
	aim()
	render()
end

-- One frame: the figure breathes (or dances) and follows the finger; the pictures breathe at half the rate.
local odd = false
function ShopController.step(dt: number)
	local s = star
	if screen == nil then
		return
	end
	local k = 1 - math.exp(-14 * dt)
	yaw += (wantedYaw - yaw) * k
	if math.abs(wantedZoom - zoom) > 0.001 then
		zoom += (wantedZoom - zoom) * k
		aim()
	end
	local pose = RigPreview.idle(if Motion.reduced() then 0 else os.clock())
	if s and s.posed.rig.Parent then
		s.posed.turn(yaw)
		local p = playing
		if p and s.emote then
			local t = os.clock() - p.began
			s.posed.set(EmotePose.at(p.def.clip, t))
			if p.sound then
				EmoteSound.follow(p.sound, p.def, t, SettingsController.get("musicVolume"))
			end
		else
			s.posed.set(if s.emote then EmotePose.at(s.emote.clip, s.emote.still) else pose)
		end
	end
	odd = not odd
	if odd then
		for _, c in cards do
			c.posed.set(pose)
		end
	end
end

-- Opening / closing -------------------------------------------------------------------------------

local function lay()
	local g = gui
	if g == nil then
		return
	end
	local v = Kit.now(g)
	local camera = Workspace.CurrentCamera
	local left, right = Kit.topbar(if camera then camera.ViewportSize.X else g.AbsoluteSize.X)
	local cut = math.max(g.AbsolutePosition.X, 0) -- what a notch already took
	ShopController.mount(g, v, math.max(left - cut, 0) / v.scale, math.max(right - cut, 0) / v.scale)
end

-- "Shop" or "Inventory", at a tab ("Hero", "Variant", "Skin", "Emote").
function ShopController.open(which: string?, onTab: string?)
	if which ~= "Inventory" and player:GetAttribute("InMatch") == true then
		return -- the shop only exists in the lobby; the inventory works anywhere
	end
	inventory = which == "Inventory"
	if onTab == "Hero" or onTab == "Variant" or onTab == "Skin" or onTab == "Emote" then
		tab = onTab
	end
	if gui == nil then
		local g = Kit.screen("Shop", 30)
		gui = g
		local camera = Workspace.CurrentCamera
		local size = Vector2.zero
		local step = RunService.RenderStepped:Connect(ShopController.step)
		local turned = camera and camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			task.wait()
			if gui == g and size ~= g.AbsoluteSize then
				size = g.AbsoluteSize
				lay()
			end
		end)
		g.Destroying:Once(function()
			step:Disconnect()
			if turned then
				turned:Disconnect()
			end
		end)
	end
	Cover.set("shop", true)
	lay()
	Net.get("ShopAction"):FireServer("Sync")
end

-- Goes to a tab of the open shop.
function ShopController.show(which: Tab, id: string?)
	tab = which
	if id then
		selected[which] = id
	end
	render()
end

function ShopController.close()
	unmount()
	if gui then
		gui:Destroy()
		gui = nil
	end
	Cover.set("shop", false)
end

local lastNews = ""
function ShopController.feed(data: any, result: any)
	if type(data) ~= "table" then
		return
	end
	local function set(list: any): { [string]: boolean }
		local out = {}
		if type(list) == "table" then
			for _, id in list do
				if type(id) == "string" then
					out[id] = true
				end
			end
		end
		return out
	end
	snapshot = {
		credits = tonumber(data.credits) or 0,
		free = data.free == true,
		ownedHeroes = set(data.ownedHeroes),
		ownedSkins = set(data.ownedSkins),
		equippedHero = if type(data.equippedHero) == "string" then data.equippedHero else "",
		equippedSkins = if type(data.equippedSkins) == "table" then data.equippedSkins else {},
		ownedEmotes = set(data.ownedEmotes),
		emoteWheel = if type(data.emoteWheel) == "table" then data.emoteWheel else {},
	}
	if type(result) == "table" and type(result.text) == "string" then
		say(result.text)
	end
	local news = HttpService:JSONEncode(data)
	if news ~= lastNews or result ~= nil then -- opening asks again, and the answer is mostly the same
		lastNews = news
		render()
	end
end

function ShopController.start()
	player:GetAttributeChangedSignal("InMatch"):Connect(function()
		if player:GetAttribute("InMatch") == true and gui then
			ShopController.close() -- the match begins: nothing may cover it
		end
	end)
	Net.get("MatchEvent").OnClientEvent:Connect(function(kind: string)
		if gui and (kind == "Roulette" or kind == "Entrance") then
			ShopController.close()
		end
	end)
	Net.get("ShopState").OnClientEvent:Connect(ShopController.feed)
end

return ShopController

--!strict
-- The shop and inventory window (StarterGui.Shop, built by builders/menus.luau).
-- Loja: every hero (buy / equip), every variant (no buying: variants come from the draw, but
-- their skins can be bought). Inventário: owned heroes and every variant, owned skins to equip.
-- Emotes: owned ones go in and out of the wheel; ShopEmotes draws that tab.
-- A hero skin can be viewed before owning the hero, but only bought after it (the server checks).
-- The client only asks (ShopAction); prices, ownership and balance are decided by ShopService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local HeroData = require(Config:WaitForChild("HeroData"))
local VariantData = require(Config:WaitForChild("VariantData"))
local SkinData = require(Config:WaitForChild("SkinData"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local RigPreview = require(Shared:WaitForChild("Lobby"):WaitForChild("RigPreview"))
local Theme = require(Shared:WaitForChild("Ui"):WaitForChild("Theme"))
local Motion = require(Shared:WaitForChild("Ui"):WaitForChild("Motion"))
local ShopEmotes = require(script.Parent:WaitForChild("ShopEmotes"))

local player = Players.LocalPlayer

local ShopController = {}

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

local T = Theme.color
local C = {
	text = T.cream,
	muted = T.muted,
	amber = T.amber,
	ink = T.ink,
	off = T.enamel,
}

local KINDS: { [string]: { label: string, text: string } } = {
	dash = { label = "Avanço", text = "Avança rápido para fechar a distância ou escapar." },
	area = { label = "Área", text = "Acerta todos que estiverem perto de você." },
	projectile = { label = "Disparo", text = "Ataque à distância na direção da mira." },
	pull = { label = "Puxão", text = "Puxa o alvo para perto e abre a defesa dele." },
	shield = { label = "Defesa", text = "Segura o dano por um instante." },
	bolts = { label = "Rajada", text = "Vários lasers seguidos, na direção da mira. Esquenta os olhos." },
	beam = { label = "Raio", text = "Segure para manter. Corta prédios e, mirando no chão, faz planar. Esquenta muito os olhos." },
	thrust = { label = "Impulso", text = "Toque: explode o chão e salta. Segure: plana em cima do laser. Esquenta os olhos." },
	metalThrow = { label = "Arremesso", text = "Segure para puxar um carro e mirar, solte para jogar. Sem carro por perto, joga sucata." },
	metalBall = { label = "Esfera", text = "Segure para juntar carros e sucata. Quanto mais tempo, maior a esfera e o dano." },
	metalRide = { label = "Voo", text = "Sobe em um carro e voa. Aperte de novo para jogar o carro." },
	skyfall = { label = "Destruição", text = "Arranca até dois prédios próximos e derruba no lugar marcado." },
	status = { label = "Efeito", text = "Muda o ritmo da luta por alguns segundos." },
}
local SLOT_KEYS = { "Q", "E", "R", "G" }

local gui: ScreenGui
local snapshot: Snapshot = { credits = 0, free = false, ownedHeroes = {}, ownedSkins = {}, equippedHero = "", equippedSkins = {}, ownedEmotes = {}, emoteWheel = {} }
local mode: "Shop" | "Inventory" = "Shop"
local tab: "Hero" | "Variant" | "Emote" = "Hero"
local view: "list" | "details" | "skins" = "list"
local selected: string? = nil
local selectedSkin: string? = nil -- a SkinDef id, or "Default"
local toastToken = 0
local figures: { [Instance]: { posed: RigPreview.Posed, key: string } } = {} -- what stands in each picture
local yaw, wantedYaw = RigPreview.YAW, RigPreview.YAW -- the big figure's
local confirmAction: (() -> ())? = nil

local function el(name: string): any
	local found = gui:FindFirstChild(name, true)
	assert(found, `Shop element missing: {name}`)
	return found
end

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

local HEROES = sorted(HeroData)
local VARIANTS = sorted(VariantData)

local function defOf(id: string?): any
	if id == nil then
		return nil
	end
	return (HeroData :: any)[id] or (VariantData :: any)[id]
end

local function isHero(id: string): boolean
	return (HeroData :: any)[id] ~= nil
end

local function owned(id: string): boolean
	return snapshot.ownedHeroes[id] == true
end

local function listed(): { any }
	if tab == "Variant" then
		return VARIANTS
	end
	if mode == "Shop" then
		return HEROES
	end
	local out = {}
	for _, def in HEROES do
		if owned(def.id) then
			table.insert(out, def)
		end
	end
	return out
end

local function skinsFor(ownerId: string): { any }
	local out = {}
	for _, skin in SkinData.forOwner(ownerId) do
		if mode == "Shop" or snapshot.ownedSkins[skin.id] == true then
			table.insert(out, skin)
		end
	end
	return out
end

local function equippedSkinOf(ownerId: string): any
	local id = snapshot.equippedSkins[ownerId]
	return if id then SkinData.ById[id] else nil
end

-- Small helpers ------------------------------------------------------------------------------------

local function toast(text: string)
	toastToken += 1
	local token = toastToken
	local t = el("ShopToast") :: TextButton
	(el("ToastText") :: TextLabel).Text = text
	t.Visible = true
	t.Position = UDim2.new(0.5, 0, 0, 36)
	Motion.to(t, Theme.motion.toastIn, { Position = UDim2.new(0.5, 0, 0, 56) }, Enum.EasingStyle.Quint)
	task.delay(3, function()
		if token == toastToken then
			Motion.to(t, Theme.motion.toastOut, { Position = UDim2.new(0.5, 0, 0, 36) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In, function()
				if token == toastToken then
					t.Visible = false
				end
			end)
		end
	end)
end

-- hover colours by button kind (the builder stores the kind as an attribute)
local function hoverColors(b: GuiButton): { idle: Color3, hover: Color3 }
	local kind = b:GetAttribute("Kind")
	if kind == "primary" then
		return { idle = T.amber, hover = T.amberHi }
	elseif kind == "plain" then
		return { idle = T.enamel, hover = T.enamelHi }
	end
	return { idle = T.well, hover = T.enamelHi }
end

local function paintFigure(view: Instance?, palette: any, look: { string }?, flies: boolean?, rigName: string?)
	if view == nil or palette == nil or not view:IsA("ViewportFrame") then
		return
	end
	figures[view] = { posed = RigPreview.live(view, palette, look, flies, rigName), key = "" }
end

-- The big figure is kept while it shows the same body, so it does not jump back to the front at every click.
local function paintAside(palette: any, look: { string }?, flies: boolean?, rigName: string?, key: string)
	local frame = el("RigView") :: ViewportFrame
	local now = figures[frame]
	if now == nil or now.key ~= key or now.posed.rig.Parent == nil then
		figures[frame] = { posed = RigPreview.live(frame, palette, look, flies, rigName), key = key }
		yaw, wantedYaw = RigPreview.YAW, RigPreview.YAW
	end
end

-- Every open figure breathes; the big one also turns with the finger. Cards run at half the rate.
local odd = false
local function stepFigures(dt: number)
	if gui == nil or not gui.Enabled then
		return
	end
	odd = not odd
	local pose = RigPreview.idle(if Motion.reduced() then 0 else os.clock())
	yaw += (wantedYaw - yaw) * (1 - math.exp(-14 * dt))
	for frame, f in figures do
		if frame.Parent == nil or f.posed.rig.Parent == nil then
			figures[frame] = nil
		elseif frame.Name == "RigView" then
			if (el("Aside") :: Frame).Visible then
				f.posed.turn(yaw)
				f.posed.set(pose)
			end
		elseif odd then
			f.posed.set(pose)
		end
	end
end

-- A finger (or the mouse) that starts on `frame` turns what stands in it: onTurn(radians).
local function bindTurn(frame: GuiObject, onTurn: (by: number) -> ())
	local finger: InputObject? = nil
	local lastX = 0
	frame.InputBegan:Connect(function(input)
		if finger == nil and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			finger, lastX = input, input.Position.X
		end
	end)
	local function moved(input: InputObject)
		local f = finger
		if f and (input == f or (f.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)) then
			onTurn((input.Position.X - lastX) / math.max(frame.AbsoluteSize.X, 1) * math.pi * 1.5) -- across the frame = most of a turn
			lastX = input.Position.X
		end
	end
	UserInputService.InputChanged:Connect(moved)
	UserInputService.TouchMoved:Connect(moved)
	UserInputService.InputEnded:Connect(function(input)
		local f = finger
		if f and (input == f or input.UserInputType == f.UserInputType) then
			finger = nil
		end
	end)
end

local function setButton(button: TextButton, enabled: boolean)
	button.Active = enabled
	button.AutoButtonColor = false
	local label = button:FindFirstChild("Label") :: TextLabel?
	if label then
		label.TextTransparency = if enabled then 0 else 0.55
	end
end

local function fit()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local size = camera.ViewportSize
	local scale = math.clamp(math.min(size.X / 1200, size.Y / 700), 0.5, 1.3)
	for _, d in gui:GetDescendants() do
		if d:IsA("UIScale") and d.Name == "Fit" then
			d.Scale = scale
		end
	end
end

-- Rendering ---------------------------------------------------------------------------------------

local render: () -> ()

local function statusFor(def: any): (string, Color3, boolean)
	-- returns status text, colour, show coin
	if not isHero(def.id) then
		if mode == "Shop" then
			return "Vem no sorteio", C.muted, false
		end
		local n = #skinsFor(def.id)
		return if n == 1 then "1 skin" else `{n} skins`, C.muted, false
	end
	if owned(def.id) then
		if snapshot.equippedHero == def.id then
			return "Equipado", C.text, false
		end
		return if mode == "Shop" then "Comprado" else "Equipar", C.text, false
	end
	if snapshot.free then
		return "De graça", C.amber, false
	end
	return Format.number(def.price), if snapshot.credits >= def.price then C.amber else C.muted, true
end

local function renderCards()
	local cards = el("Cards") :: ScrollingFrame
	local template = el("CardTemplate") :: TextButton
	for _, c in cards:GetChildren() do
		if c:IsA("TextButton") and c ~= template then
			c:Destroy()
		end
	end
	for i, def in listed() do
		local card = template:Clone()
		card.Name = `Card_{def.id}`
		card.LayoutOrder = i
		card.Visible = true;
		(card:FindFirstChild("CardName") :: TextLabel).Text = def.name;
		(card:FindFirstChild("CardTag") :: TextLabel).Text = if isHero(def.id)
			then `{def.travel or (if def.flies then "Voa" else "Anda no chão")}, {def.health} de vida`
			else def.style
		local text, color, isPrice = statusFor(def)
		local status = card:FindFirstChild("CardStatus") :: TextLabel
		status.Text = if isPrice then `{text} créditos` else text
		status.TextColor3 = color
		local skin = equippedSkinOf(def.id)
		local stroke = card:FindFirstChild("Stroke") :: UIStroke
		stroke.Transparency = if def.id == selected then 0 else 1
		Motion.button(card, nil, { idle = T.well, hover = T.enamelHi })
		card.Activated:Connect(function()
			selected = def.id
			selectedSkin = nil
			render()
		end)
		card.Parent = cards
		paintFigure(card:FindFirstChild("CardView"), if skin then skin.palette else def.palette, if skin then skin.look else nil, not isHero(def.id) or def.flies == true, def.rig)
	end
end

local function renderDetails(def: any)
	(el("DetailsTitle") :: TextLabel).Text = `Golpes de {def.name}`;
	(el("HealthValue") :: TextLabel).Text = tostring(def.health)
	local moves = el("Moves") :: Frame
	local template = el("MoveTemplate") :: Frame
	for _, c in moves:GetChildren() do
		if c:IsA("Frame") and c ~= template then
			c:Destroy()
		end
	end
	for i, key in SLOT_KEYS do
		local ability = def.abilities[key]
		if ability == nil then
			continue
		end
		local row = template:Clone()
		row.Name = `Move{i}`
		row.LayoutOrder = i
		row.Visible = true
		local info = KINDS[ability.kind] or { label = ability.kind, text = "" };
		(row:FindFirstChild("MoveKey", true) :: TextLabel).Text = key
		local name = row:FindFirstChild("MoveName") :: TextLabel
		name.Text = ability.name;
		(row:FindFirstChild("KindLabel", true) :: TextLabel).Text = info.label
		local kind = row:FindFirstChild("MoveKind") :: Frame
		kind.Position = UDim2.fromOffset(82 + math.min(name.TextBounds.X, 300) + 12, 18)
		local text = ability.text or info.text
		if key == "G" then
			text ..= " Golpe especial: precisa da carga cheia."
		end
		(row:FindFirstChild("MoveText") :: TextLabel).Text = text
		if key == "G" then
			local box = row:FindFirstChild("SlotBox") :: Frame
			box.BackgroundColor3 = T.amber;
			(box:FindFirstChild("MoveKey") :: TextLabel).TextColor3 = C.ink
		end
		row.Parent = moves
		task.defer(function()
			kind.Position = UDim2.fromOffset(82 + math.min(name.TextBounds.X, 300) + 12, 18)
		end)
	end
end

local function renderSkins(def: any)
	(el("SkinsTitle") :: TextLabel).Text = `Skins de {def.name}`
	local list = skinsFor(def.id)
	local total = #SkinData.forOwner(def.id)
	;(el("SkinCount") :: TextLabel).Text = if total == 0 then "Só o visual padrão" elseif mode == "Shop" then `{total} disponíveis` else `{#list} de {total}`
	local grid = el("SkinGrid") :: ScrollingFrame
	local template = el("SkinCardTemplate") :: TextButton
	for _, c in grid:GetChildren() do
		if c:IsA("TextButton") and c ~= template then
			c:Destroy()
		end
	end
	local entries: { any } = {}
	if mode == "Inventory" or total == 0 then
		table.insert(entries, { id = "Default", name = "Padrão", theme = "O visual original.", rarity = nil, palette = def.palette })
	end
	for _, skin in list do
		table.insert(entries, skin)
	end
	local equippedId = snapshot.equippedSkins[def.id] or "Default"
	for i, skin in entries do
		local card = template:Clone()
		card.Name = `Skin_{skin.id}`
		card.LayoutOrder = i
		card.Visible = true;
		(card:FindFirstChild("Rarity") :: TextLabel).Text = if skin.rarity then (SkinData.RarityName[skin.rarity] or skin.rarity) else "Padrão"
		;(card:FindFirstChild("Rarity") :: TextLabel).TextColor3 = if skin.rarity == "Legendary" then C.amber else C.muted;
		(card:FindFirstChild("SkinName") :: TextLabel).Text = skin.name;
		(card:FindFirstChild("SkinTheme") :: TextLabel).Text = skin.theme or ""
		local status = card:FindFirstChild("SkinStatus") :: TextLabel
		local have = skin.id == "Default" or snapshot.ownedSkins[skin.id] == true
		if equippedId == skin.id then
			status.Text, status.TextColor3 = "Equipada", C.text
		elseif have then
			status.Text, status.TextColor3 = if mode == "Shop" then "Comprada" else "Equipar", C.text
		elseif isHero(def.id) and not owned(def.id) then
			status.Text, status.TextColor3 = `{Format.number(skin.price)}, precisa do herói`, C.muted
		else
			status.Text, status.TextColor3 = if snapshot.free then "De graça" else `{Format.number(skin.price)} créditos`, C.amber
		end
		local stroke = card:FindFirstChild("Stroke") :: UIStroke
		stroke.Transparency = if skin.id == selectedSkin then 0 else 1
		Motion.button(card, nil, { idle = T.well, hover = T.enamelHi })
		card.Activated:Connect(function()
			selectedSkin = skin.id
			render()
		end)
		card.Parent = grid
		paintFigure(card:FindFirstChild("CardView"), skin.palette, skin.look, not isHero(def.id) or def.flies == true, def.rig)
	end
	local empty = el("EmptyNote") :: Frame
	empty.Visible = mode == "Inventory" and #list == 0 and total > 0
	grid.Position = UDim2.fromOffset(0, if empty.Visible then 140 else 56)
	grid.Size = UDim2.new(1, 0, 1, if empty.Visible then -140 else -56)
end

local function ask(what: string, title: string, price: number, onYes: () -> ())
	if snapshot.free then
		onYes() -- nothing to spend, nothing to confirm
		return
	end
	(el("ConfirmWhat") :: TextLabel).Text = what;
	(el("ConfirmTitle") :: TextLabel).Text = title;
	(el("ConfirmPrice") :: TextLabel).Text = Format.number(price);
	(el("ConfirmLeft") :: TextLabel).Text = `Sobram {Format.number(snapshot.credits - price)}`
	confirmAction = onYes;
	(el("Confirm") :: Frame).Visible = true
	local box = el("ConfirmBox") :: Frame
	Motion.open(box, UDim2.fromScale(0.5, 0.5))
end

local function send(action: string, kind: string, id: string)
	Net.get("ShopAction"):FireServer(action, kind, id)
end

local function renderAction(def: any)
	local button = el("ActionButton") :: TextButton
	local label = el("ActionLabel") :: TextLabel
	local sub = el("ActionSub") :: TextLabel
	local enabled, primary = true, true
	local onClick: (() -> ())? = nil

	if view == "skins" and selectedSkin then
		local skinId = selectedSkin :: string
		local skin = SkinData.ById[skinId]
		local equippedId = snapshot.equippedSkins[def.id] or "Default"
		if skinId == equippedId then
			label.Text, sub.Text, enabled = "Equipada", "É o visual que você usa agora", false
		elseif skinId == "Default" or snapshot.ownedSkins[skinId] == true then
			label.Text, sub.Text = "Equipar skin", if isHero(def.id) then "Vale a partir da próxima partida" else "Vale quando você cair com esta variante"
			onClick = function()
				if skinId == "Default" then
					send("Equip", "SkinDefault", def.id)
				else
					send("Equip", "Skin", skinId)
				end
			end
		elseif skin and isHero(def.id) and not owned(def.id) then
			label.Text, sub.Text, enabled = "Compre o herói antes", `Esta skin só vende para quem tem {def.name}`, false
		elseif skin then
			local short = if snapshot.free then 0 else skin.price - snapshot.credits
			label.Text = if snapshot.free then "Pegar de graça" else `Comprar por {Format.number(skin.price)}`
			sub.Text = if snapshot.free then "Loja de graça ligada no menu de teste" elseif short > 0 then `Faltam {Format.number(short)} créditos` else `Você tem {Format.number(snapshot.credits)}`
			enabled = short <= 0
			onClick = function()
				ask("Comprar skin", skin.name, skin.price, function()
					send("Buy", "Skin", skin.id)
				end)
			end
		end
	elseif isHero(def.id) then
		if not owned(def.id) then
			local short = if snapshot.free then 0 else def.price - snapshot.credits
			label.Text = if snapshot.free then "Pegar de graça" else `Comprar por {Format.number(def.price)}`
			sub.Text = if snapshot.free then "Loja de graça ligada no menu de teste" elseif short > 0 then `Faltam {Format.number(short)} créditos` else `Você tem {Format.number(snapshot.credits)}`
			enabled = short <= 0
			onClick = function()
				ask("Comprar herói", def.name, def.price, function()
					send("Buy", "Hero", def.id)
				end)
			end
		elseif snapshot.equippedHero == def.id then
			label.Text, sub.Text, enabled = "Equipado", "Você entra na próxima partida com ele", false
		else
			label.Text, sub.Text = "Equipar", "Vale a partir da próxima partida"
			onClick = function()
				send("Equip", "Hero", def.id)
			end
		end
	else
		label.Text, sub.Text, enabled, primary = "Vem no sorteio", "Variante não se compra. Skins para ela, sim.", false, false
	end

	button.Active = enabled
	button.BackgroundColor3 = if enabled and primary then T.amber else T.enamel
	button:SetAttribute("Kind", if enabled and primary then "primary" else "plain")
	label.TextColor3 = if enabled and primary then C.ink else C.muted
	sub.TextColor3 = if enabled and primary then C.ink else C.muted
	button:SetAttribute("Enabled", enabled)
	ShopController._action = onClick
end

local function renderAside(def: any)
	local team = el("TeamLine") :: TextLabel
	if isHero(def.id) then
		team.Text = `Herói, {string.lower(def.travel or (if def.flies then "voa" else "anda no chão"))}`
		team.BackgroundColor3 = T.hero
	else
		team.Text = `Variante, {string.lower(def.style)}`
		team.BackgroundColor3 = T.variant
	end
	(el("AsideName") :: TextLabel).Text = def.name;
	(el("AsideDesc") :: TextLabel).Text = def.description or ""
	local skin = equippedSkinOf(def.id)
	;(el("SkinLine") :: TextLabel).Text = if skin then `Usando a skin {skin.name}` else ""
	local previewSkin = if view == "skins" and selectedSkin and selectedSkin ~= "Default" then SkinData.ById[selectedSkin :: string] else nil
	local shown = if previewSkin then previewSkin
		elseif view == "skins" and selectedSkin == "Default" then nil
		else skin
	local palette = if shown then shown.palette else def.palette
	local flies = not isHero(def.id) or def.flies == true
	paintAside(palette, if shown then shown.look else nil, flies, def.rig, `{def.id} {if shown then shown.id else "Default"}`)
	setButton(el("DetailsButton"), view ~= "details")
	setButton(el("SkinsButton"), view ~= "skins")
	renderAction(def)
end

render = function()
	(el("Title") :: TextLabel).Text = if mode == "Shop" then "Loja" else "Inventário";
	(el("OtherButton"):FindFirstChild("Label") :: TextLabel).Text = if mode == "Shop" then "Inventário" else "Loja";
	(el("ShopCredits") :: TextLabel).Text = Format.number(snapshot.credits)
	for name, active in { TabHeroes = tab == "Hero", TabVariants = tab == "Variant", TabEmotes = tab == "Emote" } do
		local t = el(name) :: TextButton;
		(t:FindFirstChild("Label") :: TextLabel).TextColor3 = if active then C.text else C.muted
		if active then
			-- the marker slides under the active tab
			local marker = el("TabMarker") :: Frame
			Motion.to(marker, 0.18, {
				Position = UDim2.fromOffset(t.Position.X.Offset, 56),
				Size = UDim2.fromOffset(t.Size.X.Offset, 3),
			}, Enum.EasingStyle.Quint)
		end
	end

	if tab == "Emote" then
		(el("ListView") :: Frame).Visible = true;
		(el("DetailsView") :: Frame).Visible = false;
		(el("SkinsView") :: Frame).Visible = false;
		(el("Aside") :: Frame).Visible = false;
		(el("Notice") :: Frame).Visible = false
		local cards = el("Cards") :: ScrollingFrame
		cards.Position, cards.Size = UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1)
		ShopEmotes.render(gui, {
			credits = snapshot.credits,
			free = snapshot.free,
			owned = snapshot.ownedEmotes,
			wheel = snapshot.emoteWheel,
			onlyOwned = mode == "Inventory",
			hero = snapshot.equippedHero,
			send = send,
			buy = function(def: any)
				ask("Comprar emote", def.name, def.price, function()
					send("Buy", "Emote", def.id)
				end)
			end,
		})
		return
	end
	ShopEmotes.hide(gui)
	local entries = listed()
	local found = false
	for _, def in entries do
		if def.id == selected then
			found = true
		end
	end
	if not found then
		local equipped = if tab == "Hero" then snapshot.equippedHero else nil
		selected = if equipped and owned(equipped) and mode == "Inventory" then equipped elseif entries[1] then entries[1].id else nil
		view = "list"
	end

	local notice = el("Notice") :: Frame
	if view == "list" then
		if tab == "Variant" then
			notice.Visible = true;
			(el("NoticeText") :: TextLabel).Text = if mode == "Shop"
				then "Variantes vêm do sorteio no começo da partida. Aqui você compra skins para elas."
				else "Equipe skins: a variante sorteada aparece com o visual escolhido."
		else
			notice.Visible = false
		end
		local cards = el("Cards") :: ScrollingFrame
		cards.Position = UDim2.fromOffset(0, if notice.Visible then 52 else 0)
		cards.Size = UDim2.new(1, 0, 1, if notice.Visible then -52 else 0)
		renderCards()
	end

	local def = defOf(selected)
	;(el("ListView") :: Frame).Visible = view == "list";
	(el("DetailsView") :: Frame).Visible = view == "details" and def ~= nil;
	(el("SkinsView") :: Frame).Visible = view == "skins" and def ~= nil;
	(el("Aside") :: Frame).Visible = def ~= nil
	if def then
		if view == "details" then
			renderDetails(def)
		elseif view == "skins" then
			renderSkins(def)
		end
		renderAside(def)
	end
end

ShopController._action = nil :: (() -> ())?

-- Opening / closing -------------------------------------------------------------------------------

function ShopController.open(which: string?, onTab: string?)
	if gui == nil then
		return
	end
	if which == "Shop" and player:GetAttribute("InMatch") == true then
		return -- the shop button only exists in the lobby; inventory works anywhere
	end
	mode = if which == "Inventory" then "Inventory" else "Shop"
	view = "list"
	selectedSkin = nil
	if onTab == "Emote" then
		tab = "Emote"
	end
	local wasOpen = gui.Enabled
	gui.Enabled = true
	fit()
	render()
	if not wasOpen then
		local scrim = el("Scrim") :: Frame
		scrim.BackgroundTransparency = 1
		Motion.to(scrim, Theme.motion.open, { BackgroundTransparency = 0.3 })
		Motion.open(el("Window") :: Frame, UDim2.fromScale(0.5, 0.5))
	end
	Net.get("ShopAction"):FireServer("Sync")
end

local closing = 0
function ShopController.close()
	if gui == nil or not gui.Enabled then
		return
	end
	closing += 1
	local token = closing
	ShopEmotes.hide(gui);
	(el("Confirm") :: Frame).Visible = false
	Motion.to(el("Scrim") :: Frame, Theme.motion.close, { BackgroundTransparency = 1 })
	Motion.close(el("Window") :: Frame, UDim2.fromScale(0.5, 0.5), function()
		if token == closing then
			gui.Enabled = false
		end
	end)
end

local function onState(data: any, result: any)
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
		toast(result.text)
	end
	if gui and gui.Enabled then
		render()
	end
end

function ShopController.start()
	gui = player:WaitForChild("PlayerGui"):WaitForChild("Shop") :: ScreenGui
	gui.Enabled = false
	for _, name in { "Confirm", "ShopToast", "CardTemplate", "SkinCardTemplate", "MoveTemplate" } do
		(el(name) :: GuiObject).Visible = false
	end
	local function on(name: string, fn: () -> ())
		(el(name) :: TextButton).Activated:Connect(fn)
	end
	on("CloseButton", ShopController.close)
	on("OtherButton", function()
		ShopController.open(if mode == "Shop" then "Inventory" else "Shop")
	end)
	on("TabHeroes", function()
		tab, view, selectedSkin = "Hero", "list", nil
		render()
	end)
	on("TabVariants", function()
		tab, view, selectedSkin = "Variant", "list", nil
		render()
	end)
	on("TabEmotes", function()
		tab, view, selectedSkin = "Emote", "list", nil
		render()
	end)
	bindTurn(el("RigView") :: GuiObject, function(by: number)
		wantedYaw += by
	end)
	bindTurn(el("EmoteView") :: GuiObject, ShopEmotes.turn)
	RunService.RenderStepped:Connect(stepFigures)
	on("EmotePlay", ShopEmotes.toggle)
	on("EmoteAction", ShopEmotes.act)
	on("DetailsButton", function()
		view = "details"
		render()
	end)
	on("SkinsButton", function()
		view, selectedSkin = "skins", nil
		render()
	end)
	on("DetailsBack", function()
		view = "list"
		render()
	end)
	on("SkinsBack", function()
		view, selectedSkin = "list", nil
		render()
	end)
	on("GoShopButton", function()
		ShopController.open("Shop")
		view = "skins"
		render()
	end)
	on("ActionButton", function()
		local action = ShopController._action
		if action and (el("ActionButton") :: TextButton):GetAttribute("Enabled") == true then
			action()
		end
	end)
	on("CancelButton", function()
		confirmAction = nil;
		(el("Confirm") :: Frame).Visible = false
	end)
	on("ConfirmButton", function()
		local action = confirmAction
		confirmAction = nil;
		(el("Confirm") :: Frame).Visible = false
		if action then
			action()
		end
	end)
	on("ShopToast", function()
		(el("ShopToast") :: TextButton).Visible = false
	end)
	for _, d in gui:GetDescendants() do
		if d:IsA("TextButton") and d.Name ~= "CardTemplate" and d.Name ~= "SkinCardTemplate" and d.Name ~= "ShopToast" then
			local b = d :: TextButton
			if b.BackgroundTransparency < 1 then
				Motion.button(b, nil, function()
					return hoverColors(b)
				end)
			else
				Motion.button(b, nil, nil)
			end
		end
	end
	player:GetAttributeChangedSignal("InMatch"):Connect(function()
		if player:GetAttribute("InMatch") == true and mode == "Shop" then
			ShopController.close()
		end
	end)
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	Net.get("ShopState").OnClientEvent:Connect(onState)
end

return ShopController

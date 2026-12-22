--!strict
-- The shop and inventory window (StarterGui.Shop, built by builders/menus.luau).
-- Loja: every hero (buy / equip), every variant (no buying: variants come from the draw, but
-- their skins can be bought). Inventário: owned heroes and every variant, owned skins to equip.
-- A hero skin can be viewed before owning the hero, but only bought after it (the server checks).
-- The client only asks (ShopAction); prices, ownership and balance are decided by ShopService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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

local player = Players.LocalPlayer

local ShopController = {}

type Snapshot = {
	credits: number,
	ownedHeroes: { [string]: boolean },
	ownedSkins: { [string]: boolean },
	equippedHero: string,
	equippedSkins: { [string]: string },
}

local C = {
	text = Color3.fromRGB(236, 234, 228),
	muted = Color3.fromRGB(154, 156, 162),
	bronze = Color3.fromRGB(196, 176, 124),
	blueText = Color3.fromRGB(143, 176, 216),
	redText = Color3.fromRGB(214, 120, 116),
	ink = Color3.fromRGB(21, 22, 26),
	aside = Color3.fromRGB(27, 29, 35),
	off = Color3.fromRGB(58, 60, 66),
}

local KINDS: { [string]: { label: string, text: string } } = {
	dash = { label = "AVANÇO", text = "Avança rápido para fechar a distância ou escapar." },
	area = { label = "ÁREA", text = "Acerta todos que estiverem perto de você." },
	projectile = { label = "PROJÉTIL", text = "Ataque à distância na direção da mira." },
	pull = { label = "PUXÃO", text = "Puxa o alvo para perto e abre a defesa dele." },
	shield = { label = "DEFESA", text = "Segura o dano por um instante." },
	status = { label = "EFEITO", text = "Muda o ritmo da luta por alguns segundos." },
}
local SLOT_KEYS = { "Q", "E", "R", "G" }

local gui: ScreenGui
local snapshot: Snapshot = { credits = 0, ownedHeroes = {}, ownedSkins = {}, equippedHero = "", equippedSkins = {} }
local mode: "Shop" | "Inventory" = "Shop"
local tab: "Hero" | "Variant" = "Hero"
local view: "list" | "details" | "skins" = "list"
local selected: string? = nil
local selectedSkin: string? = nil -- a SkinDef id, or "Default"
local yaw = math.rad(-20)
local dragging = false
local toastToken = 0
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
	task.delay(3, function()
		if token == toastToken then
			t.Visible = false
		end
	end)
end

local function paintFigure(preview: Instance, palette: any)
	local fig = preview:FindFirstChild("Figure")
	if fig == nil or palette == nil then
		return
	end
	for _, b in fig:GetChildren() do
		if b:IsA("Frame") then
			b.BackgroundColor3 = if b.Name == "Head"
				then Color3.fromRGB(196, 172, 146)
				elseif b.Name == "Band" or b.Name == "Belt" then palette.accent
				elseif b.Name == "Legs" then palette.secondary
				else palette.primary
		end
	end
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
			return "Só no sorteio", C.muted, false
		end
		local n = #skinsFor(def.id)
		return if n == 1 then "1 skin" else `{n} skins`, C.muted, false
	end
	if owned(def.id) then
		if snapshot.equippedHero == def.id then
			return "Equipado", C.bronze, false
		end
		return if mode == "Shop" then "Comprado" else "Equipar", C.text, false
	end
	return Format.number(def.price), if snapshot.credits >= def.price then C.text else C.muted, true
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
		(card:FindFirstChild("CardName") :: TextLabel).Text = string.upper(def.name);
		(card:FindFirstChild("CardTag") :: TextLabel).Text = if isHero(def.id)
			then `{def.health} de vida · {if def.flies then "Voa" else "No chão"}`
			else def.style
		local text, color, showCoin = statusFor(def)
		local status = card:FindFirstChild("CardStatus") :: TextLabel
		status.Text = text
		status.TextColor3 = color
		status.Position = UDim2.fromOffset(if showCoin then 30 else 10, 142);
		(card:FindFirstChild("Coin") :: Frame).Visible = showCoin
		local skin = equippedSkinOf(def.id)
		paintFigure(card:FindFirstChild("Preview") :: Frame, if skin then skin.palette else def.palette)
		local stroke = card:FindFirstChild("Stroke") :: UIStroke
		stroke.Color = if def.id == selected then C.bronze else Color3.new(1, 1, 1)
		stroke.Transparency = if def.id == selected then 0.2 else 0.9
		card.Activated:Connect(function()
			selected = def.id
			selectedSkin = nil
			render()
		end)
		card.Parent = cards
	end
end

local function renderDetails(def: any)
	(el("DetailsTitle") :: TextLabel).Text = `GOLPES DE {string.upper(def.name)}`;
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
		local info = KINDS[ability.kind] or { label = string.upper(ability.kind), text = "" };
		(row:FindFirstChild("MoveNum", true) :: TextLabel).Text = tostring(i);
		(row:FindFirstChild("MoveKey", true) :: TextLabel).Text = key
		local name = row:FindFirstChild("MoveName") :: TextLabel
		name.Text = ability.name;
		(row:FindFirstChild("KindLabel", true) :: TextLabel).Text = info.label
		local kind = row:FindFirstChild("MoveKind") :: Frame
		kind.Position = UDim2.fromOffset(96 + math.min(name.TextBounds.X, 300) + 12, 20)
		local text = info.text
		if key == "G" then
			text ..= " Golpe especial: precisa da carga cheia."
		end
		(row:FindFirstChild("MoveText") :: TextLabel).Text = text
		if key == "G" then
			local box = row:FindFirstChild("SlotBox") :: Frame;
			(box:FindFirstChild("Stroke") :: UIStroke).Color = C.bronze;
			(box:FindFirstChild("MoveNum") :: TextLabel).TextColor3 = C.bronze
		end
		row.Parent = moves
		task.defer(function()
			kind.Position = UDim2.fromOffset(96 + math.min(name.TextBounds.X, 300) + 12, 20)
		end)
	end
end

local function renderSkins(def: any)
	(el("SkinsTitle") :: TextLabel).Text = `SKINS DE {string.upper(def.name)}`
	local list = skinsFor(def.id)
	local total = #SkinData.forOwner(def.id)
	;(el("SkinCount") :: TextLabel).Text = if mode == "Shop" then `{total} disponíveis` else `{#list} de {total}`
	local grid = el("SkinGrid") :: ScrollingFrame
	local template = el("SkinCardTemplate") :: TextButton
	for _, c in grid:GetChildren() do
		if c:IsA("TextButton") and c ~= template then
			c:Destroy()
		end
	end
	local entries: { any } = {}
	if mode == "Inventory" then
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
		(card:FindFirstChild("Rarity") :: TextLabel).Text = if skin.rarity then string.upper(SkinData.RarityName[skin.rarity] or skin.rarity) else "PADRÃO"
		;(card:FindFirstChild("Rarity") :: TextLabel).TextColor3 = if skin.rarity == "Legendary" then C.bronze else C.muted;
		(card:FindFirstChild("SkinName") :: TextLabel).Text = skin.name;
		(card:FindFirstChild("SkinTheme") :: TextLabel).Text = skin.theme or ""
		local status = card:FindFirstChild("SkinStatus") :: TextLabel
		local coinFrame = card:FindFirstChild("Coin") :: Frame
		local have = skin.id == "Default" or snapshot.ownedSkins[skin.id] == true
		if equippedId == skin.id then
			status.Text, status.TextColor3, coinFrame.Visible = "Equipada", C.bronze, false
		elseif have then
			status.Text, status.TextColor3, coinFrame.Visible = if mode == "Shop" then "Comprada" else "Equipar", C.text, false
		elseif isHero(def.id) and not owned(def.id) then
			status.Text, status.TextColor3, coinFrame.Visible = `{Format.number(skin.price)} · precisa do herói`, C.muted, true
		else
			status.Text, status.TextColor3, coinFrame.Visible = Format.number(skin.price), C.text, true
		end
		status.Position = UDim2.fromOffset(if coinFrame.Visible then 30 else 10, 186)
		paintFigure(card:FindFirstChild("Preview") :: Frame, skin.palette)
		local stroke = card:FindFirstChild("Stroke") :: UIStroke
		stroke.Color = if skin.id == selectedSkin then C.bronze else Color3.new(1, 1, 1)
		stroke.Transparency = if skin.id == selectedSkin then 0.2 else 0.9
		card.Activated:Connect(function()
			selectedSkin = skin.id
			render()
		end)
		card.Parent = grid
	end
	local empty = el("EmptyNote") :: Frame
	empty.Visible = mode == "Inventory" and #list == 0
	grid.Position = UDim2.fromOffset(0, if empty.Visible then 140 else 56)
	grid.Size = UDim2.new(1, 0, 1, if empty.Visible then -140 else -56)
end

local function ask(what: string, title: string, price: number, onYes: () -> ())
	(el("ConfirmWhat") :: TextLabel).Text = what;
	(el("ConfirmTitle") :: TextLabel).Text = title;
	(el("ConfirmPrice") :: TextLabel).Text = Format.number(price);
	(el("ConfirmLeft") :: TextLabel).Text = `Saldo depois: {Format.number(snapshot.credits - price)}`
	confirmAction = onYes;
	(el("Confirm") :: Frame).Visible = true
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
			label.Text, sub.Text, enabled = "EQUIPADA", "Você usa este visual", false
		elseif skinId == "Default" or snapshot.ownedSkins[skinId] == true then
			label.Text, sub.Text = "EQUIPAR SKIN", if isHero(def.id) then "Vale a partir da próxima partida" else "Vale quando cair com esta variante"
			onClick = function()
				if skinId == "Default" then
					send("Equip", "SkinDefault", def.id)
				else
					send("Equip", "Skin", skinId)
				end
			end
		elseif skin and isHero(def.id) and not owned(def.id) then
			label.Text, sub.Text, enabled = "COMPRE O HERÓI ANTES", `Skin de {def.name}: só depois do herói`, false
		elseif skin then
			local short = skin.price - snapshot.credits
			label.Text = "COMPRAR SKIN"
			sub.Text = if short > 0 then `Faltam {Format.number(short)} créditos` else `{Format.number(skin.price)} créditos`
			enabled = short <= 0
			onClick = function()
				ask("COMPRAR SKIN", skin.name, skin.price, function()
					send("Buy", "Skin", skin.id)
				end)
			end
		end
	elseif isHero(def.id) then
		if not owned(def.id) then
			local short = def.price - snapshot.credits
			label.Text = "COMPRAR"
			sub.Text = if short > 0 then `Faltam {Format.number(short)} créditos` else `{Format.number(def.price)} créditos`
			enabled = short <= 0
			onClick = function()
				ask("COMPRAR HERÓI", def.name, def.price, function()
					send("Buy", "Hero", def.id)
				end)
			end
		elseif snapshot.equippedHero == def.id then
			label.Text, sub.Text, enabled = "EQUIPADO", "Você entra na partida com este herói", false
		else
			label.Text, sub.Text = "EQUIPAR", "Vale a partir da próxima partida"
			onClick = function()
				send("Equip", "Hero", def.id)
			end
		end
	else
		label.Text, sub.Text, enabled, primary = "SÓ NO SORTEIO", "Variantes não são compradas: compre skins para elas", false, false
	end

	button.Active = enabled
	button.BackgroundColor3 = if enabled and primary then C.bronze else C.off
	label.TextColor3 = if enabled and primary then C.ink else C.muted
	sub.TextColor3 = if enabled and primary then Color3.fromRGB(60, 54, 40) else C.muted
	button:SetAttribute("Enabled", enabled)
	ShopController._action = onClick
end

local function renderAside(def: any)
	local team = el("TeamLine") :: TextLabel
	if isHero(def.id) then
		team.Text = if def.flies then "HERÓI · VOA" else "HERÓI · NO CHÃO"
		team.TextColor3 = C.blueText
	else
		team.Text = `VARIANTE · {string.upper(def.style)}`
		team.TextColor3 = C.redText
	end
	(el("AsideName") :: TextLabel).Text = string.upper(def.name);
	(el("AsideDesc") :: TextLabel).Text = def.description or ""
	local skin = equippedSkinOf(def.id)
	;(el("SkinLine") :: TextLabel).Text = if skin then `Visual: {skin.name}` else ""
	local previewSkin = if view == "skins" and selectedSkin and selectedSkin ~= "Default" then SkinData.ById[selectedSkin :: string] else nil
	local palette = if previewSkin then previewSkin.palette
		elseif view == "skins" and selectedSkin == "Default" then def.palette
		elseif skin then skin.palette
		else def.palette
	RigPreview.show(el("RigView") :: ViewportFrame, palette, yaw)
	setButton(el("DetailsButton"), view ~= "details")
	setButton(el("SkinsButton"), view ~= "skins")
	renderAction(def)
end

render = function()
	(el("Title") :: TextLabel).Text = if mode == "Shop" then "LOJA" else "INVENTÁRIO";
	(el("OtherButton"):FindFirstChild("Label") :: TextLabel).Text = if mode == "Shop" then "INVENTÁRIO" else "LOJA";
	(el("ShopCredits") :: TextLabel).Text = Format.number(snapshot.credits)
	for name, active in { TabHeroes = tab == "Hero", TabVariants = tab == "Variant" } do
		local t = el(name) :: TextButton;
		(t:FindFirstChild("Underline") :: Frame).Visible = active;
		(t:FindFirstChild("Label") :: TextLabel).TextColor3 = if active then C.text else C.muted
	end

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

function ShopController.open(which: string?)
	if gui == nil then
		return
	end
	if which == "Shop" and player:GetAttribute("InMatch") == true then
		return -- the shop button only exists in the lobby; inventory works anywhere
	end
	mode = if which == "Inventory" then "Inventory" else "Shop"
	view = "list"
	selectedSkin = nil
	gui.Enabled = true
	fit()
	render()
	Net.get("ShopAction"):FireServer("Sync")
end

function ShopController.close()
	if gui then
		gui.Enabled = false;
		(el("Confirm") :: Frame).Visible = false
	end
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
		ownedHeroes = set(data.ownedHeroes),
		ownedSkins = set(data.ownedSkins),
		equippedHero = if type(data.equippedHero) == "string" then data.equippedHero else "",
		equippedSkins = if type(data.equippedSkins) == "table" then data.equippedSkins else {},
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
	local function turn(by: number)
		yaw += by
		local rig = (el("RigView") :: ViewportFrame):FindFirstChild("PreviewRig") :: Model?
		if rig then
			rig:PivotTo(CFrame.Angles(0, yaw, 0))
		end
	end
	on("RotateLeft", function()
		turn(-math.rad(45))
	end)
	on("RotateRight", function()
		turn(math.rad(45))
	end)
	local preview = el("RigView") :: ViewportFrame
	preview.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			turn(input.Delta.X * 0.012)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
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

--!strict
-- Phone and tablet controls: a movement stick, a jump button and the fight buttons
-- (Golpe, Bloquear, Esquivar, Q, E, R, G) of StarterGui.TouchControls (builders/hud.luau).
-- Touch movement is Scriptable (CharacterService), so this stick drives Humanoid:Move itself.
-- Shown when the device is touch-first, or when the "Controles de toque" setting says so.
-- Other controllers listen to TouchController.action(name, down) and read moveVector().
--
-- Rustudio reports touches as MouseButton1 on some builds, so a press is a Touch OR a
-- MouseButton1 that starts on a control, and Activated is a fallback for taps.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DriveConfig = require(Shared:WaitForChild("Config"):WaitForChild("DriveConfig"))
local EconomyConfig = require(Shared:WaitForChild("Config"):WaitForChild("EconomyConfig"))
local AbilityKit = require(Shared:WaitForChild("Combat"):WaitForChild("AbilityKit"))
local Teams = require(Shared:WaitForChild("Combat"):WaitForChild("Teams"))
local HeroData = require(Shared:WaitForChild("Config"):WaitForChild("HeroData"))
local VariantData = require(Shared:WaitForChild("Config"):WaitForChild("VariantData"))
local Theme = require(Shared:WaitForChild("Ui"):WaitForChild("Theme"))

local SettingsController = require(script.Parent:WaitForChild("SettingsController"))

local player = Players.LocalPlayer

local TouchController = {}

local actionEvent = Instance.new("BindableEvent")
TouchController.action = actionEvent.Event -- (name: string, down: boolean)

local gui: ScreenGui
local mode = "Auto" -- setting: "Auto" | "On" | "Off"
local sawTouch = false
local active = false
local stick = Vector2.zero -- -1..1, y up = forward
local held: { [string]: boolean } = {}
local stickInput: InputObject? = nil
local stickByMouse = false
local stickCenter = Vector2.zero
local fingers: { [InputObject]: boolean } = {} -- touches that began on a button
local atWheel = false
local lifted = false -- riding along on a flying hero's car
local refreshLabels: () -> ()
local placeCar: () -> ()
local STICK_RADIUS = 52 -- design px (scaled by TouchFit)

local function find(name: string): any
	return gui:FindFirstChild(name, true)
end

local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end

function TouchController.isActive(): boolean
	return active
end

function TouchController.isHeld(name: string): boolean
	return active and held[name] == true
end

-- Stick as a world-space move direction (flat, camera-relative), zero when idle.
function TouchController.moveVector(): Vector3
	if not active or stick.Magnitude < 0.12 then
		return Vector3.zero
	end
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return Vector3.zero
	end
	local look = camera.CFrame.LookVector
	local right = camera.CFrame.RightVector
	local f = Vector3.new(look.X, 0, look.Z)
	local r = Vector3.new(right.X, 0, right.Z)
	f = if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
	r = if r.Magnitude > 1e-3 then r.Unit else Vector3.new(1, 0, 0)
	local v = f * stick.Y + r * stick.X
	return if v.Magnitude > 1 then v.Unit else v
end

-- The stick as the thumb holds it (x right, y up).
function TouchController.stick(): Vector2
	return if active then stick else Vector2.zero
end

-- Is this finger on one of our controls (so it does not turn the camera)?
function TouchController.owns(input: InputObject): boolean
	return input == stickInput or fingers[input] == true
end

-- At the wheel the pad keeps only what works there: the handbrake (the jump button) and AbilityKit.atWheel.
function TouchController.setDriveMode(on: boolean)
	atWheel = on
	if gui == nil then
		return
	end
	for _, name in { "TouchM1", "TouchBlock", "TouchDash" } do
		local button = find(name) :: GuiButton?
		if button then
			button.Visible = not on
		end
	end
	local jump = find("TouchJump") :: GuiButton?
	local title = jump and jump:FindFirstChild("Title") :: TextLabel?
	if title then
		title.TextWrapped = true
		title.Text = if on then "Freio\nde mão" else "Pular"
	end
	placeCar()
	refreshLabels()
end

-- Riding along on someone's car: only the shots and the way off stay (the jump button lets go).
function TouchController.setLiftMode(on: boolean)
	lifted = on
	if gui == nil then
		return
	end
	for _, name in { "TouchM1", "TouchBlock", "TouchDash" } do
		local button = find(name) :: GuiButton?
		if button then
			button.Visible = not on
		end
	end
	local jump = find("TouchJump") :: GuiButton?
	local title = jump and jump:FindFirstChild("Title") :: TextLabel?
	if title then
		title.Text = if on then "Soltar" else "Pular"
	end
	refreshLabels()
end

-- While flying, Esquivar becomes Impulso (brass, like the primary button).
function TouchController.setFlightMode(on: boolean)
	if gui == nil then
		return
	end
	local dash = find("TouchDash") :: GuiButton?
	if dash == nil then
		return
	end
	local title = dash:FindFirstChild("Title") :: TextLabel?
	if title then
		title.Text = if on then "Impulso" else "Esquivar"
		title.TextColor3 = if on then Theme.color.ink else Theme.color.cream
	end
	dash.BackgroundColor3 = if on then Theme.color.amber else Theme.color.enamel
	dash.BackgroundTransparency = if on then 0.08 else 0.2
end

-- On a web Bloquear pulls the line in and Esquivar lets it out.
function TouchController.setWebMode(on: boolean, wall: boolean?)
	if gui == nil then
		return
	end
	for name, words in { TouchBlock = { "Recolher", "Bloquear" }, TouchDash = { "Alongar", "Esquivar" }, TouchJump = { "Soltar", "Pular" } } do
		local button = find(name) :: GuiButton?
		local title = button and button:FindFirstChild("Title") :: TextLabel?
		if title and not atWheel and not lifted then
			title.Text = if wall and name ~= "TouchBlock" then (if name == "TouchDash" then "Soltar" else "Saltar") elseif on then words[1] else words[2]
		end
	end
end

-- The touch controls are laid out for a 390 px tall screen; the stick, hint and pad together are about 600 px wide.
function TouchController.scaleFor(size: Vector2): number
	return math.clamp(math.min(size.Y / 390, size.X / 600), 0.6, 1.5)
end

-- Where the car buttons go: a row at the very top of the screen, right of the match bar. Neither thumb is there: the
-- left one steers, the right one fights and drags the camera over the rest of the right side. Getting in and out
-- share one spot; lifting is beside it. `size` = the screen; returns px: left edge of each, and their top.
local CAR_W, CAR_H, CAR_GAP, CAR_TOP = 120, 56, 8, 6 -- design px, as in builders/hud.luau
function TouchController.carSpots(size: Vector2): { seat: number, lift: number, top: number }
	local s = TouchController.scaleFor(size)
	local bar = 8 + 392 * math.max(math.min(size.X / 1280, size.Y / 720), 0.46) + 8 -- HUD.MatchTop on a phone
	local left = math.max(size.X / 2 - (CAR_W + CAR_GAP / 2) * s, bar)
	return { seat = math.floor(left), lift = math.floor(left + (CAR_W + CAR_GAP) * s), top = CAR_TOP }
end

-- The first free px under that row (the news banner and the shift lock go below it).
function TouchController.underCarRow(size: Vector2): number
	return math.ceil(CAR_TOP + CAR_H * TouchController.scaleFor(size) + 6)
end

function placeCar()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local spots = TouchController.carSpots(camera.ViewportSize)
	for name, x in { DriveGroup = spots.seat, GrabGroup = spots.lift } do
		local group = find(name) :: Frame?
		if group then
			group.AnchorPoint = Vector2.zero
			group.Position = UDim2.fromOffset(x, spots.top)
		end
	end
end

local CAR_TEXT = {
	grab = "Pegar carro", throw = "Arremessar",
	offer = "Dar carona", cancel = "Recolher a mão", release = "Soltar carona", accept = "Aceitar carona", ask = "Pedir carona", drop = "Soltar e saltar",
} :: { [string]: string } -- the rest: DriveConfig.say

-- lift: "hidden" | "grab" (a car is close) | "throw" (one is in the hands), flying on a car "offer" | "cancel" | "release";
-- seat: "hidden" | "enter" | "steal" | "exit", with a flying hero "accept" | "ask" | "drop". kind: of the vehicle.
function TouchController.setCar(lift: string, seat: string, kind: string?)
	if gui == nil then
		return
	end
	for name, state in { GrabGroup = lift, DriveGroup = seat } do
		local group = find(name) :: Frame?
		if group then
			group.Visible = state ~= "hidden"
			local title = group:FindFirstChild("Title", true) :: TextLabel?
			if title and state ~= "hidden" then
				title.Text = CAR_TEXT[state] or DriveConfig.say(state, kind)
			end
		end
	end
	placeCar()
end

local function wantActive(): boolean
	if mode == "On" then
		return true
	elseif mode == "Off" then
		return false
	end
	if sawTouch then
		return true
	end
	local preferred = false
	pcall(function()
		preferred = (UserInputService :: any).PreferredInput == Enum.PreferredInput.Touch
	end)
	return UserInputService.TouchEnabled and (preferred or not UserInputService.KeyboardEnabled)
end

local function fit()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local size = camera.ViewportSize
	local scale = TouchController.scaleFor(size)
	for _, d in gui:GetDescendants() do
		if d:IsA("UIScale") and d.Name == "TouchFit" then
			d.Scale = scale
		end
	end
	placeCar()
end

local function releaseStick()
	stickInput = nil
	stickByMouse = false
	stick = Vector2.zero
	local knob = find("Knob") :: Frame?
	if knob then
		knob.Position = UDim2.fromScale(0.5, 0.5)
	end
end

local function letGo()
	releaseStick()
	for name in held do
		if held[name] then
			held[name] = false
			actionEvent:Fire(name, false)
		end
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:Move(Vector3.zero, false)
	end
end

-- A full screen is open (Cover): the buttons are away, but this is still a phone to the HUD.
local function refreshCover()
	local covered = player:GetAttribute("Covered") == true
	gui.Enabled = active and not covered
	if covered and active then
		letGo()
	end
end

local function setActive(on: boolean)
	if on == active then
		return
	end
	active = on
	refreshCover()
	if not on then
		letGo()
	end
	player:SetAttribute("TouchControls", on) -- read by the HUD for its phone layout
end

function TouchController.refresh()
	if gui then
		setActive(wantActive())
	end
end

function TouchController.setMode(value: string)
	mode = if value == "On" or value == "Off" then value else "Auto"
	TouchController.refresh()
end

-- Labels of the ability buttons follow the character the player is using.
function refreshLabels()
	if gui == nil then
		return
	end
	local id = player:GetAttribute("CharacterId")
	local team = Teams.of(player)
	local def: any = nil
	if player:GetAttribute("InMatch") and team == "Variant" then
		def = VariantData[id]
	elseif player:GetAttribute("InMatch") and team == "Hero" then
		def = HeroData[id]
	else
		def = HeroData[player:GetAttribute("EquippedHero") or EconomyConfig.DefaultHero]
	end
	for _, slot in { "Q", "E", "R", "G" } do
		local button = find(`Touch{slot}`) :: TextButton?
		local nameLabel = button and button:FindFirstChild("AbilityName") :: TextLabel?
		if nameLabel then
			local ability = def and def.abilities[slot]
			nameLabel.Text = if ability then ability.name else ""
		end
	end
	-- the lobby is the player, not the hero: no abilities and no flight there
	local inMatch = player:GetAttribute("InMatch") == true
	for _, slot in { "Q", "E", "R", "G" } do
		local button = find(`Touch{slot}`) :: GuiButton?
		if button then
			local ability = def and def.abilities[slot]
			local kind = if ability then AbilityKit.get(ability, slot).kind else ""
			button.Visible = inMatch and (not atWheel or AbilityKit.atWheel(kind)) and (not lifted or AbilityKit.onLift(kind))
		end
	end
	local hint = find("HintGroup") :: Frame?
	if hint then
		hint.Visible = inMatch and not atWheel and not lifted
	end
end

-- Cooldown shades and the special's charge on the buttons.
local function refreshCooldowns()
	local now = Workspace:GetServerTimeNow()
	for _, slot in { "Q", "E", "R" } do
		local button = find(`Touch{slot}`) :: TextButton?
		local shade = button and button:FindFirstChild("Shade") :: Frame?
		local count = button and button:FindFirstChild("Count") :: TextLabel?
		if shade and count then
			local readyAt = player:GetAttribute(`Cooldown_{slot}`)
			local left = if type(readyAt) == "number" then readyAt - now else 0
			shade.Visible = left > 0
			count.Text = if left > 0 then (if left >= 10 then tostring(math.ceil(left)) else string.format("%.1f", left)) else ""
		end
	end
	local g = find("TouchG") :: TextButton?
	local fill = g and g:FindFirstChild("Charge") :: Frame?
	if fill then
		local charge = player:GetAttribute("Charge")
		local c = if type(charge) == "number" then math.clamp(charge, 0, 1) else 0
		fill.Size = UDim2.new(1, 0, c, 0)
		fill.BackgroundColor3 = if c >= 1 then Theme.color.amberHi else Theme.color.amber
	end
end

local function bindButton(button: GuiButton, name: string)
	local lastDown = -math.huge
	local face = button:FindFirstChild("Face") :: Frame?
	local function setDown(down: boolean)
		if held[name] == down then
			return
		end
		held[name] = down
		if face then
			face.BackgroundTransparency = if down then 0.55 else 1
		end
		actionEvent:Fire(name, down)
	end
	button.InputBegan:Connect(function(input)
		if active and isPress(input) then
			fingers[input] = true
			lastDown = os.clock()
			setDown(true)
		end
	end)
	button.InputEnded:Connect(function(input)
		if isPress(input) then
			if held[name] then
				lastDown = os.clock() -- Activated comes right after a long press: it is the same press
			end
			setDown(false)
		end
	end)
	button.MouseLeave:Connect(function()
		if held[name] then
			setDown(false)
		end
	end)
	button.Activated:Connect(function()
		if active and os.clock() - lastDown > 0.35 then
			-- the engine gave a tap without InputBegan: count it as a press and release
			setDown(true)
			task.delay(0.08, setDown, false)
		end
	end)
end

-- A button that only answers a real tap: the finger comes up where it went down. One that slides away was meant for
-- the camera, so it presses nothing.
TouchController.TAP_SLIDE = 14 -- px
TouchController.TAP_SECONDS = 0.7
function TouchController.isTap(slide: number, seconds: number): boolean
	return slide <= TouchController.TAP_SLIDE and seconds <= TouchController.TAP_SECONDS
end

local function bindTap(button: GuiButton, name: string)
	local face = button:FindFirstChild("Face") :: Frame?
	local press: { input: InputObject, from: Vector3, at: number }? = nil
	local lastTouch, lastFire = -math.huge, -math.huge
	local function light(on: boolean)
		if face then
			face.BackgroundTransparency = if on then 0.55 else 1
		end
	end
	local function drop()
		if press then
			fingers[press.input] = nil
			lastTouch = os.clock()
		end
		press = nil
		light(false)
	end
	local function fire()
		if not active or os.clock() - lastFire < 0.35 then
			return -- some builds report one tap twice, as a touch and as a mouse button
		end
		lastFire = os.clock()
		actionEvent:Fire(name, true)
		actionEvent:Fire(name, false)
	end
	button.InputBegan:Connect(function(input)
		if active and isPress(input) then
			drop()
			press = { input = input, from = input.Position, at = os.clock() }
			fingers[input] = true
			light(true)
		end
	end)
	local function moved(input: InputObject)
		local p = press
		if p and (input == p.input or (p.input.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)) then
			if (input.Position - p.from).Magnitude > TouchController.TAP_SLIDE then
				drop()
			end
		end
	end
	UserInputService.InputChanged:Connect(moved)
	UserInputService.TouchMoved:Connect(moved)
	UserInputService.InputEnded:Connect(function(input)
		local p = press
		if p and (input == p.input or (input.UserInputType == Enum.UserInputType.MouseButton1 and p.input.UserInputType == input.UserInputType)) then
			local ok = TouchController.isTap((input.Position - p.from).Magnitude, os.clock() - p.at)
			drop()
			if ok then
				fire()
			end
		end
	end)
	button.Activated:Connect(function()
		if press == nil and os.clock() - lastTouch > 0.35 then
			fire() -- the engine gave a tap without InputBegan
		end
	end)
end

local function updateStick(pos: Vector2)
	local zoneScale = (find("TouchFit") :: UIScale?)
	local radius = STICK_RADIUS * (if zoneScale then zoneScale.Scale else 1)
	local offset = pos - stickCenter
	if offset.Magnitude > radius then
		offset = offset.Unit * radius
	end
	stick = Vector2.new(offset.X / radius, -offset.Y / radius)
	local knob = find("Knob") :: Frame?
	local base = find("StickBase") :: Frame?
	if knob and base then
		local size = base.AbsoluteSize
		knob.Position = UDim2.new(0.5, offset.X * size.X / (2 * radius), 0.5, offset.Y * size.Y / (2 * radius))
	end
end

local function bindStick()
	local zone = find("StickZone") :: GuiObject
	local base = find("StickBase") :: GuiObject
	zone.InputBegan:Connect(function(input)
		if not active or stickInput ~= nil or not isPress(input) then
			return
		end
		stickInput = input
		stickByMouse = input.UserInputType == Enum.UserInputType.MouseButton1
		stickCenter = base.AbsolutePosition + base.AbsoluteSize / 2
		local p = input.Position
		updateStick(Vector2.new(p.X, p.Y))
	end)
	local function moved(input: InputObject)
		if stickInput == nil then
			return
		end
		if input == stickInput or (stickByMouse and input.UserInputType == Enum.UserInputType.MouseMovement) then
			local p = input.Position
			updateStick(Vector2.new(p.X, p.Y))
		end
	end
	UserInputService.InputChanged:Connect(moved)
	UserInputService.TouchMoved:Connect(function(input)
		moved(input)
	end)
	UserInputService.InputEnded:Connect(function(input)
		fingers[input] = nil
		if stickInput and (input == stickInput or (stickByMouse and input.UserInputType == Enum.UserInputType.MouseButton1)) then
			releaseStick()
		end
	end)
end

function TouchController.start()
	gui = player:WaitForChild("PlayerGui"):WaitForChild("TouchControls") :: ScreenGui
	gui.Enabled = false
	for _, name in { "M1", "Block", "Dash", "Jump", "Q", "E", "R", "G" } do
		local button = find(`Touch{name}`) :: GuiButton?
		if button then
			bindButton(button, name)
		end
	end
	for _, name in { "Grab", "Drive" } do
		local button = find(`Touch{name}`) :: GuiButton?
		if button then
			bindTap(button, name)
		end
	end
	bindStick()
	UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch and not sawTouch then
			sawTouch = true
			TouchController.refresh()
		end
	end)
	UserInputService.LastInputTypeChanged:Connect(TouchController.refresh)
	player:GetAttributeChangedSignal("Covered"):Connect(refreshCover)
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	for _, attr in { "CharacterId", "Team", "InMatch", "EquippedHero" } do
		player:GetAttributeChangedSignal(attr):Connect(refreshLabels)
	end
	-- the stick and the jump button drive the humanoid while the controls are shown
	RunService.RenderStepped:Connect(function()
		if not active or atWheel then
			return
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			humanoid:Move(TouchController.moveVector(), false)
			if held.Jump then
				humanoid.Jump = true
			end
		end
	end)
	task.spawn(function()
		while gui.Parent do
			if active then
				refreshCooldowns()
			end
			task.wait(0.1)
		end
	end)
	mode = SettingsController.get("touchControls") or "Auto"
	SettingsController.changed:Connect(function(key: string, value: any)
		if key == "touchControls" then
			TouchController.setMode(value)
		end
	end)
	fit()
	refreshLabels()
	TouchController.refresh()
end

return TouchController

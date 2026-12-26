--!strict
-- Emotes on this client: the wheel (StarterGui.EmoteWheel) with its button beside the shift lock, the key B
-- (or d-pad left), leaving an emote by moving, and the music of everyone dancing nearby.
--
-- The wheel: B opens it and B, Escape or a click outside closes it. Holding B, pointing at a place and
-- letting go also works. A place starts its emote; an empty one opens the inventory; the dial stops the dance.
-- The poses come from RigAnimator (character attributes Emote, EmoteAt); EmoteService decides.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = Shared:WaitForChild("Combat")
local EmoteData = require(Shared:WaitForChild("Config"):WaitForChild("EmoteData"))
local EmotePose = require(Combat:WaitForChild("EmotePose"))
local RigAnimator = require(Combat:WaitForChild("RigAnimator"))
local EmoteSound = require(Shared:WaitForChild("Lobby"):WaitForChild("EmoteSound"))
local RigPreview = require(Shared:WaitForChild("Lobby"):WaitForChild("RigPreview"))
local Motion = require(Shared:WaitForChild("Ui"):WaitForChild("Motion"))
local Theme = require(Shared:WaitForChild("Ui"):WaitForChild("Theme"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))

local HudController = require(script.Parent:WaitForChild("HudController"))
local MovementController = require(script.Parent:WaitForChild("MovementController"))
local SettingsController = require(script.Parent:WaitForChild("SettingsController"))
local ShopController = require(script.Parent:WaitForChild("ShopController"))

local player = Players.LocalPlayer

local EmoteController = {}

local KEY = Enum.KeyCode.B
local HOLD = 0.25 -- seconds the key must be down for letting go to choose
local HEAR = 130 -- studs
local T = Theme.color

local gui: ScreenGui
local open = false
local over: number? = nil
local angle = 0 -- of the hand, degrees; keeps counting so it always takes the short way
local pressedAt = 0
local closing = 0
local sounds: { [Model]: { id: string, staged: boolean, sound: Sound? } } = {}
local lastScan = 0

local function part(name: string): any
	local found = gui:FindFirstChild(name, true)
	assert(found, `EmoteWheel element missing: {name}`)
	return found
end

local function wheel(): { string }
	return EmoteData.unpack(player:GetAttribute("EmoteWheel"))
end

local function dancing(): EmoteData.EmoteDef?
	local character = player.Character
	local id = character and character:GetAttribute("Emote")
	return if type(id) == "string" then EmoteData.ById[id] else nil
end

-- The wheel ----------------------------------------------------------------------------------------

local function paint()
	local ids = wheel()
	for i = 1, EmoteData.SLOTS do
		local slot = part(`Slot{i}`) :: TextButton
		local full = ids[i] ~= ""
		local on = over == i
		local color = if full then (if on then T.cream else T.enamel) else (if on then T.enamelHi else T.well)
		slot.BackgroundTransparency = if full or on then 0 else 0.28
		Motion.to(slot, Theme.motion.hover, { BackgroundColor3 = color });
		(slot:FindFirstChild("SlotName") :: TextLabel).TextColor3 = if full and on then T.ink else T.cream
	end
	local name, sub = part("DialName") :: TextLabel, part("DialSub") :: TextLabel
	local now = dancing()
	if over then
		local def = EmoteData.ById[ids[over]]
		name.Text = if def then def.name else "Lugar vazio"
		sub.Text = if def then "Dançar" else "Escolher no inventário"
	else
		name.Text = if now then now.name else "Emotes"
		sub.Text = if now then "Parar de dançar" else "Escolha um"
	end
	(part("Hand") :: Frame).Visible = over ~= nil
end

local function point(i: number?)
	if over == i then
		return
	end
	local was = over
	over = i
	if i then
		local goal = (i - 1) * 45
		local hand = part("Hand") :: Frame
		if was == nil then
			angle = goal
			hand.Rotation = goal
		else
			angle += (goal - angle + 180) % 360 - 180
			Motion.to(hand, 0.14, { Rotation = angle }, Enum.EasingStyle.Quint)
		end
	end
	paint()
end

local function fill()
	local ids = wheel()
	local body = ShopController.emoteBody(player:GetAttribute("EquippedHero"))
	for i = 1, EmoteData.SLOTS do
		local slot = part(`Slot{i}`) :: TextButton
		local def = EmoteData.ById[ids[i]]
		local view = slot:FindFirstChild("SlotView") :: ViewportFrame
		local name = slot:FindFirstChild("SlotName") :: TextLabel
		local empty = slot:FindFirstChild("SlotEmpty") :: TextLabel
		view.Visible, name.Visible, empty.Visible = def ~= nil, def ~= nil, def == nil
		local key = if def then `{def.id} {body.id}` else ""
		if view:GetAttribute("Shows") ~= key then
			view:SetAttribute("Shows", key)
			if def then
				name.Text = def.name
				RigPreview.showPosed(view, body.palette, body.rig, true).set(EmotePose.at(def.clip, def.still))
			end
		end
	end
end

local function fit()
	local camera = Workspace.CurrentCamera
	if camera then
		local size = camera.ViewportSize;
		(part("WheelFit") :: UIScale).Scale = math.clamp(math.min(size.X / 480, size.Y / 464), 0.5, 1.1)
	end
end

function EmoteController.close()
	if not open then
		return
	end
	open = false
	over = nil
	closing += 1
	local token = closing
	MovementController.freeMouse(false)
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil
	end
	Motion.to(part("Back") :: TextButton, Theme.motion.close, { BackgroundTransparency = 1 })
	Motion.close(part("Wheel") :: Frame, UDim2.fromScale(0.5, 0.5), function()
		if token == closing then
			gui.Enabled = false
		end
	end)
end

function EmoteController.open()
	if open or player:GetAttribute("Covered") or player:GetAttribute("AtWheel") or player:GetAttribute("Lifted") then
		return
	end
	open = true
	closing += 1
	over = nil
	gui.Enabled = true
	fit()
	fill()
	paint()
	MovementController.freeMouse(true)
	local back = part("Back") :: TextButton
	back.BackgroundTransparency = 1
	Motion.to(back, Theme.motion.open, { BackgroundTransparency = 0.58 })
	Motion.open(part("Wheel") :: Frame, UDim2.fromScale(0.5, 0.5))
end

local function pick(i: number)
	local id = wheel()[i]
	EmoteController.close()
	if id == "" then
		ShopController.open("Inventory", "Emote")
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and (humanoid.FloorMaterial == Enum.Material.Air or (character :: Model):GetAttribute("Flying") == true) then
		HudController.notice("Pise no chão para dançar")
		return
	end
	Net.get("Emote"):FireServer("Play", id)
end

local function stopDancing()
	local character = player.Character
	if character and character:GetAttribute("Emote") then
		character:SetAttribute("Emote", nil) -- at once on this screen; the server clears it for the others
		Net.get("Emote"):FireServer("Stop")
	end
end

-- Music ---------------------------------------------------------------------------------------------

local function drop(model: Model)
	local s = sounds[model]
	sounds[model] = nil
	local sound = s and s.sound
	if sound then
		Motion.to(sound, 0.3, { Volume = 0 }, nil, nil, function()
			sound:Destroy()
		end)
	end
end

local function hear()
	local camera = Workspace.CurrentCamera
	local ear = if camera then camera.CFrame.Position else Vector3.zero
	local now = Workspace:GetServerTimeNow()
	for model in RigAnimator.tracked() do
		local id = model:GetAttribute("Emote")
		local def = if type(id) == "string" then EmoteData.ById[id] else nil
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		local s = sounds[model]
		-- the own dance on its stage (EditController) moves the camera away from the body: heard flat, not from there
		local staged = def ~= nil and def.show ~= nil and model == player.Character and player:GetAttribute("EmoteShow") == true
		if def == nil or root == nil or (not staged and (root.Position - ear).Magnitude > HEAR) then
			if s then
				drop(model)
			end
			continue
		end
		if s and (s.id ~= def.id or s.staged ~= staged) then
			drop(model)
			s = nil
		end
		if s == nil then
			s = { id = def.id, staged = staged, sound = EmoteSound.new(def, if staged then player:WaitForChild("PlayerGui") else root) }
			sounds[model] = s :: any
		end
		local sound = (s :: any).sound :: Sound?
		if sound then
			EmoteSound.follow(sound, def, now - (model:GetAttribute("EmoteAt") or now), SettingsController.get("musicVolume"))
		end
	end
	for model in sounds do
		if RigAnimator.tracked()[model] == nil then
			drop(model)
		end
	end
end

-- Start ----------------------------------------------------------------------------------------------

local function onHeartbeat()
	local character = player.Character
	if character and character:GetAttribute("Emote") then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid and (humanoid.MoveDirection.Magnitude > 0.1 or humanoid.Jump) then
			stopDancing()
		end
	end
	local t = os.clock()
	if t - lastScan > 0.1 then
		lastScan = t
		hear()
	end
end

function EmoteController.start()
	local playerGui = player:WaitForChild("PlayerGui")
	gui = playerGui:WaitForChild("EmoteWheel") :: ScreenGui
	gui.Enabled = false
	for i = 1, EmoteData.SLOTS do
		local slot = part(`Slot{i}`) :: TextButton
		slot.MouseEnter:Connect(function()
			point(i)
		end)
		slot.SelectionGained:Connect(function()
			point(i)
		end)
		slot.MouseLeave:Connect(function()
			if over == i then
				point(nil)
			end
		end)
		slot.Activated:Connect(function()
			if open then
				pick(i)
			end
		end)
	end
	local dial = part("Dial") :: TextButton
	Motion.button(dial, nil, { idle = T.enamel, hover = T.enamelHi })
	dial.Activated:Connect(function()
		stopDancing()
		EmoteController.close()
	end);
	(part("Back") :: TextButton).Activated:Connect(EmoteController.close)

	local squares = playerGui:WaitForChild("ShiftLock", 10)
	local button = squares and squares:FindFirstChild("EmoteToggle", true) :: GuiButton?
	if button then
		Motion.button(button, nil, { idle = T.enamel, hover = T.enamelHi })
		button.Activated:Connect(function()
			if open then
				EmoteController.close()
			else
				EmoteController.open()
			end
		end)
		local key = button:FindFirstChild("Key") :: TextLabel
		local function showKey()
			key.Visible = UserInputService.KeyboardEnabled and player:GetAttribute("TouchControls") ~= true
			button.Visible = player:GetAttribute("AtWheel") ~= true and player:GetAttribute("Lifted") ~= true
		end
		player:GetAttributeChangedSignal("TouchControls"):Connect(showKey)
		player:GetAttributeChangedSignal("AtWheel"):Connect(showKey)
		player:GetAttributeChangedSignal("Lifted"):Connect(showKey)
		showKey()
	end

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if input.KeyCode == Enum.KeyCode.Escape then
			EmoteController.close()
			return
		end
		if processed or (input.KeyCode ~= KEY and input.KeyCode ~= Enum.KeyCode.DPadLeft) then
			return
		end
		if open then
			EmoteController.close()
			return
		end
		pressedAt = os.clock()
		EmoteController.open()
		if open and input.KeyCode == Enum.KeyCode.DPadLeft then
			GuiService.SelectedObject = part("Slot1") :: GuiObject
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == KEY and open and over and os.clock() - pressedAt > HOLD then
			pick(over)
		end
	end)
	for _, name in { "InMatch", "AtWheel", "Lifted" } do
		player:GetAttributeChangedSignal(name):Connect(EmoteController.close)
	end
	player:GetAttributeChangedSignal("EmoteWheel"):Connect(function()
		if open then
			fill()
			paint()
		end
	end)
	player.CharacterAdded:Connect(EmoteController.close)
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	RunService.Heartbeat:Connect(onHeartbeat)
end

return EmoteController

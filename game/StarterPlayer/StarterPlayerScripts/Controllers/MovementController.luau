--!strict
-- Running and shift lock.
--
-- Running: pushing towards where the camera looks (W, or the stick forward) runs at
-- CombatConfig.Speed.runMult; sideways and backwards walk. The walk speed itself comes from the
-- server (character attribute WalkBase: slower while blocking, swinging or stunned); running only
-- multiplies it, and never while blocking or stunned. Other players see it from the speed alone
-- (RigAnimator switches to the run cycle).
--
-- Shift lock: the Shift key or the button of StarterGui.ShiftLock (the engine's own shift lock
-- icon, rbxasset://textures/ui/mouseLock_off.png / _on.png). The body turns with the camera, the
-- camera sits over the right shoulder, and on a mouse the cursor is held in the centre. Works on
-- touch too (the body follows the camera you drag). In flight FlightController faces the camera.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = Shared:WaitForChild("Combat")
local CombatConfig = require(Combat:WaitForChild("CombatConfig"))
local CombatRules = require(Combat:WaitForChild("CombatRules"))
local Teams = require(Shared:WaitForChild("Combat"):WaitForChild("Teams"))

local TouchController = require(script.Parent:WaitForChild("TouchController"))

local player = Players.LocalPlayer

local MovementController = {}

local ICON_OFF = "rbxasset://textures/ui/mouseLock_off.png"
local ICON_ON = "rbxasset://textures/ui/mouseLock_on.png"
local LOCKED_CURSOR = "rbxasset://textures/MouseLockedCursor.png"
local SHOULDER = Vector3.new(1.75, 0.25, 0)

local locked = false
local mouseFree = false -- a menu over the fight needs the cursor (the emote wheel)
local running = false
local gui: ScreenGui? = nil

function MovementController.isLocked(): boolean
	return locked
end

-- Lets go of the cursor while shift lock stays on.
function MovementController.freeMouse(on: boolean)
	mouseFree = on
	if on then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIcon = ""
	end
end

-- Something else turns the body for `seconds` (a variant's move): shift lock waits.
local yieldUntil = 0
function MovementController.yield(seconds: number)
	yieldUntil = os.clock() + seconds
end

function MovementController.isRunning(): boolean
	return running
end

local function flying(character: Model): boolean
	return character:GetAttribute("Flying") == true
end

local function refreshButton()
	if gui == nil then
		return
	end
	local button = gui:FindFirstChild("Toggle", true) :: GuiButton?
	local icon = button and button:FindFirstChild("Icon") :: ImageLabel?
	if icon then
		icon.Image = if locked then ICON_ON else ICON_OFF
	end
end

-- Where the button sits: under the credits on a phone (the corners hold the stick and the pad),
-- above the bottom-right hints on a computer. Sized like the touch buttons on a phone.
local function place()
	if gui == nil then
		return
	end
	local frame = gui:FindFirstChild("Holder") :: Frame?
	local scale = frame and frame:FindFirstChild("LockFit") :: UIScale?
	local camera = Workspace.CurrentCamera
	if frame == nil or scale == nil or camera == nil then
		return
	end
	local size = camera.ViewportSize
	if TouchController.isActive() then
		frame.AnchorPoint = Vector2.new(1, 0)
		-- under the car buttons' row and the news banner (at most 24 px tall there)
		frame.Position = UDim2.new(1, -8, 0, TouchController.underCarRow(size) + 26)
		scale.Scale = TouchController.scaleFor(size)
	else
		-- same scale as the HUD; sits just above the key hints (208 px tall, 20 px from the bottom)
		local s = math.clamp(math.min(size.X / 1280, size.Y / 720), 0.7, 1.35)
		frame.AnchorPoint = Vector2.new(1, 1)
		frame.Position = UDim2.new(1, -18, 1, -math.floor(20 + 208 * s + 10))
		scale.Scale = s
	end
end

function MovementController.setLocked(on: boolean)
	on = on and not player:GetAttribute("AtWheel") and not player:GetAttribute("Lifted")
	locked = on
	refreshButton()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not on then
		if humanoid then
			humanoid.CameraOffset = Vector3.zero
			if character and not flying(character) then
				humanoid.AutoRotate = true
			end
		end
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIcon = ""
	end
end

local function onRender()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = Workspace.CurrentCamera
	if character == nil or humanoid == nil or root == nil or camera == nil or humanoid.Health <= 0 or player:GetAttribute("AtWheel") or player:GetAttribute("Lifted") then
		return
	end
	local look = camera.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	flatLook = if flatLook.Magnitude > 1e-3 then flatLook.Unit else Vector3.new(0, 0, -1)
	local inAir = flying(character)
	local stunned = (character:GetAttribute("StunUntil") or 0) > Workspace:GetServerTimeNow()
	local frozen = (character:GetAttribute("FrozenUntil") or 0) > Workspace:GetServerTimeNow()
	local knocked = frozen or humanoid.PlatformStand or (character:GetAttribute("KnockUntil") or 0) > Workspace:GetServerTimeNow()

	-- running
	local move = if TouchController.isActive() then TouchController.moveVector() else humanoid.MoveDirection
	running = not inAir and not stunned and character:GetAttribute("Blocking") ~= true and CombatRules.isRunning(move, flatLook)
	local base = character:GetAttribute("WalkBase")
	if type(base) ~= "number" then
		base = (CombatConfig.Speed :: any)[Teams.of(character) or "Lobby"] or CombatConfig.Speed.Lobby
	end
	local speed = (base :: number) * (if running then CombatConfig.Speed.runMult else 1)
	if player:GetAttribute("GettingOut") or frozen then
		speed, running = 0, false -- still coming out of the car (DriveController)
	end
	if math.abs(humanoid.WalkSpeed - speed) > 0.01 then
		humanoid.WalkSpeed = speed
	end

	-- shift lock
	if locked then
		humanoid.CameraOffset = SHOULDER
		if not TouchController.isActive() and not mouseFree then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
			UserInputService.MouseIcon = LOCKED_CURSOR
		end
		if not inAir and not knocked and os.clock() > yieldUntil then
			humanoid.AutoRotate = false
			root.CFrame = CFrame.lookAt(root.Position, root.Position + flatLook)
		end
	end
end

function MovementController.start()
	-- the engine's own shift lock option would fight this one (and Rustudio has none)
	pcall(function()
		(StarterPlayer :: any).EnableMouseLockOption = false
	end)
	local playerGui = player:WaitForChild("PlayerGui")
	gui = playerGui:WaitForChild("ShiftLock", 10) :: ScreenGui?
	if gui then
		gui.Enabled = true
		local button = gui:FindFirstChild("Toggle", true) :: GuiButton?
		if button then
			button.Activated:Connect(function()
				MovementController.setLocked(not locked)
			end)
		end
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
			MovementController.setLocked(not locked)
		end
	end)
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	end
	player:GetAttributeChangedSignal("TouchControls"):Connect(place)
	player.CharacterAdded:Connect(function()
		running = false
		task.defer(MovementController.setLocked, locked) -- re-apply to the new body
	end)
	RunService:BindToRenderStep("Movement", Enum.RenderPriority.Camera.Value + 2, onRender)
	place()
	refreshButton()
end

return MovementController

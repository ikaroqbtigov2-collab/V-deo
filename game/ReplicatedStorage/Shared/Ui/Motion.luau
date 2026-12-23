--!strict
-- UI motion. Motion answers the player (press, open, arrive, change) and never loops on its own,
-- except the one "ready" cue the HUD gives the ultimate. Durations come from Theme.motion.
-- With GuiService.ReducedMotionEnabled, moves and scales are set at once; fades still play.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent:WaitForChild("Theme"))

local Motion = {}

-- Called at the press of every button that uses Motion.button (SoundController puts the click here).
Motion.onPress = nil :: ((GuiButton) -> ())?

local MOVES: { [string]: boolean } = { Position = true, Size = true, Scale = true, Rotation = true }

function Motion.reduced(): boolean
	local ok, value = pcall(function()
		return (GuiService :: any).ReducedMotionEnabled
	end)
	return ok and value == true
end

-- Tweens `goal` on `instance`. `onDone` runs only if the tween finished (not if replaced).
function Motion.to(instance: Instance, duration: number, goal: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?, onDone: (() -> ())?): Tween?
	local tweened: { [string]: any } = {}
	local any = false
	local reduced = Motion.reduced()
	for property, value in goal do
		if duration <= 0 or (reduced and MOVES[property]) then
			(instance :: any)[property] = value
		else
			tweened[property] = value
			any = true
		end
	end
	if not any then
		if onDone then
			task.defer(onDone)
		end
		return nil
	end
	local info = TweenInfo.new(duration, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out)
	local tween = TweenService:Create(instance, info, tweened)
	if onDone then
		tween.Completed:Once(function(state: Enum.PlaybackState)
			if state == Enum.PlaybackState.Completed then
				onDone()
			end
		end)
	end
	tween:Play()
	return tween
end

-- The UIScale a GuiObject uses for motion (never the "Fit" one, which follows the screen size).
function Motion.scaleOf(gui: GuiObject): UIScale
	local s = gui:FindFirstChild("Motion") :: UIScale?
	if s == nil then
		local made = Instance.new("UIScale")
		made.Name = "Motion"
		made.Parent = gui
		s = made
	end
	return s :: UIScale
end

export type Colors = { idle: Color3, hover: Color3 }

-- Press and hover feedback for a button. `face` is the frame whose colour changes on hover (the
-- button itself by default). `colorsArg` is a table, or a function read at each event (for buttons
-- whose kind changes). Returns the connections; they also end when the button is destroyed.
function Motion.button(button: GuiButton, face: GuiObject?, colorsArg: any): { RBXScriptConnection }
	local scale = Motion.scaleOf(button)
	local m = Theme.motion
	local target = face or button
	local conns: { RBXScriptConnection } = {}
	local function current(): Colors?
		if type(colorsArg) == "function" then
			return colorsArg()
		end
		return colorsArg
	end
	local function setColor(which: string)
		local colors = current()
		if colors then
			Motion.to(target, m.hover, { BackgroundColor3 = if which == "hover" then colors.hover else colors.idle })
		end
	end
	table.insert(conns, button.InputBegan:Connect(function(input: InputObject)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			if button.Active then
				Motion.to(scale, m.press, { Scale = 0.95 })
				if Motion.onPress then
					Motion.onPress(button)
				end
			end
		elseif t == Enum.UserInputType.MouseMovement and button.Active then
			setColor("hover")
		end
	end))
	table.insert(conns, button.InputEnded:Connect(function(input: InputObject)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			Motion.to(scale, m.release, { Scale = 1 })
		elseif t == Enum.UserInputType.MouseMovement then
			setColor("idle")
		end
	end))
	table.insert(conns, button.SelectionGained:Connect(function()
		setColor("hover")
	end))
	table.insert(conns, button.SelectionLost:Connect(function()
		setColor("idle")
	end))
	return conns
end

-- Opens a window: the scale settles from 0.96 and the window rises 12 px into place.
function Motion.open(window: GuiObject, home: UDim2)
	local scale = Motion.scaleOf(window)
	scale.Scale = 0.96
	window.Position = home + UDim2.fromOffset(0, 12)
	Motion.to(scale, Theme.motion.open, { Scale = 1 }, Enum.EasingStyle.Quint)
	Motion.to(window, Theme.motion.open, { Position = home }, Enum.EasingStyle.Quint)
end

-- Closes a window fast, then runs `done` (to hide it) if nothing reopened it meanwhile.
function Motion.close(window: GuiObject, home: UDim2, done: () -> ())
	local scale = Motion.scaleOf(window)
	Motion.to(window, Theme.motion.close, { Position = home + UDim2.fromOffset(0, 8) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Motion.to(scale, Theme.motion.close, { Scale = 0.97 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In, done)
end

-- Rolls a number from `from` to `to`; returns a stop function. Runs only while rolling.
function Motion.count(from: number, to: number, duration: number, onStep: (value: number) -> ()): () -> ()
	if duration <= 0 or Motion.reduced() or from == to then
		onStep(to)
		return function() end
	end
	local elapsed = 0
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		local a = math.min(elapsed / duration, 1)
		local eased = 1 - (1 - a) ^ 2
		onStep(if a >= 1 then to else from + (to - from) * eased)
		if a >= 1 then
			conn:Disconnect()
		end
	end)
	return function()
		conn:Disconnect()
	end
end

return Motion

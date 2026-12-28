--!strict
-- "Configurações gráficas avançadas" (the button in Ajustes): the screen goes black, a test dummy in hero clothes comes
-- up on a lift, and every sign on the post makes him show what it does. GraphicsShow is the stage, GraphicsPost the signs;
-- here are the screen, the light, the camera, the fingers and the way out. The values are the profile's settings
-- (SettingsController.set), so whoever obeys them already does while this is open.
-- Client only. Everybody else goes on: the body stays where it was, and any other scene that takes the screen ends this one.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GraphicsConfig = require(Shared:WaitForChild("Config"):WaitForChild("GraphicsConfig"))
local EditLight = require(Shared:WaitForChild("Lobby"):WaitForChild("EditLight"))
local Cover = require(Shared:WaitForChild("Ui"):WaitForChild("Cover"))
local GraphicsPost = require(Shared:WaitForChild("Ui"):WaitForChild("GraphicsPost"))
local Kit = require(Shared:WaitForChild("Ui"):WaitForChild("Kit"))
local Motion = require(Shared:WaitForChild("Ui"):WaitForChild("Motion"))
local Maid = require(Shared:WaitForChild("Util"):WaitForChild("Maid"))
local Quality = require(Shared:WaitForChild("Util"):WaitForChild("Quality"))
local MovementController = require(script.Parent:WaitForChild("MovementController"))
local QualityController = require(script.Parent:WaitForChild("QualityController"))
local SettingsController = require(script.Parent:WaitForChild("SettingsController"))

local GraphicsController = {}

local NIGHT = Color3.fromRGB(5, 6, 6)
local STEP, FREEZE = "GraphicsShow", "GraphicsFreeze"
local REASON = "graphics"
local TAP = 9 -- pixels: more than this is a drag
local PER_PIXEL = 0.6 -- degrees

local running: { stop: (boolean?) -> (), leave: () -> () }? = nil

-- What the line under the signs says (pure; tested).
function GraphicsController.note(key: string?, value: any, low: boolean): string
	local sign = if key then GraphicsConfig.sign(key) else nil
	if sign == nil then
		return GraphicsConfig.START
	elseif key == "shadows" and value == true and low then
		return GraphicsConfig.LOW_SHADOWS
	end
	for _, o in sign.options or {} do
		if o.value == value then
			return o.note
		end
	end
	return sign.note
end

function GraphicsController.values(): { [string]: any }
	local set = {}
	for key in GraphicsConfig.DEFAULT do
		set[key] = SettingsController.get(key)
	end
	return set
end

function GraphicsController.isOpen(): boolean
	return running ~= nil
end

local function begin()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local GraphicsShow = require(Shared:WaitForChild("Lobby"):WaitForChild("GraphicsShow")) -- only now: his moves are not for everybody to load
	local maid = Maid.new()
	local calm = Motion.reduced()
	local touch = UserInputService.TouchEnabled
	local phone = touch and not UserInputService.KeyboardEnabled
	local set = GraphicsController.values()
	local gui = Kit.screen("Graphics", 60)
	local over = false

	local black = Kit.box(gui, "Black", 0, 0, 10, 10, NIGHT)
	Kit.bleed(black)
	black.Active = true -- nothing behind it is pressed meanwhile
	black.ZIndex = 5
	black.BackgroundTransparency = 1

	local oldFov, oldType = camera.FieldOfView, camera.CameraType
	local dimmed: { [PostEffect]: boolean } = {}
	local show: any = nil
	local post: GraphicsPost.Post? = nil
	local view = Kit.now(gui)
	local size = Vector2.zero

	-- `back`: to the window it came from
	local function stop(back: boolean?)
		if over then
			return
		end
		over = true
		running = nil
		RunService:UnbindFromRenderStep(STEP)
		pcall(function()
			ContextActionService:UnbindAction(FREEZE)
		end)
		maid:clean()
		if show then
			show.destroy()
			for e, on in dimmed do
				e.Enabled = on
			end
			EditLight.giveBack()
			QualityController.apply()
		end
		if post then
			post.destroy()
		end
		MovementController.freeMouse(false)
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
			GuiService.SelectedObject = nil
		end
		Cover.set(REASON, false)
		local cam = Workspace.CurrentCamera
		if cam and not Cover.on() then -- else the scene that took the screen already has the camera
			cam.FieldOfView = oldFov
			cam.CameraType = if oldType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else oldType
		end
		if back and not Cover.on() then
			SettingsController.open()
			black.Active = false
			Motion.to(black, 0.4, { BackgroundTransparency = 1 }, nil, nil, function()
				gui:Destroy()
			end)
		else
			gui:Destroy()
		end
	end

	local stage = Instance.new("TextButton") -- the whole screen behind the signs: he is touched and turned here
	stage.Name = "Tap"
	stage.Text = ""
	stage.AutoButtonColor = false
	stage.BackgroundTransparency = 1
	stage.Size = UDim2.fromScale(1, 1)
	stage.Visible = false
	stage.Parent = gui

	local function says(key: string?): string
		return GraphicsController.note(key, if key then set[key] else nil, Quality.level() == "Low")
	end
	local shown: string? = nil
	local function pick(key: string, value: any)
		local same = set[key] == value
		set[key] = value
		SettingsController.set(key, value)
		shown = key
		if post then
			post.render(set, key, says(key))
		end
		show.change(key, same)
	end
	local function leave()
		if show == nil or show.mode ~= "menu" then
			return
		end
		show.leave()
		if post then
			post.away()
		end
		local wait = if calm then 0.2 else GraphicsShow.DOWN
		task.delay(wait, function()
			if not over then
				Motion.to(black, 0.45, { BackgroundTransparency = 0 })
				task.wait(0.55)
				stop(true)
			end
		end)
	end
	local function lay(arrive: boolean)
		view = Kit.now(gui)
		size = gui.AbsoluteSize
		if post then
			post.destroy()
		end
		local made = GraphicsPost.new(gui, view, touch, {
			pick = pick,
			reset = function()
				for key, value in GraphicsConfig.DEFAULT do
					set[key] = value
					SettingsController.set(key, value)
				end
				shown = nil
				if post then
					post.render(set, nil, says(nil))
				end
				show.reset()
			end,
			done = leave,
		})
		post = made
		made.render(set, shown, says(shown))
		if arrive then
			made.arrive()
		else
			made.root.Visible = show.mode == "menu"
		end
	end
	running = { stop = stop, leave = leave }

	Cover.set(REASON, true)
	MovementController.freeMouse(true)
	pcall(function() -- his body does not walk while he chooses
		ContextActionService:BindActionAtPriority(FREEZE, function(_, state: Enum.UserInputState, input: InputObject)
			if input.KeyCode == Enum.KeyCode.ButtonB and state == Enum.UserInputState.Begin then
				leave()
			end
			return Enum.ContextActionResult.Sink
		end, false, 3000, Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Space, Enum.KeyCode.Q, Enum.KeyCode.E, Enum.KeyCode.R, Enum.KeyCode.F, Enum.KeyCode.G, Enum.KeyCode.B, Enum.KeyCode.ButtonB, Enum.KeyCode.Thumbstick1)
	end)
	Motion.to(black, 0.45, { BackgroundTransparency = 0 })

	-- fingers
	local down: { x: number, y: number, far: number, input: InputObject }? = nil
	local function free(): (number, number, number, number)
		return GraphicsPost.area(view)
	end
	maid:give(stage.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			down = { x = input.Position.X, y = input.Position.Y, far = 0, input = input }
		elseif input.KeyCode == Enum.KeyCode.ButtonA or input.KeyCode == Enum.KeyCode.Return then
			show.poke(({ "H", "T", "RA", "RL" })[math.random(4)])
		end
	end))
	maid:give(UserInputService.InputChanged:Connect(function(input: InputObject)
		local mouse = input.UserInputType == Enum.UserInputType.MouseMovement
		if show == nil or not (mouse or input.UserInputType == Enum.UserInputType.Touch) then
			return
		end
		local ax, ay = free()
		if mouse or (down and input == down.input) then
			show.watch((input.Position.X - ax) / (300 * view.scale), (ay - 60 * view.scale - input.Position.Y) / (260 * view.scale))
		end
		if down and (mouse or input == down.input) then
			local by = input.Position.X - down.x
			down.far += math.abs(by) + math.abs(input.Position.Y - down.y)
			down.x, down.y = input.Position.X, input.Position.Y
			if down.far > TAP then
				show.turn(by * PER_PIXEL)
			end
		end
	end))
	maid:give(UserInputService.InputEnded:Connect(function(input: InputObject)
		local d = down
		if d == nil or not (input.UserInputType == Enum.UserInputType.MouseButton1 or input == d.input) then
			return
		end
		down = nil
		local cam = Workspace.CurrentCamera
		if d.far <= TAP and cam and show then
			local ray = cam:ScreenPointToRay(d.x, d.y)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { show.body.folder }
			local hit = Workspace:Raycast(ray.Origin, ray.Direction * 300, params)
			if hit then
				show.poke(show.body.hits[hit.Instance] or "T")
			end
		end
	end))

	-- the black is whole: everything changes behind it
	task.delay(if calm then 0.1 else 0.55, function()
		if over then
			return
		end
		SettingsController.close()
		for _, e in Lighting:GetChildren() do
			if e:IsA("PostEffect") and not e:IsA("ColorCorrectionEffect") then
				dimmed[e] = e.Enabled
			end
		end
		local hour = EditLight.hour()
		local yaw = EditLight.apply(GraphicsShow.LIGHT)
		local sun, shade = Lighting.Brightness, Lighting.Ambient
		show = GraphicsShow.new(Workspace, GraphicsShow.SITE * CFrame.Angles(0, yaw, 0), set, { phone = phone, calm = calm })
		stage.Visible = true
		local opened, clock = false, 0
		RunService:BindToRenderStep(STEP, Enum.RenderPriority.Last.Value + 5, function(dt: number) -- after whoever else moves the camera
			local cam = Workspace.CurrentCamera
			if cam == nil or Cover.on(REASON) then
				stop()
				return
			end
			dt = math.min(dt, 0.05)
			clock += dt
			if EditLight.hour() ~= hour then -- the server changed the hour: ours again
				hour = EditLight.hour()
				task.defer(function()
					if not over then
						EditLight.apply(GraphicsShow.LIGHT)
					end
				end)
			end
			if gui.AbsoluteSize ~= size and post then
				lay(false) -- the phone was turned
			end
			if not opened and clock > (if calm then 0.2 else GraphicsShow.POST_AT) then
				opened = true
				lay(true)
			end
			if show.mode == "in" and clock > (if calm then 0.4 else GraphicsShow.MENU_AT) then
				show.mode = "menu"
				if UserInputService.GamepadEnabled and post then
					GuiService.SelectedObject = post.first()
				end
			end
			local v = cam.ViewportSize
			local ax, ay, aw, ah = free()
			local off = gui.AbsolutePosition -- a notch moves the whole layout
			local look = show.step(dt, { w = v.X, h = v.Y, x = ax + off.X, y = ay + math.max(off.Y, 0), aw = aw, ah = ah }, post ~= nil and post.busy(), down ~= nil)
			if cam.CameraType ~= Enum.CameraType.Scriptable then
				cam.CameraType = Enum.CameraType.Scriptable
			end
			cam.CFrame, cam.FieldOfView = look.cf, GraphicsShow.FOV
			Lighting.Brightness = sun * look.light
			Lighting.Ambient = Color3.new():Lerp(shade, look.light)
			Lighting.OutdoorAmbient = Lighting.Ambient
			Lighting.GlobalShadows = set.shadows
			for e in dimmed do
				e.Enabled = false
			end
			if post then
				post.tip(show.tip())
			end
		end)
		Motion.to(black, 0.45, { BackgroundTransparency = 1 }, nil, nil, function()
			black.Active = false
		end)
	end)
end

-- Opens it from the lobby or in a match, unless something else has the screen.
function GraphicsController.open()
	if running == nil and not Cover.on() then
		begin()
	end
end

function GraphicsController.close()
	if running then
		running.leave()
	end
end

function GraphicsController.start()
	SettingsController.graphics = GraphicsController.open
end

return GraphicsController

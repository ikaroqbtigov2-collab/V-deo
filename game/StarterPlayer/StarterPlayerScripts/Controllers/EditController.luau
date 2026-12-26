--!strict
-- The emote "Edit" on this screen. Whoever dances it sees it staged: their camera goes to a set of its own (EditStage) and
-- cuts on the beat, until they move, press "Parar" or are hit; the body itself stays where it is. Everybody else sees that
-- body dance, with what it holds, the cloth and the hearts (EditKit). Nothing here reaches the server: it only knows who
-- is dancing and since when (EmoteService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Lobby = Shared:WaitForChild("Lobby")
local Ui = Shared:WaitForChild("Ui")
local CharacterBuilder = require(Shared:WaitForChild("Character"):WaitForChild("CharacterBuilder"))
local Cover = require(Ui:WaitForChild("Cover"))
local EditKit = require(Lobby:WaitForChild("EditKit"))
local EditLight = require(Lobby:WaitForChild("EditLight"))
local EditScript = require(Lobby:WaitForChild("EditScript"))
local EditStage = require(Lobby:WaitForChild("EditStage"))
local EmoteData = require(Config:WaitForChild("EmoteData"))
local HeroData = require(Config:WaitForChild("HeroData")) :: any
local Kit = require(Ui:WaitForChild("Kit"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local Quality = require(Shared:WaitForChild("Util"):WaitForChild("Quality"))
local RigAnimator = require(Shared:WaitForChild("Combat"):WaitForChild("RigAnimator"))
local SkinData = require(Config:WaitForChild("SkinData")) :: any
local VariantData = require(Config:WaitForChild("VariantData")) :: any
local SettingsController = require(script.Parent:WaitForChild("SettingsController"))

local player = Players.LocalPlayer

local EditController = {}

local STEP = "HvVEditShow"
local REACH = 130 -- studs from the camera where other people's hearts are drawn

type Show = { stop: () -> () }
local running: Show? = nil
local kits: { [Model]: EditKit.Kit } = {}

local function dancing(model: Model): boolean
	local id = model:GetAttribute("Emote")
	local def = if type(id) == "string" then EmoteData.ById[id] else nil
	return def ~= nil and def.show == "edit"
end

local function elapsed(model: Model): number
	local now = Workspace:GetServerTimeNow()
	return EditScript.round(now - (model:GetAttribute("EmoteAt") or now))
end

-- The rig a body wears, if it is one of the game's.
function EditController.rigOf(model: Model): string?
	local id = model:GetAttribute("CharacterId")
	local data = if type(id) == "string" then HeroData[id] or VariantData[id] else nil
	if data == nil then
		return nil
	end
	local skin = model:GetAttribute("Skin")
	return CharacterBuilder.rigOf(data, if type(skin) == "string" then SkinData.ById[skin] else nil, player.UserId)
end

-- The picture --------------------------------------------------------------------------------------------

local function shade(parent: Instance, name: string, x: number, y: number, w: number, h: number, turn: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.new()
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	f.ZIndex = 2
	local g = Instance.new("UIGradient")
	g.Rotation = turn
	g.Parent = f
	f.Parent = parent
	return f
end

-- What lies over the 3D view: the next picture, the studio's doors and the dark corners.
function EditController.layers(gui: ScreenGui, windows: boolean): { view: ViewportFrame?, set: (look: EditStage.Look, draw: (ViewportFrame, number, number) -> number, aspect: number) -> () }
	local bleed = Instance.new("Frame")
	bleed.Name = "Lens"
	bleed.BackgroundTransparency = 1
	bleed.ClipsDescendants = true
	Kit.bleed(bleed)
	bleed.Parent = gui
	local edges = { shade(bleed, "Left", 0, 0, 0.36, 1, 0), shade(bleed, "Right", 0.64, 0, 0.36, 1, 180), shade(bleed, "Top", 0, 0, 1, 0.34, 90), shade(bleed, "Bottom", 0, 0.66, 1, 0.34, 270) }
	local view: ViewportFrame? = nil
	if windows then
		local v = Instance.new("ViewportFrame")
		v.Name = "Next"
		v.BorderSizePixel = 0
		v.AnchorPoint = Vector2.new(0.5, 0.5)
		v.Position = UDim2.fromScale(0.5, 0.5)
		v.Size = UDim2.fromScale(1, 1)
		v.ZIndex = 3
		v.Visible = false
		v.Parent = bleed
		view = v
	end
	local doors: { Frame } = {}
	for i = 1, 2 do
		local d = Instance.new("Frame")
		d.Name = "Door"
		d.BorderSizePixel = 0
		d.BackgroundColor3 = Color3.fromRGB(233, 233, 230) -- the studio's wall: they close, and the studio is there
		d.AnchorPoint = Vector2.new(if i == 1 then 0 else 1, 0)
		d.Position = UDim2.fromScale(i - 1, 0)
		d.ZIndex = 3
		d.Visible = false
		d.Parent = bleed
		doors[i] = d
	end
	local lastDark = -1
	local function corners(dark: number)
		if math.abs(dark - lastDark) < 0.004 then
			return
		end
		lastDark = dark
		for _, e in edges do
			local g = e:FindFirstChildOfClass("UIGradient") :: UIGradient
			g.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1 - dark * 0.8), NumberSequenceKeypoint.new(0.35, 1 - dark * 0.36),
				NumberSequenceKeypoint.new(0.7, 1 - dark * 0.09), NumberSequenceKeypoint.new(1, 1),
			})
		end
	end
	return {
		view = view,
		set = function(look, draw, aspect)
			local n = look.next
			local showView = view ~= nil and n ~= nil and n.kind ~= "sides"
			local dark = look.dark
			if view then
				view.Visible = showView
				if showView and n then
					dark += (draw(view, n.shot, aspect) - dark) * n.w
					if n.kind == "window" then -- opens from the middle
						local w = 0.2 + 0.84 * n.w
						view.Position, view.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(w, w)
						view.ImageTransparency = 1 - math.min(1, n.w / 0.12)
						view.BackgroundTransparency = view.ImageTransparency
					else -- comes up from below
						view.Position, view.Size = UDim2.fromScale(0.5, 1.5 - n.w), UDim2.fromScale(1, 1)
						view.ImageTransparency, view.BackgroundTransparency = 0, 0
					end
				end
			end
			for _, d in doors do
				d.Visible = n ~= nil and n.kind == "sides"
				if d.Visible and n then
					d.Size = UDim2.fromScale(0.505 * n.w, 1)
				end
			end
			corners(dark)
		end,
	}
end

-- The show -----------------------------------------------------------------------------------------------

local function calm(): boolean
	return SettingsController.get("reduceFlashes") == true or SettingsController.get("cameraShake") <= 0
end

local function begin(character: Model)
	local camera = Workspace.CurrentCamera
	if camera == nil or Cover.on() then
		return -- the train, the arrival of the variants or the result have the screen
	end
	local gui = Kit.screen("EditShow", 58)
	local frame = Kit.now(gui)
	local layers = EditController.layers(gui, Quality.level() ~= "Low")
	local stage = EditStage.new(Workspace, function(rig)
		CharacterBuilder.wear(rig, character)
	end, EditController.rigOf(character), Quality.pick(0.5, 0.7, 1), layers.view)
	local blur = Instance.new("BlurEffect")
	blur.Name = "EditBlur"
	blur.Size = 0
	blur.Parent = camera
	local oldFov, oldType = camera.FieldOfView, camera.CameraType
	local hour = EditLight.hour()
	Cover.set("edit", true)
	player:SetAttribute("EmoteShow", true)

	local over = false
	local function stop()
		if over then
			return
		end
		over = true
		running = nil
		RunService:UnbindFromRenderStep(STEP)
		stage.destroy()
		gui:Destroy()
		blur:Destroy()
		EditLight.giveBack()
		player:SetAttribute("EmoteShow", nil)
		Cover.set("edit", false)
		local cam = Workspace.CurrentCamera
		if cam and not Cover.on() then -- else the scene that took the screen already has the camera
			cam.FieldOfView = oldFov
			cam.CameraType = if oldType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else oldType
		end
	end
	running = { stop = stop }

	local root = Kit.root(gui, frame, "Stage")
	local _, right = Kit.topbar(camera.ViewportSize.X)
	local bw = Kit.by(frame, 116, 96, 96)
	Kit.button(root, "Stop", "Parar", frame.w - 16 - bw - right / frame.scale, Kit.by(frame, 16, 10, 56), bw, 44, "plain", function()
		character:SetAttribute("Emote", nil) -- at once on this screen; the server clears it for the others
		Net.get("Emote"):FireServer("Stop")
		stop()
	end)

	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Last.Value + 5, function() -- after whoever else moves the camera
		local cam = Workspace.CurrentCamera
		if cam == nil or player.Character ~= character or not dancing(character) or EditLight.hour() ~= hour or Cover.on("edit") then
			stop()
			return
		end
		local v = cam.ViewportSize
		local aspect = v.X / math.max(v.Y, 1)
		if cam.CameraType ~= Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Scriptable
		end
		local look = stage.show(elapsed(character), aspect, calm())
		cam.CFrame, cam.FieldOfView = look.cf, look.fov
		blur.Size = look.blur
		layers.set(look, stage.draw, aspect)
		stage.work()
	end)
end

function EditController.stop()
	if running then
		running.stop()
	end
end

-- Everybody else -----------------------------------------------------------------------------------------

local function others()
	local camera = Workspace.CurrentCamera
	local ear = if camera then camera.CFrame.Position else Vector3.zero
	for model in RigAnimator.tracked() do
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		local on = root ~= nil and dancing(model) and not (running ~= nil and model == player.Character) and (root.Position - ear).Magnitude < REACH
		local kit = kits[model]
		if not on or root == nil then
			if kit then
				kits[model] = nil
				kit.destroy()
			end
			continue
		end
		if kit == nil then
			kit = EditKit.new(Workspace, Quality.pick(0.25, 0.35, 0.5))
			kits[model] = kit
		end
		local floor = root.CFrame * CFrame.new(0, -3, 0)
		kit.step({ model = model, scale = model:GetAttribute("BodyScale") or 1, forward = 0 }, elapsed(model), floor, 0)
	end
	for model, kit in kits do
		if RigAnimator.tracked()[model] == nil then
			kits[model] = nil
			kit.destroy()
		end
	end
end

function EditController.start()
	RunService.RenderStepped:Connect(function()
		local character = player.Character
		if running == nil and character and dancing(character) then
			begin(character)
		end
		others()
	end)
	player.CharacterRemoving:Connect(EditController.stop)
end

return EditController

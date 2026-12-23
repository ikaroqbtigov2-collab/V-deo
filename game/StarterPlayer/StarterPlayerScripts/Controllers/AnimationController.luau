--!strict
-- The test menu's window for the moves of the bodies (Config/AnimationData, Lobby/AnimationStage): which one, how fast, on
-- whom, seen from where. Runs only while the menu is open and the window is on screen; nothing leaves this client.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnimationData = require(Shared:WaitForChild("Config"):WaitForChild("AnimationData"))
local CharacterBuilder = require(Shared:WaitForChild("Character"):WaitForChild("CharacterBuilder"))
local HeroData = require(Shared:WaitForChild("Config"):WaitForChild("HeroData"))
local VariantData = require(Shared:WaitForChild("Config"):WaitForChild("VariantData"))
local AnimationStage = require(Shared:WaitForChild("Lobby"):WaitForChild("AnimationStage"))
local RigPreview = require(Shared:WaitForChild("Lobby"):WaitForChild("RigPreview"))

local player = Players.LocalPlayer

local AnimationController = {}

AnimationController.SPEEDS = { Full = 1, Half = 0.5, Quarter = 0.25 }
local TURN = 0.011 -- radians per pixel dragged

-- What is chosen (the menu lights the buttons from here).
AnimationController.group = AnimationData[1].id
AnimationController.speed = "Full"

local index = 1
local who = 1
local yaw = 0
local clock = 0 -- seconds into the move
local window: ViewportFrame? = nil
local camera: Camera? = nil
local stage: AnimationStage.Stage? = nil
local loop: RBXScriptConnection? = nil

type Person = { id: string, name: string, palette: any, rig: string? }
local people: { Person } = {}
for _, data in { HeroData, VariantData } :: { any } do
	local list: { Person } = {}
	for id, def in data do
		table.insert(list, { id = id, name = def.name, palette = def.palette, rig = def.rig })
	end
	table.sort(list, function(a, b)
		return a.name < b.name
	end)
	table.move(list, 1, #list, #people + 1, people)
end

do
	local def = (HeroData :: any).Flare
	table.insert(people, { id = "Yourself", name = "você", palette = def.palette, rig = def.rig })
end

-- The player's own avatar is there too, once the server has it.
local function person(k: number): Person
	local p = people[k]
	if p.id ~= "Yourself" then
		return p
	end
	return { id = p.id, name = p.name, palette = p.palette, rig = CharacterBuilder.rigOf(p, { avatar = true }, if player then player.UserId else nil) }
end

local function group(): AnimationData.Group
	for _, g in AnimationData do
		if g.id == AnimationController.group then
			return g
		end
	end
	return AnimationData[1]
end

-- Texts under the window: the move, and the button that changes the body.
function AnimationController.lines(): (string, string)
	local g = group()
	return `{index} de {#g.list}: {g.list[index].name}`, `Boneco: {people[who].name}`
end

local function aim()
	local view, cam, s = window, camera, stage
	if view and cam and s then
		local size = view.AbsoluteSize
		cam.CFrame = AnimationStage.camera(s.act, if size.Y > 0 then size.X / size.Y else view.Size.X.Offset / math.max(view.Size.Y.Offset, 1), yaw)
	end
end

local function clear()
	if stage then
		stage.destroy()
		stage = nil
	end
end

local function rebuild()
	local view = window
	if view == nil or loop == nil then
		return -- built when the menu opens
	end
	clear()
	local act = AnimationStage.act(group().list[index])
	stage = AnimationStage.new(view, act, person(who), person(who % #people + 1))
	clock = 0
	aim()
end

local function onScreen(view: ViewportFrame): boolean
	local body = view.Parent
	if body == nil or not body:IsA("GuiObject") then
		return true
	end
	local top, bottom = view.AbsolutePosition.Y, view.AbsolutePosition.Y + view.AbsoluteSize.Y
	return bottom > body.AbsolutePosition.Y and top < body.AbsolutePosition.Y + body.AbsoluteSize.Y
end

-- The menu opened or closed.
function AnimationController.show(on: boolean)
	if not on then
		if loop then
			loop:Disconnect()
			loop = nil
		end
		clear() -- a detailed car is some hundred parts
		return
	end
	local view = window
	if view == nil or loop then
		return
	end
	loop = RunService.RenderStepped:Connect(function(dt: number)
		if not onScreen(view) then
			return
		elseif stage == nil then
			rebuild()
		end
		local s = stage
		if s then
			clock = (clock + dt * (AnimationController.SPEEDS :: any)[AnimationController.speed]) % s.act.seconds
			s.set(clock)
		end
	end)
end

function AnimationController.pickGroup(id: string)
	AnimationController.group = id
	index = 1
	rebuild()
end

-- -1 the one before, 1 the next, 0 again from the start.
function AnimationController.move(by: number)
	if by == 0 then
		clock = 0
		return
	end
	index = (index - 1 + by) % #group().list + 1
	rebuild()
end

function AnimationController.nextBody()
	who = who % #people + 1
	rebuild()
end

function AnimationController.mount(view: ViewportFrame)
	window = view
	local cam = Instance.new("Camera")
	cam.FieldOfView = RigPreview.FOV
	cam.Parent = view
	view.CurrentCamera = cam
	camera = cam
	view:GetPropertyChangedSignal("AbsoluteSize"):Connect(aim)
	local held: InputObject? = nil
	local lastX = 0
	view.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			held, lastX = input, input.Position.X
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if held and (input == held or (held.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)) then
			yaw -= (input.Position.X - lastX) * TURN
			lastX = input.Position.X
			aim()
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input == held or (held and input.UserInputType == held.UserInputType and input.UserInputType == Enum.UserInputType.MouseButton1) then
			held = nil
		end
	end)
end

return AnimationController

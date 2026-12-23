--!strict
-- The lobby train, on this client. The server never moves it: every client poses it locally from
-- MatchState.TrainArriveAt (server time) with TrainTimeline, so it is smooth and costs no network.
-- Participants also get the boarding shot: one straight camera move into their door
-- (player attribute TrainDoor, set by MatchService), the screen darkens as the camera goes in,
-- a "Partida" card holds over the black while the server teleports them; then the arrival of the variants
-- (EntranceController) plays, and it fades back in.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TrainTimeline = require(Shared:WaitForChild("Lobby"):WaitForChild("TrainTimeline"))
local MatchConfig = require(Shared:WaitForChild("Config"):WaitForChild("MatchConfig"))

local Cover = require(Shared:WaitForChild("Ui"):WaitForChild("Cover"))
local EntranceController = require(script.Parent:WaitForChild("EntranceController"))
local ShopController = require(script.Parent:WaitForChild("ShopController"))

local player = Players.LocalPlayer

local TrainController = {}

type Group = { rel: CFrame, first: number, last: number, dir: number }
type Car = {
	name: string,
	flip: number,
	bodyFirst: number,
	bodyLast: number,
	leaves: { Group },
	wheels: { Group },
}

local T = TrainTimeline
local LAMP_ON = Color3.fromRGB(255, 170, 60)
local LAMP_OFF = Color3.fromRGB(90, 70, 50)
local POSE_RANGE = 900 -- studs from the lobby; farther away a moving train is not posed
local BLACK_TIMEOUT = 8 -- seconds of black at most after the teleport, whatever happens
local FADE_OUT = 0.6

local state: Instance
local cars: { Car } = {}
local parts: { BasePart } = {}
local rel: { CFrame } = {} -- each part relative to its car pivot (body) or its group pivot (leaf, wheel)
local targets: { CFrame } = {}
local lamps: { BasePart } = {}
local lastKey = ""
local lampLit = false
local bulkOk = true

-- Boarding shot state
local transition: ScreenGui?
local mode: "idle" | "boarding" | "black" | "scene" | "out" = "idle"
local startCF = CFrame.identity
local blackSince = 0
local outSince = 0
local hidden: { BasePart } = {}

-- Train -----------------------------------------------------------------------------------------

local function collect(model: Instance, origin: CFrame): (number, number)
	local first = #parts + 1
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
			table.insert(rel, origin:ToObjectSpace(d.CFrame))
			table.insert(targets, d.CFrame)
			if d.Name == "DoorLamp" then
				table.insert(lamps, d)
			end
		end
	end
	return first, #parts
end

local function bind(train: Instance)
	for _, car in train:GetChildren() do
		if not car:IsA("Model") then
			continue
		end
		-- the server leaves the train at rest, so offsets are taken against the rest pivot
		local rest = T.carPivot(car.Name, 0)
		local entry: Car = {
			name = car.Name,
			flip = (car:GetAttribute("Flip") :: number?) or 1,
			bodyFirst = #parts + 1,
			bodyLast = #parts,
			leaves = {},
			wheels = {},
		}
		for _, n in { "Body", "Roof" } do
			local m = car:FindFirstChild(n)
			if m then
				local _, last = collect(m, rest)
				entry.bodyLast = last
			end
		end
		for _, folderName in { "Doors", "Wheels" } do
			local folder = car:FindFirstChild(folderName)
			if folder == nil then
				continue
			end
			for _, g in folder:GetChildren() do
				if g:IsA("Model") then
					local pivot = g:GetPivot()
					local first, last = collect(g, pivot)
					local group: Group = {
						rel = rest:ToObjectSpace(pivot),
						first = first,
						last = last,
						dir = (g:GetAttribute("Dir") :: number?) or 0,
					}
					table.insert(if folderName == "Doors" then entry.leaves else entry.wheels, group)
				end
			end
		end
		table.insert(cars, entry)
	end
end

local function pose(dx: number, open: number)
	for _, car in cars do
		local carCF = T.carPivot(car.name, dx)
		for i = car.bodyFirst, car.bodyLast do
			targets[i] = carCF * rel[i]
		end
		for _, leaf in car.leaves do
			local cf = carCF * leaf.rel * CFrame.new(leaf.dir * open * T.DOOR_SLIDE, 0, 0)
			for i = leaf.first, leaf.last do
				targets[i] = cf * rel[i]
			end
		end
		-- the axle runs along the car's z: rolling forward turns the wheel about it
		local spin = CFrame.Angles(0, 0, -dx * car.flip / T.WHEEL_RADIUS)
		for _, wheel in car.wheels do
			local cf = carCF * wheel.rel * spin
			for i = wheel.first, wheel.last do
				targets[i] = cf * rel[i]
			end
		end
	end
	if bulkOk then
		local ok = pcall(function()
			Workspace:BulkMoveTo(parts, targets, Enum.BulkMoveMode.FireCFrameChanged)
		end)
		if ok then
			return
		end
		bulkOk = false
	end
	for i, p in parts do
		p.CFrame = targets[i]
	end
end

local function setLamps(on: boolean)
	if on == lampLit then
		return
	end
	lampLit = on
	for _, lamp in lamps do
		lamp.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		lamp.Color = if on then LAMP_ON else LAMP_OFF
	end
end

local function timelineTime(): number
	local arriveAt = state:GetAttribute("TrainArriveAt")
	if type(arriveAt) ~= "number" or arriveAt <= 0 then
		return -1
	end
	return Workspace:GetServerTimeNow() - arriveAt
end

local function updateTrain(t: number)
	local dx = T.trainX(t)
	local open = T.doorOpen(t)
	setLamps(T.lampOn(t))
	local key = string.format("%.3f|%.3f", dx, open)
	if key == lastKey then
		return
	end
	if T.moving(t) then
		local camera = Workspace.CurrentCamera
		if camera and (camera.CFrame.Position - T.LOBBY_ORIGIN.Position).Magnitude > POSE_RANGE then
			return -- nobody here to see it; the key stays stale so it is posed on return
		end
	end
	lastKey = key
	pose(dx, open)
end

-- Boarding shot ---------------------------------------------------------------------------------

local function overlay(black: number, title: number)
	if transition == nil then
		return
	end
	local gui = transition :: ScreenGui
	gui.Enabled = black > 0.001
	local frame = gui:FindFirstChild("Black") :: Frame?
	if frame then
		frame.BackgroundTransparency = 1 - black
	end
	for _, name in { "Title", "Sub" } do
		local label = gui:FindFirstChild(name, true) :: TextLabel?
		if label then
			label.TextTransparency = 1 - title
		end
	end
	local rule = gui:FindFirstChild("Rule", true) :: Frame?
	if rule then
		rule.BackgroundTransparency = 1 - title
	end
end

local function setTitle()
	if transition == nil then
		return
	end
	local team = player:GetAttribute("Team")
	local sub = (transition :: ScreenGui):FindFirstChild("Sub", true) :: TextLabel?
	local rule = (transition :: ScreenGui):FindFirstChild("Rule", true) :: Frame?
	if sub then
		local who = player:GetAttribute("CharacterName")
		sub.Text = if team == "Variant"
			then (if who then `Variante: {who}` else "Variante")
			else (if who then `Herói: {who}` else "Herói")
	end
	if rule then
		rule.BackgroundColor3 = (MatchConfig.TeamColors :: any)[team] or Color3.fromRGB(238, 186, 84)
	end
end

local function showCharacter()
	for _, p in hidden do
		p.LocalTransparencyModifier = 0
	end
	table.clear(hidden)
end

local function hideCharacter()
	local character = player.Character
	if character == nil or #hidden > 0 then
		return
	end
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = 1
			table.insert(hidden, d)
		end
	end
end

local function setHud(enabled: boolean)
	Cover.set("train", not enabled)
end

local function inCity(): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (root.Position - T.LOBBY_ORIGIN.Position).Magnitude > 400
end

local function startOut()
	mode = "out"
	outSince = os.clock()
	overlay(1, 0)
	Cover.giveBackCamera()
	showCharacter()
	setHud(true)
end

local function cancel()
	mode = "idle"
	Cover.giveBackCamera()
	showCharacter()
	setHud(true)
	overlay(0, 0)
end

local function updateBoarding(t: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local door = player:GetAttribute("TrainDoor")
	local endCF = if type(door) == "string" then T.cameraEnd(door) else nil
	local phase = state:GetAttribute("Phase")

	if mode == "idle" then
		if endCF and phase == "Draft" and t >= T.CAM0 and t < T.TELEPORT then
			mode = "boarding"
			ShopController.close()
			startCF = camera.CFrame
			camera.CameraType = Enum.CameraType.Scriptable
			setTitle()
			setHud(false)
		end
		return
	end

	if mode == "boarding" then
		if endCF == nil or (phase ~= "Draft" and phase ~= "Match") then
			cancel() -- the draw was called off, or this player left the line-up
			return
		end
		local target = endCF :: CFrame
		camera.CFrame = startCF:Lerp(target, T.cameraAlpha(t))
		local head = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
		if head and (camera.CFrame.Position - head.Position).Magnitude < 5 then
			hideCharacter()
		end
		overlay(T.fade(t), T.title(t))
		if t >= T.TELEPORT or phase == "Match" then
			mode = "black"
			blackSince = os.clock()
		end
		return
	end

	if mode == "black" then
		overlay(1, T.title(t))
		local ready = phase == "Match" and player:GetAttribute("InMatch") == true and inCity()
		if ready and EntranceController.play(startOut) then
			mode = "scene" -- it has its own black, and calls startOut when it ends
			showCharacter()
			overlay(0, 0)
		elseif ready or os.clock() - blackSince > BLACK_TIMEOUT or phase == "Intermission" then
			startOut()
		end
		return
	end

	if mode == "scene" then
		return
	end

	-- out: fade back in on the player's own camera
	local a = 1 - math.clamp((os.clock() - outSince) / FADE_OUT, 0, 1)
	overlay(a, 0)
	if a <= 0 then
		mode = "idle"
	end
end

function TrainController.start()
	state = ReplicatedStorage:WaitForChild("MatchState")
	local playerGui = player:WaitForChild("PlayerGui")
	transition = playerGui:WaitForChild("Transition", 10) :: ScreenGui?
	overlay(0, 0)

	task.spawn(function()
		local lobby = Workspace:WaitForChild("Lobby", 30)
		local platform = lobby and lobby:WaitForChild("Platform", 30)
		local train = platform and platform:WaitForChild("Train", 30)
		if train == nil then
			warn("[TrainController] Lobby.Platform.Train not found; the train stays parked")
		else
			bind(train)
		end
		RunService.RenderStepped:Connect(function()
			local t = timelineTime()
			if #parts > 0 then
				updateTrain(t)
			end
			updateBoarding(t)
		end)
	end)

	player.CharacterAdded:Connect(function()
		table.clear(hidden) -- a new character starts visible
		if (mode == "black" or mode == "scene") and Workspace.CurrentCamera then
			(Workspace.CurrentCamera :: Camera).CameraType = Enum.CameraType.Scriptable
		end
	end)
end

return TrainController

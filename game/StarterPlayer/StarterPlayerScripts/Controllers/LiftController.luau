--!strict
-- The lift from this player's side (LiftService decides, LiftPose draws).
--   * as the passenger: the body lets the pilot's car carry it (no walking, no jumping, no shift lock), and the camera
--     follows the body on screen while it is pulled up, not the root, which is on the car from the first moment
--   * the row with the key: "T  Aceitar carona", "V  Oferecer carona"... On a phone the same words are on the two buttons
--     of the top edge (TouchController.setCar)
-- The player attribute Lifted is true while this player rides on someone's car.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = Shared:WaitForChild("Combat")
local DriveConfig = require(Shared:WaitForChild("Config"):WaitForChild("DriveConfig"))
local LiftConfig = require(Shared:WaitForChild("Config"):WaitForChild("LiftConfig"))
local LiftPose = require(Combat:WaitForChild("LiftPose"))
local LiftRules = require(Combat:WaitForChild("LiftRules"))
local RigAnimator = require(Combat:WaitForChild("RigAnimator"))
local Teams = require(Shared:WaitForChild("Combat"):WaitForChild("Teams"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))

local MovementController = require(script.Parent:WaitForChild("MovementController"))
local TouchController = require(script.Parent:WaitForChild("TouchController"))

local player = Players.LocalPlayer
local LiftController = {}

local carried: { BasePart } = {} -- as the pilot: the body of whoever rides along
local carriedName: string? = nil
type Ride = { character: Model, humanoid: Humanoid, root: BasePart, solid: { BasePart } }
local ride: Ride? = nil
local offUntil = 0 -- just put down: the attribute may still say Lifted

local TEXT = {
	offer = { "V", "Dar carona" },
	cancel = { "V", "Recolher a mão" },
	release = { "V", "Soltar carona" },
	accept = { "T", "Aceitar carona" },
	ask = { "T", "Pedir carona" },
	drop = { "T", "Soltar e saltar" },
	enter = { "T", "" }, -- DriveConfig.say
	steal = { "T", "" },
} :: { [string]: { string } }

local function hud(): any
	local module = script.Parent:FindFirstChild("HudController")
	return if module and module:IsA("ModuleScript") then require(module) :: any else nil
end

local function allies(character: Model): { Model }
	local out = {}
	local team = character:GetAttribute("Team")
	local function together(model: Model): boolean
		local other = model:GetAttribute("Team")
		return Teams.of(model) == "Hero" and (other == team or other == Teams.Neutral or team == Teams.Neutral)
	end
	for model in RigAnimator.tracked() do
		if model ~= character and model.Parent and together(model) then
			table.insert(out, model)
		end
	end
	return out
end

local function around(): { Instance }
	local list: { Instance } = {}
	for model in RigAnimator.tracked() do
		table.insert(list, model)
	end
	for _, name in { "CityDynamic", "ClientTraffic", "ClientCars" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(list, folder)
		end
	end
	return list
end

local askedAt = -math.huge

-- What the two car keys do for the lift now: V "offer" | "cancel" | "release", T "accept" | "ask" | "drop", or nil.
function LiftController.state(character: Model, root: BasePart): (string?, string?)
	if character:GetAttribute("Lifted") then
		return nil, "drop"
	end
	local list = allies(character)
	if character:GetAttribute("Channel") == "Ride" then
		local mode = character:GetAttribute("LiftMode")
		if mode == "mate" then
			return "release", nil
		elseif mode == "offer" then
			return "cancel", nil
		elseif not character:GetAttribute("RideCar") then
			return nil, nil
		end
		local near = false
		for _, model in list do
			local r = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			local busy = model:GetAttribute("Lifted") or model:GetAttribute("Flying") or model:GetAttribute("Driving") or model:GetAttribute("CanFly")
			near = near or (r ~= nil and not busy and (r.Position - root.Position).Magnitude < LiftConfig.NearRange)
		end
		return if near then "offer" else nil, nil
	end
	if character:GetAttribute("CanFly") or character:GetAttribute("Driving") or character:GetAttribute("Carrying") then
		return nil, nil
	end
	local ask = false
	for _, model in list do
		local r = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r and model:GetAttribute("RideCar") and model:GetAttribute("LiftMode") ~= "mate" then
			if
				model:GetAttribute("LiftMode") == "offer"
				and LiftRules.inReach(r.Position, root.Position, LiftConfig.OfferRange)
				and LiftRules.clear(r.Position, root.Position, around())
			then
				return nil, "accept"
			end
			ask = ask or (r.Position - root.Position).Magnitude < LiftConfig.AskRange
		end
	end
	return nil, if ask and os.clock() > askedAt + LiftConfig.AskAgain then "ask" else nil
end

-- The passenger's body ----------------------------------------------------------------------------------

local function begin(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid == nil or root == nil or humanoid.Health <= 0 or root:FindFirstChild("LiftWeld") == nil then
		return -- the weld has not arrived yet
	end
	local solid: { BasePart } = {}
	for _, p in character:GetChildren() do
		if p:IsA("BasePart") then
			table.insert(solid, p)
		end
	end
	ride = { character = character, humanoid = humanoid, root = root, solid = solid }
	MovementController.setLocked(false)
	player:SetAttribute("Lifted", true)
	humanoid.AutoRotate = false
	humanoid.PlatformStand = true
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false) -- jumping lets go
	TouchController.setLiftMode(true)
end

local function stop()
	local r = ride
	if r == nil then
		return
	end
	ride = nil
	player:SetAttribute("Lifted", nil)
	TouchController.setLiftMode(false)
	r.humanoid.CameraOffset = Vector3.zero
	r.humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	if r.humanoid.Parent and r.humanoid.Health > 0 then
		r.humanoid.PlatformStand = false
		r.humanoid.AutoRotate = true
		r.humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	end
end

-- This machine moves both bodies, so the passenger's must not push against the car here either: the engine makes
-- torso and head solid again by itself.
local function keepPassengerSoft(character: Model?)
	local name = if character and character:GetAttribute("LiftMode") == "mate" then character:GetAttribute("LiftWith") else nil
	if name ~= carriedName then
		carriedName = name
		table.clear(carried)
		for model in RigAnimator.tracked() do
			if name and model.Name == name then
				for _, p in model:GetChildren() do
					if p:IsA("BasePart") then
						table.insert(carried, p)
					end
				end
				break
			end
		end
	end
	for _, p in carried do
		if p.CanCollide then
			p.CanCollide = false
		end
	end
end

local function step()
	local character = player.Character
	keepPassengerSoft(character)
	local wanted = character ~= nil and character:GetAttribute("Lifted") == true
	if ride and (not wanted or ride.character ~= character) then
		stop()
	end
	if wanted and ride == nil and character and os.clock() > offUntil then
		begin(character)
	end
	local r = ride
	if r == nil then
		return
	end
	if not r.humanoid.PlatformStand then
		r.humanoid.PlatformStand = true -- a hit or the engine stood them up
	end
	for _, p in r.solid do
		if p.CanCollide then
			p.CanCollide = false -- the engine turns that back on by itself
		end
	end
	local since = Workspace:GetServerTimeNow() - (r.character:GetAttribute("LiftAt") or 0)
	local up = (r.character:GetAttribute("LiftRun") or 0) + LiftPose.BOARD
	local hopping = (r.character:GetAttribute("LiftOff") or 0) > 0
	-- while the body travels the camera goes with it; riding, the root is the steady thing to look at
	local shown = RigAnimator.shownAt(r.character)
	local goal = if since < up or hopping then shown else shown * 0.35
	r.humanoid.CameraOffset = if since < up then goal else r.humanoid.CameraOffset:Lerp(goal, 0.15)
end

local function onFx(kind: string, p: any)
	if type(p) ~= "table" then
		return
	end
	local character = player.Character
	if kind == "LiftExit" then
		stop()
		offUntil = os.clock() + 0.3
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and typeof(p.at) == "CFrame" and typeof(p.vel) == "Vector3" then
			root.CFrame = p.at
			root.AssemblyLinearVelocity = p.vel
			root.AssemblyAngularVelocity = Vector3.zero
		end
	elseif kind == "LiftAsk" and character ~= nil then
		local screen = hud()
		if p.from == character then
			askedAt = os.clock()
			if screen then
				screen.notice("Você pediu carona")
			end
		elseif p.pilot == character and screen then
			local who = if typeof(p.from) == "Instance" then Players:GetPlayerFromCharacter(p.from) else nil
			screen.notice(`{if who then who.DisplayName else "Um aliado"} quer carona. Chegue perto e estenda a mão`)
		end
	elseif kind == "LiftOffer" and p.to == character and character ~= nil then
		local screen = hud()
		local who = if typeof(p.pilot) == "Instance" then Players:GetPlayerFromCharacter(p.pilot) else nil
		if screen then
			screen.notice(`{if who then who.DisplayName else "Seu aliado"} oferece carona`)
		end
	end
end

-- The row with the key ----------------------------------------------------------------------------------

local shownKey: string? = nil
function LiftController.show(lift: string?, seat: string?, kind: string?)
	local name = seat or lift
	local key = if name then `{name}{kind}` else nil
	if key == shownKey then
		return
	end
	shownKey = key
	local screen = hud()
	if screen then
		local row = if name then TEXT[name] else nil
		screen.prompt(if row then row[1] else nil, if row and name then (if row[2] == "" then DriveConfig.say(name, kind) else row[2]) else nil)
	end
end

function LiftController.start()
	Net.get("CombatFx").OnClientEvent:Connect(onFx)
	RunService.Heartbeat:Connect(step)
	player.CharacterAdded:Connect(function()
		stop()
		LiftController.show(nil, nil)
	end)
end

-- For edit-mode checks.
LiftController.test = {
	begin = begin,
	step = step,
	stop = stop,
	riding = function(): boolean
		return ride ~= nil
	end,
}

return LiftController

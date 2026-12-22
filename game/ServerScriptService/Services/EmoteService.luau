--!strict
-- Emotes, server side. The client asks to start one; it starts only if the player owns it and the body is
-- free: standing, on the ground, not fighting, flying, driving or carrying. It ends when the body moves,
-- is hit, or fights. Everyone poses it from the character attributes Emote (id) and EmoteAt (server time).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EmoteData = require(Shared:WaitForChild("Config"):WaitForChild("EmoteData"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local RateLimiter = require(Shared:WaitForChild("Util"):WaitForChild("RateLimiter"))

local CombatService = require(script.Parent:WaitForChild("CombatService"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))

local EmoteService = {}

local MAX_ID = 48
local START_SPEED = 6 -- still slowing down is fine
local LEAVE = 2 -- studs from where it began
local SETTLE = 0.35 -- seconds to come to a stop before leaving counts

type Dancer = { root: BasePart, from: Vector3?, since: number }
local dancers: { [Model]: Dancer } = {}

-- Pure decision: may this player start this emote now?
function EmoteService.check(profile: { [string]: any }, id: any, free: boolean, grounded: boolean, speed: number): boolean
	if type(id) ~= "string" or #id == 0 or #id > MAX_ID or EmoteData.ById[id] == nil then
		return false
	end
	return profile.ownedEmotes[id] == true and free and grounded and speed <= START_SPEED
end

local function flatSpeed(root: BasePart): number
	local v = root.AssemblyLinearVelocity
	return Vector3.new(v.X, 0, v.Z).Magnitude
end

function EmoteService.stop(character: Model)
	if dancers[character] then
		dancers[character] = nil
		character:SetAttribute("Emote", nil)
		character:SetAttribute("EmoteAt", nil)
	end
end

function EmoteService.begin(character: Model, root: BasePart, id: string)
	local t = Workspace:GetServerTimeNow()
	dancers[character] = { root = root, from = nil, since = t }
	character:SetAttribute("EmoteAt", t)
	character:SetAttribute("Emote", id)
end

-- Ends every emote whose body moved away, was hit or began to fight.
function EmoteService.step(now: number)
	for character, d in dancers do
		if character.Parent == nil or not CombatService.free(character) then
			EmoteService.stop(character)
		elseif d.from then
			local gone = d.root.Position - d.from
			if gone.Magnitude > LEAVE then
				EmoteService.stop(character)
			end
		elseif now - d.since > SETTLE then
			d.from = d.root.Position
		end
	end
end

local function onRequest(player: Player, action: unknown, id: unknown)
	local character = player.Character
	if character == nil then
		return
	end
	if action == "Stop" then
		EmoteService.stop(character)
	elseif action == "Play" then
		local profile = ProfileService.get(player)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if profile == nil or humanoid == nil or root == nil then
			return
		end
		local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
		if EmoteService.check(profile, id, CombatService.free(character), grounded, flatSpeed(root)) then
			EmoteService.begin(character, root, id :: string)
		end
	end
end

function EmoteService.start()
	local limiter = RateLimiter.new(6, 3)
	Net.get("Emote").OnServerEvent:Connect(function(player: Player, action: unknown, id: unknown)
		if limiter:allow(player) then
			onRequest(player, action, id)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		limiter:forget(player)
	end)
	RunService.Heartbeat:Connect(function()
		if next(dancers) then
			EmoteService.step(Workspace:GetServerTimeNow())
		end
	end)
end

return EmoteService

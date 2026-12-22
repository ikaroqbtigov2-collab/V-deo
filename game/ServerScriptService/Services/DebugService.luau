--!strict
-- The admin's test menu, server side. Debug(action, ...) from a client: anyone who is not in AdminRules is
-- dropped without an answer; the rest is rate-limited and checked again here. DebugState goes back to
-- the admin only, with what the menu shows and one line of text.
--
--   "Sync"                       just the state
--   "Start", team, id            into the city alone, now, as this character
--   "Stop"                       ends the match, back to the lobby
--   "Character", team, id        become someone else where you stand
--   "AddBot", team, id           one more bot
--   "RemoveBots", count
--   "BotMode", "Still" | "Walk" | "Fight"
--   "Gather"                     every bot comes to you
--   "Endless" | "Immortal" | "Free", on: boolean
--   "Heal"
--   "Time", "Day" | "Sunset" | "Night"
--   "RepairCity"
-- A match touched by this menu pays no credits and no statistics (MatchService.markTest).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Rules = script.Parent.Parent:WaitForChild("Rules")
local CityConfig = require(Config:WaitForChild("CityConfig"))
local HeroData = require(Config:WaitForChild("HeroData"))
local VariantData = require(Config:WaitForChild("VariantData"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local RateLimiter = require(Shared:WaitForChild("Util"):WaitForChild("RateLimiter"))
local AdminRules = require(Rules:WaitForChild("AdminRules"))
local BotRules = require(Rules:WaitForChild("BotRules"))
local BotService = require(script.Parent:WaitForChild("BotService"))
local CombatService = require(script.Parent:WaitForChild("CombatService"))
local DestructionService = require(script.Parent:WaitForChild("DestructionService"))
local LightingService = require(script.Parent:WaitForChild("LightingService"))
local MatchService = require(script.Parent:WaitForChild("MatchService"))

local DebugService = {}

type Session = { immortal: boolean, free: boolean, time: string? }

local sessions: { [Player]: Session } = {}
local limiter = RateLimiter.new(12, 5)
local lastRepair = -math.huge

local function sessionOf(player: Player): Session
	local s = sessions[player]
	if s == nil then
		s = { immortal = false, free = false, time = nil }
		sessions[player] = s
	end
	return s :: Session
end

local function validCharacter(team: any, id: any): boolean
	if type(id) ~= "string" then
		return false
	end
	if team == "Hero" then
		return HeroData[id] ~= nil
	end
	return team == "Variant" and VariantData[id] ~= nil
end

local function playing(player: Player): boolean
	return MatchService.getPhase() == "Match" and MatchService.getTeam(player) ~= nil
end

local function applyCheats(player: Player)
	local s = sessionOf(player)
	CombatService.setCheats(player, if s.immortal or s.free then { immortal = s.immortal, free = s.free } else nil)
end

function DebugService.snapshot(player: Player): any
	local s = sessionOf(player)
	local bots = { Hero = 0, Variant = 0 }
	for _, who in MatchService.roster() do
		if who.bot then
			bots[who.team] += 1
		end
	end
	local test = MatchService.sandbox()
	return {
		phase = MatchService.getPhase(),
		playing = playing(player),
		endless = test ~= nil and test.endless,
		team = player:GetAttribute("Team"),
		id = player:GetAttribute("CharacterId"),
		bots = bots,
		botMode = BotService.mode(),
		immortal = s.immortal,
		free = s.free,
		time = (ReplicatedStorage:FindFirstChild("CityState") :: Instance):GetAttribute("TimeOfDay"),
	}
end

local TrafficService = require(script.Parent:WaitForChild("TrafficService"))
local VehicleKit = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("City"):WaitForChild("VehicleKit"))

local ACTIONS: { [string]: (player: Player, a: any, b: any) -> (boolean, string) } = {}

function ACTIONS.Sync()
	return true, ""
end

function ACTIONS.Start(player, team, id)
	if not validCharacter(team, id) then
		return false, "Personagem inválido."
	end
	local ok, text = MatchService.startTest(player, team, id)
	return ok, text
end

function ACTIONS.Stop()
	return MatchService.stopMatch()
end

function ACTIONS.Character(player, team, id)
	if not validCharacter(team, id) then
		return false, "Personagem inválido."
	end
	return MatchService.setCharacter(player, team, id)
end

function ACTIONS.AddBot(_, team, id)
	if not validCharacter(team, id) then
		return false, "Personagem inválido."
	end
	return MatchService.addBot(team, id)
end

function ACTIONS.RemoveBots(_, count)
	if type(count) ~= "number" or count ~= count or count < 1 then
		return false, ""
	end
	return MatchService.removeBots(count)
end

function ACTIONS.BotMode(_, name)
	if type(name) ~= "string" or not BotRules.Modes[name] then
		return false, ""
	end
	BotService.setMode(name)
	return true, ""
end

function ACTIONS.Gather(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil or not playing(player) then
		return false, "Entre em uma partida primeiro."
	end
	local n = BotService.gather(root.Position)
	return n > 0, if n == 0 then "Não tem bots na partida." else "Bots do seu lado."
end

function ACTIONS.Endless(_, on)
	if type(on) ~= "boolean" then
		return false, ""
	end
	return MatchService.setEndless(on)
end

local function toggle(name: string)
	return function(player: Player, on: any): (boolean, string)
		if type(on) ~= "boolean" then
			return false, ""
		end
		(sessionOf(player) :: any)[name] = on
		if playing(player) then
			if on then
				MatchService.markTest()
			end
			applyCheats(player)
			return true, ""
		end
		return true, if on then "Vale a partir da próxima partida de teste." else ""
	end
end
ACTIONS.Immortal = toggle("immortal")
ACTIONS.Free = toggle("free")

function ACTIONS.Heal(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 or not playing(player) then
		return false, "Entre em uma partida primeiro."
	end
	MatchService.markTest()
	humanoid.Health = humanoid.MaxHealth
	return true, "Vida cheia."
end

function ACTIONS.Time(player, name)
	if type(name) ~= "string" or (CityConfig.Lighting.Presets :: any)[name] == nil then
		return false, ""
	end
	sessionOf(player).time = name
	LightingService.apply(name)
	return true, ""
end

-- A car from the street, parked in front of the admin.
function ACTIONS.Car(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil or not playing(player) then
		return false, "Entre em uma partida primeiro."
	end
	local model = TrafficService.grab(root.Position, 5000, function(kind: string, car: Model?)
		return VehicleKit.voxel(kind) and car == nil
	end)
	if model == nil then
		return false, "Nenhum carro livre na rua."
	end
	MatchService.markTest()
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
	local at = root.Position + flat * 11 + Vector3.new(0, 1.5, 0)
	model:PivotTo(CFrame.lookAt(at, at + flat:Cross(Vector3.yAxis)))
	TrafficService.keep(model)
	return true, "Carro na sua frente."
end

function ACTIONS.RepairCity()
	if os.clock() - lastRepair < 5 then
		return false, "Espere um pouco para consertar de novo."
	end
	lastRepair = os.clock()
	task.spawn(DestructionService.resetAll, true)
	return true, "Prédios consertados."
end

-- One request, already known to come from an admin. Returns ok and the line for the menu.
function DebugService.run(player: Player, action: any, a: any, b: any): (boolean, string)
	local handler = if type(action) == "string" then ACTIONS[action] else nil
	if handler == nil then
		return false, ""
	end
	return handler(player, a, b)
end

local function send(player: Player, ok: boolean, text: string)
	Net.get("DebugState"):FireClient(player, DebugService.snapshot(player), text, ok)
end

-- What the remote calls. Returns false when the request was dropped.
function DebugService.request(player: Player, action: any, a: any, b: any): boolean
	if not AdminRules.isAdmin(player) or not limiter:allow(player) then
		return false
	end
	local ok, text = DebugService.run(player, action, a, b)
	send(player, ok, text)
	return true
end

function DebugService.start()
	Net.get("Debug").OnServerEvent:Connect(function(player: Player, action: any, a: any, b: any)
		DebugService.request(player, action, a, b)
	end)
	Players.PlayerRemoving:Connect(function(player)
		limiter:forget(player)
		sessions[player] = nil
		CombatService.setCheats(player, nil)
	end)
	MatchService.onPhase(function(phase: string)
		-- after the other listeners of this phase (the lighting is drawn there)
		task.defer(function()
			for player, s in sessions do
				if player.Parent == nil then
					continue
				end
				if phase == "Match" then
					if MatchService.sandbox() then
						applyCheats(player)
						if s.time then
							LightingService.apply(s.time)
						end
					else
						s.immortal, s.free = false, false -- a real match starts without help
					end
				end
				send(player, true, "")
			end
		end)
	end)
end

return DebugService

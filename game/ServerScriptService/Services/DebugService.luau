--!strict
-- The test menu, server side. Debug(action, ...) from a client: anyone AdminRules does not let in is dropped
-- without an answer (in the beta everyone is let in); the rest is rate-limited and checked again here.
-- DebugState goes back to the asker with what the menu shows and one line of text; when something shared
-- changed, the other open menus get the new state too.
--
--   "Sync"                       just the state
--   "Start", team, id            into the city alone, now, as this character
--   "Join", team, id | "Leave"   into / out of the match that is running
--   "StartNow"                   the normal match without the wait
--   "Stop"                       ends the match for everyone (they are told who did it)
--   "Character", team, id        become someone else where you stand
--   "Neutral", on                in and out of the neutral team (Combat/Teams), which only exists here: the bots ignore you,
--                                you can hurt and help anybody, as any hero or variant. Kept for the next test match too
--   "BotWar", on, team, id       the live camera on the bots' fights (WarCamService); starts a test match, as this character,
--                                and brings bots if there are none   "BotWarNext"   another fight
--   "Respawn" | "GoTo"           a new body at a spawn / next to someone else in the match, one after the other
--   "Give", amount               credits (EconomyConfig.TestGifts)
--   "ShopFree", on               the shop charges this player nothing
--   "Unlock" | "StartOver"       everything in the shop / back to a new player's credits and purchases
--   "AddBot", team, id, skin     one more bot; skin = id in SkinData, "" for the usual look
--   "BotSkin", name, skin        another skin for a bot that is in
--   "RemoveBots", count
--   "BotMode", "Still" | "Walk" | "Fight"
--   "BotsImmortal", on
--   "Gather"                     every bot comes to you
--   "Endless" | "Immortal" | "Free" | "Strong", on: boolean
--   "Heal"
--   "Time", "Day" | "Sunset" | "Night"
--   "RepairCity" | "Car", kind | "Demolish" | "Ignite" | "Civilian"
-- A match touched by this menu pays no credits and no statistics (MatchService.markTest). Credits and purchases
-- from the menu ARE saved in the profile.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Rules = script.Parent.Parent:WaitForChild("Rules")
local CityConfig = require(Config:WaitForChild("CityConfig"))
local EconomyConfig = require(Config:WaitForChild("EconomyConfig"))
local HeroData = require(Config:WaitForChild("HeroData"))
local VariantData = require(Config:WaitForChild("VariantData"))
local SkinData = require(Config:WaitForChild("SkinData"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local RateLimiter = require(Shared:WaitForChild("Util"):WaitForChild("RateLimiter"))
local AdminRules = require(Rules:WaitForChild("AdminRules"))
local BotRules = require(Rules:WaitForChild("BotRules"))
local WarRules = require(Rules:WaitForChild("WarRules"))
local BotService = require(script.Parent:WaitForChild("BotService"))
local CombatService = require(script.Parent:WaitForChild("CombatService"))
local DestructionService = require(script.Parent:WaitForChild("DestructionService"))
local LightingService = require(script.Parent:WaitForChild("LightingService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local MatchService = require(script.Parent:WaitForChild("MatchService"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))
local RescueService = require(script.Parent:WaitForChild("RescueService"))
local ShopService = require(script.Parent:WaitForChild("ShopService"))
local WarCamService = require(script.Parent:WaitForChild("WarCamService"))

local DebugService = {}

type Session = {
	immortal: boolean,
	free: boolean,
	strong: boolean,
	neutral: boolean, -- plays in the neutral team
	time: string?,
	visit: number, -- whom "GoTo" went to last
	bodyAt: number, -- when the last new body was made
}

local sessions: { [Player]: Session } = {}
local limiter = RateLimiter.new(12, 5)
local lastRepair = -math.huge
local lastWreck = -math.huge
local botsImmortal = false

local function sessionOf(player: Player): Session
	local s = sessions[player]
	if s == nil then
		s = { immortal = false, free = false, strong = false, neutral = false, time = nil, visit = 0, bodyAt = -math.huge }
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

-- A skin of this character for a bot (the menu is for tests: nobody has to own it). "" or nil = the usual look.
-- Returns whether it may be used, the skin, and whose avatar it is.
local function botSkin(player: Player, id: string, skin: any): (boolean, string?, number?)
	if skin == nil or skin == "" then
		return true, nil, nil
	end
	local def = if type(skin) == "string" then SkinData.ById[skin] else nil
	if def == nil or def.owner ~= id or (def.admin and not AdminRules.hasSkins(player)) then
		return false, nil, nil
	end
	return true, def.id, if def.avatar then player.UserId else nil
end

local function playing(player: Player): boolean
	return MatchService.getPhase() == "Match" and MatchService.getTeam(player) ~= nil
end

local function applyCheats(player: Player)
	local s = sessionOf(player)
	CombatService.setCheats(player, if s.immortal or s.free or s.strong then { immortal = s.immortal, free = s.free, strong = s.strong } else nil)
end

local function applyBots()
	for _, seat in BotService.seats() do
		CombatService.setCheats(seat, if botsImmortal then { immortal = true } else nil)
	end
end

local function announce(text: string)
	Net.get("Notify"):FireAllClients("Warning", text)
end

function DebugService.snapshot(player: Player): any
	local s = sessionOf(player)
	local bots = { Hero = 0, Variant = 0 }
	for _, who in MatchService.roster() do
		if who.bot then
			bots[who.kind] += 1
		end
	end
	local list = {}
	for _, seat in BotService.seats() do
		local id = seat:GetAttribute("CharacterId")
		if type(id) == "string" and id ~= "" then
			table.insert(list, { name = seat.Name, id = id, skin = seat:GetAttribute(`Skin_{id}`) or "" })
		end
	end
	local test = MatchService.sandbox()
	local profile = ProfileService.get(player)
	return {
		phase = MatchService.getPhase(),
		playing = playing(player),
		endless = test ~= nil and test.endless,
		team = player:GetAttribute("Kind"),
		neutral = s.neutral,
		botWar = WarCamService.on(player),
		id = player:GetAttribute("CharacterId"),
		bots = bots,
		botList = list,
		admin = AdminRules.hasSkins(player),
		botMode = BotService.mode(),
		botsImmortal = botsImmortal,
		eliminated = player:GetAttribute("Eliminated") == true,
		credits = if profile then profile.credits else 0,
		shopFree = player:GetAttribute("ShopFree") == true,
		strong = s.strong,
		immortal = s.immortal,
		free = s.free,
		time = (ReplicatedStorage:FindFirstChild("CityState") :: Instance):GetAttribute("TimeOfDay"),
	}
end

local TrafficService = require(script.Parent:WaitForChild("TrafficService"))
local VehicleKit = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("City"):WaitForChild("VehicleKit"))
local DriveConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("DriveConfig"))
local DrivePose = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Combat"):WaitForChild("DrivePose"))

local ACTIONS: { [string]: (player: Player, a: any, b: any, c: any) -> (boolean, string) } = {}

function ACTIONS.Sync()
	return true, ""
end

function ACTIONS.Start(player, team, id)
	if not validCharacter(team, id) then
		return false, "Personagem inválido."
	end
	local ok, text = MatchService.startTest(player, team, id, sessionOf(player).neutral)
	return ok, text
end

function ACTIONS.Stop(player)
	local ok, text = MatchService.stopMatch()
	if ok then
		announce(`{player.DisplayName} encerrou a partida pelo menu de teste.`)
	end
	return ok, text
end

function ACTIONS.Join(player, team, id)
	if not validCharacter(team, id) then
		return false, "Personagem inválido."
	end
	local ok, text = MatchService.join(player, team, id, sessionOf(player).neutral)
	if ok then
		applyCheats(player)
	end
	return ok, text
end

function ACTIONS.Leave(player)
	local ok, text = MatchService.leave(player)
	if ok then
		CombatService.setCheats(player, nil)
	end
	return ok, text
end

function ACTIONS.StartNow(player)
	local ok, text = MatchService.startNow()
	if ok then
		announce(`{player.DisplayName} chamou o trem: a partida vai começar.`)
	end
	return ok, text
end

-- One new body every two seconds is enough for anyone.
local function mayRespawn(player: Player): boolean
	local s = sessionOf(player)
	if os.clock() - s.bodyAt < 2 then
		return false
	end
	s.bodyAt = os.clock()
	return true
end

function ACTIONS.Respawn(player)
	if not mayRespawn(player) then
		return false, "Espere um pouco para fazer isso de novo."
	end
	return MatchService.respawn(player)
end

function ACTIONS.GoTo(player)
	if not playing(player) then
		return false, "Entre em uma partida primeiro."
	end
	local others = {}
	for _, who in MatchService.roster() do
		local body: Model? = if who.bot then BotService.body(who.seat) else who.seat.Character
		local root = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
		if who.seat ~= player and who.alive and root then
			table.insert(others, { name = who.name, root = root, body = body })
		end
	end
	if #others == 0 then
		return false, "Não tem mais ninguém na partida."
	end
	if not mayRespawn(player) then
		return false, "Espere um pouco para fazer isso de novo."
	end
	local s = sessionOf(player)
	s.visit = s.visit % #others + 1
	local to = others[s.visit]
	-- behind them, short of any wall, looking at them
	local look = to.root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { to.body, player.Character }
	local middle = to.root.Position
	local hit = Workspace:Raycast(middle, -flat * 8, params)
	local at = middle - flat * (if hit then math.max(hit.Distance - 2.5, 0) else 8) + Vector3.new(0, 1, 0)
	local ok, text = MatchService.respawn(player, CFrame.lookAt(at, at + flat))
	return ok, if ok then `Você está com {to.name}.` else text
end

function ACTIONS.Give(player, amount)
	if type(amount) ~= "number" or table.find(EconomyConfig.TestGifts, amount) == nil then
		return false, ""
	end
	if ProfileService.get(player) == nil then
		return false, "Seu perfil ainda está carregando."
	end
	local added = EconomyService.gift(player, amount)
	if added == 0 then
		return false, `O limite é {Format.number(EconomyConfig.MaxTestCredits)} créditos.`
	end
	ShopService.sync(player)
	return true, `Você ganhou {Format.number(added)} créditos.`
end

function ACTIONS.ShopFree(player, on)
	if type(on) ~= "boolean" then
		return false, ""
	end
	player:SetAttribute("ShopFree", on)
	ShopService.sync(player)
	return true, if on then "Tudo na loja sai de graça para você." else "A loja voltou a cobrar."
end

function ACTIONS.Unlock(player)
	local profile = ProfileService.get(player)
	if profile == nil then
		return false, "Seu perfil ainda está carregando."
	end
	local n = ShopService.unlockAll(profile)
	ProfileService.refresh(player)
	ShopService.sync(player)
	return true, if n == 0 then "Você já tem tudo que existe na loja." elseif n == 1 then "Um item novo no inventário." else `{n} itens novos no inventário.`
end

function ACTIONS.StartOver(player)
	if not ProfileService.startOver(player) then
		return false, "Seu perfil ainda está carregando."
	end
	ShopService.sync(player)
	return true, "Créditos e compras zerados."
end

function ACTIONS.Character(player, team, id)
	if not validCharacter(team, id) then
		return false, "Personagem inválido."
	end
	return MatchService.setCharacter(player, team, id, sessionOf(player).neutral)
end

-- The same body in or out of the neutral team; before a match, it counts from the next test match on.
function ACTIONS.Neutral(player, on)
	if type(on) ~= "boolean" then
		return false, ""
	end
	local s = sessionOf(player)
	if playing(player) and (MatchService.getTeam(player) == "Neutral") ~= on then
		local kind, id = player:GetAttribute("Kind"), player:GetAttribute("CharacterId")
		if not validCharacter(kind, id) then
			return false, "Personagem inválido."
		end
		local ok, text = MatchService.setCharacter(player, kind, id, on)
		if not ok then
			return false, text
		end
		applyCheats(player)
	end
	s.neutral = on
	if not on then
		WarCamService.stop(player)
	end
	return true, if on then "Time neutro: os bots ignoram você, e você pode bater em qualquer um." else "Você saiu do time neutro."
end

-- How many bots a side has.
local function botCount(kind: string): number
	local n = 0
	for _, who in MatchService.roster() do
		n += if who.bot and who.kind == kind then 1 else 0
	end
	return n
end

-- `n` more bots for a side, each a different character while there are enough.
local function recruit(kind: string, n: number)
	local ids = {}
	for id in (if kind == "Hero" then HeroData else VariantData) :: any do
		table.insert(ids, id)
	end
	table.sort(ids)
	local from = math.random(0, #ids - 1)
	for i = 1, n do
		MatchService.addBot(kind :: any, ids[(from + i) % #ids + 1])
	end
end

function ACTIONS.BotWar(player, on, team, id)
	if on ~= true then
		WarCamService.stop(player)
		return true, ""
	end
	if WarCamService.on(player) then
		return true, ""
	end
	local body = player.Character
	if body and (body:GetAttribute("Driving") or body:GetAttribute("Lifted")) then
		return false, "Saia do carro primeiro."
	end
	local s = sessionOf(player)
	local before = s.neutral
	s.neutral = true
	local ok, text
	if not playing(player) or player:GetAttribute("Eliminated") == true then
		if MatchService.getPhase() == "Intermission" then
			ok, text = ACTIONS.Start(player, team, id)
		else
			ok, text = ACTIONS.Join(player, team, id)
		end
	else
		ok, text = ACTIONS.Neutral(player, true)
	end
	if not ok then
		s.neutral = before
		return false, text
	end
	local heroes, variants = WarRules.reinforce(botCount("Hero"), botCount("Variant"))
	recruit("Hero", heroes)
	recruit("Variant", variants)
	applyBots()
	if BotService.mode() ~= "Fight" then
		BotService.setMode("Fight")
	end
	WarCamService.watch(player)
	return true, "Guerra bot: a câmera segue as brigas."
end

function ACTIONS.BotWarNext(player)
	WarCamService.next(player)
	return true, ""
end

function ACTIONS.AddBot(player, team, id, skin)
	if not validCharacter(team, id) then
		return false, "Personagem inválido."
	end
	local allowed, wears, avatarOf = botSkin(player, id, skin)
	if not allowed then
		return false, "Essa skin não é desse personagem."
	end
	local ok, text = MatchService.addBot(team, id, wears, avatarOf)
	if ok then
		applyBots()
	end
	return ok, text
end

function ACTIONS.BotSkin(player, name, skin)
	for _, seat in BotService.seats() do
		if seat.Name == name then
			local allowed, wears, avatarOf = botSkin(player, seat:GetAttribute("CharacterId"), skin)
			if not allowed then
				return false, "Essa skin não é desse personagem."
			elseif not MatchService.setBotSkin(seat, wears, avatarOf) then
				return false, "Entre em uma partida primeiro."
			end
			applyBots()
			return true, `{name} trocou de skin: {if wears then SkinData.ById[wears].name else "Padrão"}.`
		end
	end
	return false, "Esse bot já saiu."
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

function ACTIONS.BotsImmortal(_, on)
	if type(on) ~= "boolean" then
		return false, ""
	end
	botsImmortal = on
	applyBots()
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
ACTIONS.Strong = toggle("strong")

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

local BROUGHT = { car = "Carro na sua frente.", van = "Van na sua frente.", truck = "Caminhão na sua frente.", bus = "Ônibus na sua frente." } :: { [string]: string }

-- A vehicle from the street, parked in front of the tester with a door towards them. what: "car" (nil too) | "van" |
-- "truck" | "bus".
function ACTIONS.Car(player, what)
	local wanted = if type(what) == "string" and BROUGHT[what] then what else "car"
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil or not playing(player) then
		return false, "Entre em uma partida primeiro."
	end
	local model = TrafficService.grab(root.Position, 5000, function(kind: string, car: Model?)
		return car == nil and (if wanted == "car" then VehicleKit.voxel(kind) else kind == wanted)
	end)
	if model == nil then
		return false, "Nenhum livre na rua agora."
	end
	MatchService.markTest()
	model:SetAttribute("DriverAt", nil) -- comes empty
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
	local side = DrivePose.of(wanted).SIDE -- a bus shows its right side, a van and a truck the driver's
	local ahead = if wanted == "car" or side == 1 then flat:Cross(Vector3.yAxis) else -flat:Cross(Vector3.yAxis)
	local board = DriveConfig.of(wanted).board
	local spec = VehicleKit.Specs[wanted]
	local at = root.Position + flat * (if board then 9 else 11) + ahead * (if board then board[1].Z else 0) + Vector3.new(0, spec.pivotY - 0.85, 0)
	model:PivotTo(CFrame.lookAt(at, at + ahead))
	TrafficService.keep(model)
	return true, BROUGHT[wanted]
end

-- The closest building to the tester that `act` can be done to.
local function wreck(act: (model: Model, by: Player?) -> boolean, done: string): (player: Player, a: any, b: any, c: any) -> (boolean, string)
	return function(player: Player): (boolean, string)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root == nil or not playing(player) then
			return false, "Entre em uma partida primeiro."
		end
		if os.clock() - lastWreck < 1.5 then
			return false, "Espere um pouco para fazer isso de novo."
		end
		for _, b in DestructionService.pickBuildings(root.Position, 160, 6) do
			if act(b.model, player) then
				lastWreck = os.clock()
				MatchService.markTest()
				return true, done
			end
		end
		return false, "Nenhum prédio perto que dê para usar."
	end
end
ACTIONS.Demolish = wreck(DestructionService.demolish, "O prédio mais perto está caindo.")
ACTIONS.Ignite = wreck(DestructionService.ignite, "O prédio mais perto está pegando fogo.")

function ACTIONS.Civilian(player)
	if not playing(player) then
		return false, "Entre em uma partida primeiro."
	end
	if RescueService.spawnOne() == nil then
		return false, "Todos os lugares de resgate estão ocupados."
	end
	MatchService.markTest()
	return true, "Tem um civil esperando resgate."
end

function ACTIONS.RepairCity()
	if os.clock() - lastRepair < 5 then
		return false, "Espere um pouco para consertar de novo."
	end
	lastRepair = os.clock()
	task.spawn(DestructionService.resetAll, true)
	return true, "Prédios consertados."
end

-- One request, already known to come from someone who may use the menu. Returns ok and the line for the menu.
function DebugService.run(player: Player, action: any, a: any, b: any, c: any): (boolean, string)
	local handler = if type(action) == "string" then ACTIONS[action] else nil
	if handler == nil then
		return false, ""
	end
	return handler(player, a, b, c)
end

local function send(player: Player, ok: boolean, text: string)
	Net.get("DebugState"):FireClient(player, DebugService.snapshot(player), text, ok)
end

-- What everybody's menu shows.
local SHARED: { [string]: boolean } = {
	Start = true, Stop = true, Join = true, Leave = true, Character = true, Neutral = true, BotWar = true, AddBot = true, BotSkin = true, RemoveBots = true,
	BotMode = true, BotsImmortal = true, Endless = true, Time = true,
}

-- What the remote calls. Returns false when the request was dropped.
function DebugService.request(player: Player, action: any, a: any, b: any, c: any): boolean
	if not AdminRules.canUseMenu(player) or not limiter:allow(player) then
		return false
	end
	local ok, text = DebugService.run(player, action, a, b, c)
	send(player, ok, text)
	if ok and SHARED[action] then
		for other in sessions do
			if other ~= player and other.Parent then
				send(other, true, "")
			end
		end
	end
	return true
end

function DebugService.start()
	Net.get("Debug").OnServerEvent:Connect(function(player: Player, action: any, a: any, b: any, c: any)
		DebugService.request(player, action, a, b, c)
	end)
	Players.PlayerRemoving:Connect(function(player)
		limiter:forget(player)
		sessions[player] = nil
		WarCamService.stop(player)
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
						s.immortal, s.free, s.strong = false, false, false -- a real match starts without help
					end
				end
				send(player, true, "")
			end
		end)
	end)
end

return DebugService

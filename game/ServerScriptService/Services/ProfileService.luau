--!strict
-- Loads, holds and saves player profiles with a session lock.
-- If the DataStore is unavailable the player gets a temporary profile, sees a warning,
-- and nothing is ever written for that player (so real saved data is never overwritten).

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Util = Shared:WaitForChild("Util")
local Rules = script.Parent.Parent:WaitForChild("Rules")

local EconomyConfig = require(Config:WaitForChild("EconomyConfig"))
local EmoteData = require(Config:WaitForChild("EmoteData"))
local HeroData = require(Config:WaitForChild("HeroData"))
local Net = require(Util:WaitForChild("Net"))
local RateLimiter = require(Util:WaitForChild("RateLimiter"))
local AdminRules = require(Rules:WaitForChild("AdminRules"))
local SkinData = require(Config:WaitForChild("SkinData"))
local ProfileSchema = require(Rules:WaitForChild("ProfileSchema"))
local ProfileStore = require(Rules:WaitForChild("ProfileStore"))

local STORE_NAME = "HvV_Profiles_v1"
local AUTOSAVE_SECONDS = 60
local LOAD_ATTEMPTS = 6
local CLOSE_TIMEOUT = 25

local ProfileService = {}

local owner = if game.JobId ~= "" then game.JobId else HttpService:GenerateGUID(false)
local profiles: { [Player]: { [string]: any } } = {}
local temporary: { [Player]: boolean } = {}
local saving: { [Player]: boolean } = {}
local loadedEvent = Instance.new("BindableEvent")
local store: any = nil
local storeError: string? = nil

local freeHeroIds: { string } = {}
do
	local free = {}
	for id, def in HeroData do
		if def.price == 0 then
			table.insert(free, def)
		end
	end
	table.sort(free, function(a, b)
		return a.order < b.order
	end)
	for _, def in free do
		table.insert(freeHeroIds, def.id)
	end
end

local function migrate(raw: any): any
	local profile = ProfileSchema.migrate(raw, freeHeroIds, EconomyConfig.StartingCredits, EmoteData.freeIds())
	if HeroData[profile.equippedHero] == nil then
		profile.equippedHero = EconomyConfig.DefaultHero -- a hero that left the game
	end
	return profile
end

local function keyFor(player: Player): string
	return `u_{player.UserId}`
end

local function notify(player: Player, kind: string, text: string)
	if player.Parent ~= nil then
		Net.get("Notify"):FireClient(player, kind, text)
	end
end

-- The skins a player may wear now, by character: a skin of the administrator's comes off whoever is not one (pure).
function ProfileService.wearable(equipped: any, admin: boolean): { [string]: string }
	local out = {}
	if type(equipped) == "table" then
		for owner, skin in equipped do
			if type(owner) == "string" and type(skin) == "string" then
				local def = SkinData.ById[skin]
				if admin or def == nil or not def.admin then
					out[owner] = skin
				end
			end
		end
	end
	return out
end

local function publishAttributes(player: Player)
	local profile = profiles[player]
	if profile == nil then
		return
	end
	player:SetAttribute("Credits", profile.credits)
	player:SetAttribute("EquippedHero", profile.equippedHero)
	-- equipped skin per character: Skin_<character id> = skin id (CharacterService dresses with it)
	local skins = ProfileService.wearable(profile.equippedSkins, AdminRules.hasSkins(player))
	for name in player:GetAttributes() do
		if string.sub(name, 1, 5) == "Skin_" and skins[string.sub(name, 6)] == nil then
			player:SetAttribute(name, nil)
		end
	end
	for owner, skin in skins do
		player:SetAttribute(`Skin_{owner}`, skin)
	end
	player:SetAttribute("EmoteWheel", EmoteData.pack(profile.emoteWheel))
	player:SetAttribute("ProfileTemporary", temporary[player] == true)
	player:SetAttribute("ProfileLoaded", true)
end

local function loadFor(player: Player): (any, boolean)
	if store == nil then
		return migrate(nil), true
	end
	local key = keyFor(player)
	for attempt = 1, LOAD_ATTEMPTS do
		if player.Parent == nil then
			return nil, true
		end
		local result, data = ProfileStore.load(store, key, owner, os.time(), migrate)
		if result == "ok" then
			return data, false
		elseif result == "locked" then
			warn(`[ProfileService] {key} locked by another server (attempt {attempt})`)
			task.wait(5)
		else
			warn(`[ProfileService] load error for {key} (attempt {attempt}): {tostring(data)}`)
			task.wait(attempt * 2)
		end
	end
	return migrate(nil), true
end

-- Saves one profile. Waits if a save for the same player is already running.
local function saveFor(player: Player, release: boolean): boolean
	local profile = profiles[player]
	if profile == nil or temporary[player] or store == nil then
		return false
	end
	while saving[player] do
		task.wait(0.1)
	end
	saving[player] = true
	local result, err = ProfileStore.save(store, keyFor(player), owner, profile, os.time(), release)
	saving[player] = nil
	if result == "lost" then
		temporary[player] = true
		publishAttributes(player)
		notify(player, "Warning", "Seu perfil foi aberto em outro servidor. O progresso desta sessão não será salvo.")
	elseif result == "error" then
		warn(`[ProfileService] save error for {keyFor(player)}: {tostring(err)}`)
	end
	return result == "ok"
end

local function onPlayerAdded(player: Player)
	local profile, isTemp = loadFor(player)
	if profile == nil then
		return -- left while loading
	end
	if player.Parent == nil then
		-- Left during the last attempt: give the lock back without changing anything.
		if not isTemp then
			profiles[player] = profile
			saveFor(player, true)
			profiles[player] = nil
		end
		return
	end
	profiles[player] = profile
	temporary[player] = isTemp
	publishAttributes(player)
	if isTemp then
		local reason = if store == nil then "o salvamento está indisponível neste servidor" else "não conseguimos carregar seus dados"
		notify(player, "Warning", `Perfil temporário: {reason}. Você pode jogar, mas nada desta sessão será salvo.`)
	end
	loadedEvent:Fire(player)
end

local function onPlayerRemoving(player: Player)
	if profiles[player] then
		saveFor(player, true)
	end
	profiles[player] = nil
	temporary[player] = nil
	saving[player] = nil
end

-- Public API -----------------------------------------------------------------------------------

function ProfileService.get(player: Player): { [string]: any }?
	return profiles[player]
end

function ProfileService.isTemporary(player: Player): boolean
	return temporary[player] == true
end

function ProfileService.onLoaded(callback: (Player) -> ()): RBXScriptConnection
	return loadedEvent.Event:Connect(callback)
end

-- Saves now and says whether it is safe in the store (a purchase waits for this).
function ProfileService.saveNow(player: Player): boolean
	return saveFor(player, false)
end

-- Test menu: credits, purchases and what is equipped go back to a new player's. Settings and statistics stay.
function ProfileService.startOver(player: Player): boolean
	local profile = ProfileService.get(player)
	if profile == nil then
		return false
	end
	local new = migrate(nil)
	for _, key in { "credits", "ownedHeroes", "ownedSkins", "equippedHero", "equippedSkins", "ownedEmotes", "emoteWheel" } do
		profile[key] = new[key]
	end
	ProfileService.refresh(player)
	return true
end

-- Call after changing credits or equipment so clients see it.
function ProfileService.refresh(player: Player)
	publishAttributes(player)
end

function ProfileService.start()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		storeError = tostring(result)
		warn(`[ProfileService] DataStore unavailable, every profile will be temporary: {storeError}`)
	end

	local settingLimiter = RateLimiter.new(10, 5)
	Net.get("SetSetting").OnServerEvent:Connect(function(player: Player, key: unknown, value: unknown)
		if not settingLimiter:allow(player) then
			return
		end
		local profile = profiles[player]
		if profile == nil then
			return
		end
		if key == "tutorialDone" then -- the tips of the first match were seen (or are wanted again)
			if type(value) == "boolean" then
				profile.tutorialDone = value
			end
			return
		end
		local valid, clean = ProfileSchema.validateSetting(key, value)
		if not valid then
			return
		end
		profile.settings[key :: string] = clean
	end)

	local readyLimiter = RateLimiter.new(2, 0.5)
	Net.get("ClientReady").OnServerEvent:Connect(function(player: Player)
		if not readyLimiter:allow(player) then
			return
		end
		local profile = profiles[player]
		if profile == nil then
			return -- the loaded event will publish everything once ready
		end
		publishAttributes(player)
		Net.get("MatchEvent"):FireClient(player, "Profile", {
			settings = table.clone(profile.settings),
			tutorialDone = profile.tutorialDone,
			temporary = temporary[player] == true,
		})
		if temporary[player] then
			notify(player, "Warning", "Perfil temporário: nada desta sessão será salvo.")
		end
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player)
		settingLimiter:forget(player)
		readyLimiter:forget(player)
		onPlayerRemoving(player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for player in profiles do
				task.spawn(saveFor, player, false)
			end
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for player in profiles do
			pending += 1
			task.spawn(function()
				saveFor(player, true)
				pending -= 1
			end)
		end
		local deadline = os.clock() + CLOSE_TIMEOUT
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return ProfileService

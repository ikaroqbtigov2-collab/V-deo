--!strict
-- The shop and the inventory, server side. Every request is checked here; the client only asks.
--   Sync              -> sends the player's shop snapshot
--   Buy Hero <id>     -> a priced hero the player does not own
--   Buy Skin <id>     -> a skin not owned; a HERO skin needs its hero first (it can be viewed before)
--   Equip Hero <id>   -> an owned hero (used from the next match)
--   Buy Emote <id>    -> a priced emote the player does not own
--   Equip Emote <id>  -> puts an owned emote in the first empty place of the wheel;  Equip EmoteOff <id> -> takes it out
--                        (a skin marked `admin` is never sold: the administrator and their guests simply have it, AdminRules.hasSkins)
--   Equip Skin <id>   -> an owned skin;  Equip SkinDefault <ownerId> -> back to the default look
-- Buying is lobby-only (not while InMatch). Rate-limited per player. Replies on ShopState.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local HeroData = require(Config:WaitForChild("HeroData"))
local VariantData = require(Config:WaitForChild("VariantData"))
local SkinData = require(Config:WaitForChild("SkinData"))
local EmoteData = require(Config:WaitForChild("EmoteData"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local RateLimiter = require(Shared:WaitForChild("Util"):WaitForChild("RateLimiter"))

local AdminRules = require(script.Parent.Parent:WaitForChild("Rules"):WaitForChild("AdminRules"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))

local ShopService = {}

local MAX_ID = 48

local function setOf(map: any): { string }
	local out = {}
	if type(map) == "table" then
		for id, owned in map do
			if owned == true and type(id) == "string" then
				table.insert(out, id)
			end
		end
	end
	table.sort(out)
	return out
end

-- `free`: the test menu's free shop is on for this player (attribute ShopFree, set by DebugService).
-- `admin`: the player is the administrator or a guest of theirs, so the skins marked `admin` are theirs. Nobody else hears of them.
function ShopService.snapshot(profile: { [string]: any }, free: boolean?, admin: boolean?): { [string]: any }
	local equipped = ProfileService.wearable(profile.equippedSkins, admin == true)
	local skins = {}
	for id, owned in profile.ownedSkins do
		local def = SkinData.ById[id]
		skins[id] = owned == true and not (def and def.admin)
	end
	if admin then
		for _, def in SkinData.List do
			if def.admin then
				skins[def.id] = true
			end
		end
	end
	return {
		credits = profile.credits,
		free = free == true,
		ownedHeroes = setOf(profile.ownedHeroes),
		ownedSkins = setOf(skins),
		equippedHero = profile.equippedHero,
		equippedSkins = equipped,
		ownedEmotes = setOf(profile.ownedEmotes),
		emoteWheel = table.clone(profile.emoteWheel),
	}
end

-- Pure decision: what a request would do to this profile. Returns ok, message, price (to spend).
function ShopService.check(profile: { [string]: any }, inMatch: boolean, action: string, kind: string, id: string, free: boolean?, admin: boolean?): (boolean, string, number)
	local function cost(price: number): number
		return if free then 0 else price
	end
	if action == "Buy" then
		if inMatch then
			return false, "A loja só funciona no lobby.", 0
		end
		if kind == "Hero" then
			local def = (HeroData :: any)[id]
			if def == nil then
				return false, "Herói desconhecido.", 0
			elseif profile.ownedHeroes[id] == true or def.price <= 0 then
				return false, `Você já tem {def.name}.`, 0
			elseif profile.credits < cost(def.price) then
				return false, `Faltam {Format.number(def.price - profile.credits)} créditos.`, 0
			end
			return true, `{def.name} comprado.`, cost(def.price)
		elseif kind == "Skin" then
			local def = SkinData.ById[id]
			if def == nil then
				return false, "Skin desconhecida.", 0
			elseif def.admin then
				return false, "Essa skin não está à venda.", 0
			elseif profile.ownedSkins[id] == true then
				return false, `Você já tem {def.name}.`, 0
			elseif def.ownerKind == "Hero" and profile.ownedHeroes[def.owner] ~= true then
				local hero = (HeroData :: any)[def.owner]
				return false, `Compre {if hero then hero.name else "o herói"} antes desta skin.`, 0
			elseif profile.credits < cost(def.price) then
				return false, `Faltam {Format.number(def.price - profile.credits)} créditos.`, 0
			end
			return true, `Skin {def.name} comprada.`, cost(def.price)
		elseif kind == "Emote" then
			local def = EmoteData.ById[id]
			if def == nil then
				return false, "Emote desconhecido.", 0
			elseif profile.ownedEmotes[id] == true or def.price <= 0 then
				return false, `Você já tem {def.name}.`, 0
			elseif profile.credits < cost(def.price) then
				return false, `Faltam {Format.number(def.price - profile.credits)} créditos.`, 0
			end
			return true, `{def.name} comprado.`, cost(def.price)
		end
	elseif action == "Equip" then
		if kind == "Hero" then
			local def = (HeroData :: any)[id]
			if def == nil or profile.ownedHeroes[id] ~= true then
				return false, "Você não tem esse herói.", 0
			end
			return true, `{def.name} equipado.`, 0
		elseif kind == "Skin" then
			local def = SkinData.ById[id]
			local mine = def ~= nil and (if def.admin then admin == true else profile.ownedSkins[id] == true)
			if def == nil or not mine then
				return false, "Você não tem essa skin.", 0
			end
			return true, `Skin {def.name} equipada.`, 0
		elseif kind == "SkinDefault" then
			if (HeroData :: any)[id] == nil and (VariantData :: any)[id] == nil then
				return false, "Personagem desconhecido.", 0
			end
			return true, "Visual padrão equipado.", 0
		elseif kind == "Emote" or kind == "EmoteOff" then
			local def = EmoteData.ById[id]
			if def == nil or profile.ownedEmotes[id] ~= true then
				return false, "Você não tem esse emote.", 0
			end
			local place = table.find(profile.emoteWheel, id)
			if kind == "EmoteOff" then
				if place == nil then
					return false, `{def.name} não está na roleta.`, 0
				end
				return true, `{def.name} saiu da roleta.`, 0
			elseif place then
				return false, `{def.name} já está na roleta.`, 0
			elseif table.find(profile.emoteWheel, "") == nil then
				return false, "A roleta está cheia. Tire um emote antes.", 0
			end
			return true, `{def.name} na roleta.`, 0
		end
	end
	return false, "Pedido inválido.", 0
end

local function freeFor(player: Player): boolean
	return player:GetAttribute("ShopFree") == true -- the server's value: a client cannot change it here
end

function ShopService.sync(player: Player)
	local profile = ProfileService.get(player)
	if profile then
		Net.get("ShopState"):FireClient(player, ShopService.snapshot(profile, freeFor(player), AdminRules.hasSkins(player)), nil)
	end
end

-- Test menu: everything the shop sells becomes the player's. Returns how many things were new (pure).
function ShopService.unlockAll(profile: { [string]: any }): number
	local n = 0
	local function give(owned: { [string]: boolean }, id: string)
		if owned[id] ~= true then
			owned[id] = true
			n += 1
		end
	end
	for id in HeroData do
		give(profile.ownedHeroes, id)
	end
	for _, def in SkinData.List do
		if not def.admin then
			give(profile.ownedSkins, def.id)
		end
	end
	for _, def in EmoteData.List do
		give(profile.ownedEmotes, def.id)
	end
	return n
end

local function apply(player: Player, profile: { [string]: any }, action: string, kind: string, id: string): boolean
	local ok, message, price = ShopService.check(profile, player:GetAttribute("InMatch") == true, action, kind, id, freeFor(player), AdminRules.hasSkins(player))
	if ok and price > 0 then
		ok = EconomyService.spend(player, price)
		if not ok then
			message = "Créditos insuficientes."
		end
	end
	if ok then
		if action == "Buy" and kind == "Hero" then
			profile.ownedHeroes[id] = true
		elseif action == "Buy" and kind == "Skin" then
			profile.ownedSkins[id] = true
		elseif action == "Buy" and kind == "Emote" then
			profile.ownedEmotes[id] = true
		elseif action == "Equip" and kind == "Emote" then
			profile.emoteWheel[table.find(profile.emoteWheel, "") :: number] = id
		elseif action == "Equip" and kind == "EmoteOff" then
			profile.emoteWheel[table.find(profile.emoteWheel, id) :: number] = ""
		elseif action == "Equip" and kind == "Hero" then
			profile.equippedHero = id
		elseif action == "Equip" and kind == "Skin" then
			profile.equippedSkins[SkinData.ById[id].owner] = id
		elseif action == "Equip" and kind == "SkinDefault" then
			profile.equippedSkins[id] = nil
		end
		ProfileService.refresh(player)
	end
	Net.get("ShopState"):FireClient(player, ShopService.snapshot(profile, freeFor(player), AdminRules.hasSkins(player)), { ok = ok, text = message })
	return ok
end

function ShopService.start()
	local limiter = RateLimiter.new(6, 3)
	Net.get("ShopAction").OnServerEvent:Connect(function(player: Player, action: unknown, kind: unknown, id: unknown)
		if not limiter:allow(player) then
			return
		end
		local profile = ProfileService.get(player)
		if profile == nil or type(action) ~= "string" then
			return
		end
		if action == "Sync" then
			ShopService.sync(player)
			return
		end
		if type(kind) ~= "string" or type(id) ~= "string" or #kind > 16 or #id == 0 or #id > MAX_ID then
			return
		end
		apply(player, profile, action, kind, id)
	end)
	Players.PlayerRemoving:Connect(function(player)
		limiter:forget(player)
	end)
end

return ShopService

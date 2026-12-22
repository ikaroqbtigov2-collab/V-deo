--!strict
-- The only code that changes Créditos. Amounts come from EconomyConfig, never from a client.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local EconomyConfig = require(Config:WaitForChild("EconomyConfig"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))

local EconomyService = {}

local destructionThisMatch: { [Player]: number } = {}
local paused = false

local function validAmount(amount: number): boolean
	return type(amount) == "number" and amount == amount and amount >= 1 and amount <= EconomyConfig.MaxSingleGrant
end

-- Adds credits. Returns the amount actually granted (0 if refused).
function EconomyService.grant(player: Player, amount: number, reason: string): number
	if paused then
		return 0
	end
	local profile = ProfileService.get(player)
	if profile == nil then
		return 0
	end
	amount = math.floor(amount)
	if not validAmount(amount) then
		warn(`[EconomyService] refused grant {tostring(amount)} ({reason}) to {player.Name}`)
		return 0
	end
	profile.credits += amount
	profile.stats.creditsEarned += amount
	ProfileService.refresh(player)
	return amount
end

-- Named reward from EconomyConfig.Rewards (Participation, Win, Elimination, Assist, SavePedestrian).
function EconomyService.reward(player: Player, rewardKey: string): number
	local amount = (EconomyConfig.Rewards :: any)[rewardKey]
	if type(amount) ~= "number" then
		warn(`[EconomyService] unknown reward {rewardKey}`)
		return 0
	end
	return EconomyService.grant(player, amount, rewardKey)
end

-- Destruction credits for variants, capped per match.
function EconomyService.rewardDestruction(player: Player, points: number): number
	local used = destructionThisMatch[player] or 0
	local room = EconomyConfig.DestructionCapPerMatch - used
	local amount = math.min(math.floor(points), room)
	if amount < 1 then
		return 0
	end
	local granted = EconomyService.grant(player, amount, "Destruction")
	destructionThisMatch[player] = used + granted
	return granted
end

-- Removes credits if the balance allows. Returns true on success. (Used by the shop.)
function EconomyService.spend(player: Player, amount: number): boolean
	local profile = ProfileService.get(player)
	if profile == nil or not validAmount(amount) or profile.credits < amount then
		return false
	end
	profile.credits -= amount
	ProfileService.refresh(player)
	return true
end

-- Test menu: credits as a present, even while a test match pays nothing. They do not count as earned.
-- Returns what was added (0 = the balance is at the limit).
function EconomyService.gift(player: Player, amount: number): number
	local profile = ProfileService.get(player)
	if profile == nil or type(amount) ~= "number" or amount ~= amount then
		return 0
	end
	local added = math.clamp(math.floor(amount), 0, math.max(EconomyConfig.MaxTestCredits - profile.credits, 0))
	if added > 0 then
		profile.credits += added
		ProfileService.refresh(player)
	end
	return added
end

-- Test matches (the test menu) pay nothing.
function EconomyService.setPaused(on: boolean)
	paused = on
end

function EconomyService.resetMatch()
	table.clear(destructionThisMatch)
end

function EconomyService.forget(player: Player)
	destructionThisMatch[player] = nil
end

return EconomyService

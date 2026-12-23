--!strict
-- The only code that changes Créditos. Amounts come from EconomyConfig, never from a client.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local EconomyConfig = require(Config:WaitForChild("EconomyConfig"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))

local EconomyService = {}

local destructionThisMatch: { [Player]: number } = {}
local paused = false

-- What each participant did in this match and what it paid: the lines of the result screen.
-- Kept in a test match too (there it pays 0).
export type Tally = { count: { [string]: number }, paid: { [string]: number } }
local tallies: { [Instance]: Tally } = {}

local LINES = { "Participation", "Win", "Elimination", "Assist", "SavePedestrian", "Destruction" } -- in this order

function EconomyService.note(who: Instance, key: string, count: number, paid: number)
	local t = tallies[who]
	if t == nil then
		t = { count = {}, paid = {} }
		tallies[who] = t
	end
	t.count[key] = (t.count[key] or 0) + count
	t.paid[key] = (t.paid[key] or 0) + paid
end

function EconomyService.countOf(who: Instance, key: string): number
	local t = tallies[who]
	return t and t.count[key] or 0
end

-- { key, count, paid } of everything that paid something, and the sum.
function EconomyService.breakdown(who: Instance): ({ { key: string, count: number, paid: number } }, number)
	local out, total = {}, 0
	local t = tallies[who]
	if t then
		for _, key in LINES do
			local paid = t.paid[key] or 0
			if paid > 0 then
				table.insert(out, { key = key, count = t.count[key] or 0, paid = paid })
				total += paid
			end
		end
	end
	return out, total
end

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
	local paid = EconomyService.grant(player, amount, rewardKey)
	EconomyService.note(player, rewardKey, 1, paid)
	return paid
end

-- Destruction credits for variants, capped per match. `fell`: a whole building came down.
function EconomyService.rewardDestruction(player: Player, points: number, fell: boolean?): number
	EconomyService.note(player, "Broken", points, 0)
	if fell then
		EconomyService.note(player, "Buildings", 1, 0)
	end
	local used = destructionThisMatch[player] or 0
	local room = EconomyConfig.DestructionCapPerMatch - used
	local amount = math.min(math.floor(points), room)
	if amount < 1 then
		return 0
	end
	local granted = EconomyService.grant(player, amount, "Destruction")
	destructionThisMatch[player] = used + granted
	EconomyService.note(player, "Destruction", 1, granted)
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
	table.clear(tallies)
end

function EconomyService.forget(player: Player)
	destructionThisMatch[player] = nil
	tallies[player] = nil
end

return EconomyService

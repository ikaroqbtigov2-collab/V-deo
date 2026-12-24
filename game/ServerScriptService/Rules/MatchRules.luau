--!strict
-- Pure match rules: when to start, how deaths resolve, who wins, where heroes respawn.

export type StartConfig = {
	TeamSize: number,
	MinPlayers: number,
	FullWaitSeconds: number,
	PartialWaitSeconds: number,
}

export type Snapshot = {
	variantsAlive: number, -- variants still in the match
	heroesRemaining: number, -- heroes alive or waiting to respawn (lives left)
	timeLeft: number,
}

export type Winner = "Hero" | "Variant"

local MatchRules = {}

-- Returns (variants, heroes) for `count` players. A variant is stronger than a hero, so with an odd count the
-- extra player is a hero: 3 -> 1 v 2, 5 -> 2 v 3, 7 -> 3 v 4, 9 -> 4 v 5.
function MatchRules.teamSizes(count: number, teamSize: number): (number, number)
	local playing = math.min(count, teamSize * 2)
	local variants = playing // 2
	return variants, playing - variants
end

-- Returns (shouldStart, variants, heroes).
function MatchRules.canStart(count: number, waited: number, cfg: StartConfig): (boolean, number, number)
	local full = count >= cfg.TeamSize * 2 and waited >= cfg.FullWaitSeconds
	if full or (count >= cfg.MinPlayers and waited >= cfg.PartialWaitSeconds) then
		return true, MatchRules.teamSizes(count, cfg.TeamSize)
	end
	return false, 0, 0
end

-- A hero died with `livesBefore` lives. Returns (livesLeft, eliminated).
function MatchRules.heroDeath(livesBefore: number): (number, boolean)
	local left = math.max(0, livesBefore - 1)
	return left, left == 0
end

-- Returns the winner and a reason id, or nil while the match goes on.
-- Heroes win the instant every variant is down, so that check comes first.
function MatchRules.evaluate(s: Snapshot): (Winner?, string?)
	if s.variantsAlive <= 0 then
		return "Hero", "AllVariantsDown"
	end
	if s.heroesRemaining <= 0 then
		return "Variant", "AllHeroesOut"
	end
	if s.timeLeft <= 0 then
		return "Variant", "TimeUp"
	end
	return nil, nil
end

-- Roster bookkeeping. Works on any table with these fields (MatchService's participants do).
export type RosterEntry = {
	team: string, -- "Hero" | "Variant", or "Neutral" (test menu): on neither side, and it always comes back
	lives: number,
	alive: boolean,
	eliminated: boolean,
	left: boolean,
}

-- Heroes still in play (alive or waiting to respawn) and variants still in play.
function MatchRules.countTeams(entries: { [any]: RosterEntry }): (number, number)
	local heroes, variants = 0, 0
	for _, e in entries do
		if not e.eliminated and not e.left then
			if e.team == "Hero" then
				heroes += 1
			elseif e.team == "Variant" then
				variants += 1
			end
		end
	end
	return heroes, variants
end

-- Applies a death. Returns "Respawn" (hero with lives left), "Eliminated" or "Ignored".
function MatchRules.applyDeath(e: RosterEntry): string
	if e.eliminated or e.left or not e.alive then
		return "Ignored"
	end
	e.alive = false
	if e.team == "Neutral" then
		return "Respawn"
	elseif e.team == "Variant" then
		e.eliminated = true
		e.lives = 0
		return "Eliminated"
	end
	local left, out = MatchRules.heroDeath(e.lives)
	e.lives = left
	if out then
		e.eliminated = true
		return "Eliminated"
	end
	return "Respawn"
end

-- Leaving counts as eliminated.
function MatchRules.applyLeave(e: RosterEntry)
	e.left = true
	e.eliminated = true
	e.alive = false
	e.lives = 0
end

-- Index of the spawn whose nearest threat is farthest away. With no threats, a random spawn.
function MatchRules.pickSafeSpawn(spawns: { Vector3 }, threats: { Vector3 }, rng: Random): number
	assert(#spawns > 0, "no spawns")
	if #threats == 0 then
		return rng:NextInteger(1, #spawns)
	end
	local bestIndex, bestDistance = 1, -math.huge
	for index, spawnPos in spawns do
		local nearest = math.huge
		for _, threat in threats do
			nearest = math.min(nearest, (spawnPos - threat).Magnitude)
		end
		if nearest > bestDistance then
			bestIndex, bestDistance = index, nearest
		end
	end
	return bestIndex
end

-- What a participant is paid for at the end of a match (keys of EconomyConfig.Rewards; destruction is granted live, capped).
function MatchRules.endRewards(team: Winner, winner: Winner?): { string }
	return if winner ~= nil and team == winner then { "Participation", "Win" } else { "Participation" }
end

-- Who gets elimination / assist credit. `hits` maps attacker id -> last hit time.
function MatchRules.creditKill(hits: { [any]: number }, victim: any, now: number, window: number): (any?, { any })
	local killer, killerTime = nil, -math.huge
	local recent = {}
	for attacker, t in hits do
		if attacker ~= victim and now - t <= window then
			table.insert(recent, attacker)
			if t > killerTime then
				killer, killerTime = attacker, t
			end
		end
	end
	local assists = {}
	for _, attacker in recent do
		if attacker ~= killer then
			table.insert(assists, attacker)
		end
	end
	return killer, assists
end

return MatchRules

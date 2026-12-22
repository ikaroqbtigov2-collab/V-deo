--!strict
-- Round loop: Intermission (30 s) -> Draft (8 s) -> Match (10 min) -> Result (12 s).
-- Owns teams, lives, respawns, eliminations, victory and the full cleanup between matches.
-- Every rule decision is delegated to the pure modules in ServerScriptService.Rules.
-- Timestamps use Workspace:GetServerTimeNow() so clients can count down on their own.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Util = Shared:WaitForChild("Util")
local Rules = script.Parent.Parent:WaitForChild("Rules")

local EconomyConfig = require(Config:WaitForChild("EconomyConfig"))
local HeroData = require(Config:WaitForChild("HeroData"))
local MatchConfig = require(Config:WaitForChild("MatchConfig"))
local VariantData = require(Config:WaitForChild("VariantData"))
local Maid = require(Util:WaitForChild("Maid"))
local TrainTimeline = require(Shared:WaitForChild("Lobby"):WaitForChild("TrainTimeline"))
local Net = require(Util:WaitForChild("Net"))
local MatchRules = require(Rules:WaitForChild("MatchRules"))
local TeamDraft = require(Rules:WaitForChild("TeamDraft"))
local VariantPicker = require(Rules:WaitForChild("VariantPicker"))

local CharacterService = require(script.Parent:WaitForChild("CharacterService"))
local CombatService = require(script.Parent:WaitForChild("CombatService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local LobbyService = require(script.Parent:WaitForChild("LobbyService"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))

type Team = "Hero" | "Variant"
type Participant = {
	player: Player,
	name: string,
	team: Team,
	characterId: string,
	characterName: string,
	health: number,
	lives: number,
	alive: boolean,
	eliminated: boolean,
	left: boolean,
	hits: { [Player]: number },
	earned: number,
	eliminations: number,
}

local MatchService = {}

local rng = Random.new()
local state: Folder
local phase = "Intermission"
local phaseEndsAt = 0
local waitingSince = 0
local participants: { [Player]: Participant } = {}
local matchMaid = Maid.new()
local playerMaids: { [Player]: any } = {}
local lastResultLines: { string } = {}
local phaseListeners: { (string) -> () } = {}

-- Phase hooks for the city services. Called with the new phase name, and with "Cleanup" after a
-- match is torn down (reset destruction, traffic, rescue, lighting there).
local function firePhase(name: string)
	for _, listener in phaseListeners do
		task.spawn(listener, name)
	end
end

local sortedVariantIds: { string } = {}
for id in VariantData do
	table.insert(sortedVariantIds, id)
end
table.sort(sortedVariantIds)

local function now(): number
	return Workspace:GetServerTimeNow()
end

-- State replication ---------------------------------------------------------------------------

local function counts(): (number, number)
	return MatchRules.countTeams(participants :: any)
end

local function publishCounts()
	local heroes, variants = counts()
	state:SetAttribute("HeroesAlive", heroes)
	state:SetAttribute("VariantsAlive", variants)
end

local function setPhase(newPhase: string, duration: number?, status: string)
	phase = newPhase
	phaseEndsAt = if duration then now() + duration else 0
	state:SetAttribute("Phase", newPhase)
	state:SetAttribute("PhaseEndsAt", phaseEndsAt)
	state:SetAttribute("StatusText", status)
	Net.get("MatchEvent"):FireAllClients("Phase", { phase = newPhase, endsAt = phaseEndsAt, status = status })
	firePhase(newPhase)
end

local function setStatus(status: string)
	state:SetAttribute("StatusText", status)
end

local function publishParticipant(p: Participant)
	local player = p.player
	if player.Parent == nil then
		return
	end
	player:SetAttribute("Team", p.team)
	player:SetAttribute("InMatch", true)
	player:SetAttribute("Alive", p.alive)
	player:SetAttribute("Eliminated", p.eliminated)
	player:SetAttribute("Lives", if p.team == "Hero" then p.lives else 0)
	player:SetAttribute("CharacterId", p.characterId)
	player:SetAttribute("CharacterName", p.characterName)
end

local function clearPlayerMatchAttributes(player: Player)
	for _, name in { "Team", "CharacterId", "CharacterName" } do
		player:SetAttribute(name, "")
	end
	player:SetAttribute("InMatch", false)
	player:SetAttribute("Alive", false)
	player:SetAttribute("Eliminated", false)
	player:SetAttribute("Lives", 0)
	player:SetAttribute("RespawnAt", 0)
	player:SetAttribute("TrainDoor", "")
end

local function notifyAll(kind: string, text: string)
	Net.get("Notify"):FireAllClients(kind, text)
end

-- Spawning -----------------------------------------------------------------------------------

local function spawnParts(team: Team): { BasePart }
	local folder = Workspace:WaitForChild("MatchSpawns"):FindFirstChild(team)
	local out = {}
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("BasePart") then
				table.insert(out, child)
			end
		end
	end
	assert(#out > 0, `no match spawns for {team}`)
	return out
end

-- Loads a fresh character and places it. `configure` runs on the new humanoid.
local function spawnAt(player: Player, cframe: CFrame, configure: ((Humanoid) -> ())?)
	if player.Parent == nil then
		return
	end
	player:LoadCharacter()
	local character = player.Character
	if character == nil then
		return
	end
	character:PivotTo(cframe)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and configure then
		configure(humanoid)
	end
	-- R6 check, costume, speed and combat registration (lobby: the equipped hero, training only)
	CharacterService.prepare(player, character)
end

local function spawnInLobby(player: Player)
	-- an eliminated player still has InMatch set: the body is marked as a lobby body all the same,
	-- so it is the player (their avatar) and not the hero
	spawnAt(player, LobbyService.lobbySpawnCFrame(), function(humanoid: Humanoid)
		local character = humanoid.Parent
		if character then
			character:SetAttribute("Team", "Lobby")
		end
	end)
end

local function configureFor(p: Participant): (Humanoid) -> ()
	return function(humanoid: Humanoid)
		humanoid.MaxHealth = p.health
		humanoid.Health = p.health
		local character = humanoid.Parent
		if character then
			character:SetAttribute("Team", p.team)
			character:SetAttribute("CharacterId", p.characterId)
		end
	end
end

local function aliveVariantPositions(): { Vector3 }
	local out = {}
	for _, p in participants do
		if p.team == "Variant" and p.alive and not p.eliminated then
			local character = p.player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				table.insert(out, root.Position)
			end
		end
	end
	return out
end

local function spawnHeroSafely(p: Participant)
	local parts = spawnParts("Hero")
	local positions = {}
	for i, part in parts do
		positions[i] = part.Position
	end
	local index = MatchRules.pickSafeSpawn(positions, aliveVariantPositions(), rng)
	local part = parts[index]
	p.alive = true
	publishParticipant(p)
	local jitter = Vector3.new(rng:NextNumber(-6, 6), 4, rng:NextNumber(-6, 6))
	spawnAt(p.player, part.CFrame + jitter, configureFor(p))
end

-- Deaths, eliminations, kill credit ----------------------------------------------------------

-- Called after MatchRules.applyDeath / applyLeave marked `p` as eliminated.
local function onEliminated(p: Participant, announce: boolean)
	publishParticipant(p)
	publishCounts()
	if announce then
		local teamWord = if p.team == "Hero" then "O herói" else "A variante"
		notifyAll("Elimination", `{teamWord} {p.characterName} ({p.name}) foi eliminado!`)
	end
	if not p.left then
		-- Back to the lobby to spectate (the client switches the camera to teammates).
		local player = p.player
		matchMaid:give(task.delay(MatchConfig.LobbyRespawnSeconds, function()
			if participants[player] == p and phase == "Match" then
				spawnInLobby(player)
			end
		end))
	end
end

local function creditKill(victim: Participant)
	local killer, assists = MatchRules.creditKill(victim.hits, victim.player, now(), MatchConfig.AssistWindowSeconds)
	if killer then
		local k = participants[killer]
		if k and not k.left and k.team ~= victim.team then
			k.earned += EconomyService.reward(k.player, "Elimination")
			k.eliminations += 1
			local profile = ProfileService.get(k.player)
			if profile then
				profile.stats.eliminations += 1
			end
		end
	end
	for _, helper in assists do
		local a = participants[helper]
		if a and not a.left and a.team ~= victim.team then
			a.earned += EconomyService.reward(a.player, "Assist")
			local profile = ProfileService.get(a.player)
			if profile then
				profile.stats.assists += 1
			end
		end
	end
	table.clear(victim.hits)
end

local function onDied(player: Player)
	local p = participants[player]
	if p == nil or phase ~= "Match" or p.eliminated then
		-- Lobby death (training, falling): simply come back.
		task.delay(MatchConfig.LobbyRespawnSeconds, function()
			local current = participants[player]
			if player.Parent and (current == nil or current.eliminated or phase ~= "Match") then
				spawnInLobby(player)
			end
		end)
		return
	end
	if not p.alive then
		return -- already handled (old character)
	end
	creditKill(p)
	local outcome = MatchRules.applyDeath(p :: any)
	if outcome == "Eliminated" then
		onEliminated(p, true)
		return
	elseif outcome ~= "Respawn" then
		return
	end
	local respawnAt = now() + MatchConfig.HeroRespawnSeconds
	player:SetAttribute("RespawnAt", respawnAt)
	publishParticipant(p)
	publishCounts()
	matchMaid:give(task.delay(MatchConfig.HeroRespawnSeconds, function()
		if participants[player] == p and phase == "Match" and not p.eliminated and not p.left then
			player:SetAttribute("RespawnAt", 0)
			spawnHeroSafely(p)
		end
	end))
end

-- Phases -------------------------------------------------------------------------------------

local function eligiblePlayers(): { Player }
	local out = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("ProfileLoaded") == true then
			table.insert(out, player)
		end
	end
	return out
end

local enterIntermission: () -> ()

local function enterResult(winner: Team?, reason: string?)
	local teamName = if winner then (MatchConfig.TeamNames :: any)[winner] else "Ninguém"
	local reasonText = if reason == "AllVariantsDown"
		then "Todas as variantes foram derrotadas."
		elseif reason == "AllHeroesOut" then "Os heróis ficaram sem vidas."
		elseif reason == "TimeUp" then "O tempo acabou com variantes de pé."
		else "A partida foi encerrada."
	local headline = if winner then `{teamName} venceram!` else "Partida encerrada."
	setPhase("Result", MatchConfig.ResultSeconds, `{headline} {reasonText}`)

	local summary = {}
	for player, p in participants do
		if not p.left and player.Parent then
			local amount, _ = MatchRules.endRewards(EconomyConfig.Rewards, p.team, winner)
			p.earned += EconomyService.grant(player, amount, "MatchEnd")
			local profile = ProfileService.get(player)
			if profile then
				profile.stats.matches += 1
				if winner == p.team then
					profile.stats.wins += 1
				end
				profile.stats.lastWasVariant = p.team == "Variant"
				if p.team == "Variant" then
					profile.stats.timesVariant += 1
				end
			end
		end
		table.insert(summary, {
			name = p.name,
			team = p.team,
			character = p.characterName,
			earned = p.earned,
			eliminations = p.eliminations,
			survived = not p.eliminated and not p.left,
			left = p.left,
		})
	end
	table.sort(summary, function(a, b)
		return a.earned > b.earned
	end)
	Net.get("MatchEvent"):FireAllClients("Result", { winner = winner, reason = reason, players = summary })

	lastResultLines = { if winner then `Vencedor: {teamName}` else "Sem vencedor", "" }
	for i, row in summary do
		if i > 8 then
			break
		end
		local tag = if row.team == "Hero" then "[H]" else "[V]"
		table.insert(lastResultLines, `{tag} {row.name} — {row.character} — +{row.earned}`)
	end
	LobbyService.setScoreboard("Última partida", lastResultLines)
	LobbyService.setNews(if winner then `{teamName} venceram a última partida.` else "A última partida terminou sem vencedor.")
end

local function cleanupMatch()
	matchMaid:clean()
	EconomyService.resetMatch()
	CombatService.resetAll()
	local toRespawn = {}
	for player, p in participants do
		if not p.left and player.Parent then
			table.insert(toRespawn, player)
		end
		if player.Parent then
			clearPlayerMatchAttributes(player)
		end
	end
	table.clear(participants)
	LobbyService.clearPodiums()
	publishCounts()
	state:SetAttribute("HeroesTotal", 0)
	state:SetAttribute("VariantsTotal", 0)
	for _, player in toRespawn do
		task.spawn(spawnInLobby, player)
	end
	firePhase("Cleanup")
end

local function enterMatch()
	setPhase("Match", MatchConfig.MatchSeconds, "As variantes chegaram à cidade.")
	LobbyService.setNews("Cidade: variantes à solta. Heróis a caminho.")
	local variantParts = spawnParts("Variant")
	local shuffled = TeamDraft.selectParticipants(variantParts, #variantParts, rng)
	local index = 0
	for player, p in participants do
		if player.Parent == nil then
			p.left = true
			p.eliminated = true
			continue
		end
		p.alive = true
		publishParticipant(p)
		if p.team == "Variant" then
			index += 1
			local part = shuffled[((index - 1) % #shuffled) + 1] :: BasePart
			task.spawn(spawnAt, player, part.CFrame + Vector3.new(0, 4, 0), configureFor(p))
		else
			task.spawn(spawnHeroSafely, p)
		end
	end
	publishCounts()
end

local function enterDraft(perTeam: number): boolean
	local eligible = eligiblePlayers()
	if #eligible < perTeam * 2 then
		return false
	end
	local chosen = TeamDraft.selectParticipants(eligible, perTeam * 2, rng)
	local candidates = {}
	for _, player in chosen do
		local profile = ProfileService.get(player)
		table.insert(candidates, { id = player, wasVariant = profile ~= nil and profile.stats.lastWasVariant == true })
	end
	local variantPlayers, heroPlayers = TeamDraft.draft(candidates, perTeam, MatchConfig.RepeatVariantWeight, rng)
	local variantIds = VariantPicker.pick(sortedVariantIds, #variantPlayers, rng)

	setPhase("Draft", MatchConfig.DraftSeconds, "Sorteio dos times")
	-- The lobby train arrives now; clients animate it from this server time (TrainTimeline).
	state:SetAttribute("TrainArriveAt", now())
	local heroNames, variantNames = {}, {}

	for i, player in variantPlayers do
		local def = VariantData[variantIds[i]]
		local p: Participant = {
			player = player,
			name = player.DisplayName,
			team = "Variant",
			characterId = def.id,
			characterName = def.name,
			health = def.health,
			lives = 0,
			alive = false,
			eliminated = false,
			left = false,
			hits = {},
			earned = 0,
			eliminations = 0,
		}
		participants[player] = p
		table.insert(variantNames, player.DisplayName)
		publishParticipant(p)
		player:SetAttribute("TrainDoor", TrainTimeline.doorFor("Variant", i))
		local reel = VariantPicker.rouletteReel(sortedVariantIds, def.id, 14, rng)
		local reelNames = {}
		for j, id in reel do
			reelNames[j] = VariantData[id].name
		end
		Net.get("MatchEvent"):FireClient(player, "Roulette", { reel = reelNames, result = def.name, resultId = def.id })
	end

	for heroSlot, player in heroPlayers do
		local profile = ProfileService.get(player)
		local heroId = profile and profile.equippedHero or EconomyConfig.DefaultHero
		local def = HeroData[heroId] or HeroData[EconomyConfig.DefaultHero]
		local p: Participant = {
			player = player,
			name = player.DisplayName,
			team = "Hero",
			characterId = def.id,
			characterName = def.name,
			health = def.health,
			lives = MatchConfig.HeroLives,
			alive = false,
			eliminated = false,
			left = false,
			hits = {},
			earned = 0,
			eliminations = 0,
		}
		participants[player] = p
		table.insert(heroNames, player.DisplayName)
		publishParticipant(p)
		player:SetAttribute("TrainDoor", TrainTimeline.doorFor("Hero", heroSlot))
	end

	state:SetAttribute("HeroesTotal", #heroPlayers)
	state:SetAttribute("VariantsTotal", #variantPlayers)
	publishCounts()
	LobbyService.setPodiums(heroNames, variantNames)
	for i, player in heroPlayers do
		local cf = LobbyService.podiumCFrame("Hero", i)
		if cf and player.Character then
			player.Character:PivotTo(cf)
		end
	end
	for i, player in variantPlayers do
		local cf = LobbyService.podiumCFrame("Variant", i)
		if cf and player.Character then
			player.Character:PivotTo(cf)
		end
	end
	Net.get("MatchEvent"):FireAllClients("Draft", { heroes = heroNames, variants = variantNames })
	return true
end

enterIntermission = function()
	waitingSince = now()
	setPhase("Intermission", MatchConfig.FullWaitSeconds, "Próximo trem em instantes")
end

local function tick()
	local t = now()
	if phase == "Intermission" then
		local eligible = #eligiblePlayers()
		if t < phaseEndsAt then
			if eligible < MatchConfig.MinPlayers then
				setStatus(`Esperando mais gente ({eligible}/{MatchConfig.MinPlayers})`)
			else
				setStatus(`{eligible} jogadores prontos`)
			end
			return
		end
		local start, perTeam = MatchRules.canStart(eligible, t - waitingSince, MatchConfig)
		if start and enterDraft(perTeam) then
			return
		end
		-- Not enough yet: keep waiting, re-check soon (full servers wait up to PartialWaitSeconds).
		local untilPartial = waitingSince + MatchConfig.PartialWaitSeconds - t
		local extra = if untilPartial > 0 then untilPartial else MatchConfig.WaitingRecheckSeconds
		phaseEndsAt = t + extra
		state:SetAttribute("PhaseEndsAt", phaseEndsAt)
		if eligible < MatchConfig.MinPlayers then
			setStatus(`Esperando mais gente ({eligible}/{MatchConfig.MinPlayers})`)
		else
			setStatus(`Esperando mais jogadores ({eligible}/{MatchConfig.MaxPlayers})`)
		end
	elseif phase == "Draft" then
		if t >= phaseEndsAt then
			enterMatch()
		end
	elseif phase == "Match" then
		local heroesRemaining, variantsAlive = counts()
		local winner, reason = MatchRules.evaluate({
			variantsAlive = variantsAlive,
			heroesRemaining = heroesRemaining,
			timeLeft = phaseEndsAt - t,
		})
		if heroesRemaining + variantsAlive == 0 then
			enterResult(nil, "Abandoned")
		elseif winner then
			enterResult(winner, reason)
		end
	elseif phase == "Result" then
		if t >= phaseEndsAt then
			cleanupMatch()
			enterIntermission()
		end
	end
end

-- Public API for later slices ----------------------------------------------------------------

-- Combat calls this whenever `attacker` damages `victim` (both players). Used for kill credit.
function MatchService.reportHit(attacker: Player, victim: Player)
	if phase ~= "Match" then
		return
	end
	local a, v = participants[attacker], participants[victim]
	if a == nil or v == nil or a.team == v.team or a.eliminated or v.eliminated then
		return
	end
	v.hits[attacker] = now()
end

function MatchService.onPhase(listener: (string) -> ())
	table.insert(phaseListeners, listener)
end

function MatchService.getPhase(): string
	return phase
end

function MatchService.getTeam(player: Player): Team?
	local p = participants[player]
	return p and p.team
end

-- Player lifecycle ---------------------------------------------------------------------------

local function onCharacterAdded(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if humanoid == nil then
		return
	end
	local maid = playerMaids[player]
	if maid == nil then
		return
	end
	maid:give(humanoid.Died:Once(function()
		onDied(player)
	end))
end

local function onPlayerLoaded(player: Player)
	clearPlayerMatchAttributes(player)
	if player.Parent then
		spawnInLobby(player)
	end
end

local function onPlayerAdded(player: Player)
	local maid = Maid.new()
	playerMaids[player] = maid
	maid:give(player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end))
end

local function onPlayerRemoving(player: Player)
	local p = participants[player]
	if p then
		-- Leaving counts as eliminated.
		local wasOut = p.eliminated
		MatchRules.applyLeave(p :: any)
		if phase == "Match" and not wasOut then
			onEliminated(p, false)
			notifyAll("Elimination", `{p.name} saiu da partida.`)
		end
		publishCounts()
	end
	EconomyService.forget(player)
	local maid = playerMaids[player]
	if maid then
		maid:clean()
		playerMaids[player] = nil
	end
end

function MatchService.start()
	Players.CharacterAutoLoads = false
	state = ReplicatedStorage:WaitForChild("MatchState") :: Folder -- created by Main
	state:SetAttribute("HeroesTotal", 0)
	state:SetAttribute("VariantsTotal", 0)
	publishCounts()

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	ProfileService.onLoaded(onPlayerLoaded)
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("ProfileLoaded") then
			task.spawn(onPlayerLoaded, player)
		end
	end

	enterIntermission()
	task.spawn(function()
		while true do
			local ok, err = pcall(tick)
			if not ok then
				warn(`[MatchService] tick error: {err}`)
			end
			task.wait(0.25)
		end
	end)
end

return MatchService

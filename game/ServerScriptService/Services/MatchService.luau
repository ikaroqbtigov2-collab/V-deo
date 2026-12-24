--!strict
-- Round loop: Intermission (30 s) -> Draft (16 s) -> Match (10 min) -> Result (12 s).
-- A match opens with the arrival of the variants: everybody watches the same scene and nobody can be hurt
-- until MatchState.TruceUntil.
-- Owns teams, lives, respawns, eliminations, victory and the full cleanup between matches.
-- Every rule decision is delegated to the pure modules in ServerScriptService.Rules.
-- A participant sits in a "seat": a Player, or a bot's seat (a Folder made by BotService that takes the
-- same attributes). Test matches ("sandbox") are started by the test menu (DebugService): they
-- may have one team only, may never end, and pay no credits and no statistics.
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

local BotService = require(script.Parent:WaitForChild("BotService"))
local CharacterService = require(script.Parent:WaitForChild("CharacterService"))
local CombatService = require(script.Parent:WaitForChild("CombatService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local Teams = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Combat"):WaitForChild("Teams"))
local LobbyService = require(script.Parent:WaitForChild("LobbyService"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))

type Kind = "Hero" | "Variant" -- what somebody is
type Team = Kind | "Neutral" -- whose side they are on; only the test menu makes anyone neutral (Combat/Teams)
type Seat = any -- Player | Folder (a bot)
type Participant = {
	player: Seat,
	name: string,
	team: Team,
	kind: Kind,
	characterId: string,
	characterName: string,
	health: number,
	lives: number,
	alive: boolean,
	eliminated: boolean,
	left: boolean,
	back: boolean?, -- already in the lobby, from the result screen
	hits: { [Seat]: number },
	earned: number,
	eliminations: number,
}

local MatchService = {}

local rng = Random.new()
local state: Folder
local phase = "Intermission"
local phaseEndsAt = 0
local truceUntil = 0 -- server time; nobody can be hurt before it (the arrival of the variants)
local waitingSince = 0
local participants: { [Seat]: Participant } = {}
local sandbox: { endless: boolean }? = nil -- a test match is on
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

local function bodyOf(seat: Seat): Model?
	if BotService.isBot(seat) then
		return BotService.body(seat)
	end
	return seat.Character
end

-- Who somebody looks like, for the figures of the entrance and of the result.
local function face(p: Participant): { [string]: any }
	local skin = p.player:GetAttribute(`Skin_{p.characterId}`)
	return {
		uid = if p.player:IsA("Player") then p.player.UserId else 0,
		name = p.name,
		team = p.kind,
		id = p.characterId,
		skin = if type(skin) == "string" then skin else nil,
		avatar = p.player:GetAttribute("AvatarOf"), -- a bot in "Yourself" wears the avatar of who asked for it
	}
end

local function newParticipant(seat: Seat, kind: Kind, id: string, neutral: boolean?): Participant
	local team: Team = if neutral then "Neutral" else kind
	local def: any = if kind == "Variant" then VariantData[id] else HeroData[id]
	return {
		player = seat,
		name = if seat:IsA("Player") then seat.DisplayName else seat.Name,
		team = team,
		kind = kind,
		characterId = def.id,
		characterName = def.name,
		health = def.health,
		lives = if team == "Hero" then MatchConfig.HeroLives else 0,
		alive = false,
		eliminated = false,
		left = false,
		hits = {},
		earned = 0,
		eliminations = 0,
	}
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

local function publishTotals()
	local totals = { Hero = 0, Variant = 0 }
	for _, p in participants do
		if not p.left and p.team ~= "Neutral" then
			totals[p.team] += 1
		end
	end
	state:SetAttribute("HeroesTotal", totals.Hero)
	state:SetAttribute("VariantsTotal", totals.Variant)
	publishCounts()
end

local function setPhase(newPhase: string, duration: number?, status: string)
	phase = newPhase
	phaseEndsAt = if duration then now() + duration else 0
	state:SetAttribute("Phase", newPhase)
	state:SetAttribute("PhaseEndsAt", phaseEndsAt)
	state:SetAttribute("StatusText", status)
	Net.get("MatchEvent"):FireAllClients("Phase", { phase = newPhase, endsAt = phaseEndsAt, status = status, starts = truceUntil })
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
	player:SetAttribute("Kind", p.kind) -- before the team: who listens to that reads both
	player:SetAttribute("Team", p.team)
	player:SetAttribute("InMatch", true)
	player:SetAttribute("Alive", p.alive)
	player:SetAttribute("Eliminated", p.eliminated)
	player:SetAttribute("Lives", if p.team == "Hero" then p.lives else 0)
	player:SetAttribute("CharacterId", p.characterId)
	player:SetAttribute("CharacterName", p.characterName)
end

local function clearPlayerMatchAttributes(player: Player)
	for _, name in { "Kind", "Team", "CharacterId", "CharacterName" } do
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

local function spawnParts(team: Kind): { BasePart }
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
local function spawnAt(player: Seat, cframe: CFrame, configure: ((Humanoid) -> ())?)
	if player.Parent == nil then
		return
	end
	local character: Model?
	if BotService.isBot(player) then
		character = BotService.load(player, cframe)
	else
		player:LoadCharacter()
		character = player.Character
	end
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
	if BotService.isBot(player) then
		BotService.ready(player)
	end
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
			local character = bodyOf(p.player)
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

local function spawnVariant(p: Participant, part: BasePart?)
	local parts = spawnParts("Variant")
	local at = part or parts[rng:NextInteger(1, #parts)]
	p.alive = true
	publishParticipant(p)
	spawnAt(p.player, at.CFrame + Vector3.new(0, 4, 0), configureFor(p))
end

local function spawnParticipant(p: Participant)
	if p.kind == "Variant" then
		spawnVariant(p, nil)
	else
		spawnHeroSafely(p)
	end
end

-- Deaths, eliminations, kill credit ----------------------------------------------------------

-- Called after MatchRules.applyDeath / applyLeave marked `p` as eliminated.
local function onEliminated(p: Participant, announce: boolean)
	publishParticipant(p)
	publishCounts()
	if announce then
		local what = if p.team == "Hero" then "fora da partida" else "derrotada"
		local teamWord = if p.team == "Hero" then "Herói" else "Variante"
		notifyAll("Elimination", `{teamWord} {what}: {p.characterName} ({p.name}).`)
	end
	if not p.left and not BotService.isBot(p.player) then
		-- Back to the lobby to spectate (the client switches the camera to teammates).
		local player = p.player
		matchMaid:give(task.delay(MatchConfig.LobbyRespawnSeconds, function()
			if participants[player] == p and phase == "Match" and p.eliminated then
				spawnInLobby(player)
			end
		end))
	end
end

local function creditKill(victim: Participant)
	-- (in a test match EconomyService is paused and profiles are left alone)
	local killer, assists = MatchRules.creditKill(victim.hits, victim.player, now(), MatchConfig.AssistWindowSeconds)
	if killer then
		local k = participants[killer]
		if k and not k.left and Teams.rivals(k :: any, victim :: any) then
			k.earned += EconomyService.reward(k.player, "Elimination")
			k.eliminations += 1
			local profile = if sandbox then nil else ProfileService.get(k.player)
			if profile then
				profile.stats.eliminations += 1
			end
		end
	end
	for _, helper in assists do
		local a = participants[helper]
		if a and not a.left and Teams.rivals(a :: any, victim :: any) then
			a.earned += EconomyService.reward(a.player, "Assist")
			local profile = if sandbox then nil else ProfileService.get(a.player)
			if profile then
				profile.stats.assists += 1
			end
		end
	end
	table.clear(victim.hits)
end

local function onDied(player: Seat)
	local p = participants[player]
	if p == nil and BotService.isBot(player) then
		return -- a bot that was already taken out
	end
	if p == nil or phase ~= "Match" or p.eliminated then
		-- Lobby death (training, falling): simply come back.
		task.delay(MatchConfig.LobbyRespawnSeconds, function()
			local current = participants[player]
			if player.Parent and not BotService.isBot(player) and (current == nil or current.eliminated or phase ~= "Match") then
				spawnInLobby(player)
			end
		end)
		return
	end
	if not p.alive then
		return -- already handled (old character)
	end
	creditKill(p)
	local endless = sandbox ~= nil and sandbox.endless
	local outcome
	if endless then
		p.alive = false -- nobody runs out of lives
		outcome = "Respawn"
	else
		outcome = MatchRules.applyDeath(p :: any)
	end
	if outcome == "Eliminated" then
		onEliminated(p, true)
		return
	elseif outcome ~= "Respawn" then
		return
	end
	local seconds = if endless or p.team == "Neutral" then MatchConfig.TestRespawnSeconds else MatchConfig.HeroRespawnSeconds
	local respawnAt = now() + seconds
	player:SetAttribute("RespawnAt", respawnAt)
	publishParticipant(p)
	publishCounts()
	matchMaid:give(task.delay(seconds, function()
		if participants[player] == p and phase == "Match" and not p.alive and not p.eliminated and not p.left then
			player:SetAttribute("RespawnAt", 0)
			spawnParticipant(p)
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
	local headline = if winner then `{teamName} venceram.` else "Partida encerrada."
	setPhase("Result", MatchConfig.ResultSeconds, `{headline} {reasonText}`)

	local summary = {}
	for player, p in participants do
		if sandbox == nil and not p.left and player.Parent then
			for _, key in MatchRules.endRewards(p.team, winner) do
				EconomyService.reward(player, key)
			end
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
		local pay, total = EconomyService.breakdown(player)
		p.earned = math.max(p.earned, total)
		local row = face(p)
		row.team = p.team
		row.character = p.characterName
		row.earned = p.earned
		row.pay = pay
		row.eliminations = p.eliminations
		row.assists = EconomyService.countOf(player, "Assist")
		row.saves = EconomyService.countOf(player, "SavePedestrian")
		row.buildings = EconomyService.countOf(player, "Buildings")
		row.broken = EconomyService.countOf(player, "Broken")
		row.survived = not p.eliminated and not p.left
		row.left = p.left
		table.insert(summary, row)
	end
	table.sort(summary, function(a, b)
		return a.earned > b.earned
	end)
	Net.get("MatchEvent"):FireAllClients("Result", { winner = winner, reason = reason, players = summary, endsAt = phaseEndsAt })

	lastResultLines = { if winner then `Vencedor: {teamName}` else "Sem vencedor", "" }
	for i, row in summary do
		if i > 8 then
			break
		end
		local tag = if row.team == "Hero" then "[H]" elseif row.team == "Variant" then "[V]" else "[N]"
		table.insert(lastResultLines, `{tag} {row.name}, {row.character}: +{row.earned}`)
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
		if BotService.isBot(player) then
			continue
		end
		if not p.left and not p.back and player.Parent then
			table.insert(toRespawn, player)
		end
		if player.Parent then
			clearPlayerMatchAttributes(player)
		end
	end
	table.clear(participants)
	BotService.clear()
	sandbox = nil
	EconomyService.setPaused(false)
	LobbyService.clearPodiums()
	publishTotals()
	for _, player in toRespawn do
		task.spawn(spawnInLobby, player)
	end
	firePhase("Cleanup")
end

-- The variants of the match, in one order for everyone (tested).
function MatchService.arrivals(): { any }
	local out = {}
	for _, p in participants do
		if p.team == "Variant" and not p.left then
			table.insert(out, face(p))
		end
	end
	table.sort(out, function(a, b)
		return if a.id == b.id then a.name < b.name else a.id < b.id
	end)
	return out
end

function MatchService.truce(): boolean
	return phase == "Match" and now() < truceUntil
end

-- `opened`: with the arrival of the variants (a test match goes straight in).
local function enterMatch(opened: boolean)
	local list = if opened then MatchService.arrivals() else {}
	local intro = 0
	if #list > 0 then
		intro = MatchConfig.EntranceDelay + MatchConfig.EntranceSeconds + MatchConfig.EntranceAfter
		state:SetAttribute("EntranceAt", now() + MatchConfig.EntranceDelay)
	end
	truceUntil = now() + intro
	state:SetAttribute("TruceUntil", truceUntil)
	if #list > 0 then -- before the phase: the train's black screen must know that a scene comes
		Net.get("MatchEvent"):FireAllClients("Entrance", { at = now() + MatchConfig.EntranceDelay, list = list })
	end
	setPhase("Match", MatchConfig.MatchSeconds + intro, "As variantes chegaram à cidade.")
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
		if p.kind == "Variant" then
			index += 1
			task.spawn(spawnVariant, p, shuffled[((index - 1) % #shuffled) + 1] :: BasePart)
		else
			task.spawn(spawnHeroSafely, p)
		end
	end
	publishCounts()
end

local function enterDraft(variantCount: number, heroCount: number): boolean
	local eligible = eligiblePlayers()
	if #eligible < variantCount + heroCount then
		return false
	end
	local chosen = TeamDraft.selectParticipants(eligible, variantCount + heroCount, rng)
	local candidates = {}
	for _, player in chosen do
		local profile = ProfileService.get(player)
		table.insert(candidates, { id = player, wasVariant = profile ~= nil and profile.stats.lastWasVariant == true })
	end
	local variantPlayers, heroPlayers = TeamDraft.draft(candidates, variantCount, MatchConfig.RepeatVariantWeight, rng)
	local variantIds = VariantPicker.pick(sortedVariantIds, #variantPlayers, rng)

	setPhase("Draft", MatchConfig.DraftSeconds, "Sorteio dos times")
	-- The lobby train arrives now; clients animate it from this server time (TrainTimeline).
	state:SetAttribute("TrainArriveAt", now())
	local heroNames, variantNames = {}, {}

	for i, player in variantPlayers do
		local def = VariantData[variantIds[i]]
		local p = newParticipant(player, "Variant", def.id)
		participants[player] = p
		table.insert(variantNames, player.DisplayName)
		publishParticipant(p)
		player:SetAttribute("TrainDoor", TrainTimeline.doorFor("Variant", i))
		Net.get("MatchEvent"):FireClient(player, "Roulette", { id = def.id })
	end

	for heroSlot, player in heroPlayers do
		local profile = ProfileService.get(player)
		local heroId = profile and profile.equippedHero or EconomyConfig.DefaultHero
		local def = HeroData[heroId] or HeroData[EconomyConfig.DefaultHero]
		local p = newParticipant(player, "Hero", def.id)
		participants[player] = p
		table.insert(heroNames, player.DisplayName)
		publishParticipant(p)
		player:SetAttribute("TrainDoor", TrainTimeline.doorFor("Hero", heroSlot))
	end

	publishTotals()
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

function MatchService.tick()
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
		local start, variantCount, heroCount = MatchRules.canStart(eligible, t - waitingSince, MatchConfig)
		if start and enterDraft(variantCount, heroCount) then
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
			enterMatch(true)
		end
	elseif phase == "Match" then
		if sandbox then
			local people = 0
			for seat, p in participants do
				people += if p.left or BotService.isBot(seat) then 0 else 1
			end
			if people == 0 then -- the tester left: no city full of bots for nobody
				cleanupMatch()
				enterIntermission()
				return
			end
			if sandbox.endless then
				return
			end
		end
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

-- Combat calls this whenever `attacker` damages `victim` (seats: players or bots). Used for kill credit.
function MatchService.reportHit(attacker: Seat, victim: Seat)
	if phase ~= "Match" then
		return
	end
	local a, v = participants[attacker], participants[victim]
	if a == nil or v == nil or not Teams.rivals(a :: any, v :: any) or a.eliminated or v.eliminated then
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

-- Test matches (DebugService only; it has already checked who asked) -------------------
-- Each returns ok and the text for the admin.

function MatchService.sandbox(): { endless: boolean }?
	return sandbox
end

-- { name, team, kind, id, alive, bot } of everyone in the match, by name.
function MatchService.roster(): { any }
	local out = {}
	for seat, p in participants do
		if not p.left then
			table.insert(out, { seat = seat, name = p.name, team = p.team, kind = p.kind, id = p.characterId, alive = p.alive, bot = BotService.isBot(seat) })
		end
	end
	table.sort(out, function(a, b)
		return a.name < b.name
	end)
	return out
end

local function teamSize(team: Team, except: Seat?): number
	local n = 0
	for seat, p in participants do
		if p.team == team and team ~= "Neutral" and not p.left and seat ~= except then
			n += 1
		end
	end
	return n
end

-- From here on the running match is a test: nobody earns anything from it.
local function markTest()
	if sandbox == nil then
		sandbox = { endless = false }
		EconomyService.setPaused(true)
		notifyAll("Warning", "Partida de teste: sem Créditos nem estatísticas.")
	end
end
MatchService.markTest = markTest

-- One player goes straight to the city, alone, in a match that does not end by itself.
function MatchService.startTest(player: Player, team: Kind, id: string, neutral: boolean?): (boolean, string)
	if phase ~= "Intermission" then
		return false, "Já tem uma partida em andamento. Encerre ela primeiro."
	end
	if player:GetAttribute("ProfileLoaded") ~= true then
		return false, "Seu perfil ainda está carregando."
	end
	sandbox = { endless = true }
	EconomyService.setPaused(true)
	participants[player] = newParticipant(player, team, id, neutral)
	enterMatch(false)
	phaseEndsAt = 0 -- no clock
	state:SetAttribute("PhaseEndsAt", 0)
	publishTotals()
	return true, "Partida de teste começou."
end

-- Another tester comes into the match that is already running (or comes back after being eliminated).
function MatchService.join(player: Player, team: Kind, id: string, neutral: boolean?): (boolean, string)
	if phase ~= "Match" then
		return false, if phase == "Intermission" then "Nenhuma partida em andamento." else "Espere a partida começar."
	end
	if player:GetAttribute("ProfileLoaded") ~= true then
		return false, "Seu perfil ainda está carregando."
	end
	local old = participants[player]
	if old and not old.left and not old.eliminated then
		return false, "Você já está na partida."
	end
	if not neutral and teamSize(team, player) >= MatchConfig.TeamSize then
		return false, `Esse time já tem {MatchConfig.TeamSize}.`
	end
	markTest()
	local p = newParticipant(player, team, id, neutral)
	participants[player] = p
	player:SetAttribute("RespawnAt", 0)
	spawnParticipant(p)
	publishTotals()
	return true, `Você entrou: {p.characterName}.`
end

-- Back to the lobby alone; the match goes on for the others (and ends by itself when nobody is left).
function MatchService.leave(player: Player): (boolean, string)
	if phase ~= "Match" or participants[player] == nil then
		return false, "Você não está em uma partida."
	end
	markTest()
	participants[player] = nil
	for _, other in participants do
		other.hits[player] = nil
	end
	clearPlayerMatchAttributes(player)
	publishTotals()
	spawnInLobby(player)
	return true, "Você voltou ao saguão."
end

-- "Voltar ao lobby" on the result screen: no need to wait for the others.
function MatchService.toLobby(player: Player)
	local p = participants[player]
	if phase ~= "Result" or p == nil or p.left or p.back then
		return
	end
	p.back = true
	clearPlayerMatchAttributes(player)
	spawnInLobby(player)
end

-- A new body with full health, at `at` or at a spawn of the team; in the lobby, at the lobby's.
function MatchService.respawn(player: Player, at: CFrame?): (boolean, string)
	local p = participants[player]
	if phase ~= "Match" or p == nil or p.left then
		if phase == "Draft" or at then
			return false, "Entre em uma partida primeiro."
		end
		spawnInLobby(player)
		return true, "Você voltou ao começo do saguão."
	end
	if p.eliminated then
		return false, "Você foi eliminado. Entre na partida de novo."
	end
	markTest()
	player:SetAttribute("RespawnAt", 0)
	if at then
		p.alive = true
		publishParticipant(p)
		spawnAt(player, at, configureFor(p))
	else
		spawnParticipant(p)
	end
	publishCounts()
	return true, "Corpo novo, vida cheia."
end

-- The normal match (draft, train) without the wait.
function MatchService.startNow(): (boolean, string)
	if phase ~= "Intermission" then
		return false, "Já tem uma partida em andamento."
	end
	local n = #eligiblePlayers()
	if n < MatchConfig.MinPlayers then
		return false, `Precisa de {MatchConfig.MinPlayers} jogadores no saguão.`
	end
	phaseEndsAt = now()
	waitingSince = phaseEndsAt - MatchConfig.PartialWaitSeconds
	return true, "O sorteio vai começar."
end

function MatchService.stopMatch(): (boolean, string)
	if phase == "Intermission" then
		return false, "Nenhuma partida para encerrar."
	end
	cleanupMatch()
	enterIntermission()
	return true, "Partida encerrada."
end

-- `skin` (already checked to be this character's) and whose avatar it is, if the skin is that.
function MatchService.addBot(team: Kind, id: string, skin: string?, avatarOf: number?): (boolean, string)
	if phase ~= "Match" then
		return false, "Entre em uma partida primeiro."
	end
	if teamSize(team) >= MatchConfig.TeamSize then
		return false, `Esse time já tem {MatchConfig.TeamSize}.`
	end
	markTest()
	local seat = BotService.create()
	seat:SetAttribute(`Skin_{id}`, skin)
	seat:SetAttribute("AvatarOf", avatarOf)
	local p = newParticipant(seat, team, id)
	participants[seat] = p
	spawnParticipant(p)
	publishTotals()
	return true, `{p.name} entrou: {p.characterName}.`
end

-- Another skin for a bot that is already in: a new body where the old one stands, with the health it had.
-- One that is down wears it when it comes back.
function MatchService.setBotSkin(seat: Seat, skin: string?, avatarOf: number?): boolean
	local p = participants[seat]
	if phase ~= "Match" or p == nil or not BotService.isBot(seat) then
		return false
	end
	seat:SetAttribute(`Skin_{p.characterId}`, skin)
	seat:SetAttribute("AvatarOf", avatarOf)
	local body = if p.alive then BotService.body(seat) else nil
	local humanoid = body and body:FindFirstChildOfClass("Humanoid")
	if body and humanoid and humanoid.Health > 0 then
		local health = humanoid.Health
		local at = body:GetPivot()
		local look = Vector3.new(at.LookVector.X, 0, at.LookVector.Z)
		spawnAt(seat, if look.Magnitude > 0.1 then CFrame.lookAt(at.Position, at.Position + look) else CFrame.new(at.Position), configureFor(p))
		local fresh = BotService.body(seat)
		local again = fresh and fresh:FindFirstChildOfClass("Humanoid")
		if again then
			again.Health = math.min(health, again.MaxHealth)
		end
	end
	return true
end

-- Takes out the newest `count` bots.
function MatchService.removeBots(count: number): (boolean, string)
	local seats = BotService.seats()
	local n = 0
	for i = #seats, 1, -1 do
		if n >= count then
			break
		end
		participants[seats[i]] = nil
		BotService.destroy(seats[i])
		n += 1
	end
	publishTotals()
	return n > 0, if n == 0 then "Não tem bots na partida." elseif n == 1 then "Um bot saiu." else `{n} bots saíram.`
end

-- Changes who a participant is, where they stand.
function MatchService.setCharacter(seat: Seat, team: Kind, id: string, neutral: boolean?): (boolean, string)
	local p = participants[seat]
	if phase ~= "Match" or p == nil or p.left then
		return false, "Você não está em uma partida."
	end
	if not neutral and p.team ~= team and teamSize(team, seat) >= MatchConfig.TeamSize then
		return false, `Esse time já tem {MatchConfig.TeamSize}.`
	end
	markTest()
	local body = if p.alive then bodyOf(seat) else nil
	local at = if body then body:GetPivot() else nil
	local fresh = newParticipant(seat, team, id, neutral)
	fresh.earned, fresh.eliminations = p.earned, p.eliminations
	participants[seat] = fresh
	for _, other in participants do
		other.hits[seat] = nil
	end
	seat:SetAttribute("RespawnAt", 0)
	if at then
		local look = Vector3.new(at.LookVector.X, 0, at.LookVector.Z)
		local pos = at.Position + Vector3.new(0, 1, 0)
		fresh.alive = true
		publishParticipant(fresh)
		spawnAt(seat, if look.Magnitude > 0.1 then CFrame.lookAt(pos, pos + look) else CFrame.new(pos), configureFor(fresh))
	else
		spawnParticipant(fresh)
	end
	publishTotals()
	return true, `Você agora é {fresh.characterName}.`
end

-- Endless: no clock, no winner, everyone comes back a moment after dying. Off: the real rules.
function MatchService.setEndless(on: boolean): (boolean, string)
	if phase ~= "Match" then
		return false, "Entre em uma partida primeiro."
	end
	if not on and (teamSize("Hero") == 0 or teamSize("Variant") == 0) then
		return false, "Coloque alguém nos dois times antes, senão a partida acaba na hora."
	end
	markTest()
	assert(sandbox)
	if sandbox.endless == on then
		return true, ""
	end
	sandbox.endless = on
	phaseEndsAt = if on then 0 else now() + MatchConfig.MatchSeconds
	state:SetAttribute("PhaseEndsAt", phaseEndsAt)
	for _, p in participants do
		if p.left then
			continue
		end
		if p.kind == "Hero" then
			p.lives = MatchConfig.HeroLives
		end
		if p.eliminated then
			p.eliminated = false
			task.spawn(spawnParticipant, p)
		else
			publishParticipant(p)
		end
	end
	publishTotals()
	return true, if on then "A partida não acaba sozinha." else "Valendo: dez minutos, vidas e vencedor."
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

-- Where the replicated match state lives. Tests bring their own folder instead of calling start().
function MatchService.attach(folder: Folder)
	state = folder
	publishTotals()
	BotService.setOnDied(onDied)
end

function MatchService.start()
	Players.CharacterAutoLoads = false
	MatchService.attach(ReplicatedStorage:WaitForChild("MatchState") :: Folder) -- created by Main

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

	Net.get("Match").OnServerEvent:Connect(function(player: Player, action: unknown)
		if action == "Lobby" then
			MatchService.toLobby(player) -- once per match, so it needs no rate limit
		end
	end)

	enterIntermission()
	task.spawn(function()
		while true do
			local ok, err = pcall(MatchService.tick)
			if not ok then
				warn(`[MatchService] tick error: {err}`)
			end
			task.wait(0.25)
		end
	end)
end

return MatchService

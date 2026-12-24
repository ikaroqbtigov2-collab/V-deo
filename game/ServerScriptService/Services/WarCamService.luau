--!strict
-- "Guerra bot", server side: somebody from the test menu watches the bots fight each other. DebugService has already
-- checked who asked, put them in the neutral team (the bots ignore them) and made sure there are bots on both sides.
--   * Picks the fight (WarRules) and tells the watcher's client in player attributes:
--       BotWar = true while it is on   War = "Bot 1|Bot 2" (one name when it is alone in the city, "" with no bots)
--   * The city is loaded around the fight, not around the watcher (ReplicationFocus), so theirs stands still meanwhile:
--     anchored, or it would fall through ground that is no longer there on its own machine.
-- The picture itself is all on the client (WarCamController), live.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Rules = script.Parent.Parent:WaitForChild("Rules")
local WarRules = require(Rules:WaitForChild("WarRules"))
local BotService = require(script.Parent:WaitForChild("BotService"))
local CombatService = require(script.Parent:WaitForChild("CombatService"))
local MatchService = require(script.Parent:WaitForChild("MatchService"))

local WarCamService = {}

local EVERY = 0.2
local AFTERMATH = 1.6 -- somebody fell: the picture stays with it for a moment
local BACK_SECONDS = 4 -- how long the city around their own body may take to come back

type Watch = {
	focus: Part,
	key: string?,
	since: number, -- when this fight came on
	lostAt: number?, -- one of the two fell
	held: BasePart?, -- the own body, standing still
	another: boolean,
}

local watches: { [Player]: Watch } = {}
local last = 0

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

type Pair = { a: CombatService.Combatant, b: CombatService.Combatant?, fight: WarRules.Fight }

local function lastAct(c: CombatService.Combatant): number
	return math.max(c.state.stunUntil, c.state.swingUntil, c.state.busyUntil)
end

-- Every two bots of different sides where one is after the other (or, if nobody is after anybody, the closest two).
function WarCamService.fights(): { Pair }
	local alive: { [CombatService.Combatant]: boolean } = {}
	local wants: { [CombatService.Combatant]: any } = {}
	for _, seat in BotService.seats() do
		local body = BotService.body(seat)
		local c = if body then CombatService.get(body) else nil
		local bot = BotService.record(seat)
		if c and c.humanoid.Health > 0 then
			alive[c] = true
			wants[c] = bot and bot.mind and bot.mind.target
		end
	end
	local t = Workspace:GetServerTimeNow()
	local out: { Pair } = {}
	local seen: { [string]: boolean } = {}
	local function add(a: CombatService.Combatant, b: CombatService.Combatant)
		local key = WarRules.key(a.character.Name, b.character.Name)
		if seen[key] then
			return
		end
		seen[key] = true
		table.insert(out, {
			a = a,
			b = b,
			fight = {
				key = key,
				dist = (a.root.Position - b.root.Position).Magnitude,
				quiet = math.max(t - math.max(lastAct(a), lastAct(b)), 0),
				speed = math.max(a.root.AssemblyLinearVelocity.Magnitude, b.root.AssemblyLinearVelocity.Magnitude),
				health = math.min(a.humanoid.Health / math.max(a.humanoid.MaxHealth, 1), b.humanoid.Health / math.max(b.humanoid.MaxHealth, 1)),
				power = a.channel ~= nil or b.channel ~= nil or a.carrying ~= nil or b.carrying ~= nil,
			},
		})
	end
	for c, target in wants do
		if target and alive[target] then
			add(c, target)
		end
	end
	if #out == 0 then
		local best, bestDist = nil :: { any }?, math.huge
		for a in alive do
			for b in alive do
				local d = (a.root.Position - b.root.Position).Magnitude
				if a.team ~= b.team and d < bestDist then
					best, bestDist = { a, b }, d
				end
			end
		end
		if best then
			add(best[1], best[2])
		end
	end
	if #out == 0 then
		for a in alive do -- one of them alone in the city
			table.insert(out, { a = a, b = nil, fight = { key = a.character.Name, dist = 0, quiet = 60, speed = 0, health = 1, power = false } })
		end
	end
	table.sort(out, function(x, y)
		return x.fight.key < y.fight.key
	end)
	return out
end

local function hold(player: Player, w: Watch)
	local root = rootOf(player)
	if root and root ~= w.held then -- also a new body
		w.held = root
		root.Anchored = true
	end
end

local function show(player: Player, w: Watch, pair: Pair?, t: number)
	local key = if pair then pair.fight.key else ""
	if key ~= w.key then
		w.key, w.since = key, t
		player:SetAttribute("War", key)
	end
	w.another, w.lostAt = false, nil
	if pair then
		local a, b = pair.a, pair.b
		w.focus.CFrame = CFrame.new(if b and pair.fight.dist < 400 then (a.root.Position + b.root.Position) / 2 else a.root.Position)
	end
end

-- A few times a second for everybody who watches.
function WarCamService.step(t: number)
	if next(watches) == nil then
		return
	end
	local pairsNow = WarCamService.fights()
	local list, there = {}, {}
	for i, p in pairsNow do
		list[i] = p.fight
		there[p.fight.key] = true
	end
	for player, w in watches do
		if player.Parent == nil or player:GetAttribute("Team") ~= "Neutral" or MatchService.getPhase() ~= "Match" then
			WarCamService.stop(player) -- left the match, or the match is over
			continue
		end
		hold(player, w)
		if w.key and w.key ~= "" and not there[w.key] and not w.another then
			w.lostAt = w.lostAt or t
			if t - (w.lostAt :: number) < AFTERMATH then
				continue
			end
		end
		local i = WarRules.pick(list, w.key, t - w.since, w.another)
		show(player, w, if i then pairsNow[i] else nil, t)
	end
end

function WarCamService.on(player: Player): boolean
	return watches[player] ~= nil
end

function WarCamService.watch(player: Player)
	if watches[player] then
		return
	end
	local root = rootOf(player)
	local focus = Instance.new("Part")
	focus.Name = "WarFocus"
	focus.Size = Vector3.one
	focus.Transparency = 1
	focus.Anchored = true
	focus.CanCollide, focus.CanQuery, focus.CanTouch, focus.CastShadow = false, false, false, false
	focus.CFrame = if root then CFrame.new(root.Position) else CFrame.identity
	focus.Parent = Workspace
	watches[player] = { focus = focus, key = nil, since = os.clock(), lostAt = nil, held = nil, another = false }
	pcall(function()
		player.ReplicationFocus = focus
	end)
	WarCamService.step(os.clock())
	player:SetAttribute("BotWar", true)
end

-- Another fight, please.
function WarCamService.next(player: Player)
	local w = watches[player]
	if w then
		w.another = true
		WarCamService.step(os.clock())
	end
end

function WarCamService.stop(player: Player)
	local w = watches[player]
	if w == nil then
		return
	end
	watches[player] = nil
	pcall(function()
		player.ReplicationFocus = nil
	end)
	w.focus:Destroy()
	player:SetAttribute("BotWar", nil)
	player:SetAttribute("War", nil)
	local held = w.held
	if held and held.Parent then
		task.spawn(function()
			pcall(function()
				(player :: any):RequestStreamAroundAsync(held.Position, BACK_SECONDS)
			end)
			if watches[player] == nil then -- not back at it already
				held.Anchored = false
			end
		end)
	end
end

function WarCamService.start()
	RunService.Heartbeat:Connect(function()
		local t = os.clock()
		if t - last >= EVERY then
			last = t
			WarCamService.step(t)
		end
	end)
	Players.PlayerRemoving:Connect(WarCamService.stop)
end

return WarCamService

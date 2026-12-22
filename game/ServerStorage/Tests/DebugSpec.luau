--!strict
-- The admin's test menu: who may use it, what it refuses, a match alone that does not end, bots that fight,
-- changing character, no credits. The whole Services folder is copied and runs with a stand-in player, a
-- stand-in lobby and stand-in remotes: nothing presses Play. Physics does not run in edit mode, so bodies
-- stay where they are put: how bots walk and fly is on the manual list.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local LOBBY_STUB = [[
local L = {}
local function nothing() end
for _, n in { "setNews", "setPodiums", "clearPodiums", "setScoreboard", "start" } do L[n] = nothing end
function L.podiumCFrame() return nil end
function L.lobbySpawnCFrame() return CFrame.new(6000, 300, 6000) end
return L
]]

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local AdminRules = t.fresh(ServerScriptService.Rules.AdminRules)
	local BotRules = t.fresh(ServerScriptService.Rules.BotRules)
	local CharacterBuilder = require(Shared.Character.CharacterBuilder) :: any
	local HeroData = require(Shared.Config.HeroData) :: any
	local VariantData = require(Shared.Config.VariantData) :: any
	local MatchConfig = require(Shared.Config.MatchConfig) :: any

	local function fakePlayer(name: string): any
		local attributes: { [string]: any } = { ProfileLoaded = true }
		local p: any = { Name = name, DisplayName = name, UserId = -1, Parent = Workspace, Character = nil }
		function p:IsA(class: string)
			return class == "Player"
		end
		function p:SetAttribute(k: string, v: any)
			attributes[k] = v
		end
		function p:GetAttribute(k: string)
			return attributes[k]
		end
		function p:LoadCharacter()
			if p.Character then
				p.Character:Destroy()
			end
			local body = CharacterBuilder.rig(name)
			body.Parent = Workspace
			body.HumanoidRootPart.Anchored = true
			p.Character = body
		end
		return p
	end

	-- Copies of every service, wired like Main does, and an admin called like the real one.
	local function lab(run: (l: any) -> ())
		local cleanup: { Instance } = {}
		local function temp(inst: Instance, parent: Instance): any
			inst.Parent = parent
			table.insert(cleanup, inst)
			return inst
		end
		local hadEffects = Workspace:FindFirstChild("CombatEffects") ~= nil
		local hadSeats = game:GetService("ServerStorage"):FindFirstChild("MatchBots") ~= nil
		if ReplicatedStorage:FindFirstChild("Remotes") == nil then
			local folder = temp(Instance.new("Folder"), ReplicatedStorage)
			folder.Name = "Remotes"
			for name in (require(Shared.Util.Net) :: any).Remotes do
				local r = Instance.new("RemoteEvent")
				r.Name = name
				r.Parent = folder
			end
		end
		if ReplicatedStorage:FindFirstChild("CityState") == nil then
			temp(Instance.new("Folder"), ReplicatedStorage).Name = "CityState"
		end
		local services = temp(ServerScriptService.Services:Clone(), ServerScriptService)
		services.Name = "ServicesLab"
		services.LobbyService.Source = LOBBY_STUB
		local stateFolder = temp(Instance.new("Folder"), ServerScriptService)
		local l: any = {
			Combat = require(services.CombatService),
			Match = require(services.MatchService),
			Bots = require(services.BotService),
			Economy = require(services.EconomyService),
			Debug = require(services.DebugService),
			state = stateFolder,
			player = fakePlayer("igzfzlhdushccifxu"),
			seen = {},
		}
		l.Combat.prepare({
			FireAllClients = function(_, kind: string, p: any)
				l.seen[kind] = (l.seen[kind] or 0) + 1
			end,
			FireClient = function() end,
		})
		l.Combat.setHooks({ phase = l.Match.getPhase, reportHit = l.Match.reportHit })
		l.Match.attach(stateFolder)
		local ok, err = pcall(run, l)
		pcall(l.Match.stopMatch)
		task.wait()
		if l.player.Character then
			l.player.Character:Destroy()
		end
		for i = #cleanup, 1, -1 do
			cleanup[i]:Destroy()
		end
		if not hadEffects and Workspace:FindFirstChild("CombatEffects") then
			(Workspace :: any).CombatEffects:Destroy()
		end
		local seats = game:GetService("ServerStorage"):FindFirstChild("MatchBots")
		if not hadSeats and seats then
			seats:Destroy()
		end
		if not ok then
			error(err, 0)
		end
	end

	local function count(l: any, team: string): number
		local n = 0
		for _, who in l.Match.roster() do
			n += if who.team == team then 1 else 0
		end
		return n
	end

	t.test("só o ADM da lista usa o menu (nome de usuário, nunca o apelido)", function()
		t.ok(AdminRules.isAdmin({ Name = "igzfzlhdushccifxu", UserId = 5 }), "o ADM")
		t.ok(AdminRules.isAdmin({ Name = "IgzfzLhdushccifxu", UserId = 5 }), "maiúsculas não importam")
		for _, name in { "igzfzlhdushccifxu1", "igzfzlhdushccifx", "", "ikaro gd" } do
			t.ok(not AdminRules.isAdmin({ Name = name, DisplayName = "igzfzlhdushccifxu", UserId = 0 }), `{name} não é ADM`)
		end
	end)

	t.test("pedido de quem não é ADM é ignorado; pedido inválido é recusado", function()
		lab(function(l)
			t.eq(l.Debug.request(fakePlayer("outro"), "Start", "Hero", "Flare"), false, "estranho")
			t.eq(l.Match.getPhase(), "Intermission", "nada mudou")
			for _, bad in { { "Start", "Hero", "Tyrant" }, { "Start", "Dummy", "Flare" }, { "Start", nil, nil }, { "Start", "Variant", {} }, { "Nada" }, { 5 }, { "BotMode", "Voar" }, { "RemoveBots", 0 / 0 }, { "Endless", "sim" }, { "Time", 3 }, { "Immortal", 1 } } do
				t.eq((l.Debug.run(l.player, bad[1], bad[2], bad[3])), false, `{tostring(bad[1])} inválido`)
			end
			for _, early in { { "AddBot", "Hero", "Flare" }, { "Character", "Hero", "Flare" }, { "Stop" }, { "Gather" }, { "Heal" } } do
				t.eq((l.Debug.run(l.player, early[1], early[2], early[3])), false, `{early[1]} fora da partida`)
			end
		end)
	end)

	t.test("sozinho na partida: não acaba, não paga nada, e o morto volta", function()
		lab(function(l)
			t.eq(l.Debug.run(l.player, "Start", "Hero", "Flare"), true, "começou")
			t.eq(l.Match.getPhase(), "Match", "fase")
			t.eq(l.player:GetAttribute("CharacterId"), "Flare", "personagem")
			t.eq(l.player.Character:GetAttribute("Team"), "Hero", "corpo do herói")
			t.eq(l.state:GetAttribute("PhaseEndsAt"), 0, "sem relógio")
			for _ = 1, 3 do
				l.Match.tick()
			end
			t.eq(l.Match.getPhase(), "Match", "ainda na partida")
			t.eq(l.Economy.grant(l.player, 50, "teste"), 0, "sem créditos")
			t.eq((l.Debug.run(l.player, "Start", "Hero", "Flare")), false, "uma de cada vez")
			t.eq((l.Debug.run(l.player, "Endless", false)), false, "valendo precisa dos dois times")
			t.eq((l.Debug.run(l.player, "Stop")), true, "encerrou")
			t.eq(l.Match.getPhase(), "Intermission", "voltou ao intervalo")
			t.eq(l.Match.sandbox(), nil, "não é mais teste")
		end)
	end)

	t.test("trocar de personagem na partida mantém o lugar e muda time, vida e golpes", function()
		lab(function(l)
			l.Debug.run(l.player, "Start", "Hero", "Flare")
			for id, def in VariantData do
				local before = l.player.Character:GetPivot().Position
				t.eq((l.Debug.run(l.player, "Character", "Variant", id)), true, id)
				local body = l.player.Character
				t.ok((body:GetPivot().Position - before).Magnitude < 3, `{id} no mesmo lugar`)
				t.eq(body:GetAttribute("Team"), "Variant", `{id} time`)
				t.eq(body.Humanoid.MaxHealth, def.health, `{id} vida`)
				t.eq(l.Combat.get(body).id, id, `{id} golpes`)
				t.eq(l.player:GetAttribute("Team"), "Variant", `{id} time no HUD`)
			end
			for id in HeroData do
				t.eq((l.Debug.run(l.player, "Character", "Hero", id)), true, id)
			end
			t.eq(count(l, "Hero") + count(l, "Variant"), 1, "continua uma pessoa só")
		end)
	end)

	t.test("bots entram nos dois times até o limite, saem, e somem no fim", function()
		lab(function(l)
			l.Debug.run(l.player, "Start", "Hero", "Flare")
			for i = 1, MatchConfig.TeamSize do
				t.eq((l.Debug.run(l.player, "AddBot", "Variant", "Tyrant")), true, `variante {i}`)
			end
			t.eq((l.Debug.run(l.player, "AddBot", "Variant", "Ember")), false, "time cheio")
			t.eq((l.Debug.run(l.player, "AddBot", "Hero", "Magnet")), true, "aliado")
			t.eq(count(l, "Hero"), 2, "heróis")
			t.eq(l.state:GetAttribute("VariantsAlive"), MatchConfig.TeamSize, "contagem do HUD")
			local seats = l.Bots.seats()
			for _, seat in seats do
				local body = l.Bots.body(seat)
				t.ok(body and body.Parent == Workspace and CharacterBuilder.isR6(body), `{seat.Name} com corpo R6`)
				t.ok(l.Combat.get(body), `{seat.Name} registrado no combate`)
			end
			l.Debug.run(l.player, "RemoveBots", 1)
			t.eq(count(l, "Hero"), 1, "tirou o último")
			local left = l.Bots.body(seats[1])
			l.Debug.run(l.player, "Stop")
			t.eq(#l.Bots.seats(), 0, "sem bots depois")
			t.ok(left.Parent == nil, "corpo do bot foi embora")
		end)
	end)

	t.test("bot lutando bate no inimigo de verdade; parado, não", function()
		lab(function(l)
			l.Debug.run(l.player, "Start", "Hero", "Flare")
			l.Debug.run(l.player, "BotMode", "Still")
			l.Debug.run(l.player, "AddBot", "Variant", "Butcher")
			local body = l.Bots.body(l.Bots.seats()[1])
			local hero = l.player.Character
			body.HumanoidRootPart.Anchored = true
			hero:PivotTo(CFrame.new(7000, 200, 7000))
			body:PivotTo(CFrame.lookAt(Vector3.new(7000, 200, 7003.4), Vector3.new(7000, 200, 7000)))
			local function run(seconds: number, done: () -> boolean)
				local untilT = os.clock() + seconds
				while os.clock() < untilT and not done() do
					l.Bots.step(task.wait())
				end
			end
			local full = hero.Humanoid.Health
			run(1, function()
				return hero.Humanoid.Health < full
			end)
			t.eq(hero.Humanoid.Health, full, "parado não bate")
			l.Debug.run(l.player, "Immortal", true)
			l.Debug.run(l.player, "BotMode", "Fight")
			l.seen = {}
			run(5, function()
				return (l.seen.Hit or 0) >= 2
			end)
			t.ok((l.seen.Hit or 0) >= 2, "acertou")
			t.eq(hero.Humanoid.Health, full, "vida infinita segura")
			l.Debug.run(l.player, "Immortal", false)
			run(6, function()
				return hero.Humanoid.Health < full
			end)
			t.ok(hero.Humanoid.Health < full, "sem a ajuda, dói")
			t.eq((l.Debug.run(l.player, "Heal")), true, "curar")
			t.eq(hero.Humanoid.Health, full, "vida cheia")
		end)
	end)

	t.test("bot acertado é segurado e arremessado pelo servidor", function()
		lab(function(l)
			l.Debug.run(l.player, "Start", "Hero", "Flare")
			l.Debug.run(l.player, "BotMode", "Still")
			l.Debug.run(l.player, "AddBot", "Variant", "Ember")
			local v = l.Combat.get(l.Bots.body(l.Bots.seats()[1]))
			local a = l.Combat.get(l.player.Character)
			t.ok(v.onKnock, "bot ligado aos golpes")
			t.ok(l.Combat.hit(a, v, { amount = 5, stun = 0.4, knock = Vector3.new(0, 20, -70), ragdoll = true, guardCost = 1, source = "teste" }), "acertou")
			t.ok(v.humanoid.PlatformStand, "caiu")
			t.ok(v.humanoid.Health < v.humanoid.MaxHealth, "perdeu vida")
			task.wait(0.8)
			l.Bots.step(0.1)
			t.ok(not v.humanoid.PlatformStand, "levantou")
		end)
	end)

	t.test("sem recarga: habilidade não gasta tempo e o especial fica cheio; acaba com a partida", function()
		lab(function(l)
			l.Debug.run(l.player, "Start", "Variant", "Ember")
			l.Debug.run(l.player, "Free", true)
			local c = l.Combat.get(l.player.Character)
			t.eq(c.state.charge, 1, "especial cheio")
			l.Combat.act(c.character, "Ability", "E", Vector3.new(0, 0, -1))
			t.eq(l.seen.Ability, 1, "usou")
			t.eq(c.state.cooldowns.E, nil, "sem recarga")
			l.Debug.run(l.player, "Character", "Hero", "Flare")
			t.eq((l.Debug.snapshot(l.player)).free, true, "continua ligado ao trocar")
			l.Debug.run(l.player, "Stop")
			l.Debug.run(l.player, "Start", "Variant", "Ember")
			c = l.Combat.get(l.player.Character)
			l.Combat.act(c.character, "Ability", "E", Vector3.new(0, 0, -1))
			t.ok(c.state.cooldowns.E, "o combate esquece a ajuda no fim da partida")
		end)
	end)

	t.test("valendo: o último bot inimigo morto dá a vitória, sem estatística", function()
		lab(function(l)
			l.Debug.run(l.player, "Start", "Hero", "Flare")
			l.Debug.run(l.player, "AddBot", "Variant", "Comet")
			t.eq((l.Debug.run(l.player, "Endless", false)), true, "valendo")
			t.ok(l.state:GetAttribute("PhaseEndsAt") > 0, "com relógio")
			local seat = l.Bots.seats()[1]
			l.Bots.bodyDied(seat, l.Bots.body(seat)) -- Humanoid.Died does not fire in edit mode
			l.Match.tick()
			t.eq(l.Match.getPhase(), "Result", "acabou")
		end)
	end)

	t.test("sem fim: o bot morto volta sozinho", function()
		lab(function(l)
			l.Debug.run(l.player, "Start", "Hero", "Flare")
			l.Debug.run(l.player, "AddBot", "Variant", "Comet")
			local seat = l.Bots.seats()[1]
			local first = l.Bots.body(seat)
			l.Bots.bodyDied(seat, first)
			t.eq(l.Match.roster()[1].alive, false, "caiu")
			l.Match.tick()
			t.eq(l.Match.getPhase(), "Match", "a partida segue")
			task.wait(MatchConfig.TestRespawnSeconds + 0.4)
			t.eq(l.Match.roster()[1].alive, true, "voltou")
			local again = l.Bots.body(seat)
			t.ok(again and again ~= first and l.Combat.get(again), "corpo novo, no combate")
		end)
	end)

	t.test("bot: o que usa e para onde anda", function()
		local specs = { Q = { kind = "beam" }, E = { kind = "area" }, R = { kind = "thrust" }, G = { kind = "beam" } }
		local function slots(dist: number, ready: any)
			return table.concat(BotRules.usable(specs, dist, ready), "")
		end
		local function yes()
			return true
		end
		t.eq(slots(5, yes), "E", "de perto")
		t.eq(slots(50, yes), "QG", "de longe")
		t.eq(slots(50, function(s: string)
			return s ~= "G"
		end), "Q", "sem especial")
		t.ok(not BotRules.wantsFlight(false, false, Vector3.new(0, 50, 0), true), "quem não voa não voa")
		t.ok(BotRules.wantsFlight(true, false, Vector3.new(0, 30, 0), false), "alvo no alto")
		t.ok(not BotRules.wantsFlight(true, true, Vector3.new(5, 0, 0), false), "pousa perto do alvo")
		local r = Random.new(3)
		local at = Vector3.new(125, 3, 125)
		for _ = 1, 40 do
			local to = BotRules.nextCrossing(at, r)
			t.ok((to.X == at.X) ~= (to.Z == at.Z), "anda uma quadra por vez, na rua")
			at = to
		end
		local used = {}
		for _, data in { HeroData, VariantData } do
			for id, def in data do
				local any = false
				for _, ability in def.abilities do
					used[ability.kind] = true
					any = any or BotRules.Use[ability.kind] ~= nil
				end
				t.ok(any, `bot {id} não teria habilidade`)
			end
		end
	end)

	t.test("menu: um botão por personagem, tamanho de dedo, e só aparece para quem o servidor responde", function()
		local menu = ReplicatedStorage:FindFirstChild("AdminMenu")
		t.ok(menu, "rode builders/adminmenu.luau")
		t.eq(game:GetService("StarterGui"):FindFirstChild("AdminMenu"), nil, "não vai para todo mundo")
		for _, data in { HeroData, VariantData } do
			for id in data do
				t.ok(menu:FindFirstChild(`Me_{id}`, true) and menu:FindFirstChild(`Bot_{id}`, true), `sem botão de {id}`)
			end
		end
		for _, b in menu:GetDescendants() do
			if b:IsA("GuiButton") then
				t.ok(b.Size.X.Offset >= 44 and b.Size.Y.Offset >= 44, `{b.Name} pequeno`)
			end
		end
		local controller = (StarterPlayer.StarterPlayerScripts.Controllers.DebugController :: any).Source :: string
		for name in controller:gmatch("parts%.(%a+)") do
			t.ok(menu:FindFirstChild(name, true), `menu sem {name}`)
		end
		local server = (ServerScriptService.Services.DebugService :: any).Source :: string
		for action in controller:gmatch('ask%("(%a+)"') do
			t.ok(server:find(`ACTIONS.{action}`, 1, true), `servidor sem {action}`)
		end
		t.eq(controller:find("igzfz", 1, true), nil, "o cliente não conhece a lista")
	end)
end

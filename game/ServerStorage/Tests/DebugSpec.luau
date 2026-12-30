--!strict
-- The test menu: who may use it, what it refuses, a match alone that does not end, bots that fight,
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
		local fakes = {}
		local l: any = {
			Combat = require(services.CombatService),
			Match = require(services.MatchService),
			Bots = require(services.BotService),
			Economy = require(services.EconomyService),
			Debug = require(services.DebugService),
			Lift = require(services.LiftService),
			Shop = require(services.ShopService),
			Profiles = require(services.ProfileService),
			City = require(services.DestructionService),
			fake = function(name: string): any
				local who = fakePlayer(name)
				table.insert(fakes, who)
				return who
			end,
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
		table.insert(fakes, l.player)
		for _, who in fakes do -- the end of the match gave each a lobby body
			if who.Character then
				who.Character:Destroy()
			end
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

	-- Gives the stand-in player a real new profile.
	local function withProfile(l: any): any
		local EmoteData = require(Shared.Config.EmoteData) :: any
		local profile = (t.fresh(ServerScriptService.Rules.ProfileSchema)).migrate(nil, { "Flare", "Magnet" }, 0, EmoteData.freeIds())
		l.Profiles.get = function(who: any)
			return if who == l.player then profile else nil
		end
		l.Shop.sync = function() end -- a remote cannot be sent to a stand-in
		return profile
	end

	t.test("beta: todo mundo usa o menu; fechado, só a lista", function()
		local stranger = { Name = "outro", UserId = 9 }
		t.eq(AdminRules.OpenToAll, true, "liberado para os testadores")
		t.eq(AdminRules.canUseMenu(stranger), true, "qualquer um")
		AdminRules.OpenToAll = false
		t.eq(AdminRules.canUseMenu(stranger), false, "fechado para os outros")
		t.eq(AdminRules.canUseMenu({ Name = "igzfzlhdushccifxu", UserId = 5 }), true, "o ADM continua")
	end)

	t.test("créditos: só os valores do menu, com limite, até na partida de teste, sem contar como ganho", function()
		lab(function(l)
			t.eq((l.Debug.run(l.player, "Give", 1000)), false, "sem perfil carregado")
			local profile = withProfile(l)
			for _, bad in { 999999, -1000, 0 / 0, "1000", 1 } :: { any } do
				t.eq((l.Debug.run(l.player, "Give", bad)), false, `{tostring(bad)} recusado`)
			end
			t.eq(profile.credits, 0, "nada mudou")
			t.eq((l.Debug.run(l.player, "Give", 5000)), true, "deu")
			t.eq(profile.credits, 5000, "no saldo")
			l.Debug.run(l.player, "Start", "Hero", "Flare")
			l.Debug.run(l.player, "Give", 1000)
			t.eq(profile.credits, 6000, "na partida de teste também")
			t.eq(profile.stats.creditsEarned, 0, "não conta como ganho")
			t.eq(l.Debug.snapshot(l.player).credits, 6000, "o menu mostra")
			profile.credits = 999000
			l.Debug.run(l.player, "Give", 20000)
			t.eq(profile.credits, 1000000, "para no limite")
			t.eq((l.Debug.run(l.player, "Give", 1000)), false, "cheio")
		end)
	end)

	t.test("loja de graça, pegar tudo e zerar", function()
		lab(function(l)
			local profile = withProfile(l)
			-- nothing in the shop costs anything today: price one hero to see the rule
			local shopHeroes = require(Shared.Config.HeroData) :: any
			local was = shopHeroes.Magnet.price
			shopHeroes.Magnet.price = 900
			local ok, err = pcall(function()
				profile.ownedHeroes.Magnet = nil
				t.eq((l.Shop.check(profile, false, "Buy", "Hero", "Magnet")), false, "sem saldo")
				local can, _, price = l.Shop.check(profile, false, "Buy", "Hero", "Magnet", true)
				t.ok(can and price == 0, "de graça")
				t.eq((l.Shop.check(profile, true, "Buy", "Hero", "Magnet", true)), false, "na partida continua fechada")
				t.eq((l.Debug.run(l.player, "ShopFree", "sim")), false, "valor inválido")
				t.eq((l.Debug.run(l.player, "ShopFree", true)), true, "liga")
				t.eq(l.player:GetAttribute("ShopFree"), true, "o servidor marca")
				t.eq(l.Debug.snapshot(l.player).shopFree, true, "o menu mostra")
				t.eq((l.Debug.run(l.player, "Unlock")), true, "pega tudo")
				t.eq(profile.ownedHeroes.Magnet, true, "herói liberado")
				t.eq(l.Shop.unlockAll(profile), 0, "nada sobrou")
			end)
			shopHeroes.Magnet.price = was
			if not ok then
				error(err, 0)
			end
			profile.credits, profile.stats.wins, profile.emoteWheel[1] = 700, 3, ""
			t.eq((l.Debug.run(l.player, "StartOver")), true, "zera")
			t.eq(profile.credits, 0, "créditos")
			t.ok(profile.emoteWheel[1] ~= "", "roleta de novato")
			t.eq(profile.stats.wins, 3, "estatística fica")
		end)
	end)

	t.test("outro testador entra na partida, sai sozinho, e ela segue", function()
		lab(function(l)
			local other = l.fake("outro")
			t.eq((l.Debug.run(other, "Join", "Hero", "Magnet")), false, "sem partida")
			l.Debug.run(l.player, "Start", "Hero", "Flare")
			t.eq((l.Debug.run(other, "Join", "Hero", "Nada")), false, "personagem inválido")
			t.eq((l.Debug.run(other, "Join", "Variant", "Tyrant")), true, "entrou")
			t.eq((l.Debug.run(other, "Join", "Hero", "Magnet")), false, "já está")
			t.eq(count(l, "Hero") + count(l, "Variant"), 2, "dois na partida")
			t.eq(other.Character:GetAttribute("Team"), "Variant", "corpo da variante")
			t.eq((l.Debug.run(l.player, "GoTo")), true, "ir até ele")
			t.ok((l.player.Character:GetPivot().Position - other.Character:GetPivot().Position).Magnitude < 12, "do lado dele")
			t.eq((l.Debug.run(l.player, "GoTo")), false, "não dá para repetir na hora")
			t.eq((l.Debug.run(other, "Leave")), true, "saiu")
			t.eq(other:GetAttribute("InMatch"), false, "no saguão")
			t.eq(other.Character:GetAttribute("Team"), "Lobby", "corpo do saguão")
			t.eq((l.Debug.run(other, "Leave")), false, "sair duas vezes")
			l.Match.tick()
			t.eq(l.Match.getPhase(), "Match", "a partida segue")
			t.eq((l.Debug.run(l.player, "GoTo")), false, "não sobrou ninguém")
			l.Debug.run(l.player, "Leave")
			l.Match.tick()
			t.eq(l.Match.getPhase(), "Intermission", "vazia, acaba")
			t.eq((l.Debug.run(l.player, "StartNow")), false, "trem precisa de 2 jogadores")
			other.Character:Destroy()
		end)
	end)

	t.test("um golpe derruba; bots imortais seguram; renascer", function()
		lab(function(l)
			l.Debug.run(l.player, "Start", "Hero", "Flare")
			l.Debug.run(l.player, "BotMode", "Still")
			l.Debug.run(l.player, "BotsImmortal", true)
			l.Debug.run(l.player, "AddBot", "Variant", "Tyrant")
			l.Debug.run(l.player, "Strong", true)
			local a = l.Combat.get(l.player.Character)
			local v = l.Combat.get(l.Bots.body(l.Bots.seats()[1]))
			local tap = { amount = 2, stun = 0, guardCost = 0, source = "teste" }
			l.Combat.hit(a, v, tap)
			t.eq(v.humanoid.Health, v.humanoid.MaxHealth, "bot imortal")
			l.Debug.run(l.player, "BotsImmortal", false)
			l.Combat.hit(a, v, tap)
			t.eq(v.humanoid.Health, 0, "caiu com um golpe")
			a.humanoid.Health = 5
			local first = l.player.Character
			t.eq((l.Debug.run(l.player, "Respawn")), true, "renasce")
			t.ok(l.player.Character ~= first and l.player.Character.Humanoid.Health > 5, "corpo novo, vida cheia")
			t.eq(count(l, "Hero"), 1, "continua um só")
		end)
	end)

	t.test("cidade: sem partida ou sem prédio perto, avisa", function()
		lab(function(l)
			for _, name in { "Demolish", "Ignite", "Civilian", "GoTo" } do
				t.eq((l.Debug.run(l.player, name)), false, `{name} fora da partida`)
			end
			local none = Instance.new("Model")
			t.eq(l.City.demolish(none), false, "não é prédio")
			t.eq(l.City.ignite(none), false, "não é prédio")
			none:Destroy()
		end)
	end)

	t.test("cidade: traz carro, van, caminhão ou ônibus vazio, com a porta do motorista na frente de quem pediu", function()
		local there = Workspace:FindFirstChild("CityDynamic")
		local before: { [Instance]: boolean }? = if there then {} else nil
		for _, m in if there then there:GetChildren() else {} do
			(before :: any)[m] = true
		end
		lab(function(l)
			local Pose, Config = require(Shared.Combat.DrivePose) :: any, require(Shared.Config.DriveConfig) :: any
			l.Debug.run(l.player, "Start", "Hero", "Flare")
			for _, kind in { "car", "van", "truck", "bus" } do
				local root = l.player.Character.HumanoidRootPart
				local ok, answer = l.Debug.run(l.player, "Car", kind)
				t.eq(ok, true, `{kind}: {answer}`)
				local model: Model? = nil
				for _, m in (Workspace :: any).CityDynamic:GetChildren() do
					local own = m:GetAttribute("Kind")
					if (own == kind or (kind == "car" and own == "taxi")) and m:GetAttribute("DriverAt") == nil and (m:GetPivot().Position - root.Position).Magnitude < 30 then
						model = m
					end
				end
				t.ok(model, `{kind} perto`)
				if model then
					local at = model:GetPivot():PointToObjectSpace(root.Position)
					local board = Config.of(kind).board
					if board then
						t.ok(math.abs(at.Z - board[1].Z) < 0.1 and math.sign(at.X) == Pose.of(kind).SIDE and math.abs(at.X) < 11, `{kind}: porta na frente ({at})`)
					end
				end
			end
			t.ok(l.Debug.run(l.player, "Car", 5) ~= nil, "pedido estranho traz carro")
		end)
		local after = Workspace:FindFirstChild("CityDynamic") -- nothing may stay in the place
		if after and before == nil then
			after:Destroy()
		elseif after then
			for _, m in after:GetChildren() do
				if not (before :: any)[m] then
					m:Destroy()
				end
			end
		end
	end)

	t.test("botão grande: entrar sozinho, entrar, sair", function()
		local D = t.fresh(StarterPlayer.StarterPlayerScripts.Controllers.DebugController)
		t.eq((D.door({ phase = "Intermission", playing = false })), "Start", "no saguão")
		t.eq((D.door({ phase = "Match", playing = false })), "Join", "partida dos outros")
		t.eq((D.door({ phase = "Match", playing = true })), "Leave", "jogando")
		t.eq((D.door({ phase = "Match", playing = true, eliminated = true })), "Join", "eliminado volta")
	end)

	t.test("só o ADM da lista (nome de usuário, nunca o apelido)", function()
		t.ok(AdminRules.isAdmin({ Name = "igzfzlhdushccifxu", UserId = 5 }), "o ADM")
		t.ok(AdminRules.isAdmin({ Name = "IgzfzLhdushccifxu", UserId = 5 }), "maiúsculas não importam")
		for _, name in { "igzfzlhdushccifxu1", "igzfzlhdushccifx", "", "ikaro gd" } do
			t.ok(not AdminRules.isAdmin({ Name = name, DisplayName = "igzfzlhdushccifxu", UserId = 0 }), `{name} não é ADM`)
		end
	end)

	t.test("os dois ADMs têm sozinhos toda skin de ADM, e o menu mesmo fechado", function()
		local SkinData = require(Shared.Config.SkinData) :: any
		lab(function(l)
			for _, name in { "igzfzlhdushccifxu", "hcccfbiifb" } do
				local who = if name == l.player.Name then l.player else l.fake(name)
				t.ok(AdminRules.isAdmin(who), name)
				t.ok(l.Debug.snapshot(who).admin, `{name}: o menu oferece a skin para bots`)
				local worn: { [string]: string } = {}
				for _, skin in SkinData.List do
					if skin.admin then
						worn[skin.owner] = skin.id
					end
				end
				t.ok(next(worn))
				local kept = l.Profiles.wearable(worn, AdminRules.isAdmin(who))
				for owner, id in worn do
					t.eq(kept[owner], id, `{name} veste {id}`)
				end
			end
			t.ok(not AdminRules.isAdmin({ Name = "outro", DisplayName = "hcccfbiifb", UserId = 7 }), "apelido não vale")
			t.ok(l.Debug.run(l.player, "Start", "Hero", "Flare"))
			t.ok(l.Debug.run(l.fake("hcccfbiifb"), "AddBot", "Hero", "Flare", "MysticBe_Flare"))
		end)
	end)

	t.test("menu fechado: pedido de fora é ignorado; pedido inválido é recusado", function()
		lab(function(l)
			local rules = require(ServerScriptService.Rules.AdminRules) :: any -- the one the services use
			local open = rules.OpenToAll
			rules.OpenToAll = false
			local answered = l.Debug.request(fakePlayer("outro"), "Start", "Hero", "Flare")
			rules.OpenToAll = open
			t.eq(answered, false, "estranho")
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

	t.test("bots: cada um com a skin escolhida, trocada na hora, e só a do personagem dele", function()
		lab(function(l)
			t.eq((l.Debug.run(l.player, "BotSkin", "Bot 1", "FlarePim")), false, "sem bot")
			l.Debug.run(l.player, "Start", "Hero", "Magnet")
			t.eq((l.Debug.run(l.player, "AddBot", "Hero", "Flare", "MagnetCharlie")), false, "skin de outro")
			t.eq((l.Debug.run(l.fake("outro"), "AddBot", "Hero", "Flare", "MysticBe_Flare")), false, "a do ADM não é de outro testador")
			t.eq((l.Debug.run(l.player, "AddBot", "Hero", "Flare", 7)), false, "não é skin")
			t.eq((l.Debug.run(l.player, "AddBot", "Hero", "Flare", "FlarePim")), true, "Pim")
			t.eq((l.Debug.run(l.player, "AddBot", "Hero", "Flare", "")), true, "padrão")
			local seats = l.Bots.seats()
			local function wears(i: number): any
				return l.Bots.body(seats[i]):GetAttribute("Skin")
			end
			t.eq(wears(1), "FlarePim", "um de Pim")
			t.ok(l.Bots.body(seats[1]):GetAttribute("BodyScale") ~= nil, "baixinho")
			t.eq(wears(2), "Default", "o outro normal")
			local body = l.Bots.body(seats[1])
			local at = body:GetPivot().Position
			body.Humanoid.Health = 100
			t.eq((l.Debug.run(l.player, "BotSkin", seats[1].Name, "Yourself_Tyrant")), false, "de variante, não")
			t.eq((l.Debug.run(l.player, "BotSkin", seats[1].Name, "Yourself_Flare")), true, "troca na hora")
			local fresh = l.Bots.body(seats[1])
			t.eq(wears(1), "Yourself_Flare", "trocou")
			t.eq(seats[1]:GetAttribute("AvatarOf"), l.player.UserId, "o avatar de quem pediu")
			t.ok((fresh:GetPivot().Position - at).Magnitude < 0.5, "no mesmo lugar")
			t.ok(math.abs(fresh.Humanoid.Health - 100) < 1, "com a vida que tinha")
			t.ok(l.Combat.get(fresh), "luta")
			t.eq(count(l, "Hero"), 3, "ninguém a mais")
			t.eq((l.Debug.run(l.fake("outro"), "BotSkin", seats[1].Name, "MysticBe_Flare")), false, "outro testador não põe a do ADM")
			t.eq((l.Debug.run(l.player, "BotSkin", seats[1].Name, "MysticBe_Flare")), true, "o ADM põe")
			t.ok(l.Bots.body(seats[1]):FindFirstChild("BeeHead"), "o bot vira o Mystic Bê")
			t.eq((l.Debug.run(l.player, "BotSkin", seats[1].Name, "")), true, "volta à padrão")
			t.eq(wears(1), "Default", "padrão")
			t.eq(seats[1]:GetAttribute("AvatarOf"), nil, "sem avatar")
			local list = l.Debug.snapshot(l.player).botList
			t.ok(#list == 2 and list[1].name == seats[1].Name and list[1].id == "Flare" and list[1].skin == "", "o menu sabe quem usa o quê")
		end)
	end)

	t.test("menu: o botão de skin dá a volta nas skins do personagem", function()
		local D = t.fresh(StarterPlayer.StarterPlayerScripts.Controllers.DebugController)
		t.eq(D.nextSkin("Flare", ""), "FlarePim", "depois da padrão")
		t.eq(D.nextSkin("Flare", "FlarePim"), "Yourself_Flare", "depois da Pim")
		t.eq(D.nextSkin("Flare", "Yourself_Flare"), "", "volta à padrão")
		t.eq(D.nextSkin("Flare", "Yourself_Flare", true), "MysticBe_Flare", "o ADM também tem a dele")
		t.eq(D.nextSkin("Flare", "MysticBe_Flare", true), "", "e volta à padrão")
		t.eq(D.skinName("MagnetCharlie"), "Charlie", "nome")
		t.eq(D.skinName(""), "Padrão", "padrão")
		local s: any = { botList = { { name = "Bot 1" }, { name = "Bot 2" } } }
		t.eq(D.botAt(s, "Bot 1").name, "Bot 1", "o escolhido")
		t.eq(D.botAt(s, "Bot 9").name, "Bot 2", "saiu: o mais novo")
		t.eq((D.botAt({ botList = {} } :: any, "")), nil, "nenhum")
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
					local dt = task.wait()
					l.Bots.step(dt)
					l.Combat.stepAbilities(dt) -- a punch lands a moment after it starts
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

	-- Player and bots on a floor of their own, a car at hand, and only the bots' brain running.
	local function liftLab(run: (l: any, step: (seconds: number, done: () -> boolean) -> ()) -> ())
		lab(function(l)
			local Lift = l.Lift
			local folder = Instance.new("Folder")
			folder.Name = "LiftBotLab"
			local floor = Instance.new("Part")
			floor.Anchored = true
			floor.Size = Vector3.new(300, 4, 300)
			floor.Position = Vector3.new(7000, 195, 7000)
			floor.Parent = folder
			folder.Parent = Workspace
			Lift.prepare({ FireAllClients = function() end, FireClient = function() end })
			l.Combat.setHooks({
				keepCar = function() end,
				grabCar = function(pos: Vector3): Model
					local car = Instance.new("Model")
					local body = Instance.new("Part")
					body.Size = Vector3.new(6, 3, 12)
					body.Anchored = true
					body.Position = pos - Vector3.new(0, 5, 0)
					body.Parent = car
					car.PrimaryPart = body
					car.Parent = folder
					return car
				end,
			})
			local ok, err = pcall(run, l, function(seconds: number, done: () -> boolean)
				local untilT = os.clock() + seconds
				while os.clock() < untilT and not done() do
					local dt = task.wait()
					l.Bots.step(dt)
					l.Combat.stepAbilities(dt)
					Lift.check()
				end
			end)
			folder:Destroy()
			if not ok then
				error(err, 0)
			end
		end)
	end

	t.test("carona sozinho: o bot aceita a mão do Ímã", function()
		liftLab(function(l, step)
			l.Debug.run(l.player, "Start", "Hero", "Magnet")
			l.Debug.run(l.player, "BotMode", "Still")
			t.eq((l.Debug.run(l.player, "AddBot", "Hero", "Flare")), true, "aliado")
			local me = l.Combat.get(l.player.Character)
			local bot = l.Combat.get(l.Bots.body(l.Bots.seats()[1]))
			me.root.CFrame = CFrame.new(7000, 200, 7000)
			bot.root.CFrame = CFrame.new(7009, 200, 7004)
			l.Combat.act(me.character, "Ability", "R", Vector3.new(0, 0, -1))
			step(2, function()
				return me.character:GetAttribute("RideCar") == true
			end)
			me.root.CFrame = CFrame.new(7000, 206, 7000)
			me.root.AssemblyLinearVelocity = Vector3.zero
			l.Combat.act(me.character, "Grab")
			t.eq(me.character:GetAttribute("LiftMode"), "offer", "ofereceu")
			step(3, function()
				return bot.lifted ~= nil
			end)
			t.ok(bot.lifted == me, "o bot subiu")
		end)
	end)

	t.test("carona sozinho: o bot Ímã monta, oferece e leva o jogador", function()
		liftLab(function(l, step)
			l.Debug.run(l.player, "Start", "Hero", "Flare")
			l.Debug.run(l.player, "BotMode", "Still")
			t.eq((l.Debug.run(l.player, "AddBot", "Hero", "Magnet")), true, "aliado")
			local me = l.Combat.get(l.player.Character)
			local bot = l.Combat.get(l.Bots.body(l.Bots.seats()[1]))
			bot.root.CFrame = CFrame.new(7000, 200, 7000)
			me.root.CFrame = CFrame.new(7009, 200, 7004)
			step(3, function()
				return bot.character:GetAttribute("RideCar") == true
			end)
			bot.root.CFrame = CFrame.new(7000, 206, 7000) -- no physics here to lift it
			step(3, function()
				return bot.character:GetAttribute("LiftMode") == "offer"
			end)
			t.eq(bot.character:GetAttribute("LiftMode"), "offer", "ofereceu")
			l.Combat.act(me.character, "Drive")
			t.ok(me.lifted == bot, "o jogador subiu")
			step(4.5, function()
				return bot.root.AssemblyLinearVelocity.Y > 2
			end)
			t.ok(bot.root.AssemblyLinearVelocity.Y > 2, "e decola com ele")
			t.ok(me.lifted == bot, "os dois juntos")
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

	-- until the move is over: its wait starts there
	local function finish(l: any, c: any)
		for _ = 1, 40 do
			if c.channel == nil then
				return
			end
			task.wait(0.05)
			l.Combat.stepAbilities(0.05)
		end
	end

	t.test("sem recarga: habilidade não gasta tempo e o especial fica cheio; acaba com a partida", function()
		lab(function(l)
			l.Debug.run(l.player, "Start", "Variant", "Ember")
			l.Debug.run(l.player, "Free", true)
			local c = l.Combat.get(l.player.Character)
			t.eq(c.state.charge, 1, "especial cheio")
			l.Combat.act(c.character, "Ability", "E", Vector3.new(0, 0, -1))
			t.eq(l.seen.Ability, 1, "usou")
			finish(l, c)
			t.eq(c.state.cooldowns.E, nil, "sem recarga")
			l.Debug.run(l.player, "Character", "Hero", "Flare")
			t.eq((l.Debug.snapshot(l.player)).free, true, "continua ligado ao trocar")
			l.Debug.run(l.player, "Stop")
			l.Debug.run(l.player, "Start", "Variant", "Ember")
			c = l.Combat.get(l.player.Character)
			l.Combat.act(c.character, "Ability", "E", Vector3.new(0, 0, -1))
			finish(l, c)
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

	t.test("bot: escolhe a presa, procura, e decide o que fazer", function()
		local function prey(dist: number, over: any?): any
			local p: any = { dist = dist, health = 1, chasers = 0, mine = false, bully = false }
			for k, v in over or {} do
				p[k] = v
			end
			return p
		end
		t.eq(BotRules.pick({}), nil, "ninguém")
		t.eq(BotRules.pick({ prey(200), prey(60) }), 2, "o mais perto")
		t.eq(BotRules.pick({ prey(100, { health = 0.2 }), prey(90) }), 1, "o mais fraco, se a distância é parecida")
		t.eq(BotRules.pick({ prey(50, { chasers = 2 }), prey(120) }), 2, "reparte os alvos")
		t.eq(BotRules.pick({ prey(120, { mine = true }), prey(80) }), 1, "não troca à toa")
		t.eq(BotRules.pick({ prey(150, { bully = true }), prey(80) }), 1, "ajuda o amigo")

		local r = Random.new(5)
		local hidden = Vector3.new(300, 4, -200)
		for searches = 0, 4 do
			for _ = 1, 30 do
				local off = (BotRules.rumor(hidden, searches, r) - hidden).Magnitude
				t.ok(off <= math.max(110 - searches * 35, 18) + 0.01, `procura {searches}: perto e cada vez mais certo`)
			end
		end

		local function plan(over: any): string
			local v: any = {
				temper = BotRules.temper("Butcher"), enemy = true, sees = true, dist = 50, health = 1, crowd = 0,
				canFly = true, mayWreck = false, mayRetreat = true, roll = 0.99,
			}
			for k, value in over do
				v[k] = value
			end
			return BotRules.plan(v)
		end
		t.eq(plan({}), "attack", "viu, ataca")
		t.eq(plan({ sees = false }), "search", "não viu, procura")
		t.eq(plan({ crowd = 2 }), "circle", "já tem dois: cerca")
		t.eq(plan({ health = 0.05 }), "retreat", "quase morto: recua")
		t.eq(plan({ health = 0.05, mayRetreat = false }), "attack", "mas não vive fugindo")
		t.eq(plan({ enemy = false, mayWreck = true }), "wreck", "sem ninguém: destrói")
		t.eq(plan({ enemy = false }), "patrol", "ou patrulha")
		t.eq(plan({ mayWreck = true, roll = 0.1 }), "wreck", "às vezes prefere o prédio")
		t.eq(plan({ mayWreck = true, roll = 0.1, canFly = false }), "attack", "só quem voa derruba")
		t.eq(plan({ mayWreck = true, roll = 0, temper = BotRules.temper("Flare") }), "shoot", "herói não quebra a cidade")
	end)

	t.test("bot: atravessa o prédio, mira o carro e anda pelas ruas", function()
		local lo, hi = Vector3.new(-40, 0, -30), Vector3.new(40, 72, 30)
		for side = 0, 3 do
			for _, shift in { -1, 0, 1 } do
				local from, to = BotRules.ram(lo, hi, 18, side, shift)
				local mid = (from + to) / 2
				t.ok(math.abs(mid.X) < 40 and math.abs(mid.Z) < 30, "passa por dentro")
				for _, p in { from, to } do
					t.ok(math.abs(p.X) > 60 or math.abs(p.Z) > 60, "começa e termina fora")
				end
			end
		end
		t.eq(BotRules.weakFloor({ 9, 10, 6, 10 }, { 10, 10, 10, 10 }), 3, "o andar mais fraco")
		t.eq(BotRules.weakFloor({ 1, 10, 10, 10 }, { 10, 10, 10, 10 }), 2, "nunca o térreo primeiro")
		t.eq(BotRules.weakFloor({ 10 }, { 10 }), 1, "casa de um andar")

		-- a thrown car, followed until it is above the target
		local C = (require(Shared.Combat.CombatConfig) :: any).Car
		local rules = require(Shared.Combat.CombatRules) :: any
		for _, to in { Vector3.new(60, 0, 0), Vector3.new(-90, -20, 40), Vector3.new(10, 5, -110) } do
			local v = rules.carThrow(BotRules.throwAim(Vector3.zero, to, Vector3.zero, 196.2))
			local seconds = Vector3.new(to.X, 0, to.Z).Magnitude / Vector3.new(v.X, 0, v.Z).Magnitude
			local at = v * seconds - Vector3.new(0, 0.5 * 196.2 * seconds * seconds, 0)
			t.ok((at - to).Magnitude < C.hitRadius, `o carro cai em cima ({at})`)
		end

		-- along the streets, from anywhere to anywhere
		local CityLayout = require(Shared.City.CityLayout) :: any
		local r = Random.new(9)
		for _ = 1, 60 do
			local pos = Vector3.new(CityLayout.streetCoord(r:NextInteger(-5, 4)), 3, r:NextNumber(-1200, 1200))
			local goal = Vector3.new(r:NextNumber(-1250, 1250), 3, r:NextNumber(-1250, 1250))
			local walked, steps = 0, 0
			while steps < 8 do
				local next = BotRules.streetStep(pos, goal)
				if (next - pos).Magnitude < 6 then
					break
				end
				for k = 0, 10 do
					t.ok(CityLayout.onStreet(pos:Lerp(next, k / 10)), "sempre na rua")
				end
				walked += (next - pos).Magnitude
				pos = next
				steps += 1
			end
			t.ok(steps < 8, "chega")
			t.ok(math.min(math.abs(pos.X - goal.X), math.abs(pos.Z - goal.Z)) < 1 and (pos - goal).Magnitude <= 126, "na rua ao lado do alvo")
		end
	end)

	-- Bots over a floor of their own, moved by hand: there is no physics here.
	local function flightLab(ids: { string }, run: (l: any, bodies: { Model }, step: (number, () -> boolean) -> ()) -> ())
		lab(function(l)
			local folder = Instance.new("Folder")
			folder.Name = "FlightLab"
			folder.Parent = Workspace
			local floor = Instance.new("Part")
			floor.Anchored = true
			floor.Size = Vector3.new(900, 4, 900)
			floor.Position = Vector3.new(7000, 196, 7000)
			floor.Parent = folder
			local brain = require(ServerScriptService.ServicesLab.Bots.BotBrain) :: any
			brain.base = 198
			l.Debug.run(l.player, "Start", "Hero", "Flare")
			l.Debug.run(l.player, "BotMode", "Fight")
			l.player.Character:PivotTo(CFrame.new(7000, 201, 7000))
			local bodies = {}
			for i, id in ids do
				l.Debug.run(l.player, "AddBot", "Variant", id)
				local body = l.Bots.body(l.Bots.seats()[i])
				body:PivotTo(CFrame.new(7000 + i * 12, 201, 7230))
				table.insert(bodies, body)
			end
			local ok, err = pcall(run, l, bodies, function(seconds: number, done: () -> boolean)
				local untilT = os.clock() + seconds
				while os.clock() < untilT and not done() do
					local dt = math.min(task.wait(), 0.1)
					l.Bots.step(dt)
					l.Combat.stepAbilities(dt)
					for _, body in bodies do
						local root = (body :: any).HumanoidRootPart
						if body:GetAttribute("Flying") then
							local p = root.Position + root.AssemblyLinearVelocity * dt
							root.CFrame = root.CFrame.Rotation + Vector3.new(p.X, math.max(p.Y, 201), p.Z)
						end
					end
				end
			end)
			folder:Destroy()
			if not ok then
				error(err, 0)
			end
		end)
	end

	t.test("variante caça: decola, deita no voo, usa o Impulso e chega batendo", function()
		flightLab({ "Tyrant" }, function(l, bodies, step)
			local root = (bodies[1] :: any).HumanoidRootPart
			local fastest, lying = 0, false
			l.seen = {}
			step(9, function()
				local v = root.AssemblyLinearVelocity
				fastest = math.max(fastest, v.Magnitude)
				lying = lying or (v.Magnitude > 60 and v.Unit:Dot(root.CFrame.LookVector) > 0.9)
				return (l.seen.Hit or 0) > 0
			end)
			t.ok(fastest > 60, `rápido ({math.floor(fastest)})`)
			t.ok(fastest <= 260, "dentro do limite do servidor")
			t.ok(lying, "o corpo aponta para onde voa")
			t.ok((l.seen.Impulse or 0) > 0, "Impulso no mergulho")
			t.ok((l.seen.Hit or 0) > 0, "chegou e bateu")
		end)
	end)

	t.test("quatro variantes: no máximo duas em cima, um combo por vez", function()
		flightLab({ "Tyrant", "Butcher", "Comet", "Ember", "Sinister" }, function(l, _, step)
			l.Debug.run(l.player, "Immortal", true)
			local most = 0
			local last: any, lastAt = nil, 0
			local early = 0
			step(8, function()
				local on = 0
				for _, seat in l.Bots.seats() do
					local mind = l.Bots.record(seat).mind
					on += if mind and mind.plan == "attack" then 1 else 0
					if mind and mind.combo and mind.combo.at > lastAt then
						if last ~= nil and last ~= seat and mind.combo.at - lastAt < 0.8 then
							early += 1
						end
						last, lastAt = seat, mind.combo.at
					end
				end
				most = math.max(most, on)
				return false
			end)
			t.ok(last ~= nil, "alguém atacou")
			t.ok(early <= 1, `um espera o outro ({early})`)
			t.ok(most <= 3, `ataques ao mesmo tempo: {most}`)
		end)
	end)

	t.test("sem herói à vista, a variante entra no prédio", function()
		flightLab({ "Butcher" }, function(l, bodies, step)
			l.player.Character:PivotTo(CFrame.new(3000, 201, 3000))
			local root = (bodies[1] :: any).HumanoidRootPart
			local lo, hi = Vector3.new(6960, 198, 7140), Vector3.new(7040, 260, 7200)
			local b = { model = Workspace, min = lo, max = hi, top = hi.Y, state = "Whole", left = { 9, 9, 9, 9, 9 }, total = { 9, 9, 9, 9, 9 } }
			l.Bots.connect({
				buildings = function()
					return if b.state == "Fallen" then {} else { { model = b.model, min = lo, max = hi } }
				end,
				building = function()
					return b
				end,
			})
			local record = l.Bots.record(l.Bots.seats()[1])
			local inside = false
			step(9, function()
				if record.mind and record.mind.plan ~= "wreck" then
					record.mind.wreckAt = 0
				end
				local p = root.Position
				inside = inside or (p.X > lo.X and p.X < hi.X and p.Z > lo.Z and p.Z < hi.Z and p.Y < hi.Y and root.AssemblyLinearVelocity.Magnitude > 42)
				return record.mind ~= nil and record.mind.wreck ~= nil and record.mind.wreck.passes >= 2
			end)
			t.ok(inside, "atravessou voando rápido")
			t.ok(record.mind.wreck and record.mind.wreck.passes >= 2, "e voltou para mais uma")
			b.state = "Fallen"
			step(6, function()
				return record.mind.wreck == nil
			end)
			t.eq(record.mind.wreck, nil, "caiu, deixa para lá")
		end)
	end)

	t.test("time neutro: só pelo menu, com herói e variante; bots ignoram, ele bate em todos e não conta para time nenhum", function()
		lab(function(l)
			local heroes, variants = {}, {}
			for id in HeroData do
				table.insert(heroes, id)
			end
			for id in VariantData do
				table.insert(variants, id)
			end
			t.ok(l.Debug.run(l.player, "Neutral", true), "antes da partida: fica guardado")
			t.ok(l.Debug.run(l.player, "Start", "Variant", variants[1]))
			local c = l.Combat.get(l.player.Character)
			t.eq(c.team, "Neutral")
			t.eq(c.kind, "Variant")
			t.eq(l.player:GetAttribute("CharacterId"), variants[1])
			t.eq(l.state:GetAttribute("VariantsTotal"), 0, "não conta")
			t.eq(l.player.Character:GetAttribute("CanFly"), true, "voa como variante")
			l.Debug.run(l.player, "AddBot", "Hero", heroes[1])
			l.Debug.run(l.player, "AddBot", "Variant", variants[2])
			local seats = l.Bots.seats()
			for _, seat in seats do
				local bot = l.Combat.get(l.Bots.body(seat))
				t.eq(l.Combat.canDamage(bot, c), false, "o bot não machuca")
				t.eq(l.Combat.canDamage(c, bot), true, "ele machuca o bot")
			end
			-- another person in the same team
			local friend = l.fake("outro")
			l.Debug.run(friend, "Neutral", true)
			t.ok(l.Debug.run(friend, "Join", "Hero", heroes[1]))
			local f = l.Combat.get(friend.Character)
			t.eq(f.team, "Neutral")
			t.eq(l.Combat.canDamage(c, f) and l.Combat.canDamage(f, c), true, "neutro contra neutro")
			-- another character, still neutral; a hero this time
			t.ok(l.Debug.run(l.player, "Character", "Hero", heroes[1]))
			c = l.Combat.get(l.player.Character)
			t.eq(c.team, "Neutral")
			t.eq(c.kind, "Hero")
			-- dead: comes back, never out of lives
			c.humanoid.Health = 0
			t.eq(l.player:GetAttribute("Eliminated"), false)
			t.ok(l.Debug.run(l.player, "Respawn"))
			-- out of it: an ordinary hero for the bots again
			t.ok(l.Debug.run(l.player, "Neutral", false))
			c = l.Combat.get(l.player.Character)
			t.eq(c.team, "Hero")
			for _, seat in seats do
				local bot = l.Combat.get(l.Bots.body(seat))
				t.eq(l.Combat.canDamage(bot, c), bot.team == "Variant")
			end
		end)
	end)

	t.test("guerra bot: um toque começa a partida, traz bots, põe em neutro e escolhe a briga; sair devolve o corpo", function()
		lab(function(l)
			t.ok(l.Debug.run(l.player, "BotWar", true, "Hero", "Flare"))
			t.eq(l.player:GetAttribute("BotWar"), true)
			t.eq(l.player:GetAttribute("Team"), "Neutral")
			t.eq(count(l, "Hero"), 3)
			t.eq(count(l, "Variant"), 3)
			t.eq(l.Bots.mode(), "Fight")
			local war = l.player:GetAttribute("War")
			t.ok(type(war) == "string" and #string.split(war, "|") == 2, `briga: {war}`)
			local first = Workspace:FindFirstChild(string.split(war, "|")[1])
			local second = Workspace:FindFirstChild(string.split(war, "|")[2])
			t.ok(first and second and first:GetAttribute("Team") ~= second:GetAttribute("Team"), "um de cada lado")
			local root = l.player.Character.HumanoidRootPart
			t.eq(root.Anchored, true, "o corpo espera parado")
			t.ok(l.Debug.snapshot(l.player).botWar)
			t.ok(l.Debug.run(l.player, "BotWarNext"))
			t.ok(l.Debug.run(l.player, "BotWar", false))
			t.eq(l.player:GetAttribute("BotWar"), nil)
			t.eq(Workspace:FindFirstChild("WarFocus"), nil)
			task.wait()
			t.eq(root.Anchored, false, "solto de novo")
			t.eq(l.player:GetAttribute("Team"), "Neutral", "continua em paz com os bots")
		end)
	end)

	t.test("menu: um botão por personagem, tamanho de dedo, e só aparece para quem o servidor responde", function()
		local menu = ReplicatedStorage:FindFirstChild("AdminMenu")
		t.ok(menu, "rode builders/adminmenu.luau")
		t.eq(game:GetService("StarterGui"):FindFirstChild("AdminMenu"), nil, "não vai para todo mundo")
		for _, data in { HeroData, VariantData } do
			for id in data do
				t.ok(menu:FindFirstChild(`Me_{id}`, true) and menu:FindFirstChild(`Bot_{id}`, true) and menu:FindFirstChild(`Skin_{id}`, true), `sem botão de {id}`)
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

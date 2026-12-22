--!strict
-- Structure checks: every instance name the services and controllers look up must exist.
-- Catches renames in the lobby / HUD builders before anyone presses Play.

local ServerScriptService = game:GetService("ServerScriptService")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

-- Names passed to find("...") / FindFirstChild("...", true) in a script's source.
local function lookedUpNames(source: string): { string }
	local out, seen = {}, {}
	for name in source:gmatch('find%("([%w_]+)"%)') do
		if not seen[name] then
			seen[name] = true
			table.insert(out, name)
		end
	end
	for name in source:gmatch('FindFirstChild%("([%w_]+)", true%)') do
		if not seen[name] then
			seen[name] = true
			table.insert(out, name)
		end
	end
	return out
end

return function(t: any)
	t.test("HUD tem tudo que os controladores procuram", function()
		local hud = StarterGui:FindFirstChild("HUD")
		t.ok(hud, "StarterGui.HUD não existe")
		local controllers = StarterPlayer.StarterPlayerScripts.Controllers
		for _, script in controllers:GetChildren() do
			-- these bind their own ScreenGuis (Shop, Settings, Transition); checked in the next test
			local ownGui = script.Name == "ShopController" or script.Name == "SettingsController" or script.Name == "TrainController"
				or script.Name == "TouchController" -- TouchControls, checked in the next test
				or script.Name == "CombatController" or script.Name == "FlightController" -- world lookups only
				or script.Name == "MovementController" -- StarterGui.ShiftLock, checked in CombatSpec
				or script.Name == "EmoteController" or script.Name == "ShopEmotes" -- EmoteWheel and Shop, next test
			if script:IsA("ModuleScript") and not ownGui then
				for _, name in lookedUpNames(script.Source) do
					if name ~= "HUD" and name ~= "Humanoid" then
						t.ok(hud:FindFirstChild(name, true), `{script.Name} procura '{name}' que não existe no HUD`)
					end
				end
			end
		end
	end)

	t.test("loja, ajustes e transição têm tudo que os controladores procuram", function()
		local controllers = StarterPlayer.StarterPlayerScripts.Controllers
		for _, pair in { { "ShopController", "Shop", "el" }, { "SettingsController", "Settings", "sel" }, { "TouchController", "TouchControls", "find" }, { "ShopEmotes", "Shop", "part" }, { "EmoteController", "EmoteWheel", "part" } } do
			local gui = StarterGui:FindFirstChild(pair[2])
			t.ok(gui, `StarterGui.{pair[2]} não existe`)
			local src = (controllers:FindFirstChild(pair[1]) :: any).Source :: string
			local n = 0
			for name in src:gmatch(pair[3] .. '%("([%w_]+)"%)') do
				n += 1
				t.ok(gui:FindFirstChild(name, true), `{pair[1]} procura '{name}' que não existe em {pair[2]}`)
			end
			t.ok(n > (if pair[2] == "Settings" then 1 else 5), `{pair[1]}: nenhum nome encontrado`)
			for _, b in gui:GetDescendants() do
				if b:IsA("GuiButton") then
					t.ok(b.Size.X.Offset >= 44 or b.Size.X.Scale > 0, `{pair[2]}.{b.Name} estreito demais`)
					t.ok(b.Size.Y.Offset >= 44 or b.Size.Y.Scale > 0, `{pair[2]}.{b.Name} baixo demais`)
				end
			end
		end
		for _, key in { "musicVolume", "sfxVolume", "cameraShake", "sensitivity", "quality", "reduceFlashes", "touchControls", "carDetail", "carDistance" } do
			t.ok(StarterGui.Settings:FindFirstChild(`Row_{key}`, true), `ajuste {key} sem linha`)
		end
		local tr = StarterGui:FindFirstChild("Transition")
		t.ok(tr and tr:FindFirstChild("Black") and tr:FindFirstChild("Title", true) and tr:FindFirstChild("Sub", true), "Transition incompleta")
		t.ok(tr.IgnoreGuiInset and tr.DisplayOrder > StarterGui.HUD.DisplayOrder, "Transition precisa cobrir a tela toda, acima do HUD")
	end)

	t.test("botões do HUD usam Activated e têm pelo menos 44 px", function()
		local hud = StarterGui.HUD
		for _, b in hud:GetDescendants() do
			if b:IsA("GuiButton") then
				t.ok(b.Size.X.Offset >= 44 or b.Size.X.Scale > 0, `{b.Name} estreito demais`)
				t.ok(b.Size.Y.Offset >= 44 or b.Size.Y.Scale > 0, `{b.Name} baixo demais`)
			end
		end
		local src = StarterPlayer.StarterPlayerScripts.Controllers.HudController.Source
			.. StarterPlayer.StarterPlayerScripts.Controllers.SpectateController.Source
		t.ok(not src:find("TouchTap", 1, true), "use Activated, não TouchTap")
	end)

	t.test("lobby tem telão, pódios, placar, treino, loja e spawns", function()
		local lobby = Workspace:FindFirstChild("Lobby")
		t.ok(lobby, "Workspace.Lobby não existe")
		t.ok(lobby.Board:FindFirstChild("BoardGui", true), "telão sem BoardGui")
		for _, n in { "Title", "Phase", "Timer", "Status", "News" } do
			t.ok(lobby.Board:FindFirstChild("BoardGui", true):FindFirstChild(n, true), `telão sem {n}`)
		end
		t.ok(lobby.Scoreboard:FindFirstChild("ScoreGui", true), "placar sem ScoreGui")
		for _, team in { "Hero", "Variant" } do
			for i = 1, 5 do
				local podium = lobby.Podiums:FindFirstChild(`{team}{i}`)
				t.ok(podium and podium:FindFirstChild("Top") and podium:FindFirstChild("Label", true), `pódio {team}{i} incompleto`)
			end
		end
		t.ok(#lobby.Spawns:GetChildren() >= 1, "sem spawns no lobby")
		t.ok(lobby:FindFirstChild("ShopEntrance"), "sem entrada da loja")
		local dummies = lobby.Training.Dummies:GetChildren()
		t.ok(#dummies >= 1, "sem bonecos")
		for _, d in dummies do
			t.ok(d:FindFirstChildOfClass("Humanoid") and d:FindFirstChild("HP", true), `{d.Name} sem Humanoid ou HP`)
		end
	end)

	t.test("serviços e controladores carregam (require) sem erro", function()
		for _, folder in { ServerScriptService.Services, StarterPlayer.StarterPlayerScripts.Controllers } do
			for _, module in folder:GetChildren() do
				if module:IsA("ModuleScript") then
					local api = t.fresh(module)
					t.eq(type(api), "table", `{module.Name} não devolveu tabela`)
					local startedByMain = (ServerScriptService.Main :: any).Source:find(`"{module.Name}"`, 1, true) ~= nil
					local startedByClient = (StarterPlayer.StarterPlayerScripts.ClientMain :: any).Source:find(`"{module.Name}"`, 1, true) ~= nil
					if startedByMain or startedByClient then
						t.eq(type(api.start), "function", `{module.Name} sem start()`)
					end
				end
			end
		end
	end)

	t.test("spawns da partida existem para os dois times", function()
		local spawns = Workspace:FindFirstChild("MatchSpawns")
		t.ok(spawns, "Workspace.MatchSpawns não existe")
		t.ok(#spawns.Hero:GetChildren() >= 5, "spawns de herói")
		t.ok(#spawns.Variant:GetChildren() >= 5, "spawns de variante")
	end)

	t.test("nenhum script usa API proibida", function()
		local banned = { "wait(", "spawn(", "delay(", "LoadLibrary", "TouchTap", "PathfindingService" }
		for _, root in { ServerScriptService, StarterPlayer, game:GetService("ReplicatedStorage") } do
			for _, s in root:GetDescendants() do
				if s:IsA("LuaSourceContainer") then
					local src = (s :: any).Source :: string
					-- strip "task." calls so task.wait / task.spawn / task.delay are allowed
					local stripped = src:gsub("task%.%a+%(", "task.X(")
					for _, word in banned do
						local i = stripped:find(word, 1, true)
						if i then
							local before = stripped:sub(math.max(1, i - 1), i - 1)
							t.ok(before:match("[%w_%.:]"), `{s:GetFullName()} usa {word}`)
						end
					end
				end
			end
		end
	end)
end

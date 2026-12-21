--!strict
-- Match endings (three ways), deaths, lives, respawn spot and players leaving mid-match.
-- Simulates a roster with the same pure functions MatchService uses.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

return function(t: any)
	local MatchRules = t.fresh(ServerScriptService.Rules.MatchRules)
	local MatchConfig = t.fresh(ReplicatedStorage.Shared.Config.MatchConfig)
	local EconomyConfig = t.fresh(ReplicatedStorage.Shared.Config.EconomyConfig)

	local function roster(perTeam: number)
		local r = {}
		for i = 1, perTeam do
			r[`H{i}`] = { team = "Hero", lives = MatchConfig.HeroLives, alive = true, eliminated = false, left = false }
			r[`V{i}`] = { team = "Variant", lives = 0, alive = true, eliminated = false, left = false }
		end
		return r
	end

	local function evaluate(r, timeLeft: number)
		local heroes, variants = MatchRules.countTeams(r)
		return MatchRules.evaluate({ variantsAlive = variants, heroesRemaining = heroes, timeLeft = timeLeft })
	end

	t.test("fim 1: todas as variantes eliminadas -> heróis vencem na hora", function()
		local r = roster(5)
		for i = 1, 4 do
			t.eq(MatchRules.applyDeath(r[`V{i}`]), "Eliminated", "variante não volta")
			t.eq(evaluate(r, 300), nil, "ainda tem variante")
		end
		MatchRules.applyDeath(r.V5)
		local winner, reason = evaluate(r, 300)
		t.eq(winner, "Hero", "vencedor")
		t.eq(reason, "AllVariantsDown", "motivo")
	end)

	t.test("fim 2: heróis sem vidas -> variantes vencem", function()
		local r = roster(2)
		for _, id in { "H1", "H2" } do
			for life = MatchConfig.HeroLives, 1, -1 do
				local outcome = MatchRules.applyDeath(r[id])
				if life > 1 then
					t.eq(outcome, "Respawn", "herói com vida volta")
					t.eq(r[id].lives, life - 1, "vidas")
					t.eq(evaluate(r, 100), nil, "herói esperando volta ainda conta")
					r[id].alive = true -- respawned
				else
					t.eq(outcome, "Eliminated", "última vida")
				end
			end
		end
		local winner, reason = evaluate(r, 100)
		t.eq(winner, "Variant", "vencedor")
		t.eq(reason, "AllHeroesOut", "motivo")
	end)

	t.test("fim 3: tempo acaba com variante viva -> variantes vencem", function()
		local r = roster(3)
		MatchRules.applyDeath(r.V1)
		MatchRules.applyDeath(r.V2)
		t.eq(evaluate(r, 0.5), nil, "ainda há tempo")
		local winner, reason = evaluate(r, 0)
		t.eq(winner, "Variant", "vencedor")
		t.eq(reason, "TimeUp", "motivo")
	end)

	t.test("saída no meio: variante que sai conta como eliminada", function()
		local r = roster(2)
		MatchRules.applyDeath(r.V1)
		MatchRules.applyLeave(r.V2)
		local winner = evaluate(r, 200)
		t.eq(winner, "Hero", "última variante saiu")
	end)

	t.test("saída no meio: heróis que saem contam como eliminados", function()
		local r = roster(2)
		MatchRules.applyLeave(r.H1)
		t.eq(evaluate(r, 200), nil, "um herói ainda joga")
		MatchRules.applyLeave(r.H2)
		t.eq(evaluate(r, 200), "Variant", "todos os heróis saíram")
	end)

	t.test("morte depois de sair ou já eliminado é ignorada", function()
		local r = roster(1)
		MatchRules.applyLeave(r.H1)
		t.eq(MatchRules.applyDeath(r.H1), "Ignored", "saiu")
		MatchRules.applyDeath(r.V1)
		t.eq(MatchRules.applyDeath(r.V1), "Ignored", "já eliminado")
	end)

	t.test("herói volta no ponto mais longe das variantes", function()
		local spawns = { Vector3.new(0, 0, 0), Vector3.new(500, 0, 0), Vector3.new(-500, 0, 0) }
		local threats = { Vector3.new(-480, 0, 0), Vector3.new(10, 0, 0) }
		t.eq(MatchRules.pickSafeSpawn(spawns, threats, Random.new(1)), 2, "ponto seguro")
	end)

	t.test("crédito de eliminação e assistência", function()
		local killer, assists = MatchRules.creditKill({ A = 100, B = 105, C = 80 }, "V", 108, MatchConfig.AssistWindowSeconds)
		t.eq(killer, "B", "último a bater")
		t.eq(#assists, 1, "assistências na janela")
		t.eq(assists[1], "A", "assistente")
	end)

	t.test("recompensa de fim de partida", function()
		local win = MatchRules.endRewards(EconomyConfig.Rewards, "Hero", "Hero")
		local lose = MatchRules.endRewards(EconomyConfig.Rewards, "Variant", "Hero")
		t.eq(win, 200, "participar + vencer")
		t.eq(lose, 50, "só participar")
	end)
end

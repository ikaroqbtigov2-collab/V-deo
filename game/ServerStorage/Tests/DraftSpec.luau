--!strict
-- Team draft with 4, 6, 8 and 10 players, start rules and variant picks without repeats.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

return function(t: any)
	local Rules = ServerScriptService.Rules
	local TeamDraft = t.fresh(Rules.TeamDraft)
	local VariantPicker = t.fresh(Rules.VariantPicker)
	local MatchRules = t.fresh(Rules.MatchRules)
	local MatchConfig = t.fresh(ReplicatedStorage.Shared.Config.MatchConfig)
	local VariantData = t.fresh(ReplicatedStorage.Shared.Config.VariantData)

	local variantIds = {}
	for id in VariantData do
		table.insert(variantIds, id)
	end
	table.sort(variantIds)

	local function players(n: number)
		local out = {}
		for i = 1, n do
			out[i] = `P{i}`
		end
		return out
	end

	t.test("canStart: cheio espera 30 s, incompleto espera 60 s, mínimo 2", function()
		local s, per = MatchRules.canStart(10, 29, MatchConfig)
		t.eq(s, false, "10 jogadores com 29 s")
		s, per = MatchRules.canStart(10, 30, MatchConfig)
		t.ok(s and per == 5, "10 jogadores com 30 s")
		s = MatchRules.canStart(8, 45, MatchConfig)
		t.eq(s, false, "8 jogadores antes de 60 s")
		for _, case in { { 2, 1 }, { 3, 1 }, { 4, 2 }, { 5, 2 }, { 6, 3 }, { 7, 3 }, { 8, 4 }, { 9, 4 }, { 10, 5 } } do
			s, per = MatchRules.canStart(case[1], 60, MatchConfig)
			t.ok(s, `{case[1]} jogadores com 60 s deveria começar`)
			t.eq(per, case[2], `{case[1]} jogadores -> por time`)
		end
		s = MatchRules.canStart(1, 600, MatchConfig)
		t.eq(s, false, "1 jogador nunca começa")
		t.eq(MatchConfig.MinPlayers, 2, "mínimo de 2 jogadores")
	end)

	for _, n in { 2, 4, 6, 8, 10 } do
		t.test(`sorteio com {n} jogadores: metade e metade, sem repetir ninguém`, function()
			local _, per = MatchRules.canStart(n, 60, MatchConfig)
			for seed = 1, 200 do
				local rng = Random.new(seed)
				local ids = players(n)
				local chosen = TeamDraft.selectParticipants(ids, per * 2, rng)
				t.eq(#chosen, n, "todos entram")
				local candidates = {}
				for _, id in chosen do
					table.insert(candidates, { id = id, wasVariant = false })
				end
				local v, h = TeamDraft.draft(candidates, per, MatchConfig.RepeatVariantWeight, rng)
				t.eq(#v, per, "variantes")
				t.eq(#h, per, "heróis")
				local seen = {}
				for _, id in v do
					t.ok(not seen[id], "repetido")
					seen[id] = true
				end
				for _, id in h do
					t.ok(not seen[id], "jogador nos dois times")
					seen[id] = true
				end
				local picks = VariantPicker.pick(variantIds, #v, rng)
				t.eq(#picks, per, "variantes sorteadas")
				local used = {}
				for _, id in picks do
					t.ok(VariantData[id] ~= nil, `variante inexistente {id}`)
					used[id] = (used[id] or 0) + 1
					t.ok(used[id] <= math.ceil(per / #variantIds), `variante repetida {id} antes de todas saírem`)
				end
			end
		end)
	end

	t.test("número ímpar (7): 6 jogam, 1 fica de fora", function()
		local _, per = MatchRules.canStart(7, 60, MatchConfig)
		local chosen = TeamDraft.selectParticipants(players(7), per * 2, Random.new(3))
		t.eq(#chosen, 6, "participantes")
	end)

	t.test("quem foi variante tem menos chance de repetir", function()
		local rng = Random.new(99)
		local repeats, fresh, trials = 0, 0, 4000
		for _ = 1, trials do
			local candidates = {}
			for i = 1, 10 do
				-- P1..P5 were variants last match
				table.insert(candidates, { id = i, wasVariant = i <= 5 })
			end
			local v = TeamDraft.draft(candidates, 5, MatchConfig.RepeatVariantWeight, rng)
			for _, id in v do
				if id <= 5 then
					repeats += 1
				else
					fresh += 1
				end
			end
		end
		local repeatRate = repeats / (trials * 5)
		t.ok(repeatRate < 0.4, `taxa de repetição alta demais: {repeatRate}`)
		t.ok(repeatRate > 0.1, `taxa de repetição baixa demais: {repeatRate}`)
	end)

	t.test("roleta termina no resultado", function()
		local reel = VariantPicker.rouletteReel(variantIds, "Comet", 14, Random.new(1))
		t.eq(#reel, 14, "tamanho")
		t.eq(reel[14], "Comet", "último")
	end)
end

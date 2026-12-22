--!strict
-- Pure city rules: regions, traffic timelines (never inside lots, stop at red, spacing),
-- sidewalk graph, news wording / throttle / reveal, time-of-day draw.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

return function(t: any)
	local City = ReplicatedStorage.Shared.City
	local CityLayout = t.fresh(City.CityLayout)
	local TrafficRules = t.fresh(City.TrafficRules)
	local NewsRules = t.fresh(City.NewsRules)

	t.test("as 11 áreas existem e o cemitério é um quarteirão só", function()
		local count: { [string]: number } = {}
		for _, b in CityLayout.blocks() do
			t.ok(CityLayout.Regions[b.region], `região sem definição: {b.region}`)
			count[b.region] = (count[b.region] or 0) + 1
		end
		for _, id in CityLayout.RegionOrder do
			t.ok((count[id] or 0) >= 1, `região sem quarteirão: {id}`)
		end
		t.eq(count.Cemiterio, 1, "cemitério")
		t.eq(#CityLayout.blocks(), 121, "11 x 11 quarteirões")
	end)

	t.test("rotas dos carros nunca entram em lotes e ficam na rua", function()
		local bad = 0
		for _, tl in TrafficRules.allTimelines() do
			local u = 0
			while u < tl.period do
				local p = TrafficRules.sample(tl, u)
				if CityLayout.inLot(p) or not CityLayout.onStreet(p) then
					bad += 1
				end
				u += 0.5
			end
		end
		t.eq(bad, 0, "pontos de rota fora da rua")
	end)

	t.test("cada volta dura um número inteiro de ciclos de semáforo", function()
		for _, tl in TrafficRules.allTimelines() do
			t.eq(tl.period % TrafficRules.CYCLE, 0, tl.route)
			t.ok(#tl.keys >= 8, `{tl.route} com poucos pontos`)
		end
	end)

	t.test("carros só entram no cruzamento sem sinal vermelho", function()
		local half = CityLayout.STREET / 2
		local function inBox(p: Vector3): boolean
			local kx = math.floor(p.X / CityLayout.BLOCK)
			local kz = math.floor(p.Z / CityLayout.BLOCK)
			local x = CityLayout.streetCoord(kx)
			local z = CityLayout.streetCoord(kz)
			return math.abs(p.X - x) < half and math.abs(p.Z - z) < half
		end
		local violations = 0
		for _, tl in TrafficRules.allTimelines() do
			local prevInside = true
			local u = 0
			while u < tl.period do
				local p, dir = TrafficRules.sample(tl, u)
				local inside = inBox(p)
				if inside and not prevInside then
					local axis = if math.abs(dir.X) > math.abs(dir.Z) then "EW" else "NS"
					if TrafficRules.light(axis, u) == "Red" then
						violations += 1
					end
				end
				prevInside = inside
				u += 0.1
			end
		end
		t.eq(violations, 0, "entradas no vermelho")
	end)

	t.test("carros da mesma rota não se sobrepõem", function()
		local timelines = TrafficRules.allTimelines()
		local list = TrafficRules.vehicles(timelines)
		local byRoute: { [number]: { any } } = {}
		for _, v in list do
			byRoute[v.route] = byRoute[v.route] or {}
			table.insert(byRoute[v.route], v)
		end
		local worst = math.huge
		for r, vs in byRoute do
			local period = timelines[r].period
			local now = 0
			while now < period do
				for a = 1, #vs do
					for b = a + 1, #vs do
						local pa = TrafficRules.vehicleAt(vs[a], timelines, now)
						local pb = TrafficRules.vehicleAt(vs[b], timelines, now)
						worst = math.min(worst, (pa - pb).Magnitude)
					end
				end
				now += 1
			end
		end
		t.ok(worst > 12, `menor distância {worst}`)
	end)

	t.test("calçadas e faixas: nós fora dos lotes, travessias sobre a rua", function()
		local nodes, edges = CityLayout.pedGraph()
		for _, n in nodes do
			t.ok(not CityLayout.inLot(n.pos), `nó {n.id} dentro de lote`)
		end
		for _, e in edges do
			local mid = (nodes[e.a].pos + nodes[e.b].pos) / 2
			if e.crosswalk then
				t.ok(CityLayout.onStreet(mid), "faixa fora da rua")
				t.ok(e.axis == "NS" or e.axis == "EW", "faixa sem eixo")
			else
				t.ok(not CityLayout.onStreet(mid) and not CityLayout.inLot(mid), "calçada em lugar errado")
			end
		end
	end)

	t.test("notícia nomeia a região, não o lugar exato", function()
		local text = NewsRules.message("Destruction", "Centro", "um prédio comercial")
		t.eq(text, "Centro: variante destruindo um prédio comercial.", "texto")
		t.eq(NewsRules.message("Reveal", "Porto"), "Porto: variante avistada.", "revelação")
		for id in CityLayout.Regions do
			t.ok(NewsRules.At[id], `região sem nome na notícia: {id}`)
			t.ok(NewsRules.Place[id], `região sem nome curto: {id}`)
			t.ok(not string.find(NewsRules.message("Danger", id), "!", 1, true), "notícia sem grito")
		end
	end)

	t.test("intervalo mínimo de 12 s e prioridade na fila", function()
		local feed = NewsRules.newFeed(12, 10)
		local a = NewsRules.offer(feed, { kind = "Destruction", region = "Centro", text = "a", at = 0 }, 0)
		t.ok(a, "primeira sai na hora")
		t.eq(NewsRules.offer(feed, { kind = "Destruction", region = "Porto", text = "b", at = 3 }, 3), nil, "segunda espera")
		NewsRules.offer(feed, { kind = "Danger", region = "Casas", text = "c", at = 5 }, 5)
		t.eq(NewsRules.flush(feed, 8), nil, "antes de 12 s nada")
		local out = NewsRules.flush(feed, 12)
		t.ok(out and out.kind == "Danger", "perigo tem prioridade")
		t.eq(NewsRules.flush(feed, 20), nil, "ainda dentro do intervalo")
		t.eq(NewsRules.flush(feed, 30), nil, "item velho descartado")
	end)

	t.test("variante parada por 45 s tem a região revelada", function()
		local s = NewsRules.newStill()
		local p = Vector3.new(10, 0, 10)
		t.eq(NewsRules.updateStill(s, p, 0, 30, 45), false, "início")
		t.eq(NewsRules.updateStill(s, p + Vector3.new(5, 0, 0), 30, 30, 45), false, "mexeu pouco")
		t.eq(NewsRules.updateStill(s, p, 45, 30, 45), true, "45 s parada")
		t.eq(NewsRules.updateStill(s, p, 50, 30, 45), false, "reinicia")
		t.eq(NewsRules.updateStill(s, p + Vector3.new(40, 0, 0), 95, 30, 45), false, "andou: zera")
	end)

	t.test("sorteio de horário dá dia, fim de tarde e noite", function()
		local LightingService = t.fresh(ServerScriptService.Services.LightingService)
		local seen: { [string]: number } = {}
		local r = Random.new(7)
		for _ = 1, 300 do
			local name = LightingService.draw(r)
			seen[name] = (seen[name] or 0) + 1
		end
		t.ok((seen.Day or 0) > 0 and (seen.Sunset or 0) > 0 and (seen.Night or 0) > 0, "os três aparecem")
	end)
end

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

	t.test("motorista puxado: sai do banco com o ladrão e corre para a calçada sem salto", function()
		local PedRules = t.fresh(City.PedRules)
		local DrivePose = require(ReplicatedStorage.Shared.Combat.DrivePose) :: any
		local n = 0
		for _, tl in TrafficRules.allTimelines() do
			n += 1
			if n % 40 ~= 1 then
				continue
			end
			local pos, dir = TrafficRules.sample(tl, 7)
			local car = CFrame.lookAt(pos, pos + dir)
			local ex = PedRules.driver({ model = 1, paint = 1 } :: any, car, -1, 100, true)
			local was = nil
			local modes = {}
			for i = 0, 60 * 6 do
				local at, look, mode = PedRules.extraWhere(ex, 100 + i / 60)
				if mode == "gone" then
					break
				end
				modes[mode] = true
				t.ok(look.Magnitude > 0.9 and at == at, "olhando para algum lugar")
				t.ok(was == nil or (at - was).Magnitude < 1.2, `carro {n} quadro {i} ({mode}): {was and (at - was).Magnitude}`)
				was = at
			end
			t.ok(modes.pull and modes.run, "puxado e depois corre")
			local seat = (car * DrivePose.SEAT * DrivePose.pulled(0).T).Position
			local first = PedRules.extraWhere(ex, 100)
			t.ok(((first - seat) * Vector3.new(1, 0, 1)).Magnitude < 0.05, "começa no banco")
		end
		t.ok(n > 0, "havia carros")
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

	t.test("rotas não dividem faixa parada: veículos de rotas diferentes quase nunca se atravessam", function()
		local VehicleKit = t.fresh(City.VehicleKit)
		local timelines = TrafficRules.allTimelines()
		local list = TrafficRules.vehicles(timelines)
		local hits = 0
		for now = 0, 600, 2 do
			local at: { { any } } = {}
			for i, v in list do
				local pos, dir = TrafficRules.vehicleAt(v, timelines, now)
				local size = VehicleKit.Specs[v.kind].size
				at[i] = { pos, if math.abs(dir.X) > 0.5 then Vector3.new(size.Z, 0, size.X) else size }
			end
			for a = 1, #list do
				for b = a + 1, #list do
					local d, room = at[a][1] - at[b][1], (at[a][2] + at[b][2]) / 2
					if math.abs(d.X) < room.X and math.abs(d.Z) < room.Z then
						hits += 1
					end
				end
			end
		end
		t.ok(hits <= 4, `{hits} atravessamentos em 300 olhadas`)
	end)

	t.test("van, caminhão e ônibus no trânsito, e as curvas são feitas sem salto", function()
		local timelines = TrafficRules.allTimelines()
		local count: { [string]: number } = {}
		for _, v in TrafficRules.vehicles(timelines) do
			count[v.kind] = (count[v.kind] or 0) + 1
			local lastPos: Vector3?, lastDir: Vector3? = nil, nil
			for now = 0, math.min(timelines[v.route].period, 200), 0.1 do
				local pos, dir = TrafficRules.place(v, timelines, now)
				local lane = TrafficRules.vehicleAt(v, timelines, now)
				t.ok((pos - lane).Magnitude < 9, "longe da faixa")
				if lastPos and lastDir then
					t.ok((pos - lastPos).Magnitude < 5.5, `{v.kind} pulou`)
					t.ok(dir:Dot(lastDir) > 0.5, `{v.kind} virou de uma vez`)
				end
				lastPos, lastDir = pos, dir
			end
		end
		for _, kind in { "car", "taxi", "van", "truck", "bus" } do
			t.ok((count[kind] or 0) >= 3, `poucos: {kind}`)
		end
	end)

	t.test("pontos de ônibus: de frente para a rua, na calçada do lado em que o ônibus passa", function()
		local timelines = TrafficRules.allTimelines()
		local stops = TrafficRules.busStops()
		t.eq(#stops, TrafficRules.BUS_STOPS, "quantos")
		local waits = 0
		for i, s in stops do
			local front = (CFrame.Angles(0, math.rad(s.yaw), 0)).LookVector
			t.ok(not CityLayout.onStreet(s.pos) and CityLayout.onStreet(s.pos + front * 5), `ponto {i} de costas para a rua`)
			local beside = false
			for _, v in TrafficRules.vehicles(timelines) do
				if v.kind == "bus" then
					local tl = timelines[v.route]
					for u = 0, tl.period, 0.2 do
						local pos, dir = TrafficRules.sample(tl, u)
						local d = pos - s.pos
						-- the next lane, with the stop on the right: where the doors are
						if math.abs(d:Dot(front) - 8.8) < 0.5 and math.abs(d:Dot(dir)) < 8 and dir:Cross(Vector3.yAxis):Dot(front) < -0.9 then
							beside = true
						end
					end
					local rest = tl.keys[#tl.keys].pos - s.pos
					if Vector3.new(rest.X, 0, rest.Z).Magnitude < 14 then
						waits += 1
					end
				end
			end
			t.ok(beside, `ponto {i}: nenhum ônibus passa do lado dele`)
		end
		t.ok(waits >= 4, "um ponto onde cada rota espera")
	end)

	t.test("pedestres passam por trás do ponto de ônibus, sem encostar no vidro nem pular", function()
		local PedRules = t.fresh(City.PedRules)
		local passed = 0
		for _, stop in TrafficRules.busStops() do
			local frame = CFrame.new(stop.pos) * CFrame.Angles(0, math.rad(stop.yaw), 0)
			for _, id in PedRules.ids(stop.pos, 10) do
				local r = PedRules.route(id)
				local last: Vector3? = nil
				for s = 0, r.length, 0.5 do
					local pos = PedRules.place(r, s, 1)
					local at = frame:PointToObjectSpace(pos)
					if math.abs(at.X) < 5.5 and math.abs(at.Z) < 6 then
						passed += 1
						t.ok(at.Z > 2.6, `pedestre a {at.Z} do meio do ponto`)
						t.ok(CityLayout.inLot(pos) == false, "dentro do lote")
					end
					if last and math.abs(at.X) < 20 and math.abs(at.Z) < 8 then
						t.ok((pos - last).Magnitude < 1.2, "pulo")
					end
					last = pos
				end
			end
		end
		t.ok(passed > 50, "alguém passa por eles")
	end)

	t.test("passageiros do ônibus: número aleatório, igual em todas as máquinas, cada um no seu lugar", function()
		local Riders = t.fresh(City.Riders)
		local seen: { [number]: boolean } = {}
		for lap = 0, 200 do
			local n = Riders.count("BigRing_0", lap)
			t.ok(n >= 0 and n <= Riders.MOST, "fora do limite")
			seen[n] = true
			local people = Riders.inside("bus", "BigRing_0", lap)
			t.eq(#people, n + 1, "passageiros e motorista")
			t.eq(Riders.count("BigRing_0", lap), n, "sempre o mesmo na mesma volta")
			for a = 1, #people do
				t.eq(#people[a].frames, 6, "seis partes")
				for b = a + 1, #people do
					t.ok((people[a].at.Position - people[b].at.Position).Magnitude > 1.4, "dois no mesmo lugar")
				end
			end
		end
		local kinds = 0
		for _ in seen do
			kinds += 1
		end
		t.ok(kinds > 15, `só {kinds} lotações diferentes`)
		t.ok(seen[0] and seen[Riders.MOST], "vazio e lotado também acontecem")
		t.eq(#Riders.inside("van", "x", 0), 1, "motorista da van")
		t.eq(#Riders.inside("truck", "x", 0), 1, "motorista do caminhão")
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

	t.test("carros parados: no meio-fio, vazios, fora da faixa do trânsito e das esquinas", function()
		local parked = TrafficRules.parked()
		t.ok(#parked > 300, `{#parked} parados`)
		local centre = 0
		local ids: { [string]: boolean } = {}
		local cells: { [string]: { any } } = {}
		local function cell(p: Vector3, dx: number, dz: number): string
			return `{math.floor(p.X / 24) + dx},{math.floor(p.Z / 24) + dz}`
		end
		for _, v in parked do
			t.ok(not ids[v.id], "id repetido")
			ids[v.id] = true
			t.ok(not TrafficRules.driven(v), "vazio")
			local pos, dir = TrafficRules.vehicleAt(v, {}, 123)
			t.ok(CityLayout.onStreet(pos + dir * 7) and CityLayout.onStreet(pos - dir * 7) and not CityLayout.inLot(pos), `{v.id} fora da rua`)
			local i, j = CityLayout.blockAt(pos)
			local c = CityLayout.blockCenter(i, j)
			t.ok(math.min(math.abs(pos.X - c.X), math.abs(pos.Z - c.Z)) < 80, "longe das faixas de pedestre")
			centre += if pos.Magnitude < 450 then 1 else 0
			local k = cell(pos, 0, 0)
			cells[k] = cells[k] or {}
			table.insert(cells[k], v)
		end
		t.ok(centre >= 20, `{centre} perto da praça`)
		for _, tl in TrafficRules.allTimelines() do
			local u = 0
			while u < tl.period do
				local p = TrafficRules.sample(tl, u)
				for dx = -1, 1 do
					for dz = -1, 1 do
						for _, v in cells[cell(p, dx, dz)] or {} do
							local d = v.spot.pos - p
							local side = math.abs(d:Dot(Vector3.new(-v.spot.dir.Z, 0, v.spot.dir.X)))
							t.ok(math.abs(d:Dot(v.spot.dir)) > 14 or side > 7.5, `{v.id} no caminho da rota {tl.route}`)
						end
					end
				end
				u += 1
			end
		end
		local again = TrafficRules.parked()
		t.eq(#again, #parked, "iguais em toda máquina")
		t.eq(again[9].spot.pos, parked[9].spot.pos, "no mesmo lugar")
	end)

	t.test("golpes que derrubam pedestres: onde e quando pegam", function()
		local PedHits = t.fresh(City.PedHits)
		local swing = PedHits.zone("Swing", { step = 1 })
		t.ok(swing and swing.offset.Z < -2 and swing.radius > 3, "soco pega na frente")
		local area = PedHits.zone("Ability", { id = "Stomp", slot = "R", kind = "area", radius = 14, windup = 0.3 })
		t.ok(area and area.burst and area.radius > 14 and area.after == 0.3, "pisão pega em volta, na hora do golpe")
		local slam = PedHits.zone("VariantFx", { name = "Slam", pos = Vector3.zero, scale = 1.5 })
		t.ok(slam and slam.burst and slam.radius > 12 and slam.at == Vector3.zero, "golpe no chão pega em volta de onde caiu")
		t.eq(PedHits.zone("VariantFx", { name = "Dash", pos = Vector3.zero }), nil, "só passar não")
		local dash = PedHits.zone("Ability", { id = "Charge", slot = "Q", kind = "dash", duration = 0.42 })
		t.ok(dash and dash.seconds == 0.42, "investida leva quem está no caminho")
		t.eq(PedHits.zone("Ability", { id = "Beam", slot = "Q", kind = "projectile" }), nil, "o tiro só pega onde chega")
		t.ok(PedHits.zone("Impact", { pos = Vector3.zero, size = 10 }).radius > 10, "e aí pega")
		t.eq(PedHits.zone("Dash", {}), nil, "esquiva não")
		t.eq(PedHits.zone("Impact", nil), nil, "evento estranho")
		t.eq(PedHits.ram(Vector3.new(30, 0, 0), false, false), 0, "correr não derruba")
		t.ok(PedHits.ram(Vector3.new(80, 0, 0), true, false) > 0 and PedHits.ram(Vector3.new(30, 0, 0), false, true) > 0, "voo rasante e carro sim")
		t.eq(PedHits.push(Vector3.new(5, 3, 0), Vector3.zero, Vector3.new(0, 0, -1), true), Vector3.xAxis, "explosão joga para fora")
	end)

	t.test("pedestre: dez pessoas, leves de longe, inteiras de perto", function()
		local PedKit = t.fresh(City.PedKit)
		for model = 1, 10 do
			local near, far = PedKit.build({ model = model, paint = 1 }, "near"), PedKit.build({ model = model, paint = 2 }, "far")
			t.ok(#near.parts >= 60 and #near.parts <= 80, `{model}: {#near.parts} peças de perto`)
			t.ok(#far.parts >= 12 and #far.parts <= 20, `{model}: {#far.parts} de longe`)
			t.ok(#near.roots == 6 and #far.roots == 6, "um corpo de seis blocos")
			for _, p in near.parts do
				t.ok(not p.CanCollide and not p.CanQuery and not p.CanTouch, "não atrapalha ninguém")
			end
			near.model:Destroy()
			far.model:Destroy()
		end
		local driver = PedKit.build({ model = 4, paint = 3 }, "near", true)
		t.ok(driver.roots[5] == nil and driver.roots[1] ~= nil, "motorista sem as pernas")
		driver.model:Destroy()
	end)

	t.test("pedestre: o pé que apoia não escorrega e a sola não afunda", function()
		local PedKit = t.fresh(City.PedKit)
		for _, kind in { "walk", "run", "text" } do
			local held: Vector3? = nil
			for i = 0, 51 do
				local studs = (i + 0.5) / 52 * (if kind == "run" then 16 * 0.52 else 5.2 * 0.86)
				local leg = PedKit.step(kind, studs)[5]
				local sole = leg * Vector3.new(0, -1, 0)
				t.ok(sole.Y > -PedKit.FEET - 0.05, `{kind} afunda {sole.Y}`)
				local at = Vector3.new(sole.X, 0, sole.Z - studs) -- on the ground, while the body goes on
				if i / 52 < 0.3 and held then
					t.ok((at - held).Magnitude < 0.35, `{kind} escorrega {(at - held).Magnitude}`)
				end
				held = at
			end
		end
	end)

	t.test("pedestre: sentado ao volante, atirado e caído", function()
		local PedKit = t.fresh(City.PedKit)
		local DrivePose = t.fresh(ReplicatedStorage.Shared.Combat.DrivePose)
		local seat: { CFrame } = {}
		PedKit.fromPose(DrivePose.SEAT, DrivePose.seated({}), seat)
		t.ok(seat[2].Y > seat[1].Y + 1 and seat[2].Y < 2.7, `cabeça embaixo do teto: {seat[2].Y}`)
		t.ok(seat[1].X < -0.8, "no banco da esquerda")
		t.ok(PedKit.hit(0, 1, 0)[1].Position.Magnitude < 0.1, "começa de pé")
		local last, out = 0, PedKit.hit(0, 1, 0)
		for i = 1, 60 do
			out = PedKit.hit(i / 30, 1, 0)
			t.ok(out[1].Z >= last - 1e-3, "sempre para trás")
			t.ok(out[1].Y >= 0.5 - PedKit.FEET, "acima do chão")
			last = out[1].Z
		end
		t.ok(math.abs(out[1].Y + PedKit.FEET - 0.56) < 0.01 and out[1].UpVector.Y < 0.1, "termina deitado")
		t.ok(last > 15 and last < 26, `a {last} studs`)
		t.ok(math.abs(PedKit.hit(2, 0, 0)[1].Z) < 0.01, "encostado na parede não atravessa")
		local air = PedKit.air(80)
		t.ok(air > 1.5 and air < 2.2, `do telhado cai por {air} s`)
		t.ok(PedKit.hit(air * 0.5, 1, 80)[1].Y < 0 and PedKit.hit(air * 0.9, 1, 80)[1].Y > -80, "ainda no ar")
		t.ok(math.abs(PedKit.hit(air + 1, 1, 80)[1].Y - (0.56 - 80 - PedKit.FEET)) < 0.01, "até a rua")
		local a, b = PedKit.lookOf("Houses_3"), PedKit.lookOf("Houses_3")
		t.ok(a.model == b.model and a.paint == b.paint, "o mesmo motorista sempre")
	end)

	t.test("pedestres: os mesmos em toda máquina, na calçada, e só atravessam no vermelho", function()
		local PedRules, Other = t.fresh(City.PedRules), t.fresh(City.PedRules)
		local looks: { [number]: boolean } = {}
		local crossed, bad = 0, 0
		for n = 1, 28 do
			local id = PedRules.idOf(1, -2, n)
			local r = PedRules.route(id)
			looks[r.look.model] = true
			local before: Vector3? = nil
			for i = 0, 1200 do
				local now = 50000 + i * 0.25
				local pos, _, mode = PedRules.where(id, nil, now)
				if i % 60 == 0 then
					local same = Other.where(id, nil, now)
					t.ok((same - pos).Magnitude < 1e-6, "outra máquina vê no mesmo lugar")
				end
				if before then
					t.ok((pos - before).Magnitude < 7 * 0.25 + 0.8, `{n} pula {(pos - before).Magnitude}`)
				end
				before = pos
				t.ok(not CityLayout.inLot(pos), "fora dos lotes")
				local i2, j2 = CityLayout.blockAt(pos)
				local c = CityLayout.blockCenter(i2, j2)
				local dx, dz = math.abs(pos.X - c.X), math.abs(pos.Z - c.Z)
				if math.max(dx, dz) > 113 then -- on the carriageway
					crossed += 1
					local axis = if dx > dz then "NS" else "EW"
					bad += if TrafficRules.light(axis, now) ~= "Red" then 1 else 0
					t.ok(mode == "walk", "ninguém para no meio da rua")
				end
			end
		end
		t.ok(crossed > 50, `{crossed} travessias`)
		t.eq(bad, 0, "travessia com o sinal aberto")
		local kinds = 0
		for _ in looks do
			kinds += 1
		end
		t.ok(kinds >= 6, `{kinds} tipos de pessoa no quarteirão`)
	end)

	t.test("pedestres: quem se assusta corre para um esconderijo da calçada, sem pular, e volta ao passeio", function()
		local PedRules, PedPaths = t.fresh(City.PedRules), t.fresh(City.PedPaths)
		local PedMind = t.fresh(ServerScriptService.Rules.PedMind)
		local hid, watched, back = 0, 0, 0
		for n = 1, 28 do
			local id = PedRules.idOf(0, 0, n)
			local now = 70000 + n * 9
			local at = PedRules.where(id, nil, now)
			local danger: Vector3? = at + Vector3.new(26, 0, 14)
			local states: { [number]: any } = {}
			local world: any = {
				now = now, states = states, rng = Random.new(n),
				danger = function(pos: Vector3, within: number): Vector3?
					return if danger and ((danger - pos) * Vector3.new(1, 0, 1)).Magnitude < within then danger else nil
				end,
				covers = function()
					return { { key = "banca", at = CFrame.new(PedPaths.onto(at + Vector3.new(-20, 0, -20))), size = Vector3.new(6, 8, 4), good = 1 } }
				end,
				hiding = function()
					return 0
				end,
				resting = function()
					return false
				end,
			}
			local mind = PedMind.new(id, now)
			states[id] = PedMind.scare(mind, world, danger, false)
			local st = states[id]
			t.ok(st ~= nil and st.kind == "plan", "reage")
			t.eq(PedMind.scare(mind, world, danger, false), nil, "já está fugindo")
			PedRules.unpack(PedRules.pack({ { id = id, st = st } }), function(id2, st2)
				t.ok(id2 == id and #st2.steps == #st.steps and math.abs(st2.shift - st.shift) < 1e-6 and st2.stay == st.stay, "chega igual do outro lado")
				local a, b = PedRules.where(id, st, now + 2), PedRules.where(id, st2, now + 2)
				t.ok((a - b).Magnitude < 0.01, "no mesmo lugar para todos")
			end)
			local before, done = at, false
			for i = 1, 1500 do
				world.now = now + i / 15
				if i == 300 then
					danger = nil
				end
				if i % 8 == 0 and not done then
					local new, over = PedMind.think(mind, world)
					states[id] = new or states[id]
					done = over
				end
				local pos, _, mode = PedRules.where(id, states[id], world.now)
				t.ok((pos - before).Magnitude < 17 / 15 * 1.2 + 0.4, `{n} pula {(pos - before).Magnitude} em {mode}`)
				t.ok(not CityLayout.inLot(pos), "não entra no prédio")
				before = pos
				if i == 299 then
					hid += if mode == "hide" then 1 else 0
					watched += if mode ~= "hide" and mode ~= "cower" then 1 else 0
				end
			end
			back += if done and PedRules.free(states[id], world.now) then 1 else 0
		end
		t.ok(hid >= 12, `{hid} escondidos`)
		t.ok(back >= 24, `{back} de 28 voltaram ao passeio`)
	end)

	t.test("pedestres: um golpe quebra ossos, dois matam; perna quebrada não anda; curado levanta", function()
		local PedRules = t.fresh(City.PedRules)
		local PedMind = t.fresh(ServerScriptService.Rules.PedMind)
		local PedKit = t.fresh(City.PedKit)
		local alive, limps, walks, second = 0, 0, 0, 0
		for n = 1, 60 do
			local id = PedRules.idOf(n % 3, 1, n % 28 + 1)
			local states: { [number]: any } = {}
			local world: any = {
				now = 80000 + n * 7, states = states, rng = Random.new(n),
				covers = function()
					return {}
				end,
				resting = function()
					return false
				end,
			}
			local mind = PedMind.new(id, world.now)
			states[id] = PedMind.strike(mind, world, Vector3.new(0, 0, 1), 0.6, 0, 42)
			local st = states[id]
			if st.kind == "down" then
				continue
			end
			alive += 1
			t.eq(st.steps[1].act, "hit", "é atirado")
			t.eq(PedMind.strike(mind, world, Vector3.xAxis, 1, 0, 42), nil, "no ar não apanha de novo")
			local acts = {}
			for _, step in st.steps do
				acts[step.act] = true
			end
			if mind.bones > 0 and PedMind.legs(mind.bones) > 0 then
				limps += 1
				t.ok(not acts.walk and not acts.run and st.stay, "de perna quebrada não anda")
				world.now += 60
				local up = PedMind.mend(mind, world)
				t.ok(up ~= nil and up.bones == 0 and up.steps[1].act == "rise", "curado, levanta")
			else
				walks += 1
				t.ok(acts.rise and not st.stay and st.bones == mind.bones, "levanta e segue com o osso quebrado")
				world.now += 30
				local again = PedMind.strike(mind, world, Vector3.xAxis, 1, 0, 60)
				second += if again and again.kind == "down" then 1 else 0
			end
			t.ok(#PedKit.act("sit", 1, 0.2, st.bones, 0) == 6, "tem pose")
		end
		t.ok(alive >= 55, `{alive} de 60 sobrevivem ao primeiro soco`)
		t.ok(limps >= 8 and walks >= 15, `{limps} sem andar, {walks} andando`)
		t.ok(second > walks / 3, `{second} morrem no segundo`)
		local mind = PedMind.new(PedRules.idOf(0, 0, 1), 80000)
		local far = PedMind.strike(mind, { now = 80000, states = {}, rng = Random.new(1) } :: any, Vector3.xAxis, 1, 40, 10)
		t.eq(far and far.kind, "down", "ninguém sobrevive a uma queda de quarenta studs")
	end)

	t.test("trânsito: curva redonda, sem saltar de direção, freando antes e acelerando depois", function()
		local timelines = TrafficRules.allTimelines()
		for r, tl in timelines do
			local before: Vector3?, was: Vector3?, fastest, slowest = nil, nil, 0, math.huge
			for i = 0, math.floor(math.min(tl.period, 240) * 20) do
				local pos, dir = TrafficRules.sample(tl, i / 20)
				if before and was then
					local moved = (pos - before).Magnitude
					t.ok(moved < 52 / 20, `rota {r} pula {moved}`)
					local bend = math.deg(math.acos(math.clamp(dir:Dot(was), -1, 1)))
					t.ok(bend < 9, `rota {r} vira {bend} graus de uma vez`)
					if bend > 0.5 then
						slowest = math.min(slowest, moved * 20)
					end
					fastest = math.max(fastest, moved * 20)
				end
				before, was = pos, dir
			end
			t.ok(fastest > slowest * 1.5, `rota {r}: {fastest} na reta e {slowest} na curva`)
		end
	end)

	t.test("só a variante derruba; todos veem a mesma queda; quem chega depois também", function()
		local controllerSource = game:GetService("StarterPlayer").StarterPlayerScripts.Controllers.PedestrianController
		local one, two = t.fresh(controllerSource), t.fresh(controllerSource)
		local PedRules = t.fresh(City.PedRules)
		local service = t.fresh(ServerScriptService.Services.PedestrianService)
		local time = 90000
		local clock = function()
			return time
		end
		local folder = Instance.new("Folder")
		folder.Parent = workspace
		local who = Instance.new("Model")
		local root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Anchored = true
		root.Parent = who
		Instance.new("Humanoid").Parent = who
		who.Parent = folder
		local fighting = {}
		local camera = workspace.CurrentCamera
		local view = camera.CFrame
		local ok, err = pcall(function()
			local asked = 0
			service.connect({
				send = function(kind: string, a: any, b: any)
					one.test.event(kind, a, b)
				end,
				fighters = function()
					return fighting
				end,
				civilians = function()
					asked += 1
					return if asked == 1 then { { pos = Vector3.new(0, 90, 0), look = { model = 3, paint = 1 } } } else {}
				end,
			}, clock)
			one.test.begin(folder, 40, 4, clock)
			two.test.begin(folder, 40, 4, clock)
			camera.CFrame = CFrame.new(0, 30, 0) -- the street fills around it, wherever it was left
			one.test.fill()
			t.eq(one.count(), 40, "a rua enche")
			one.test.update()
			local id
			for k in one.test.drawn do
				id = id or k
			end
			local pos, dir = PedRules.where(id, nil, time)
			local function punch(team: string)
				who:SetAttribute("Team", team)
				root.CFrame = CFrame.lookAt(pos - dir * 3.5, pos)
				service.onFx("Swing", { who = who, step = 1 })
				for _ = 1, 6 do
					time += 1 / 30
					service.step(time)
				end
			end
			punch("Hero")
			t.eq(one.test.states[id], nil, "o soco do herói não pega")
			t.eq(asked, 0, "nem no telhado")
			pos, dir = PedRules.where(id, nil, time + 0.1)
			punch("Variant")
			local st = one.test.states[id]
			t.ok(st and (st.kind == "down" or st.steps[1].act == "hit"), "o da variante derruba")
			local ran = 0
			for _, st in one.test.states do
				ran += if st.kind == "plan" and st.steps[1].act ~= "hit" then 1 else 0
			end
			t.ok(ran >= 1, "os outros se assustam")
			service.driverOut("Houses_1", CFrame.new(workspace.CurrentCamera.CFrame.Position), 1)
			local extras = 0
			for _, extra in one.test.extras do
				extras += 1
				t.ok(extra.state ~= nil or #extra.points == 4, "o civil cai do telhado e o motorista corre para a calçada")
			end
			t.eq(extras, 2, "um civil e um motorista")
			two.test.event("All", service.snapshot())
			local a, _, modeA = PedRules.where(id, one.test.states[id], time + 0.2)
			local b, _, modeB = PedRules.where(id, two.test.states[id], time + 0.2)
			t.ok((a - b).Magnitude < 1e-3 and modeA == modeB and (modeA == "down" or modeA == "hit"), "quem chega depois vê igual")
			who:SetAttribute("Team", "Variant")
			fighting[who] = true
			root.CFrame = CFrame.new(5000, 5, 5000)
			time += 160
			service.step(time)
			t.eq(one.test.states[id].kind, "back", "depois, com todos longe, outra pessoa toma o lugar")
			service.reset()
			t.eq(next(one.test.states), nil, "partida nova, rua inteira")
		end)
		camera.CFrame = view
		folder:Destroy()
		if not ok then
			error(err, 0)
		end
	end)

	t.test("civil do telhado: a variante alcança só quem está perto", function()
		local rescue = t.fresh(ServerScriptService.Services.RescueService)
		local hadCity = workspace:FindFirstChild("CityDynamic") ~= nil
		local ok, err = pcall(function()
			local model = rescue.spawnOne()
			t.ok(model, "aparece no telhado")
			local at = model:GetAttribute("At").Position
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { workspace.City }
			local floor = workspace:Raycast(at, Vector3.new(0, -6, 0), params)
			t.ok(floor and math.abs((at - floor.Position).Y - 3) < 0.1, "de pé em cima da laje")
			t.eq(#rescue.strike(at + Vector3.new(30, 0, 0), 8), 0, "longe não")
			local hit = rescue.strike(at + Vector3.new(4, 0, 0), 6)
			t.eq(#hit, 1, "perto sim")
			t.eq(model.Parent, nil, "sai do telhado, com o aviso e o botão")
			t.eq(#rescue.strike(at, 6), 0, "uma vez só")
		end)
		rescue.clear()
		local folder = workspace:FindFirstChild("CityDynamic")
		if folder and not hadCity then
			folder:Destroy()
		end
		if not ok then
			error(err, 0)
		end
	end)
end

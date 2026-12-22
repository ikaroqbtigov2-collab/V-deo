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
		local area = PedHits.zone("Ability", { id = "ButcherStomp", slot = "R", kind = "area", radius = 14, windup = 0.3 })
		t.ok(area and area.burst and area.radius > 14 and area.after == 0.3, "pisão pega em volta, na hora do golpe")
		local many = PedHits.zone("Ability", { id = "CometBarrage", slot = "E", kind = "area", radius = 7, windup = 0.2 })
		t.ok(many and many.seconds > 0.4 and many.offset.Z == -4, "sequência dura e é na frente")
		local dash = PedHits.zone("Ability", { id = "TyrantFlyingCharge", slot = "Q", kind = "dash", duration = 0.42 })
		t.ok(dash and dash.seconds == 0.42, "investida leva quem está no caminho")
		t.eq(PedHits.zone("Ability", { id = "EmberEyeBeam", slot = "Q", kind = "projectile" }), nil, "o tiro só pega onde chega")
		t.ok(PedHits.zone("Impact", { pos = Vector3.zero, size = 10 }).radius > 10, "e aí pega")
		t.eq(PedHits.zone("Dash", {}), nil, "esquiva não")
		t.eq(PedHits.zone("Impact", nil), nil, "evento estranho")
		t.eq(PedHits.ram(Vector3.new(30, 0, 0), false, false), 0, "correr não derruba")
		t.ok(PedHits.ram(Vector3.new(80, 0, 0), true, false) > 0 and PedHits.ram(Vector3.new(30, 0, 0), false, true) > 0, "voo rasante e carro sim")
		t.eq(PedHits.push(Vector3.new(5, 3, 0), Vector3.zero, Vector3.new(0, 0, -1), true), Vector3.xAxis, "explosão joga para fora")
	end)

	t.test("pedestre: sentado ao volante, atirado e caído", function()
		local PedKit = t.fresh(City.PedKit)
		local DrivePose = t.fresh(ReplicatedStorage.Shared.Combat.DrivePose)
		local out: { CFrame } = {}
		PedKit.fromPose(DrivePose.SEAT, DrivePose.seated({}), out)
		t.ok(out[2].Y > out[1].Y + 1 and out[2].Y < 2.7, `cabeça embaixo do teto: {out[2].Y}`)
		t.ok(out[1].X < -0.8, "no banco da esquerda")
		local root = CFrame.new(0, 3, 0)
		PedKit.hit(root, 0, 1, out)
		t.ok((out[1].Position - root.Position).Magnitude < 0.1, "começa de pé")
		local last = 0
		for i = 1, 60 do
			PedKit.hit(root, i / 30, 1, out)
			t.ok(out[1].Z >= last - 1e-3, "sempre para trás")
			t.ok(out[1].Y >= 0.5, "acima do chão")
			last = out[1].Z
		end
		t.ok(math.abs(out[1].Y - 0.56) < 0.01 and out[1].UpVector.Y < 0.1, "termina deitado")
		t.ok(last > 15 and last < 26, `a {last} studs`)
		PedKit.hit(root, 2, 0, out)
		t.ok(math.abs(out[1].Z) < 0.01, "encostado na parede não atravessa")
		local a, b = PedKit.lookOf("Houses_3"), PedKit.lookOf("Houses_3")
		t.ok(a.shirt == b.shirt and a.skin == b.skin, "o mesmo motorista sempre")
	end)

	t.test("só a variante derruba pedestre; herói nunca; quem está perto foge", function()
		local controller = t.fresh(game:GetService("StarterPlayer").StarterPlayerScripts.Controllers.PedestrianController)
		local sim = controller.test
		local folder = Instance.new("Folder")
		folder.Parent = workspace
		local ok, err = pcall(function()
			sim.begin(folder, 40)
			sim.update(1 / 60)
			t.eq(controller.count(), 40, "a rua enche")
			local who = Instance.new("Model")
			local root = Instance.new("Part")
			root.Name = "HumanoidRootPart"
			root.Anchored = true
			root.Parent = who
			who.Parent = folder
			local victim = sim.peds[1]
			local function punch(team: string)
				who:SetAttribute("Team", team)
				root.CFrame = CFrame.lookAt(victim.pos - victim.dir * 3.5, victim.pos)
				sim.fx("Swing", { who = who, step = 1 })
				local from = os.clock()
				while os.clock() - from < 0.2 and victim.state ~= "down" do
					task.wait()
					sim.update(1 / 600)
				end
			end
			punch("Hero")
			t.ok(victim.state ~= "down", "o soco do herói não pega")
			punch("Variant")
			t.eq(victim.state, "down", "o da variante derruba")
			for _, p in sim.peds do
				t.ok(p.state == "down" or p.state == "flee" or (p.pos - victim.pos).Magnitude > 40, "os outros correm")
			end
			controller.driverOut("Houses_1", CFrame.new(workspace.CurrentCamera.CFrame.Position), 1)
			local loose = 0
			for _, p in sim.peds do
				loose += if p.state == "loose" then 1 else 0
			end
			t.eq(loose, 1, "o motorista desce e corre")
		end)
		folder:Destroy()
		if not ok then
			error(err, 0)
		end
	end)
end

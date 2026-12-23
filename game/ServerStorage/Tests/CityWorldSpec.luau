--!strict
-- Checks on the BUILT city (run after the city builder): part budget, landmarks, hollow buildings
-- that can be crossed once broken, lobby off the map,
-- car and pedestrian paths clear of buildings, destruction + reset, performance flags.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local function partCount(root: Instance): number
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

local function isProp(part: Instance): boolean
	local node: Instance? = part.Parent
	while node and node ~= Workspace do
		if CollectionService:HasTag(node, "StreetProp") then
			return true
		end
		node = node.Parent
	end
	return false
end

return function(t: any)
	local City = ReplicatedStorage.Shared.City
	local CityLayout = t.fresh(City.CityLayout)
	local city = Workspace:FindFirstChild("City")
	t.test("a cidade foi construída", function()
		t.ok(city and city:FindFirstChild("Regions"), "Workspace.City.Regions não existe")
	end)
	if city == nil or city:FindFirstChild("Regions") == nil then
		return
	end
	local regions = city.Regions

	t.test("orçamento: cerca de 45 mil peças no mundo, mais até 3 mil no trem", function()
		-- the lobby train has its own budget: it is a visual model posed on each client
		local platform = Workspace:FindFirstChild("Lobby") and Workspace.Lobby:FindFirstChild("Platform")
		local train = platform and platform:FindFirstChild("Train")
		local trainParts = if train then partCount(train) else 0
		local total = partCount(Workspace) - trainParts
		t.ok(total <= 45200, `{total} peças fora do trem`)
		t.ok(trainParts <= 3000, `trem com {trainParts} peças`)
		for _, id in CityLayout.RegionOrder do
			t.ok(regions:FindFirstChild(id), `região {id} sem pasta`)
		end
	end)

	t.test("marcos de cada região existem", function()
		for _, name in { "Prefeitura", "TwinTowerWest", "TwinTowerEast", "SkyBridge", "ShoppingGaleria", "Hospital", "Escola", "Court", "Coreto", "Water", "Capela", "Crane", "Chimney", "RoofSign" } do
			t.ok(regions:FindFirstChild(name, true), `marco faltando: {name}`)
		end
	end)

	t.test("prédios são ocos e dá para atravessar de fora a fora quebrando as fachadas", function()
		local hollow, checked = 0, 0
		local failures = {}
		local withLobby = 0
		for _, m in regions:GetDescendants() do
			if not (m:IsA("Model") and m:GetAttribute("Hollow") == true) then
				continue
			end
			hollow += 1
			if m:GetAttribute("HasInterior") == true then
				withLobby += 1
			end
			local slab = m:FindFirstChild("GroundSlab") :: BasePart?
			if checked >= 16 or slab == nil or m:GetAttribute("HasInterior") == true or hollow % 7 ~= 0 then
				continue
			end
			checked += 1
			local own = OverlapParams.new()
			own.FilterType = Enum.RaycastFilterType.Include
			own.FilterDescendantsInstances = { m }
			local c, size = slab.Position, slab.Size
			local baseY = c.Y - 0.4
			-- 1) the inside of the ground floor is empty
			local inside = Workspace:GetPartBoundsInBox(CFrame.new(c.X, baseY + 4.5, c.Z + size.Z * 0.25), Vector3.new(4, 4, 4), own)
			if #inside > 0 then
				table.insert(failures, `{m.Name}: interior ocupado por {inside[1].Name}`)
				continue
			end
			-- 2) on the second storey, some straight line from facade to facade crosses only breakable parts
			local floorTop = math.huge
			for _, p in m:GetChildren() do
				if p:IsA("BasePart") and p.Name == "Slab" then
					floorTop = math.min(floorTop, p.Position.Y + p.Size.Y / 2)
				end
			end
			if floorTop == math.huge then
				continue -- single storey
			end
			local crossed = false
			for _, k in { 0, 0.17, -0.17, 0.31, -0.31, 0.09, -0.09 } do
				local z = c.Z + size.Z * k
				local clear = true
				local x = c.X - size.X / 2 - 0.6
				while x <= c.X + size.X / 2 + 0.6 do
					for _, p in Workspace:GetPartBoundsInBox(CFrame.new(x, floorTop + 2.6, z), Vector3.new(2.4, 4.4, 2.4), own) do
						if p.CanCollide and not CollectionService:HasTag(p, "Breakable") then
							clear = false
							break
						end
					end
					if not clear then
						break
					end
					x += 1.5
				end
				if clear then
					crossed = true
					break
				end
			end
			if not crossed then
				table.insert(failures, `{m.Name} ({m.Parent and m.Parent.Name}): sem passagem no 2º andar`)
			end
		end
		t.ok(hollow >= 150, `{hollow} prédios ocos`)
		t.ok(withLobby >= 8, `{withLobby} prédios com recepção`)
		t.ok(checked >= 10, `{checked} prédios conferidos`)
		t.eq(#failures, 0, table.concat(failures, "; "))
	end)

	t.test("lobby fica fora do mapa, longe das ruas", function()
		local lobby = Workspace:FindFirstChild("Lobby") :: Model?
		t.ok(lobby, "sem Lobby")
		if lobby then
			local cf, size = lobby:GetBoundingBox()
			local gap = math.max(math.abs(cf.Position.X) - size.X / 2, math.abs(cf.Position.Z) - size.Z / 2) - CityLayout.EXTENT
			t.ok(gap > 150, `lobby a {math.floor(gap)} studs da borda da cidade`)
			t.ok(lobby:FindFirstChild("HallWall", true), "estação sem paredes")
			t.ok(lobby:FindFirstChild("Train", true), "estação sem trem")
		end
	end)

	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local include = { regions }
	local crossings = city:FindFirstChild("Intersections")
	if crossings then
		table.insert(include, crossings)
	end
	local lobby = Workspace:FindFirstChild("Lobby")
	if lobby then
		table.insert(include, lobby)
	end
	params.FilterDescendantsInstances = include

	t.test("rota dos carros não atravessa prédios nem objetos", function()
		local TrafficService = t.fresh(ServerScriptService.Services.TrafficService)
		local hits = 0
		local example = ""
		for _, p in TrafficService.samplePoints(1) do
			local found = Workspace:GetPartBoundsInBox(CFrame.new(p + Vector3.new(0, 2.8, 0)), Vector3.new(5, 3.4, 5), params)
			for _, part in found do
				if part:IsA("BasePart") and part.Transparency < 1 then
					hits += 1
					example = part:GetFullName()
					break
				end
			end
		end
		t.eq(hits, 0, `pontos bloqueados (ex.: {example})`)
	end)

	t.test("caminho dos pedestres não entra em prédios", function()
		local nodes, edges = CityLayout.pedGraph()
		local buildingHits, propHits = 0, 0
		local example = ""
		for _, e in edges do
			local a, b = nodes[e.a].pos, nodes[e.b].pos
			local len = (b - a).Magnitude
			local dir = (b - a) / len
			local s = 0
			while s <= len do
				local p = a + dir * s
				local ground = if CityLayout.onStreet(p) and not e.crosswalk then CityLayout.ROAD_TOP else CityLayout.SIDEWALK_TOP
				if e.crosswalk then
					ground = if CityLayout.onStreet(p) then CityLayout.ROAD_TOP else CityLayout.SIDEWALK_TOP
				end
				local found = Workspace:GetPartBoundsInBox(CFrame.new(p.X, ground + 2.6, p.Z), Vector3.new(1.2, 3.6, 1.2), params)
				for _, part in found do
					if part:IsA("BasePart") and part.Transparency < 1 then
						if part:FindFirstAncestor("BusStop") then
							continue -- they walk around it (CitySpec)
						elseif isProp(part) then
							propHits += 1
						else
							buildingHits += 1
							example = part:GetFullName()
						end
						break
					end
				end
				s += 4
			end
		end
		t.eq(buildingHits, 0, `pontos dentro de construção (ex.: {example})`)
		t.ok(propHits <= 20, `{propHits} pontos encostam em objetos de rua`)
	end)

	t.test("destruição quebra vidro com força, ignora toque fraco e volta ao normal", function()
		local Destruction = t.fresh(ServerScriptService.Services.DestructionService)
		local centro = regions:FindFirstChild("Centro") :: Instance
		t.ok(Destruction.index(centro) > 100, "poucos objetos quebráveis no Centro")
		local glass: BasePart? = nil
		for _, d in centro:GetDescendants() do
			if d:IsA("BasePart") and d:GetAttribute("BreakKind") == "Glass" then
				glass = d
				break
			end
		end
		t.ok(glass, "sem vidro no Centro")
		local g = glass :: BasePart
		local parent = g.Parent
		t.eq(Destruction.impact(g.Position, 4, 2, nil), 0, "toque fraco não quebra")
		t.ok(Destruction.impact(g.Position, 4, 60, nil) >= 1, "impacto forte quebra")
		t.eq(g.Parent, nil, "vidro saiu")
		t.ok(Destruction.brokenCount() >= 1, "contagem")
		Destruction.resetAll()
		t.eq(g.Parent, parent, "vidro voltou")
		t.eq(Destruction.brokenCount(), 0, "nada quebrado depois do reset")
	end)

	t.test("desempenho: streaming ligado, tudo ancorado, decoração sem toque", function()
		t.eq(Workspace.StreamingEnabled, true, "StreamingEnabled")
		local loose, touchy = 0, 0
		for _, d in city:GetDescendants() do
			if d:IsA("BasePart") then
				if not d.Anchored then
					loose += 1
				end
				if d.CanTouch then
					touchy += 1
				end
			end
		end
		t.eq(loose, 0, "peças soltas")
		t.eq(touchy, 0, "peças com CanTouch")
	end)

	t.test("spawns da partida ficam fora dos prédios", function()
		for _, sp in (Workspace :: any).MatchSpawns:GetDescendants() do
			if sp:IsA("BasePart") then
				t.ok(not CityLayout.inLot(sp.Position), `{sp.Name} dentro de lote`)
			end
		end
	end)

	t.test("sem buracos para o void: chão em todo o mapa", function()
		for _, p in Workspace:GetDescendants() do
			if p:IsA("BasePart") and p.Parent and p.Parent.Name ~= "Terrain" then
				t.ok(math.max(p.Size.X, p.Size.Y, p.Size.Z) < 2048, `{p:GetFullName()}: maior que o limite do motor (vira buraco)`)
			end
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { Workspace:FindFirstChild("Lobby") or Instance.new("Folder") }
		local holes = 0
		for z = -1600, 1600, 40 do
			for x = -1600, 1600, 40 do
				if Workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -460, 0), params) == nil then
					holes += 1
				end
			end
		end
		t.eq(holes, 0, "pontos sem chão")
	end)
end

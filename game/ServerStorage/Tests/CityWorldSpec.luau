--!strict
-- Checks on the BUILT city (run after the city builder): part budget, landmarks, interiors,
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

	t.test("orçamento: até 35 mil peças no total", function()
		local total = partCount(Workspace)
		t.ok(total <= 35000, `{total} peças`)
		for _, id in CityLayout.RegionOrder do
			t.ok(regions:FindFirstChild(id), `região {id} sem pasta`)
		end
	end)

	t.test("marcos de cada região existem", function()
		for _, name in { "TwinTowerWest", "TwinTowerEast", "SkyBridge", "ShoppingGaleria", "Hospital", "Escola", "Court", "Coreto", "Water", "Capela", "Crane", "Chimney", "RoofSign" } do
			t.ok(regions:FindFirstChild(name, true), `marco faltando: {name}`)
		end
	end)

	t.test("pelo menos 10 prédios com interior", function()
		local n = 0
		for _, d in regions:GetDescendants() do
			if d:IsA("Model") and d:GetAttribute("HasInterior") == true then
				n += 1
			end
		end
		t.ok(n >= 10, `{n} interiores`)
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
						if isProp(part) then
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
end

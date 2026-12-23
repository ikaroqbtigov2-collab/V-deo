--!strict
-- The detailed street: vans, trucks and buses with people inside (HeavyController) and what stands on the sidewalk
-- (StreetPropController over CityKit's plain props). Everything is built away from the city and removed.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local AWAY = Vector3.new(6000, 0, 6000)

return function(t: any)
	local City = ReplicatedStorage.Shared.City
	local Controllers = StarterPlayer.StarterPlayerScripts.Controllers
	local HeavyModel = require(City.HeavyModel) :: any
	local PropModel = require(City.PropModel) :: any
	local BlockVisual = t.fresh(City.BlockVisual)
	local VehicleKit = t.fresh(City.VehicleKit)
	local PropRules = t.fresh(City.PropRules)

	local function plain(p: BasePart)
		t.ok(p.Material == Enum.Material.SmoothPlastic or p.Material == Enum.Material.Neon, `material {p.Material.Name}`)
		t.ok(not p.CanCollide and not p.CanQuery and not p.CanTouch, "só desenho")
	end

	t.test("modelos: perto detalhado, longe leve, só plástico liso e sem colisão", function()
		for name, model in HeavyModel do
			local near, far = BlockVisual.new(name, model.near, true), BlockVisual.new(name, model.far, true)
			t.ok(near.count > 500 and near.count < 900, `{name} perto: {near.count}`)
			t.ok(far.count < 60, `{name} longe: {far.count}`)
			local moving: { [string]: boolean } = {}
			for _, g in near.groups do
				moving[g.name] = true
			end
			for _, want in { "wheel0", "wheel1", "wheel2", "wheel3", "steer", if name == "bus" then "leafA0" else "door", if name == "bus" then "leafA1" else "doorR" } do
				t.ok(moving[want], `{name}: {want} se mexe sozinha`)
			end
			for _, v in { near, far } do
				for _, p in v.model:GetDescendants() do
					if p:IsA("BasePart") then
						plain(p)
					end
				end
				v.model:Destroy()
			end
		end
		for name, model in PropModel do
			local near, far = BlockVisual.new(name, model.near, false), BlockVisual.new(name, model.far, false)
			t.ok(near.count > far.count and near.count < 340 and far.count < 50, `{name}: {near.count} / {far.count}`)
			for _, p in near.parts do
				plain(p)
				t.ok(p.Anchored, "parado")
			end
			near.model:Destroy()
			far.model:Destroy()
		end
	end)

	t.test("pintura e luzes voltam ao que eram quando o modelo é reaproveitado", function()
		local v = BlockVisual.new("van", HeavyModel.van.near, true)
		local lamp = v.lamps.head[1]
		BlockVisual.paint(v, Color3.fromRGB(40, 60, 80))
		BlockVisual.lamp(v, "head", true)
		t.eq(lamp.part.Material, Enum.Material.Neon, "aceso")
		BlockVisual.lamp(v, "head", false)
		t.eq(lamp.part.Material, Enum.Material.SmoothPlastic, "apagado")
		local painted = 0
		for p, m in v.painted do
			painted += 1
			t.ok(math.abs(p.Color.R - math.min(40 / 255 * m, 1)) < 0.01, "tom da pintura")
		end
		t.ok(painted > 50, "carroceria pintada")
		v.model:Destroy()
	end)

	t.test("cascos do servidor: seis blocos invisíveis, rodas no chão, tipo e cor para os clientes", function()
		for kind, spec in VehicleKit.Specs do
			local m = VehicleKit.build(kind, 2)
			t.eq(m:GetAttribute("Kind"), kind, "Kind")
			t.eq(#m:GetChildren(), 6, "seis blocos")
			for _, p in m:GetChildren() do
				t.eq((p :: BasePart).Transparency, 1, "invisível")
				if p.Name == "Wheel" then
					local low = (p :: BasePart).Position.Y - (p :: BasePart).Size.Y / 2 + spec.pivotY
					t.ok(math.abs(low) < 0.01, `{kind}: roda a {low} do chão`)
				end
			end
			m:Destroy()
		end
	end)

	t.test("ônibus perto tem gente dentro, longe não; ao soltar, tudo volta para a reserva", function()
		local Heavy = t.fresh(Controllers.HeavyController)
		local folder = Instance.new("Folder")
		folder.Name = "StreetSpec"
		folder.Parent = Workspace
		local ok, err = pcall(function()
			Heavy.prepare(folder)
			local parts: { BasePart }, places: { CFrame } = {}, {}
			local at = CFrame.new(AWAY)
			local state = { id = "BigRing_0", kind = "bus", paint = 1, root = at, distance = 20, lap = 3, night = true }
			Heavy.draw("a", state, parts, places)
			t.ok(not Heavy.test.heavies.a.near, "leve enquanto o detalhado não fica pronto")
			local v = Heavy.make("bus", true)
			Heavy.test.free["bus.near"] = { v }
			Heavy.draw("a", state, parts, places)
			local h = Heavy.test.heavies.a
			t.ok(h.near and h.v == v, "detalhado")
			local Riders = require(City.Riders) :: any
			t.eq(#h.people, Riders.count("BigRing_0", 3) + 1, "motorista e passageiros")
			table.clear(parts)
			table.clear(places)
			Heavy.draw("a", state, parts, places)
			t.eq(#parts, #places, "listas iguais")
			for _, cf in places do
				local p = at:PointToObjectSpace(cf.Position)
				t.ok(math.abs(p.X) < 5 and math.abs(p.Z) < 17.5 and p.Y > 0 and p.Y < 12, `fora do ônibus: {p}`)
			end
			state.distance = 400
			Heavy.draw("a", state, parts, places)
			t.eq(#h.people, 0, "longe, ninguém")
			t.ok(not h.near, "longe, leve")
			t.ok(Heavy.nearest(AWAY, "taken:") < 5, "dá para achar")
			t.eq(Heavy.nearest(AWAY, "a"), math.huge, "os do servidor não contam")
			Heavy.release("a")
			t.eq(#folder:GetDescendants(), 1, "nada sobra no mundo")
		end)
		folder:Destroy()
		if not ok then
			error(err, 0)
		end
	end)

	t.test("ônibus pego pelo servidor: o cliente desenha o casco com os mesmos passageiros e limpa quando ele some", function()
		local Cars = t.fresh(Controllers.CarController)
		local Heavy = require(Controllers.HeavyController) :: any
		local folder = Instance.new("Folder")
		folder.Name = "StreetSpec"
		folder.Parent = Workspace
		local dynamic = Workspace:FindFirstChild("CityDynamic") or Instance.new("Folder")
		local mine = dynamic.Parent == nil
		dynamic.Name = "CityDynamic"
		dynamic.Parent = Workspace
		local shell = VehicleKit.build("truck", 2)
		local ok, err = pcall(function()
			Cars.prepare(folder)
			shell:SetAttribute("VehicleId", "Spec_0")
			shell:SetAttribute("Lap", 2)
			shell.PrimaryPart.Anchored = true
			local camera = Workspace.CurrentCamera :: Camera
			shell:PivotTo(camera.CFrame * CFrame.new(0, 0, -30))
			shell.Parent = dynamic
			Cars.step(1 / 60)
			local h = Heavy.test.heavies["taken:Spec_0"]
			t.ok(h, "desenhado")
			local low = shell:GetPivot():PointToObjectSpace(h.last.Position).Y
			t.ok(math.abs(low + VehicleKit.Specs.truck.pivotY) < 0.02, `na altura das rodas: {low}`)
			shell.Parent = nil
			Cars.step(1 / 60)
			t.eq(Heavy.test.heavies["taken:Spec_0"], nil, "solto")
		end)
		shell:Destroy()
		if mine then
			dynamic:Destroy()
		end
		folder:Destroy()
		if not ok then
			error(err, 0)
		end
	end)

	t.test("peças da rua: cada uma é lida, coberta e devolvida como era", function()
		local Kit = t.fresh(ServerStorage.DevTools.CityKit)
		local Props = t.fresh(Controllers.StreetPropController)
		local folder = Instance.new("Folder")
		folder.Name = "StreetSpec"
		folder.Parent = Workspace
		local ok, err = pcall(function()
			local x, z = AWAY.X, AWAY.Z
			Kit.lamp(folder, x, z, Vector3.new(0, 0, 1))
			Kit.trafficLight(folder, x + 20, z, Vector3.new(1, 0, 0))
			Kit.busStop(folder, x + 40, z, 90)
			Kit.newsstand(folder, x + 60, z, 180, Color3.fromRGB(40, 44, 46))
			Kit.bench(folder, x + 80, z, 90)
			Kit.bin(folder, x + 90, z)
			Kit.hydrant(folder, x + 100, z)
			Kit.streetSign(folder, x + 110, z, "Rua do Teste")
			Kit.tree(folder, x + 130, z, Color3.fromRGB(58, 72, 48), 1.3)
			Kit.container(folder, x + 160, 1, z, true, Color3.fromRGB(80, 60, 50))
			local want = {
				StreetLamp = "lamp", TrafficLight = "traffic", BusStop = "busStop", Newsstand = "newsstand", Bench = "bench",
				TrashBin = "bin", Hydrant = "hydrant", StreetSign = "sign", Tree = "tree", Container = "container",
			}
			local seen = 0
			t.ok(folder.StreetLamp.Head:FindFirstChild("NightLight") and folder.StreetLamp.Head:FindFirstChild("Wire"), "luz e fio do poste")
			t.ok(CollectionService:HasTag(folder.StreetLamp.Head.NightLight, "NightLight"), "a luz acende à noite")
			for _, n in { "ns.red", "ns.amber", "ns.green", "ew.red", "ew.amber", "ew.green" } do
				t.ok(folder.TrafficLight:FindFirstChild(n), `semáforo sem {n}`)
			end
			for _, inst in folder:GetChildren() do
				local solid = 0
				for _, p in inst:GetDescendants() do
					if p:IsA("BasePart") then
						t.ok(p.Anchored, "ancorado")
						solid += if p.CanCollide then 1 else 0
					end
				end
				t.ok(solid > 0 or inst:IsA("BasePart"), `{inst.Name} sem nada sólido`)
			end
			for _, inst in folder:GetChildren() do
				local prop = PropRules.read(inst)
				t.ok(prop, `{inst.Name} não foi lida`)
				t.eq(prop.kind, want[inst.Name], inst.Name)
				t.ok(CollectionService:HasTag(inst, "StreetProp") or CollectionService:HasTag(inst, "CargoBox"), `{inst.Name} sem etiqueta`)
				t.ok(math.abs(prop.at.Position.Y - 1) < 0.02, `{inst.Name} no chão: {prop.at.Position.Y}`)
				seen += 1
			end
			t.eq(seen, 10, "dez peças")
			t.ok(PropRules.read(folder.StreetLamp).at.LookVector.Z > 0.99, "o braço do poste aponta para a rua")
			t.ok(PropRules.read(folder.TrafficLight).at.LookVector.X > 0.99, "o braço do semáforo também")
			t.eq(PropRules.read(folder.StreetSign).label, "Rua do Teste", "nome da rua")

			Props.prepare(folder)
			local lamp = folder.StreetLamp
			local at, head = PropRules.read(lamp).at.Position, lamp.Head
			local light = head.NightLight
			local ready = Props.make("lamp", "near")
			Props.test.give(ready)
			Props.test.learn(lamp)
			Props.step(at)
			local e = Props.test.entries[lamp]
			t.ok(e and e.v == ready, "coberta pela detalhada")
			t.eq(head.Transparency, 1, "a do mapa some")
			t.eq(light.Parent, head, "a luz fica")
			local late = head:Clone()
			late.Name = "Late"
			late.Transparency = 0
			late.Parent = lamp
			for _ = 1, 12 do
				Props.step(at)
			end
			t.eq(late.Transparency, 1, "um bloco que chega depois também some")
			Props.step(at + Vector3.new(0, 0, 900))
			t.eq(late.Transparency, 0, "e volta com os outros")
			t.eq(e.v, nil, "longe, descoberta")
			t.eq(head.Transparency, 0, "a do mapa volta")
			Props.step(at)
			t.eq(e.v, ready, "o mesmo modelo de novo")
			Props.test.forget(lamp)
			t.eq(head.Transparency, 0, "quebrada no servidor: nada fica no ar")
			t.eq(#(folder:FindFirstChild("ClientProps") :: Instance):GetChildren(), 0, "nenhum modelo sobra")
		end)
		folder:Destroy()
		if not ok then
			error(err, 0)
		end
	end)
end

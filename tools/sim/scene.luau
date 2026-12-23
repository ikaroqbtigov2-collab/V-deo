env = getfenv()
local RS, W = game:GetService("ReplicatedStorage"), workspace
local ctl = game:GetService("StarterPlayer").StarterPlayerScripts.Controllers
local focus = Vector3.new(0, 6, 0)
stub({ "StarterPlayer", "StarterPlayerScripts", "Controllers", "CarController" }, { distanceTo = function(p) return (p - focus).Magnitude end, isNight = function() return false end, TAKEN = "taken:" })
local City = RS.Shared.City
local Kit = require(game:GetService("ServerStorage").DevTools.CityKit)
local Heavy, Props = require(ctl.HeavyController), require(ctl.StreetPropController)
local Kits = require(City.VehicleKit)
-- the plain props, as the builder places them
local map = Instance.new("Folder") map.Parent = W
Kit.lamp(map, -26, 4.6, Vector3.new(0, 0, -1)) Kit.trafficLight(map, -57, 4.8, Vector3.new(1, 0, 0)) Kit.busStop(map, 33, 7.2, 0)
Kit.newsstand(map, 12, 12, 0, Color3.fromRGB(40, 44, 46)) Kit.bench(map, -19, 8, 0) Kit.bin(map, -13.6, 5) Kit.hydrant(map, -46, 4.8)
Kit.streetSign(map, 41.5, 4.8, "Rua das Acácias") Kit.tree(map, 22, 6.4, Color3.fromRGB(58, 72, 48), 1.1) Kit.container(map, -80, 1, 15, false, Color3.fromRGB(77, 95, 104)) Kit.container(map, 70, 1, 20, true, Color3.fromRGB(107, 58, 48))
local before = #map:GetDescendants()
Props.prepare(W)
for _, tag in { "StreetProp", "CargoBox" } do for _, i in game:GetService("CollectionService"):GetTagged(tag) do Props.test.learn(i) end end
local n = 0 for _, e in Props.test.entries do n += 1 end print("peças lidas", n)
Heavy.prepare(W) Heavy.start() task.spawn(Props.test.build)
local parts, places = {}, {}
local function frame(t)
	table.clear(parts) table.clear(places)
	local function v(key, kind, paint, x, z, lap) Heavy.draw(key, { id = key, kind = kind, paint = paint, root = CFrame.lookAt(Vector3.new(x + t * 0.3, .6, z), Vector3.new(x + 100, .6, z)), distance = 20, lap = lap, night = NIGHT }, parts, places) end
	v("BUS_1", "bus", 1, 30, -7, LAP or 5) v("V1", "van", 2, -6, -7, 0) v("T1", "truck", 4, -40, -7, 0)
	workspace:BulkMoveTo(parts, places)
	Props.lights("Red", "Green", NIGHT == true)
	Props.step(focus)
end
for t = 1, 900 do frame(t % 2) tick(1) end
frame(0)
for k, h in Heavy.test.heavies do print(k, "perto", h.near, "blocos", h.v.count, "pessoas", #h.people) end
local lv = {} for _, e in Props.test.shown do lv[e.level] = (lv[e.level] or 0) + 1 end print("peças perto/longe", lv.near, lv.mid)
local out, total = {}, 0
local function dump(root)
	for _, p in root:GetDescendants() do
		if p.ClassName == "Part" and p.Transparency < 1 then
			local at = p.CFrame
			local w = p:FindFirstChildOfClass("Weld")
			if w and w.Part0 then at = w.Part0.CFrame * w.C0 * (w.C1 and w.C1:Inverse() or CFrame.identity) end
			local x, y, z, q = toQuat(at.r)
			local s = p.Size total += 1
			table.insert(out, string.format("[%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.4f,%.4f,%.4f,%.4f,%d,%.2f,%d,%d]", s.X, s.Y, s.Z, at.X, at.Y, at.Z, x, y, z, q, math.floor(p.Color.R * 255 + .5) * 65536 + math.floor(p.Color.G * 255 + .5) * 256 + math.floor(p.Color.B * 255 + .5), p.Transparency, (rawget(p.props, "Shape") and p.props.Shape.Name == "Cylinder") and 1 or 0, (rawget(p.props, "Material") and p.props.Material.Name == "Neon") and 1 or 0))
		end
	end
end
dump(W) print("blocos na cena", total)
print("JSON:[" .. table.concat(out, ",") .. "]")
-- broken and put back: the model goes and the plain one is as it was
local lamp = map:FindFirstChild("StreetLamp") local shown0 = 0 for _ in Props.test.shown do shown0 += 1 end
lamp.Parent = nil Props.test.forget(lamp) local shown1 = 0 for _ in Props.test.shown do shown1 += 1 end
print("quebrado:", shown0, "->", shown1, "poste simples volta a", lamp.Pole.Transparency)
Heavy.release("BUS_1") print("soltos", #Heavy.test.free["bus.near"])

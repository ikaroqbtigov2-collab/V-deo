-- Whole fights between bots away from the engine: who wins, and how long it takes. Prepended: JOB = { variant = "Tyrant", heroes = { "Flare" }, seeds = 6 }
local now = 100
os = setmetatable({ clock = function() return now end }, { __index = os })
sg.clock = 1000
local n = JOB.from or 0
local fixed = Random.new
Random = { new = function(seed) n += 1 return fixed(seed or (n * 7919 + 13)) end }
Instance.new("Folder", game:GetService("ReplicatedStorage")).Name = "Remotes"
local floor = Instance.new("Part") floor.Size = Vector3.new(1400, 4, 1400) floor.Position = Vector3.new(0, -2, 0) floor.Parent = workspace
rayParts = { floor }
getmetatable(floor).Move = function(h, d) h.props.MoveDirection = d end
task.delay = function() end
local later = {}
sg.task.delay = function(s, f, ...) local a = { ... } table.insert(later, { at = now + s, f = function() f(table.unpack(a)) end }) end
task.delay = sg.task.delay
local SSS, RS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
local S, Bots, Brain = require(SSS.Services.CombatService), require(SSS.Services.BotService), require(SSS.Services.Bots.BotBrain)
local V, H = require(RS.Shared.Config.VariantData), require(RS.Shared.Config.HeroData)
local fx = {}
S.prepare({ FireAllClients = function(_, k, p) if k == "Swing" then fx[p.style] = (fx[p.style] or 0) + 1 elseif k == "Pose" or k == "VariantFx" then local id = k .. ":" .. tostring(p.pose or p.name) fx[id] = (fx[id] or 0) + 1 end end, FireClient = function() end }, function() return sg.clock end)
S.setHooks({ phase = function() return "Match" end, impact = function() return 0 end, sweep = function() return 0 end, pickBuildings = function() return {} end, demolish = function() end })
Bots.setMode("Fight")
local function place(id, at)
	local seat = Bots.create() local variant = V[id] ~= nil local def = table.clone(V[id] or H[id]) def.health = (JOB.health or {})[id] or def.health
	local body = Bots.load(seat, CFrame.new(at)) body.PrimaryPart = body.HumanoidRootPart
	local team = if variant then "Variant" else "Hero"
	seat:SetAttribute("Team", team) seat:SetAttribute("Character", id)
	body.Humanoid.MaxHealth = def.health body.Humanoid.Health = def.health
	body:SetAttribute("CanFly", def.canFly == true or def.flies == true or variant) body:SetAttribute("CharacterId", id) body:SetAttribute("Flying", false) body:SetAttribute("Team", team)
	body.Humanoid.WalkSpeed = def.speed or 16
	local c = S.register(body, { team = team, kind = team, id = id, seat = seat, abilities = def.abilities, speed = def.speed, passive = def.passive and def.passive.id, car = def.car })
	Bots.ready(seat)
	return { seat = seat, body = body, c = c, team = team, id = id }
end
local G = workspace.Gravity
local function physics(b, dt)
	local root, h = b.body.HumanoidRootPart, b.body.Humanoid
	local grab = root:FindFirstChild("GrabWeld")
	if grab then root.CFrame = grab.Part0.CFrame * grab.C0 root.AssemblyLinearVelocity = Vector3.new() return end
	local v, p = root.AssemblyLinearVelocity, root.Position
	local on = p.Y < 3.15
	if on and not h.PlatformStand and b.body:GetAttribute("Flying") ~= true then
		local want = (h.MoveDirection or Vector3.new()) * h.WalkSpeed
		local k = 1 - math.exp(-dt * 10) v = Vector3.new(v.X + (want.X - v.X) * k, v.Y, v.Z + (want.Z - v.Z) * k)
	end
	v -= Vector3.new(0, G * dt, 0) p += v * dt
	if p.Y < 3 then p = Vector3.new(p.X, 3, p.Z) v = Vector3.new(v.X, math.max(v.Y, 0), v.Z) end
	root.AssemblyLinearVelocity = v root.CFrame = root.CFrame.Rotation + p
	h.FloorMaterial = if p.Y < 3.2 then Enum.Material.Plastic else Enum.Material.Air
	h.MoveDirection = h.MoveDirection
end
local DT = 1 / 30
local wins, seconds, left, hand = 0, 0, 0, 0
for i = 1, JOB.seeds do
	n = (JOB.from or 0) + i * 1000
	local list = { place(JOB.variant, Vector3.new(0, 3, 0)) }
	for k, id in JOB.heroes do table.insert(list, place(id, Vector3.new(-14 + k * 14, 3, -45))) end
	local t0, alive = now, { Variant = 1, Hero = #JOB.heroes }
	while alive.Variant > 0 and alive.Hero > 0 and now - t0 < 150 do
		now += DT sg.clock += DT
		Bots.step(DT) S.stepAbilities(DT)
		local k = 1 while k <= #later do if now >= later[k].at then table.remove(later, k).f() else k += 1 end end
		alive = { Variant = 0, Hero = 0 }
		for _, b in list do if b.body.Parent and b.body.Humanoid.Health > 0 then alive[b.team] += 1 physics(b, DT) elseif not b.gone then b.gone = true S.act(b.body, "x") b.body.Parent = nil end end
	end
	local won = alive.Hero == 0
	wins += if won then 1 elseif alive.Variant > 0 then 0.5 else 0
	seconds += now - t0
	left += if won then list[1].c.humanoid.Health / list[1].c.humanoid.MaxHealth else 0
	S.resetAll() Bots.clear() later = {} now += 10 sg.clock += 10
end
local top = {} for k, c in fx do table.insert(top, k .. "=" .. math.floor(c / JOB.seeds * 10) / 10) end table.sort(top)
print(`{JOB.variant} x {table.concat(JOB.heroes, "+")}: {math.floor(wins / JOB.seeds * 100)}% em {math.floor(seconds / JOB.seeds)}s, sobra {math.floor(left / math.max(wins, 1) * 100)}%`)
if JOB.show then print("  " .. table.concat(top, "  ")) end

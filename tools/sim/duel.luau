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
local fx, health = {}, {}
do -- other numbers for some abilities, before anybody is dressed
	-- "Sense.reflex=9": a number of the passive (Passives.SENSE)
	local Passives = require(RS.Shared.Combat.Passives)
	for path, v in JOB.tweak or {} do local k = string.match(path, "^Sense%.(%w+)") if k then assert(Passives.SENSE[k] ~= nil, path) Passives.SENSE[k] = v end end
	local Kit = require(RS.Shared.Combat.AbilityKit) local get = Kit.get
	Kit.get = function(ability, slot)
		local spec = get(ability, slot)
		for path, v in JOB.tweak or {} do local id, k = string.match(path, "(%w+)%.(%w+)") if id == ability.id then assert(spec[k] ~= nil, path) spec[k] = v end end
		return spec
	end
end
S.prepare({ FireAllClients = function(_, k, p) if k == "Swing" then fx[p.style] = (fx[p.style] or 0) + 1 elseif k == "Pose" or k == "VariantFx" then local id = k .. ":" .. tostring(p.pose or p.name) fx[id] = (fx[id] or 0) + 1
	elseif k == "Ability" and p.id then local id = "Cast:" .. p.id fx[id] = (fx[id] or 0) + 1
	elseif k == "Hit" and p.victim and p.attacker then -- how much each one took off the other, by hand or with which move
		local a, h = S.get(p.attacker), p.victim.Humanoid
		if a then local id = `Dealt:{a.id}:{if a.channel then a.channel.kind else "m1"}` fx[id] = (fx[id] or 0) + ((health[h] or h.MaxHealth) - h.Health) end
		health[h] = h.Health
	end end, FireClient = function() end }, function() return sg.clock end)
S.setHooks({ phase = function() return "Match" end, impact = function() return 0 end, sweep = function() return 0 end, pickBuildings = function(_, _, n) return if n == 2 then { { model = floor }, { model = floor } } else {} end, uproot = function() return {} end, heap = function() end, demolish = function() end })
Bots.setMode("Fight")
-- what flies meets bodies too: a body is a 4.6 tall capsule round its root
local bodies = {}
getmetatable(floor).Spherecast = function(_, from, r, d, params)
	local best, len = nil, d.Magnitude
	for body, root in bodies do
		if body.Parent and body.Humanoid.Health > 0 and not table.find(params.FilterDescendantsInstances, body) then
			local p = root.Position
			for i = 0, 8 do
				local at = from + d * (i / 8) local v = p - at
				local gap = Vector3.new(v.X, math.max(math.abs(v.Y) - 1.6, 0), v.Z).Magnitude
				if gap < 1.3 + r and (best == nil or i < best.i) then best = { i = i, Instance = root, Position = at, Normal = -d.Unit, Distance = len * i / 8 } break end
			end
		end
	end
	return best or workspace:Raycast(from, d, params)
end
local function place(id, at)
	local seat = Bots.create() local variant = V[id] ~= nil local def = table.clone(V[id] or H[id]) def.health = (JOB.health or {})[id] or def.health
	local body = Bots.load(seat, CFrame.new(at)) body.PrimaryPart = body.HumanoidRootPart bodies[body] = body.HumanoidRootPart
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
local wins, seconds, left, open = 0, 0, 0, 0 -- open: nobody won in 150 s (counts as half)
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
	if not won and alive.Variant > 0 then open += 1 end
	left += if won then list[1].c.humanoid.Health / list[1].c.humanoid.MaxHealth else 0
	S.resetAll() Bots.clear() table.clear(bodies) later = {} now += 10 sg.clock += 10
end
local top = {} for k, c in fx do table.insert(top, k .. "=" .. math.floor(c / JOB.seeds * 10) / 10) end table.sort(top)
print(`{JOB.variant} x {table.concat(JOB.heroes, "+")}: {math.floor(wins / JOB.seeds * 100)}% em {math.floor(seconds / JOB.seeds)}s, sobra {math.floor(left / math.max(wins, 1) * 100)}%{if open > 0 then `, sem fim {open} de {JOB.seeds}` else ""}`)
if JOB.show then print("  " .. table.concat(top, "  ")) end

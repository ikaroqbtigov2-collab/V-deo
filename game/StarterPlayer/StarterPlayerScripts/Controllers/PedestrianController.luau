--!strict
-- Client-only pedestrians near the camera (CityConfig.Pedestrians.MaxPC / MaxMobile).
-- They walk the sidewalk graph (CityLayout.pedGraph), stop to look at the phone or chat, cross
-- only at crosswalks while that street's traffic is on red, and run away screaming from
-- variants and from destruction (CityEvent "Panic"). Figures are pooled block people moved with
-- one BulkMoveTo per frame, the distant ones in fewer steps. No server cost, no physics.
--
-- A variant can strike them down: the attacks everyone gets from the server (CombatFx) are turned into zones by
-- PedHits, and flying low or driving over them does it too. They are thrown, lie there, fade and another one comes
-- somewhere else. Heroes never hurt them. The driver of a car somebody takes (DriverAt) gets out here and runs.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local City = Shared:WaitForChild("City")
local CityConfig = require(Shared:WaitForChild("Config"):WaitForChild("CityConfig"))
local CityLayout = require(City:WaitForChild("CityLayout"))
local CombatVfx = require(Shared:WaitForChild("Combat"):WaitForChild("CombatVfx"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local PedHits = require(City:WaitForChild("PedHits"))
local PedKit = require(City:WaitForChild("PedKit"))
local RigAnimator = require(Shared:WaitForChild("Combat"):WaitForChild("RigAnimator"))
local TrafficRules = require(City:WaitForChild("TrafficRules"))

local CarController = require(script.Parent:WaitForChild("CarController"))

local CFG = CityConfig.Pedestrians

local PedestrianController = {}

type Link = { to: number, crosswalk: boolean, axis: string? }
type Ped = {
	model: Model,
	parts: { BasePart },
	from: number,
	to: number,
	link: Link,
	t: number,
	len: number,
	lane: number,
	state: string, -- walk | pause | wait | flee | loose (off the sidewalk, running to it) | down (struck)
	pose: string,
	untilT: number,
	fleeFrom: Vector3?,
	anim: number,
	pos: Vector3,
	dir: Vector3,
	phoneShown: boolean,
	goal: Vector3?, -- loose: the place on the sidewalk they run to
	out: { from: Vector3, to: Vector3, at: number }?, -- loose: still being pulled out of a car
	blow: { root: CFrame, at: number, far: number, rise: number }?, -- down
	alpha: number,
}
type Strike = { zone: PedHits.Zone, who: Model, from: number, to: number }

local rng = Random.new()
local nodes, edges = CityLayout.pedGraph()
local links: { { Link } } = {}
for _, n in nodes do
	links[n.id] = {}
end
for _, e in edges do
	table.insert(links[e.a], { to = e.b, crosswalk = e.crosswalk, axis = e.axis })
	table.insert(links[e.b], { to = e.a, crosswalk = e.crosswalk, axis = e.axis })
end

local peds: { Ped } = {}
local folder: Folder
local maxPeds = CFG.MaxPC
local bubbles: { BillboardGui } = {}
local bubbleBusy: { [BillboardGui]: number } = {}

local function groundY(pos: Vector3): number
	local i, j = CityLayout.blockAt(pos)
	local c = CityLayout.blockCenter(i, j)
	local edge = (CityLayout.BLOCK - CityLayout.STREET) / 2
	if math.abs(pos.X - c.X) <= edge and math.abs(pos.Z - c.Z) <= edge then
		return CityLayout.SIDEWALK_TOP
	end
	return CityLayout.ROAD_TOP
end

-- Sideways offset: positive = towards the street. Keeps people between benches and lamp posts.
local function lateral(p: Ped): Vector3
	local d = p.dir
	local perp = Vector3.new(-d.Z, 0, d.X)
	local fromNode = nodes[p.from]
	local c = CityLayout.blockCenter(fromNode.i, fromNode.j)
	if perp:Dot(fromNode.pos - c) < 0 then
		perp = -perp
	end
	return perp * p.lane
end

local function setEdge(p: Ped, from: number, link: Link)
	p.from = from
	p.to = link.to
	p.link = link
	p.t = 0
	local a, b = nodes[from].pos, nodes[link.to].pos
	p.len = (b - a).Magnitude
	p.dir = if p.len > 0 then (b - a) / p.len else Vector3.new(0, 0, -1)
end

local function chooseNext(p: Ped, at: number, avoid: Vector3?): Link
	local options = links[at]
	if avoid then
		local best, bestD = options[1], -math.huge
		for _, l in options do
			local d = (nodes[l.to].pos - avoid).Magnitude
			if d > bestD then
				best, bestD = l, d
			end
		end
		return best
	end
	local choices = {}
	for _, l in options do
		if l.to ~= p.from then
			table.insert(choices, l)
		end
	end
	if #choices == 0 then
		return options[rng:NextInteger(1, #options)]
	end
	return choices[rng:NextInteger(1, #choices)]
end

local function nodesNear(center: Vector3, radius: number): { number }
	local out = {}
	for _, n in nodes do
		local d = (n.pos - center)
		if d.X * d.X + d.Z * d.Z < radius * radius then
			table.insert(out, n.id)
		end
	end
	return out
end

-- `apart`: not closer than this to `center`, so nobody appears in front of the player.
local function place(p: Ped, center: Vector3, apart: number): boolean
	local near = nodesNear(center, CFG.SpawnRadius)
	if #near == 0 then
		return false
	end
	local start = near[rng:NextInteger(1, #near)]
	for _ = 1, 8 do
		if (nodes[start].pos - center).Magnitude >= apart then
			break
		end
		start = near[rng:NextInteger(1, #near)]
	end
	local options = links[start]
	-- start on a sidewalk edge, part way along
	local sidewalk = {}
	for _, l in options do
		if not l.crosswalk then
			table.insert(sidewalk, l)
		end
	end
	setEdge(p, start, sidewalk[rng:NextInteger(1, #sidewalk)])
	p.t = rng:NextNumber() * (if apart > 0 then 0.3 * p.len else p.len)
	p.state = "walk"
	p.pose = "walk"
	p.fleeFrom, p.goal, p.out, p.blow = nil, nil, nil, nil
	return true
end

local function newPed(): Ped
	local look = PedKit.randomLook(rng)
	local model, parts = PedKit.build(look)
	model.Parent = folder
	local p: Ped = {
		model = model,
		parts = parts,
		from = 1,
		to = 1,
		link = { to = 1, crosswalk = false },
		t = 0,
		len = 1,
		lane = rng:NextNumber(-0.4, 0.5),
		state = "walk",
		pose = "walk",
		untilT = 0,
		fleeFrom = nil,
		anim = rng:NextNumber() * 10,
		pos = Vector3.zero,
		dir = Vector3.new(0, 0, -1),
		phoneShown = false,
		goal = nil,
		out = nil,
		blow = nil,
		alpha = 1,
	}
	return p
end

-- Speech bubbles (pooled) --------------------------------------------------------------------

local function say(p: Ped, text: string)
	local now = os.clock()
	local free: BillboardGui? = nil
	for _, b in bubbles do
		if (bubbleBusy[b] or 0) < now then
			free = b
			break
		end
	end
	if free == nil then
		if #bubbles >= 8 then
			return
		end
		local b = Instance.new("BillboardGui")
		b.Size = UDim2.fromScale(5, 1.6)
		b.StudsOffset = Vector3.new(0, 2.2, 0)
		b.MaxDistance = 140
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundColor3 = Color3.new(1, 1, 1)
		label.TextColor3 = Color3.fromRGB(30, 30, 35)
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.4, 0)
		corner.Parent = label
		label.Parent = b
		b.Parent = folder
		table.insert(bubbles, b)
		free = b
	end
	local bubble = free :: BillboardGui
	bubble.Adornee = p.parts[2]
	local bubbleText = bubble:FindFirstChild("Text") :: TextLabel
	bubbleText.Text = text
	bubble.Enabled = true
	bubbleBusy[bubble] = now + 2
	task.delay(2, function()
		if (bubbleBusy[bubble] or 0) <= os.clock() + 0.01 then
			bubble.Enabled = false
		end
	end)
end

-- Behaviour ------------------------------------------------------------------------------------

local function flee(p: Ped, from: Vector3)
	if p.state == "down" or p.state == "loose" then
		return
	end
	local first = p.state ~= "flee"
	p.state = "flee"
	p.pose = "panic"
	p.fleeFrom = from
	p.untilT = os.clock() + CFG.FleeSeconds
	-- turn around if the danger is ahead
	if (nodes[p.to].pos - from).Magnitude < (nodes[p.from].pos - from).Magnitude then
		local back = { to = p.from, crosswalk = p.link.crosswalk, axis = p.link.axis }
		local t = p.t
		setEdge(p, p.to, back)
		p.t = math.max(0, p.len - t)
	end
	if first and rng:NextNumber() < 0.6 then
		say(p, CFG.ScreamLines[rng:NextInteger(1, #CFG.ScreamLines)])
	end
end

-- A fast car someone drives: people in its way run.
local nextLook = 0
local function clearTheRoad()
	local now = os.clock()
	if now < nextLook then
		return
	end
	nextLook = now + 0.2
	local dynamic = Workspace:FindFirstChild("CityDynamic")
	for _, m in if dynamic then dynamic:GetChildren() else {} do
		local body = if m:IsA("Model") and m:GetAttribute("Driven") then m.PrimaryPart else nil
		if body then
			local v = body.AssemblyLinearVelocity
			local speed = Vector3.new(v.X, 0, v.Z).Magnitude
			if speed > 18 then
				local ahead = body.Position + Vector3.new(v.X, 0, v.Z) * 0.45
				for _, p in peds do
					if p.state ~= "flee" and (p.pos - ahead).Magnitude < 14 + speed * 0.3 then
						flee(p, body.Position)
					end
				end
			end
		end
	end
end

-- Struck down by a variant --------------------------------------------------------------------------

local function fade(p: Ped, alpha: number)
	if p.alpha == alpha then
		return
	end
	p.alpha = alpha
	for k = 1, 7 do
		p.parts[k].Transparency = 1 - alpha
	end
end

local walls = RaycastParams.new()
walls.FilterType = Enum.RaycastFilterType.Include

-- `push`: the way they are thrown, `power`: 1 = the page's throw.
local function strike(p: Ped, push: Vector3, power: number)
	if p.state == "down" then
		return
	end
	local reach = PedKit.thrown(2)
	local far = power
	local city = Workspace:FindFirstChild("City")
	if city then
		walls.FilterDescendantsInstances = { city }
		local wall = Workspace:Raycast(p.pos, push * (reach * power + 2), walls)
		if wall then
			far = math.max(wall.Distance - 2.4, 0) / reach
		end
	end
	local land = p.pos + push * reach * far
	p.state = "down"
	p.goal, p.out = nil, nil
	p.blow = { root = CFrame.lookAt(p.pos, p.pos - push), at = os.clock(), far = far, rise = groundY(land) + PedKit.FEET - p.pos.Y }
	if p.phoneShown then
		p.phoneShown = false
		p.parts[8].Transparency = 1
	end
	CombatVfx.burst(p.pos, Color3.fromRGB(150, 146, 138), false)
	PedestrianController.panic(p.pos, 45)
end

local strikes: { Strike } = {}

local function onFx(kind: string, payload: any)
	local who = type(payload) == "table" and payload.who
	if typeof(who) ~= "Instance" or not who:IsA("Model") or who:GetAttribute("Team") ~= "Variant" then
		return
	end
	local zone = PedHits.zone(kind, payload)
	if zone and #strikes < 24 then
		local t = os.clock() + zone.after
		table.insert(strikes, { zone = zone, who = who, from = t, to = t + zone.seconds })
	end
end

local function rootOf(model: Model): BasePart?
	return model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function sweep(at: Vector3, radius: number, look: Vector3, burst: boolean, power: number)
	for _, p in peds do
		if p.state ~= "down" and (p.pos - at).Magnitude <= radius then
			strike(p, PedHits.push(p.pos, at, look, burst), power)
		end
	end
end

local variants: { Model } = {} -- refreshed by scanVariants

local function checkStrikes(clock: number)
	for i = #strikes, 1, -1 do
		local s = strikes[i]
		if clock < s.from then
			continue
		end
		local z = s.zone
		local root = rootOf(s.who)
		local look = if root then root.CFrame.LookVector else Vector3.zAxis
		local at: Vector3? = z.at
		if z.car then
			local body = z.car.PrimaryPart
			at = if body and body.AssemblyLinearVelocity.Magnitude > 25 then body.Position else nil
			look = if body then body.AssemblyLinearVelocity else look
		elseif at == nil and root and z.offset then
			at = (CFrame.lookAt(root.Position, root.Position + Vector3.new(look.X, 0, look.Z) + Vector3.new(0, 0, 1e-4)) * CFrame.new(z.offset)).Position
		end
		if at then
			sweep(at, z.radius, look, z.burst, if z.burst then 1.25 else 1)
		end
		if clock >= s.to then
			table.remove(strikes, i)
		end
	end
	for _, model in variants do
		local root = rootOf(model)
		if root and model.Parent then
			local v = root.AssemblyLinearVelocity
			local radius = PedHits.ram(v, model:GetAttribute("Flying") == true, model:GetAttribute("Driving") == true)
			if radius > 0 then
				sweep(root.Position + v * 0.03, radius, v, false, math.clamp(v.Magnitude / 60, 0.7, 1.5))
			end
		end
	end
end

-- The driver of a taken car ---------------------------------------------------------------------------

-- The closest place of a sidewalk: where on which edge.
local function nearestSidewalk(pos: Vector3): (number, Link, number, Vector3)
	local best = math.huge
	local a, link, t, at = 1, links[1][1], 0, nodes[1].pos
	for id, list in links do
		for _, l in list do
			if not l.crosswalk and l.to > id then
				local from, to = nodes[id].pos, nodes[l.to].pos
				local d = to - from
				local k = math.clamp((pos - from):Dot(d.Unit), 0, d.Magnitude)
				local spot = from + d.Unit * k
				local dist = (spot - pos).Magnitude
				if dist < best then
					best, a, link, t, at = dist, id, l, k, spot
				end
			end
		end
	end
	return a, link, t, at
end

local known: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- Gets out at `car` (where it was taken), by the door on `side`, and runs for the sidewalk.
function PedestrianController.driverOut(id: string, car: CFrame, side: number)
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else car.Position
	local p: Ped? = nil
	local far = -1
	for _, other in peds do -- the farthest one becomes the driver
		local d = (other.pos - eye).Magnitude
		if other.state ~= "down" and other.state ~= "loose" and d > far then
			p, far = other, d
		end
	end
	if p == nil or (car.Position - eye).Magnitude > CFG.DespawnRadius then
		return
	end
	PedKit.dress(p.parts, PedKit.lookOf(id))
	local function ground(at: Vector3): Vector3
		return Vector3.new(at.X, groundY(at) + PedKit.FEET, at.Z)
	end
	local beside = ground(car * Vector3.new(side * 5.2, 0, 1.2))
	local _, _, _, goal = nearestSidewalk(beside + car.RightVector * side * 4)
	p.state = "loose"
	p.pose = "panic"
	p.fleeFrom = car.Position
	p.out = { from = car * Vector3.new(side * 1.2, 0.6, -0.4), to = beside, at = os.clock() }
	p.goal = ground(goal)
	p.pos = car.Position
	say(p, CFG.DriverLines[rng:NextInteger(1, #CFG.DriverLines)])
end

local function takenCars()
	local dynamic = Workspace:FindFirstChild("CityDynamic")
	for _, m in if dynamic then dynamic:GetChildren() else {} do
		if m:IsA("Model") and not known[m] then
			known[m] = true
			local at, taken = m:GetAttribute("DriverAt"), m:GetAttribute("TakenAt")
			if typeof(at) == "CFrame" and type(taken) == "number" and Workspace:GetServerTimeNow() - taken < 3 then
				PedestrianController.driverOut(tostring(m:GetAttribute("VehicleId")), at, CarController.wayOut(m))
			end
		end
	end
end

-- Off the sidewalk graph: out of the car, then straight to the sidewalk.
local OUT = 0.42 -- seconds from the seat to the street
local function runLoose(p: Ped, dt: number, clock: number)
	local out, goal = p.out, p.goal :: Vector3
	if out then
		local k = math.clamp((clock - out.at) / OUT, 0, 1)
		p.pos = out.from:Lerp(out.to, k * (2 - k))
		p.dir = PedHits.push(out.to, out.from, Vector3.zAxis, true)
		if k >= 1 then
			p.out = nil
		end
		return
	end
	local way = goal - p.pos
	local step = CFG.RunSpeed * dt
	if way.Magnitude <= step then
		local from, link, t = nearestSidewalk(goal)
		setEdge(p, from, link)
		p.t = t
		p.state = "walk" -- so that flee() starts them off
		p.goal = nil
		flee(p, p.fleeFrom or p.pos)
		return
	end
	p.dir = way.Unit
	p.pos += p.dir * step
	p.pos = Vector3.new(p.pos.X, groundY(p.pos) + PedKit.FEET, p.pos.Z)
end

function PedestrianController.panic(pos: Vector3, radius: number)
	for _, p in peds do
		if (p.pos - pos).Magnitude <= radius then
			flee(p, pos)
		end
	end
end

local function canCross(axis: string?, len: number): boolean
	if axis == nil then
		return true
	end
	local now = Workspace:GetServerTimeNow()
	if TrafficRules.light(axis, now) ~= "Red" then
		return false
	end
	-- enough red left to cross before that street turns green
	return TrafficRules.waitForGreen(axis, now) >= len / CFG.WalkSpeed + 1
end

local function arrive(p: Ped)
	local at = p.to
	local nextLink = chooseNext(p, at, if p.state == "flee" then p.fleeFrom else nil)
	setEdge(p, at, nextLink)
	if p.state == "flee" then
		return
	end
	if nextLink.crosswalk and not canCross(nextLink.axis, p.len) then
		p.state = "wait"
		p.pose = "idle"
		return
	end
	if rng:NextNumber() < CFG.PauseChance and not nextLink.crosswalk then
		p.state = "pause"
		local roll = rng:NextNumber()
		p.pose = if roll < 0.4 then "phone" elseif roll < 0.7 then "chat" else "idle"
		p.untilT = os.clock() + rng:NextNumber(CFG.PauseSeconds[1], CFG.PauseSeconds[2])
	end
end

local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}
local poseBuffer: { CFrame } = {}

local frame = 0
local function update(dt: number)
	frame += 1
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local camPos = camera.CFrame.Position
	local clock = os.clock()
	-- fill up / recycle
	while #peds < maxPeds do
		local p = newPed()
		if not place(p, camPos, 0) then
			p.model:Destroy()
			break
		end
		table.insert(peds, p)
	end
	clearTheRoad()
	takenCars()
	checkStrikes(clock)
	table.clear(moveParts)
	table.clear(moveCFrames)
	local ahead = camera.CFrame.LookVector
	for i, p in peds do
		local blow = p.blow
		if blow then
			local since = clock - blow.at
			local gone = (since - CFG.LieSeconds) / 0.8
			if gone < 1 then
				fade(p, 1 - math.clamp(gone, 0, 1))
				local fall = math.clamp(since / PedKit.AIR, 0, 1)
				PedKit.hit(blow.root + Vector3.new(0, blow.rise * fall, 0), since, blow.far, poseBuffer)
				for k = 1, 7 do
					table.insert(moveParts, p.parts[k])
					table.insert(moveCFrames, poseBuffer[k])
				end
				continue
			end
			place(p, camPos, CFG.BirthRange)
			PedKit.dress(p.parts, PedKit.randomLook(rng)) -- somebody else
			fade(p, 1)
		elseif (p.pos - camPos).Magnitude > CFG.DespawnRadius and p.pos ~= Vector3.zero then
			place(p, camPos, CFG.BirthRange)
		end
		local speed = 0
		if p.state == "walk" then
			speed = CFG.WalkSpeed
		elseif p.state == "flee" then
			speed = CFG.RunSpeed
			if clock >= p.untilT then
				p.state = "walk"
				p.pose = "walk"
				p.fleeFrom = nil
			end
		elseif p.state == "pause" then
			if clock >= p.untilT then
				p.state = "walk"
				p.pose = "walk"
			end
		elseif p.state == "wait" then
			if canCross(p.link.axis, p.len) then
				p.state = "walk"
				p.pose = "walk"
			end
		end
		if p.state == "loose" then
			runLoose(p, dt, clock)
			speed = CFG.RunSpeed
		elseif speed > 0 then
			p.t += speed * dt
			if p.t >= p.len then
				local over = p.t - p.len
				arrive(p)
				if p.state == "walk" or p.state == "flee" then
					p.t = math.min(over, p.len)
				end
			end
		end
		if p.state ~= "loose" then
			local flat = nodes[p.from].pos + p.dir * p.t + lateral(p)
			p.pos = Vector3.new(flat.X, groundY(flat) + PedKit.FEET, flat.Z)
		end
		p.anim += dt * (if speed > 0 then speed / CFG.WalkSpeed else 1)
		-- far away or out of sight: fewer steps
		local off = p.pos - camPos
		local every = if off:Dot(ahead) < -12 then 8 elseif off.Magnitude > CFG.FullRange then 3 else 1
		if (frame + i) % every ~= 0 then
			continue
		end
		local face = p.dir
		if p.state == "wait" or p.pose == "chat" then
			face = Vector3.new(p.dir.X, 0, p.dir.Z)
		end
		local root = CFrame.lookAt(p.pos, p.pos + face)
		local pose = if speed > 0 then (if p.state == "flee" or p.state == "loose" then "panic" else "walk") else p.pose
		PedKit.pose(root, pose, p.anim, poseBuffer)
		local wantPhone = pose == "phone"
		if wantPhone ~= p.phoneShown then
			p.phoneShown = wantPhone
			p.parts[8].Transparency = if wantPhone then 0 else 1
		end
		for k, part in p.parts do
			if k < 8 or wantPhone then
				table.insert(moveParts, part)
				table.insert(moveCFrames, poseBuffer[k])
			end
		end
	end
	if #moveParts > 0 then
		local ok = pcall(function()
			Workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end)
		if not ok then
			for k, part in moveParts do
				part.CFrame = moveCFrames[k]
			end
		end
	end
end

-- Variants nearby scare people (checked a few times a second).
local function scanVariants()
	table.clear(variants)
	for character in RigAnimator.tracked() do
		if character.Parent and character:GetAttribute("Team") == "Variant" then
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			local root = rootOf(character)
			if root and humanoid and humanoid.Health > 0 then
				table.insert(variants, character)
				for _, p in peds do
					if p.state ~= "flee" and (p.pos - root.Position).Magnitude <= CFG.FleeRadius then
						flee(p, root.Position)
					end
				end
			end
		end
	end
end

function PedestrianController.count(): number
	return #peds
end

function PedestrianController.start()
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		maxPeds = CFG.MaxMobile
	end
	folder = Instance.new("Folder")
	folder.Name = "ClientPedestrians"
	folder.Parent = Workspace
	RunService.Heartbeat:Connect(function(dt)
		update(math.min(dt, 0.1))
	end)
	Net.get("CityEvent").OnClientEvent:Connect(function(kind: string, payload: any)
		if kind == "Panic" and type(payload) == "table" and typeof(payload.pos) == "Vector3" then
			PedestrianController.panic(payload.pos, tonumber(payload.radius) or 60)
		end
	end)
	Net.get("CombatFx").OnClientEvent:Connect(onFx)
	task.spawn(function()
		while true do
			task.wait(0.3)
			scanVariants()
		end
	end)
end

-- For edit-mode checks.
PedestrianController.test = {
	begin = function(parent: Folder, most: number)
		folder, maxPeds = parent, most
	end,
	update = update,
	fx = onFx,
	peds = peds,
}

return PedestrianController

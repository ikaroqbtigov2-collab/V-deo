--!strict
-- Client-only pedestrians near the camera (CityConfig.Pedestrians.MaxPC / MaxMobile).
-- They walk the sidewalk graph (CityLayout.pedGraph), stop to look at the phone or chat, cross
-- only at crosswalks while that street's traffic is on red, and run away screaming from
-- variants and from destruction (CityEvent "Panic"). Figures are pooled block people moved with
-- one BulkMoveTo per frame. No server cost, no physics.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local City = Shared:WaitForChild("City")
local CityConfig = require(Shared:WaitForChild("Config"):WaitForChild("CityConfig"))
local CityLayout = require(City:WaitForChild("CityLayout"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local PedKit = require(City:WaitForChild("PedKit"))
local TrafficRules = require(City:WaitForChild("TrafficRules"))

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
	state: string, -- walk | pause | wait | flee
	pose: string,
	untilT: number,
	fleeFrom: Vector3?,
	anim: number,
	pos: Vector3,
	dir: Vector3,
	phoneShown: boolean,
}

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

local function place(p: Ped, center: Vector3): boolean
	local near = nodesNear(center, CFG.SpawnRadius)
	if #near == 0 then
		return false
	end
	local start = near[rng:NextInteger(1, #near)]
	local options = links[start]
	-- start on a sidewalk edge, part way along
	local sidewalk = {}
	for _, l in options do
		if not l.crosswalk then
			table.insert(sidewalk, l)
		end
	end
	setEdge(p, start, sidewalk[rng:NextInteger(1, #sidewalk)])
	p.t = rng:NextNumber() * p.len
	p.state = "walk"
	p.pose = "walk"
	p.fleeFrom = nil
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

local function update(dt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local camPos = camera.CFrame.Position
	local clock = os.clock()
	-- fill up / recycle
	while #peds < maxPeds do
		local p = newPed()
		if not place(p, camPos) then
			p.model:Destroy()
			break
		end
		table.insert(peds, p)
	end
	clearTheRoad()
	table.clear(moveParts)
	table.clear(moveCFrames)
	for _, p in peds do
		if (p.pos - camPos).Magnitude > CFG.DespawnRadius and p.pos ~= Vector3.zero then
			place(p, camPos)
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
		if speed > 0 then
			p.t += speed * dt
			if p.t >= p.len then
				local over = p.t - p.len
				arrive(p)
				if p.state == "walk" or p.state == "flee" then
					p.t = math.min(over, p.len)
				end
			end
		end
		local a = nodes[p.from].pos
		local flat = a + p.dir * p.t + lateral(p)
		local y = groundY(flat) + PedKit.FEET
		p.pos = Vector3.new(flat.X, y, flat.Z)
		local face = p.dir
		if p.state == "wait" or p.pose == "chat" then
			face = Vector3.new(p.dir.X, 0, p.dir.Z)
		end
		local root = CFrame.lookAt(p.pos, p.pos + face)
		p.anim += dt * (if speed > 0 then speed / CFG.WalkSpeed else 1)
		local pose = if speed > 0 then (if p.state == "flee" then "panic" else "walk") else p.pose
		PedKit.pose(root, pose, p.anim, poseBuffer)
		local wantPhone = pose == "phone"
		if wantPhone ~= p.phoneShown then
			p.phoneShown = wantPhone
			p.parts[8].Transparency = if wantPhone then 0 else 1
		end
		for k, part in p.parts do
			table.insert(moveParts, part)
			table.insert(moveCFrames, poseBuffer[k])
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
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Team") == "Variant" and player:GetAttribute("Alive") == true then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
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
	task.spawn(function()
		while true do
			task.wait(0.3)
			scanVariants()
		end
	end)
end

return PedestrianController

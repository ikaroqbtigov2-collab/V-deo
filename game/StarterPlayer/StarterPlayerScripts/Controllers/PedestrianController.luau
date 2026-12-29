--!strict
-- Draws the people of the city. Everybody sees the same ones: PedRules says where each person is at this moment of the
-- server's clock, and PedestrianService tells what the scared, the hurt and the ones who help are doing (remote PedEvent).
-- This machine only picks the ones to draw (CityConfig.Pedestrians: the closest MaxPC / MaxMobile, a few of them with all the details),
-- blends their movements and moves the limbs with one BulkMoveTo per frame, the distant ones in fewer steps.
-- What is only seen here, on nobody's clock: heads that turn to whoever passes, a step aside not to bump into people, and
-- what they shout. No physics, and nothing is asked of the server.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local City = Shared:WaitForChild("City")
local CityConfig = require(Shared:WaitForChild("Config"):WaitForChild("CityConfig"))
local DrivePose = require(Shared:WaitForChild("Combat"):WaitForChild("DrivePose"))
local CombatVfx = require(Shared:WaitForChild("Combat"):WaitForChild("CombatVfx"))
local SoundKit = require(Shared:WaitForChild("Audio"):WaitForChild("SoundKit"))
local Quality = require(Shared:WaitForChild("Util"):WaitForChild("Quality"))
local SettingsController = require(script.Parent:WaitForChild("SettingsController"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local PedKit = require(City:WaitForChild("PedKit"))
local PedRules = require(City:WaitForChild("PedRules"))

local CFG = CityConfig.Pedestrians
local BLEND = 0.24 -- seconds from one movement to the next
local SLOW: { [string]: number } = { -- or more, into these
	crawl = 0.9, sit = 0.8, limp = 0.4, hide = 0.34, cower = 0.3, help = 0.6, look = 0.38, window = 0.5, talk = 0.5, stand = 0.4, phone = 0.45,
	film = 0.55, call = 0.6, walk = 0.32, down = 0.1, hit = 0.08, startle = 0.09,
}
local STILL: { [string]: boolean } = { -- in place: the distant ones move in fewer steps
	stand = true, phone = true, window = true, talk = true, look = true, film = true, hide = true, cower = true, sit = true, lie = true, help = true, call = true,
}
local CALM: { [string]: boolean } = { walk = true, stand = true, phone = true, window = true, talk = true, film = false }
local PER_FRAME = 45 -- people looked at each frame to find the closest ones
local SPARE = 6 -- idle figures kept for each look

local PedestrianController = {}

type Drawn = {
	id: number,
	fig: PedKit.Figure?,
	near: boolean, -- wants all the details
	off: number, -- 0..1, their own rhythm
	texting: boolean, -- walks looking at the phone
	pos: Vector3,
	yaw: number,
	mode: string,
	since: number, -- of the State
	begun: number, -- os.clock() of the last change of movement
	from: PedKit.Frames?, -- the pose it blends from
	last: PedKit.Frames?,
	slip: Vector3, -- what is left of a jump the server's news caused
	drawnAt: number,
	state: any, -- the State already shown
	gaze: number, -- the head, radians to the left
	aside: number, -- studs to their right, not to bump into somebody
	spoke: number, -- os.clock()
}

local states: { [number]: PedRules.State } = {}
local extras: { [number]: PedRules.Extra } = {}
local drawn: { [number]: Drawn } = {}
local folder: Folder
local maxPeds, maxNear = CFG.MaxPC, CFG.NearPC
local range = CFG.Range -- or less: "Distância de desenho"
local serverNow: () -> number = function()
	return Workspace:GetServerTimeNow()
end

-- Figures (pooled by look and level) -----------------------------------------------------------------------------

local pool: { [string]: { PedKit.Figure } } = {}

local function giveBack(fig: PedKit.Figure)
	PedKit.showPhone(fig, false)
	PedKit.fade(fig, 1)
	fig.model.Parent = nil
	local key = `{fig.look.model}{fig.level}`
	pool[key] = pool[key] or {}
	if #pool[key] < (if fig.level == "near" then 2 else SPARE) then
		table.insert(pool[key], fig)
	else
		fig.model:Destroy()
	end
end

-- A detailed body is some seventy parts: one at a time, a few parts per frame. Until it is ready the light one stays.
local making = false
local function make(look: PedKit.Look)
	if making then
		return
	end
	making = true
	task.spawn(function()
		local fig = PedKit.build(look, "near", false, task.wait)
		making = false
		giveBack(fig)
	end)
end

local function borrow(look: PedKit.Look, level: string): PedKit.Figure
	local list = pool[`{look.model}{level}`]
	local fig = if list then table.remove(list) else nil
	if fig == nil then
		fig = PedKit.build(look, level)
	end
	local ready = fig :: PedKit.Figure
	PedKit.dress(ready, look.paint)
	ready.model.Parent = folder
	return ready
end

-- Speech bubbles (pooled) --------------------------------------------------------------------

local bubbles: { BillboardGui } = {}
local bubbleBusy: { [BillboardGui]: number } = {}

local function say(d: Drawn, text: string)
	local fig = d.fig
	local now = os.clock()
	local free: BillboardGui? = nil
	for _, b in bubbles do
		if (bubbleBusy[b] or 0) < now then
			free = b
			break
		end
	end
	if fig == nil then
		return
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
	bubble.Adornee = fig.roots[2]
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

-- Who is drawn -------------------------------------------------------------------------------------------------

local function whereIs(id: number, now: number): (Vector3, Vector3, string, number, number)
	local extra = extras[id]
	if extra then
		return PedRules.extraWhere(extra, now)
	end
	return PedRules.where(id, states[id], now)
end

local function drop(id: number)
	local d = drawn[id]
	if d then
		drawn[id] = nil
		if d.fig then
			giveBack(d.fig)
		end
	end
end

local function add(id: number, near: boolean)
	local extra = extras[id]
	local off = if extra then id * 0.37 % 1 else PedRules.route(id).off
	local st: PedRules.State? = if extra then extra.state else states[id]
	drawn[id] = {
		id = id, fig = nil, near = near, off = off, texting = off * 17 % 1 < 0.16, pos = Vector3.zero, yaw = 0, mode = "", since = 0,
		begun = -1, from = nil, last = nil, slip = Vector3.zero, drawnAt = 0, state = if st and serverNow() - st.at > 0.5 then st else nil, gaze = 0, aside = 0, spoke = -100,
	}
end

-- The people around the camera are looked at a few per frame; at the end of a round the closest ones stay.
type Found = { id: number, d: number }
local queue: { number } = {}
local found: { Found } = {}
local cursor = 1
local nextBody: number? = nil -- the closest one still waiting for a detailed body

local function choose(camPos: Vector3)
	for id, extra in extras do
		if serverNow() > PedRules.extraEnd(extra) then
			extras[id] = nil
			drop(id)
		end
	end
	table.sort(found, function(a, b)
		return a.d < b.d
	end)
	local keep: { [number]: boolean } = {}
	local close = 0
	nextBody = nil
	for k = 1, math.min(#found, maxPeds) do
		local f = found[k]
		keep[f.id] = true
		local old = drawn[f.id]
		local near = close < maxNear and f.d < CFG.NearRange + (if old and old.near then 6 else 0)
		close += if near then 1 else 0
		if near and nextBody == nil and not (old and old.fig and old.fig.level == "near") then
			nextBody = f.id
		end
		if old then
			old.near = near
		else
			add(f.id, near)
		end
	end
	for id in drawn do
		if not keep[id] and extras[id] == nil then
			drop(id)
		end
	end
	for id, extra in extras do
		local out = (extra.points[1] - camPos).Magnitude > range
		if out then
			drop(id)
		elseif drawn[id] == nil then
			add(id, true)
		end
	end
end

local function look(camPos: Vector3, now: number, most: number)
	for _ = 1, most do
		local id = queue[cursor]
		if id == nil then
			choose(camPos)
			queue, cursor = PedRules.ids(camPos, range), 1
			table.clear(found)
			return
		end
		cursor += 1
		local pos, _, mode = PedRules.where(id, states[id], now)
		local d = (pos - camPos).Magnitude - (if drawn[id] then 8 else 0) -- no flicker at the edge
		if d < range and mode ~= "gone" then
			table.insert(found, { id = id, d = d })
		end
	end
end

-- Movement ----------------------------------------------------------------------------------------------------------

local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}

local function lerpFrames(a: PedKit.Frames, b: PedKit.Frames, k: number): PedKit.Frames
	local out = {}
	for i = 1, 6 do
		out[i] = a[i]:Lerp(b[i], k)
	end
	return out
end

-- The server's news about somebody: the body goes from where it was seen to where it is, and reacts.
local function react(d: Drawn, st: PedRules.State, pos: Vector3)
	d.state = st
	if d.drawnAt > 0 then
		local jump = d.pos - pos
		d.slip = if jump.Magnitude < 14 and st.kind ~= "back" then jump else Vector3.zero
	end
	if st.kind == "down" or (st.steps[1] and st.steps[1].act == "hit") then
		CombatVfx.burst(pos, Color3.fromRGB(150, 146, 138), false)
	elseif st.steps[1] and st.steps[1].act == "startle" then
		SoundKit.play("Scream", pos)
	end
end

-- What they say when they begin to do something: some of them, and not all the time.
local function speak(d: Drawn, act: string, bones: number)
	local clock = os.clock()
	local lines = CFG.Lines :: any
	local list = lines[act]
	if act == "writhe" or act == "sit" or act == "crawl" then
		local B = PedRules.BONES
		list = if bit32.band(bones, B.LeftLeg + B.RightLeg) ~= 0 then lines.leg elseif bit32.band(bones, B.LeftArm + B.RightArm) ~= 0 then lines.arm else lines.ribs
	end
	if list == nil or clock - d.spoke < 5 or (d.off * 31 + clock * 0.13) % 1 > CFG.Lines.Share then
		return
	end
	d.spoke = clock
	say(d, list[math.floor(d.off * 97 + clock) % #list + 1])
end

-- Who else is on the sidewalk: the fighters close to the camera, once per frame.
local passers: { Vector3 } = {}
local function lookAround(camPos: Vector3)
	table.clear(passers)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - camPos).Magnitude < 90 then
			table.insert(passers, root.Position)
		end
	end
end

-- Whoever comes the other way makes them step aside; whoever passes makes them turn the head.
local function notice(d: Drawn, pos: Vector3, dir: Vector3, mode: string, dt: number, clock: number)
	local right = Vector3.new(-dir.Z, 0, dir.X)
	local push, gaze = 0, 0
	if mode == "walk" or mode == "hurry" then
		local function meet(other: Vector3, share: number)
			local off = other - pos
			local ahead, side = off:Dot(dir), off:Dot(right)
			if ahead > -1.6 and ahead < 6.5 and math.abs(side) < 2.5 and math.abs(off.Y) < 5 then
				local close = 1 - math.max(ahead, 0) / 6.5
				push -= (if side >= 0 then 1 else -1) * (2.5 - math.abs(side)) * share * close * (2 - close)
			end
		end
		for _, at in passers do
			meet(at, 1)
		end
		for id, other in drawn do
			if id ~= d.id and other.drawnAt > 0 then
				meet(other.pos, 0.55)
			end
		end
	end
	if CALM[mode] or mode == "look" then
		local best = 17
		for _, at in passers do
			local off = at - pos
			local far = off.Magnitude
			if far < best and off:Dot(dir) > -far * 0.35 then
				best = far
				gaze = math.atan2(off.X * dir.Z - off.Z * dir.X, off:Dot(dir))
			end
		end
		if best == 17 and mode == "walk" and not d.texting then -- something in a window, or across the street
			local w = math.sin(clock * 0.31 + d.off * 50)
			gaze = if math.abs(w) > 0.72 then math.sign(w) * 0.75 else 0
		end
	elseif mode == "run" then -- a look back over the shoulder
		local w = math.sin(clock * 1.7 + d.off * 40)
		gaze = if w > 0.62 then (if d.off < 0.5 then 1.05 else -1.05) else 0
	end
	d.aside += (math.clamp(push, -1.1, 1.1) - d.aside) * (1 - math.exp(-dt * 4.5))
	d.gaze += (math.clamp(gaze, -1.1, 1.1) - d.gaze) * (1 - math.exp(-dt * 6))
	return right
end

local builds = 0 -- figures made in this frame
local function dressUp(d: Drawn): PedKit.Figure?
	local level = if d.near then "near" else "far"
	local fig = d.fig
	local extra = extras[d.id]
	local who = if extra then extra.look else PedRules.lookOf(d.id, states[d.id])
	if fig and fig.level == level and fig.look.model == who.model then
		PedKit.dress(fig, who.paint)
		return fig
	end
	local ready = pool[`{who.model}{level}`]
	if ready == nil or #ready == 0 then
		if level == "near" then
			if extra or d.id == nextBody then
				make(who)
			end
			if fig and fig.look.model == who.model then
				return fig
			end
			level = "far"
		end
		ready = pool[`{who.model}{level}`]
		if ready == nil or #ready == 0 then
			if builds >= 2 then
				return fig
			end
			builds += 1
		end
	end
	if fig then
		giveBack(fig)
	end
	local new = borrow(who, level)
	d.fig = new
	return new
end

local function show(d: Drawn, now: number, clock: number)
	local pos, dir, mode, along, since = whereIs(d.id, now)
	local extra = extras[d.id]
	local st: PedRules.State? = if extra then extra.state else states[d.id]
	local bones = if st then st.bones else 0
	if st and st ~= d.state then
		react(d, st, pos)
	end
	local first = d.drawnAt == 0
	local dt = if first then 1 else clock - d.drawnAt
	d.drawnAt = clock
	d.slip *= math.exp(-dt * 7)
	local alpha = 1
	if mode == "gone" then
		alpha = 0
	elseif mode == "down" and st then
		alpha = math.clamp((PedRules.lasts(st.drop) - since) / PedRules.FADE, 0, 1)
	elseif extra then
		alpha = math.clamp((PedRules.extraEnd(extra) - now) / PedRules.FADE, 0, 1)
	elseif st and st.kind == "back" then
		alpha = math.clamp(since / PedRules.FADE, 0, 1)
	end
	local fig = dressUp(d)
	if fig == nil then
		return
	end
	PedKit.fade(fig, alpha)
	-- the way they face turns with them, except in the air
	local yaw = math.atan2(-dir.X, -dir.Z)
	local turn = (yaw - d.yaw + math.pi) % (2 * math.pi) - math.pi
	d.yaw = if first or mode == "down" or mode == "pull" or mode == "hit" or mode == "lie"
		then yaw
		else d.yaw + turn * (1 - math.exp(-dt * (if mode == "run" then 13 elseif mode == "startle" then 16 elseif mode == "crawl" or mode == "sit" then 3.5 else 7)))
	local right = notice(d, pos, dir, mode, dt, clock)
	local walkingPhone = mode == "walk" and d.texting and bones == 0
	local pose = if walkingPhone then "text" else mode
	if pose ~= d.mode then
		-- where the throw ends is where the lying begins
		local landed = d.mode == "hit"
		d.from, d.begun = if first or landed then nil else d.last, clock
		d.slip = if landed then Vector3.zero else d.slip
		d.mode = pose
		if d.fig and not first then
			speak(d, mode, bones)
		end
	end
	local frames: PedKit.Frames
	local act = PedKit.act(mode, since, d.off, bones, along)
	if (mode == "down" or mode == "hit") and st then
		frames = PedKit.hit(since, st.far, st.drop)
	elseif act then
		frames = act
	elseif mode == "pull" and extra and extra.pull then
		local seat = DrivePose.of(extra.kind)
		frames = {}
		PedKit.fromPose((CFrame.new(pos) * CFrame.Angles(0, yaw, 0)):ToObjectSpace(extra.pull * seat.SEAT), seat.pulled(since), frames)
	elseif mode == "run" or mode == "walk" or mode == "hurry" then
		frames = PedKit.step(if mode == "hurry" then "walk" else pose, along)
	elseif d.near then
		frames = PedKit.stand(clock, d.off, mode == "phone")
	else
		frames = PedKit.idle(clock, d.off, mode == "phone")
	end
	if act == nil and bones > 0 and mode ~= "hit" and mode ~= "down" then
		frames = PedKit.nurse(frames, bones)
	end
	if d.near and math.abs(d.gaze) > 0.02 and not walkingPhone and mode ~= "phone" then
		frames = PedKit.glance(frames, d.gaze)
	end
	local from = d.from
	if from then
		local k = (clock - d.begun) / (SLOW[mode] or BLEND)
		if k >= 1 then
			d.from = nil
		else
			frames = lerpFrames(from, frames, k * k * (3 - 2 * k))
		end
	end
	d.last = frames
	PedKit.showPhone(fig, walkingPhone or mode == "phone" or mode == "film" or mode == "call")
	d.pos = pos + d.slip + right * d.aside
	PedKit.move(fig, CFrame.new(d.pos) * CFrame.Angles(0, d.yaw, 0), frames, moveParts, moveCFrames)
end

-- The civilians on the rooftops are the server's: here only their arms move.
local callers: { [Model]: PedKit.Figure } = {}
local nextCall = 0
local function callForHelp(camPos: Vector3, clock: number)
	if clock >= nextCall then
		nextCall = clock + 0.5
		for model in callers do
			if model.Parent == nil then
				callers[model] = nil
			end
		end
		for _, model in CollectionService:GetTagged("Civilian") do
			local kind = model:GetAttribute("Look")
			if callers[model :: Model] == nil and type(kind) == "number" and model:IsDescendantOf(Workspace) then
				callers[model :: Model] = PedKit.adopt(model :: Model, { model = kind, paint = 1 }) :: any
			end
		end
	end
	for model, fig in callers do
		local at = model:GetAttribute("At")
		if typeof(at) == "CFrame" and model.Parent and (at.Position - camPos).Magnitude < 400 then
			PedKit.move(fig, at, PedKit.call(clock), moveParts, moveCFrames)
		end
	end
end

local frame = 0
local function update()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	frame += 1
	builds = 0
	local camPos, ahead = camera.CFrame.Position, camera.CFrame.LookVector
	local clock, now = os.clock(), serverNow()
	look(camPos, now, PER_FRAME)
	lookAround(camPos)
	table.clear(moveParts)
	table.clear(moveCFrames)
	for id, d in drawn do
		-- far away or out of sight: fewer steps
		local off = d.pos - camPos
		local every = if d.drawnAt == 0 or d.fig == nil then 1 elseif off:Dot(ahead) < -12 then 8 elseif off.Magnitude > CFG.FullRange then 3 elseif d.near or off.Magnitude < CFG.FullRange / 2 then 1 else 2
		if not d.near and STILL[d.mode] and clock - d.begun > 1 then
			every = math.max(every, 4)
		end
		if (frame + id) % every == 0 then
			show(d, now, clock)
		end
	end
	callForHelp(camPos, clock)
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

-- What the server says -------------------------------------------------------------------------------------------------

local function onEvent(kind: string, a: any, b: any)
	if kind == "All" then
		table.clear(states)
		for id in extras do
			drop(id)
		end
		table.clear(extras)
		PedRules.unpack(a, function(id, st)
			states[id] = st
		end)
		for _, other in b do
			extras[other.id] = other.extra
		end
	elseif kind == "State" then
		PedRules.unpack(a, function(id, st)
			states[id] = st
		end)
	elseif kind == "Extra" then
		local known = extras[a] ~= nil
		extras[a] = b
		local camera = Workspace.CurrentCamera
		if not known and camera and (b.points[1] - camera.CFrame.Position).Magnitude < range then
			add(a, true)
			if b.state == nil then -- a driver
				show(drawn[a], serverNow(), os.clock())
				say(drawn[a], CFG.DriverLines[a % #CFG.DriverLines + 1])
			end
		end
	end
end

function PedestrianController.count(): number
	local n = 0
	for _ in drawn do
		n += 1
	end
	return n
end

function PedestrianController.start()
	local function count()
		maxPeds = Quality.pick(CFG.MaxMobile * 2 // 3, CFG.MaxMobile, CFG.MaxPC)
		maxNear = Quality.pick(CFG.NearMobile // 2, CFG.NearMobile, CFG.NearPC)
		range = math.min(CFG.Range, SettingsController.get("drawDistance"))
	end
	count()
	SettingsController.changed:Connect(function(key: string)
		if key == "quality" or key == "drawDistance" then
			task.defer(count) -- after QualityController heard it
		end
	end)
	folder = Instance.new("Folder")
	folder.Name = "ClientPedestrians"
	folder.Parent = Workspace
	RunService.Heartbeat:Connect(update)
	Net.get("PedEvent").OnClientEvent:Connect(onEvent)
end

-- For edit-mode checks: a clock of their own, and everybody around the camera at once.
PedestrianController.test = {
	begin = function(parent: Folder, most: number, near: number?, time: (() -> number)?, far: number?)
		folder, maxPeds, maxNear = parent, most, near or CFG.NearPC
		serverNow = time or serverNow
		range = far or CFG.Range
	end,
	fill = function()
		local camera = Workspace.CurrentCamera :: Camera
		look(camera.CFrame.Position, serverNow(), math.huge)
		look(camera.CFrame.Position, serverNow(), math.huge)
	end,
	update = update,
	event = onEvent,
	drawn = drawn,
	states = states,
	extras = extras,
}

return PedestrianController

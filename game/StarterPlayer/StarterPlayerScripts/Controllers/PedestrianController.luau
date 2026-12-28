--!strict
-- Draws the people of the city. Everybody sees the same ones: PedRules says where each person is at this moment of the
-- server's clock, and PedestrianService tells who ran away and who was struck down (remote PedEvent). This machine only
-- picks the ones to draw (CityConfig.Pedestrians: the closest MaxPC / MaxMobile, a few of them with all the details),
-- blends their movements and moves the limbs with one BulkMoveTo per frame, the distant ones in fewer steps.
-- No physics, and nothing is asked of the server.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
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
	state: any, -- the State or the Down already shown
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
	local st: any = if extra then extra.down else states[id]
	drawn[id] = {
		id = id, fig = nil, near = near, off = off, texting = off * 17 % 1 < 0.16, pos = Vector3.zero, yaw = 0, mode = "", since = 0,
		begun = -1, from = nil, last = nil, slip = Vector3.zero, drawnAt = 0, state = if st and st.kind ~= "run" and serverNow() - st.at > 0.5 then st else nil,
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
local function react(d: Drawn, st: any, pos: Vector3)
	d.state = st
	if d.drawnAt > 0 then
		local jump = d.pos - pos
		d.slip = if jump.Magnitude < 14 and st.kind ~= "back" then jump else Vector3.zero
	end
	if st.kind == "run" then
		SoundKit.play("Scream", pos)
		if d.off * 31 % 1 < 0.6 then
			say(d, CFG.ScreamLines[math.floor(d.off * 97) % #CFG.ScreamLines + 1])
		end
	elseif st.kind == nil or st.kind == "down" then
		CombatVfx.burst(pos, Color3.fromRGB(150, 146, 138), false)
	end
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
	local st: any = if extra then extra.down else states[d.id]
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
	elseif mode == "down" then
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
	d.yaw = if first or mode == "down" or mode == "pull" then yaw else d.yaw + turn * (1 - math.exp(-dt * (if mode == "run" then 14 else 8)))
	local walkingPhone = mode == "walk" and d.texting
	local pose = if walkingPhone then "text" else mode
	if pose ~= d.mode then
		d.mode = pose
		d.from, d.begun = if first then nil else d.last, clock
	end
	local frames: PedKit.Frames
	if mode == "down" then
		frames = PedKit.hit(since, st.far, st.drop)
	elseif mode == "pull" and extra and extra.pull then
		local seat = DrivePose.of(extra.kind)
		frames = {}
		PedKit.fromPose((CFrame.new(pos) * CFrame.Angles(0, yaw, 0)):ToObjectSpace(extra.pull * seat.SEAT), seat.pulled(since), frames)
	elseif mode == "run" or mode == "walk" then
		frames = PedKit.step(pose, along)
	elseif d.near then
		frames = PedKit.stand(clock, d.off, mode == "phone")
	else
		frames = PedKit.idle(clock, d.off, mode == "phone")
	end
	local from = d.from
	if from then
		local k = (clock - d.begun) / (if mode == "down" then 0.1 else BLEND)
		if k >= 1 then
			d.from = nil
		else
			frames = lerpFrames(from, frames, k * k * (3 - 2 * k))
		end
	end
	d.last = frames
	PedKit.showPhone(fig, walkingPhone or mode == "phone")
	d.pos = pos + d.slip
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
	table.clear(moveParts)
	table.clear(moveCFrames)
	for id, d in drawn do
		-- far away or out of sight: fewer steps
		local off = d.pos - camPos
		local every = if d.drawnAt == 0 or d.fig == nil then 1 elseif off:Dot(ahead) < -12 then 8 elseif off.Magnitude > CFG.FullRange then 3 elseif d.near or off.Magnitude < CFG.FullRange / 2 then 1 else 2
		if not d.near and (d.mode == "stand" or d.mode == "phone") then
			every = math.max(every, 5)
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
			if b.down == nil then -- a driver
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

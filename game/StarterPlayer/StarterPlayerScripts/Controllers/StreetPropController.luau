--!strict
-- The street furniture up close: lamps, traffic lights, bus stops, newsstands, benches, trees, containers and the rest.
-- The map has the light version of each (CityKit.skin): it is what is hit and broken, and what is seen from afar. Around
-- the player each one is covered by the detailed model from PropModel, and the blocks of the map turn invisible on this
-- machine only. A container is a single block in the map, so it gets the light version here too. When the server breaks a prop, its model goes with it.
-- How near "near" is follows "Distância do detalhe" (carDistance), the same number the cars use.
-- Models are reused; the detailed ones are built in the background, a few blocks per frame.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local City = Shared:WaitForChild("City")
local BlockVisual = require(City:WaitForChild("BlockVisual"))
local PropModel = require(City:WaitForChild("PropModel"))
local PropRules = require(City:WaitForChild("PropRules"))
local TrafficRules = require(City:WaitForChild("TrafficRules"))
local DriveConfig = require(Shared:WaitForChild("Config"):WaitForChild("DriveConfig"))
local StreetConfig = require(Shared:WaitForChild("Config"):WaitForChild("StreetConfig"))
local Quality = require(Shared:WaitForChild("Util"):WaitForChild("Quality"))
local VfxKit = require(Shared:WaitForChild("Vfx"):WaitForChild("VfxKit"))

local CarController = require(script.Parent:WaitForChild("CarController"))
local SettingsController = require(script.Parent:WaitForChild("SettingsController"))

local CFG = StreetConfig.Props
local DEVICE = if VfxKit.mobile then "phone" else "other"
local CELL = 60
local WHITE = Color3.fromRGB(214, 210, 200)

local StreetPropController = {}

type Entry = {
	inst: Instance,
	prop: PropRules.Prop,
	cell: string,
	level: string?, -- "near" | "mid"; nil = only the plain prop
	v: BlockVisual.Visual?,
	plain: { [BasePart]: number }, -- what was made invisible, and how it was
	want: string?,
	distance: number,
}

local folder: Folder
local entries: { [Instance]: Entry } = {}
local cells: { [string]: { [Instance]: Entry } } = {}
local shown: { [Instance]: Entry } = {}
local waiting: { [Instance]: number } = {} -- props whose blocks are still arriving, and how often they were looked at
local free: { [string]: { BlockVisual.Visual } } = {}
local built = 0 -- detailed ones that exist
local orders: { string } = {} -- detailed ones to build

local function cellOf(p: Vector3): string
	return `{p.X // CELL},{p.Z // CELL}`
end

local function pool(key: string): { BlockVisual.Visual }
	local list = free[key] or {}
	free[key] = list
	return list
end

function StreetPropController.make(kind: string, level: string, pace: (() -> ())?): BlockVisual.Visual
	local source = PropModel[kind]
	return BlockVisual.new(`{kind}.{level}`, if level == "near" then source.near else source.far, false, if level == "near" then CFG.smallest[DEVICE] else nil, pace)
end

-- The plain blocks ------------------------------------------------------------------------------------

-- Again now and then while covered: with streaming, a block can arrive after the others.
local function hide(e: Entry)
	local function one(p: Instance)
		if p:IsA("BasePart") then
			if e.plain[p] == nil then
				e.plain[p] = p.Transparency
				p.Transparency = 1
			end
		elseif p:IsA("SurfaceGui") then
			p.Enabled = false
		end
	end
	one(e.inst)
	for _, d in e.inst:GetDescendants() do
		one(d)
	end
end

local function reveal(e: Entry)
	for p, t in e.plain do
		p.Transparency = t
		for _, g in p:GetChildren() do
			if g:IsA("SurfaceGui") then
				g.Enabled = true
			end
		end
	end
	table.clear(e.plain)
end

-- Models ----------------------------------------------------------------------------------------------

local function giveBack(v: BlockVisual.Visual)
	v.model.Parent = nil
	table.insert(pool(v.key), v)
end

local function clear(e: Entry)
	if e.v then
		giveBack(e.v)
		e.v, e.level = nil, nil
		reveal(e)
	end
	shown[e.inst] = nil
end

local function preset(): string
	local level = Quality.level()
	return if level == "Low" and Quality.auto() then "Tired" else level
end

-- Asks for a detailed model; when there are enough of them, one that waits unused makes room.
local function order(kind: string)
	local _, most = StreetPropController.reach(preset(), SettingsController.get("carDistance"))
	local limit = most + 4
	if table.find(orders, kind) then
		return
	end
	if built + #orders >= limit then
		local spare: { BlockVisual.Visual }? = nil
		for key, list in free do
			if key:sub(-5) == ".near" and #list > 0 and (spare == nil or #list > #spare) then
				spare = list
			end
		end
		if spare == nil then
			return
		end
		(table.remove(spare) :: BlockVisual.Visual).model:Destroy()
		built -= 1
	end
	table.insert(orders, kind)
end

local function build()
	while true do
		local kind = orders[1]
		if kind then
			local n = 0
			local v = StreetPropController.make(kind, "near", function()
				n += 1
				if n % CFG.perFrame[DEVICE] == 0 then
					task.wait()
				end
			end)
			built += 1
			table.insert(pool(v.key), v)
			table.remove(orders, 1)
		else
			task.wait(0.15)
		end
	end
end

local night = false
local lightNS, lightEW = "", ""

local function dressLamps(e: Entry)
	local v = e.v
	if v == nil then
		return
	end
	BlockVisual.lamp(v, "night", night)
	if e.prop.kind == "traffic" then
		for side, state in { ns = lightNS, ew = lightEW } do
			BlockVisual.lamp(v, side .. ".red", state == "Red")
			BlockVisual.lamp(v, side .. ".amber", state == "Yellow")
			BlockVisual.lamp(v, side .. ".green", state == "Green")
		end
		-- people cross the north-south street while its cars wait
		BlockVisual.lamp(v, "ped.green", lightNS == "Red")
		BlockVisual.lamp(v, "ped.red", lightNS ~= "Red")
	end
end

-- Covers the plain prop with a model of this level. False while none is ready.
local function cover(e: Entry, level: string): boolean
	local key = `{e.prop.kind}.{level}`
	local v = table.remove(pool(key))
	if v == nil then
		if level == "near" then
			order(e.prop.kind)
			return false
		end
		v = StreetPropController.make(e.prop.kind, level)
	end
	local got = v :: BlockVisual.Visual
	BlockVisual.paint(got, e.prop.paint or WHITE)
	local label = e.prop.label
	if label then
		for _, l in got.labels do
			l.Text = label
		end
	end
	BlockVisual.place(got, e.prop.at, e.prop.scale)
	got.model.Parent = folder
	if e.v then
		giveBack(e.v)
	else
		hide(e)
	end
	e.v, e.level = got, level
	shown[e.inst] = e
	dressLamps(e)
	return true
end

-- What is around ----------------------------------------------------------------------------------------

local function forget(inst: Instance)
	waiting[inst] = nil
	local e = entries[inst]
	if e then
		clear(e)
		entries[inst] = nil
		local c = cells[e.cell]
		if c then
			c[inst] = nil
		end
	end
end

local function learn(inst: Instance)
	if entries[inst] or PropRules.READ[inst.Name] == nil or not inst:IsDescendantOf(Workspace) then
		return
	end
	local prop = PropRules.read(inst)
	if prop == nil then
		waiting[inst] = (waiting[inst] or 0) + 1
		if waiting[inst] > 20 then
			waiting[inst] = nil
		end
		return
	end
	waiting[inst] = nil
	local cell = cellOf(prop.at.Position)
	local e: Entry = { inst = inst, prop = prop, cell = cell, level = nil, v = nil, plain = {}, want = nil, distance = 0 }
	entries[inst] = e
	cells[cell] = cells[cell] or {}
	cells[cell][inst] = e
end

local LATE = 10 -- looks until every covered prop was checked for blocks that arrived late
local turn = 0

-- How far the detailed ones go, and how many there may be, for a `distance` chosen by the player (pure; tested).
function StreetPropController.reach(level: string, distance: number): (number, number)
	local k = distance / DriveConfig.Look.distance.default
	return CFG.near[level] * k, math.ceil(CFG.mostNear[level] * math.clamp(k, 0.5, 1.75))
end

-- One look around the player: which props get which model.
function StreetPropController.step(focus: Vector3)
	local level = preset()
	local near, most = StreetPropController.reach(level, SettingsController.get("carDistance"))
	local mid = math.max(CFG.mid[level], near)
	local found: { Entry } = {}
	local r = math.ceil(mid / CELL)
	local cx, cz = focus.X // CELL, focus.Z // CELL
	for _, e in shown do
		e.want = nil
	end
	for dx = -r, r do
		for dz = -r, r do
			for _, e in cells[`{cx + dx},{cz + dz}`] or {} do
				e.distance = (e.prop.at.Position + Vector3.new(0, 4, 0) - focus).Magnitude
				if e.distance < mid + (if e.level then CFG.hold else 0) then
					table.insert(found, e)
				end
			end
		end
	end
	table.sort(found, function(a, b)
		return a.distance < b.distance
	end)
	local fine, light = 0, 0
	for _, e in found do
		if fine < most and e.distance < near + (if e.level == "near" then CFG.hold else 0) then
			fine += 1
			e.want = "near"
		elseif e.prop.kind == "container" and light < CFG.mostMid[level] then
			light += 1
			e.want = "mid"
		elseif e.distance > near + CFG.hold and light >= CFG.mostMid[level] then
			break
		end
	end
	turn = (turn + 1) % LATE
	local n = 0
	for _, e in shown do
		n += 1
		if e.want == nil then
			clear(e)
		elseif n % LATE == turn then
			hide(e)
		end
	end
	local changes = CFG.changes
	for _, e in found do
		if e.want and e.want ~= e.level then
			-- while no detailed one is ready, the light one does (the map has it, but for containers)
			if not cover(e, e.want) and e.level == nil and e.prop.kind == "container" then
				cover(e, "mid")
			end
			changes -= 1
			if changes == 0 then
				break
			end
		end
	end
end

function StreetPropController.lights(ns: string, ew: string, dark: boolean)
	if ns == lightNS and ew == lightEW and dark == night then
		return
	end
	lightNS, lightEW, night = ns, ew, dark
	for _, e in shown do
		dressLamps(e)
	end
end

function StreetPropController.prepare(parent: Instance)
	folder = Instance.new("Folder")
	folder.Name = "ClientProps"
	folder.Parent = parent
end

function StreetPropController.start()
	StreetPropController.prepare(Workspace)
	for _, tag in PropRules.TAGS do
		CollectionService:GetInstanceAddedSignal(tag):Connect(learn)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(forget)
	end
	task.spawn(function()
		for _, tag in PropRules.TAGS do
			for i, inst in CollectionService:GetTagged(tag) do
				learn(inst)
				if i % 150 == 0 then
					task.wait()
				end
			end
		end
		while true do
			task.wait(CFG.every)
			for inst in waiting do
				learn(inst)
			end
			local camera = Workspace.CurrentCamera
			if camera then
				local now = Workspace:GetServerTimeNow()
				StreetPropController.lights(TrafficRules.light("NS", now), TrafficRules.light("EW", now), CarController.isNight())
				StreetPropController.step(camera.CFrame.Position)
			end
		end
	end)
	task.spawn(build)
end

-- For edit-mode checks.
StreetPropController.test = { learn = learn, forget = forget, shown = shown, entries = entries, orders = orders, build = build, clear = clear, give = giveBack }

return StreetPropController

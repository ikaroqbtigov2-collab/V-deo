--!strict
-- Draws the vans, trucks and buses for TrafficController (on their routes) and CarController (the shells the server
-- simulates). Far away a light model; close by the detailed one, with wheels that roll and people inside (Riders).
-- A detailed one has hundreds of blocks, so it is built in the background, a few per frame, and then passed around;
-- until one is free the vehicle keeps its light model.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local City = Shared:WaitForChild("City")
local BlockVisual = require(City:WaitForChild("BlockVisual"))
local CarVisual = require(City:WaitForChild("CarVisual"))
local HeavyModel = require(City:WaitForChild("HeavyModel"))
local HeavyVisual = require(City:WaitForChild("HeavyVisual"))
local PedKit = require(City:WaitForChild("PedKit"))
local Riders = require(City:WaitForChild("Riders"))
local VehicleKit = require(City:WaitForChild("VehicleKit"))
local StreetConfig = require(Shared:WaitForChild("Config"):WaitForChild("StreetConfig"))
local VfxKit = require(Shared:WaitForChild("Vfx"):WaitForChild("VfxKit"))

local CFG = StreetConfig.Heavy
local DEVICE = if VfxKit.mobile then "phone" else "other"
local HYSTERESIS = 14
local HELD_RANGE = 120 -- studs: one somebody has stays detailed up to here
local RIDER = if VfxKit.mobile then "far" else "rider"
local SPIN = math.pi * 2

local HeavyController = {}

export type State = {
	id: string, -- the vehicle: who sits inside follows from it and from `lap`
	kind: string,
	paint: number,
	root: CFrame, -- on the road, under the middle
	distance: number, -- to the player
	lap: number,
	night: boolean,
	braking: boolean?,
	-- one the server simulates (CarController): how it leans, steers and rolls, what is open, who has it
	pose: CarVisual.Pose?,
	held: boolean?, -- somebody drives or carries it: always the detailed model
	empty: boolean?, -- its driver is gone
	broken: boolean?,
}
type Seated = { rider: Riders.Rider, fig: PedKit.Figure }
type Heavy = {
	v: BlockVisual.Visual,
	near: boolean,
	kind: string,
	lap: number, -- whose passengers are inside; -1 = nobody has been let in yet
	empty: boolean,
	held: boolean,
	distance: number,
	paint: number,
	people: { Seated },
	last: CFrame,
	spin: number,
	steer: number,
}

local folder: Folder
local detailed, reach = true, 80
local heavies: { [string]: Heavy } = {}
local free: { [string]: { BlockVisual.Visual } } = {}
local made: { [string]: number } = {}
local wanted: { string } = {} -- kinds waiting to be built
local figures: { [number]: { PedKit.Figure } } = {} -- free ones, by model

local function nearKey(kind: string): string
	return kind .. ".near"
end

local function pool(key: string): { BlockVisual.Visual }
	local list = free[key] or {}
	free[key] = list
	return list
end

-- The lights of the cabin of a bus shine on the people inside.
local function cabinLights(v: BlockVisual.Visual)
	for i, l in v.lamps.inside or {} do
		if i % 2 == 1 then
			local light = Instance.new("PointLight")
			light.Name = "Cabin"
			light.Range = 13
			light.Brightness = 0.9
			light.Color = Color3.fromRGB(233, 228, 212)
			light.Shadows = false
			light.Enabled = false
			light.Parent = l.part
		end
	end
end

function HeavyController.make(kind: string, near: boolean, pace: (() -> ())?): BlockVisual.Visual
	local source = HeavyModel[kind]
	local v = BlockVisual.new(if near then nearKey(kind) else kind, if near then source.near else source.far, true, if near then CFG.smallest[DEVICE] else nil, pace)
	v.model.Name = "Vehicle_" .. kind
	if near then
		cabinLights(v)
	end
	return v
end

-- Asks for one more detailed model of this kind, if there may be one.
local function ask(kind: string)
	if (made[kind] or 0) + (if table.find(wanted, kind) then 1 else 0) < CFG.most[DEVICE][kind] and not table.find(wanted, kind) then
		table.insert(wanted, kind)
	end
end

local function build()
	while true do
		local kind = wanted[1]
		if kind then
			local n = 0
			local v = HeavyController.make(kind, true, function()
				n += 1
				if n % CFG.perFrame[DEVICE] == 0 then
					task.wait()
				end
			end)
			made[kind] = (made[kind] or 0) + 1
			table.insert(pool(nearKey(kind)), v)
			table.remove(wanted, 1)
		else
			task.wait(0.2)
		end
	end
end

local function lights(v: BlockVisual.Visual, night: boolean, braking: boolean)
	for _, name in { "head", "marker", "plate", "inside", "tail" } do
		BlockVisual.lamp(v, name, night)
	end
	BlockVisual.lamp(v, "brake", braking)
	for _, l in v.lamps.inside or {} do
		local light = l.part:FindFirstChildOfClass("PointLight")
		if light then
			light.Enabled = night
		end
	end
end

local function empty(h: Heavy)
	for _, p in h.people do
		p.fig.model.Parent = nil
		local model = p.fig.look.model
		figures[model] = figures[model] or {}
		table.insert(figures[model], p.fig)
	end
	table.clear(h.people)
end

local function fill(h: Heavy, id: string)
	for i, rider in Riders.inside(h.kind, id, h.lap) do
		if i == 1 and h.empty then
			continue -- the driver
		end
		local list = figures[rider.look.model]
		local fig = (if list then table.remove(list) else nil) or PedKit.build(rider.look, RIDER)
		PedKit.dress(fig, rider.look.paint)
		fig.model.Name = "Rider"
		fig.model.Parent = folder
		table.insert(h.people, { rider = rider, fig = fig })
	end
end

local function giveBack(v: BlockVisual.Visual)
	lights(v, false, false)
	v.model.Parent = nil
	table.insert(pool(v.key), v)
end

local function take(kind: string, near: boolean, paint: number): BlockVisual.Visual?
	local v = table.remove(pool(if near then nearKey(kind) else kind))
	if v == nil then
		if near then
			return nil
		end
		v = HeavyController.make(kind, false)
	end
	local got = v :: BlockVisual.Visual
	BlockVisual.paint(got, VehicleKit.paint(kind, paint))
	got.model.Parent = folder
	return got
end

-- Someone gets into one while every detailed model of its kind is in use: the one farthest away gives its own.
local function rob(kind: string): BlockVisual.Visual?
	local from: Heavy? = nil
	for _, h in heavies do
		if h.kind == kind and h.near and not h.held and (from == nil or h.distance > from.distance) then
			from = h
		end
	end
	if from == nil then
		return nil
	end
	empty(from)
	from.lap = -1
	local v = from.v
	lights(v, false, false)
	from.v, from.near = take(kind, false, from.paint) :: BlockVisual.Visual, false
	return v
end

-- Draws one for this frame: adds what moves to the two lists. `key` stays the same while it is the same vehicle.
function HeavyController.draw(key: string, s: State, parts: { BasePart }, places: { CFrame })
	local h = heavies[key]
	local close = (detailed and s.distance < reach + (if h and h.near then HYSTERESIS else 0)) or (s.held == true and s.distance < HELD_RANGE)
	if h == nil then
		local v = if close then take(s.kind, true, s.paint) else nil
		local new: Heavy = {
			v = v or take(s.kind, false, s.paint) :: BlockVisual.Visual, near = v ~= nil, kind = s.kind, lap = -1, people = {}, empty = false, held = false,
			distance = s.distance, paint = s.paint, last = s.root, spin = 0, steer = 0,
		}
		heavies[key] = new
		h = new
	elseif close ~= h.near then
		local v = take(s.kind, close, s.paint)
		if v then
			giveBack(h.v)
			h.v, h.near = v, close
		end
	end
	local my = h :: Heavy
	my.held, my.distance = s.held == true, s.distance
	if close and not my.near then
		ask(s.kind)
		local v = if s.held then rob(s.kind) else nil
		if v then
			giveBack(my.v)
			my.v, my.near = v, true
			v.model.Parent = folder
		end
	end
	BlockVisual.paint(my.v, if s.broken then VehicleKit.paint(s.kind, s.paint):Lerp(Color3.fromRGB(38, 35, 33), 0.8) else VehicleKit.paint(s.kind, s.paint))
	if my.near then
		if my.lap ~= s.lap or my.empty ~= (s.empty == true) then -- another lap: some got off, others got on
			empty(my)
			my.lap, my.empty = s.lap, s.empty == true
			fill(my, s.id)
		end
	elseif my.lap ~= -1 then
		empty(my)
		my.lap = -1
	end
	-- wheels: rolled along the way, turned by the curve
	local root, pose = s.root, s.pose
	local rolled = -my.last:PointToObjectSpace(root.Position).Z
	if math.abs(rolled) > 6 then
		rolled = 0 -- thrown, or a jump of the clock
	end
	local radius = VehicleKit.Specs[s.kind].wheels.size / 2
	my.spin = (my.spin + rolled / radius) % SPIN
	local turn = if rolled > 0.02 then math.clamp(my.last.LookVector:Cross(root.LookVector).Y / rolled * 12, -0.7, 0.7) else my.steer
	my.steer += (turn - my.steer) * 0.15
	my.last = root
	lights(my.v, s.night and not s.broken, s.braking == true)
	local body = HeavyVisual.frames(my.v, s.kind, root, pose or { steer = -my.steer, spin = my.spin }, parts, places)
	for _, p in my.people do
		PedKit.move(p.fig, body * p.rider.at, p.rider.frames, parts, places)
	end
end

function HeavyController.release(key: string)
	local h = heavies[key]
	if h then
		heavies[key] = nil
		empty(h)
		giveBack(h.v)
	end
end

-- The closest vehicle drawn from its route (key = its id), and its kind: the car button can lift those too. `far`: how to
-- measure (DriveRules.reach: to a door), instead of to the middle.
function HeavyController.nearest(pos: Vector3, taken: string, far: ((kind: string, cf: CFrame, pos: Vector3) -> number)?): (number, string)
	local best, kind = math.huge, "van"
	for key, h in heavies do
		if key:sub(1, #taken) ~= taken then
			local cf = h.last * CFrame.new(0, VehicleKit.Specs[h.kind].pivotY, 0)
			local d = if far then far(h.kind, cf, pos) else (cf.Position - pos).Magnitude
			if d < best then
				best, kind = d, h.kind
			end
		end
	end
	return best, kind
end

-- Is `pos` right beside one, wherever its doors are?
function HeavyController.beside(pos: Vector3, within: number): boolean
	for _, h in heavies do
		local spec = VehicleKit.Specs[h.kind]
		local p = h.last:PointToObjectSpace(pos)
		if math.abs(p.X) < spec.size.X / 2 + within and math.abs(p.Z) < spec.size.Z / 2 + within and math.abs(p.Y - 3) < 5 then
			return true
		end
	end
	return false
end

-- From the car settings: whether close vehicles are detailed, and up to how far.
function HeavyController.configure(on: boolean, distance: number)
	detailed, reach = on, distance * CFG.reach
end

function HeavyController.prepare(parent: Instance)
	folder = Instance.new("Folder")
	folder.Name = "ClientHeavy"
	folder.Parent = parent
end

function HeavyController.start()
	task.spawn(build)
end

-- For edit-mode checks.
HeavyController.test = { heavies = heavies, free = free, build = build }

return HeavyController

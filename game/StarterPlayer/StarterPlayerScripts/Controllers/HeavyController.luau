--!strict
-- Draws the vans, trucks and buses for TrafficController (on their routes) and CarController (the shells the server
-- simulates). Far away a light model; close by the detailed one, with wheels that roll and people inside (Riders).
-- A detailed one has hundreds of blocks, so it is built in the background, a few per frame, and then passed around;
-- until one is free the vehicle keeps its light model.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local City = Shared:WaitForChild("City")
local BlockVisual = require(City:WaitForChild("BlockVisual"))
local HeavyModel = require(City:WaitForChild("HeavyModel"))
local PedKit = require(City:WaitForChild("PedKit"))
local Riders = require(City:WaitForChild("Riders"))
local VehicleKit = require(City:WaitForChild("VehicleKit"))
local StreetConfig = require(Shared:WaitForChild("Config"):WaitForChild("StreetConfig"))
local VfxKit = require(Shared:WaitForChild("Vfx"):WaitForChild("VfxKit"))

local CFG = StreetConfig.Heavy
local DEVICE = if VfxKit.mobile then "phone" else "other"
local HYSTERESIS = 14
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
}
type Seated = { rider: Riders.Rider, fig: PedKit.Figure }
type Heavy = {
	v: BlockVisual.Visual,
	near: boolean,
	kind: string,
	lap: number,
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
	for _, rider in Riders.inside(h.kind, id, h.lap) do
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

-- Draws one for this frame: adds what moves to the two lists. `key` stays the same while it is the same vehicle.
function HeavyController.draw(key: string, s: State, parts: { BasePart }, places: { CFrame })
	local h = heavies[key]
	local close = detailed and s.distance < reach + (if h and h.near then HYSTERESIS else 0)
	if h == nil then
		local v = if close then take(s.kind, true, s.paint) else nil
		local new: Heavy = {
			v = v or take(s.kind, false, s.paint) :: BlockVisual.Visual, near = v ~= nil, kind = s.kind, lap = -1, people = {}, last = s.root, spin = 0, steer = 0,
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
	if close and not my.near then
		ask(s.kind)
	end
	if my.near then
		if my.lap ~= s.lap or #my.people == 0 then -- another lap: some got off, others got on
			empty(my)
			my.lap = s.lap
			fill(my, s.id)
		end
	elseif #my.people > 0 then
		empty(my)
	end
	-- wheels: rolled along the way, turned by the curve
	local root = s.root
	local rolled = -my.last:PointToObjectSpace(root.Position).Z
	if math.abs(rolled) > 6 then
		rolled = 0 -- thrown, or a jump of the clock
	end
	local radius = VehicleKit.Specs[s.kind].wheels.size / 2
	my.spin = (my.spin + rolled / radius) % SPIN
	local turn = if rolled > 0.02 then math.clamp(my.last.LookVector:Cross(root.LookVector).Y / rolled * 12, -0.7, 0.7) else my.steer
	my.steer += (turn - my.steer) * 0.15
	my.last = root
	lights(my.v, s.night, s.braking == true)
	for _, g in my.v.groups do
		local base = root
		if g.name ~= "body" then
			local front = g.name == "wheel0" or g.name == "wheel1"
			base = root * CFrame.new(g.at) * CFrame.Angles(0, if front then my.steer else 0, 0) * CFrame.Angles(-my.spin, 0, 0)
		end
		table.insert(parts, g.root)
		table.insert(places, base * g.offset)
	end
	for _, p in my.people do
		PedKit.move(p.fig, root * p.rider.at, p.rider.frames, parts, places)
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

-- The closest vehicle drawn from its route (key = its id): the car button can lift those too.
function HeavyController.nearest(pos: Vector3, taken: string): number
	local best = math.huge
	for key, h in heavies do
		if key:sub(1, #taken) ~= taken then
			best = math.min(best, (h.last.Position + Vector3.new(0, VehicleKit.Specs[h.kind].pivotY, 0) - pos).Magnitude)
		end
	end
	return best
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

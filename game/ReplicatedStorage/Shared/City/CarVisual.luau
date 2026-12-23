--!strict
-- What a car looks like: blocks from CarModel, drawn by each client on its own (no collisions) around a
-- chassis position. The server only has the collision shell (VehicleKit.build).
--
-- Four levels: "far" (14 blocks), "mid" (the light model), "near" (the detailed body and turning wheels, with
-- a plain inside) and "detail" (doors that open, seats, steering wheel). The blocks of a group are welded to its first one, the only anchored one:
-- CarVisual.frames adds just that block to two lists for one BulkMoveTo per frame.
-- Models are reused (CarController): CarVisual.dress turns one into any car or taxi.

local CarModel = require(script.Parent.CarModel)

local CarVisual = {}

export type Level = "far" | "mid" | "near" | "detail"
export type Pose = {
	body: CFrame?, -- lean of the bodywork over its wheels
	steer: number?, -- front wheels, radians, + = right
	hand: number?, -- steering wheel, radians, + = right
	tilt: number?, -- of the steering column (HeavyController)
	spin: number?, -- rolled angle of the wheels, radians
	drop: { number }?, -- suspension travel of each wheel (front right, front left, rear right, rear left)
	doors: { [string]: number }?, -- how far each door is open, radians
}
type Group = { name: string, wheel: number?, root: BasePart, offset: CFrame, last: CFrame? }
export type Visual = {
	model: Model,
	level: Level,
	count: number,
	groups: { Group },
	painted: { [BasePart]: number }, -- percent of the paint colour
	taxiOnly: { BasePart },
	lamps: { head: { BasePart }, tail: { BasePart } },
	lampSide: { [BasePart]: number }, -- -1 left, 1 right
	lights: { SpotLight },
	kind: string,
	paint: number,
	burnt: boolean,
	lit: string, -- the lamps' state, so nothing is written twice
}

-- less colour than the page's: the game's sun and colour correction add their own
local TAXI = Color3.fromRGB(138, 114, 56)
CarVisual.TAXI = TAXI
CarVisual.Colors = {
	Color3.fromRGB(36, 38, 42), -- black
	Color3.fromRGB(184, 182, 175), -- white
	Color3.fromRGB(136, 139, 143), -- silver
	Color3.fromRGB(42, 54, 76), -- dark blue
	Color3.fromRGB(70, 34, 36), -- maroon
	Color3.fromRGB(46, 60, 51), -- dark green
	Color3.fromRGB(92, 94, 98), -- graphite
	Color3.fromRGB(125, 108, 85), -- beige
}
local LAMP = {
	h = { off = Color3.fromRGB(214, 206, 184), on = Color3.fromRGB(255, 241, 210) },
	t = { off = Color3.fromRGB(116, 24, 28), on = Color3.fromRGB(214, 38, 40) },
	a = { off = Color3.fromRGB(168, 104, 34), on = Color3.fromRGB(168, 104, 34) },
}
local SOOT = Color3.fromRGB(28, 26, 25)
local GLASS = Color3.fromRGB(26, 36, 42)

-- seen from across the city: size, centre (chassis space), colour
local FAR = [[
7.1 1.3 15.7 0 .35 0 p96
6.7 .38 16.4 0 -1.05 .1 1d1f22
7.0 .9 16.8 0 -.9 .1 p90
5.5 .16 4.8 0 1.08 -5.5 p115
5.5 .16 3.1 0 1.08 6.6 p115
5.9 1.45 6.6 0 1.7 1 1a242a
5.5 .6 5.3 0 2.7 1.05 1a242a
5.6 .3 4.8 0 3.15 1 p108
5.6 .5 .2 0 .24 -7.95 e4e0d2
5.9 .6 .2 0 .28 8.2 9c1f22
.9 2.6 2.6 2.98 -1.05 -5.2 1b1c1eo
.9 2.6 2.6 -2.98 -1.05 -5.2 1b1c1eo
.9 2.6 2.6 2.98 -1.05 4.9 1b1c1eo
.9 2.6 2.6 -2.98 -1.05 4.9 1b1c1eo
1.8 .7 .8 0 3.6 1.05 d2cfc6*
]]

type Block = { size: Vector3, offset: CFrame, color: string, taxi: boolean, round: boolean, wedge: boolean }
local parsed: { [string]: { Block } } = {}

local function blocks(id: string, source: string): { Block }
	local list = parsed[id]
	if list then
		return list
	end
	list = {}
	for line in source:gmatch("[^\n]+") do
		local n = line:split(" ")
		local v: { number } = {}
		for i, word in n do
			v[i] = tonumber(word) or 0
		end
		local tone, flags = n[7]:match("^(%w-)([%*ow]*)$") -- no colour ends in a flag letter
		local turn = if #n >= 11 then CFrame.new(0, 0, 0, v[8], v[9], v[10], v[11]) else CFrame.identity
		table.insert(list :: { Block }, {
			size = Vector3.new(v[1], v[2], v[3]),
			offset = CFrame.new(v[4], v[5], v[6]) * turn,
			color = tone or "p100",
			taxi = (flags or ""):find("*", 1, true) ~= nil,
			round = (flags or ""):find("o", 1, true) ~= nil,
			wedge = (flags or ""):find("w", 1, true) ~= nil,
		})
	end
	parsed[id] = list :: { Block }
	return list :: { Block }
end

local function shade(color: Color3, percent: number): Color3
	local m = percent / 100
	return Color3.new(math.min(color.R * m, 1), math.min(color.G * m, 1), math.min(color.B * m, 1))
end

function CarVisual.paint(kind: string, colorIndex: number): Color3
	return if kind == "taxi" then TAXI else CarVisual.Colors[(colorIndex - 1) % #CarVisual.Colors + 1]
end

local function addGroup(v: Visual, name: string, list: { Block }, pace: (() -> ())?)
	local root: BasePart? = nil
	local offset = CFrame.identity
	for _, b in list do
		local p: BasePart
		if b.wedge then
			p = Instance.new("WedgePart")
		else
			local part = Instance.new("Part")
			if b.round then
				part.Shape = Enum.PartType.Cylinder
			end
			p = part
		end
		p.Name = name
		p.Size = b.size
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CastShadow = b.size.Magnitude > (if v.level == "detail" or v.level == "near" then 3.4 else 6)
		local lamp = (LAMP :: any)[b.color]
		local percent = b.color:match("^p(%d+)$")
		if lamp then
			p.Color = lamp.off
			if b.color == "h" and b.offset.Z < 0 then -- the plate lamps at the back stay off
				table.insert(v.lamps.head, p)
				v.lampSide[p] = math.sign(b.offset.X)
			elseif b.color == "t" then
				table.insert(v.lamps.tail, p)
			end
		elseif percent then
			v.painted[p] = tonumber(percent) or 100
		elseif b.color == "g" then
			p.Color = GLASS
			p.Transparency = 0.5
			p.CastShadow = false
		else
			p.Color = Color3.fromHex(b.color)
		end
		if b.taxi then
			table.insert(v.taxiOnly, p)
		end
		if root == nil then
			root, offset = p, b.offset
			p.Anchored = true
			p.CFrame = b.offset
		else
			local weld = Instance.new("Weld")
			weld.Part0 = root
			weld.Part1 = p
			weld.C0 = offset:ToObjectSpace(b.offset)
			p.CFrame = b.offset
			p.Anchored = false
			weld.Parent = p
		end
		p.Parent = v.model
		v.count += 1
		if pace and v.count % 24 == 0 then
			pace()
		end
	end
	if root then
		table.insert(v.groups, { name = name, wheel = tonumber(name:match("^wheel(%d)$")), root = root, offset = offset })
	end
end

-- Makes this model a given car or taxi (pooled models change owner).
function CarVisual.dress(v: Visual, kind: string, colorIndex: number, burnt: boolean?)
	if v.kind == kind and v.paint == colorIndex and v.burnt == (burnt == true) then
		return
	end
	v.kind, v.paint, v.burnt = kind, colorIndex, burnt == true
	v.model.Name = "Vehicle_" .. kind
	local color = CarVisual.paint(kind, colorIndex)
	if burnt then
		color = color:Lerp(SOOT, 0.8)
	end
	for p, percent in v.painted do
		p.Color = shade(color, percent)
	end
	for _, p in v.taxiOnly do
		p.Transparency = if kind == "taxi" then 0 else 1
	end
end

-- `pace` is called now and then while it builds, so a caller can spread the work over several frames.
function CarVisual.new(kind: string, colorIndex: number, level: Level, pace: (() -> ())?): Visual
	local model = Instance.new("Model")
	local v: Visual = {
		model = model, level = level, count = 0, groups = {}, painted = {}, taxiOnly = {},
		lamps = { head = {}, tail = {} }, lampSide = {}, lights = {}, kind = "", paint = 0, burnt = false, lit = "",
	}
	if level == "detail" or level == "near" then
		for name, source in (if level == "detail" then CarModel.detail else CarModel.near) :: { [string]: string } do
			if name == "wheel" then
				for i = 1, 4 do
					addGroup(v, `wheel{i}`, blocks(level .. "wheel", source), pace)
				end
			else
				addGroup(v, name, blocks(level .. name, source), pace)
			end
		end
	elseif level == "mid" then
		addGroup(v, "body", blocks("mid", CarModel.mid.body), pace)
	else
		addGroup(v, "body", blocks("far", FAR), pace)
	end
	CarVisual.dress(v, kind, colorIndex)
	model.PrimaryPart = v.groups[1].root
	return v
end

-- Headlights and tail lamps. `beam`: the head lamps also light the street (only the driven car).
function CarVisual.setLights(v: Visual, on: boolean, braking: boolean, beam: boolean)
	local state = `{on}{braking}{beam}`
	if v.lit == state then
		return
	end
	v.lit = state
	for _, p in v.lamps.head do
		p.Color = if on then LAMP.h.on else LAMP.h.off
		p.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	for _, p in v.lamps.tail do
		p.Color = if on or braking then LAMP.t.on else LAMP.t.off
		p.Material = if braking then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	if beam and on and #v.lights == 0 then
		local done: { [number]: boolean } = {}
		for _, p in v.lamps.head do
			local side = v.lampSide[p]
			if not done[side] then
				done[side] = true
				local light = Instance.new("SpotLight")
				light.Face = Enum.NormalId.Front
				light.Angle = 58
				light.Range = 60
				light.Brightness = 2.4
				light.Color = LAMP.h.on
				light.Shadows = false
				light.Parent = p
				table.insert(v.lights, light)
			end
		end
	end
	for _, light in v.lights do
		light.Enabled = on and beam
	end
end

local ORIGIN = CFrame.identity
local function groupFrame(name: string, pose: Pose?): CFrame
	if name == "body" then
		return ORIGIN
	elseif name == "steer" then
		local s = CarModel.steer
		return CFrame.new(s.at) * CFrame.Angles(s.tilt, 0, 0) * CFrame.Angles(0, 0, -(if pose and pose.hand then pose.hand else 0))
	end
	local hinge = (CarModel.doors :: any)[name] :: Vector3?
	if hinge then
		local angle = if pose and pose.doors then pose.doors[name] or 0 else 0
		-- the hinge is at the front edge: the left door swings out to -X, the right one to +X
		return CFrame.new(hinge) * CFrame.Angles(0, if hinge.X < 0 then -angle else angle, 0)
	end
	return ORIGIN
end

-- Adds the model's groups and their places to the two lists; what has not moved since the last call is left out.
function CarVisual.frames(v: Visual, root: CFrame, pose: Pose?, parts: { BasePart }, places: { CFrame })
	local body = if pose and pose.body then root * pose.body else root
	for _, g in v.groups do
		local base: CFrame
		if g.wheel then
			local at = CarModel.wheels[g.wheel]
			local drop = if pose and pose.drop then pose.drop[g.wheel] or 0 else 0
			local turn = if g.wheel <= 2 and pose and pose.steer then pose.steer else 0
			local spin = if pose and pose.spin then pose.spin else 0
			base = root * CFrame.new(at + Vector3.new(0, drop, 0)) * CFrame.Angles(0, -turn, 0) * CFrame.Angles(-spin, 0, 0)
		else
			base = body * groupFrame(g.name, pose)
		end
		if g.last ~= base then
			g.last = base
			table.insert(parts, g.root)
			table.insert(places, base * g.offset)
		end
	end
end

-- Moves the lists in one call.
function CarVisual.move(parts: { BasePart }, places: { CFrame })
	if #parts == 0 then
		return
	end
	local ok = pcall(function()
		workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
	end)
	if not ok then
		for i, p in parts do
			p.CFrame = places[i]
		end
	end
end

return CarVisual

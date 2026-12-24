--!strict
-- Destruction. The server owns what is broken.
--   * Every part of every building can break (glass, panels, walls, floors, columns, roofs, furniture).
--     A hit cuts a hole where it lands: the part is replaced by the pieces around the hole, in the
--     part's own axes. A path (a flier, a thrown body or car) cuts each part it crosses once, with a
--     hole as long as the crossing. Street props break whole. Ground, streets, cars and people stay.
--   * Buildings are watched floor by floor (CityConfig.Building). Losing part of a floor makes the
--     building critical: it smokes and may catch fire, and the fire keeps eating it. A floor that
--     lost too much gives way and everything above it comes down, leaving stumps and rubble.
--   * The damage stays until the match ends; resetAll() puts the city back without rebuilding it.
--
-- Cost: parts live in a 3D hash; blocks are indexed in the background (or on their first hit); cuts
-- run on a time budget per frame and wait their turn; all breaks of a tenth of a second go to the
-- clients in one message. Debris, dust, fire and the fall itself are drawn by the clients.
--
-- API: impact(pos, radius, power, attacker?) -> number of parts hit
--      sweep(from, to, radius, power, attacker?) -> the same, along a path
--      panic(pos, radius)   pedestrians flee
--      pickBuildings(pos, range, count)  the nearest standing buildings that can be torn off
--      uproot(model, target, seconds, by?)  takes a whole building away (clients fly it to `target`);
--                                           returns its colours, for heap(pos, radius, colors)
--      resetAll(spread?), index(root), brokenCount(), fragmentCount(), entryCount()
--      step(t)   one server frame (tests call it with their own clock)
--      connect(hooks)  who it talks to (start() does it; tests pass their own)
--      building(model) -> state, for tests and tools

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared:WaitForChild("Config"):WaitForChild("CityConfig"))
local Carve = require(Shared:WaitForChild("City"):WaitForChild("Carve"))
local Teams = require(Shared:WaitForChild("Combat"):WaitForChild("Teams"))

local CFG = CityConfig.Destruction
local BLD = CityConfig.Building
local FLOOR = BLD.Floor
local CELL = CFG.Cell

local DestructionService = {}

type Building = {
	model: Model,
	label: string,
	min: Vector3,
	max: Vector3,
	top: number, -- max.Y when whole
	full: { number }, -- what stood on each floor when it was whole
	total: { number }, -- the same, without the floors that already fell
	left: { number }, -- what still stands
	state: string, -- "Whole" | "Critical" | "Burning" | "Fallen"
	hits: { Vector3 }, -- the last places it was cut
	burnUntil: number,
	nextBurn: number,
	by: Instance?, -- the seat of who broke it last: a player, or a bot's
	fires: { Vector3 },
}

type Rec = {
	inst: Instance,
	cf: CFrame,
	size: Vector3,
	half: Vector3, -- world half extents
	kind: string, -- "Glass" | "Panel" | "Solid" | "StreetProp" | "Prop"
	b: Building?,
	frag: boolean, -- a piece made by cutting (destroyed at reset)
	dead: boolean,
	wear: number, -- shapes that cannot be cut (wedges, cylinders) take this much before they go
	kids: { Rec }?,
	stamp: number,
}

type Hooks = {
	send: ((kind: string, payload: any) -> ())?,
	reward: ((player: Instance, points: number) -> ())?,
	news: ((kind: string, pos: Vector3, detail: string) -> ())?,
	knock: ((pos: Vector3, radius: number, power: number) -> ())?,
	crush: ((min: Vector3, max: Vector3, by: Instance?, amount: number) -> ())?,
	evacuate: ((min: Vector3, max: Vector3) -> ())?,
	panic: ((pos: Vector3, radius: number) -> ())?,
}
local hooks: Hooks = {}

local rng = Random.new()
local cells: { [number]: { Rec } } = {}
local recOf: { [Instance]: Rec } = {}
local buildings: { [Instance]: Building } = {}
local out: { { rec: Rec, parent: Instance? } } = {} -- originals taken out of the world
local fragments: { [Rec]: boolean } = {}
local fragmentCount = 0
local entryCount = 0
local stamp = 0
local resetting = false

-- Index -----------------------------------------------------------------------------------------

type Unit = { node: Instance, x: number, z: number, r: number, done: boolean }
local units: { Unit } = {}
local pending = 0

-- What the news calls a building.
local function labelFor(model: Instance): string
	local name = model.Name
	local named = ({ ShoppingGaleria = "o shopping", Hospital = "o hospital", Escola = "a escola", Capela = "a capela", SkyBridge = "a passarela", Prefeitura = "a prefeitura", Coreto = "o coreto", Crane = "um guindaste" } :: { [string]: string })[name]
	if named then
		return named
	elseif string.find(name, "TwinTower", 1, true) then
		return "uma torre gêmea"
	elseif string.find(name, "arehouse", 1, true) then
		return "um galpão"
	end
	local style = model:GetAttribute("Style")
	if string.find(name, "Hotel", 1, true) then
		return "um hotel"
	elseif string.find(name, "Shop", 1, true) then
		return "uma loja"
	elseif string.find(name, "Apartments", 1, true) then
		return "um prédio residencial"
	elseif style == "glass" then
		return "um prédio comercial"
	end
	return "um prédio"
end

local function cellKey(cx: number, cy: number, cz: number): number
	return ((cx + 512) * 1024 + (cz + 512)) * 64 + (cy + 8)
end

local function addToGrid(rec: Rec)
	local p, h = rec.cf.Position, rec.half
	for cx = math.floor((p.X - h.X) / CELL), math.floor((p.X + h.X) / CELL) do
		for cz = math.floor((p.Z - h.Z) / CELL), math.floor((p.Z + h.Z) / CELL) do
			for cy = math.floor((p.Y - h.Y) / CELL), math.floor((p.Y + h.Y) / CELL) do
				local k = cellKey(cx, cy, cz)
				local list = cells[k]
				if list then
					table.insert(list, rec)
				else
					cells[k] = { rec }
				end
			end
		end
	end
	recOf[rec.inst] = rec
end

local function newRec(inst: Instance, cf: CFrame, size: Vector3, kind: string, b: Building?, frag: boolean): Rec
	return { inst = inst, cf = cf, size = size, half = Carve.worldHalf(cf, size), kind = kind, b = b, frag = frag, dead = false, wear = 0, kids = nil, stamp = 0 }
end

-- How much `rec` holds up on each floor: the length of wall it stands for, times its height there.
-- Floors and roofs hold nothing up; glass counts half.
local function load(b: Building, rec: Rec, into: { number }, sign: number)
	local h = rec.half
	if h.Y < 0.75 then
		return
	end
	local width = 2 * math.max(h.X, h.Z) * (if rec.kind == "Glass" then 0.5 else 1)
	local y0 = rec.cf.Position.Y - h.Y - b.min.Y
	local y1 = y0 + 2 * h.Y
	for i = math.max(math.floor(y0 / FLOOR), 0), math.floor(y1 / FLOOR) do
		local overlap = math.min(y1, (i + 1) * FLOOR) - math.max(y0, i * FLOOR)
		if overlap > 0 then
			into[i + 1] = (into[i + 1] or 0) + sign * width * overlap
		end
	end
end

local function kindOf(part: BasePart): string
	local kind = part:GetAttribute("BreakKind")
	if type(kind) == "string" then
		return kind
	end
	return "Solid"
end

local function addPart(part: BasePart, b: Building?): boolean
	if recOf[part] or not part.Anchored then
		return false
	end
	local cf, size = part.CFrame, part.Size
	local rec = newRec(part, cf, size, kindOf(part), b, false)
	if cf.Position.Y + rec.half.Y <= Carve.GROUND_TOP then
		return false -- lots, sidewalks, lawns
	end
	addToGrid(rec)
	entryCount += 1
	if b then
		load(b, rec, b.full, 1)
	end
	return true
end

local function addProp(model: Model): number
	if recOf[model] then
		return 0
	end
	local cf, size = model:GetBoundingBox()
	addToGrid(newRec(model, cf, size, "StreetProp", nil, false))
	entryCount += 1
	return 1
end

local function skipped(node: Instance): boolean
	return CollectionService:HasTag(node, "Civilian") or node:GetAttribute("VehicleId") ~= nil
end

local function addTree(node: Instance, b: Building?): number
	local n = 0
	for _, child in node:GetChildren() do
		if child:IsA("BasePart") then
			n += if addPart(child, b) then 1 else 0
			if #child:GetChildren() > 0 then
				n += addTree(child, b)
			end
		elseif child:IsA("Model") or child:IsA("Folder") then
			if CollectionService:HasTag(child, "StreetProp") then
				n += addProp(child :: Model)
			elseif not skipped(child) then
				n += addTree(child, b)
			end
		end
	end
	return n
end

local function addBlock(block: Instance): number
	local n = 0
	for _, child in block:GetChildren() do
		if child:IsA("BasePart") then
			n += if addPart(child, nil) then 1 else 0
		elseif child:IsA("Model") and CollectionService:HasTag(child, "StreetProp") then
			n += addProp(child)
		elseif child:IsA("Model") and not skipped(child) then
			if child:GetAttribute("Hollow") or #child:GetChildren() >= 9 then
				if buildings[child] == nil then
					local cf, size = child:GetBoundingBox()
					local h = Carve.worldHalf(cf, size)
					local b: Building = {
						model = child, label = labelFor(child), min = cf.Position - h, max = cf.Position + h, top = cf.Position.Y + h.Y,
						full = {}, total = {}, left = {}, state = "Whole", hits = {}, burnUntil = 0, nextBurn = 0, by = nil, fires = {},
					}
					buildings[child] = b
					n += addTree(child, b)
					for i = 1, math.ceil(size.Y / FLOOR) + 1 do
						b.full[i] = b.full[i] or 0
					end
					b.total = table.clone(b.full)
					b.left = table.clone(b.full)
				end
			else
				n += addTree(child, nil)
			end
		elseif child:IsA("Folder") then
			n += addTree(child, nil)
		end
	end
	return n
end

local function eachUnit(node: Instance, visit: (Instance) -> ())
	if string.sub(node.Name, 1, 6) == "Block_" or (node:IsA("Model") and CollectionService:HasTag(node, "StreetProp")) then
		visit(node)
		return
	end
	for _, child in node:GetChildren() do
		if not child:IsA("BasePart") then
			eachUnit(child, visit)
		end
	end
end

local function indexUnit(node: Instance): number
	if string.sub(node.Name, 1, 6) == "Block_" then
		return addBlock(node)
	end
	return addProp(node :: Model)
end

-- Indexes everything breakable under `root` at once (tests, tools). Returns how many were added.
function DestructionService.index(root: Instance): number
	local n = 0
	eachUnit(root, function(node)
		n += indexUnit(node)
	end)
	return n
end

local function finishUnit(u: Unit)
	if not u.done then
		u.done = true
		pending -= 1
		indexUnit(u.node)
	end
end

-- Blocks not indexed yet are indexed the moment something hits near them.
local function ensure(lo: Vector3, hi: Vector3)
	if pending == 0 then
		return
	end
	for _, u in units do
		if not u.done and u.x + u.r >= lo.X and u.x - u.r <= hi.X and u.z + u.r >= lo.Z and u.z - u.r <= hi.Z then
			finishUnit(u)
		end
	end
end

local function query(lo: Vector3, hi: Vector3): { Rec }
	ensure(lo, hi)
	stamp += 1
	local found: { Rec } = {}
	for cx = math.floor(lo.X / CELL), math.floor(hi.X / CELL) do
		for cz = math.floor(lo.Z / CELL), math.floor(hi.Z / CELL) do
			for cy = math.floor(lo.Y / CELL), math.floor(hi.Y / CELL) do
				local list = cells[cellKey(cx, cy, cz)]
				if list then
					local i = 1
					while i <= #list do
						local rec = list[i]
						if rec.dead then
							if rec.frag then -- never coming back: drop it from the list
								list[i] = list[#list]
								list[#list] = nil
								continue
							end
						elseif rec.stamp ~= stamp then
							rec.stamp = stamp
							local p, h = rec.cf.Position, rec.half
							if p.X + h.X >= lo.X and p.X - h.X <= hi.X and p.Y + h.Y >= lo.Y and p.Y - h.Y <= hi.Y and p.Z + h.Z >= lo.Z and p.Z - h.Z <= hi.Z then
								table.insert(found, rec)
							end
						end
						i += 1
					end
				end
			end
		end
	end
	return found
end

-- Breaking ---------------------------------------------------------------------------------------

type Blow = { from: Vector3, power: number, by: Instance?, char: boolean, jagged: boolean }
type Job = { rec: Rec, lo: Vector3, hi: Vector3, blow: Blow }

local jobs: { Job } = {}
local firstJob = 1
local dirty: { [Building]: boolean } = {}
local outbox: { any } = {}
local outFrom, outPower = Vector3.zero, 0
local lastSend, lastPanic, lastKnock = -math.huge, -math.huge, -math.huge
local headline: { pos: Vector3, label: string }? = nil
local spent = 0
local clock = 0

local CHAR = Color3.fromRGB(34, 31, 29)

local function threshold(kind: string): number
	if kind == "Glass" then
		return CFG.GlassPower
	elseif kind == "Panel" then
		return CFG.PanelPower
	elseif kind == "Solid" then
		return CFG.CarvePower
	end
	return CFG.PropPower
end

local function colorOf(inst: Instance): Color3
	if inst:IsA("BasePart") then
		return inst.Color
	end
	local part = inst:FindFirstChildWhichIsA("BasePart", true)
	return if part then part.Color else Color3.new(0.6, 0.6, 0.6)
end

local function takeOut(rec: Rec)
	if rec.dead then
		return
	end
	rec.dead = true
	if rec.b then
		load(rec.b, rec, rec.b.left, -1)
	end
	if rec.frag then
		fragments[rec] = nil
		fragmentCount -= 1
		recOf[rec.inst] = nil
		rec.inst:Destroy()
	else
		table.insert(out, { rec = rec, parent = rec.inst.Parent })
		rec.inst.Parent = nil
	end
end

local function tell(rec: Rec, at: Vector3, size: Vector3, blow: Blow)
	outFrom, outPower = blow.from, blow.power
	if #outbox < CFG.MaxPayload then
		table.insert(outbox, { p = at, s = size, c = colorOf(rec.inst), k = if rec.kind == "Glass" or rec.kind == "StreetProp" then rec.kind else "Chunk" })
	end
	local b = rec.b
	if b then
		dirty[b] = true
		b.by = blow.by or b.by
		table.insert(b.hits, at)
		if #b.hits > 4 then
			table.remove(b.hits, 1)
		end
	end
	if not blow.char then
		headline = { pos = at, label = if b then b.label else "a rua" }
	end
	if blow.by and hooks.reward and Teams.of(blow.by) == "Variant" then
		hooks.reward(blow.by, (CFG.PointsPerBreak :: any)[rec.kind] or 1)
	end
end

local function addFragment(rec: Rec, center: Vector3, size: Vector3, char: boolean): Rec
	local frag = (rec.inst :: BasePart):Clone()
	frag:ClearAllChildren()
	CollectionService:RemoveTag(frag, "WindowGlass") -- the light of a broken window is out
	frag.Size = size
	local cf = rec.cf * CFrame.new(center)
	frag.CFrame = cf
	if char and rec.kind ~= "Glass" then
		frag.Color = frag.Color:Lerp(CHAR, 0.5)
	end
	frag.CastShadow = math.max(size.X, size.Y, size.Z) > 5
	local piece = newRec(frag, cf, size, rec.kind, rec.b, true)
	fragments[piece] = true
	fragmentCount += 1
	addToGrid(piece)
	if rec.b then
		load(rec.b, piece, rec.b.left, 1)
	end
	frag.Parent = rec.inst.Parent
	return piece
end

local function pick(v: Vector3, axis: number): number
	return if axis == 1 then v.X elseif axis == 2 then v.Y else v.Z
end

-- A big hole in a wall gets stepped corners: two crossed boxes instead of one.
local function holeBoxes(size: Vector3, center: Vector3, half: Vector3, jagged: boolean): { { Vector3 } }
	if not jagged or fragmentCount > CFG.MaxFragments * 0.6 then
		return { { center, half } }
	end
	local thin = 1
	for axis = 2, 3 do
		if pick(size, axis) < pick(size, thin) then
			thin = axis
		end
	end
	local scale = { 1, 1, 1 }
	local u, v = thin % 3 + 1, (thin + 1) % 3 + 1
	if pick(half, u) < 4 or pick(half, v) < 4 or pick(size, u) < pick(half, u) * 2.4 or pick(size, v) < pick(half, v) * 2.4 then
		return { { center, half } }
	end
	scale[u] = 0.6
	local a = half * Vector3.new(scale[1], scale[2], scale[3])
	scale[u], scale[v] = 1, 0.6
	local b = half * Vector3.new(scale[1], scale[2], scale[3])
	return { { center, Carve.snap(a) }, { center, Carve.snap(b) } }
end

-- Cuts the box lo..hi (in the part's own space) out of `rec`.
local function cut(rec: Rec, lo: Vector3, hi: Vector3, blow: Blow)
	if rec.dead then
		-- cut by an earlier blow while this one waited: go on with its pieces
		for _, kid in rec.kids or {} do
			local off = rec.cf:PointToObjectSpace(kid.cf.Position)
			cut(kid, lo - off, hi - off, blow)
		end
		return
	end
	local part = rec.inst :: BasePart
	local size = rec.size
	local h = size / 2
	local a, b = lo:Max(-h), hi:Min(h)
	local d = b - a
	if d.X <= 0 or d.Y <= 0 or d.Z <= 0 then
		return
	end
	local share = (d.X * d.Y * d.Z) / (size.X * size.Y * size.Z)
	local biggest = math.max(size.X, size.Y, size.Z)
	local middle = rec.cf * ((a + b) / 2)
	if not (part:IsA("Part") and part.Shape == Enum.PartType.Block) then
		rec.wear += math.max(share, math.max(d.X, d.Y, d.Z) / biggest * 0.5)
		if rec.wear >= 0.5 then
			tell(rec, middle, size, blow)
			takeOut(rec)
		end
		return
	end
	tell(rec, middle, d, blow)
	if share >= CFG.SmallShare or biggest <= 2.5 then
		takeOut(rec)
		return
	end
	local pieces: { Carve.Box } = { { center = Vector3.zero, size = size } }
	for _, box in holeBoxes(size, (lo + hi) / 2, (hi - lo) / 2, blow.jagged) do
		local rest: { Carve.Box } = {}
		for _, piece in pieces do
			local parts, removed = Carve.subtract(piece.size, box[1] - piece.center, box[2])
			if removed == nil then
				table.insert(rest, piece)
			else
				for _, p in parts do
					table.insert(rest, { center = piece.center + p.center, size = p.size })
				end
			end
		end
		pieces = rest
	end
	-- slivers fall off with the hole
	local kept: { Carve.Box } = {}
	for _, p in pieces do
		local s = p.size
		if not ((s.X < 0.7 and size.X > 1.4) or (s.Y < 0.7 and size.Y > 1.4) or (s.Z < 0.7 and size.Z > 1.4)) then
			table.insert(kept, p)
		end
	end
	if fragmentCount > CFG.MaxFragments and #kept > 2 then
		table.sort(kept, function(p, q)
			return p.size.X * p.size.Y * p.size.Z > q.size.X * q.size.Y * q.size.Z
		end)
		kept = { kept[1], kept[2] }
	end
	local kids = {}
	for _, p in kept do
		table.insert(kids, addFragment(rec, p.center, p.size, blow.char))
	end
	rec.kids = kids
	takeOut(rec)
end

-- Where the path a -> b (part space) runs inside the box +- h: the two ends, or nil.
local function clip(a: Vector3, b: Vector3, h: Vector3): (Vector3?, Vector3?)
	local t0, t1 = 0, 1
	local d = b - a
	for axis = 1, 3 do
		local p, v, e = pick(a, axis), pick(d, axis), pick(h, axis)
		if math.abs(v) < 1e-6 then
			if math.abs(p) > e then
				return nil, nil
			end
		else
			local x, y = (-e - p) / v, (e - p) / v
			if x > y then
				x, y = y, x
			end
			t0, t1 = math.max(t0, x), math.min(t1, y)
			if t0 > t1 then
				return nil, nil
			end
		end
	end
	return a + d * t0, a + d * t1
end

-- Everything the path from -> to (a point when equal) reaches with `radius`. Returns the hits.
local function strike(from: Vector3, to: Vector3, radius: number, blow: Blow): number
	if resetting then
		return 0
	end
	local half = math.clamp(radius * 0.8, 1, CFG.CarveMaxHalf)
	local reach = Vector3.one * math.max(radius, half)
	local n = 0
	local carving = blow.power >= CFG.CarvePower
	for _, rec in query(from:Min(to) - reach, from:Max(to) + reach) do
		if blow.power < threshold(rec.kind) then
			continue
		end
		local a, b = rec.cf:PointToObjectSpace(from), rec.cf:PointToObjectSpace(to)
		local h = rec.size / 2
		if rec.kind == "StreetProp" then
			if clip(a, b, h + Vector3.one * radius) then
				n += 1
				tell(rec, rec.cf.Position, rec.size, blow)
				takeOut(rec)
			end
			continue
		end
		-- a weak blow (a punch) only opens what it touches
		local size = if carving then half else math.min(half, 3)
		-- thin parts must really be touched; the hole does not run along them at a shallow angle
		local pad = Vector3.new(
			if rec.size.X < 3 then size * 0.6 else size * 0.9,
			if rec.size.Y < 3 then size * 0.6 else size * 0.9,
			if rec.size.Z < 3 then size * 0.6 else size * 0.9
		)
		local p, q = clip(a, b, h + pad)
		if p == nil or q == nil then
			continue
		end
		n += 1
		local e = Vector3.one * (if rec.kind == "Glass" then size * 1.25 else size)
		local lo, hi = Carve.snap(p:Min(q) - e), Carve.snap(p:Max(q) + e)
		if spent < CFG.CutBudget then
			local t = os.clock()
			cut(rec, lo, hi, blow)
			spent += os.clock() - t
		else
			table.insert(jobs, { rec = rec, lo = lo, hi = hi, blow = blow })
		end
	end
	return n
end

-- The other services it talks to (start() wires them; tests pass their own).
function DestructionService.connect(h: Hooks)
	hooks = h
end

function DestructionService.panic(pos: Vector3, radius: number)
	local now = os.clock()
	if now - lastPanic < CFG.PanicInterval then
		return
	end
	lastPanic = now
	if hooks.panic then
		hooks.panic(pos, radius)
	end
end

-- Buildings --------------------------------------------------------------------------------------

type Rubble = { at: number, parent: Instance, middle: Vector3, size: Vector3, colors: { Color3 } } -- middle: on the ground
local falling: { Rec } = {} -- parts of a fallen building waiting to be taken out
local rubble: { Rubble } = {}
local burning = 0

local function stopFire(b: Building)
	if b.state == "Burning" then
		burning -= 1
		b.state = "Critical"
	end
	table.clear(b.fires)
	if hooks.send then
		hooks.send("FireOut", { id = b.model.Name, at = b.min })
	end
end

local function sendFire(b: Building, flames: boolean)
	if hooks.send then
		hooks.send("Fire", { id = b.model.Name, at = b.min, points = b.fires, flames = flames, seconds = BLD.FireSeconds })
	end
end

-- The building is critical: it smokes from its wounds, and may catch fire.
local function critical(b: Building, always: boolean?)
	b.state = "Critical"
	b.fires = table.clone(b.hits)
	local flames = burning < BLD.MaxFires and (always or rng:NextNumber() < BLD.FireChance)
	if flames then
		b.state = "Burning"
		burning += 1
		b.burnUntil = clock + BLD.FireSeconds
		b.nextBurn = clock + BLD.BurnEvery
		if hooks.news then
			hooks.news("Fire", b.fires[1] or b.min, b.label)
		end
	end
	sendFire(b, flames)
end

-- Takes everything from floor `floor` up out of the building; walls crossing that height keep a stump.
-- Returns a few of its colours.
local function strip(b: Building, floor: number): { Color3 }
	local cutY = b.min.Y + (floor - 1) * FLOOR
	local colors: { Color3 } = {}
	for _, d in b.model:GetDescendants() do
		local rec = recOf[d]
		if rec == nil or rec.dead then
			continue
		end
		local y, h = rec.cf.Position.Y, rec.half.Y
		local bottom, top = y - h, y + h
		if top <= cutY + 2.5 then
			continue
		end
		local upright = rec.kind ~= "Glass" and rec.cf.UpVector.Y > 0.99 and d:IsA("Part") and (d :: Part).Shape == Enum.PartType.Block
		local stump = math.max(cutY, bottom) + rng:NextNumber(0.5, 8) - bottom
		if upright and bottom < cutY + 2 and 2 * h > 6 and stump > 1.5 and stump < 2 * h - 2 then
			addFragment(rec, Vector3.new(0, stump / 2 - h, 0), Vector3.new(rec.size.X, stump, rec.size.Z), true)
		end
		if #colors < 8 and rec.kind ~= "Glass" then
			table.insert(colors, colorOf(d))
		end
		rec.dead = true
		load(b, rec, b.left, -1)
		table.insert(falling, rec)
	end
	for i = floor, #b.total do
		b.total[i], b.left[i] = 0, 0
	end
	return colors
end

-- Everything from floor `floor` up comes down.
local function collapse(b: Building, floor: number)
	local cutY = b.min.Y + (floor - 1) * FLOOR
	local lo, hi = Vector3.new(b.min.X, cutY, b.min.Z), b.max
	local colors = strip(b, floor)
	if hooks.send then
		hooks.send("Collapse", { model = b.model, y = cutY, min = lo, max = hi, color = colors[1], seconds = BLD.FallSeconds })
	end
	if hooks.evacuate then
		hooks.evacuate(lo, hi)
	end
	if hooks.crush then
		hooks.crush(b.min, hi, b.by, BLD.CrushDamage)
	end
	if hooks.news then
		hooks.news("Collapse", (lo + hi) / 2, b.label)
	end
	if b.by and hooks.reward and Teams.of(b.by) == "Variant" then
		hooks.reward(b.by, CFG.PointsPerBreak.Collapse, true)
	end
	if #colors > 0 then
		table.insert(rubble, {
			at = clock + BLD.FallSeconds * 0.5, parent = b.model, colors = colors,
			middle = Vector3.new((lo.X + hi.X) / 2, cutY, (lo.Z + hi.Z) / 2), size = hi - lo,
		})
	end
	b.max = Vector3.new(b.max.X, cutY, b.max.Z)
	table.clear(b.hits)
	stopFire(b)
	if floor == 1 then
		b.state = "Fallen"
		return
	end
	-- what is left smokes from the break, and may burn on
	local size = b.max - b.min
	for _ = 1, 3 do
		table.insert(b.hits, Vector3.new(b.min.X + size.X * rng:NextNumber(0.15, 0.85), cutY + 1, b.min.Z + size.Z * rng:NextNumber(0.15, 0.85)))
	end
	critical(b)
end

local function dropRubble(r: Rubble)
	local size, middle = r.size, r.middle
	for _ = 1, BLD.Rubble do
		local x, z = rng:NextNumber(-0.42, 0.42), rng:NextNumber(-0.42, 0.42)
		local s = Vector3.new(rng:NextNumber(5, 14), rng:NextNumber(2, 5), rng:NextNumber(4, 10))
		local heap = 1 - math.max(math.abs(x), math.abs(z)) * 2 -- higher in the middle
		local p = Instance.new("Part")
		p.Name = "Rubble"
		p.Anchored = true
		p.CanTouch = false
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Color = r.colors[rng:NextInteger(1, #r.colors)]:Lerp(Color3.fromRGB(110, 106, 100), 0.45)
		p.Size = s
		local cf = CFrame.new(middle.X + x * size.X, middle.Y + 0.8 + heap * rng:NextNumber(1, 5), middle.Z + z * size.Z)
			* CFrame.Angles(rng:NextNumber(-0.35, 0.35), rng:NextNumber(0, 6.2), rng:NextNumber(-0.35, 0.35))
		p.CFrame = cf
		local rec = newRec(p, cf, s, "Solid", nil, true)
		fragments[rec] = true
		fragmentCount += 1
		addToGrid(rec)
		p.Parent = r.parent
	end
end

local function check(b: Building)
	if b.state == "Fallen" then
		return
	end
	local strongest, all, left = 0, 0, 0
	for i, total in b.total do
		strongest = math.max(strongest, total)
		all += total
		left += math.max(b.left[i], 0)
	end
	local worst = 1
	for i, total in b.total do
		if total > strongest * 0.25 then -- parapets and masts do not decide
			local share = b.left[i] / total
			if share < BLD.CollapseFloor then
				collapse(b, i)
				return
			end
			worst = math.min(worst, share)
		end
	end
	if b.state == "Whole" and all > 0 and (worst < BLD.CriticalFloor or left / all < BLD.CriticalTotal) then
		critical(b)
	end
end

-- The fire climbs and eats: a charred hole near one of its points, which becomes a new point.
local function burn(b: Building)
	b.nextBurn = clock + BLD.BurnEvery
	if clock >= b.burnUntil then
		stopFire(b)
		return
	end
	local from = b.fires[rng:NextInteger(1, math.max(#b.fires, 1))]
	if from == nil then
		return
	end
	local at = from + Vector3.new(rng:NextNumber(-9, 9), rng:NextNumber(-1, 9), rng:NextNumber(-9, 9))
	at = at:Max(b.min):Min(b.max)
	if strike(at, at, BLD.BurnRadius, { from = at, power = CFG.CarvePower, by = b.by, char = true, jagged = false }) > 0 then
		table.insert(b.fires, at)
		if #b.fires > 5 then
			table.remove(b.fires, 1)
		end
		sendFire(b, true)
	end
end

-- One server frame -------------------------------------------------------------------------------

function DestructionService.step(t: number)
	clock = t
	spent = 0
	-- cuts that waited
	local start = os.clock()
	while firstJob <= #jobs and os.clock() - start < CFG.CutBudget do
		local job = jobs[firstJob]
		firstJob += 1
		cut(job.rec, job.lo, job.hi, job.blow)
	end
	if firstJob > #jobs and firstJob > 1 then
		table.clear(jobs)
		firstJob = 1
	end
	spent = os.clock() - start
	-- fallen buildings leave the world a few parts at a time
	for _ = 1, math.min(CFG.RemovePerFrame, #falling) do
		local rec = table.remove(falling) :: Rec
		if rec.frag then
			if fragments[rec] then
				fragments[rec] = nil
				fragmentCount -= 1
			end
			recOf[rec.inst] = nil
			rec.inst:Destroy()
		else
			table.insert(out, { rec = rec, parent = rec.inst.Parent })
			rec.inst.Parent = nil
		end
	end
	for i = #rubble, 1, -1 do
		if t >= rubble[i].at then
			dropRubble(table.remove(rubble, i) :: Rubble)
		end
	end
	if firstJob > #jobs then
		for b in dirty do
			dirty[b] = nil
			check(b)
		end
	end
	if burning > 0 then
		for _, b in buildings do
			if b.state == "Burning" and t >= b.nextBurn then
				burn(b)
			end
		end
	end
	if #outbox > 0 and t - lastSend >= CFG.SendInterval then
		lastSend = t
		if hooks.send then
			hooks.send("Breaks", { from = outFrom, power = outPower, list = outbox })
		end
		outbox = {}
		if headline and hooks.news then
			hooks.news("Destruction", headline.pos, headline.label)
		end
		headline = nil
	end
end

local function bad(v: any): boolean
	return typeof(v) ~= "Vector3" or v ~= v or v.X ~= v.X or v.Y ~= v.Y or v.Z ~= v.Z
end

local function blowAt(from: Vector3, to: Vector3, radius: number, power: number, attacker: Instance?, jagged: boolean): number
	local n = strike(from, to, radius, { from = from, power = power, by = attacker, char = false, jagged = jagged })
	if n > 0 then
		DestructionService.panic(to, math.max(60, radius * 2))
	end
	return n
end

-- Breaks everything within `radius` of `pos` that `power` is strong enough for.
function DestructionService.impact(pos: Vector3, radius: number, power: number, attacker: Instance?): number
	if bad(pos) or type(radius) ~= "number" or type(power) ~= "number" or radius ~= radius or power ~= power then
		return 0
	end
	radius = math.clamp(radius, 0, 80)
	if hooks.knock then
		hooks.knock(pos, radius, power)
	end
	return blowAt(pos, pos, radius, power, attacker, true)
end

-- Breaks what a moving thing passes through on the way from `from` to `to`: a capsule of `radius`.
function DestructionService.sweep(from: Vector3, to: Vector3, radius: number, power: number, attacker: Instance?): number
	if bad(from) or bad(to) or type(radius) ~= "number" or type(power) ~= "number" or radius ~= radius or power ~= power then
		return 0
	end
	radius = math.clamp(radius, 0.5, 20)
	if (to - from).Magnitude > 400 then
		from = to -- a teleport is not a path
	end
	local n = blowAt(from, to, radius, power, attacker, radius >= 6)
	if n > 0 and hooks.knock and os.clock() - lastKnock > 0.2 then
		lastKnock = os.clock()
		hooks.knock(to, radius, power)
	end
	return n
end

-- The nearest standing buildings within `range` of `pos` that are not around it: { model, min, max }.
function DestructionService.pickBuildings(pos: Vector3, range: number, count: number): { { model: Model, min: Vector3, max: Vector3 } }
	local found: { { b: Building, d: number } } = {}
	if bad(pos) or resetting then
		return {}
	end
	ensure(pos - Vector3.new(range, 50, range), pos + Vector3.new(range, 50, range))
	for _, b in buildings do
		local dx = math.max(b.min.X - pos.X, 0, pos.X - b.max.X)
		local dz = math.max(b.min.Z - pos.Z, 0, pos.Z - b.max.Z)
		local d = math.sqrt(dx * dx + dz * dz)
		if b.state ~= "Fallen" and d > 2 and d < range and b.max.Y - b.min.Y > FLOOR then
			table.insert(found, { b = b, d = d })
		end
	end
	table.sort(found, function(x, y)
		return x.d < y.d
	end)
	local list = {}
	for i = 1, math.min(count, #found) do
		local b = found[i].b
		table.insert(list, { model = b.model, min = b.min, max = b.max })
	end
	return list
end

-- Tears a whole building off the ground. The clients carry it to `target` in `seconds`.
function DestructionService.uproot(model: Model, target: Vector3, seconds: number, by: Instance?): { Color3 }
	local b = buildings[model]
	if b == nil or b.state == "Fallen" or resetting then
		return {}
	end
	b.by = by
	local lo, hi = b.min, b.max
	if hooks.send then
		hooks.send("Uproot", { model = model, min = lo, max = hi, target = target, seconds = seconds })
	end
	local colors = strip(b, 1)
	stopFire(b)
	b.max = Vector3.new(hi.X, lo.Y, hi.Z)
	b.state = "Fallen"
	table.clear(b.hits)
	if hooks.evacuate then
		hooks.evacuate(lo, hi)
	end
	if hooks.news then
		hooks.news("Collapse", (lo + hi) / 2, b.label)
	end
	DestructionService.panic(target, 140)
	return colors
end

-- Test menu: brings a whole building down, or sets it on fire. False = it cannot (already down, too many fires).
function DestructionService.demolish(model: Model, by: Instance?): boolean
	local b = buildings[model]
	if b == nil or b.state == "Fallen" or resetting then
		return false
	end
	b.by = by
	collapse(b, 1)
	return true
end

function DestructionService.ignite(model: Model, by: Instance?): boolean
	local b = buildings[model]
	if b == nil or b.state == "Fallen" or b.state == "Burning" or resetting or burning >= BLD.MaxFires then
		return false
	end
	b.by = by
	local size = b.max - b.min
	for _ = 1, 3 do -- where it starts, low on the walls
		table.insert(b.hits, Vector3.new(b.min.X + size.X * rng:NextNumber(), b.min.Y + rng:NextNumber(4, 14), if rng:NextNumber() < 0.5 then b.min.Z else b.max.Z))
	end
	critical(b, true)
	return b.state == "Burning"
end

-- Leaves a heap of rubble on the ground; it goes with the next reset.
function DestructionService.heap(pos: Vector3, radius: number, colors: { Color3 })
	local parent = Workspace:FindFirstChild("City")
	if parent and #colors > 0 and not bad(pos) then
		dropRubble({ at = clock, parent = parent, middle = pos, size = Vector3.new(radius * 1.5, 0, radius * 1.5), colors = colors })
	end
end

function DestructionService.brokenCount(): number
	return #out
end

function DestructionService.fragmentCount(): number
	return fragmentCount
end

function DestructionService.entryCount(): number
	return entryCount
end

function DestructionService.building(model: Instance): any
	return buildings[model]
end

-- Puts the city back. `spread` = a few parts per frame (yields); without it, all at once.
function DestructionService.resetAll(spread: boolean?): number
	resetting = true
	local n = #out
	table.clear(jobs)
	firstJob = 1
	table.clear(dirty)
	table.clear(rubble)
	outbox = {}
	headline = nil
	burning = 0
	if hooks.send then
		hooks.send("Reset", {})
	end
	local done = 0
	local function breathe()
		done += 1
		if spread and done % (CFG.RemovePerFrame * 2) == 0 then
			task.wait()
		end
	end
	for _, rec in falling do -- still in the world: nothing to put back
		if not rec.frag then
			rec.dead = false
			rec.kids = nil
			rec.wear = 0
		end
	end
	table.clear(falling)
	local gone = fragments
	fragments = {}
	fragmentCount = 0
	for rec in gone do
		rec.dead = true
		recOf[rec.inst] = nil
		rec.inst:Destroy()
		breathe()
	end
	local back = out
	out = {}
	for i = #back, 1, -1 do
		local rec = back[i].rec
		rec.inst.Parent = back[i].parent
		rec.dead = false
		rec.kids = nil
		rec.wear = 0
		breathe()
	end
	for _, b in buildings do
		b.state = "Whole"
		b.total = table.clone(b.full)
		b.left = table.clone(b.full)
		b.max = Vector3.new(b.max.X, b.top, b.max.Z)
		b.by = nil
		table.clear(b.hits)
		table.clear(b.fires)
	end
	resetting = false
	return n
end

function DestructionService.start()
	local Services = script.Parent
	local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
	local EconomyService = require(Services:WaitForChild("EconomyService")) :: any
	local NewsService = require(Services:WaitForChild("NewsService")) :: any
	local TrafficService = require(Services:WaitForChild("TrafficService")) :: any
	local MatchService = require(Services:WaitForChild("MatchService")) :: any
	local CombatService = require(Services:WaitForChild("CombatService")) :: any
	local RescueService = require(Services:WaitForChild("RescueService")) :: any
	local PedestrianService = require(Services:WaitForChild("PedestrianService")) :: any
	local remote = Net.get("CityEvent")
	DestructionService.connect({
		send = function(kind: string, payload: any)
			remote:FireAllClients(kind, payload)
		end,
		reward = function(player: Instance, points: number, fell: boolean?)
			if player:IsA("Player") then -- bots earn nothing
				EconomyService.rewardDestruction(player, points, fell)
			end
		end,
		news = NewsService.report,
		knock = TrafficService.knock,
		crush = CombatService.crush,
		evacuate = RescueService.evacuate,
		panic = PedestrianService.panic,
	})
	local city = Workspace:WaitForChild("City")
	eachUnit(city, function(node)
		local cf, size = (node :: Model):GetBoundingBox()
		table.insert(units, { node = node, x = cf.Position.X, z = cf.Position.Z, r = math.max(size.X, size.Z) / 2, done = false })
	end)
	pending = #units
	task.spawn(function()
		local slice = os.clock()
		for _, u in units do
			finishUnit(u)
			if os.clock() - slice > 0.004 then
				task.wait()
				slice = os.clock()
			end
		end
		print(`[DestructionService] {entryCount} breakable pieces indexed`)
	end)
	RunService.Heartbeat:Connect(function()
		DestructionService.step(os.clock())
	end)
	MatchService.onPhase(function(phase: string)
		if phase == "Cleanup" then
			task.spawn(DestructionService.resetAll, true)
		end
	end)
end

return DestructionService

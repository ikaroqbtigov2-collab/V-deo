--!strict
-- Destruction. The server owns what is broken:
--   * facade panels / glass (tag Breakable, attribute BreakKind) and whole street props (tag
--     StreetProp) break whole;
--   * every other part of the buildings (walls, piers, floors, roofs, furniture: Shared.City.Carve
--     says which) gets a hole cut where it is hit: the part is replaced by the pieces around the hole
--     (box subtraction, in the part's own axes), so it breaks exactly there. Ground, streets, cars
--     and people are never cut.
-- Broken / cut originals are un-parented and remembered and the pieces are tracked, so resetAll()
-- puts the city back without rebuilding it.
-- Debris and dust are client visuals: the server sends one "Breaks" CityEvent per impact and
-- DebrisController spawns pooled pieces (max CityConfig.Destruction.MaxDebris).
--
-- API: impact(pos, radius, power, attacker?) -> number broken
--      sweep(from, to, radius, power, attacker?) -> number broken along a path (bodies, cars)
--      panic(pos, radius)  (pedestrians flee; also used by combat for fights)
--      resetAll(), index(root), brokenCount()

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared:WaitForChild("Config"):WaitForChild("CityConfig"))
local Carve = require(Shared:WaitForChild("City"):WaitForChild("Carve"))

local CFG = CityConfig.Destruction

local DestructionService = {}

type Entry = {
	inst: Instance,
	cf: CFrame,
	half: Vector3,
	kind: string,
	label: string,
	color: Color3,
	parent: Instance?,
	broken: boolean,
}

local entries: { Entry } = {}
local cells: { [number]: { Entry } } = {}
local broken: { Entry } = {}
local indexed: { [Instance]: boolean } = {}

type Hooks = {
	send: ((kind: string, payload: any) -> ())?,
	reward: ((player: Player, points: number) -> ())?,
	news: ((pos: Vector3, detail: string) -> ())?,
	knock: ((pos: Vector3, radius: number, power: number) -> ())?,
}
local hooks: Hooks = {}
local lastPanic = -math.huge

-- What the news calls the thing that was hit.
local function labelFor(inst: Instance): string
	if inst:IsA("Model") and CollectionService:HasTag(inst, "StreetProp") then
		return "a rua"
	end
	local node: Instance? = inst.Parent
	while node and node ~= Workspace do
		local name = node.Name
		if name == "ShoppingGaleria" then
			return "o shopping"
		elseif name == "Hospital" then
			return "o hospital"
		elseif name == "Escola" then
			return "a escola"
		elseif string.find(name, "TwinTower", 1, true) or name == "SkyBridge" then
			return "as torres gêmeas"
		elseif string.find(name, "House_", 1, true) then
			return "uma casa"
		elseif string.find(name, "Warehouse", 1, true) then
			return "um galpão"
		elseif name == "Capela" then
			return "a capela"
		end
		local style = node:GetAttribute("Style")
		if style == "hotel" then
			return "um hotel"
		elseif style == "office" then
			return "um prédio comercial"
		elseif style == "apartment" then
			return "um prédio residencial"
		elseif style == "shop" then
			return "uma loja"
		elseif style == "mall" then
			return "o shopping"
		elseif style == "school" then
			return "a escola"
		end
		node = node.Parent
	end
	if inst.Name == "Container" then
		return "os contêineres"
	end
	return "um prédio"
end

-- Cell coordinates packed into one number (userdata keys would hash by identity, not value).
local function cellOf(x: number, z: number): (number, number)
	return math.floor(x / CFG.CellSize), math.floor(z / CFG.CellSize)
end

local function key(cx: number, cz: number): number
	return (cx + 4096) * 8192 + (cz + 4096)
end

local function addEntry(e: Entry)
	table.insert(entries, e)
	local r = e.cf.RightVector
	local u = e.cf.UpVector
	local l = e.cf.LookVector
	local h = e.half
	local ex = math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z
	local ez = math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z
	local p = e.cf.Position
	local ax, az = cellOf(p.X - ex, p.Z - ez)
	local bx, bz = cellOf(p.X + ex, p.Z + ez)
	for cx = ax, bx do
		for cz = az, bz do
			local k = key(cx, cz)
			local list = cells[k]
			if list == nil then
				list = {}
				cells[k] = list
			end
			table.insert(list, e)
		end
	end
end

local function firstColor(model: Instance): Color3
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			return d.Color
		end
	end
	return Color3.new(0.6, 0.6, 0.6)
end

-- Indexes every breakable under `root` (call again for new instances; already indexed are skipped).
function DestructionService.index(root: Instance): number
	local added = 0
	for _, d in root:GetDescendants() do
		if indexed[d] then
			continue
		end
		if d:IsA("BasePart") and CollectionService:HasTag(d, "Breakable") then
			indexed[d] = true
			local kind = d:GetAttribute("BreakKind")
			addEntry({
				inst = d,
				cf = d.CFrame,
				half = d.Size / 2,
				kind = if type(kind) == "string" then kind else "Panel",
				label = labelFor(d),
				color = d.Color,
				parent = nil,
				broken = false,
			})
			added += 1
		elseif d:IsA("Model") and CollectionService:HasTag(d, "StreetProp") then
			indexed[d] = true
			local cf, size = d:GetBoundingBox()
			addEntry({ inst = d, cf = cf, half = size / 2, kind = "StreetProp", label = "a rua", color = firstColor(d), parent = nil, broken = false })
			added += 1
		end
	end
	return added
end

local function threshold(kind: string): number
	if kind == "Glass" then
		return CFG.GlassPower
	elseif kind == "Panel" then
		return CFG.PanelPower
	end
	return CFG.PropPower
end

-- Distance from p to the entry's box.
local function distanceTo(e: Entry, p: Vector3): number
	local lp = e.cf:PointToObjectSpace(p)
	local h = e.half
	local c = Vector3.new(math.clamp(lp.X, -h.X, h.X), math.clamp(lp.Y, -h.Y, h.Y), math.clamp(lp.Z, -h.Z, h.Z))
	return (lp - c).Magnitude
end

function DestructionService.panic(pos: Vector3, radius: number)
	local now = os.clock()
	if now - lastPanic < CFG.PanicInterval then
		return
	end
	lastPanic = now
	if hooks.send then
		hooks.send("Panic", { pos = pos, radius = radius })
	end
end

type Acc = { seen: { [Entry]: boolean }, payload: { any }, points: number, headline: string? }

local function newAcc(): Acc
	return { seen = {}, payload = {}, points = 0, headline = nil }
end

-- Carving ---------------------------------------------------------------------------------------

type Solid = { part: BasePart, dead: boolean }
local solidCells: { [number]: { Solid } } = {}
local solidOf: { [BasePart]: Solid } = {}
local carved: { { part: BasePart, parent: Instance } } = {} -- originals taken out
local fragments: { [BasePart]: boolean } = {} -- pieces made by carving
local fragmentCount = 0
local rng = Random.new()

local function addSolid(part: BasePart)
	local rec = { part = part, dead = false }
	solidOf[part] = rec
	local half = Carve.worldHalf(part.CFrame, part.Size)
	local p = part.Position
	local ax, az = cellOf(p.X - half.X, p.Z - half.Z)
	local bx, bz = cellOf(p.X + half.X, p.Z + half.Z)
	for cx = ax, bx do
		for cz = az, bz do
			local k = key(cx, cz)
			local list = solidCells[k]
			if list == nil then
				list = {}
				solidCells[k] = list
			end
			table.insert(list, rec)
		end
	end
end

-- Indexes every part that may be carved under `root` (the city's Regions folder).
function DestructionService.indexSolids(root: Instance): number
	table.clear(solidCells)
	table.clear(solidOf)
	local n = 0
	for _, d in root:GetDescendants() do
		if Carve.eligible(d, root) then
			addSolid(d :: BasePart)
			n += 1
		end
	end
	return n
end

local function takeOut(part: BasePart)
	local rec = solidOf[part]
	if rec then
		rec.dead = true
		solidOf[part] = nil
	end
	if fragments[part] then
		fragments[part] = nil
		fragmentCount -= 1
		part:Destroy()
	elseif part.Parent then
		table.insert(carved, { part = part, parent = part.Parent })
		part.Parent = nil
	end
end

local function chunk(acc: Acc, at: Vector3, size: Vector3, part: BasePart)
	acc.points += (CFG.PointsPerBreak :: any).Chunk or 1
	if acc.headline == nil then
		acc.headline = labelFor(part)
	end
	if #acc.payload < CFG.MaxPayload then
		table.insert(acc.payload, { p = at, s = size, c = part.Color, k = "Chunk" })
	end
end

-- Cuts a cube of half size `half` around `center` out of every carvable part it touches.
local function carveCube(center: Vector3, half: number, acc: Acc)
	local ax, az = cellOf(center.X - half, center.Z - half)
	local bx, bz = cellOf(center.X + half, center.Z + half)
	local found: { BasePart } = {}
	local seen: { [BasePart]: boolean } = {}
	for cx = ax, bx do
		for cz = az, bz do
			local list = solidCells[key(cx, cz)]
			if list then
				local i = 1
				while i <= #list do
					local rec = list[i]
					if rec.dead or rec.part.Parent == nil then
						list[i] = list[#list] -- drop stale records as we go
						list[#list] = nil
						continue
					end
					local part = rec.part
					if not seen[part] then
						seen[part] = true
						local wh = Carve.worldHalf(part.CFrame, part.Size)
						local d = part.Position - center
						-- the hole is a cube in the part's axes: reach it with its circumscribed radius
						local reach = half * 1.75
						if math.abs(d.X) <= wh.X + reach and math.abs(d.Y) <= wh.Y + reach and math.abs(d.Z) <= wh.Z + reach then
							table.insert(found, part)
						end
					end
					i += 1
				end
			end
		end
	end
	for _, part in found do
		local cf = part.CFrame
		local isBlock = part:IsA("Part") and (part :: Part).Shape == Enum.PartType.Block
		if not isBlock then
			-- wedges, cylinders, balls: the small ones go whole, the big ones stay
			local local_ = cf:PointToObjectSpace(center)
			if math.max(part.Size.X, part.Size.Y, part.Size.Z) <= half * 2.4 and local_.Magnitude <= half * 1.75 + part.Size.Magnitude / 2 then
				chunk(acc, part.Position, part.Size, part)
				takeOut(part)
			end
			continue
		end
		local pieces, removed = Carve.subtract(part.Size, Carve.snap(cf:PointToObjectSpace(center)), Vector3.new(half, half, half))
		if removed == nil then
			continue
		end
		if fragmentCount + #pieces > CFG.MaxFragments then
			continue -- the match has cut enough: this part stays
		end
		for _, piece in pieces do
			local frag = part:Clone()
			if frag == nil then
				continue
			end
			frag:ClearAllChildren()
			frag.Size = piece.size
			frag.CFrame = cf * CFrame.new(piece.center)
			frag.Parent = part.Parent
			fragments[frag] = true
			fragmentCount += 1
			addSolid(frag)
		end
		chunk(acc, cf * removed.center, removed.size, part)
		takeOut(part)
	end
end

-- A ragged hole of about `radius` at `pos`: one cube plus two smaller ones off its edge.
local function carveAt(pos: Vector3, radius: number, acc: Acc)
	local half = math.clamp(radius * 0.8, 1, CFG.CarveMaxHalf)
	carveCube(pos, half, acc)
	if half >= 2.5 then
		for _ = 1, 2 do
			local dir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
			if dir.Magnitude > 0.05 then
				carveCube(pos + dir.Unit * half * 0.75, half * 0.45, acc)
			end
		end
	end
end

function DestructionService.fragmentCount(): number
	return fragmentCount
end

-- Marks as broken every entry within `radius` of `pos` that `power` is strong enough for, and cuts
-- a hole there in whatever else of the buildings is in reach.
local collectEntries: (pos: Vector3, radius: number, power: number, acc: Acc) -> ()
local function collect(pos: Vector3, radius: number, power: number, acc: Acc)
	collectEntries(pos, radius, power, acc)
	if power >= CFG.CarvePower then
		carveAt(pos, radius, acc)
	end
end
collectEntries = function(pos: Vector3, radius: number, power: number, acc: Acc)
	local ax, az = cellOf(pos.X - radius, pos.Z - radius)
	local bx, bz = cellOf(pos.X + radius, pos.Z + radius)
	for cx = ax, bx do
		for cz = az, bz do
			local list = cells[key(cx, cz)]
			if list then
				for _, e in list do
					if not acc.seen[e] and not e.broken then
						if power >= threshold(e.kind) and distanceTo(e, pos) <= radius then
							acc.seen[e] = true
							e.broken = true
							e.parent = e.inst.Parent
							e.inst.Parent = nil
							table.insert(broken, e)
							acc.points += (CFG.PointsPerBreak :: any)[e.kind] or 1
							if acc.headline == nil or e.kind ~= "StreetProp" then
								acc.headline = e.label
							end
							if #acc.payload < CFG.MaxPayload then
								table.insert(acc.payload, { p = e.cf.Position, s = e.half * 2, c = e.color, k = e.kind })
							end
						end
					end
				end
			end
		end
	end
end

-- Sends the debris, scares people, pays the variant and tells the news.
local function finish(pos: Vector3, radius: number, power: number, attacker: Player?, acc: Acc): number
	if hooks.knock then
		hooks.knock(pos, radius, power)
	end
	if #acc.payload > 0 then
		if hooks.send then
			hooks.send("Breaks", { from = pos, power = power, list = acc.payload })
		end
		lastPanic = -math.huge
		DestructionService.panic(pos, math.max(60, radius * 2))
		if attacker and attacker:GetAttribute("Team") == "Variant" and hooks.reward then
			hooks.reward(attacker, acc.points)
		end
		if hooks.news and acc.headline then
			hooks.news(pos, acc.headline)
		end
	end
	return #acc.payload
end

local function bad(v: any): boolean
	return typeof(v) ~= "Vector3" or v ~= v or v.X ~= v.X or v.Y ~= v.Y or v.Z ~= v.Z
end

-- Breaks everything breakable within `radius` of `pos` that `power` is strong enough for.
function DestructionService.impact(pos: Vector3, radius: number, power: number, attacker: Player?): number
	if bad(pos) or type(radius) ~= "number" or type(power) ~= "number" then
		return 0
	end
	if radius ~= radius or power ~= power then
		return 0 -- NaN guard
	end
	radius = math.clamp(radius, 0, 80)
	local acc = newAcc()
	collect(pos, radius, power, acc)
	return finish(pos, radius, power, attacker, acc)
end

-- Breaks what a moving thing (a thrown body, a fast flier, a thrown car) passes through on the way
-- from `from` to `to`: a capsule of `radius`. Returns how many pieces broke.
function DestructionService.sweep(from: Vector3, to: Vector3, radius: number, power: number, attacker: Player?): number
	if bad(from) or bad(to) or type(radius) ~= "number" or type(power) ~= "number" or radius ~= radius or power ~= power then
		return 0
	end
	radius = math.clamp(radius, 0.5, 20)
	local d = to - from
	local len = d.Magnitude
	if len > 400 then
		from, d, len = to, Vector3.zero, 0 -- a teleport is not a path
	end
	local steps = math.clamp(math.ceil(len / (radius * 0.8)), 1, 60)
	local acc = newAcc()
	for i = 0, steps do
		collect(from + d * (i / steps), radius, power, acc)
	end
	if #acc.payload == 0 then
		return 0 -- nothing broke: no news, no panic, no traffic knock every frame
	end
	return finish(to, radius, power, attacker, acc)
end

function DestructionService.brokenCount(): number
	return #broken
end

function DestructionService.entryCount(): number
	return #entries
end

-- Puts every broken piece back (reverse order so nested props return into their parents).
function DestructionService.resetAll(): number
	for frag in fragments do
		frag:Destroy()
	end
	table.clear(fragments)
	fragmentCount = 0
	-- the pieces' records drop out of the grid lazily (no parent); the originals go back in
	for i = #carved, 1, -1 do
		local rec = carved[i]
		rec.part.Parent = rec.parent
		addSolid(rec.part)
	end
	table.clear(carved)
	local n = #broken
	for i = n, 1, -1 do
		local e = broken[i]
		if e.parent then
			e.inst.Parent = e.parent
		end
		e.broken = false
		e.parent = nil
	end
	table.clear(broken)
	if hooks.send then
		hooks.send("Reset", {})
	end
	return n
end

function DestructionService.start()
	local Services = script.Parent
	local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
	local EconomyService = require(Services:WaitForChild("EconomyService")) :: any
	local NewsService = require(Services:WaitForChild("NewsService")) :: any
	local TrafficService = require(Services:WaitForChild("TrafficService")) :: any
	local MatchService = require(Services:WaitForChild("MatchService")) :: any
	local remote = Net.get("CityEvent")
	hooks = {
		send = function(kind: string, payload: any)
			remote:FireAllClients(kind, payload)
		end,
		reward = function(player: Player, points: number)
			EconomyService.rewardDestruction(player, points)
		end,
		news = function(pos: Vector3, detail: string)
			NewsService.report("Destruction", pos, detail)
		end,
		knock = function(pos: Vector3, radius: number, power: number)
			TrafficService.knock(pos, radius, power)
		end,
	}
	local city = Workspace:WaitForChild("City")
	local count = DestructionService.index(city)
	local regions = city:FindFirstChild("Regions")
	local solids = if regions then DestructionService.indexSolids(regions) else 0
	print(`[DestructionService] {count} breakable pieces, {solids} carvable parts indexed`)
	MatchService.onPhase(function(phase: string)
		if phase == "Cleanup" then
			DestructionService.resetAll()
		end
	end)
end

return DestructionService

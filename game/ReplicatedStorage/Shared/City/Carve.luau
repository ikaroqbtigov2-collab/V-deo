--!strict
-- Carving holes in the city's buildings: pure box math plus the rule of what may be carved.
-- Used by DestructionService (the server cuts the parts) and CombatController (a fast body stops
-- colliding with what it is about to break, so it goes through instead of bouncing off).
--
-- A hit removes a box (in the part's own axes, snapped to half studs, so the hole follows the
-- building's blocks) and leaves up to six pieces around it: the part looks really broken there and
-- stays whole everywhere else.

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Carve = {}

Carve.GROUND_TOP = 1.6 -- parts whose top is this low are ground (lots, sidewalks, lawns): never carved
Carve.MIN_SIDE = 0.08 -- thinner leftovers are dropped

export type Box = { center: Vector3, size: Vector3 }

-- Part of size `size` (centred on the origin) minus the box holeCenter +- holeHalf, all in the part's
-- own space. Returns the pieces that remain and the box that was taken out (nil = no overlap).
function Carve.subtract(size: Vector3, holeCenter: Vector3, holeHalf: Vector3): ({ Box }, Box?)
	local h = size / 2
	local a = holeCenter - holeHalf
	local b = holeCenter + holeHalf
	local ax, ay, az = math.max(a.X, -h.X), math.max(a.Y, -h.Y), math.max(a.Z, -h.Z)
	local bx, by, bz = math.min(b.X, h.X), math.min(b.Y, h.Y), math.min(b.Z, h.Z)
	if ax >= bx or ay >= by or az >= bz then
		return {}, nil
	end
	local out: { Box } = {}
	local function add(x0: number, x1: number, y0: number, y1: number, z0: number, z1: number)
		if x1 - x0 > Carve.MIN_SIDE and y1 - y0 > Carve.MIN_SIDE and z1 - z0 > Carve.MIN_SIDE then
			table.insert(out, {
				center = Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
				size = Vector3.new(x1 - x0, y1 - y0, z1 - z0),
			})
		end
	end
	add(-h.X, ax, -h.Y, h.Y, -h.Z, h.Z) -- left slab
	add(bx, h.X, -h.Y, h.Y, -h.Z, h.Z) -- right slab
	add(ax, bx, -h.Y, ay, -h.Z, h.Z) -- below, between them
	add(ax, bx, by, h.Y, -h.Z, h.Z) -- above
	add(ax, bx, ay, by, -h.Z, az) -- in front of the hole
	add(ax, bx, ay, by, bz, h.Z) -- behind it
	local removed = {
		center = Vector3.new((ax + bx) / 2, (ay + by) / 2, (az + bz) / 2),
		size = Vector3.new(bx - ax, by - ay, bz - az),
	}
	return out, removed
end

-- Rounds the hole to half studs in the part's space (so holes line up with the blocks).
function Carve.snap(v: Vector3): Vector3
	return Vector3.new(math.floor(v.X * 2 + 0.5) / 2, math.floor(v.Y * 2 + 0.5) / 2, math.floor(v.Z * 2 + 0.5) / 2)
end

-- How big a hole a body / car makes at `speed` (studs of half size).
function Carve.radiusFor(speed: number): number
	return math.clamp(1.6 + speed * 0.03, 2.2, 9)
end

-- Half extents of a rotated box along the world axes.
function Carve.worldHalf(cf: CFrame, size: Vector3): Vector3
	local h = size / 2
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	return Vector3.new(
		math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z,
		math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z,
		math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z
	)
end

local function regions(): Instance?
	local city = Workspace:FindFirstChild("City")
	return city and city:FindFirstChild("Regions")
end

-- May this part be carved? Buildings and everything standing in the city blocks, yes; the ground,
-- streets, cars, people, rescue spots and the pieces that break whole (glass, panels, street props),
-- no.
function Carve.eligible(part: Instance, root: Instance?): boolean
	if not part:IsA("BasePart") or not part.Anchored or part:IsA("Terrain") then
		return false
	end
	local top = root or regions()
	if top == nil or not part:IsDescendantOf(top) then
		return false
	end
	if part.Position.Y + Carve.worldHalf(part.CFrame, part.Size).Y <= Carve.GROUND_TOP then
		return false
	end
	if part:FindFirstChildWhichIsA("Attachment") then
		return false -- rescue spots and fittings hang from it
	end
	local node: Instance? = part
	while node and node ~= top do
		if CollectionService:HasTag(node, "Breakable") or CollectionService:HasTag(node, "StreetProp") or CollectionService:HasTag(node, "Civilian") then
			return false
		end
		if node:GetAttribute("VehicleId") ~= nil then
			return false
		end
		node = node.Parent
	end
	return true
end

return Carve

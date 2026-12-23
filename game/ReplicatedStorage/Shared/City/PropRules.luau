--!strict
-- Says which detailed model stands in for a prop of the map, where, how big and in what colour. The props carry it as
-- attributes (`write`, by CityKit.skin); READ works it out from the plain blocks CityKit starts from.

local PropRules = {}

export type Prop = {
	kind: string, -- in PropModel
	at: CFrame, -- the ground under it, facing its front (-Z)
	scale: number,
	paint: Color3?, -- leaves, container
	label: string?, -- the name on a street sign
}

local LEAF = Color3.fromRGB(74, 99, 64)

local function block(m: Instance, name: string): BasePart?
	local p = m:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p else nil
end

local function foot(p: BasePart): Vector3
	return p.Position - Vector3.new(0, p.Size.Y / 2, 0)
end

-- On the ground at `base`, looking the way from `base` to `front`, along an axis of the map.
local function towards(base: Vector3, front: Vector3): CFrame
	local d = front - base
	local dir = if math.abs(d.X) > math.abs(d.Z) then Vector3.new(math.sign(d.X), 0, 0) else Vector3.new(0, 0, if d.Z > 0 then 1 else -1)
	return CFrame.lookAt(base, base + dir)
end

-- A block with the prop's own turn, moved to the prop's centre on the ground.
local function under(p: BasePart, x: number, y: number, z: number): CFrame
	return p.CFrame * CFrame.new(-x, -y, -z)
end

type Read = (m: Instance) -> Prop?
-- the numbers are the places CityKit gives these blocks, from the top of the sidewalk
local READ: { [string]: Read } = {
	StreetLamp = function(m)
		local base, head = block(m, "Base"), block(m, "Head")
		return if base and head then { kind = "lamp", at = towards(foot(base), head.Position), scale = 1 } else nil
	end,
	TrafficLight = function(m)
		local base, arm = block(m, "Base"), block(m, "Arm")
		return if base and arm then { kind = "traffic", at = towards(foot(base), arm.Position), scale = 1 } else nil
	end,
	BusStop = function(m)
		local roof = block(m, "Roof")
		return if roof then { kind = "busStop", at = under(roof, 0, 8, 0.2), scale = 1 } else nil
	end,
	Newsstand = function(m)
		local body = block(m, "Body")
		return if body then { kind = "newsstand", at = under(body, 0, 2.5, 0), scale = 1 } else nil
	end,
	Bench = function(m)
		local seat = block(m, "Seat")
		return if seat then { kind = "bench", at = under(seat, 0, 1.6, 0), scale = 1 } else nil
	end,
	TrashBin = function(m)
		local bin = block(m, "Bin")
		return if bin then { kind = "bin", at = under(bin, 0, 1.5, 0), scale = 1 } else nil
	end,
	Hydrant = function(m)
		local body = block(m, "Body")
		return if body then { kind = "hydrant", at = under(body, 0, 1.2, 0), scale = 1 } else nil
	end,
	StreetSign = function(m)
		local post, plate = block(m, "Post"), block(m, "Plate")
		if post == nil or plate == nil then
			return nil
		end
		local text = plate:FindFirstChildWhichIsA("TextLabel", true)
		return { kind = "sign", at = under(post, 0, 5.5, 0), scale = 1, label = if text then text.Text else nil }
	end,
	Tree = function(m)
		local trunk, canopy = block(m, "Trunk"), block(m, "Canopy")
		if trunk == nil or canopy == nil then
			return nil
		end
		-- no two next to each other turned the same way
		local turn = (trunk.Position.X * 0.37 + trunk.Position.Z * 0.61) % (math.pi * 2)
		return { kind = "tree", at = CFrame.new(foot(trunk)) * CFrame.Angles(0, turn, 0), scale = trunk.Size.Y / 7, paint = canopy.Color:Lerp(LEAF, 0.35) }
	end,
	Container = function(m)
		if not m:IsA("BasePart") then
			return nil
		end
		local s = m.Size
		if math.abs(s.Y - 8.6) > 0.05 or math.abs(s.X + s.Z - 28) > 0.05 then
			return nil -- what is left of a broken one
		end
		return { kind = "container", at = CFrame.new(foot(m)) * CFrame.Angles(0, if s.X > s.Z then math.pi / 2 else 0, 0), scale = 1, paint = m.Color }
	end,
}
PropRules.READ = READ

PropRules.TAGS = { "StreetProp", "CargoBox" }

function PropRules.write(m: Instance, prop: Prop)
	m:SetAttribute("PropAt", prop.at)
	m:SetAttribute("PropKind", prop.kind)
	m:SetAttribute("PropScale", prop.scale)
	m:SetAttribute("PropPaint", prop.paint)
	m:SetAttribute("PropLabel", prop.label)
end

-- nil: no detailed model, or not all of its blocks have arrived yet.
function PropRules.read(m: Instance): Prop?
	local read = READ[m.Name]
	if read == nil then
		return nil
	end
	local at = m:GetAttribute("PropAt")
	if typeof(at) == "CFrame" then
		return {
			kind = m:GetAttribute("PropKind") :: any, at = at, scale = m:GetAttribute("PropScale") :: any,
			paint = m:GetAttribute("PropPaint") :: any, label = m:GetAttribute("PropLabel") :: any,
		}
	end
	return read(m)
end

return PropRules

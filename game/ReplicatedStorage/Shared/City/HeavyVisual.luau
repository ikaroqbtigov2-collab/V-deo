--!strict
-- Where every block group of a detailed van, truck or bus goes (BlockVisual of HeavyModel): the body leans, the wheels roll,
-- steer and follow the road, the steering wheel turns, the doors swing. Same pose as the car's (CarVisual.Pose).

local BlockVisual = require(script.Parent.BlockVisual)
local CarVisual = require(script.Parent.CarVisual)
local VehicleKit = require(script.Parent.VehicleKit)

local HeavyVisual = {}

local OPEN = { -- group, whose door it is in CarVisual.Pose, which way it turns: a bus door is two leaves that fold inwards
	door = { "frontLeft", -1 },
	doorR = { "frontRight", 1 },
	leafA0 = { "frontRight", -1 },
	leafA1 = { "frontRight", 1 },
} :: { [string]: { any } }

local function groupAt(g: BlockVisual.Group, pose: CarVisual.Pose): CFrame
	local at = CFrame.new(g.at)
	if g.name == "steer" then
		local tilt = pose.tilt or 0
		return at * CFrame.Angles(tilt, 0, 0) * CFrame.Angles(0, 0, -(pose.hand or 0)) * CFrame.Angles(-tilt, 0, 0)
	end
	local swing = OPEN[g.name]
	local open = if swing and pose.doors then pose.doors[swing[1]] else nil
	return if open then at * CFrame.Angles(0, open * swing[2], 0) else at
end

-- `root`: on the road, under the middle. Adds to the two lists; returns where the body is, for who sits inside.
function HeavyVisual.frames(v: BlockVisual.Visual, kind: string, root: CFrame, pose: CarVisual.Pose, parts: { BasePart }, places: { CFrame }): CFrame
	local high = VehicleKit.Specs[kind].pivotY
	local body = if pose.body then root * CFrame.new(0, high, 0) * pose.body * CFrame.new(0, -high, 0) else root
	for _, g in v.groups do
		local wheel = tonumber(g.name:match("^wheel(%d)$")) -- 0 front right, 1 front left, 2 rear right, 3 rear left
		local base: CFrame
		if wheel then
			local drop = if pose.drop then pose.drop[wheel + 1] or 0 else 0
			base = root * CFrame.new(g.at + Vector3.new(0, drop, 0)) * CFrame.Angles(0, if wheel < 2 then -(pose.steer or 0) else 0, 0)
				* CFrame.Angles(-(pose.spin or 0), 0, 0)
		else
			base = body * groupAt(g, pose)
		end
		table.insert(parts, g.root)
		table.insert(places, base * g.offset)
	end
	return body
end

return HeavyVisual

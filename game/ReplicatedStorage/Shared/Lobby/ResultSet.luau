--!strict
-- The end of a match: the side that won stands on the avenue, alive (they breathe), and the camera comes in slowly.
-- Like VariantEntrance, a function of the time. The figures stay on the left of the picture: the points are on the right
-- (lying down) or below (standing).

local RigPreview = require(script.Parent:WaitForChild("RigPreview"))
local ClipPlayer = require(script.Parent.Parent:WaitForChild("Combat"):WaitForChild("ClipPlayer"))
local Poses = require(script.Parent.Parent:WaitForChild("Combat"):WaitForChild("Poses"))

local ResultSet = {}

export type Who = { palette: any, rig: string?, look: { string }?, id: string? } -- id: the character, for its own victory
export type Scene = { set: (t: number, view: { device: string, w: number, h: number }) -> (CFrame, number), destroy: () -> () }

ResultSet.SITE = CFrame.new(-125, 0.55, -60) * CFrame.Angles(0, math.pi, 0) -- an avenue of the centre; they look at +z
ResultSet.CLEAR = 46 -- no traffic is drawn this close to them (TrafficController)

local SPOTS = { { 0, 0, 0 }, { -4.4, 1.7, 7 }, { 4.4, 1.9, -7 }, { -8.6, 4, 13 }, { 8.6, 4.3, -13 } } -- x, back, turn

function ResultSet.spot(i: number, n: number): CFrame
	local s = SPOTS[math.clamp(i, 1, #SPOTS)]
	local shift = if n % 2 == 0 then (if n == 2 then 2.2 else 2.1) else 0 -- an even number stands centred too
	return CFrame.new(s[1] + shift, 0, s[2]) * CFrame.Angles(0, math.rad(s[3]), 0)
end

-- `side` / `up`: how far off the middle of the picture the group stands (0 to 1).
function ResultSet.camera(n: number, t: number, aspect: number, side: number, up: number): (CFrame, number)
	local FOV = 44
	local tan = math.tan(math.rad(FOV) / 2)
	local wide = 4.6 + (n - 1) * 4.4
	local free = 1 - side
	local dist = math.max(wide / (2 * tan * aspect * free), 7.2 / (2 * tan * (1 - up))) + 3
	dist *= 1.08 - 0.08 * (1 - (1 - math.clamp(t / 9, 0, 1)) ^ 2)
	local mid = Vector3.new(0, 3.1, 1.5)
	-- to the side the camera is moved, not turned; upward it looks down on them (there is a street under it)
	local eye = mid + Vector3.new(side * tan * aspect * dist * -1, if up > 0 then dist * 0.16 else -0.6, -dist)
	local down = if up > 0 then math.atan(up * tan) + math.atan(0.16) else -0.05
	return ResultSet.SITE * CFrame.lookAt(eye, eye + Vector3.new(0, -math.tan(down), 1)), FOV
end

function ResultSet.new(parent: Instance, list: { Who }): Scene
	local folder = Instance.new("Folder")
	folder.Name = "ResultSet"
	local n = math.min(#list, #SPOTS)
	local posed: { RigPreview.Posed } = {}
	for i = 1, n do
		local who = list[i]
		local at = ResultSet.SITE * ResultSet.spot(i, n)
		local rig = RigPreview.build(who.palette, at, who.look, true, who.rig)
		rig.Parent = folder
		table.insert(posed, RigPreview.poser(rig, at))
	end
	folder.Parent = parent
	return {
		set = function(t, view)
			for i, p in posed do
				-- they finish straightening up as the picture opens, then stand and breathe, each at its own time
				local up = ClipPlayer.sample("entrada", 150 + math.clamp(t * 60, 0, 46))
				local w = math.clamp((t - 0.5) / 0.9, 0, 1)
				local win = Poses.style(list[i].id).win
				local stand = if win then ClipPlayer.sample(win, math.max(t - 0.5, 0) * 60) else ClipPlayer.sample("parado", (t + i * 0.7) * 60)
				p.set(ClipPlayer.lerp(up, stand, w * w * (3 - 2 * w)))
			end
			local port = view.device == "port"
			return ResultSet.camera(n, t, view.w / view.h, if port then 0 else 0.34, if port then 0.46 else 0)
		end,
		destroy = function()
			folder:Destroy()
		end,
	}
end

return ResultSet

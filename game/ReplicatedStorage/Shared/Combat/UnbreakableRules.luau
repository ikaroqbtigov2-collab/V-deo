--!strict
-- Sums behind Unbreakable's moves (UnbreakableKit). No Instances here.

local UnbreakableRules = {}

-- `dir` turned towards `want` by at most `degrees`: a body this fast cannot turn on the spot.
function UnbreakableRules.turn(dir: Vector3, want: Vector3, degrees: number): Vector3
	local dot = math.clamp(dir:Dot(want), -1, 1)
	local angle = math.acos(dot)
	local most = math.rad(degrees)
	if angle <= most or angle < 1e-3 then
		return want
	end
	local across = want - dir * dot
	if across.Magnitude < 1e-3 then
		across = if math.abs(dir.Y) < 0.9 then Vector3.yAxis:Cross(dir) else Vector3.xAxis -- straight behind: either side
	end
	return dir * math.cos(most) + across.Unit * math.sin(most)
end

-- How much the speed he came with counts, 0..1. Walking is nothing; `full` is all there is.
function UnbreakableRules.rush(speed: number, full: number): number
	return if speed == speed then math.clamp((speed - 20) / (full - 20), 0, 1) else 0
end

-- The way he flies with somebody in his hands: up and round to one side, ending with the nose down. u = 0..1.
function UnbreakableRules.curve(dir: Vector3, side: number, u: number): Vector3
	u = math.clamp(u, 0, 1)
	local turn = -side * math.rad(150) * u
	local c, s = math.cos(turn), math.sin(turn)
	local flat = Vector3.new(dir.X * c + dir.Z * s, 0, -dir.X * s + dir.Z * c)
	return (flat + Vector3.yAxis * (0.75 - 1.05 * u)).Unit
end

return UnbreakableRules

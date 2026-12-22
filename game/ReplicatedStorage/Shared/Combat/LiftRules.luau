--!strict
-- The lift's rules: who is in reach, which side of the car, how long the run-up takes.
-- LiftService decides with them; the clients use the same ones to show the buttons.

local LiftConfig = require(script.Parent.Parent.Config.LiftConfig)

local LiftRules = {}

-- Is `ally` close enough to `pilot` (both root positions), and under the car?
function LiftRules.inReach(pilot: Vector3, ally: Vector3, range: number): boolean
	local to = ally - pilot
	return Vector3.new(to.X, 0, to.Z).Magnitude <= range and -to.Y >= LiftConfig.Above and -to.Y <= LiftConfig.Below
end

-- Nothing solid between the two: nobody is pulled through a wall. `ignore` = every body and car around.
function LiftRules.clear(pilot: Vector3, ally: Vector3, ignore: { Instance }): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	return workspace:Raycast(ally, pilot - ally, params) == nil
end

-- The side of the car they get on from: 1 right, -1 left.
function LiftRules.side(pilot: CFrame, ally: Vector3): number
	return if pilot:PointToObjectSpace(ally).X >= 0 then 1 else -1
end

function LiftRules.runSeconds(distance: number): number
	return math.clamp(distance / LiftConfig.RunSpeed, LiftConfig.RunMin, LiftConfig.RunMax)
end

-- Is this push strong enough to tear a passenger off?
function LiftRules.tearsOff(knock: Vector3?): boolean
	return knock ~= nil and knock.Magnitude > LiftConfig.StrongHit
end

return LiftRules

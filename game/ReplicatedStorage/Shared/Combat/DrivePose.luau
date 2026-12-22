--!strict
-- The driver's poses: getting in (DriveFrames, baked from the page's animation) and sitting at the wheel with
-- both hands on it. Everything is in the space of the seated root, so the root is welded to the seat from the
-- first moment and only the body walks in through the door.

local ClipPlayer = require(script.Parent.ClipPlayer)
local DriveFrames = require(script.Parent.DriveFrames)

local DrivePose = {}

type Pose = ClipPlayer.Pose

DrivePose.SEAT = CFrame.new(DriveFrames.seat) -- the root, from the chassis centre
DrivePose.ENTER = DriveFrames.seconds
DrivePose.EXIT = 0.55 -- the door on the way out
DrivePose.MAX_HAND = math.rad(75) -- the hands never let go of the wheel, so it turns this far

local ORDER = { "T", "H", "RA", "LA", "RL", "LL" }
local GRIP = math.rad(84) -- the hands, from the top of the wheel
local ARM = 1.5 -- shoulder to fist
local SHOULDER = { RA = Vector3.new(1.42, 0.5, 0), LA = Vector3.new(-0.9, 0.5, 0) } -- drawn in: the door is close
local ACROSS = -2 * DriveFrames.seat.X -- the passenger seat, from the driver's

local frames: { { door: number, pose: Pose } } = {}
for line in DriveFrames.rows:gmatch("[^\n]+") do
	local v: { number } = {}
	for word in line:gmatch("%S+") do
		table.insert(v, tonumber(word) or 0)
	end
	local pose: any = {}
	for k, part in ORDER do
		local i = 2 + (k - 1) * 7
		pose[part] = CFrame.new(v[i], v[i + 1], v[i + 2], v[i + 3], v[i + 4], v[i + 5], v[i + 6])
	end
	table.insert(frames, { door = v[1], pose = pose })
end

-- The page's animation takes its time; at match speed the legs would flick over the sill. A few passes of a
-- 1-2-1 average spread the quick moves over their neighbours; the first and last frame stay.
for _ = 1, 6 do
	local was = table.clone(frames)
	for i = 2, #was - 1 do
		local pose: any = {}
		for _, part in ORDER do
			local here = (was[i].pose :: any)[part] :: CFrame
			local around = ((was[i - 1].pose :: any)[part] :: CFrame):Lerp((was[i + 1].pose :: any)[part], 0.5)
			pose[part] = here:Lerp(around, 0.5)
		end
		frames[i] = { door = was[i].door, pose = pose }
	end
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function at(t: number): (number, number, number)
	local f = math.clamp(t / DrivePose.ENTER, 0, 1) * (#frames - 1)
	local i = math.min(math.floor(f), #frames - 2)
	return i + 1, i + 2, f - i
end

-- How far the door is open while getting in, radians.
function DrivePose.doorIn(t: number): number
	local a, b, w = at(t)
	return frames[a].door + (frames[b].door - frames[a].door) * w
end

-- And on the way out: thrown open, swings shut.
function DrivePose.doorOut(t: number): number
	return 1.05 * smooth(t / 0.12) * (1 - smooth((t - 0.22) / (DrivePose.EXIT - 0.22)))
end

-- One arm from its shoulder to a point, both in the torso's space: the shortest turn from hanging down.
local function reach(part: string, to: Vector3): CFrame
	local shoulder: Vector3 = (SHOULDER :: any)[part]
	local dir = (to - shoulder).Unit
	local down = -Vector3.yAxis
	local axis = down:Cross(dir)
	local turn = if axis.Magnitude > 1e-4 then CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(down:Dot(dir), -1, 1))) else CFrame.identity
	-- the fist is on the point, the shoulder end slides a little out of its socket
	local top = to - dir * ARM
	local out = if part == "RA" then 0.5 else -0.5 -- the joint is on the inner edge of the arm
	return CFrame.new(top) * turn * CFrame.new(-out, 0, 0)
end

export type Sway = { hand: number?, side: number?, pitch: number?, look: number? }

-- At the wheel. hand = steering wheel, radians, + = right; side / pitch = the body against the turn and the
-- brakes, -1..1; look = where the head turns, radians, + = right.
function DrivePose.seated(s: Sway): Pose
	local last = frames[#frames].pose
	local hand = math.clamp(s.hand or 0, -DrivePose.MAX_HAND, DrivePose.MAX_HAND)
	local side, pitch = math.clamp(s.side or 0, -1, 1), math.clamp(s.pitch or 0, -1, 1)
	local torso = last.T * CFrame.new(side * 0.08, 0, 0) * CFrame.Angles(-pitch * 0.07, -hand * 0.1, -side * 0.09)
	local w = DriveFrames.wheel
	local column = CFrame.new(w.at) * CFrame.Angles(w.tilt, 0, 0)
	local function fist(a: number): Vector3
		return torso:PointToObjectSpace(column * Vector3.new(math.sin(a) * w.radius, math.cos(a) * w.radius, 0.12))
	end
	return {
		T = torso,
		H = CFrame.new(last.H.Position) * CFrame.Angles(0, -math.clamp(s.look or 0, -0.6, 0.6), side * 0.05) * last.H.Rotation,
		RA = reach("RA", fist(GRIP + hand)),
		LA = reach("LA", fist(-GRIP + hand)),
		RL = last.RL,
		LL = last.LL,
	}
end

-- Getting in, `t` seconds after it began. side: -1 the driver's door, 1 the other one (the same moves
-- mirrored, then a slide across to the wheel).
function DrivePose.enter(t: number, side: number, s: Sway): Pose
	local a, b, w = at(t)
	local pose = ClipPlayer.lerp(frames[a].pose, frames[b].pose, w)
	local k = t / DrivePose.ENTER
	if side > 0 then
		local m = ClipPlayer.mirror(pose)
		local shift = Vector3.new(ACROSS, 0, 0)
		pose = { T = m.T + shift, H = m.H, RA = m.RA, LA = m.LA, RL = m.RL + shift, LL = m.LL + shift }
	end
	return ClipPlayer.lerp(pose, DrivePose.seated(s), smooth((k - 0.62) / 0.36))
end

return DrivePose

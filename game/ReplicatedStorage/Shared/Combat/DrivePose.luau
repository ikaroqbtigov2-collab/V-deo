--!strict
-- The driver's poses: getting in and out (DriveFrames, baked from the page's animations) and sitting at the wheel
-- with both hands on it. Everything is in the space of the seated root. Getting in, the root is welded to the seat
-- from the first moment and only the body walks in through the door; getting out, the root already stands beside the
-- car and the body comes out to it (RigAnimator turns the seat's space into the root's, from where the car really is).

local ClipPlayer = require(script.Parent.ClipPlayer)
local DriveFrames = require(script.Parent.DriveFrames)

local DrivePose = {}

type Pose = ClipPlayer.Pose

DrivePose.SEAT = CFrame.new(DriveFrames.seat) -- the root, from the chassis centre
DrivePose.ENTER = DriveFrames.seconds
DrivePose.EXIT = DriveFrames.exit.seconds -- opens, gets out, shuts the door
DrivePose.STEAL = DriveFrames.steal.seconds -- a car with somebody in it: opens, pulls them out, sits down, shuts the door
DrivePose.PULLED = DriveFrames.pulled.seconds -- of the driver: from the wheel to running, on the same clock
DrivePose.FREE = 0.62 -- of those, until both feet are on the road: from here the player may walk off
DrivePose.SPOT = CFrame.new(DriveFrames.exit.spot) -- where the root stands on the left side, from the chassis centre
DrivePose.LEAP = 0.26 -- out of a moving car: from the seat to the root
DrivePose.LEAP_DOOR = 0.55
DrivePose.MAX_HAND = math.rad(75) -- the hands never let go of the wheel, so it turns this far

local ORDER = { "T", "H", "RA", "LA", "RL", "LL" }
local GRIP = math.rad(84) -- the hands, from the top of the wheel
local ARM = 1.5 -- shoulder to fist
local SHOULDER = { RA = Vector3.new(1.42, 0.5, 0), LA = Vector3.new(-0.9, 0.5, 0) } -- drawn in: the door is close
local ACROSS = -2 * DriveFrames.seat.X -- the passenger seat, from the driver's

type Frame = { door: number, pose: Pose }

local function read(rows: string): { Frame }
	local frames: { Frame } = {}
	for line in rows:gmatch("[^\n]+") do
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
	return frames
end

local frames, away = read(DriveFrames.rows), read(DriveFrames.exit.rows)
local theft, victim = read(DriveFrames.steal.rows), read(DriveFrames.pulled.rows)

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function at(list: { Frame }, k: number): (Pose, number)
	local f = math.clamp(k, 0, 1) * (#list - 1)
	local i = math.min(math.floor(f), #list - 2)
	local a, b, w = list[i + 1], list[i + 2], f - i
	return ClipPlayer.lerp(a.pose, b.pose, w), a.door + (b.door - a.door) * w
end

-- The same moves at the other door.
local function mirrored(pose: Pose): Pose
	local m = ClipPlayer.mirror(pose)
	local shift = Vector3.new(ACROSS, 0, 0)
	return { T = m.T + shift, H = m.H, RA = m.RA, LA = m.LA, RL = m.RL + shift, LL = m.LL + shift }
end

-- How far the door is open while getting in, radians.
function DrivePose.doorIn(t: number): number
	local _, door = at(frames, t / DrivePose.ENTER)
	return door
end

function DrivePose.doorOut(t: number): number
	local _, door = at(away, t / DrivePose.EXIT)
	return door
end

function DrivePose.doorSteal(t: number): number
	local _, door = at(theft, t / DrivePose.STEAL)
	return door
end

-- Out of a moving car: thrown open, swings shut by itself.
function DrivePose.doorLeap(t: number): number
	return 1.05 * smooth(t / 0.1) * (1 - smooth((t - 0.26) / (DrivePose.LEAP_DOOR - 0.26)))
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
	local k = t / DrivePose.ENTER
	local pose = at(frames, k)
	if side > 0 then
		pose = mirrored(pose)
	end
	return ClipPlayer.lerp(pose, DrivePose.seated(s), smooth((k - 0.62) / 0.36))
end

-- Taking the car from its driver, always by the driver's door, `t` seconds after it began.
function DrivePose.steal(t: number, s: Sway): Pose
	local k = t / DrivePose.STEAL
	return ClipPlayer.lerp(at(theft, k), DrivePose.seated(s), smooth((k - 0.82) / 0.17))
end

-- The driver on the same clock: from the wheel to the street, already stumbling into a run in the end.
function DrivePose.pulled(t: number): Pose
	local pose = at(victim, t / DrivePose.PULLED)
	return pose
end

local function placed(p: Pose, by: CFrame): Pose
	return { T = by * p.T, H = p.H, RA = p.RA, LA = p.LA, RL = by * p.RL, LL = by * p.LL }
end

-- Where the root stands beside the car, from the chassis centre.
function DrivePose.spot(side: number): CFrame
	local at_ = DrivePose.SPOT.Position
	return CFrame.new(-math.abs(at_.X) * (if side > 0 then -1 else 1), at_.Y, at_.Z)
end

-- Getting out, `t` seconds after it began, in the space of the root that stands beside the car. seat: the seat as that
-- root sees it (nil = where it should be). By the other door he first slides across.
function DrivePose.exit(t: number, side: number, seat: CFrame?): Pose
	local k = t / DrivePose.EXIT
	local pose = at(away, k)
	if side > 0 then
		pose = ClipPlayer.lerp(DrivePose.seated({}), mirrored(pose), smooth(k / 0.3))
	end
	local right = DrivePose.spot(side):Inverse() * DrivePose.SEAT
	-- a slope or a car that rolled on: at first the body belongs to the car, in the end to the root
	return placed(pose, if seat then seat:Lerp(right, smooth((k - 0.5) / 0.45)) else right)
end

-- Out of a moving car: from the seat into `air`, the pose of the leap, head first under the roof.
function DrivePose.leap(t: number, side: number, seat: CFrame?, air: Pose): Pose
	local w = smooth(t / DrivePose.LEAP)
	if w >= 1 then
		return air
	end
	local from = placed(DrivePose.seated({}), seat or DrivePose.spot(side):Inverse() * DrivePose.SEAT)
	local p = ClipPlayer.lerp(from, air, w)
	local duck = CFrame.Angles(0, 0, -0.6 * side * math.sin(w * math.pi)) -- leans out of the door
	return { T = p.T * duck, H = p.H, RA = p.RA, LA = p.LA, RL = p.RL, LL = p.LL }
end

return DrivePose

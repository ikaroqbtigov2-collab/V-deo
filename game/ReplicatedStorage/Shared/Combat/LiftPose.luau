--!strict
-- The two bodies of a lift: LiftFrames (baked from the page's animation) plus what the flight does to them.
-- Everything here is in the space of the PILOT's root, except air and land (the passenger's own root).
--
--   run     the passenger runs to the side of the car (from wherever they were; the pilot holds the hand out)
--   board   the grip, the pull, the step onto the roof, a hand on the pilot's back
--   ride    both answer to the real flight: the body tips about its feet, the hands stay where they hold
--   hop     a sign, a step to the edge and the leap; then air and land
--
-- side: 1 = the car's right, -1 = its left (the same moves mirrored).

local ClipPlayer = require(script.Parent.ClipPlayer)
local LiftFrames = require(script.Parent.LiftFrames)

local LiftPose = {}

type Pose = ClipPlayer.Pose
type Clip = { seconds: number, frames: { Pose } }
-- How the body answers the flight, already smoothed: along = tipped back, across = tipped to the right (radians),
-- sink = pressed down (studs), wind = 0..1
export type Sway = { along: number, across: number, sink: number, wind: number }

local ORDER = { "T", "H", "RA", "LA", "RL", "LL" }
local FEET = -3 -- the roof in the pilot's root space
local ARM = 1.5 -- shoulder to fist
local GIVE = 0.35 -- a shoulder follows a far reach this much
local OUT_OF_CAR = 6 -- x of the way round the car
local STILL: Sway = { along = 0, across = 0, sink = 0, wind = 0 }

local clips: { [string]: Clip } = {}
for name, value: any in LiftFrames :: any do
	if type(value) ~= "table" or value.rows == nil then
		continue
	end
	local frames: { Pose } = {}
	for line in value.rows:gmatch("[^\n]+") do
		local v: { number } = {}
		for word in line:gmatch("%S+") do
			table.insert(v, tonumber(word) or 0)
		end
		local pose: any = {}
		for k, part in ORDER do
			local i = 1 + (k - 1) * 7
			pose[part] = CFrame.new(v[i], v[i + 1], v[i + 2], v[i + 3], v[i + 4], v[i + 5], v[i + 6])
		end
		table.insert(frames, pose)
	end
	clips[name] = { seconds = value.seconds, frames = frames }
end

LiftPose.BOARD = clips.boardMate.seconds
LiftPose.HOP = clips.hopMate.seconds
LiftPose.BYE = clips.bye.seconds
LiftPose.OFFER = clips.offer.seconds
LiftPose.LAND = clips.land.seconds
LiftPose.START = LiftFrames.start -- the passenger's body when the boarding begins

-- Where the feet start climbing: the end of the run, on the street beside a car that waits low.
function LiftPose.foot(side: number): Vector3
	return Vector3.new(LiftFrames.start.X * side, LiftFrames.road + 3, LiftFrames.start.Z)
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function sample(name: string, t: number): Pose
	local clip = clips[name]
	local n = #clip.frames
	local f = math.clamp(t / clip.seconds, 0, 1) * (n - 1)
	local i = math.min(math.floor(f), math.max(n - 2, 0))
	return if n == 1 then clip.frames[1] else ClipPlayer.lerp(clip.frames[i + 1], clip.frames[i + 2], f - i)
end

-- The passenger's root while they ride, from the pilot's.
function LiftPose.seat(side: number): CFrame
	local s = LiftFrames.seat
	return CFrame.new(s.X * side, s.Y, s.Z)
end

-- The body tips about its feet; each leg tips about its own sole, so nobody slides on the roof.
local function swayed(p: Pose, s: Sway, clock: number): Pose
	if s.along == 0 and s.across == 0 and s.sink == 0 and s.wind == 0 then
		return p
	end
	local tip = CFrame.Angles(s.along, 0, -s.across)
	local foot = Vector3.new(p.T.X, FEET, p.T.Z)
	local shake = 0.012 * s.wind * (math.sin(clock * 36.6) + 0.6 * math.sin(clock * 58.2))
	local out: any = {
		T = CFrame.new(foot + Vector3.new(0, shake - s.sink, 0)) * tip * CFrame.new(-foot) * p.T,
		H = p.H * CFrame.Angles(s.along * -0.5, 0, s.across * 0.4), -- the eyes stay on the way
		RA = p.RA,
		LA = p.LA,
	}
	for _, part in { "RL", "LL" } do
		local leg: CFrame = (p :: any)[part]
		local sole = leg * Vector3.new(-ClipPlayer.PIVOT[part].X, -2, 0)
		out[part] = CFrame.new(sole) * tip * CFrame.new(-sole) * leg
	end
	return out
end

-- An arm from its shoulder to a point in the torso's space.
local function reach(part: string, to: Vector3): CFrame
	local right = if part == "RA" then 1 else -1
	local shoulder = Vector3.new(1.5 * right, 0.5, 0)
	local aim = to - shoulder
	if aim.Magnitude > 1e-3 then
		shoulder += aim.Unit * math.clamp((aim.Magnitude - 1.6) * 0.25, 0, GIVE)
	end
	local dir = (to - shoulder).Unit
	local down = -Vector3.yAxis
	local axis = down:Cross(dir)
	local turn = if axis.Magnitude > 1e-4 then CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(down:Dot(dir), -1, 1))) else CFrame.identity
	return CFrame.new(to - dir * ARM) * turn * CFrame.new(-0.5 * right, 0, 0)
end

-- Hands of the passenger on the pilot's back, wherever that back is now. `both` = the left one too, 0..1.
local function holding(p: Pose, torso: CFrame, both: number): Pose
	local out = table.clone(p) :: Pose
	out.RA = reach("RA", p.T:PointToObjectSpace(torso * LiftFrames.hands.R))
	if both > 0 then
		out.LA = p.LA:Lerp(reach("LA", p.T:PointToObjectSpace(torso * LiftFrames.hands.L)), both)
	end
	return out
end

local function mirroredSway(s: Sway): Sway
	return { along = s.along, across = -s.across, sink = s.sink, wind = s.wind }
end

-- Runs `make` as if the passenger had come from the right, then mirrors the result when it was the left.
local function sided(side: number, sway: Sway?, make: (s: Sway) -> Pose): Pose
	local s = sway or STILL
	if side >= 0 then
		return make(s)
	end
	return ClipPlayer.mirror(make(mirroredSway(s)))
end

-- The pilot -----------------------------------------------------------------------------------------

-- Crouched at the edge with a hand out, `t` seconds after offering.
function LiftPose.offer(t: number, side: number, sway: Sway?, clock: number): Pose
	return sided(side, sway, function(s)
		local p = sample("offer", t)
		local calm = smooth((t - LiftPose.OFFER) / 0.4) -- it breathes while it waits
		local breath = math.sin(clock * 1.6) * 0.5 * calm
		p = table.clone(p)
		p.T *= CFrame.new(0, breath * 0.05, 0) * CFrame.Angles(math.rad(breath), 0, 0)
		return swayed(p, s, clock)
	end)
end

-- With someone: `t` seconds after they accepted, `run` = their run-up, `off` = seconds since the leap began.
function LiftPose.pilot(t: number, run: number, off: number?, boost: number, side: number, sway: Sway?, clock: number): Pose
	return sided(side, sway, function(s)
		local since = t - run
		if since < LiftPose.BOARD then
			local p = sample("boardPilot", math.max(since, 0))
			local w = smooth((t + 0.05) / 0.25)
			return if w < 1 then ClipPlayer.lerp(sample("offer", LiftPose.OFFER), p, w) else p
		end
		local p = ClipPlayer.lerp(clips.ridePilot.frames[1], clips.boostPilot.frames[1], boost)
		p = swayed(p, s, clock)
		if off then
			p = ClipPlayer.lerp(p, swayed(sample("hopPilot", off), s, clock), smooth(off / 0.14))
		end
		return p
	end)
end

-- After they left: looks at them and raises a hand.
function LiftPose.bye(t: number, side: number, sway: Sway?, clock: number): Pose
	return sided(side, sway, function(s)
		return swayed(sample("bye", t), s, clock)
	end)
end

-- The passenger -------------------------------------------------------------------------------------

local function flatYaw(look: Vector3): CFrame
	return if math.abs(look.X) + math.abs(look.Z) > 1e-3 then CFrame.Angles(0, math.atan2(-look.X, -look.Z), 0) else CFrame.identity
end

-- The virtual root on the run to the car: a curve that goes round the bumper, not through it.
local function runRoot(from: CFrame, s: number): (CFrame, number)
	local a = from.Position
	local b = Vector3.new(LiftFrames.start.X, LiftFrames.road + 3, LiftFrames.start.Z)
	local mid = (a + b) / 2
	if a.X < 4.6 then
		mid = Vector3.new(OUT_OF_CAR + (4.6 - a.X) * 0.5, mid.Y, mid.Z)
	end
	local e = smooth(s)
	local at = a * (1 - e) * (1 - e) + mid * (2 * e * (1 - e)) + b * (e * e)
	local way = (mid - a) * (1 - e) + (b - mid) * e
	local pace = 1.5 * (1 - (2 * s - 1) ^ 2) -- the curve's speed over its mean
	local yaw = flatYaw(from.LookVector):Lerp(flatYaw(way), smooth(s * 3)):Lerp(CFrame.Angles(0, math.pi / 2, 0), smooth((s - 0.5) / 0.5))
	return CFrame.new(at) * yaw, (b - a).Magnitude * pace
end

local function running(from: CFrame, t: number, run: number): Pose
	local s = math.clamp(t / run, 0, 1)
	local root, pace = runRoot(from, s)
	local step = ClipPlayer.info("correr")
	local go = ClipPlayer.sample("correr", t * step.len / 0.55)
	local p = ClipPlayer.lerp(ClipPlayer.sample("parado", 0), go, smooth(pace / run / 16))
	-- from high above the magnet lifts them off the ground: the legs hang, they do not run on air
	local air = math.clamp((LiftFrames.road + 3 - from.Y - 3) / 6, 0, 1) * smooth(s * 4)
	if air > 0 then
		p = ClipPlayer.lerp(p, sample("air", t), air)
	end
	local world = table.clone(p) :: Pose
	world.T, world.RL, world.LL = root * p.T, root * p.RL, root * p.LL
	return ClipPlayer.lerp(world, clips.boardMate.frames[1], smooth((s - 0.55) / 0.45))
end

-- `from` = their root in the pilot's root space when they accepted; `torso` = the pilot's torso now.
function LiftPose.mate(t: number, run: number, off: number?, from: CFrame, boost: number, side: number, sway: Sway?, torso: CFrame, clock: number): Pose
	local right = side >= 0
	return sided(side, sway, function(s)
		if t < run then
			return running(if right then from else ClipPlayer.flip(from), t, run)
		elseif t < run + LiftPose.BOARD then
			return sample("boardMate", t - run)
		end
		local p = ClipPlayer.lerp(clips.rideMate.frames[1], clips.boostMate.frames[1], boost)
		p = holding(swayed(p, s, clock), if right then torso else ClipPlayer.flip(torso), boost)
		if off then
			p = ClipPlayer.lerp(p, swayed(sample("hopMate", off), s, clock), smooth(off / 0.14))
		end
		return p
	end)
end

-- Where the passenger's body is (a root standing or hanging there, in the pilot's root space): for whoever has to
-- put them down at that moment.
function LiftPose.place(t: number, run: number, off: number?, from: CFrame, side: number): CFrame
	if t < run then
		local cf = runRoot(if side >= 0 then from else ClipPlayer.flip(from), math.clamp(t / run, 0, 1))
		return if side >= 0 then cf else ClipPlayer.flip(cf)
	end
	local at = LiftPose.mate(t, run, off, from, 0, side, nil, clips.ridePilot.frames[1].T, 0).T.Position
	local on = t >= run + LiftPose.BOARD * 0.55 -- the feet are on the roof
	return if on then CFrame.new(at.X, math.max(at.Y, 0), at.Z) else CFrame.new(at)
end

-- The leap: where the root starts and which way it looks, in the pilot's root space.
function LiftPose.leap(side: number): CFrame
	local at = LiftFrames.leap
	return CFrame.new(at.X * side, at.Y, at.Z) * CFrame.Angles(0, -LiftFrames.heading * side, 0)
end

-- In the passenger's own root space: falling from the leap, and the landing.
function LiftPose.air(t: number, side: number, clock: number): Pose
	return sided(side, nil, function()
		local p = sample("air", t)
		local wave = math.sin(clock * 5) * smooth(t / 0.5)
		p = table.clone(p)
		p.RA *= CFrame.Angles(0, 0, 0.09 * wave)
		p.LA *= CFrame.Angles(0, 0, -0.09 * wave)
		return p
	end)
end

function LiftPose.land(t: number, side: number): Pose
	return sided(side, nil, function()
		return sample("land", t)
	end)
end

return LiftPose

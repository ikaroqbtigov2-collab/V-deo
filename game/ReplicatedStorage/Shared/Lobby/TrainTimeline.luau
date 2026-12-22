--!strict
-- The lobby train's timeline, in seconds after MatchState.TrainArriveAt (server time).
-- Pure maths, no Instances: TrainController (client) poses the train and the camera from it,
-- MatchService starts it when the draw begins, and TrainSpec tests it.
-- The numbers match the HTML demo (ui/mockups/trem/index.html).
--
--   0..1     train waits in the west tunnel
--   1..8     arrives, braking (ease out)
--   8.3..9.1 doors open (warning lamps blink just before)
--   9..12    participants: the camera makes one straight move into their door, darkening as it goes in
--   12..16   black "PARTIDA" card while the city loads; at 16 the server teleports (= DraftSeconds)
--   16..16.8 doors close
--   17..24   the train leaves through the east tunnel (ease in)

local TrainTimeline = {}

TrainTimeline.ARRIVE0 = 1
TrainTimeline.ARRIVE1 = 8
TrainTimeline.OPEN0 = 8.3
TrainTimeline.OPEN1 = 9.1
TrainTimeline.CAM0 = 9
TrainTimeline.CAM1 = 12
TrainTimeline.FADE0 = 11.2
TrainTimeline.TITLE0 = 12.6
TrainTimeline.TELEPORT = 16
TrainTimeline.CLOSE0 = 16
TrainTimeline.CLOSE1 = 16.8
TrainTimeline.LEAVE0 = 17
TrainTimeline.LEAVE1 = 24
TrainTimeline.TOTAL = 26

TrainTimeline.FAR = 230 -- studs from the platform to the train's waiting spot in each tunnel
TrainTimeline.DOOR_SLIDE = 2.05 -- how far each door leaf slides open
TrainTimeline.WHEEL_RADIUS = 1.1

-- Must match LOBBY_ORIGIN in builders/lobby.luau; the track runs along lobby z = 41.5.
TrainTimeline.LOBBY_ORIGIN = CFrame.new(0, 60, 2000)
TrainTimeline.TRACK_Z = 41.5
-- Car pivots at rest (lobby space): car A sits west and is turned around, car B east.
TrainTimeline.CARS = {
	CarA = { x = -34, yaw = math.pi },
	CarB = { x = 34, yaw = 0 },
}
-- Door centres along x (lobby space), nearest the middle first. Heroes board car A, variants car B.
TrainTimeline.DOORS = {
	A = { -13, -34, -55 },
	B = { 13, 34, 55 },
}

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function span(t: number, a: number, b: number): number
	return clamp01((t - a) / (b - a))
end

local function easeOut(x: number): number
	return 1 - (1 - x) ^ 3
end

local function easeIn(x: number): number
	return x ^ 3
end

local function easeInOut(x: number): number
	return if x < 0.5 then 4 * x ^ 3 else 1 - (-2 * x + 2) ^ 3 / 2
end
TrainTimeline.easeInOut = easeInOut

-- Train offset along x from its rest spot: -FAR (west tunnel) .. 0 (platform) .. +FAR (east tunnel).
-- Outside the timeline (t < 0 or t > TOTAL) the train waits in the west tunnel.
function TrainTimeline.trainX(t: number): number
	local T = TrainTimeline
	if t < T.ARRIVE0 or t > T.TOTAL then
		return -T.FAR
	elseif t < T.ARRIVE1 then
		return -T.FAR + T.FAR * easeOut(span(t, T.ARRIVE0, T.ARRIVE1))
	elseif t < T.LEAVE0 then
		return 0
	end
	return T.FAR * easeIn(span(t, T.LEAVE0, T.LEAVE1))
end

-- Is the train moving (so every part needs posing this frame)?
function TrainTimeline.moving(t: number): boolean
	local T = TrainTimeline
	return (t >= T.ARRIVE0 and t <= T.ARRIVE1) or (t >= T.LEAVE0 and t <= T.LEAVE1)
end

-- 0 = doors shut, 1 = fully open.
function TrainTimeline.doorOpen(t: number): number
	local T = TrainTimeline
	if t < T.CLOSE0 then
		return easeInOut(span(t, T.OPEN0, T.OPEN1))
	end
	return 1 - easeInOut(span(t, T.CLOSE0, T.CLOSE1))
end

-- Door warning lamps: blink for 0.6 s before and while the doors move.
function TrainTimeline.lampOn(t: number): boolean
	local T = TrainTimeline
	local blinking = (t > T.OPEN0 - 0.6 and t < T.OPEN1) or (t > T.CLOSE0 - 0.6 and t < T.CLOSE1)
	return blinking and math.sin(t * 14) > 0
end

-- Camera move into the door: 0 at the player's camera, 1 inside the doorway (eased).
function TrainTimeline.cameraAlpha(t: number): number
	local T = TrainTimeline
	return easeInOut(span(t, T.CAM0, T.CAM1))
end

-- Black overlay: darkens as the camera goes in, stays black until the teleport.
function TrainTimeline.fade(t: number): number
	local T = TrainTimeline
	return span(t, T.FADE0, T.CAM1)
end

-- "PARTIDA" title over the black.
function TrainTimeline.title(t: number): number
	local T = TrainTimeline
	return span(t, T.TITLE0, T.TITLE0 + 0.5) * (1 - span(t, T.TELEPORT - 0.6, T.TELEPORT - 0.1))
end

-- Which car and door a participant boards: heroes car A, variants car B, slots spread over 3 doors.
function TrainTimeline.doorFor(team: string, slot: number): string
	local car = if team == "Variant" then "B" else "A"
	return `{car}{((math.max(1, slot) - 1) % 3) + 1}`
end

-- Lobby-space x of a door key like "A2".
function TrainTimeline.doorX(key: string): number?
	local car, index = string.match(key, "^([AB])([123])$")
	if car == nil or index == nil then
		return nil
	end
	return (TrainTimeline.DOORS :: any)[car][tonumber(index)]
end

-- Where the camera ends: in the doorway, looking into the car (world space).
function TrainTimeline.cameraEnd(key: string): CFrame?
	local x = TrainTimeline.doorX(key)
	if x == nil then
		return nil
	end
	local o = TrainTimeline.LOBBY_ORIGIN
	local z = TrainTimeline.TRACK_Z
	return CFrame.lookAt(o:PointToWorldSpace(Vector3.new(x, 5.2, z - 3.6)), o:PointToWorldSpace(Vector3.new(x, 5.0, z + 6)))
end

-- A car's pivot at offset dx from rest (world space).
function TrainTimeline.carPivot(name: string, dx: number): CFrame
	local car = (TrainTimeline.CARS :: any)[name]
	assert(car, `unknown car {name}`)
	return TrainTimeline.LOBBY_ORIGIN * CFrame.new(car.x + dx, 0, TrainTimeline.TRACK_Z) * CFrame.Angles(0, car.yaw, 0)
end

-- Phase label for debugging and the demo.
function TrainTimeline.phase(t: number): string
	local T = TrainTimeline
	if t < T.ARRIVE0 or t > T.TOTAL then
		return "Tunnel"
	elseif t < T.ARRIVE1 then
		return "Arriving"
	elseif t < T.CAM0 then
		return "Doors"
	elseif t < T.CAM1 then
		return "Boarding"
	elseif t < T.TELEPORT then
		return "Black"
	elseif t < T.LEAVE0 then
		return "Closing"
	elseif t <= T.LEAVE1 then
		return "Leaving"
	end
	return "Gone"
end

return TrainTimeline

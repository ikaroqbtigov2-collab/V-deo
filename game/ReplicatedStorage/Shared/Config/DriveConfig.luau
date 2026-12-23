--!strict
-- Every number of the driving system. Speeds in studs per second, angles in radians unless it says degrees.

local DriveConfig = {}

-- How the car moves (DriveRules)
DriveConfig.Feel = {
	-- engine
	maxSpeed = 78,
	reverseSpeed = 24,
	accel = 44, -- at a standstill; fades out towards the top speed
	accelFade = 1.7, -- higher = pulls longer
	reverseAccel = 34,
	brake = 78,
	coast = 7, -- lifting off
	drag = 0.1, -- share of the speed lost per second when lifting off
	handbrakeDrag = 21,
	offRoad = 0.7, -- top speed on pavement and grass
	offRoadDrag = 30, -- how fast the extra speed goes away there
	-- steering
	wheelbase = 10.1,
	steerMax = math.rad(36), -- front wheels at walking pace
	steerRate = 9, -- the wheels follow the stick (1/s)
	steerReturn = 12, -- and straighten a little faster
	cornerAccel = 104, -- sideways acceleration the tyres hold: tight when slow, wide when fast
	yawRate = 10, -- how fast the car answers the wheels (1/s)
	-- grip and drifts
	grip = 9.5, -- sideways speed lost (1/s)
	slideGrip = 2.6, -- while it slides
	handbrakeGrip = 1.1,
	slideAt = 13, -- sideways speed where a slide begins
	slideEnds = 5,
	slideKeep = 0.55, -- part of the sideways speed that comes back as forward speed
	handbrakeTurn = 1.5, -- the back steps out
	throttleSlide = 0.62, -- slideGrip is multiplied by this with the throttle down: the drift holds
	-- air
	airTurn = 0.9,
	-- body
	rollPerAccel = 0.00068, -- radians of lean per stud/s^2 sideways
	pitchPerAccel = 0.00075,
	rollMax = math.rad(4.2),
	pitchMax = math.rad(3),
	leanRate = 6.5, -- no spring: it settles without swinging back
	rideRate = 13, -- how fast the height follows the road
}

DriveConfig.Enter = {
	range = 15, -- from the car's centre
	control = 0.62, -- seconds until the car answers; the door closes on the move
	stealControl = 1.62, -- the same when the driver has to be pulled out first
	stealSettle = 2,
	brake = 5, -- how fast a car in traffic stops while someone gets in (1/s)
	cooldown = 1,
	thrownWait = 4, -- after the car is destroyed
	settle = 0.9, -- seconds before the same button lets out again (one long press must not do both)
}

-- Getting out with the button. Slow: opens the door, gets out, shuts it (DrivePose.EXIT). On the move: leaps out.
DriveConfig.Leave = {
	leapFrom = 12, -- the car's speed from which it is a leap
	rolls = 0.3, -- what a slow car keeps of its speed when he gets out
	keep = 0.7, -- what the car, and who leaps, keep
	leapOut = 12,
	leapUp = 22, -- just clear of the sill: the roof is close
}

-- The driver sits at this offset; the ways out, tried in order (chassis space, feet on the road)
DriveConfig.Exits = {
	Vector3.new(-6.3, 0.65, 0.4), -- where the animation of getting out ends (DrivePose.SPOT)
	Vector3.new(6.3, 0.65, 0.4),
	Vector3.new(0, 0.65, 11.4),
	Vector3.new(0, 7.2, 0),
}

DriveConfig.Car = {
	health = 320,
	wornTo = 0.25, -- driving into things never takes the bodywork below this: only an enemy finishes a car
	absorb = 0.7, -- of the damage aimed at the driver
	smokeAt = 0.35,
	brokenDamage = 40,
	mass = 1, -- share of the speed kept by a car it hits
}

-- What it hits
DriveConfig.Hit = {
	-- people
	fromSpeed = 25,
	perSpeed = 0.6,
	maxDamage = 34,
	again = 1.2, -- seconds until the same person can be hit again
	stun = 0.7,
	guardCost = 45,
	reach = Vector3.new(8.4, 6, 17.6),
	-- buildings and props: power of DestructionService.sweep
	powerPerSpeed = 0.5,
	minPower = 15,
	wallPower = 35, -- needed to go through a wall (CityConfig.Destruction.CarvePower)
	radius = 4.4,
	wallKeep = 0.66, -- speed left after a wall
	propKeep = 0.93,
	wallDamage = 20,
	bumpDamage = 0.5, -- of the speed lost against something that does not break
	bumpFrom = 24,
	-- other cars
	carKeep = 0.72,
	carDamage = 12,
	carPush = 1.05,
	carLift = 9,
}

-- What the server accepts from the driver's machine. Positions arrive in bursts (a phone that stutters, a slow
-- connection), so distance is an allowance that fills up with time instead of a limit per check. Too far: the car
-- is put back, and only someone who keeps doing it is taken out of it.
DriveConfig.Check = {
	every = 0.1,
	tolerance = 1.35, -- times the top speed
	saved = 2.5, -- seconds of driving the allowance can hold
	spare = 6, -- studs
	answer = 1.5, -- seconds the driver's machine has to go back
	backs = 4, -- times in a row before the driver is taken out
	forget = 12, -- seconds of clean driving that take one of those away
	window = 0.3, -- seconds the speed is measured over
}

DriveConfig.Camera = {
	distance = 25,
	height = 9.4,
	lookAhead = 6,
	lookUp = 3.4,
	fov = 68,
	fovFast = 82,
	pull = 5, -- extra distance at top speed
	follow = 5.5, -- how fast it swings behind the car (1/s)
	followSlide = 3.4,
	height_rate = 7,
	freeSeconds = 1.6, -- after looking around, before it goes back behind the car
}

-- What cars look like from where the player is. The player picks the level and the distance (Ajustes: carDetail,
-- carDistance); "Auto" is Medium on a phone and High elsewhere.
DriveConfig.Look = {
	mid = 170, -- studs: closer than this a car has wheel arches, bumpers and glass
	levels = { Low = "mid", Medium = "near", High = "detail" },
	auto = { phone = "Medium", other = "High" },
	distance = { default = 60, min = 20, max = 160, step = 20 },
	-- models that may exist per level, and how many wait ready
	most = { phone = { near = 6, mid = 14 }, other = { near = 14, mid = 24 } },
	detail = { phone = 3, other = 5 }, -- detailed ones with "High"
	held = 2, -- kept for cars somebody drives or carries, whatever the setting
	ready = { near = 2, mid = 3, far = 4 },
}

return DriveConfig

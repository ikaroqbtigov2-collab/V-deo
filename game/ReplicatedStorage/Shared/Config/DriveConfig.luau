--!strict
-- Every number of the driving system. Speeds in studs per second, angles in radians unless it says degrees.
-- The tables below are the car's; a van, a truck and a bus say in Kinds what is different. DriveConfig.of(kind) = both.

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

-- The ways out, tried in order (chassis space, feet on the road). The first `Doors` of them are doors.
DriveConfig.Doors = 2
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
	mass = 1, -- against another vehicle: the heavier one flies less and slows less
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

-- The big ones: slower, longer, they lean more and turn wider, stand more and hit harder. `board`: the spots on the road
-- outside its doors where one may get in (a car: anywhere around it); the first is the driver's door.
local Kinds: { [string]: any } = {
	van = {
		Feel = {
			maxSpeed = 68, reverseSpeed = 20, accel = 33, accelFade = 1.6, reverseAccel = 26, brake = 62, coast = 6, handbrakeDrag = 19,
			wheelbase = 10, steerMax = math.rad(35), steerRate = 7.5, steerReturn = 10, cornerAccel = 82, yawRate = 8, grip = 8.6, slideGrip = 3, slideAt = 14, handbrakeTurn = 1.35,
			rollPerAccel = 0.00115, pitchPerAccel = 0.0011, rollMax = math.rad(5.4), pitchMax = math.rad(3.2), leanRate = 5, rideRate = 11.5,
		},
		Enter = { control = 1.0, settle = 1.3, stealControl = 2.15, stealSettle = 2.4 },
		Car = { health = 430, mass = 1.7 },
		Hit = { maxDamage = 40, perSpeed = 0.7, reach = Vector3.new(8.9, 7.2, 17), powerPerSpeed = 0.58, radius = 4.8, wallKeep = 0.7 },
		Camera = { distance = 28, height = 11.6, lookUp = 4.4 },
		Exits = { Vector3.new(-6.8, 0.1, -2), Vector3.new(6.8, 0.1, -2), Vector3.new(0, 0.1, 11.4), Vector3.new(0, 8.4, 0) },
		board = { Vector3.new(-5.6, 0, -3), Vector3.new(5.6, 0, -3) },
		words = { "a van", "na van", "da van" },
	},
	truck = {
		Feel = {
			maxSpeed = 58, reverseSpeed = 16, accel = 23, accelFade = 1.5, reverseAccel = 18, brake = 48, coast = 5, drag = 0.08, handbrakeDrag = 16,
			wheelbase = 14.3, steerMax = math.rad(39), steerRate = 5.5, steerReturn = 8, cornerAccel = 60, yawRate = 6, grip = 8.2, slideGrip = 3.6, slideAt = 15, handbrakeTurn = 1.2,
			rollPerAccel = 0.0014, pitchPerAccel = 0.0012, rollMax = math.rad(4.6), pitchMax = math.rad(2.4), leanRate = 3.8, rideRate = 10,
		},
		Enter = { control = 1.35, settle = 1.65, stealControl = 2.5, stealSettle = 2.8 },
		Car = { health = 640, wornTo = 0.3, mass = 3.2 },
		Hit = { maxDamage = 48, perSpeed = 0.95, reach = Vector3.new(9, 9, 23), powerPerSpeed = 0.82, radius = 5.6, wallKeep = 0.8, propKeep = 0.96, wallDamage = 16 },
		Camera = { distance = 36, height = 15, lookUp = 6, lookAhead = 8, follow = 4.2 },
		Exits = { Vector3.new(-7, -0.2, -6.35), Vector3.new(7, -0.2, -6.35), Vector3.new(0, -0.2, 14.6), Vector3.new(0, 10.6, 0) },
		board = { Vector3.new(-5.7, 0, -8.7), Vector3.new(5.7, 0, -8.7) },
		words = { "o caminhão", "no caminhão", "do caminhão" },
	},
	bus = {
		Feel = {
			maxSpeed = 54, reverseSpeed = 14, accel = 18.5, accelFade = 1.5, reverseAccel = 15, brake = 44, coast = 4.5, drag = 0.07, handbrakeDrag = 15,
			wheelbase = 18, steerMax = math.rad(43), steerRate = 4.8, steerReturn = 7, cornerAccel = 54, yawRate = 5, grip = 8, slideGrip = 3.8, slideAt = 16, handbrakeTurn = 1.15,
			rollPerAccel = 0.0012, pitchPerAccel = 0.001, rollMax = math.rad(3.8), pitchMax = math.rad(1.8), leanRate = 3.4, rideRate = 9.5,
		},
		Enter = { control = 1.35, settle = 1.65, stealControl = 2.5, stealSettle = 2.8 },
		Car = { health = 780, wornTo = 0.3, mass = 4 },
		Hit = { maxDamage = 48, perSpeed = 0.95, reach = Vector3.new(9.7, 8.4, 33), powerPerSpeed = 0.88, radius = 5.6, wallKeep = 0.82, propKeep = 0.97, wallDamage = 16 },
		Camera = { distance = 44, height = 16, lookUp = 6, lookAhead = 10, follow = 3.8 },
		Doors = 1, -- only the front one, on the side of the sidewalk
		Exits = { Vector3.new(7, 0, -18.3), Vector3.new(7.4, 0, -11), Vector3.new(-7.4, 0, -11), Vector3.new(0, 0, 19.6), Vector3.new(0, 10.4, 0) },
		board = { Vector3.new(6.2, 0, -13.4) },
		words = { "o ônibus", "no ônibus", "do ônibus" },
	},
}
local whole: { [string]: any } = {}

export type Kind = {
	Feel: typeof(DriveConfig.Feel),
	Enter: typeof(DriveConfig.Enter),
	Car: typeof(DriveConfig.Car),
	Hit: typeof(DriveConfig.Hit),
	Camera: typeof(DriveConfig.Camera),
	Doors: number,
	Exits: { Vector3 },
	board: { Vector3 }?,
	words: { string }, -- "o carro", "no carro", "do carro"
}

-- Every number for this kind of vehicle; the car's for anything unknown.
function DriveConfig.of(kind: any): Kind
	local name = if type(kind) == "string" and Kinds[kind] then kind else "car"
	local all = whole[name]
	if all == nil then
		local own = Kinds[name] or { words = { "o carro", "no carro", "do carro" } }
		all = { Exits = own.Exits or DriveConfig.Exits, Doors = own.Doors or DriveConfig.Doors, board = own.board, words = own.words }
		for _, part in { "Feel", "Enter", "Car", "Hit", "Camera" } do
			local t = table.clone((DriveConfig :: any)[part])
			for key, value in own[part] or {} do
				t[key] = value
			end
			all[part] = t
		end
		whole[name] = all
	end
	return all
end

-- What the button says: state "enter" | "steal" | "exit".
function DriveConfig.say(state: string, kind: any): string
	local w = DriveConfig.of(kind).words
	return if state == "enter" then `Entrar {w[2]}` elseif state == "steal" then `Roubar {w[1]}` else `Sair {w[3]}`
end

return DriveConfig

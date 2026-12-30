--!strict
-- Numbers for every ability. HeroData / VariantData say WHAT an ability is (name + kind); this
-- module says HOW it behaves. AbilityKit.get(ability, slot) = kind defaults, then the slot's
-- defaults (G is the special: bigger and paid with charge, not a cooldown), then the ability's own
-- overrides. Server and client read the same result.
--
-- Fields by kind (all optional):
--   any        cooldown, windup (seconds before it acts), damage, stun, knock, lift, pose
--   dash       speed, duration, dir ("forward" | "up" | "look"), blink (teleport studs), hits,
--              hitRadius, slamRadius (area at the end), iframes
--   area       radius, offset (studs in front), hits, interval, slow + slowSeconds, pullIn,
--              destroy (building power)
--   projectile speed, range, size, pullOnHit, explode (radius), destroy
--   pull       range, width, pullSpeed, throw (studs/s sent back after the pull)
--   shield     duration, reduction, counter (stun seconds on whoever hits you), allies (radius)
--   status     duration, speedMult, damageMult, heal, healAllies (radius), blind (radius),
--              fade (self transparency), liftEnemies (radius)
--   bolts      count, interval, speed, range, size, spread (degrees), heat
--   hold = true: runs while the button is held (at least minTime, at most maxTime)
--   beam       tick, range, width, damage (per tick), slow, launch (thrown after launchAfter seconds in
--              it), carveRadius + carvePower (what it cuts in buildings), heat, heatPerSecond, heatAfter,
--              pierce, speedMult (walk speed meanwhile), solar (the special's look)
--   thrust     blastRadius, blastDamage (at the feet when it starts), heat, heatPerSecond
--   metalThrow grab (reach for a car), speed; no car near: scraps, scrapDamage, scrapSpeed
--   metalBall  radiusMin..radiusMax and damage..damageMax by charge, blast (extra radius of the burst)
--   metalRide  grab, launchSpeed (the car when you jump off with the key)
--   hammer     contact (seconds until the blow), reach (how far he hops to somebody), range + cone (whom it hits), knock +
--              lift on the ground, airKnock + airDrop on a flier; under lowHeight a flier falls for a moment.
--              Nobody near and somebody at throwRange (cone throwCone): it is thrown (throwContact, throwSpeed, throwDamage,
--              throwStun, throwKnock, throwDrop, throwWidth; back in backMin..backMax seconds). Somebody his own horn holds within
--              leapRange: he leaps there (leapWait on the ground, leapContact when it lands, leapLift)
--   horn       squeezes (seconds of each), range + cone, waveSpeed, seconds (how long it paralyses); each of his own blows meanwhile takes cut
--              seconds off its cooldown, cutMost times
--   antennae   revealAt, seconds, refresh (between two positions), error (studs the position may be off); for ready seconds the
--              next blow is dodged by itself and whoever gave it from within openReach stays open for open seconds
--   surprise   posing, speed + range + cone + runMax (the run), blows (seconds of each), finalAt, finalDamage, launch +
--              launchLift, then dropAfter + dropSpeed (the fall), keep (studs the victim may be away), refund (charge)
--   missCooldown = the wait when it caught nobody
--   flurry .. dominion   the variants' (VariantKit), described next to their numbers
--   skyfall    buildings, grab (reach), rise (seconds until they tear off), impactAt, gap, radius

local AbilityKit = {}

export type Spec = { [string]: any }

local BASE: { [string]: Spec } = {
	dash = { speed = 78, duration = 0.32, dir = "forward", damage = 14, stun = 0.8, knock = 40, lift = 10, hitRadius = 4.5, windup = 0.06, pose = "Lunge" },
	area = { radius = 11, offset = 0, damage = 16, stun = 0.9, knock = 46, lift = 18, windup = 0.28, hits = 1, interval = 0.2, pose = "Slam" },
	projectile = { speed = 130, range = 140, size = 1.6, damage = 15, stun = 0.7, knock = 30, lift = 6, windup = 0.18, pose = "Point" },
	pull = { range = 34, width = 5, pullSpeed = 85, damage = 8, stun = 1.1, windup = 0.16, pose = "Yank" },
	shield = { duration = 3, reduction = 0.65, windup = 0.05, pose = "Guard" },
	status = { duration = 6, windup = 0.2, pose = "PowerUp" },
	bolts = {
		count = 6, interval = 0.08, speed = 300, range = 190, size = 1.1, damage = 5.5, stun = 0.3, knock = 14, lift = 2,
		carvePower = 14, spread = 1.4, heat = 0.16, windup = 0.12, pose = "EyeSnap",
	},
	beam = {
		hold = true, minTime = 0.35, maxTime = 5, tick = 0.1, range = 180, width = 1.4, damage = 3.6, slow = 0.55,
		launchAfter = 1, launch = 46, launchStun = 0.7, carveRadius = 3, carvePower = 45,
		heat = 0.04, heatPerSecond = 0.27, speedMult = 0.45, windup = 0.14,
	},
	thrust = {
		hold = true, maxTime = 5, blastRadius = 9, blastDamage = 9, knock = 40, lift = 26, stun = 0.5, carvePower = 20,
		heat = 0.12, heatPerSecond = 0.22, windup = 0,
	},
	metalThrow = {
		hold = true, grab = 65, minTime = 0.4, maxTime = 4, speed = 175, scraps = 4, scrapDamage = 8, scrapSpeed = 190,
		stun = 0.6, knock = 30, lift = 8, speedMult = 0.7, windup = 0.1,
	},
	metalBall = {
		hold = true, grab = 65, minTime = 0.9, maxTime = 2.6, radiusMin = 3.5, radiusMax = 7.5, speed = 115, gravity = 38, range = 320,
		damage = 26, damageMax = 48, blast = 11, stun = 1, knock = 78, lift = 34, carvePower = 60, speedMult = 0.4, windup = 0.1,
	},
	metalRide = { grab = 90, maxTime = math.huge, -- flies until they jump off, or something strong brings them down
		 launchSpeed = 175, windup = 0.1, pose = "Yank" },
	skyfall = {
		buildings = 2, grab = 170, rise = 0.55, impactAt = 2.7, gap = 0.4, damage = 60, radius = 26, range = 170, stun = 1.2, knock = 50,
		lift = 30, carvePower = 80, speedMult = 0.15, windup = 0, contact = 2.7, pose = "TearDown",
	},
	hammer = {
		windup = 0.5, contact = 0.5, maxTime = 1.3, reach = 15, hopSpeed = 58, range = 8.5, cone = 0.25, damage = 22, stun = 0.75, knock = 76, lift = 16,
		airKnock = 60, airDrop = 48, lowHeight = 14, carvePower = 20, breakRadius = 4, speedMult = 0.35, pose = "Hammer",
		throwRange = 50, throwCone = 0.9, throwContact = 0.5, throwSpeed = 105, throwDamage = 14, throwStun = 0.9, throwKnock = 44, throwDrop = 40, throwWidth = 3.6,
		backMin = 0.4, backMax = 0.72, leapRange = 36, leapWait = 0.3, leapContact = 0.7, leapLift = 5,
	},
	horn = {
		windup = 0.34, contact = 0.34, squeezes = { 0.34, 0.64, 0.94 }, maxTime = 1.45, range = 36, cone = 0.8, waveSpeed = 110, seconds = 3.2,
		missCooldown = 10, speedMult = 0.35, pose = "Horn", cut = 1, cutMost = 4,
	},
	antennae = {
		windup = 1, contact = 1, revealAt = 0.82, maxTime = 1, seconds = 8, refresh = 1.3, error = 18, missCooldown = 6, speedMult = 0, pose = "Sense",
		ready = 5, open = 0.9, openReach = 14,
	},
	surprise = {
		windup = 0.3, contact = 0.3, posing = 0.7, speed = 98, range = 48, cone = 0.45, runMax = 0.8, blows = { 0.16, 0.4, 0.64, 1.06, 1.28 }, blowContact = 0.13,
		finalAt = 2.1, finalContact = 0.55, damage = 8, finalDamage = 34, stun = 1.5, launch = 118, launchLift = 34, dropAfter = 0.5, dropSpeed = 120,
		keep = 10, outro = 0.8, refund = 0.4, maxTime = 5, speedMult = 0.15, pose = "Surprise",
	},
	-- VariantKit. missCooldown = the wait when it caught nobody; refund = the charge given back then (specials);
	-- outro = seconds he stands there after it: the moment to hit back
	flurry = {
		windup = 0.16, contact = 0.16, range = 20, speed = 95, blows = 4, blowContact = 0.12, gap = 0.09, reach = 8, damage = 4, kickContact = 0.24, kickDamage = 9,
		stun = 0.9, knock = 88, lift = 22, destroy = 35, breakRadius = 4, outro = 0.35, missCooldown = 4, maxTime = 2.6, speedMult = 0.4, pose = "Flurry1",
	},
	riposte = {
		windup = 0.1, contact = 0.1, duration = 1.4, guardReach = 14, answerAt = 0.18, reach = 9, damage = 20, stun = 1.1, knock = 92, lift = 20, outro = 0.3,
		maxTime = 2.4, speedMult = 0.45,
	},
	skybreak = {
		windup = 0.2, contact = 0.2, range = 28, speed = 120, runMax = 0.45, tossDamage = 6, toss = 88, damage = 15, stun = 1, knock = 36, drop = 105, reach = 9,
		outro = 0.3, missCooldown = 6, maxTime = 3.4, speedMult = 0.3, pose = "GrabReach",
		street = { kind = "hoist", range = 28, speed = 105, runMax = 0.5, damage = 21, stun = 1.15, radius = 9, breakRadius = 7, destroy = 45, outro = 0.35, speedMult = 0.1 },
	},
	supremacy = {
		windup = 0.36, contact = 0.36, range = 60, speed = 135, runMax = 0.8, ground = 5, air = 4, damage = 5.5, toss = 82, keep = 11, dive = 200, finalDamage = 24,
		radius = 15, stun = 1.3, breakRadius = 13, destroy = 65, outro = 0.5, refund = 0.4, maxTime = 7, speedMult = 0.2, pose = "Gather",
	},
	wreck = {
		windup = 0.62, contact = 0.62, step = 70, offset = 6, radius = 10, damage = 25, stun = 1, knock = 98, lift = 20, breakRadius = 8, destroy = 55, outro = 0.4,
		maxTime = 2, speedMult = 0.25, pose = "Wreck",
	},
	debris = {
		windup = 0.42, contact = 0.42, throwAt = 0.98, size = 5.5, speed = 125, gravity = 40, range = 190, damage = 21, smallShare = 0.35, explode = 9, stun = 0.8,
		knock = 62, lift = 18, breakRadius = 7, destroy = 48, outro = 0.35, maxTime = 2, speedMult = 0.15, pose = "Debris",
	},
	meteorfall = {
		windup = 0.12, contact = 0.12, rise = 58, riseSpeed = 135, range = 95, hang = 0.2, speed = 215, radius = 16, damage = 23, stun = 1.1, knock = 66, lift = 34,
		breakRadius = 12, destroy = 60, outro = 0.5, maxTime = 3.4, speedMult = 0.1, pose = "Leap",
		-- the shoulder, and whoever is on it, until a wall: 8 at the catch, 15 on the wall or 9 in the open street
		street = {
			kind = "charge", contact = 0.2, range = 46, speed = 78, reach = 6, runMax = 0.75, carry = 30, carrySpeed = 64, tick = 8, damage = 15, open = 9, stun = 1.2, knock = 78, lift = 18,
			radius = 8, breakRadius = 9, destroy = 60, outro = 0.45, missCooldown = 7, maxTime = 2.6, speedMult = 0.2, pose = false, -- the run itself (Poses.CHANNEL)
		},
	},
	ruin = {
		windup = 0.4, contact = 0.4, lastContact = 0.62, gap = 0.14, waves = { 17, 21, 26, 34 }, damages = { 9, 10, 11, 26 }, reachUp = 14, stun = 1.4, knock = 125,
		lift = 52, topple = 55, destroy = 60, outro = 0.6, maxTime = 5.5, speedMult = 0, pose = "Ruin1",
	},
	swoop = {
		windup = 0.1, contact = 0.1, range = 70, speed = 195, radius = 12, damage = 14, stun = 0.8, knock = 56, lift = 22, breakRadius = 7, destroy = 35, outro = 0.18,
		maxTime = 2, speedMult = 0.4, pose = "Leap",
		-- under the punch and under the guard
		street = {
			kind = "sweep", contact = 0.33, range = 30, speed = 82, least = 34, reach = 6.5, past = 7, damage = 14, stun = 0.95, outro = 0.3, missCooldown = 5, maxTime = 1.3, speedMult = 0.3,
			pose = "Sweep", duration = 0.3,
		},
	},
	zigzag = {
		windup = 0.08, contact = 0.08, dashes = 3, range = 34, speed = 165, seconds = 0.19, gap = 0.13, width = 6, damage = 7.5, destroy = 40, missCooldown = 6,
		maxTime = 1.8, speedMult = 0.4, pose = "Zigzag1",
	},
	snatch = {
		windup = 0.16, contact = 0.16, range = 38, speed = 150, runMax = 0.5, carry = 1.6, carrySpeed = 105, damage = 16, stun = 1, throw = 128, destroy = 40, outro = 0.2,
		missCooldown = 6, maxTime = 3.4, speedMult = 0.4, pose = "GrabReach",
		street = { kind = "haul", carrySpeed = 74, climb = 58 },
	},
	-- UnbreakableKit. impulse = what a full bar adds to the blow; rush = the speed on arrival that counts as the fastest;
	-- turn = degrees a second he can turn while he goes after somebody; commit = the last seconds, when he cannot any more
	orbit = {
		windup = 0.333, contact = 0.333, range = 20, speed = 88, reach = 8, damage = 22, stun = 1.1, knock = 122, lift = 8, breakRadius = 5, destroy = 40, outro = 0.35,
		missOutro = 0.75, maxTime = 1.8, speedMult = 0.35, pose = "OrbitAir",
		-- a hook from the knees: up they go, with him free to follow
		street = { contact = 0.283, windup = 0.283, range = 17, speed = 82, damage = 21, stun = 1.35, knock = 12, lift = 98, wave = 9, low = true, pose = "Orbit" },
	},
	pursuit = {
		windup = 0.12, contact = 0.12, range = 75, speed = 165, runMax = 0.8, turn = 200, commit = 0.13, width = 5.6, damage = 17, stun = 1.05, again = 0.5, extraContact = 0.117,
		extraDamage = 10, knock = 74, lift = 10, destroy = 40, carry = 0.24, outro = 0.12, missOutro = 0.5, missCooldown = 7, maxTime = 3, speedMult = 0.3, pose = "RelentlessStart",
		street = { range = 46, speed = 104, runMax = 0.62, low = true, lift = 16 },
	},
	express = {
		windup = 0.233, contact = 0.233, range = 34, speed = 145, runMax = 0.42, carry = 0.55, carrySpeed = 112, throwContact = 0.267, damage = 25, boost = 0.4, rush = 85, stun = 1.15,
		knock = 30, lift = -145, breakRadius = 6, destroy = 45, outro = 0.35, missOutro = 0.4, missCooldown = 8, maxTime = 3.2, speedMult = 0.35, pose = "ExpressReachAir",
		street = { range = 24, speed = 100, runMax = 0.36, carrySpeed = 60, throwContact = 0.233, knock = 26, lift = 88, low = true, pose = "ExpressReach" },
	},
	relentless = {
		windup = 0.233, contact = 0.233, range = 70, speed = 150, runMax = 0.8, keep = 11, damage = 9, finalDamage = 36, stun = 1.3, toss = 84, dive = 205, radius = 14,
		breakRadius = 12, destroy = 65, outro = 0.6, refund = 0.4, maxTime = 7, speedMult = 0.2, pose = "RelentlessStart",
		street = { low = true },
	},
	-- SinisterKit. grab = the damage of taking hold; open / damage = thrown away / into a wall; again = how soon the key answers
	-- once somebody is marked; pounce = from how far he can land on them
	maul = {
		windup = 0.2, contact = 0.2, range = 80, speed = 195, runMax = 0.45, width = 6.8, grab = 6, carry = 62, carrySpeed = 150, damage = 16, open = 12, stun = 1.15, throw = 122, lift = 8,
		throwContact = 0.233, breakRadius = 6, destroy = 45, outro = 0.3, missOutro = 0.35, missCooldown = 6, maxTime = 2.6, speedMult = 0.3, pose = "Maul",
		street = { range = 44, speed = 106, carry = 32, carrySpeed = 76, throw = 86, lift = 16, low = true },
	},
	breaker = {
		windup = 0.2, contact = 0.2, range = 22, speed = 95, reach = 8, blows = { 4, 7 }, nextContact = 0.167, gap = 0.1, lastContact = 0.233, damage = 12, stun = 1.1, knock = 104, lift = 12,
		breakRadius = 5, destroy = 40, outro = 0.35, missOutro = 0.3, missCooldown = 5, maxTime = 2.2, speedMult = 0.35, pose = "Break1Air",
		street = { range = 20, speed = 88, knock = 88, lift = 18, low = true, pose = "Break1" },
	},
	stalk = {
		windup = 0.267, contact = 0.267, range = 150, seconds = 7, haste = 1.3, again = 0.45, pounce = 50, speed = 170, runMax = 0.5, keep = 9.5, first = 8, damage = 13, stun = 1.15, knock = 22,
		drop = 135, radius = 8, breakRadius = 6, destroy = 45, outro = 0.35, missOutro = 0.5, missCooldown = 8, maxTime = 2.6, speedMult = 0.45,
		street = { speed = 128, low = true },
	},
	execution = {
		windup = 0.2, contact = 0.2, range = 60, speed = 170, runMax = 0.95, keep = 10, grab = 8, lift = 0.42, rise = 56, riseSpeed = 150, hang = 0.4, throwContact = 0.267, fall = 170, damage = 20,
		finalDamage = 26, stun = 1.35, dive = 215, radius = 14, breakRadius = 12, destroy = 65, outro = 0.75, refund = 0.4, maxTime = 7, speedMult = 0.15, pose = "Maul",
		street = { low = true, speed = 130 },
	},
	-- WebManKit. The webs reach `range`; slip = seconds the step to the side goes past a blow; spin = seconds of a turn on the line
	webdance = {
		windup = 0.083, contact = 0.083, range = 24, speed = 115, keep = 9.5, damage = 5, finalDamage = 10, stun = 1.05, knock = 62, lift = 14, outro = 0.2, missOutro = 0.45, missCooldown = 5,
		maxTime = 2.6, speedMult = 0.4, pose = "WebTwoAir",
		-- round the fist, two punches, the leg, the knee: they stay near enough for the punches that follow
		street = { windup = 0.267, contact = 0.267, range = 18, speed = 84, slip = 0.3, knock = 30, lift = 8, pose = "WebStep" },
	},
	webwhip = {
		windup = 0.15, contact = 0.15, range = 46, speed = 130, pull = 0.55, spin = 0.55, keep = 11, damage = 5, finalDamage = 13, stun = 1.15, knock = 112, lift = 8, outro = 0.3, missOutro = 0.5,
		missCooldown = 6, maxTime = 3.6, speedMult = 0.25, pose = "WebPairAir",
		street = { range = 38, finalDamage = 13, knock = 98, lift = 20, pose = "WebPair" },
	},
	ambush = {
		windup = 0.117, contact = 0.117, range = 46, speed = 160, anchor = 60, keep = 9.5, damage = 6, finalDamage = 12, stun = 1.15, knock = 118, lift = 6, outro = 0.3, missOutro = 0.5,
		missCooldown = 7, maxTime = 3, speedMult = 0.3, pose = "WebSide",
		street = { range = 40, speed = 125, over = 10.6, damage = 10, finalDamage = 12, knock = 92, lift = 14, pose = "WebUp" },
	},
	webstorm = {
		windup = 0.2, contact = 0.2, range = 60, speed = 140, webs = 6, keep = 12, damage = 7, finalDamage = 38, stun = 1.3, wrap = 0.5, radius = 12, breakRadius = 11, destroy = 60, drop = 165,
		outro = 0.6, refund = 0.4, maxTime = 9, speedMult = 0.1, pose = "WebShootR",
		street = { wrap = 0.97 },
	},
	hunt = {
		windup = 0.3, contact = 0.3, range = 85, speed = 215, runMax = 0.75, passes = 5, past = 15, width = 7.5, each = 0.22, damage = 7.5, keep = 12, finalDamage = 27,
		stun = 1.4, knock = 165, outro = 0.35, refund = 0.4, maxTime = 6, speedMult = 0.2, pose = "Gather",
		street = { low = true, speed = 190 },
	},
	feint = {
		windup = 0.16, contact = 0.16, range = 32, speed = 105, lure = 0.4, slip = 140, reach = 8, damage = 18, stun = 1.1, knock = 44, lift = 10, outro = 0.25,
		missCooldown = 4, maxTime = 2, speedMult = 0.4, pose = "FeintShow",
	},
	quake = {
		windup = 0.42, contact = 0.42, radius = 16, reachUp = 10, damage = 16, stun = 1.5, knock = 20, lift = 32, breakRadius = 8, destroy = 40, outro = 0.4,
		maxTime = 2.4, speedMult = 0.1, pose = "Quake",
	},
	intercept = {
		windup = 0.14, contact = 0.14, range = 125, near = 26, speed = 225, runMax = 0.8, damage = 22, stun = 1.3, knock = 46, drop = 135, outro = 0.25, missCooldown = 6,
		maxTime = 2.6, speedMult = 0.4, pose = "GrabReach",
		-- the arm that punches, even in the middle of the punch
		street = { kind = "capture", range = 24, speed = 110, runMax = 0.4, guardReach = 15, damage = 22, stun = 1.15, radius = 7, breakRadius = 5, destroy = 35, outro = 0.4, speedMult = 0.15 },
	},
	dominion = {
		windup = 0.3, contact = 0.3, range = 60, speed = 240, keep = 10, damage = 9, finalDamage = 22, stun = 1.3, knock = 95, lift = 30, breakRadius = 11, destroy = 55,
		outro = 0.4, refund = 0.4, maxTime = 6, speedMult = 0.2, pose = "Gather",
		street = { low = true, speed = 200 },
	},
}

local SLOT: { [string]: Spec } = {
	Q = { cooldown = 6 },
	E = { cooldown = 8 },
	R = { cooldown = 10 },
	G = { cooldown = 0 }, -- paid with Charge = 1
}

-- the special multiplies these numbers before the ability's own overrides
local ULT_SCALE = { damage = 2.2, radius = 1.6, range = 1.4, knock = 1.3, duration = 1.5, stun = 1.3 }

-- destroy = the power given to DestructionService (glass 10, street props 15, cars pushed 30, walls 35, a building's
-- floor 60 and up); breakRadius = how far it breaks, when that is not the radius that hurts people;
-- topple = the nearest building within this many studs falls.
local OVERRIDES: { [string]: Spec } = {
	-- Fulgor (eye laser; every use heats the eyes, CombatConfig.Heat)
	FlareBolts = { cooldown = 3 },
	FlareBeam = { cooldown = 3 },
	FlareThrust = { cooldown = 3 },
	FlareSolar = {
		solar = true, hold = false, maxTime = 3.2, windup = 0.7, range = 260, width = 5, damage = 8, heat = 0, heatPerSecond = 0,
		heatAfter = 0.6, pierce = true, carveRadius = 7, carvePower = 60, launch = 80, speedMult = 0.25,
	},
	-- Ímã
	MagnetThrow = { cooldown = 4 },
	MagnetBall = { cooldown = 10 },
	MagnetRide = { cooldown = 12 },
	MagnetSkyfall = { damage = 70, radius = 30, range = 190, stun = 1.4, knock = 60 },
	-- El Colorado (numbers as they are, without the special's scale)
	ColoradoHammer = { cooldown = 6 },
	ColoradoHorn = { cooldown = 24 },
	ColoradoAntennae = { cooldown = 18 },
	ColoradoSurprise = { damage = 8, range = 48, stun = 1.5 },
	-- Unbreakable (his special as it is, without the special's scale)
	UnbreakableOrbit = { cooldown = 7 },
	UnbreakablePursuit = { cooldown = 9 },
	UnbreakableExpress = { cooldown = 12 },
	UnbreakableRelentless = { damage = 9, radius = 14, range = 70, stun = 1.3 },
	-- Web-Man (the same)
	WebManDance = { cooldown = 7 },
	WebManWhip = { cooldown = 10 },
	WebManAmbush = { cooldown = 11 },
	WebManEndless = { damage = 7, radius = 12, range = 60, stun = 1.3 },
	-- The variants (kinds of VariantKit; numbers as they are, without the special's scale)
	-- Calvo
	TyrantFlurry = { cooldown = 7 },
	TyrantRiposte = { cooldown = 12, missCooldown = 9 },
	TyrantSkybreak = { cooldown = 13 },
	TyrantSupremacy = { damage = 5.5, radius = 15, range = 60, stun = 1.3 },
	-- Prisioneiro
	ButcherWreck = { cooldown = 7 },
	ButcherDebris = { cooldown = 9 },
	ButcherMeteor = { cooldown = 14 },
	ButcherRuin = { stun = 1.4, knock = 125 },
	-- Mascarado
	CometSwoop = { cooldown = 7 },
	CometZigzag = { cooldown = 8 },
	CometSnatch = { cooldown = 13 },
	CometHunt = { damage = 7.5, range = 85, stun = 1.4, knock = 165 },
	-- Invasor
	EmberFeint = { cooldown = 7 },
	EmberQuake = { cooldown = 10 },
	EmberIntercept = { cooldown = 12 },
	EmberDominion = { damage = 9, range = 60, stun = 1.3, knock = 95 },
	-- Sinister
	SinisterMaul = { cooldown = 9 },
	SinisterBreaker = { cooldown = 8 },
	SinisterStalk = { cooldown = 13 },
	SinisterExecution = { damage = 20, radius = 14, range = 60, stun = 1.35 },
	-- Eclipse
	EclipseDarkPulse = { speed = 110, damage = 14 },
	EclipsePull = { range = 30 },
	EclipseSlowZone = { radius = 16, damage = 4, stun = 0, knock = 0, lift = 0, slow = 0.45, slowSeconds = 4 },
	EclipseTotalNight = { duration = 6, blind = 60 },
	-- Carcereiro
	WardenChain = { range = 38 },
	WardenWall = { reduction = 0.85, duration = 3.5 },
	WardenCounter = { kind = "shield", reduction = 0.5, duration = 1.6, counter = 1.4 },
	WardenAerialPrison = { duration = 3, liftEnemies = 26 },
	-- Uivo
	HowlConeScream = { radius = 14, offset = 7, damage = 14, knock = 64, destroy = 20 },
	HowlEcho = { speed = 120, size = 2.4, damage = 12, knock = 50 },
	HowlSonicLeap = { dir = "up", speed = 72, duration = 0.4, damage = 0, slamRadius = 10 },
	HowlShatteredGlass = { radius = 30, damage = 16, knock = 50, destroy = 25 },
	-- Reflexo
	MirrorFakeCopy = { duration = 4, fade = 0.75, speedMult = 1.2 },
	MirrorSwap = { blink = 24, damage = 0, iframes = 0.25 },
	MirrorReturnBlow = { kind = "shield", reduction = 0.5, duration = 1.6, counter = 1.2 },
	MirrorThreeOfMe = { duration = 7, fade = 0.6, speedMult = 1.35, damageMult = 1.3 },
}

local function copy(t: Spec): Spec
	local out = {}
	for k, v in t do
		out[k] = v
	end
	return out
end

-- Resolved numbers for one ability in one slot. Never mutate the result's source tables.
function AbilityKit.get(ability: { id: string, kind: string }, slot: string): Spec
	local over = OVERRIDES[ability.id] or {}
	local kind = over.kind or ability.kind
	local spec = copy(BASE[kind] or BASE.status)
	spec.kind = kind
	for k, v in SLOT[slot] or SLOT.Q do
		spec[k] = v
	end
	if slot == "G" then
		for k, m in ULT_SCALE do
			if type(spec[k]) == "number" then
				spec[k] *= m
			end
		end
	end
	for k, v in over do
		spec[k] = v
	end
	spec.id = ability.id
	spec.slot = slot
	return spec
end

-- At the wheel only the quick shots work, and the way out through the roof.
local AT_WHEEL: { [string]: boolean } = { bolts = true, thrust = true }
function AbilityKit.atWheel(kind: string): boolean
	return AT_WHEEL[kind] == true
end

-- What the same key does with the feet on the ground (`street` above; the variants' made for the sky). Same key, same
-- recharge. Nothing written there: the ability itself.
local onGround: { [Spec]: Spec } = setmetatable({}, { __mode = "k" }) :: any
function AbilityKit.grounded(spec: Spec): Spec
	if spec.street == nil then
		return spec
	end
	local own = onGround[spec]
	if own == nil then
		local made: Spec = copy(spec)
		made.street = nil
		for k, v in spec.street do
			made[k] = if v == false then nil else v
		end
		onGround[spec] = made
		own = made
	end
	return own
end

-- Riding along on someone's car: the shots, the horn, the antennae, and the way off on the eye beams.
local ON_LIFT: { [string]: boolean } = { bolts = true, beam = true, projectile = true, thrust = true, horn = true, antennae = true }
function AbilityKit.onLift(kind: string): boolean
	return ON_LIFT[kind] == true
end

function AbilityKit.has(id: string): boolean
	return OVERRIDES[id] ~= nil
end

AbilityKit.KINDS = BASE

return AbilityKit

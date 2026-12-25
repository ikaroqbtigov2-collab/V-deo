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
--              lift on the ground, airKnock + airDrop on a flier; under lowHeight a flier falls for a moment
--   horn       squeezes (seconds of each), range + cone, waveSpeed, seconds (how long it paralyses)
--   antennae   revealAt, seconds, refresh (between two positions), error (studs the position may be off)
--   surprise   posing, speed + range + cone + runMax (the run), blows (seconds of each), finalAt, finalDamage, launch +
--              launchLift, then dropAfter + dropSpeed (the fall), keep (studs the victim may be away), refund (charge)
--   missCooldown = the wait when it caught nobody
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
		windup = 0.5, contact = 0.5, maxTime = 1.3, reach = 15, hopSpeed = 58, range = 8.5, cone = 0.25, damage = 17, stun = 0.75, knock = 76, lift = 16,
		airKnock = 60, airDrop = 48, lowHeight = 14, carvePower = 20, breakRadius = 4, speedMult = 0.35, pose = "Hammer",
	},
	horn = {
		windup = 0.34, contact = 0.34, squeezes = { 0.34, 0.64, 0.94 }, maxTime = 1.45, range = 36, cone = 0.8, waveSpeed = 110, seconds = 3.2,
		missCooldown = 10, speedMult = 0.35, pose = "Horn",
	},
	antennae = {
		windup = 0.35, contact = 0.35, revealAt = 1.05, maxTime = 1.8, seconds = 8, refresh = 1.3, error = 18, missCooldown = 6, speedMult = 0, pose = "Sense",
	},
	surprise = {
		windup = 0.3, contact = 0.3, posing = 0.7, speed = 98, range = 48, cone = 0.45, runMax = 0.8, blows = { 0.16, 0.4, 0.64, 1.06, 1.28 }, blowContact = 0.13,
		finalAt = 2.1, finalContact = 0.55, damage = 8, finalDamage = 34, stun = 1.5, launch = 118, launchLift = 34, dropAfter = 0.5, dropSpeed = 120,
		keep = 10, outro = 0.8, refund = 0.4, maxTime = 5, speedMult = 0.15, pose = "Surprise",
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
	ColoradoHammer = { cooldown = 7 },
	ColoradoHorn = { cooldown = 24 },
	ColoradoAntennae = { cooldown = 20 },
	ColoradoSurprise = { damage = 8, range = 48, stun = 1.5 },
	-- Tirano
	TyrantFlyingCharge = { dir = "look", speed = 100, duration = 0.42, damage = 18, knock = 64 },
	TyrantGrabThrow = { range = 18, throw = 95, damage = 14 },
	TyrantSonicClap = { radius = 13, offset = 4, damage = 15, knock = 70, destroy = 30 },
	TyrantMeteorDrop = { radius = 22, damage = 24, lift = 40, destroy = 65, breakRadius = 15 },
	-- Carniceiro
	ButcherChargedPunch = { windup = 0.42, speed = 70, duration = 0.3, damage = 26, knock = 90, destroy = 55, breakRadius = 7 },
	ButcherCarThrow = { size = 6, speed = 85, damage = 24, knock = 70, explode = 10, destroy = 50, breakRadius = 8 },
	ButcherStomp = { radius = 14, damage = 17, lift = 30, destroy = 30 },
	ButcherBuildingDown = { radius = 26, offset = 10, damage = 22, destroy = 80, breakRadius = 14, topple = 30 },
	-- Cometa
	CometStrafe = { speed = 120, duration = 0.3, damage = 12 },
	CometBarrage = { radius = 7, offset = 4, hits = 5, interval = 0.12, damage = 5, stun = 0.4, knock = 8, lift = 0 },
	CometAirSpin = { radius = 10, damage = 14, lift = 30 },
	CometSoundBarrier = { dir = "look", speed = 170, duration = 0.6, hits = 3, damage = 16, knock = 70 },
	-- Eclipse
	EclipseDarkPulse = { speed = 110, damage = 14 },
	EclipsePull = { range = 30 },
	EclipseSlowZone = { radius = 16, damage = 4, stun = 0, knock = 0, lift = 0, slow = 0.45, slowSeconds = 4 },
	EclipseTotalNight = { duration = 6, blind = 60 },
	-- Brasa
	EmberEyeBeam = { speed = 240, size = 0.8, damage = 14, destroy = 45, breakRadius = 3 },
	EmberBurst = { radius = 10, damage = 18, knock = 55, destroy = 40, breakRadius = 6 },
	EmberHotTrail = { radius = 9, hits = 6, interval = 0.5, damage = 5, stun = 0, knock = 0, lift = 0 },
	EmberFallenSun = { radius = 22, offset = 6, damage = 26, destroy = 65, breakRadius = 15 },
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

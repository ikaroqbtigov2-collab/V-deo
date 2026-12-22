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

local AbilityKit = {}

export type Spec = { [string]: any }

local BASE: { [string]: Spec } = {
	dash = { speed = 78, duration = 0.32, dir = "forward", damage = 14, stun = 0.8, knock = 40, lift = 10, hitRadius = 4.5, windup = 0.06, pose = "Lunge" },
	area = { radius = 11, offset = 0, damage = 16, stun = 0.9, knock = 46, lift = 18, windup = 0.28, hits = 1, interval = 0.2, pose = "Slam" },
	projectile = { speed = 130, range = 140, size = 1.6, damage = 15, stun = 0.7, knock = 30, lift = 6, windup = 0.18, pose = "Point" },
	pull = { range = 34, width = 5, pullSpeed = 85, damage = 8, stun = 1.1, windup = 0.16, pose = "Yank" },
	shield = { duration = 3, reduction = 0.65, windup = 0.05, pose = "Guard" },
	status = { duration = 6, windup = 0.2, pose = "PowerUp" },
}

local SLOT: { [string]: Spec } = {
	Q = { cooldown = 6 },
	E = { cooldown = 8 },
	R = { cooldown = 10 },
	G = { cooldown = 0 }, -- paid with Charge = 1
}

-- the special multiplies these numbers before the ability's own overrides
local ULT_SCALE = { damage = 2.2, radius = 1.6, range = 1.4, knock = 1.3, duration = 1.5, stun = 1.3 }

local OVERRIDES: { [string]: Spec } = {
	-- Novato
	RookieForwardPunch = { speed = 84, duration = 0.28, damage = 15, knock = 52, lift = 12 },
	RookieQuickRise = { dir = "up", speed = 74, duration = 0.34, damage = 9, lift = 70, knock = 12 },
	RookieGuard = { reduction = 0.6, duration = 3 },
	RookieLastStand = { duration = 8, damageMult = 1.4, speedMult = 1.15, heal = 140 },
	-- Disparo
	DashSprint = { speed = 96, duration = 0.5, damage = 9, knock = 26 },
	DashSlide = { speed = 70, duration = 0.4, damage = 10, stun = 1.2, lift = 42, knock = 8, pose = "Slide" },
	DashSpinKick = { radius = 8, damage = 14, knock = 58, lift = 16, windup = 0.18, pose = "Slam" },
	DashThousandSteps = { speed = 110, duration = 0.9, hits = 6, damage = 7, stun = 0.5, knock = 20 },
	-- Cotovia
	SkylarkDive = { dir = "look", speed = 110, duration = 0.36, damage = 16, slamRadius = 9 },
	SkylarkWindGust = { size = 4, speed = 95, damage = 9, knock = 82, lift = 14 },
	SkylarkAirDodge = { speed = 90, duration = 0.24, damage = 0, iframes = 0.35, cooldown = 4 },
	SkylarkHurricaneEye = { range = 40, width = 40, pullSpeed = 70, damage = 12, stun = 2 },
	-- Gancho
	HookGrapple = { speed = 170, range = 110, size = 1.2, damage = 9, pullOnHit = 80 },
	HookYank = { range = 44, throw = 0 },
	HookSwingKick = { speed = 86, duration = 0.38, damage = 15, knock = 58 },
	HookCableWeb = { radius = 16, offset = 6, damage = 18, stun = 2.6, knock = 0, lift = 0, pose = "Point" },
	-- Baluarte
	BastionShield = { reduction = 0.8, duration = 4 },
	BastionShove = { radius = 9, offset = 3, damage = 10, knock = 84, lift = 12 },
	BastionTaunt = { kind = "area", radius = 18, damage = 0, stun = 0.6, knock = 0, lift = 0, slow = 0.6, slowSeconds = 3, pose = "PowerUp" },
	BastionFortress = { reduction = 0.9, duration = 6, allies = 22 },
	-- Volt
	VoltBolt = { speed = 210, size = 1, damage = 13, stun = 0.5 },
	VoltBlink = { blink = 26, damage = 0, iframes = 0.2, cooldown = 5 },
	VoltField = { radius = 12, hits = 4, interval = 0.35, damage = 6, stun = 0.4, knock = 6, lift = 0 },
	VoltStorm = { radius = 24, hits = 6, interval = 0.4, damage = 9, stun = 0.5, knock = 10, lift = 4 },
	-- Socorro
	MedicHeal = { duration = 0.1, heal = 90, healAllies = 26 },
	MedicBarrier = { reduction = 0.7, duration = 4, allies = 18 },
	MedicBoost = { duration = 5, speedMult = 1.3, healAllies = 18, heal = 20 },
	MedicRescue = { duration = 0.1, heal = 260, healAllies = 220 },
	-- Titã
	TitanLeap = { dir = "up", speed = 70, duration = 0.5, damage = 0, slamRadius = 13, knock = 50, lift = 20 },
	TitanLift = { size = 5, speed = 90, damage = 22, knock = 60, explode = 8, destroy = 2 },
	TitanQuake = { radius = 16, damage = 18, lift = 34, destroy = 1 },
	TitanColossalFist = { radius = 18, offset = 8, damage = 26, destroy = 4 },
	-- Tirano
	TyrantFlyingCharge = { dir = "look", speed = 100, duration = 0.42, damage = 18, knock = 64 },
	TyrantGrabThrow = { range = 18, throw = 95, damage = 14 },
	TyrantSonicClap = { radius = 13, offset = 4, damage = 15, knock = 70 },
	TyrantMeteorDrop = { radius = 22, damage = 24, lift = 40, destroy = 5 },
	-- Carniceiro
	ButcherChargedPunch = { windup = 0.42, speed = 70, duration = 0.3, damage = 26, knock = 90, destroy = 3 },
	ButcherCarThrow = { size = 6, speed = 85, damage = 24, knock = 70, explode = 10, destroy = 3 },
	ButcherStomp = { radius = 14, damage = 17, lift = 30, destroy = 2 },
	ButcherBuildingDown = { radius = 26, offset = 10, damage = 22, destroy = 8 },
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
	EmberEyeBeam = { speed = 240, size = 0.8, damage = 14 },
	EmberBurst = { radius = 10, damage = 18, knock = 55 },
	EmberHotTrail = { radius = 9, hits = 6, interval = 0.5, damage = 5, stun = 0, knock = 0, lift = 0 },
	EmberFallenSun = { radius = 22, offset = 6, damage = 26, destroy = 4 },
	-- Carcereiro
	WardenChain = { range = 38 },
	WardenWall = { reduction = 0.85, duration = 3.5 },
	WardenCounter = { kind = "shield", reduction = 0.5, duration = 1.6, counter = 1.4 },
	WardenAerialPrison = { duration = 3, liftEnemies = 26 },
	-- Uivo
	HowlConeScream = { radius = 14, offset = 7, damage = 14, knock = 64, destroy = 1 },
	HowlEcho = { speed = 120, size = 2.4, damage = 12, knock = 50 },
	HowlSonicLeap = { dir = "up", speed = 72, duration = 0.4, damage = 0, slamRadius = 10 },
	HowlShatteredGlass = { radius = 30, damage = 16, knock = 50, destroy = 6 },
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

function AbilityKit.has(id: string): boolean
	return OVERRIDES[id] ~= nil
end

AbilityKit.KINDS = BASE

return AbilityKit

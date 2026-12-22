--!strict
-- Every combat, movement and flight number. Server and client read the same table: the server
-- decides, the client only uses these to feel responsive before the server answers.

local CombatConfig = {
	Speed = {
		Hero = 20,
		Variant = 18,
		Lobby = 18,
		blockMult = 0.45, -- while blocking
		attackMult = 0.65, -- during an M1 swing
		stunMult = 0.2, -- while stunned
	},
	JumpPower = 50,

	M1 = {
		steps = 4,
		interval = 0.32, -- seconds between two swings of a combo
		chainWindow = 0.9, -- a pause longer than this restarts the combo at 1
		endLag = 0.85, -- extra wait after the 4th swing
		damage = { 7, 7, 7, 12 }, -- heroes; variants multiply by Power.Variant
		stun = { 0.55, 0.55, 0.55, 0.9 },
		lunge = 9, -- studs/s forward push for the attacker on each swing
		push = 6, -- studs/s small push on the victim (steps 1..3)
		finisherKnock = 62, -- step 4 knock back (studs/s)
		finisherLift = 22,
		uppercutLift = 64, -- step 4 with jump held
		slamDown = 82, -- step 4 in the air
		range = 5.2, -- hitbox depth in front of the attacker
		width = 5.5,
		height = 6,
		tolerance = 9, -- extra studs the server accepts for client candidates (latency)
		timingSlack = 0.08, -- the server accepts a swing this much earlier than the rhythm (jitter)
		aimAssistRange = 8,
		aimAssistCone = 0.5, -- cos of the half angle
	},

	Power = { Hero = 1, Variant = 1.3 }, -- damage multiplier by team

	Block = {
		reduction = 0.8, -- 80% less damage from the front
		frontDot = 0.2, -- attacker must be in front of the victim (dot of look and direction)
		guard = 5, -- guard points; an M1 costs 1, an ability 2
		regenDelay = 2,
		regenPerSecond = 1.5,
		breakStun = 1.6,
	},

	Dash = {
		speed = 72,
		sideSpeed = 62,
		duration = 0.22,
		cooldown = 1.8,
		iframes = 0.14,
	},

	Charge = {
		perDamageDealt = 1 / 380, -- full after 380 damage dealt
		perDamageTaken = 1 / 900,
	},

	Knock = {
		ragdollSeconds = 0.7, -- the victim falls over after a finisher
	},

	Fly = {
		doubleTapWindow = 0.32,
		cruise = 46, -- studs/s, flying in a straight line
		cruiseMax = 74, -- keeps building up while you keep flying forward
		buildUpSeconds = 2.6, -- time to go from cruise to cruiseMax
		boost = 64, -- extra speed when flight starts (and on a dash in the air)
		boostDecay = 0.38, -- seconds for the boost to fall to a third
		startLift = 34, -- upward kick when leaving the ground
		accel = 7, -- how quickly velocity follows the stick (per second)
		hoverAccel = 4,
		verticalSpeed = 34, -- Space / Shift while flying
		maxServerSpeed = 150, -- the server stops a flight that goes faster for long
		landProbe = 3.2, -- distance to the ground that ends a slow descent
		fovBoost = 12,
	},

	Rates = { -- remote limits per player (burst, per second)
		combat = { 14, 9 },
		fly = { 6, 2 },
	},

	HitStop = 0.06, -- local freeze of the poses on a confirmed hit
	Shake = { light = 0.25, heavy = 0.7 },
}

return CombatConfig

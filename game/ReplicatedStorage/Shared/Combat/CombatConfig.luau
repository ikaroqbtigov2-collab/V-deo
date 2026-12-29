--!strict
-- Every combat, movement and flight number. Server and client read the same table: the server
-- decides, the client only uses these to feel responsive before the server answers.

local CombatConfig = {
	Speed = { -- walking; pushing forward (towards where the camera looks) runs at runMult
		Hero = 16,
		Variant = 15,
		Lobby = 16,
		runMult = 1.75, -- 28 studs/s for a hero
		runCone = 0.6, -- cos of the angle between the move and the camera's forward that still runs
		blockMult = 0.45, -- while blocking
		attackMult = 0.65, -- during an M1 swing
		stunMult = 0.2, -- while stunned
	},
	JumpPower = 50,

	M1 = {
		steps = 4,
		interval = 0.32, -- seconds between two swings of a combo
		contact = 0.13, -- seconds from the press until the fist lands on screen (the hit itself is instant)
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
		-- JJS-style hold: steps 1..3 pull the victim to this distance in front of the attacker and keep
		-- it there for the stun; in the air the victim also hangs (no gravity) so combos keep going
		holdDistance = 3.4,
		airFinisher = 96, -- step 4 while flying: thrown this fast along the punch (keeps flying)
	},

	AirAssist = { -- aiming help in the air: punches and abilities go for the closest enemy ahead
		range = 34,
		cone = 0.45, -- cos of the half angle around the camera's view
		homingSpeed = 95, -- studs/s while closing in for a punch
		homingTop = 145, -- studs/s, and the most it waits before the blow itself starts
		homingMax = 0.26, -- seconds at most
		stopAt = 3.2, -- distance in front of the target where the homing ends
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
		riseSeconds = 0.3, -- back on the feet after lying there: nothing hits for this long, so nobody is kept on the ground
		tumbleSeconds = 0.6, -- a flier thrown by a finisher tumbles this long, then flies again
	},

	Heat = { -- the eyes of the laser hero: every use heats them, 1 = overheated
		coolDelay = 0.7, -- seconds after the last use before they cool
		coolPerSecond = 0.17,
		overheatSeconds = 7, -- no laser at all
		blindSeconds = 3.2, -- of them, blind
		after = 0, -- heat left when it ends
		warnAt = 0.7, -- the gauge turns red and the eyes smoke
	},

	Thrust = { -- eye laser against the ground
		blastUp = 74, -- the jump when it starts (a tap is just this)
		blastForward = 34, -- along the stick
		holdAfter = 0.24, -- still held after this long: hover
		height = 30, -- studs over the ground it climbs to
		climb = 30, sink = 12, -- studs/s limits up / down
		speed = 40, -- sideways
		accel = 5,
		beamDown = -0.62, -- the continuous beam aimed below this (look Y) also lifts, a little lower
		beamHeight = 18,
	},

	Metal = { -- cars moved by magnetism
		pull = 8, -- how hard a held car chases its place (per second)
		maxPull = 170, -- studs/s
		holdSide = 7, holdUp = 9, holdAhead = 5, -- where it floats, from the root
		aimAssist = 0.965, -- cos of the cone around the aim that corrects a throw
	},

	Dummy = { -- training dummies move like a body when hit, then walk back to their stand
		gravity = 120,
		drag = 3,
		returnAfter = 2.5,
	},

	Fly = {
		doubleTapWindow = 0.32,
		cruise = 52, -- studs/s, flying in a straight line
		cruiseMax = 96, -- keeps building up while you keep flying forward
		buildUpSeconds = 3, -- time to go from cruise to cruiseMax
		boost = 54, -- extra speed when flight starts
		boostDecay = 0.38, -- seconds for the boost to fall to a third
		dive = 40, -- extra speed when flying straight down (less when climbing)
		climbCost = 14,
		startLift = 34, -- upward kick when leaving the ground
		accel = 7, -- how quickly velocity follows the stick (per second)
		hoverSpeed = 30, -- sideways / backwards: upright, levitating, slower
		cruiseCone = 0.35, -- the stick's forward share that makes you lie down and fly forward
		maxPitch = 80, -- degrees the body points up / down along the flight
		turnSmooth = 9, -- how fast the body turns to its new attitude (per second)
		hoverLean = 16, -- degrees the upright body leans into a sideways / backwards drift
		hoverAccel = 4,
		verticalSpeed = 36, -- Space / held Pular up, C down
		bankMax = 0.85, -- radians of roll in a hard turn
		-- Impulso (dash key / button while flying): a real burst
		impulse = 220, -- peak speed
		impulseHold = 0.35, -- seconds at the peak
		impulseDecay = 0.9, -- then falls towards cruise
		impulseCooldown = 2.2,
		impulseFov = 26,
		-- sideways dash in the air: a barrel roll with a short invulnerability
		rollSpeed = 70,
		rollSeconds = 0.32,
		-- a hit in the air throws you, you tumble, then you fly again
		tumbleDrag = 2.2,
		maxServerSpeed = 280, -- the server stops a flight that goes faster for long
		landProbe = 3.2, -- distance to the ground that ends a slow descent
		fovBoost = 14,
		speedLines = 80, -- speed lines from this speed
	},

	Car = { -- pick up a street car (V / Carro) and throw it (V again or M1)
		grabRange = 16, -- from the body to the car
		carryHeight = 4, -- car centre above the root: the chassis rests on the raised hands
		throwSpeed = 150,
		throwLift = 14,
		flySeconds = 3, -- a thrown car hurts and breaks walls this long
		hitRadius = 7,
		damage = 26,
		stun = 0.8,
		knock = 95,
		guardCost = 60,
		smashPower = 60, -- breaks glass, panels and street props
		smashRadius = 6,
	},

	Smash = { -- bodies that go through buildings
		knockedSpeed = 30, -- a thrown body faster than this breaks what it hits
		flySpeed = 40, -- a flier faster than this breaks through too (cruise is 52)
		power = 45, -- glass, panels and holes in any building part (thresholds 10 / 35 / CarvePower 35)
		slamDamage = 8, -- extra damage once per throw when the body breaks a wall
		lookAhead = 0.1, -- seconds of velocity checked ahead, so the wall breaks before the body stops
	},

	Rates = { -- remote limits per player (burst, per second)
		combat = { 14, 9 },
		fly = { 6, 2 },
		aim = { 24, 22 },
		web = { 12, 8 },
	},

	HitStop = 0.06, -- local freeze of the poses on a confirmed hit
	Shake = { light = 0.25, heavy = 0.7 },
}

return CombatConfig

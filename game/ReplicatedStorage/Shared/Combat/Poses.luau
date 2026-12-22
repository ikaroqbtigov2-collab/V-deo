--!strict
-- Hand-made R6 poses, in degrees, applied by RigAnimator to the Motor6D C0s (no animation assets).
-- Axes are the parent part's: X swings forward (+) / back (-), Z raises sideways (+ = to the
-- character's right), Y twists (+ = to the left). Keys: root (whole body on the HumanoidRootPart),
-- neck, rs / ls (right / left shoulder), rh / lh (right / left hip). A joint left out of a pose
-- keeps what the layer below gives it (walk cycle, stance).

local Poses = {}

export type Pose = { [string]: Vector3 }

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

Poses.JOINTS = {
	root = "RootJoint",
	neck = "Neck",
	rs = "Right Shoulder",
	ls = "Left Shoulder",
	rh = "Right Hip",
	lh = "Left Hip",
}

Poses.Library = {
	-- fighting stance (fists up), held for a few seconds after any action
	Stance = { root = v(-6, 14, 0), neck = v(0, -14, 0), rs = v(72, 0, -22), ls = v(84, 0, 26) },

	-- M1 combo
	Jab1Wind = { root = v(-4, 18, 0), rs = v(40, 0, 10), ls = v(80, 0, 26) },
	Jab1 = { root = v(-10, -26, 0), neck = v(0, 22, 0), rs = v(96, 0, -6), ls = v(58, 0, 22) },
	Jab2Wind = { root = v(-4, -18, 0), ls = v(40, 0, -10), rs = v(76, 0, -24) },
	Jab2 = { root = v(-10, 26, 0), neck = v(0, -22, 0), ls = v(96, 0, 6), rs = v(56, 0, -22) },
	Hook3Wind = { root = v(-6, 34, 0), rs = v(70, 0, 60), ls = v(70, 0, 24) },
	Hook3 = { root = v(-14, -42, 0), neck = v(0, 30, 0), rs = v(92, 0, -44), ls = v(50, 0, 18) },
	KickWind = { root = v(6, 10, 0), rh = v(-30, 0, 0), rs = v(30, 0, 40), ls = v(30, 0, -40) },
	Kick = { root = v(14, -10, 0), rh = v(98, 0, 0), lh = v(-12, 0, 0), rs = v(18, 0, 46), ls = v(24, 0, -42) },
	UppercutWind = { root = v(-18, 16, 0), rs = v(-20, 0, 10), rh = v(30, 0, 0), lh = v(-20, 0, 0) },
	Uppercut = { root = v(8, -22, 0), neck = v(18, 0, 0), rs = v(172, 0, -8), ls = v(40, 0, 22) },
	SlamWind = { root = v(10, 0, 0), rs = v(170, 0, -14), ls = v(170, 0, 14) },
	Slam = { root = v(-34, 0, 0), neck = v(-14, 0, 0), rs = v(62, 0, -12), ls = v(62, 0, 12) },

	-- defence and reactions
	Block = { root = v(-6, 0, 0), neck = v(-10, 0, 0), rs = v(98, 0, -56), ls = v(98, 0, 56) },
	Carry = { neck = v(-10, 0, 0), rs = v(170, 0, -14), ls = v(170, 0, 14) }, -- a car over the head
	Hurt = { root = v(14, 0, 0), neck = v(16, 0, 0), rs = v(28, 0, 36), ls = v(28, 0, -36) },
	GuardBroken = { root = v(20, 0, 0), neck = v(22, 0, 0), rs = v(120, 0, 70), ls = v(120, 0, -70) },
	Knocked = { root = v(24, 0, 0), neck = v(20, 0, 0), rs = v(12, 0, 72), ls = v(12, 0, -72), rh = v(24, 0, 6), lh = v(-12, 0, -6) },

	-- dashes
	DashF = { root = v(-28, 0, 0), neck = v(14, 0, 0), rs = v(-42, 0, 10), ls = v(-42, 0, -10), rh = v(-24, 0, 0), lh = v(30, 0, 0) },
	DashB = { root = v(16, 0, 0), rs = v(36, 0, 26), ls = v(36, 0, -26), rh = v(22, 0, 0), lh = v(-8, 0, 0) },
	DashL = { root = v(-6, 0, -20), rs = v(10, 0, 44), ls = v(10, 0, -16), rh = v(0, 0, 18) },
	DashR = { root = v(-6, 0, 20), ls = v(10, 0, -44), rs = v(10, 0, 16), lh = v(0, 0, -18) },

	-- flight
	FlyFast = { root = v(-80, 0, 0), neck = v(58, 0, 0), rs = v(170, 0, -4), ls = v(-12, 0, -8), rh = v(-6, 0, 2), lh = v(-14, 0, -2) },
	FlyHover = { root = v(-8, 0, 0), rs = v(16, 0, 20), ls = v(16, 0, -20), rh = v(-14, 0, 0), lh = v(20, 0, 0) },
	FlyBoost = { root = v(-84, 0, 0), neck = v(62, 0, 0), rs = v(176, 0, -4), ls = v(176, 0, 4), rh = v(-4, 0, 0), lh = v(-4, 0, 0) },

	-- airborne without flight
	Jump = { rs = v(-20, 0, 18), ls = v(-20, 0, -18), rh = v(34, 0, 0), lh = v(-10, 0, 0) },
	Fall = { rs = v(40, 0, 62), ls = v(40, 0, -62), rh = v(12, 0, 0), lh = v(-22, 0, 0) },

	-- abilities (by AbilityKit pose name)
	LungeWind = { root = v(6, 20, 0), rs = v(20, 0, 20), ls = v(60, 0, 20) },
	Lunge = { root = v(-32, -20, 0), neck = v(20, 16, 0), rs = v(102, 0, -4), ls = v(-20, 0, -14), rh = v(-26, 0, 0), lh = v(28, 0, 0) },
	SlamAbWind = { root = v(12, 0, 0), rs = v(168, 0, -20), ls = v(168, 0, 20) },
	SlamAb = { root = v(-30, 0, 0), neck = v(-12, 0, 0), rs = v(50, 0, -30), ls = v(50, 0, 30), rh = v(-20, 0, 0), lh = v(20, 0, 0) },
	PointWind = { root = v(0, 30, 0), rs = v(60, 0, 30), ls = v(40, 0, -10) },
	Point = { root = v(-4, -36, 0), neck = v(0, 30, 0), rs = v(92, 0, 0), ls = v(24, 0, -18) },
	YankWind = { root = v(-6, -20, 0), rs = v(96, 0, 0) },
	Yank = { root = v(12, 30, 0), neck = v(8, -20, 0), rs = v(24, 0, 30), ls = v(30, 0, -20) },
	GuardAb = { root = v(-4, 0, 0), neck = v(-8, 0, 0), rs = v(122, 0, -50), ls = v(122, 0, 50) },
	PowerUpWind = { root = v(-14, 0, 0), neck = v(-20, 0, 0), rs = v(40, 0, -20), ls = v(40, 0, 20) },
	PowerUp = { root = v(8, 0, 0), neck = v(16, 0, 0), rs = v(26, 0, 70), ls = v(26, 0, -70) },
	Slide = { root = v(52, 0, 0), neck = v(-30, 0, 0), rh = v(86, 0, 0), lh = v(12, 0, 0), rs = v(-30, 0, 40), ls = v(-30, 0, -40) },
}

-- M1 step (1..4) and finisher mode -> pose names: wind-up, strike
function Poses.m1(step: number, mode: string?): (string, string)
	if step == 1 then
		return "Jab1Wind", "Jab1"
	elseif step == 2 then
		return "Jab2Wind", "Jab2"
	elseif step == 3 then
		return "Hook3Wind", "Hook3"
	elseif mode == "uppercut" then
		return "UppercutWind", "Uppercut"
	elseif mode == "slam" then
		return "SlamWind", "Slam"
	end
	return "KickWind", "Kick"
end

-- AbilityKit pose name -> wind-up, action
local ABILITY = {
	Lunge = { "LungeWind", "Lunge" },
	Slam = { "SlamAbWind", "SlamAb" },
	Point = { "PointWind", "Point" },
	Yank = { "YankWind", "Yank" },
	Guard = { "GuardAb", "GuardAb" },
	PowerUp = { "PowerUpWind", "PowerUp" },
	Slide = { "LungeWind", "Slide" },
}
function Poses.ability(name: string): (string, string)
	local p = ABILITY[name] or ABILITY.Point
	return p[1], p[2]
end

-- The C0 for `base` (the joint's rest C0) bent by `angles` (degrees, parent space at the pivot).
function Poses.bend(base: CFrame, angles: Vector3): CFrame
	local r = CFrame.Angles(math.rad(angles.X), math.rad(angles.Y), math.rad(angles.Z))
	return CFrame.new(base.Position) * r * base.Rotation
end

return Poses

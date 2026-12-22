--!strict
-- Client-side pose engine for R6 rigs: walk cycle, fighting stance, jumps, flight, block, stun,
-- knock-down, and one-shot actions (M1 swings, abilities, dashes) with a wind-up. It bends the
-- Motor6D C0s with Poses.bend, so no animation asset is needed and every client animates every
-- character itself from replicated state (attributes) and CombatFx events.

local Workspace = game:GetService("Workspace")

local Poses = require(script.Parent.Poses)

local RigAnimator = {}

type Joint = { motor: Motor6D, base: CFrame, current: Vector3 }
type Rig = {
	model: Model,
	root: BasePart,
	humanoid: Humanoid,
	joints: { [string]: Joint },
	phase: number,
	actionWind: string?,
	actionPose: string?,
	windEnd: number,
	actionEnd: number,
	stanceUntil: number,
	freezeUntil: number,
	localFlying: boolean?, -- own character: set before the server confirms
	trail: Trail?,
}

local rigs: { [Model]: Rig } = {}
local ZERO = Vector3.zero

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

function RigAnimator.track(model: Model): boolean
	if rigs[model] then
		return true
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if root == nil or humanoid == nil then
		return false
	end
	local joints = {}
	for key, name in Poses.JOINTS do
		local motor = model:FindFirstChild(name, true)
		if motor and motor:IsA("Motor6D") then
			local base = motor:GetAttribute("RestC0")
			if typeof(base) ~= "CFrame" then
				base = motor.C0
				motor:SetAttribute("RestC0", base) -- local only; survives a re-track
			end
			joints[key] = { motor = motor, base = base :: CFrame, current = ZERO }
		end
	end
	if joints.rs == nil or joints.root == nil then
		return false
	end
	rigs[model] = {
		model = model,
		root = root,
		humanoid = humanoid,
		joints = joints,
		phase = 0,
		actionWind = nil,
		actionPose = nil,
		windEnd = 0,
		actionEnd = 0,
		stanceUntil = 0,
		freezeUntil = 0,
		localFlying = nil,
		trail = nil,
	}
	return true
end

function RigAnimator.untrack(model: Model)
	local rig = rigs[model]
	if rig and rig.trail then
		rig.trail:Destroy()
	end
	rigs[model] = nil
end

function RigAnimator.tracked(): { [Model]: any }
	return rigs
end

-- One-shot action: `wind` for `windTime` seconds, then `pose` until `holdTime` more have passed.
function RigAnimator.play(model: Model, wind: string?, pose: string, windTime: number, holdTime: number)
	local rig = rigs[model]
	if rig == nil and not RigAnimator.track(model) then
		return
	end
	rig = rigs[model] :: Rig
	local t = os.clock()
	rig.actionWind = wind
	rig.actionPose = pose
	rig.windEnd = t + windTime
	rig.actionEnd = t + windTime + holdTime
	rig.stanceUntil = t + 3
end

-- Hit stop: hold the current pose for `seconds`.
function RigAnimator.freeze(model: Model, seconds: number)
	local rig = rigs[model]
	if rig then
		rig.freezeUntil = os.clock() + seconds
	end
end

function RigAnimator.setLocalFlying(model: Model, on: boolean?)
	local rig = rigs[model]
	if rig then
		rig.localFlying = on
	end
end

local function apply(target: { [string]: Vector3 }, pose: { [string]: Vector3 }?)
	if pose then
		for key, angles in pose do
			target[key] = angles
		end
	end
end

local function ensureTrail(rig: Rig): Trail?
	if rig.trail and rig.trail.Parent then
		return rig.trail
	end
	local torso = rig.model:FindFirstChild("Torso") :: BasePart?
	if torso == nil then
		return nil
	end
	local a0 = Instance.new("Attachment")
	a0.Name = "TrailTop"
	a0.Position = Vector3.new(0, 0.9, 0.5)
	a0.Parent = torso
	local a1 = Instance.new("Attachment")
	a1.Name = "TrailBottom"
	a1.Position = Vector3.new(0, -0.9, 0.5)
	a1.Parent = torso
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.28
	trail.MinLength = 0.2
	trail.FaceCamera = true
	trail.LightEmission = 0.2
	local belt = rig.model:FindFirstChild("Belt") :: BasePart?
	trail.Color = ColorSequence.new(if belt then belt.Color else Color3.new(1, 1, 1))
	trail.Transparency = NumberSequence.new(0.55, 1)
	trail.Enabled = false
	trail.Parent = torso
	rig.trail = trail
	return trail
end

local function stepRig(rig: Rig, dt: number, t: number, st: number)
	if t < rig.freezeUntil then
		return
	end
	local model = rig.model
	local vel = rig.root.AssemblyLinearVelocity
	local flatSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	local target: { [string]: Vector3 } = {}
	local flying = if rig.localFlying ~= nil then rig.localFlying else model:GetAttribute("Flying") == true
	local stunned = (model:GetAttribute("StunUntil") or 0) > st
	local knocked = (model:GetAttribute("KnockUntil") or 0) > st
	local blocking = model:GetAttribute("Blocking") == true
	local carrying = model:GetAttribute("Carrying") == true
	local acting = t < rig.actionEnd

	-- layer 1: locomotion
	if flying then
		local speed = vel.Magnitude
		-- lying down only when the body points along the flight (FlightController turns the root that
		-- way when flying forward); sideways, backwards or slow it stands up and levitates
		local along = if speed > 1 then vel.Unit:Dot(rig.root.CFrame.LookVector) else 0
		local cruising = speed > 16 and along > 0.6
		apply(target, Poses.Library[if cruising and speed > 120 then "FlyBoost" elseif cruising then "FlyFast" else "FlyHover"])
		if not cruising then
			local bob = math.sin(t * 2.4) * 4
			target.rh = (target.rh or ZERO) + Vector3.new(bob, 0, 0)
			target.lh = (target.lh or ZERO) - Vector3.new(bob, 0, 0)
		end
	else
		local airborne = math.abs(vel.Y) > 7
		if airborne then
			apply(target, Poses.Library[if vel.Y > 0 then "Jump" else "Fall"])
		elseif flatSpeed > 21 then
			-- run: long strides, arms pumping, body leaning in
			rig.phase += dt * (6 + flatSpeed * 0.3)
			local s = math.sin(rig.phase)
			target.rs = Vector3.new(-62 * s + 8, 0, 6)
			target.ls = Vector3.new(62 * s + 8, 0, -6)
			target.rh = Vector3.new(58 * s, 0, 0)
			target.lh = Vector3.new(-58 * s, 0, 0)
			target.root = Vector3.new(-16, math.cos(rig.phase) * 6, 0)
			target.neck = Vector3.new(10, 0, 0)
		elseif flatSpeed > 0.8 then
			rig.phase += dt * (4 + flatSpeed * 0.42)
			local amp = math.min(flatSpeed / 18, 1.3) * 38
			local s = math.sin(rig.phase)
			target.rs = Vector3.new(-amp * s, 0, 4)
			target.ls = Vector3.new(amp * s, 0, -4)
			target.rh = Vector3.new(amp * s, 0, 0)
			target.lh = Vector3.new(-amp * s, 0, 0)
			target.root = Vector3.new(-math.min(flatSpeed, 30) * 0.35, 0, 0)
		else
			local breathe = math.sin(t * 1.6) * 2
			target.rs = Vector3.new(0, 0, 3 + breathe)
			target.ls = Vector3.new(0, 0, -3 - breathe)
		end
		if t < rig.stanceUntil and not airborne then
			local stance = Poses.Library.Stance
			target.rs = stance.rs
			target.ls = stance.ls
			target.neck = stance.neck
			if flatSpeed <= 0.8 then
				target.root = stance.root
			end
		end
	end

	-- layer 2: states from the server
	if knocked and flying then
		apply(target, Poses.Library.Hurt) -- thrown in the air: the body spins (FlightController), limbs loose
	elseif knocked then
		apply(target, Poses.Library.Knocked)
	elseif stunned then
		apply(target, Poses.Library.Hurt)
	elseif carrying then
		apply(target, Poses.Library.Carry)
	elseif blocking then
		apply(target, Poses.Library.Block)
	end

	-- layer 3: the one-shot action
	if acting and not stunned then
		local name = if t < rig.windEnd and rig.actionWind then rig.actionWind else rig.actionPose
		apply(target, if name then Poses.Library[name] else nil)
	end

	local rate = if acting or stunned then 26 else 12
	local alpha = 1 - math.exp(-dt * rate)
	for key, joint in rig.joints do
		local goal = target[key] or ZERO
		joint.current = joint.current:Lerp(goal, alpha)
		joint.motor.C0 = Poses.bend(joint.base, joint.current)
	end

	if flying and vel.Magnitude > 34 then
		local trail = ensureTrail(rig)
		if trail then
			trail.Enabled = true
		end
	elseif rig.trail then
		rig.trail.Enabled = false
	end
end

-- Call every frame. `focus` = camera position: far rigs are skipped.
function RigAnimator.step(dt: number, focus: Vector3)
	local t = os.clock()
	local st = serverNow()
	for model, rig in rigs do
		if model.Parent == nil or rig.humanoid.Health <= 0 then
			RigAnimator.untrack(model)
		elseif (rig.root.Position - focus).Magnitude < 320 then
			stepRig(rig, dt, t, st)
		end
	end
end

return RigAnimator

--!strict
-- Client-side animator for R6 rigs. It poses the Motor6D C0s from the baked clips (ClipPlayer), so no
-- animation asset is needed and every client animates every character itself from replicated state
-- (attributes) and CombatFx events.
--
-- Layers: base (idle, walk <-> run, jump, fall, levitate, fly) < state (a running ability, carry, block, hit, thrown) <
-- one-shot action (M1, dashes, abilities). An upper layer takes the torso, head and arms; the legs
-- keep walking under it while the body moves, unless the move is full body (Poses.FULL_BODY). Someone in a
-- car (attribute Driving) only drives (DrivePose), and someone carried on a flying hero's car (attribute Lifted) only
-- holds on (LiftPose, in the space of the pilot's root, so the grip and the roof always meet). An emote (attributes Emote, EmoteAt) is the weakest layer over
-- the ground and owns the whole body.
-- Every change of layer cross-fades from the pose on screen, so nothing snaps.

local Workspace = game:GetService("Workspace")

local ClipPlayer = require(script.Parent.ClipPlayer)
local DrivePose = require(script.Parent.DrivePose)
local EmoteData = require(script.Parent.Parent.Config.EmoteData)
local EmotePose = require(script.Parent.EmotePose)
local FilmFrames = require(script.Parent.FilmFrames)
local LiftPose = require(script.Parent.LiftPose)
local Poses = require(script.Parent.Poses)
local SkinData = require(script.Parent.Parent.Config.SkinData)

local RigAnimator = {}

type Pose = ClipPlayer.Pose
type Action = {
	id: string,
	serial: number,
	t0: number, -- clock at the first frame
	from: number, -- frame it starts at
	hit: number, -- frame of contact
	hold: number, -- frame where the contact pose ends
	contact: number, -- seconds to the contact
	holdTime: number, -- seconds the contact pose lasts
	length: number, -- seconds in all
	loop: boolean,
	full: boolean,
}
type Brace = { slow: Vector3, along: number, across: number, sink: number, wind: number, boost: number }
type Rig = {
	model: Model,
	root: BasePart,
	humanoid: Humanoid,
	motors: { [string]: Motor6D },
	rest: { [string]: CFrame }, -- rotation of each joint's own frame
	out: Pose, -- on screen now
	past: Pose, -- on screen the frame before
	offset: { [string]: CFrame }, -- what was on screen minus the new layer, faded to nothing
	fadeAt: number,
	fadeTime: number,
	top: string,
	base: string,
	action: Action?,
	seed: number, -- so two people never breathe in step
	phase: number, -- stride, 0..1
	speed: number, -- smoothed ground speed
	turn: number, -- hips turned towards the direction of travel, radians
	backwards: boolean,
	lateral: number, -- sideways drift in the air, -1..1
	legs: number, -- share of the legs the upper layer has, 0..1
	airAt: number,
	stunEnd: number,
	stunAt: number,
	stunSeconds: number,
	stunCount: number,
	channel: string?, -- the one of the last frame
	stanceUntil: number,
	freezeUntil: number,
	pending: number, -- time a far rig has not been stepped yet
	localFlying: boolean?, -- own character: set before the server confirms
	localAim: Vector3?, -- own character: where the player looks while an ability runs
	head: CFrame, -- extra turn of the head towards the aim, smoothed
	trail: Trail?,
	lastRoot: CFrame,
	driving: boolean,
	jumpUntil: number, -- getting in and out moves the root at once; the body on screen follows
	exit: { at: number, side: number, leap: boolean, chassis: BasePart? }?, -- getting out of a car
	sway: DrivePose.Sway,
	localSway: DrivePose.Sway?, -- own character: straight from the wheel
	lifted: boolean, -- riding on someone's car
	leapAt: number?, -- came off it, or out of a moving car, still in the air (then landAt)
	landAt: number?,
	brace: Brace, -- what the flight does to who stands on the car
	partner: Rig?,
	scale: number, -- of the body (attribute BodyScale)
	drop: number, -- how much lower it carries a car (attribute CarryDrop)
	seated: number, -- see ClipPlayer.fit
	grip: number,
	style: Poses.Style, -- how this character stands, walks and takes a hit
	kept: number, -- blows taken while paralysed (attribute FrozenHits), and when the last one came
	keptAt: number,
	lurch: { slow: Vector3, x: number, z: number }, -- see lurched
	react: { id: string, at: number, mirror: boolean }?, -- how it takes the last blow (react)
	deadAt: number?, -- beaten: the last move, then nothing more
	hang: Hang?, -- on a web (setHang)
	film: FilmFrames.Film?, -- a skin drawn at 12 frames a second (SkinDef.film)
	filmOf: string?, -- the skin that says so
}
-- A clip for somebody who hangs from something, at `frame` (nil: it runs), and the point the arm of `hand` (1 right, -1 left) reaches for.
export type Hang = { id: string?, frame: number?, at: Vector3?, hand: number?, weight: number? }

local FPS = 60
local MAX_WIND_RATE = 1.5 -- a wind-up plays at most this much faster than authored; then it starts later
local WALK_STRIDE, RUN_STRIDE = 5.2, 16.2 -- studs per cycle, measured on the clips
local HIP_TURN = math.rad(55)

-- seconds of cross-fade into each layer
local FADE = { emote = 0.3, unemote = 0.4, drive = 0.28, frozen = 0.05, down = 0.07, exit = 0.2, walkOff = 0.34, lift = 0.22, offer = 0.3, leap = 0.12, stun = 0.06, thrown = 0.12, carry = 0.2, block = 0.14, channel = 0.14, hang = 0.17, base = 0.3 }
local BASE_FADE = { ground = 0.24, fight = 0.24, jump = 0.1, fall = 0.28, over = 0.2, hover = 0.35, cruise = 0.32, boost = 0.22 }

local rigs: { [Model]: Rig } = {}
local serial = 0
local beaten: (rig: Rig, t: number) -> boolean -- defined below

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function towards(current: number, goal: number, dt: number, rate: number): number
	return current + (goal - current) * (1 - math.exp(-dt * rate))
end

function RigAnimator.track(model: Model): boolean
	if rigs[model] then
		return true
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if root == nil or humanoid == nil or humanoid.Health <= 0 then
		return false
	end
	local motors: { [string]: Motor6D } = {}
	local rest: { [string]: CFrame } = {}
	for part, name in ClipPlayer.MOTORS do
		local motor = model:FindFirstChild(name, true)
		if motor == nil or not motor:IsA("Motor6D") then
			return false
		end
		local base = motor:GetAttribute("RestC0")
		if typeof(base) ~= "CFrame" then
			base = motor.C0
			motor:SetAttribute("RestC0", base) -- local only; survives a re-track
		end
		motors[part] = motor
		rest[part] = (base :: CFrame).Rotation
	end
	local idle = ClipPlayer.sample("parado", 0)
	rigs[model] = {
		model = model,
		root = root,
		humanoid = humanoid,
		motors = motors,
		rest = rest,
		out = idle,
		past = idle,
		offset = {},
		fadeAt = 0,
		fadeTime = 0,
		top = "",
		base = "ground",
		action = nil,
		seed = math.random() * 10,
		phase = 0,
		speed = 0,
		turn = 0,
		backwards = false,
		lateral = 0,
		legs = 1,
		airAt = 0,
		stunEnd = 0,
		stunAt = 0,
		stunSeconds = 0.5,
		stunCount = 0,
		stanceUntil = 0,
		freezeUntil = 0,
		pending = 0,
		localFlying = nil,
		localAim = nil,
		head = CFrame.identity,
		trail = nil,
		lastRoot = root.CFrame,
		driving = false,
		jumpUntil = 0,
		exit = nil,
		sway = {},
		localSway = nil,
		lifted = false,
		leapAt = nil,
		landAt = nil,
		brace = { slow = root.AssemblyLinearVelocity, along = 0, across = 0, sink = 0, wind = 0, boost = 0 },
		partner = nil,
		scale = model:GetAttribute("BodyScale") or 1,
		drop = model:GetAttribute("CarryDrop") or 0,
		seated = 0,
		grip = 0,
		style = Poses.style(model:GetAttribute("CharacterId")),
		kept = 0,
		keptAt = -math.huge,
		lurch = { slow = Vector3.zero, x = 0, z = 0 },
		react = nil,
		deadAt = nil,
	}
	return true
end

function RigAnimator.untrack(model: Model)
	local rig = rigs[model]
	if rig and rig.trail then
		rig.trail:Destroy()
	end
	if rig and rig.film then
		FilmFrames.stop(rig.film)
	end
	rigs[model] = nil
end

function RigAnimator.tracked(): { [Model]: any }
	return rigs
end

-- When the clip's frames happen: contact after `contact` seconds, the contact pose held `hold` seconds
-- (never shorter than authored), then the recovery at its own pace. A contact sooner than the clip's
-- wind-up skips into it instead of rushing it.
function RigAnimator.plan(id: string, contact: number, hold: number, t: number): Action
	local clip = ClipPlayer.info(id)
	serial += 1
	local full = Poses.FULL_BODY[id] == true
	if clip.loop then
		return {
			id = id, serial = serial, t0 = t, from = 0, hit = 0, hold = 0, contact = contact, holdTime = hold,
			length = contact + hold, loop = true, full = full,
		}
	end
	local hit = clip.hit or 0
	local holdFrame = clip.hold or hit
	local from = math.max(0, hit - contact * FPS * MAX_WIND_RATE)
	local holdTime = math.max(hold, (holdFrame - hit) / FPS)
	return {
		id = id, serial = serial, t0 = t, from = from, hit = hit, hold = holdFrame, contact = contact, holdTime = holdTime,
		length = contact + holdTime + (clip.len - holdFrame) / FPS, loop = false, full = full,
	}
end

function RigAnimator.frameAt(a: Action, elapsed: number): number
	if a.loop then
		return elapsed * FPS
	elseif elapsed < a.contact then
		return a.from + (a.hit - a.from) * elapsed / a.contact
	end
	elapsed -= a.contact
	if elapsed < a.holdTime then
		return a.hit + (a.hold - a.hit) * elapsed / a.holdTime
	end
	return a.hold + (elapsed - a.holdTime) * FPS
end

-- One-shot action: contact in `contact` seconds, contact pose for at least `hold` seconds.
function RigAnimator.play(model: Model, id: string, contact: number, hold: number, clock: number?)
	if rigs[model] == nil and not RigAnimator.track(model) then
		return
	end
	local rig = rigs[model]
	local t = clock or os.clock()
	rig.action = RigAnimator.plan(id, contact, hold, t)
	rig.stanceUntil = t + 3.5
end

-- How `model` takes the blow that has just landed on it (a clip of BrawlClips); it lasts as long as the stun.
function RigAnimator.react(model: Model, id: string, mirror: boolean?, clock: number?)
	local rig = rigs[model]
	if rig then
		rig.react = { id = id, at = clock or os.clock(), mirror = mirror == true }
	end
end

-- Drops the move it is in; the usual pose fades back.
function RigAnimator.stop(model: Model)
	local rig = rigs[model]
	if rig then
		rig.action = nil
	end
end

-- Hit stop: hold the current pose for `seconds`; the move goes on from the same frame.
function RigAnimator.freeze(model: Model, seconds: number)
	local rig = rigs[model]
	if rig then
		local t = os.clock()
		local more = t + seconds - math.max(rig.freezeUntil, t)
		if more > 0 then
			rig.freezeUntil = t + seconds
			rig.fadeAt += more
			rig.stunAt += more
			if rig.action then
				rig.action.t0 += more
			end
		end
	end
end

function RigAnimator.setLocalFlying(model: Model, on: boolean?)
	local rig = rigs[model]
	if rig then
		rig.localFlying = on
	end
end

-- Who swings: called every frame by WebController for everybody it can see (nil: hangs from nothing).
function RigAnimator.setHang(model: Model, hang: Hang?)
	local rig = rigs[model]
	if rig then
		rig.hang = hang
	end
end

function RigAnimator.setAim(model: Model, dir: Vector3?)
	local rig = rigs[model]
	if rig then
		rig.localAim = dir
	end
end

-- Own character at the wheel: what its hands and body do now (nil: read from how the car moves).
function RigAnimator.setSway(model: Model, sway: DrivePose.Sway?)
	local rig = rigs[model]
	if rig then
		rig.localSway = sway
	end
end

-- The root was just put on the seat, or out of the car: what is on screen stays where it is in the world and
-- fades into the next pose from there.
local function keepPlace(rig: Rig, t: number)
	local now = rig.root.CFrame
	if t < rig.jumpUntil and (now.Position - rig.lastRoot.Position).Magnitude > 1.5 then
		local move = now:ToObjectSpace(rig.lastRoot)
		local p = rig.out
		rig.out = { T = move * p.T, H = p.H, RA = p.RA, LA = p.LA, RL = move * p.RL, LL = move * p.LL }
		rig.jumpUntil = 0
		rig.top = "jumped" -- so the next pose cross-fades
	end
	rig.lastRoot = now
end

-- The seat of what they drive, or just got out of.
local function seatOf(rig: Rig): DrivePose.Seat
	return DrivePose.of(rig.model:GetAttribute("CarKind"))
end

-- The driver, from the character's attributes: Driving, CarKind, DriveAt (server time), DriveSide, DriveSteal.
local function driverPose(rig: Rig, vel: Vector3, dt: number, st: number): Pose
	local sway = rig.localSway
	if sway == nil then -- someone else's car: from how it turns
		local yaw = -rig.root.AssemblyAngularVelocity.Y
		local speed = rig.root.CFrame:VectorToObjectSpace(vel).Z * -1
		local own = rig.sway
		own.hand = towards(own.hand or 0, math.clamp(yaw * (if speed < 0 then -1 else 1), -1.3, 1.3), dt, 8)
		own.side = towards(own.side or 0, math.clamp(-yaw * speed / 90, -1, 1), dt, 6)
		own.look = towards(own.look or 0, math.clamp(yaw * 0.35, -0.5, 0.5), dt, 6)
		sway = own
	end
	local seat = seatOf(rig)
	local since = st - (rig.model:GetAttribute("DriveAt") or 0)
	if rig.model:GetAttribute("DriveSteal") then
		if since < seat.STEAL then
			return seat.steal(math.max(since, 0), sway :: DrivePose.Sway)
		end
	elseif since < seat.ENTER then
		return seat.enter(math.max(since, 0), rig.model:GetAttribute("DriveSide") or -1, sway :: DrivePose.Sway)
	end
	return seat.seated(sway :: DrivePose.Sway)
end

-- Just out of the driver's seat: DriveService left ExitAt, ExitSide, ExitKind and ExitCar on the character.
local function beginExit(rig: Rig, st: number, t: number)
	local model = rig.model
	local at = model:GetAttribute("ExitAt")
	rig.exit = nil
	if type(at) ~= "number" or st - at > seatOf(rig).EXIT then
		return
	end
	local id, chassis = model:GetAttribute("ExitCar"), nil :: BasePart?
	local dynamic = Workspace:FindFirstChild("CityDynamic")
	for _, m in if dynamic then dynamic:GetChildren() else {} do
		if m:IsA("Model") and m:GetAttribute("VehicleId") == id then
			chassis = m.PrimaryPart
			break
		end
	end
	local leap = model:GetAttribute("ExitKind") == "leap"
	rig.exit = { at = at, side = model:GetAttribute("ExitSide") or -1, leap = leap, chassis = chassis }
	rig.leapAt, rig.landAt = if leap then t else nil, nil
end

-- The driver's seat as the root sees it now, wherever both have got to.
local function seatFrom(rig: Rig, chassis: BasePart?): CFrame?
	if chassis == nil or chassis.Parent == nil then
		return nil
	end
	local seat = rig.root.CFrame:ToObjectSpace(chassis.CFrame * seatOf(rig).SEAT)
	return if seat.Position.Magnitude < 24 then seat else nil
end

-- How far the body is on screen from the root (own camera while being pulled up).
function RigAnimator.shownAt(model: Model): Vector3
	local rig = rigs[model]
	return if rig then rig.out.T.Position else Vector3.zero
end

-- The other one of a lift (attribute LiftWith is a character's name).
local function partnerOf(rig: Rig): Rig?
	local name = rig.model:GetAttribute("LiftWith")
	local p = rig.partner
	if p and rigs[p.model] == p and p.model.Name == name then
		return p
	end
	rig.partner = nil
	for model, other in rigs do
		if model.Name == name and other ~= rig then
			rig.partner = other
			break
		end
	end
	return rig.partner
end

-- The answer of a body on the roof to how the car really flies: an acceleration tips it, smoothed twice, so it
-- arrives and stops and never swings back. The passenger (gain > 1, a lower rate) answers later and more.
local function limited(x: number, most: number): number
	return most * math.tanh(x / most)
end
local function braced(rig: Rig, root: BasePart, dt: number, rate: number, gain: number): LiftPose.Sway
	local b = rig.brace
	local vel = root.AssemblyLinearVelocity
	b.slow = b.slow:Lerp(vel, 1 - math.exp(-dt * rate))
	local a = root.CFrame:VectorToObjectSpace((vel - b.slow) * rate) * gain
	b.along = towards(b.along, limited(-a.Z * 0.0022, 0.24), dt, rate)
	b.across = towards(b.across, limited(a.X * 0.0016, 0.2), dt, rate)
	b.sink = towards(b.sink, limited(a.Y * 0.002, 0.2), dt, rate)
	b.wind = towards(b.wind, math.clamp(vel.Magnitude / 110, 0, 1), dt, 4)
	b.boost = towards(b.boost, smooth((vel.Magnitude - 112) / 40), dt, 6)
	return b
end

local function moved(p: Pose, by: CFrame): Pose
	return { T = by * p.T, H = p.H, RA = p.RA, LA = p.LA, RL = by * p.RL, LL = by * p.LL }
end

local function passed(at: any, st: number): number?
	return if type(at) == "number" and at > 0 then math.max(st - at, 0) else nil
end

-- Carried on someone's car. The pose is made in the pilot's root space and brought to ours.
local function matePose(rig: Rig, dt: number, st: number, t: number): Pose
	local model = rig.model
	local side: number = model:GetAttribute("LiftSide") or 1
	local pilot = partnerOf(rig)
	local base = if pilot then pilot.root.CFrame else rig.root.CFrame * LiftPose.seat(side):Inverse()
	local from = model:GetAttribute("LiftFrom")
	local sway = braced(rig, if pilot then pilot.root else rig.root, dt, 5, 1.25)
	local torso = if pilot then pilot.out.T else CFrame.new(0, -0.6, 0)
	local p = LiftPose.mate(
		passed(model:GetAttribute("LiftAt"), st) or 0,
		model:GetAttribute("LiftRun") or 0.3,
		passed(model:GetAttribute("LiftOff"), st),
		if typeof(from) == "CFrame" then from else LiftPose.seat(side),
		rig.brace.boost, side, sway, torso, t
	)
	return moved(p, rig.root.CFrame:Inverse() * base)
end

-- Standing on the own car with a hand out, with someone, or just after they left. nil: alone, the usual ride.
local function pilotPose(rig: Rig, dt: number, st: number, t: number): (Pose?, string)
	local model = rig.model
	local lift = model:GetAttribute("LiftMode")
	local side: number = model:GetAttribute("LiftSide") or 1
	local sway = braced(rig, rig.root, dt, 7, 1)
	local since = passed(model:GetAttribute("LiftAt"), st) or 0
	if lift == "offer" then
		return LiftPose.offer(since, side, sway, t), `offer{side}`
	elseif lift == "mate" then
		local off = passed(model:GetAttribute("LiftOff"), st)
		return LiftPose.pilot(since, model:GetAttribute("LiftRun") or 0.3, off, rig.brace.boost, side, sway, t), `mate{side}`
	end
	local gone = passed(model:GetAttribute("LiftEnd"), st)
	if gone and gone < LiftPose.BYE then
		return LiftPose.bye(gone, side, sway, t), `bye{side}`
	end
	return nil, ""
end

-- Off the car and falling, then the landing. nil when it is over.
local function leapPose(rig: Rig, vel: Vector3, t: number): Pose?
	local since = t - (rig.leapAt or t)
	local exit = rig.exit
	local side: number = if exit then exit.side else rig.model:GetAttribute("LiftSide") or 1
	if rig.landAt == nil and since > (if exit then 0.2 else 0.15) and math.abs(vel.Y) < 4 then
		rig.landAt = t
	end
	local landed = if rig.landAt then t - rig.landAt else 0
	if since > 6 or landed > LiftPose.LAND or (landed > 0.12 and rig.speed > 7) then
		rig.leapAt, rig.landAt, rig.exit = nil, nil, nil
		return nil
	end
	local pose = if rig.landAt then LiftPose.land(landed, side) else LiftPose.air(since, side, t)
	return if exit then seatOf(rig).leap(since, side, seatFrom(rig, exit.chassis), pose) else pose
end

-- Turns the head to where an ability aims (Poses.HEAD_AIMS), as far as a neck goes.
local HEAD_YAW, HEAD_PITCH = math.rad(75), math.rad(80)
local function aimHead(rig: Rig, p: Pose, on: boolean, dt: number): Pose
	local goal = CFrame.identity
	if on then
		local dir: any = rig.localAim or rig.model:GetAttribute("AimDir")
		if typeof(dir) == "Vector3" and dir.Magnitude > 0.1 then
			local v = rig.root.CFrame:VectorToObjectSpace(dir.Unit)
			local yaw = math.clamp(math.atan2(-v.X, -v.Z), -HEAD_YAW, HEAD_YAW)
			local pitch = math.clamp(math.asin(math.clamp(v.Y, -1, 1)), -HEAD_PITCH, HEAD_PITCH)
			local look = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
			goal = p.T.Rotation:Inverse() * look * p.H.Rotation:Inverse()
		end
	end
	rig.head = rig.head:Lerp(goal, 1 - math.exp(-dt * 20))
	return { T = p.T, H = CFrame.new(p.H.Position) * rig.head * p.H.Rotation, RA = p.RA, LA = p.LA, RL = p.RL, LL = p.LL }
end

-- The arm that holds the line points along it, a little out of its socket, whatever the rest of the body does.
local PULL = 0.25
local function armOnLine(rig: Rig, p: Pose, on: boolean): Pose
	local h = rig.hang
	if not on or h == nil or h.at == nil then
		return p
	end
	local part = if h.hand == -1 then "LA" else "RA"
	local arm: CFrame = (p :: any)[part]
	local to = p.T:PointToObjectSpace(rig.root.CFrame:PointToObjectSpace(h.at)) - arm.Position
	if to.Magnitude < 1 then
		return p
	end
	local dir = to.Unit
	local down = -arm.UpVector
	local axis = down:Cross(dir)
	local turn = if axis.Magnitude > 1e-4 then CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(down:Dot(dir), -1, 1))) else CFrame.identity
	local w = math.clamp(h.weight or 1, 0, 1)
	local goal = CFrame.new(arm.Position + dir * PULL * w) * CFrame.identity:Lerp(turn, w) * arm.Rotation
	local out: any = table.clone(p :: any)
	out[part] = goal
	return out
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

-- The hips turn towards the direction of travel, the chest follows half way, the head stays put.
local function turned(p: Pose, turn: number): Pose
	if math.abs(turn) < 0.01 then
		return p
	end
	local hips = CFrame.Angles(0, turn, 0)
	local chest = CFrame.Angles(0, turn * 0.5, 0)
	return {
		T = chest * p.T,
		H = CFrame.new(p.H.Position) * CFrame.Angles(0, -turn * 0.5, 0) * p.H.Rotation,
		RA = p.RA,
		LA = p.LA,
		RL = hips * p.RL,
		LL = hips * p.LL,
	}
end

-- A clumsy one (Style.clumsy) is late on every sudden change of direction: the chest goes on the old way for a moment
-- and the arms fly out. It follows a smoothed acceleration, so it dies out without swinging back.
local LURCH = math.rad(15)
local function lurched(rig: Rig, p: Pose, vel: Vector3, dt: number): Pose
	local l = rig.lurch
	local flat = Vector3.new(vel.X, 0, vel.Z)
	l.slow = l.slow:Lerp(flat, 1 - math.exp(-dt * 6))
	local a = rig.root.CFrame:VectorToObjectSpace(l.slow - flat) -- where the body still wants to go
	l.x = towards(l.x, limited(a.X / 26, 1), dt, 11)
	l.z = towards(l.z, limited(a.Z / 26, 1), dt, 11)
	local much = math.min(math.sqrt(l.x * l.x + l.z * l.z), 1)
	if much < 0.03 then
		return p
	end
	local tilt = CFrame.Angles(l.z * LURCH, 0, -l.x * LURCH)
	local out = math.rad(34) * much
	return {
		T = tilt * p.T,
		H = CFrame.new(p.H.Position) * CFrame.Angles(-l.z * LURCH * 0.5, 0, l.x * LURCH * 0.5) * p.H.Rotation,
		RA = CFrame.new(p.RA.Position) * CFrame.Angles(0, 0, out) * p.RA.Rotation,
		LA = CFrame.new(p.LA.Position) * CFrame.Angles(0, 0, -out) * p.LA.Rotation,
		RL = p.RL,
		LL = p.LL,
	}
end
RigAnimator.lurched = lurched -- tests

-- `fight` = fists up (idle guard; walking keeps the guard's arms). It is its own base state, so going in
-- and out of it cross-fades like any other change instead of mixing two far-apart arm poses.
local function groundPose(rig: Rig, fight: boolean, vel: Vector3, dt: number, t: number): Pose
	local moving = rig.speed > 0.8
	if moving and Vector3.new(vel.X, 0, vel.Z).Magnitude > 1 then
		local v = rig.root.CFrame:VectorToObjectSpace(vel)
		local a = math.atan2(-v.X, -v.Z) -- 0 ahead, + to the left
		if math.abs(a) > math.rad(110) then
			rig.backwards = true
		elseif math.abs(a) < math.rad(80) then
			rig.backwards = false
		end
		if rig.backwards then
			a -= math.sign(a) * math.pi
		end
		rig.turn = towards(rig.turn, math.clamp(a, -HIP_TURN, HIP_TURN), dt, 9)
	else
		rig.turn = towards(rig.turn, 0, dt, 9)
	end
	local clock = (t + rig.seed) * FPS
	local style = rig.style
	local idle = ClipPlayer.sample(if fight then style.guard or "guarda" else style.idle, clock)
	local share = smooth(rig.speed / 7)
	if share <= 0.001 then
		return idle
	end
	local run = if rig.backwards then 0 else smooth((rig.speed - 9) / 17)
	local stride = WALK_STRIDE + (RUN_STRIDE - WALK_STRIDE) * math.clamp((rig.speed - 6) / 20, 0, 1)
	rig.phase = (rig.phase + dt * math.min(rig.speed, 34) / stride * (if rig.backwards then -1 else 1)) % 1
	-- the walk and the run start on opposite feet
	local walk = ClipPlayer.sample(style.walk, (rig.phase + 0.5) * ClipPlayer.info(style.walk).len)
	local go = if run > 0 then ClipPlayer.lerp(walk, ClipPlayer.sample(style.run, rig.phase * ClipPlayer.info(style.run).len), run) else walk
	if fight then
		go = { T = go.T, H = go.H, RA = idle.RA, LA = idle.LA, RL = go.RL, LL = go.LL }
	end
	return ClipPlayer.lerp(idle, turned(go, rig.turn), share)
end

local function airPose(rig: Rig, state: string, vel: Vector3, dt: number, t: number): Pose
	local clock = (t + rig.seed) * FPS
	local own = rig.style.air
	if own and (state == "fall" or state == "over") then -- without wings he is at home up there
		return ClipPlayer.sample(if state == "over" then own.fight elseif vel.Y < -62 then own.dive else own.fall, clock)
	elseif state == "over" then
		state = "hover"
	end
	if state == "boost" then
		return ClipPlayer.sample("impulso", clock)
	elseif state == "cruise" then
		return ClipPlayer.sample("voar", clock)
	elseif state == "jump" then
		return ClipPlayer.sample("pulo", (t - rig.airAt) * FPS)
	elseif state == "fall" then
		return ClipPlayer.sample("queda", clock)
	end
	local drift = rig.root.CFrame:VectorToObjectSpace(vel).X / 30
	rig.lateral = towards(rig.lateral, math.clamp(drift, -1, 1), dt, 6)
	local p = ClipPlayer.sample("levitar", clock)
	local amount = smooth(math.abs(rig.lateral)) * 0.8 -- the flight already leans the body too
	if amount > 0.01 then
		local side = ClipPlayer.sample("voo_lado", clock)
		p = ClipPlayer.lerp(p, if rig.lateral > 0 then side else ClipPlayer.mirror(side), amount)
	end
	return p
end

-- `upper` over `base`: its torso, head and arms, and `legs` (0..1) of its legs.
local function over(base: Pose, upper: Pose, legs: number): Pose
	local shift = (upper.T.Position - base.T.Position) * Vector3.new(0.7, 0, 0.7) * (1 - legs)
	return {
		T = upper.T,
		H = upper.H,
		RA = upper.RA,
		LA = upper.LA,
		RL = (base.RL + shift):Lerp(upper.RL, legs),
		LL = (base.LL + shift):Lerp(upper.LL, legs),
	}
end

-- Locked by the horn. Only turns and tiny slides: the root itself is anchored.
local function frozenPose(rig: Rig, t: number): Pose
	local p = ClipPlayer.sample("paralisado", 0)
	local kept = rig.model:GetAttribute("FrozenHits") or 0
	if kept ~= rig.kept then
		if kept > rig.kept then
			rig.keptAt = t
		end
		rig.kept = kept
	end
	local shiver = math.sin((t + rig.seed) * 71) * 0.006
	local e = (t - rig.keptAt) / 0.16
	local blow = if e < 1 then (1 - e) * (1 - e) else 0
	local side = if rig.kept % 2 == 0 then 1 else -1
	local shake = CFrame.new(shiver, 0, 0) * CFrame.Angles(blow * 0.09, blow * 0.12 * side, shiver * 0.8 + blow * 0.05 * side)
	return { T = shake * p.T, H = p.H * CFrame.Angles(blow * 0.16, -blow * 0.2 * side, 0), RA = p.RA, LA = p.LA, RL = shake * p.RL, LL = shake * p.LL }
end

-- Lying on the ground (attributes DownAt, DownUntil, DownWay: "front" | "back"): the root stays upright, the body turns
-- over its middle and lies there; the last moment is getting up.
local LIE = { fall = 0.1, rise = 0.5, held = 50 }
local function lyingPose(model: Model, st: number, stand: Pose): Pose
	local at, untilT = model:GetAttribute("DownAt") or st, model:GetAttribute("DownUntil") or st
	local since, left = st - at, untilT - st
	local up = 1 - math.clamp(left / LIE.rise, 0, 1)
	local fallen = if model:GetAttribute("DownLaid") then 1 else math.clamp(since / LIE.fall, 0, 1) ^ 2
	local lie = math.min(fallen, 1 - smooth(up * 1.25))
	local turn = lie * math.pi / 2
	local sink = 3 * math.cos(turn) + 0.5 * math.sin(turn) - 3 -- its lowest corner on the floor
	local tilt = CFrame.new(0, sink, 0) * CFrame.Angles(if model:GetAttribute("DownWay") == "front" then -turn else turn, 0, 0)
	local frame = if up > 0 then LIE.held + (ClipPlayer.info("tombo").len - LIE.held) * up else math.min(since * FPS * 0.8, LIE.held)
	local p = ClipPlayer.lerp(ClipPlayer.sample("tombo", frame), stand, smooth((up - 0.7) / 0.3))
	return { T = tilt * p.T, H = p.H, RA = p.RA, LA = p.LA, RL = tilt * p.RL, LL = tilt * p.LL }
end

local function difference(shown: CFrame, goal: CFrame): CFrame
	return CFrame.new(shown.Position - goal.Position) * shown.Rotation * goal.Rotation:Inverse()
end

-- Layers whose pose is made around a car, a roof or a partner, not around the floor under the root.
local PLACED: { [string]: boolean } = { down = true, drive = true, exit = true, lift = true, leap = true, land = true }
local CALM: { [string]: boolean } = { grabbed = true, wrapped = true, frozen = true, thrown = true, carry = true } -- layers that never smear (FilmFrames)
local GRIP = { drive = 0.5, exit = 0.5, lift = 0.5, carry = 1.1 }

-- A small body (BodyScale): where it shrinks to, and how far its arms may slide to hold what the others hold.
local function settleSize(rig: Rig, dt: number)
	rig.scale = rig.model:GetAttribute("BodyScale") or 1 -- the server may dress the body after it is tracked
	rig.drop = rig.model:GetAttribute("CarryDrop") or 0
	if rig.scale ~= 1 then
		rig.seated = if PLACED[rig.top] then 1 else towards(rig.seated, 0, dt, 12)
		rig.grip = towards(rig.grip, (GRIP :: any)[rig.top] or 0, dt, 12)
	end
end

local function write(rig: Rig, p: Pose)
	p = ClipPlayer.fit(p, rig.scale, rig.seated, rig.grip, if rig.top == "carry" then rig.drop else 0)
	for part, motor in rig.motors do
		motor.C0 = ClipPlayer.c0(p, part, rig.rest[part])
	end
end

-- Puts the pose on screen. A skin with `film` shows only some of the instants (FilmFrames), except in the layers made around a car
-- or another body, where the pose has to follow what it is made around.
local eye = Vector3.zero -- the camera, for the drawings that turn to it
local function show(rig: Rig, t: number, p: Pose, legs: number?)
	local skin = rig.model:GetAttribute("Skin")
	if skin ~= rig.filmOf then
		rig.filmOf = skin
		if rig.film then
			FilmFrames.stop(rig.film)
			rig.film = nil
		end
		local def = if type(skin) == "string" then SkinData.ById[skin] else nil
		if def and def.film then
			local limbs = {}
			for _, part in { "RA", "LA", "RL", "LL" } do
				limbs[part] = rig.motors[part].Part1 :: BasePart
			end
			rig.film = FilmFrames.new(def.film, rig.root, limbs)
		end
	end
	local film = rig.film
	if film == nil then
		write(rig, p)
		return
	elseif PLACED[rig.top] then
		FilmFrames.settle(film)
		film.shown = nil
		write(rig, p)
		return
	end
	local a = rig.action
	local blow = if a and not a.loop and a.contact >= 0.05 and rig.top == `action{a.serial}` then a else nil
	local contact = if blow then blow.t0 + blow.contact else nil
	local due = FilmFrames.due(film, t, if blow then blow.serial else nil, contact)
	if due ~= "hold" then
		local goal = if due == "strike" and blow then over(p, ClipPlayer.sample(blow.id, blow.hit), legs or 1) else p
		write(rig, FilmFrames.draw(film, due, t, p, goal, contact, eye, CALM[rig.top], string.sub(rig.top, 1, 6) == "action"))
	else
		FilmFrames.follow(film)
	end
end

local function stepRig(rig: Rig, dt: number, t: number, st: number)
	if t < rig.freezeUntil then
		if rig.film then
			FilmFrames.settle(rig.film)
		end
		return
	end
	local model = rig.model
	rig.style = Poses.style(model:GetAttribute("CharacterId")) -- the server may dress the body after it is tracked
	local driving = model:GetAttribute("Driving") == true
	if driving ~= rig.driving then
		rig.driving = driving
		rig.jumpUntil = t + 0.6
		if driving then
			rig.exit, rig.leapAt, rig.landAt = nil, nil, nil
		else
			beginExit(rig, st, t)
		end
	end
	local lifted = model:GetAttribute("Lifted") == true
	if lifted ~= rig.lifted then
		rig.lifted = lifted
		rig.jumpUntil = t + 0.6
		rig.landAt, rig.exit = nil, nil
		rig.leapAt = if not lifted and (model:GetAttribute("LiftEnd") or 0) > 0 then t else nil
	end
	keepPlace(rig, t)
	local vel = rig.root.AssemblyLinearVelocity
	rig.speed = towards(rig.speed, Vector3.new(vel.X, 0, vel.Z).Magnitude, dt, 12)
	local flying = if rig.localFlying ~= nil then rig.localFlying else model:GetAttribute("Flying") == true
	local stunUntil: number = model:GetAttribute("StunUntil") or 0
	local stunned = stunUntil > st
	local knocked = (model:GetAttribute("KnockUntil") or 0) > st

	-- base
	local base = "ground"
	if flying then
		local speed = vel.Magnitude
		-- lying down only when the body points along the flight (FlightController turns the root that
		-- way when flying forward); sideways, backwards or slow it stands up and levitates
		local along = if speed > 1 then vel.Unit:Dot(rig.root.CFrame.LookVector) else 0
		local was = rig.base == "cruise" or rig.base == "boost"
		local cruising = speed > (if was then 13 else 18) and along > (if was then 0.5 else 0.65)
		base = if not cruising then "hover" elseif speed > (if rig.base == "boost" then 112 else 124) then "boost" else "cruise"
	elseif rig.style.air and (model:GetAttribute("HangUntil") or 0) > st then
		base = "over" -- the punches up there
	elseif math.abs(vel.Y) > 7 then
		base = if vel.Y > 0 then "jump" else "fall"
	elseif t < rig.stanceUntil and rig.speed < (if rig.base == "fight" then 23 else 20) then
		base = "fight" -- a full run drops the guard to pump the arms
	end
	local grounded = base == "ground" or base == "fight"
	if base == "jump" and rig.base ~= "jump" then
		rig.airAt = t
	end
	local pose = if grounded then groundPose(rig, base == "fight", vel, dt, t) else airPose(rig, base, vel, dt, t)
	if grounded and rig.style.clumsy then
		pose = lurched(rig, pose, vel, dt)
	end

	local frozen = (model:GetAttribute("FrozenUntil") or 0) > st
	if frozen then
		rig.action = nil
		rig.stunEnd = stunUntil -- being locked is no blow: no reaction of its own
	end

	-- a new hit restarts the reaction, on the other side each time
	if stunned and stunUntil > rig.stunEnd + 0.05 then
		rig.stunCount += 1
		rig.stunAt = t
		rig.stunSeconds = stunUntil - st
		if rig.action and not (Poses.THROUGH_STUN :: any)[rig.action.id] then
			rig.action = nil
		end
		rig.stanceUntil = math.max(rig.stanceUntil, t + rig.stunSeconds + 2)
	end
	rig.stunEnd = stunUntil

	local action = rig.action
	if action then
		local elapsed = t - action.t0
		local stays: number = (Poses.STAYS :: any)[action.id] or 0
		local left = action.full and rig.speed > 6 and elapsed > action.contact + action.holdTime + stays -- walks out of it
		if elapsed >= action.length or left then
			rig.action = nil
			action = nil
		end
	end

	-- upper layer
	local channel = model:GetAttribute("Channel") :: string?
	-- a move that goes on to its next stretch (grabbed, now drags): what was playing gives way to it
	if channel and rig.channel and channel ~= rig.channel and Poses.CHANNEL[channel] then
		rig.action = nil
		action = nil
	end
	rig.channel = channel
	local exit = rig.exit
	if exit and not exit.leap then
		local since = st - exit.at
		-- once he stands he may walk off; the door shuts by itself then
		if since >= seatOf(rig).EXIT or flying or stunned or knocked or action or (since > seatOf(rig).FREE and rig.speed > 6) then
			rig.exit, exit = nil, nil
		end
	end
	local top, fade, upper = "", FADE.base, nil :: Pose?
	local full = false
	if frozen then -- El Colorado's horn: locked, shivering a little; a kept blow makes it flinch
		top, fade, full = "frozen", FADE.frozen, true
		upper = frozenPose(rig, t)
	elseif model:GetAttribute("Grabbed") then -- in the hands of a variant (Grab)
		top, fade, full = "grabbed", FADE.stun, true
		local held = model:GetAttribute("GrabPose")
		upper = ClipPlayer.sample(if type(held) == "string" and ClipPlayer.exists(held) then held else "agarrado", (t + rig.seed) * FPS)
	elseif (model:GetAttribute("DownUntil") or 0) > st then
		-- put there by hands that had already laid it down: no fade, the root has just turned upright under it
		top, fade, full = "down", if model:GetAttribute("DownLaid") then 0 else FADE.down, true
		upper = lyingPose(model, st, pose)
	elseif driving then
		top, fade, full = "drive", FADE.drive, true
		upper = driverPose(rig, vel, dt, st)
	elseif lifted then
		top, fade, full = "lift", FADE.lift, true
		upper = matePose(rig, dt, st, t)
	elseif (model:GetAttribute("WrapUntil") or 0) > st then -- tied up in webs
		top, fade, full = "wrapped", FADE.stun, true
		upper = ClipPlayer.sample("web_amarrado", (t + rig.seed) * FPS)
	elseif action and (not stunned or (Poses.THROUGH_STUN :: any)[action.id]) then
		top, fade, full = `action{action.serial}`, if action.contact < 0.05 then 0.17 else math.clamp(action.contact, 0.1, 0.18), action.full
		upper = ClipPlayer.sample(action.id, RigAnimator.frameAt(action, t - action.t0))
	elseif knocked and not (rig.react and t - rig.react.at < 0.1) then
		top, fade, full = "thrown", FADE.thrown, true
		upper = ClipPlayer.sample(rig.style.thrown, (t + rig.seed) * FPS)
	elseif stunned then
		local react = rig.react
		if react and react.at >= rig.stunAt - 0.15 then -- a blow with a reaction of its own
			top, fade, full = `react{react.at}`, FADE.stun, true
			local p = ClipPlayer.sample(react.id, (t - react.at) * FPS)
			upper = if react.mirror then ClipPlayer.mirror(p) else p
		else
			top, fade = `stun{rig.stunCount}`, FADE.stun
			local id = if rig.stunSeconds >= 0.8 then rig.style.hardHit else rig.style.hit
			local rate = math.clamp(ClipPlayer.info(id).len / FPS / math.max(rig.stunSeconds, 0.1), 0.45, 1)
			local p = ClipPlayer.sample(id, (t - rig.stunAt) * FPS * rate)
			upper = if rig.stunCount % 2 == 0 then ClipPlayer.mirror(p) else p
		end
	elseif channel and Poses.CHANNEL[channel] then
		local id = Poses.CHANNEL[channel]
		top, fade, full = `channel{channel}`, FADE.channel, Poses.FULL_BODY[id] == true and channel ~= "Haul" -- there the legs run
		upper = ClipPlayer.sample(id, (t + rig.seed) * FPS)
		if channel == "Ride" then
			local p, name = pilotPose(rig, dt, st, t)
			if p then
				upper, top, fade = p, name, FADE.offer
			elseif rig.top ~= "" and rig.top ~= top then
				fade = FADE.offer
			end
		end
	elseif rig.hang and rig.hang.id then
		local h = rig.hang :: any
		top, fade, full = `hang{h.id}`, FADE.hang, true
		upper = ClipPlayer.sample(h.id, h.frame or (t + rig.seed) * FPS)
	elseif exit and not exit.leap then
		top, fade, full = "exit", FADE.exit, true
		upper = seatOf(rig).exit(math.max(st - exit.at, 0), exit.side, seatFrom(rig, exit.chassis))
	elseif rig.leapAt and not flying then
		upper = leapPose(rig, vel, t)
		if upper then
			top, fade, full = if rig.landAt then "land" else "leap", FADE.leap, true
		end
	elseif model:GetAttribute("Carrying") == true then
		top, fade = "carry", FADE.carry
		upper = ClipPlayer.sample("carregar", (t + rig.seed) * FPS)
	elseif model:GetAttribute("Blocking") == true then
		top, fade = "block", FADE.block
		upper = ClipPlayer.sample("bloquear", (t + rig.seed) * FPS)
	elseif grounded and rig.speed < 7 then
		local emote = model:GetAttribute("Emote")
		local def = if type(emote) == "string" then EmoteData.ById[emote] else nil
		if def then -- everyone reads the same clock, so everyone sees the same step
			top, fade, full = `emote{emote}`, FADE.emote, true
			upper = EmotePose.at(def.clip, st - (model:GetAttribute("EmoteAt") or st))
		end
	end
	if upper == nil and string.sub(rig.top, 1, 5) == "emote" then
		fade = FADE.unemote -- it may have to turn back to the front
	elseif upper == nil and rig.top == "exit" then
		fade = FADE.walkOff
	end
	local changedTop, changedBase = top ~= rig.top, base ~= rig.base
	local legs = if full then 1 elseif not grounded then 0 else 1 - smooth((rig.speed - 5) / 7)
	rig.legs = if changedTop then legs else towards(rig.legs, legs, dt, 12)
	if upper then
		pose = over(pose, upper, rig.legs)
	end

	-- Cross-fade: keep the difference to what is on screen and let it die out. The difference is taken
	-- once, so a limb always goes round the same way, and the new layer's own motion shows from its
	-- first frame.
	if changedTop or changedBase then
		local struck = changedTop and action ~= nil and top == `action{action.serial}`
		for _, part in ClipPlayer.PARTS do
			local shown: CFrame = (rig.out :: any)[part]
			if struck then -- a blow goes on from where the body was going, not from a frame standing still
				local past: CFrame = (rig.past :: any)[part]
				local turn, move = shown.Rotation * past.Rotation:Inverse(), shown.Position - past.Position
				local _, angle = turn:ToAxisAngle()
				if move.Magnitude < 0.8 and math.min(angle, 2 * math.pi - angle) < 0.5 then
					shown = CFrame.new(shown.Position + move) * turn * shown.Rotation
				end
			end
			rig.offset[part] = difference(shown, (pose :: any)[part])
		end
		rig.fadeAt = t
		rig.fadeTime = if changedTop then fade else (BASE_FADE :: any)[base]
		rig.top, rig.base = top, base
	end
	if rig.fadeTime > 0 and t < rig.fadeAt + rig.fadeTime then
		local left = 1 - smooth((t - rig.fadeAt + dt) / rig.fadeTime)
		local faded: any = {}
		for _, part in ClipPlayer.PARTS do
			local goal: CFrame = (pose :: any)[part]
			local d = CFrame.identity:Lerp(rig.offset[part], left)
			faded[part] = CFrame.new(goal.Position + d.Position) * d.Rotation * goal.Rotation
		end
		pose = faded
	end
	rig.past, rig.out = rig.out, pose
	pose = armOnLine(rig, pose, not frozen and not knocked and model:GetAttribute("Grabbed") == nil)
	pose = aimHead(rig, pose, channel ~= nil and Poses.HEAD_AIMS[channel] == true and not stunned and not knocked, dt)
	settleSize(rig, dt)
	show(rig, t, pose, rig.legs)

	if flying and not driving and vel.Magnitude > 34 then
		local trail = ensureTrail(rig)
		if trail then
			trail.Enabled = true
		end
	elseif rig.trail then
		rig.trail.Enabled = false
	end
end

-- The last move of a character that has one of its own (the body falls with the physics meanwhile). False: over.
beaten = function(rig: Rig, t: number): boolean
	local id = rig.style.defeat
	if id == nil then
		return false
	end
	local at = rig.deadAt
	if at == nil then
		at = t
		rig.deadAt = t
		for _, part in ClipPlayer.PARTS do
			rig.offset[part] = difference((rig.out :: any)[part], (ClipPlayer.sample(id, 0) :: any)[part])
		end
	end
	local since = t - (at :: number)
	if since > ClipPlayer.info(id).len / FPS then
		return false
	end
	local goal: any = ClipPlayer.sample(id, since * FPS)
	local left = 1 - smooth(since / 0.14)
	local p: any = {}
	for _, part in ClipPlayer.PARTS do
		local d = CFrame.identity:Lerp(rig.offset[part], left)
		p[part] = CFrame.new(goal[part].Position + d.Position) * d.Rotation * goal[part].Rotation
	end
	rig.out = p
	show(rig, t, p)
	return true
end

-- The one-shot move somebody is in and its frame now (props that go with a clip).
function RigAnimator.doing(model: Model, clock: number?): (string?, number)
	local rig = rigs[model]
	local a = rig and rig.action
	if a == nil or rig.deadAt then
		return nil, 0
	end
	return a.id, RigAnimator.frameAt(a, (clock or os.clock()) - a.t0)
end

-- Call every frame. `focus` = camera position: far rigs move at a lower rate, very far ones not at all.
-- `clock` and `server` replace the time and the server's time in edit-mode checks.
function RigAnimator.step(dt: number, focus: Vector3, clock: number?, server: number?)
	local t = clock or os.clock()
	local st = server or serverNow()
	eye = focus
	for model, rig in rigs do
		if model.Parent == nil or (rig.humanoid.Health <= 0 and not beaten(rig, t)) then
			RigAnimator.untrack(model)
			continue
		elseif rig.humanoid.Health <= 0 then
			continue
		end
		rig.deadAt = nil
		local distance = (rig.root.Position - focus).Magnitude
		if distance < 320 then
			rig.pending += dt
			if distance < 130 or rig.pending > 0.045 then
				stepRig(rig, rig.pending, t, st)
				rig.pending = 0
			end
		end
	end
end

-- One still frame of a clip on a rig (previews and edit-mode checks).
function RigAnimator.still(model: Model, id: string, frame: number, mirrored: boolean?): boolean
	if not RigAnimator.track(model) then
		return false
	end
	local p = ClipPlayer.sample(id, frame)
	write(rigs[model], if mirrored then ClipPlayer.mirror(p) else p)
	return true
end

return RigAnimator

--!strict
-- One move of the game played on a body that is nobody's: the same clips and pose functions the match uses, as a function
-- of the time, so it can be repeated, slowed down and looked at from every side. The test menu shows it in a window.
-- Everything stands on y = 0 and faces -Z. A pose made for a root at R is brought to the one still root of the rig.

local Shared = script.Parent.Parent
local AnimationData = require(Shared:WaitForChild("Config"):WaitForChild("AnimationData"))
local CarModel = require(Shared:WaitForChild("City"):WaitForChild("CarModel"))
local CarVisual = require(Shared:WaitForChild("City"):WaitForChild("CarVisual"))
local BlockVisual = require(Shared:WaitForChild("City"):WaitForChild("BlockVisual"))
local HeavyModel = require(Shared:WaitForChild("City"):WaitForChild("HeavyModel"))
local HeavyVisual = require(Shared:WaitForChild("City"):WaitForChild("HeavyVisual"))
local VehicleKit = require(Shared:WaitForChild("City"):WaitForChild("VehicleKit"))
local StreetConfig = require(Shared:WaitForChild("Config"):WaitForChild("StreetConfig"))
local ClipPlayer = require(Shared:WaitForChild("Combat"):WaitForChild("ClipPlayer"))
local DrivePose = require(Shared:WaitForChild("Combat"):WaitForChild("DrivePose"))
local EmoteData = require(Shared:WaitForChild("Config"):WaitForChild("EmoteData"))
local EmotePose = require(Shared:WaitForChild("Combat"):WaitForChild("EmotePose"))
local LiftFrames = require(Shared:WaitForChild("Combat"):WaitForChild("LiftFrames"))
local LiftPose = require(Shared:WaitForChild("Combat"):WaitForChild("LiftPose"))
local LiftConfig = require(Shared:WaitForChild("Config"):WaitForChild("LiftConfig"))
local RigPreview = require(script.Parent:WaitForChild("RigPreview"))
local Theme = require(Shared:WaitForChild("Ui"):WaitForChild("Theme"))

local AnimationStage = {}

export type Who = { palette: any, rig: string? }
-- What is on the stage at one moment. Poses are in the space of a root at y = 3 in the middle.
export type Moment = { self: ClipPlayer.Pose, mate: ClipPlayer.Pose?, car: CFrame?, carPose: CarVisual.Pose? }
-- radius, height: what the camera must show. floor: 0 = none. side: how far round the camera starts, radians, + = to the
-- left of whoever stands there. leaves: the other one runs out of the picture. heavy: it is a van, a truck or a bus.
export type Act = { seconds: number, side: number, radius: number, height: number, floor: number, car: boolean, heavy: string?, mate: boolean, leaves: boolean?, at: (t: number) -> Moment }

local FPS = 60
local REST = 0.45 -- standing before and after a one-shot, so the repeat has no jump
local IN, OUT = 0.16, 0.24
local MIN_LOOP = 3 -- a short loop goes round until this long
local GRAVITY = 196
local ROOT = CFrame.new(0, 3, 0) -- the rig's own root
local CHASSIS = CFrame.new(0, CarModel.PIVOT, 0)
local ROOF = 3.37 -- of a car, over its chassis centre
local PILOT = CFrame.new(0, -LiftFrames.road, 0) -- on the roof of a car that waits over the street
local LIFTED = PILOT * CFrame.new(0, -3 - ROOF, 0)

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- A pose in the space of `root`, brought to the rig's root.
local function from(root: CFrame, p: ClipPlayer.Pose): ClipPlayer.Pose
	local by = ROOT:Inverse() * root
	return { T = by * p.T, H = p.H, RA = p.RA, LA = p.LA, RL = by * p.RL, LL = by * p.LL }
end

local function alone(seconds: number, air: boolean?, at: (t: number) -> Moment): Act
	return { seconds = seconds, side = math.rad(24), radius = 3.6, height = 6.4, floor = if air then 0 else 2.7, car = false, mate = false, at = at }
end

local function clipAct(id: string, air: boolean?): Act
	local clip = ClipPlayer.info(id)
	local length = clip.len / FPS
	if clip.loop then
		return alone(length * math.max(1, math.ceil(MIN_LOOP / length)), air, function(t)
			return { self = ClipPlayer.sample(id, t * FPS) }
		end)
	end
	return alone(REST * 2 + length, air, function(t)
		local since = t - REST
		local w = math.min(smooth(since / IN + 1), smooth((length + OUT - since) / OUT))
		return { self = ClipPlayer.lerp(RigPreview.idle(t), ClipPlayer.sample(id, math.clamp(since, 0, length) * FPS), w) }
	end)
end

local function emoteAct(id: string): Act
	local seconds = 30
	for _, def in EmoteData.List do
		if def.clip == id then
			seconds = def.seconds
		end
	end
	return alone(seconds, false, function(t)
		return { self = EmotePose.at(id, t) }
	end)
end

local function carAct(name: string): Act
	local kind, id = name:match("^(%a+)%.(%a+)$")
	id = id or name
	local pose = DrivePose.of(kind)
	-- a big one stands so that whoever gets in is in the middle of the picture
	local spec = if kind then VehicleKit.Specs[kind] else nil
	local CHASSIS = if spec then CFrame.new(-pose.SEAT.X * 0.5 - pose.SIDE * 1.5, spec.pivotY, -pose.SEAT.Z) else CHASSIS
	local seat = CHASSIS * pose.SEAT
	local side = if id == "enterRight" then 1 else pose.SIDE
	local door = if side == 1 then "frontRight" else "frontLeft"
	local spot = CHASSIS * pose.spot(side)
	local before, sat = 0.5, 0.9
	local function act(seconds: number, at: (t: number) -> Moment): Act
		return { seconds = seconds, side = -side * math.rad(64), radius = if spec then 9.6 else 8.7, height = if spec then 9 else 6, floor = if spec then 30 else 10.4, car = true, heavy = kind, mate = false, at = at }
	end
	if id == "enter" or id == "enterRight" then
		return act(before + pose.ENTER + sat, function(t)
			local since = math.clamp(t - before, 0, pose.ENTER)
			return {
				self = from(seat, pose.enter(since, side, {})), car = CHASSIS,
				carPose = { tilt = pose.TILT, doors = { [door] = pose.doorIn(since) } },
			}
		end)
	elseif id == "steal" then
		local a = act(before + pose.STEAL + sat, function(t)
			local since = math.clamp(t - before, 0, pose.STEAL)
			local late = t - before - pose.PULLED
			local mate = pose.pulled(math.clamp(t - before, 0, pose.PULLED))
			local other = from(seat, mate)
			if late > 0 then -- runs on the way he was going
				local at = (seat * mate.T).Position
				local look = (seat * mate.T).LookVector
				local way = Vector3.new(look.X, 0, look.Z).Unit
				local flat = Vector3.new(at.X, 3, at.Z) + way * 17 * late
				other = ClipPlayer.lerp(from(CFrame.new(way * 17 * late), other), from(CFrame.lookAt(flat, flat + way), ClipPlayer.sample("correr", late * FPS)), smooth(late / 0.24))
			end
			return { self = from(seat, pose.steal(since, {})), mate = other, car = CHASSIS, carPose = { tilt = pose.TILT, doors = { [door] = pose.doorSteal(since) } } }
		end)
		a.mate, a.leaves = true, true
		a.radius += 1.3
		return a
	elseif id == "exit" then
		return act(sat + pose.EXIT + before, function(t)
			local since = math.clamp(t - sat, 0, pose.EXIT)
			local p = if t < sat then from(seat, pose.seated({})) else from(spot, pose.exit(since, side, nil))
			local still = smooth((t - sat - pose.EXIT) / 0.3)
			return {
				self = if still > 0 then ClipPlayer.lerp(p, from(spot, RigPreview.idle(t)), still) else p,
				car = CHASSIS, carPose = { tilt = pose.TILT, doors = { [door] = pose.doorOut(since) } },
			}
		end)
	elseif id == "leap" then
		local up, ahead = 24, 26 -- the car goes on; the body stays in the picture
		local flight = up * 2 / GRAVITY * 2.2 -- a little longer than real: there is no run of the street to see
		return act(sat + flight + LiftPose.LAND + 0.7, function(t)
			local since = t - sat
			if since < 0 then
				return { self = from(seat, pose.seated({})), car = CHASSIS }
			end
			local car = CHASSIS * CFrame.new(0, 0, -ahead * since * smooth(since / 0.5))
			local x = math.clamp(since / flight, 0, 1)
			local root = spot * CFrame.new(1.6 * side * x, 4 * 1.3 * x * (1 - x), 0)
			local landed = since - flight
			local p = if landed < 0 then LiftPose.air(since, side, t) else LiftPose.land(math.min(landed, LiftPose.LAND), side)
			p = pose.leap(since, side, root:ToObjectSpace(car * pose.SEAT), p)
			return {
				self = from(root, ClipPlayer.lerp(p, RigPreview.idle(t), smooth((landed - LiftPose.LAND) / 0.3))),
				car = car, carPose = { tilt = pose.TILT, spin = ahead * since / (if spec then spec.wheels.size / 2 else 1.3), doors = { [door] = pose.doorLeap(since) } },
			}
		end)
	end
	local round = 5
	return act(round, function(t)
		local w = math.sin(t / round * math.pi * 2)
		return {
			self = from(seat, pose.seated({ hand = w * 1.2, side = -w * 0.7, look = w * 0.4 })), car = CHASSIS,
			carPose = { tilt = pose.TILT, steer = w * 0.4, hand = w * 1.2, spin = t * 14, body = CFrame.Angles(0, 0, w * 0.03) },
		}
	end)
end

local function liftAct(id: string): Act
	local side, run = 1, 0.65
	local start = CFrame.new(9.5, LiftFrames.road + 3, 6) -- where the friend waits, from the pilot's root
	local function act(seconds: number, mate: boolean, at: (t: number) -> Moment): Act
		return { seconds = seconds, side = -side * math.rad(62), radius = 7.8, height = 14.4, floor = 12, car = true, mate = mate, at = at }
	end
	local function pilot(t: number, off: number?, boost: number): ClipPlayer.Pose
		return LiftPose.pilot(t, run, off, boost, side, nil, t)
	end
	local function mate(t: number, off: number?, boost: number, torso: CFrame): ClipPlayer.Pose
		return from(PILOT, LiftPose.mate(t, run, off, start, boost, side, nil, torso, t))
	end
	if id == "offer" then
		return act(3, false, function(t)
			return { self = from(PILOT, LiftPose.offer(t, side, nil, t)), car = LIFTED }
		end)
	elseif id == "board" then
		local before = 0.5
		return act(before + run + LiftPose.BOARD + 0.9, true, function(t)
			local since = t - before
			if since < 0 then
				return { self = from(PILOT, LiftPose.offer(9, side, nil, t)), mate = from(PILOT * start, RigPreview.idle(0)), car = LIFTED }
			end
			local p = pilot(since, nil, 0)
			return { self = from(PILOT, p), mate = mate(since, nil, 0, p.T), car = LIFTED }
		end)
	elseif id == "ride" then
		return act(6, true, function(t)
			local boost = smooth((t - 1.8) / 0.6) * (1 - smooth((t - 4.4) / 0.8))
			local p = pilot(60, nil, boost)
			local float = CFrame.new(0, math.sin(t / 3 * math.pi * 2) * 0.12, 0)
			local a, b = from(float * PILOT, p), LiftPose.mate(60, run, nil, start, boost, side, nil, p.T, t)
			return { self = a, mate = from(float * PILOT, b), car = float * LIFTED }
		end)
	end
	local before = 0.8
	local leap = PILOT * LiftPose.leap(side)
	local out, up = LiftConfig.LeapOut * 0.45, LiftConfig.LeapUp -- the camera stands still: they land in the picture
	local drop = leap.Y - 3
	local fall = (up + math.sqrt(up * up + 2 * GRAVITY * drop)) / GRAVITY
	return act(before + LiftPose.HOP + fall + LiftPose.LAND + 0.9, true, function(t)
		local off = t - before
		local p = pilot(60, if off > 0 and off < LiftPose.HOP then off else nil, 0)
		if off < LiftPose.HOP then
			return { self = from(PILOT, p), mate = mate(60, if off > 0 then off else nil, 0, p.T), car = LIFTED }
		end
		local s = off - LiftPose.HOP
		local wave = LiftPose.bye(math.min(s, LiftPose.BYE), side, nil, t)
		local x = math.min(s, fall)
		local root = CFrame.new(leap.Position + leap.LookVector * out * x + Vector3.new(0, up * x - GRAVITY / 2 * x * x, 0)) * leap.Rotation
		local landed = s - fall
		local q = if landed < 0 then LiftPose.air(s, side, t) else LiftPose.land(math.min(landed, LiftPose.LAND), side)
		return {
			self = from(PILOT, ClipPlayer.lerp(p, wave, smooth(s / 0.14))),
			mate = from(root, ClipPlayer.lerp(q, RigPreview.idle(t), smooth((landed - LiftPose.LAND) / 0.3))),
			car = LIFTED,
		}
	end)
end

function AnimationStage.act(move: AnimationData.Move): Act
	if move.kind == "clip" then
		return clipAct(move.id, move.air)
	elseif move.kind == "emote" then
		return emoteAct(move.id)
	elseif move.kind == "car" then
		return carAct(move.id)
	end
	return liftAct(move.id)
end

-- The camera for an act, turned by `yaw` around it.
function AnimationStage.camera(act: Act, aspect: number, yaw: number): CFrame
	local pitch = math.rad(if act.car then 14 else 9)
	return CFrame.Angles(0, act.side + yaw, 0) * RigPreview.around(act.radius, act.height, aspect, RigPreview.FOV, pitch)
end

local function floor(parent: Instance, r: number)
	for i, spec in { { r, -0.12, Theme.color.lip }, { r - 0.2, 0, Theme.color.enamelHi } } :: { { any } } do
		local p = Instance.new("Part")
		p.Name = `Floor{i}`
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(0.16, spec[1] * 2, spec[1] * 2)
		p.CFrame = CFrame.new(0, spec[2] - 0.1, 0) * CFrame.Angles(0, 0, math.pi / 2)
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = spec[3]
		p.Parent = parent
	end
end

export type Stage = { act: Act, set: (t: number) -> (), destroy: () -> () }

-- Builds what `act` needs in `parent` (a ViewportFrame). `set` shows it at a time, 0 to act.seconds.
function AnimationStage.new(parent: Instance, act: Act, who: Who, mate: Who): Stage
	local folder = Instance.new("Folder")
	folder.Name = "AnimationStage"
	if act.floor > 0 then
		floor(folder, act.floor)
	end
	local function body(w: Who): RigPreview.Posed
		local rig = RigPreview.build(w.palette, CFrame.identity, nil, false, w.rig)
		rig.Parent = folder
		return RigPreview.poser(rig, CFrame.identity)
	end
	local a = body(who)
	local b = if act.mate then body(mate) else nil
	local kind = act.heavy
	local big = if kind then BlockVisual.new(kind, HeavyModel[kind].near, true, StreetConfig.Heavy.smallest.other) else nil
	if big and kind then
		BlockVisual.paint(big, VehicleKit.paint(kind, 4))
	end
	local v = if act.car and not big then CarVisual.new("car", 4, "detail") else nil
	local pieces: { [BasePart]: { { part: BasePart, rel: CFrame } } } = {} -- welds do nothing in a ViewportFrame
	local model = if big then big.model elseif v then v.model else nil
	if model then
		for _, p in model:GetChildren() do
			local weld = p:FindFirstChildWhichIsA("Weld")
			if p:IsA("BasePart") and weld and weld.Part0 then
				local list = pieces[weld.Part0] or {}
				table.insert(list, { part = p, rel = weld.C0 })
				pieces[weld.Part0] = list
				p.Anchored = true
				weld:Destroy()
			end
		end
		model.Parent = folder
	end
	folder.Parent = parent
	local function set(t: number)
		local m = act.at(math.clamp(t, 0, act.seconds))
		a.set(m.self)
		if b and m.mate then
			b.set(m.mate)
		end
		if model and m.car then
			local parts: { BasePart }, places: { CFrame } = {}, {}
			if big and kind then
				HeavyVisual.frames(big, kind, m.car * CFrame.new(0, -VehicleKit.Specs[kind].pivotY, 0), m.carPose or {}, parts, places)
			elseif v then
				CarVisual.frames(v, m.car, m.carPose, parts, places)
			end
			for i, p in parts do
				p.CFrame = places[i]
				for _, q in pieces[p] or {} do
					q.part.CFrame = places[i] * q.rel
				end
			end
		end
	end
	set(0)
	return {
		act = act,
		set = set,
		destroy = function()
			folder:Destroy()
		end,
	}
end

return AnimationStage

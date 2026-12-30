--!strict
-- Turns the R6 clips (Clips, BrawlClips, UnbreakableClips, WebManClips and SinisterClips, exported from the pages, and ColoradoClips and VariantClips, written by hand) into joint CFrames. R6 has no elbow and no knee: the arm block reads as
-- the forearm and the leg block as the shin, because each limb turns AND slides a little out of its
-- socket. Every channel is a monotone cubic through its keys: continuous speed, never past a key.
--
-- A Pose is six CFrames at the joint pivots: Torso and the legs in the root's space (planted feet stay
-- planted whatever the torso does), Head and arms in the torso's space. ClipPlayer.c0s turns a Pose
-- into the six Motor6D C0s. Clips are baked to one Pose per frame (60 fps) on first use.

local Baked = require(script.Parent.Clips)
local BrawlClips = require(script.Parent.BrawlClips)
local ColoradoClips = require(script.Parent.ColoradoClips)
local VariantClips = require(script.Parent.VariantClips)
local UnbreakableClips = require(script.Parent.UnbreakableClips)
local WebManClips = require(script.Parent.WebManClips)
local SinisterClips = require(script.Parent.SinisterClips)

local Clips: { [string]: Baked.Clip } = table.clone(Baked)
for _, own in { BrawlClips, ColoradoClips, VariantClips, UnbreakableClips, WebManClips, SinisterClips } do
	for id, clip in own do
		Clips[id] = clip
	end
end

local ClipPlayer = {}

export type Pose = { T: CFrame, H: CFrame, RA: CFrame, LA: CFrame, RL: CFrame, LL: CFrame }
type Track = { flat: boolean, vs: { number }, ms: { number } }

ClipPlayer.PARTS = { "T", "H", "RA", "LA", "RL", "LL" }
ClipPlayer.MOTORS = {
	T = "RootJoint",
	H = "Neck",
	RA = "Right Shoulder",
	LA = "Left Shoulder",
	RL = "Right Hip",
	LL = "Left Hip",
}

local CHANNELS = { "lean", "twist", "tilt", "nod", "turn", "raise", "spread", "swing", "forward", "up", "right", "root", "ground", "hips" }
local SOCKET: { [string]: Vector3 } = { -- joint in the torso
	H = Vector3.new(0, 1, 0),
	RA = Vector3.new(1, 0.5, 0),
	LA = Vector3.new(-1, 0.5, 0),
	RL = Vector3.new(1, -1, 0),
	LL = Vector3.new(-1, -1, 0),
}
local PIVOT: { [string]: Vector3 } = { -- the same joint in the limb
	H = Vector3.new(0, -0.5, 0),
	RA = Vector3.new(-0.5, 0.5, 0),
	LA = Vector3.new(0.5, 0.5, 0),
	RL = Vector3.new(0.5, 1, 0),
	LL = Vector3.new(-0.5, 1, 0),
}
local SIDE: { [string]: number } = { RA = 1, LA = -1, RL = 1, LL = -1 }
local SWAP: { [string]: string } = { T = "T", H = "H", RA = "LA", LA = "RA", RL = "LL", LL = "RL" }
local FLOOR = -3 -- the floor in the root's space

local function channel(e: { [string]: number }, name: string): number
	local v = e[name]
	if v == nil then
		return if name == "hips" then 0.35 else 0
	end
	return v
end

local function slopes(fs: { number }, vs: { number }, loop: boolean, period: number): { number }
	local n = #fs
	local ms = table.create(n, 0)
	for i = 1, n do
		if not loop and (i == 1 or i == n) then
			continue -- one-shots start and end at rest
		end
		local a = if i == 1 then n else i - 1
		local b = if i == n then 1 else i + 1
		local h0 = fs[i] - fs[a] + (if i == 1 then period else 0)
		local h1 = fs[b] - fs[i] + (if i == n then period else 0)
		if h0 <= 0 or h1 <= 0 then
			continue
		end
		local d0, d1 = (vs[i] - vs[a]) / h0, (vs[b] - vs[i]) / h1
		if d0 * d1 > 0 then -- a turning point keeps slope 0: no overshoot
			local w1, w2 = 2 * h1 + h0, h1 + 2 * h0
			ms[i] = (w1 + w2) / (w1 / d0 + w2 / d1)
		end
	end
	return ms
end

local function hermite(s: number, h: number, v0: number, v1: number, m0: number, m1: number): number
	local s2 = s * s
	local s3 = s2 * s
	return (2 * s3 - 3 * s2 + 1) * v0 + (s3 - 2 * s2 + s) * h * m0 + (-2 * s3 + 3 * s2) * v1 + (s3 - s2) * h * m1
end

local function limbRotation(part: string, v: { [string]: number }): CFrame
	local s = SIDE[part]
	local r = math.rad
	return CFrame.Angles(0, r(v.swing * s), 0)
		* CFrame.Angles(r(v.raise), 0, 0)
		* CFrame.Angles(0, 0, r(v.spread * s))
		* CFrame.Angles(0, r(v.twist * s), 0)
end

local function bodyRotation(yaw: number, pitch: number, tilt: number): CFrame
	return CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(-math.rad(pitch), 0, 0) * CFrame.Angles(0, 0, -math.rad(tilt))
end

local function compose(e: { [string]: { [string]: number } }): Pose
	local function slide(v: { [string]: number }): CFrame
		return CFrame.new(v.right, v.up, -v.forward)
	end
	local torso = slide(e.T) * bodyRotation(e.T.twist, e.T.lean, e.T.tilt)
	local out: any = { T = torso }
	out.H = CFrame.new(SOCKET.H) * slide(e.H) * bodyRotation(e.H.turn, e.H.nod, e.H.tilt)
	for _, part in { "RA", "LA" } do
		out[part] = CFrame.new(SOCKET[part]) * slide(e[part]) * limbRotation(part, e[part])
	end
	for _, part in { "RL", "LL" } do
		local v = e[part]
		local turn = limbRotation(part, v)
		local leg = torso * CFrame.new(SOCKET[part]) * slide(v) * turn
		local rootW = math.clamp(v.root, 0, 1)
		if rootW > 0 then -- hangs from a pelvis that follows the chest only partly
			local pelvis = CFrame.new(torso.Position) * CFrame.identity:Lerp(torso.Rotation, v.hips)
			leg = leg:Lerp(slide(v) * pelvis * CFrame.new(SOCKET[part]) * turn, rootW)
		end
		local groundW = math.clamp(v.ground, 0, 1)
		if groundW > 0 then
			local sole = leg * Vector3.new(-PIVOT[part].X, -2, 0)
			leg = CFrame.new(0, (FLOOR - sole.Y) * groundW, 0) * leg
		end
		out[part] = leg
	end
	return out
end

local baked: { [string]: { Pose } } = {}

local function bake(id: string): { Pose }
	local clip = Clips[id]
	assert(clip, `clip {id} does not exist`)
	local keys = clip.keys
	local n = #keys
	if clip.loop and n > 1 and keys[n].f == clip.len then
		n -= 1 -- the last key repeats the first: the periodic curve closes the seam
	end
	local fs: { number } = {}
	for i = 1, n do
		fs[i] = keys[i].f
	end
	local tracks: { [string]: { [string]: Track } } = {}
	for _, part in ClipPlayer.PARTS do
		tracks[part] = {}
		for _, name in CHANNELS do
			local vs: { number } = {}
			local flat = true
			for i = 1, n do
				vs[i] = channel(keys[i].p[part], name)
				flat = flat and vs[i] == vs[1]
			end
			tracks[part][name] = { flat = flat, vs = vs, ms = if flat then {} else slopes(fs, vs, clip.loop, clip.len) }
		end
	end
	local function entryAt(part: string, f: number): { [string]: number }
		local i, j, s, h = 1, 1, 0, 1
		if clip.loop then
			f %= clip.len
			i = n
			while i > 1 and fs[i] > f do
				i -= 1
			end
			j = if i == n then 1 else i + 1
			h = fs[j] - fs[i] + (if j == 1 then clip.len else 0)
			s = if h > 0 then (f - fs[i]) / h else 0
		elseif f >= fs[n] then
			i, j = n, n
		elseif f > fs[1] then
			while i < n - 1 and fs[i + 1] <= f do
				i += 1
			end
			j = i + 1
			h = fs[j] - fs[i]
			s = (f - fs[i]) / h
		end
		local out = {}
		for name, tr in tracks[part] do
			out[name] = if tr.flat or i == j then tr.vs[i] else hermite(s, h, tr.vs[i], tr.vs[j], tr.ms[i], tr.ms[j])
		end
		return out
	end
	local frames: { Pose } = {}
	-- a one-shot runs a few frames more, so the parts that trail (leads < 0) land too
	local last = if clip.loop then math.ceil(clip.len) - 1 else math.ceil(clip.len) + 6
	for f = 0, last do
		local e = {}
		for _, part in ClipPlayer.PARTS do
			e[part] = entryAt(part, f + (clip.leads[part] or 0))
		end
		table.insert(frames, compose(e))
	end
	baked[id] = frames
	return frames
end

-- One pose written as key entries (degrees and studs, like Clips), for scenes that are not clips.
function ClipPlayer.pose(entries: { [string]: { [string]: number } }): Pose
	local e: { [string]: { [string]: number } } = {}
	for _, part in ClipPlayer.PARTS do
		local full = {}
		for _, name in CHANNELS do
			full[name] = channel(entries[part] or {}, name)
		end
		e[part] = full
	end
	return compose(e)
end

-- Clips that belong to one scene (the dummy of "Gráficos avançados"): taken in when it opens, so nobody else pays for them.
function ClipPlayer.learn(prefix: string, more: { [string]: any })
	for id, clip in more do
		Clips[prefix .. id] = clip
	end
end

function ClipPlayer.exists(id: string): boolean
	return Clips[id] ~= nil
end

function ClipPlayer.info(id: string): Baked.Clip
	return Clips[id]
end

function ClipPlayer.lerp(a: Pose, b: Pose, w: number): Pose
	if w <= 0 then
		return a
	elseif w >= 1 then
		return b
	end
	return {
		T = a.T:Lerp(b.T, w),
		H = a.H:Lerp(b.H, w),
		RA = a.RA:Lerp(b.RA, w),
		LA = a.LA:Lerp(b.LA, w),
		RL = a.RL:Lerp(b.RL, w),
		LL = a.LL:Lerp(b.LL, w),
	}
end

local function flip(cf: CFrame): CFrame
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	return CFrame.new(-x, y, z, r00, -r01, -r02, -r10, r11, r12, -r20, r21, r22)
end

-- Left and right swapped.
function ClipPlayer.mirror(p: Pose): Pose
	local out: any = {}
	for part, other in SWAP do
		out[part] = flip((p :: any)[other])
	end
	return out
end

-- The pose of clip `id` at frame `f` (60 fps, may be fractional). Loops wrap, one-shots clamp.
function ClipPlayer.sample(id: string, f: number): Pose
	local frames = baked[id] or bake(id)
	local n = #frames
	if Clips[id].loop then
		local len = Clips[id].len
		f %= len
		local i = math.min(math.floor(f), n - 1)
		return ClipPlayer.lerp(frames[i + 1], frames[(i + 1) % n + 1], f - i)
	end
	f = math.clamp(f, 0, n - 1)
	local i = math.floor(f)
	return if i >= n - 1 then frames[n] else ClipPlayer.lerp(frames[i + 1], frames[i + 2], f - i)
end

-- The C0 of `part`'s motor for this pose; `rest` = the rotation of the joint's own frame (rest C0).
function ClipPlayer.c0(p: Pose, part: string, rest: CFrame): CFrame
	local cf: CFrame = (p :: any)[part]
	if part == "RL" or part == "LL" then
		return p.T:Inverse() * cf * rest
	end
	return cf * rest
end

local FIST = Vector3.new(0, -1.5, 0) -- under the shoulder joint, half an arm out
local CORNERS = { Vector3.new(0.5, 0, 0.5), Vector3.new(-0.5, 0, 0.5), Vector3.new(0.5, 0, -0.5), Vector3.new(-0.5, 0, -0.5) }

-- The point of a pose that touches what is under it: below the chest, at the height of the lowest sole or hip.
local function footing(p: Pose): Vector3
	local y = math.huge
	for _, c in CORNERS do
		y = math.min(y, (p.T * Vector3.new(c.X * 2, -1, c.Z)).Y)
		for _, part in { "RL", "LL" } do
			y = math.min(y, ((p :: any)[part] * Vector3.new(c.X - PIVOT[part].X, -2, c.Z)).Y)
		end
	end
	return Vector3.new(p.T.X, y, p.T.Z)
end

-- The same pose for a body `scale` times the usual size (attribute BodyScale; its Motor6D C1s are already scaled).
-- It shrinks towards the floor under the root; `seated` (0..1) towards where the pose itself touches: a seat, a roof,
-- the ground beside a car. `grip` (studs) lets the arms slide that far, so the hands still meet what a full-size body
-- holds, `drop` studs lower than usual.
function ClipPlayer.fit(p: Pose, scale: number, seated: number?, grip: number?, drop: number?): Pose
	if scale == 1 then
		return p
	end
	local anchor = Vector3.new(0, FLOOR, 0)
	if seated and seated > 0 then
		anchor = anchor:Lerp(footing(p), seated)
	end
	local function about(cf: CFrame): CFrame
		return CFrame.new(anchor + (cf.Position - anchor) * scale) * cf.Rotation
	end
	local out: any = { T = about(p.T), RL = about(p.RL), LL = about(p.LL) }
	for _, part in { "H", "RA", "LA" } do
		local cf: CFrame = (p :: any)[part]
		local at = cf.Position * scale
		if part ~= "H" and grip and grip > 0 then
			local fist = FIST - Vector3.new(PIVOT[part].X, 0, 0)
			local goal = out.T:PointToObjectSpace(p.T * (cf * fist) - Vector3.new(0, drop or 0, 0))
			local short = goal - (CFrame.new(at) * cf.Rotation * (fist * scale))
			if short.Magnitude > grip then
				short = short.Unit * grip
			end
			at += short
		end
		out[part] = CFrame.new(at) * cf.Rotation
	end
	return out
end

-- Bakes everything a little per frame, so no fight hitches on a first punch.
function ClipPlayer.warmUp()
	for id in Clips do
		if baked[id] == nil then
			bake(id)
			task.wait()
		end
	end
end

ClipPlayer.PIVOT = PIVOT
ClipPlayer.flip = flip

return ClipPlayer

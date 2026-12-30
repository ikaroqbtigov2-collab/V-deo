--!strict
-- A body drawn like a cartoon: its pose changes 12 times a second (on twos) while the root goes on moving smoothly, and where a
-- limb crosses too far between two drawings, one drawing of 2D animation stands between them. The owner's rules: in a punch the
-- arm goes and the smear stands for it; at other times the limb multiplies on its way; in a run the limbs stay, with the smear.
--   streak:    a blow that goes out along the limb: the limb is gone for one drawing, a stack of torn strips stretched along it;
--   multiples: any other turn of a move: one or two copies of the limb that crosses the most, clothes and all, on its way;
--   sweep:     a run: the limb stays and leaves brush strokes along its arc (from behind, torn strips of where it was: ghost);
--   fringe:    the clean drawing after any of them keeps a few short teeth on the edge it left behind.
-- Flat strips in the clothes' own colours, turned to the camera, made of plain beams (no picture to load).
-- Only the look: the pose comes from RigAnimator and nothing here is read by the game's rules. The blow's contact is kept to
-- the instant: the smear comes just before it and the landed pose is drawn on it.
local Workspace = game:GetService("Workspace")

local ClipPlayer = require(script.Parent.ClipPlayer)

local FilmFrames = {}

type Pose = ClipPlayer.Pose
export type Look = {
	rate: number, -- drawings a second
	ink: Color3, -- the thin line round a smear
	arm: { Color3 }, -- from the shoulder to the fist
	leg: { Color3 }, -- from the hip to the shoe
}
type Stroke = { a: Attachment, b: Attachment, beam: Beam, curved: boolean?, color: Color3?, z: number? }
export type Film = {
	look: Look,
	root: BasePart,
	limbs: { [string]: BasePart },
	hidden: string?, -- the limb a streak stands for
	copies: { { model: Model, parts: { [string]: BasePart }, at: { [string]: CFrame } } }, -- at: in the root's space, only those on screen
	shown: Pose?, -- the last drawing
	nextAt: number,
	blow: number, -- serial of the blow being followed
	struck: boolean, -- its smear is done
	smearEnd: number?,
	fringeEnd: number?,
	restAt: number, -- when the body may smear again
	from: { [string]: CFrame }, -- limbs with a smear: where they were, in the root's space
	strokes: { Stroke },
	used: number,
	rng: Random,
}

local SMEAR = 1 / 18 -- seconds a smear stays (1/24 was too weak in the game)
local LIMBS = { "RA", "LA", "RL", "LL" }
local REACH = 1.6 -- studs the end of a limb may go between two drawings before it smears
local WILD = 7 -- more than this is somebody being put in another place, not a movement
local SHARE = 0.55 -- once one limb smears, the others that go at least this share of REACH smear with it
local REST = 0.18 -- seconds before the body smears again on its own (a blow always may)
local MOST = 250 -- strokes a body may own
local HAIR = 0.004 -- a drawing due within this is due now
local INK = 0.045 -- studs the line shows on each side
local LENGTH: { [string]: number } = { RA = 1.5, LA = 1.5, RL = 2, LL = 2 } -- from the joint to the end

function FilmFrames.new(look: Look, root: BasePart, limbs: { [string]: BasePart }, seed: number?): Film
	return {
		look = look, root = root, limbs = limbs, hidden = nil, copies = {}, shown = nil, nextAt = 0, blow = 0, struck = true, smearEnd = nil, fringeEnd = nil,
		restAt = 0, from = {}, strokes = {}, used = 0, rng = Random.new(seed or math.random(1, 1e6)),
	}
end

-- The joint of a limb in the root's space (a pose keeps the arms in the chest's space, the legs in the root's).
local function jointOf(p: Pose, limb: string): CFrame
	return if limb == "RL" or limb == "LL" then (p :: any)[limb] else p.T * (p :: any)[limb]
end

-- A point of the limb: `down` studs from the joint towards its end, `across` and `deep` from its middle line.
local function on(joint: CFrame, limb: string, down: number, across: number?, deep: number?): Vector3
	return joint * Vector3.new((across or 0) - ClipPlayer.PIVOT[limb].X, -down, deep or 0)
end

local function wipe(f: Film)
	for i = 1, f.used do
		f.strokes[i].beam.Enabled = false
	end
	f.used = 0
end

-- One flat strip from p to q (root's space), `w0` wide at p and `w1` at q; v0 and v1 are how it leaves and arrives (a curve).
local function strip(f: Film, p: Vector3, q: Vector3, w0: number, w1: number, color: Color3, z: number, v0: Vector3?, v1: Vector3?)
	if f.used >= MOST then
		return
	end
	f.used += 1
	local s = f.strokes[f.used]
	if s == nil then
		local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
		a.Name, b.Name, beam.Name = "SmearA", "SmearB", "Smear"
		beam.Attachment0, beam.Attachment1 = a, b
		beam.FaceCamera = true
		beam.LightEmission, beam.LightInfluence = 0, 0
		beam.Transparency = NumberSequence.new(0)
		beam.Enabled = false
		a.Parent, b.Parent, beam.Parent = f.root, f.root, f.root
		s = { a = a, b = b, beam = beam, curved = nil, color = nil, z = nil }
		f.strokes[f.used] = s
	end
	local go = q - p
	local d0, d1 = v0 or go, v1 or go
	if d0.Magnitude < 1e-3 or d1.Magnitude < 1e-3 then
		d0, d1 = Vector3.xAxis, Vector3.xAxis
	end
	local function facing(at: Vector3, x: Vector3): CFrame
		local right = x.Unit
		local up = if math.abs(right.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
		return CFrame.fromMatrix(at, right, (up - right * up:Dot(right)).Unit)
	end
	s.a.CFrame, s.b.CFrame = facing(p, d0), facing(q, d1)
	local beam = s.beam
	beam.CurveSize0, beam.CurveSize1 = if v0 then d0.Magnitude / 3 else 0, if v1 then d1.Magnitude / 3 else 0
	beam.Width0, beam.Width1 = w0, w1
	local curved = v0 ~= nil -- (a drawing is up to 250 strips: what is already so is not written again)
	if s.curved ~= curved then
		s.curved = curved
		beam.Segments = if curved then 8 else 1
	end
	if s.color ~= color then
		s.color = color
		beam.Color = ColorSequence.new(color)
	end
	if s.z ~= z then
		s.z = z
		beam.ZOffset = z
	end
	beam.Enabled = true
end

local function shade(x: number): number -- which of the four colours a limb has at x of its length; the last is only the trim
	return if x < 0.38 then 1 elseif x < 0.7 then 2 elseif x < 0.9 then 3 else 4
end

-- The end of a limb, strip by strip: a dark sleeve with the cuff at the tip; a shoe in three colours (all red would read as blood).
local function trim(limb: string, colors: { Color3 }, i: number): (Color3, Color3)
	if limb == "RA" or limb == "LA" then
		return colors[3], if i % 3 == 0 then colors[3] else colors[4]
	end
	local k = i % 4
	return if k == 1 then colors[4] elseif k == 3 then colors[2] else colors[3], if k == 0 then colors[4] elseif k == 2 then colors[2] else colors[3]
end

-- One torn strip in three pieces (a short ragged start, the body, a short ragged end) with its ink behind.
local function torn(f: Film, at: (number) -> Vector3, s0: number, s1: number, w: number, color: Color3, tip: Color3, z: number, inked: boolean)
	local rng = f.rng
	local a, b = math.min(rng:NextNumber(0.12, 0.5), (s1 - s0) * 0.4), math.min(rng:NextNumber(0.12, 0.55), (s1 - s0) * 0.4)
	local w0, w1 = w * rng:NextNumber(0, 0.6), w * rng:NextNumber(0, 0.55)
	if inked then
		strip(f, at(s0 - INK), at(s1 + INK), w0 + INK * 2, w1 + INK * 2, f.look.ink, -0.1)
		strip(f, at(s0 + a - INK), at(s1 - b + INK), w + INK * 2, w + INK * 2, f.look.ink, -0.1)
	end
	strip(f, at(s0), at(s0 + a), w0, w, color, z)
	strip(f, at(s0 + a), at(s1 - b), w, w, color, z)
	strip(f, at(s1 - b), at(s1), w, w1, tip, z)
end

-- A blow along the limb: strips side by side as the camera sees them, each torn at its own length, near half and far half in two
-- colours like the sleeve and the fist.
local function streak(f: Film, limb: string, goal: CFrame, eye: Vector3, colors: { Color3 })
	local rng, long = f.rng, LENGTH[limb]
	local axis = -goal.UpVector
	local side = axis:Cross(eye - on(goal, limb, long / 2))
	side = if side.Magnitude > 0.05 then side.Unit else goal.RightVector
	local start = on(goal, limb, 0)
	local count = 9
	for i = 1, count do
		local across = ((i - 0.5) / count - 0.5) * 1.2
		local w = rng:NextNumber(0.15, 0.23)
		local short = 0.6 * math.abs(across) -- the outer strips are shorter
		local back = -rng:NextNumber(0.4, 1.8) * (1 - short)
		local front = long + rng:NextNumber(-0.35, 1.15) - short
		local seam = long * rng:NextNumber(0.12, 0.6)
		local line = start + side * across
		local function at(down: number): Vector3
			return line + axis * down
		end
		local near = colors[rng:NextInteger(1, 2)]
		torn(f, at, back, seam + 0.5, w, near, near, 0.01 * (i % 3), true)
		local far, tip = trim(limb, colors, i)
		torn(f, at, seam, front, w, far, tip, 0.06 + 0.01 * (i % 3), true)
	end
end

-- The limb once more, with its clothes, at `joint`: `n` = which of the body's copies draws it.
local function copy(f: Film, n: number, limb: string, joint: CFrame)
	local c = f.copies[n]
	if c == nil then
		local model = Instance.new("Model")
		model.Name = "SmearCopy"
		local parts = {}
		for name, source in f.limbs do
			local part = source:Clone()
			part:ClearAllChildren()
			part.Anchored = true
			part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
			part.LocalTransparencyModifier = 1
			part.Parent = model
			parts[name] = part
		end
		for _, d in (f.root.Parent :: Instance):GetChildren() do -- classic clothes show on limbs beside a humanoid
			if d:IsA("Shirt") or d:IsA("Pants") or d:IsA("BodyColors") then
				d:Clone().Parent = model
			end
		end
		local humanoid = Instance.new("Humanoid")
		humanoid.EvaluateStateMachine = false
		humanoid.BreakJointsOnDeath = false
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.Parent = model
		model.Parent = Workspace.CurrentCamera
		c = { model = model, parts = parts, at = {} }
		f.copies[n] = c
	end
	c.at[limb] = joint * CFrame.new(-ClipPlayer.PIVOT[limb])
	c.parts[limb].LocalTransparencyModifier = 0
end

-- The copies go along with the root while they are on screen. Call every frame.
function FilmFrames.follow(f: Film)
	for _, c in f.copies do
		for limb, at in c.at do
			c.parts[limb].CFrame = f.root.CFrame * at
		end
	end
end

local function uncover(f: Film)
	if f.hidden then
		local model = f.root.Parent
		f.limbs[f.hidden].LocalTransparencyModifier = (if model then model:GetAttribute("_fade") else nil) or 0 -- a dodge may have started or ended
		f.hidden = nil
	end
	for _, c in f.copies do
		for limb in c.at do
			c.parts[limb].LocalTransparencyModifier = 1
		end
		table.clear(c.at)
	end
end

-- What the eye keeps of a limb that swings towards or away from it (a run from behind): torn strips along the limb at earlier
-- instants, side by side as the camera sees them, behind the limb itself.
local function ghost(f: Film, limb: string, from: CFrame, goal: CFrame, eye: Vector3, colors: { Color3 })
	local rng, long, count = f.rng, LENGTH[limb], 6
	for i = 1, count do
		local joint = from:Lerp(goal, 0.15 + 0.55 * ((i * 5) % count) / (count - 1))
		local axis = -joint.UpVector
		local side = axis:Cross(eye - on(joint, limb, long / 2))
		side = if side.Magnitude > 0.05 then side.Unit else joint.RightVector
		local line = on(joint, limb, 0) + side * ((i - 0.5) / count - 0.5) * 1.16
		local function at(down: number): Vector3
			return line + axis * down
		end
		local w = 1.16 / count * rng:NextNumber(1.1, 1.5)
		local seam = long * rng:NextNumber(0.4, 0.62)
		torn(f, at, long * rng:NextNumber(0.02, 0.2), seam + 0.35, w, colors[rng:NextInteger(1, 2)], colors[2], 0.01 * (i % 3), false)
		local far, tip = trim(limb, colors, i)
		torn(f, at, seam, long + rng:NextNumber(-0.4, 0.1), w, far, tip, 0.05 + 0.01 * (i % 3), true)
	end
end

-- A swing across: brush strokes along the path of the limb, thin where it came from, that end inside the limb.
local function sweep(f: Film, limb: string, from: CFrame, goal: CFrame, eye: Vector3, colors: { Color3 }, light: boolean?)
	local rng, long = f.rng, LENGTH[limb]
	local a, b, hub = on(from, limb, long), on(goal, limb, long), on(from:Lerp(goal, 0.5), limb, 0)
	local plane = (a - hub):Cross(b - hub)
	local look = eye - (a + b) / 2
	local flat = if plane.Magnitude > 0.05 and look.Magnitude > 0.05 then math.abs(plane.Unit:Dot(look.Unit)) else 0
	if flat < 0.42 then
		if light then
			return
		end
		ghost(f, limb, from, goal, eye, colors)
		return
	end
	local count = 8
	for i = if light then 4 else 1, count do -- light: only the outer half, with the copies
		local x = (i - 0.5) / count
		local down = long * (0.12 + 0.92 * x) + rng:NextNumber(-0.04, 0.04)
		local across, deep = ((i * 3) % count / (count - 1) - 0.5) * 0.8, rng:NextNumber(-0.2, 0.2)
		local function path(u: number): Vector3
			return on(from:Lerp(goal, u), limb, down, across, deep)
		end
		local function way(u: number): Vector3
			local c, d = math.max(u - 0.04, 0), math.min(u + 0.04, 1)
			return (path(d) - path(c)) / (d - c)
		end
		local tone = shade(x)
		local w = long * 0.98 / count * rng:NextNumber(1.2, 1.6) * (if tone == 4 then 0.55 else 1)
		local z = 0.01 * (i % 3)
		local function piece(u: number, v: number, wa: number, wb: number)
			local p, q, va, vb = path(u), path(v), way(u) * (v - u), way(v) * (v - u)
			strip(f, p, q, wa + INK * 1.4, wb + INK * 1.4, f.look.ink, -0.1, va, vb)
			strip(f, p, q, wa, wb, colors[tone], z, va, vb)
		end
		local u0 = rng:NextNumber(0, 0.16)
		local um = u0 + (1 - u0) * rng:NextNumber(0.4, 0.6)
		piece(u0, um, w * 0.14, w * 0.85)
		piece(um, 1, w * 0.85, w)
		if i % 2 == 0 then -- a loose hair beside it
			local v0 = rng:NextNumber(0.1, 0.4)
			down += w * 0.6
			piece(v0, v0 + 0.3, 0.02, w * 0.3)
		end
	end
end

-- The clean drawing after a smear: short teeth on the edge that was left behind.
local function fringe(f: Film, limb: string, from: CFrame, goal: CFrame, colors: { Color3 })
	local rng, long = f.rng, LENGTH[limb]
	local tip = on(goal, limb, long)
	local back = on(from, limb, long) - tip
	local axis = -goal.UpVector
	back -= axis * back:Dot(axis)
	if back.Magnitude < 0.5 then
		return
	end
	back = back.Unit
	for i = 1, 7 do
		local x = 0.26 + 0.11 * i
		local at = on(goal, limb, long * x) + back * 0.42
		local reach = rng:NextNumber(0.4, 1.05) * (0.5 + x * 0.5)
		strip(f, at, at + back * reach + axis * rng:NextNumber(-0.12, 0.12), rng:NextNumber(0.2, 0.32), 0, colors[shade(x)], 0.02)
	end
end

-- What this instant asks for: "hold" the drawing on screen, "draw" the next one, "strike" (the smear before a contact) or "land"
-- (the clean drawing after a smear). `blow` and `contact`: the running blow's serial and when it lands, if it is a blow.
function FilmFrames.due(f: Film, t: number, blow: number?, contact: number?): string
	local step = 1 / f.look.rate
	if blow and contact and blow ~= f.blow then
		f.blow = blow
		f.struck = contact - t < SMEAR * 0.5
		if not f.struck then -- the load is drawn one drawing before the smear
			f.nextAt = math.min(f.nextAt, math.max(t, contact - SMEAR - step))
		end
	end
	if f.fringeEnd and t >= f.fringeEnd - HAIR then
		f.fringeEnd = nil
		wipe(f)
	end
	local striking = blow ~= nil and contact ~= nil and blow == f.blow and not f.struck
	if striking and t >= (contact :: number) - SMEAR - HAIR then
		return "strike"
	elseif f.smearEnd then
		return if t >= f.smearEnd - HAIR then "land" else "hold"
	end
	return if f.shown == nil or t >= f.nextAt - HAIR then "draw" else "hold"
end

-- Makes the drawing `due` asked for and returns the pose to put on screen. `goal`: for a strike, the pose at the contact.
-- `eye`: the camera. `calm`: no smears (in a car, carried, tied up...). `inMove`: in the middle of a move, not walking or running.
function FilmFrames.draw(f: Film, due: string, t: number, pose: Pose, goal: Pose, contact: number?, eye: Vector3, calm: boolean?, inMove: boolean?): Pose
	local step = 1 / f.look.rate
	local before = f.shown
	uncover(f)
	wipe(f)
	f.fringeEnd = nil
	if due == "land" then
		f.smearEnd = nil
		f.shown = pose
		for limb, from in f.from do
			fringe(f, limb, from, jointOf(pose, limb), if limb == "RA" or limb == "LA" then f.look.arm else f.look.leg)
		end
		table.clear(f.from)
		f.fringeEnd = if f.used > 0 then t + SMEAR else nil
		f.nextAt = math.max(f.nextAt, t + step - SMEAR)
		return pose
	end
	if due == "strike" then
		f.struck = true
	end
	table.clear(f.from)
	f.smearEnd = nil
	local shown = if due == "strike" then ClipPlayer.lerp(pose, goal, 0.8) else pose
	if before and not calm and (shown.T.Position - before.T.Position).Magnitude < 2.5 then
		local near = f.root.CFrame:PointToObjectSpace(eye)
		local moves, most = {}, 0
		local lead, best = "", -math.huge -- the limb this drawing is about: in a blow the one that ends farthest ahead, else the one that crosses the most
		for _, limb in LIMBS do
			local move = on(jointOf(goal, limb), limb, LENGTH[limb]) - on(jointOf(before, limb), limb, LENGTH[limb])
			moves[limb] = move
			most = math.max(most, if move.Magnitude < WILD then move.Magnitude else 0)
			local score = if due == "strike" then -on(jointOf(goal, limb), limb, LENGTH[limb]).Z else move.Magnitude
			if move.Magnitude > REACH * SHARE and move.Magnitude < WILD and score > best then
				lead, best = limb, score
			end
		end
		local smears = most > REACH and (due == "strike" or t >= f.restAt)
		for _, limb in LIMBS do
			local move = moves[limb]
			local a, b = jointOf(before, limb), jointOf(goal, limb)
			if smears and move.Magnitude > REACH * SHARE and move.Magnitude < WILD then
				local colors = if limb == "RA" or limb == "LA" then f.look.arm else f.look.leg
				if due == "strike" and limb == lead and move.Unit:Dot(-b.UpVector) > 0.5 then
					streak(f, limb, b, near, colors)
					f.hidden = limb
					f.limbs[limb].LocalTransparencyModifier = 1
				elseif inMove then
					sweep(f, limb, a, b, near, colors, true)
					local many = limb == lead and move.Magnitude > 2.7
					if limb == lead then -- one limb at a time, the one that crosses the most: more than that is a tangle
						copy(f, 1, limb, a:Lerp(b, if many then 0.3 else 0.45))
					end
					if many then
						copy(f, 2, limb, a:Lerp(b, 0.66))
					end
				else
					sweep(f, limb, a, b, near, colors)
				end
				f.from[limb] = a
				f.restAt = t + REST
			end
		end
	end
	FilmFrames.follow(f)
	f.shown = shown
	if next(f.from) then
		f.smearEnd = if due == "strike" and contact then contact else t + SMEAR
		f.nextAt = (f.smearEnd :: number) + (if due == "strike" then step else step - SMEAR)
	else
		f.nextAt = t + step
	end
	if due == "draw" and contact and not f.struck and f.nextAt > contact - SMEAR - step * 0.4 then
		f.nextAt = contact -- the strike comes first
	end
	return shown
end

-- A hit stop: the smear gives way to the limb at once.
function FilmFrames.settle(f: Film)
	if f.smearEnd then
		uncover(f)
		wipe(f)
		f.smearEnd = nil
		table.clear(f.from)
	end
end

function FilmFrames.stop(f: Film)
	uncover(f)
	for _, c in f.copies do
		c.model:Destroy()
	end
	table.clear(f.copies)
	for _, s in f.strokes do
		s.beam:Destroy()
		s.a:Destroy()
		s.b:Destroy()
	end
	table.clear(f.strokes)
	f.used = 0
end

return FilmFrames

--!strict
--!native
--!optimize 2
-- How the cloth of a mask hangs, sways and beats. Sums only, and no animation: it is told where the head, the torso and
-- the arms are and how the air blows, and a small net of points (MaskNet: 9 x 7, the first two rows tight over the nose)
-- finds its own way. The first version, seen by the owner, is docs/animacoes/mascara.js: the same sums and numbers.
-- MaskController draws it with the mesh's bones. Lengths are studs; in the space of the head the face looks to -Z.

local MaskNet = require(script.Parent.MaskNet)

local MaskSim = {}

local COLS, ROWS = MaskNet.COLS, MaskNet.ROWS
local TIGHT = COLS * MaskNet.PINNED
local REST = MaskNet.REST
local COUNT = #REST

MaskSim.FEEL = {
	gravity = 46,
	push = 2.6, -- how much the air pushes the face of the cloth
	drag = 0.5, -- and slides along it
	follow = 0.35, -- share of the head's own movement the cloth gets for free
	calm = 2.4, -- how fast a swing dies
	bend = 0.22, -- how much a fold resists
	wave = 0.9, -- ripples that run down to the torn edge when air passes
	flap = 0.85, -- and how much the torn edge beats when the air holds the cloth against him
	lee = 0.6, -- air that comes from behind the head reaches the cloth this much
	top = 36, -- air faster than this (studs/s) pushes no harder
	shape = { 0, 0, 0.05, 0.018, 0.008, 0.004, 0.002 }, -- how much each row keeps the shape it was sewn in, per tick
}
MaskSim.STEP = 1 / 120
MaskSim.ROUNDS = 5
-- his head is a tube with the chin cut at 45 degrees; the cloth stays SKIN away from chest and hands, EDGE rounds the collar
local HEAD = { r = 0.647, low = -0.62, chin = -0.46 }
local SKIN, EDGE = 0.09, 0.1
local STEP = MaskSim.STEP
local FAR = 9 -- a head that moved more than this in one frame was put somewhere else

export type Mask = { p: { Vector3 }, old: { Vector3 }, last: { CFrame }, left: number, time: number }

-- What holds two points together: from, to, its length at rest and the share of a round each end moves.
local FROM: { number }, TO: { number }, LENGTH: { number }, KA: { number }, KB: { number } = {}, {}, {}, {}, {}
local ROPE: { number } = {} -- how far down its column a point is: the cloth is never longer
do
	local function link(a: number, b: number, k: number)
		if b > TIGHT then
			local wa = if a <= TIGHT then 0 else 1
			table.insert(FROM, a)
			table.insert(TO, b)
			table.insert(LENGTH, (REST[a] - REST[b]).Magnitude)
			table.insert(KA, k * wa / (wa + 1))
			table.insert(KB, k / (wa + 1))
		end
	end
	local bend = MaskSim.FEEL.bend
	for j = 0, ROWS - 1 do
		for i = 1, COLS do
			local n = j * COLS + i
			if i < COLS then
				link(n, n + 1, 1)
			end
			if j < ROWS - 1 then
				link(n, n + COLS, 1)
				if i < COLS then
					link(n, n + COLS + 1, 0.5)
					link(n + 1, n + COLS, 0.5)
				end
			end
			if i < COLS - 1 then
				link(n, n + 2, bend)
			end
			if j < ROWS - 2 then
				link(n, n + 2 * COLS, bend)
			end
			ROPE[n] = if n <= TIGHT then 0 else ROPE[n - COLS] + (REST[n] - REST[n - COLS]).Magnitude
		end
	end
end

function MaskSim.new(): Mask
	return { p = table.create(COUNT, Vector3.zero), old = table.create(COUNT, Vector3.zero), last = {}, left = 0, time = 0 }
end

-- Back to how it hangs at rest. `bodies`: head, torso, arms.
function MaskSim.reset(mask: Mask, bodies: { CFrame })
	for n = 1, COUNT do
		local at = bodies[1] * REST[n]
		mask.p[n], mask.old[n] = at, at
	end
	mask.last, mask.left = table.clone(bodies), 0
end

-- Each of these gives how far a point (seen from the body) has to go to be out of it, in the space of the body.
local function outOfFace(q: Vector3): Vector3?
	if q.Y < HEAD.low or q.Y > 0.6 then
		return nil
	end
	local r = math.sqrt(q.X * q.X + q.Z * q.Z)
	local wall = HEAD.r - math.max(0, HEAD.chin - q.Y)
	if r >= wall or r < 1e-6 then
		return nil
	end
	local e = math.min(wall - r, 0.2) / r
	return Vector3.new(q.X * e, 0, q.Z * e)
end

local function outOfChest(q: Vector3): Vector3?
	if math.abs(q.X) > 1 + SKIN or q.Y < -1 or q.Y > 1 + SKIN or q.Z > 0.5 or q.Z < -0.5 - SKIN then
		return nil
	end
	local front, top = q.Z + 0.5 + SKIN, 1 + SKIN - q.Y -- it lies on the chest or on the shoulders
	if front < EDGE and top < EDGE then -- round the collar, or the cloth would jump from one side of the edge to the other
		local z, y = EDGE - front, EDGE - top
		local d = math.sqrt(z * z + y * y)
		if d >= EDGE then
			return nil
		end
		return Vector3.new(0, y, -z) * ((EDGE - d) / d)
	elseif front < top + 0.3 and math.abs(q.X) < 0.7 then
		return Vector3.new(0, 0, -math.min(front, 0.2))
	end
	return Vector3.new(0, math.min(top, 0.2), 0)
end

local function outOfArm(q: Vector3): Vector3? -- a hand that passes takes the cloth with it, gently
	local x, y, z = 0.5 + SKIN - math.abs(q.X), 1 + SKIN - math.abs(q.Y), 0.5 + SKIN - math.abs(q.Z)
	if x <= 0 or y <= 0 or z <= 0 then
		return nil
	end
	local e = math.min(x, y, z, 0.035)
	if x <= y and x <= z then
		return Vector3.new(if q.X < 0 then -e else e, 0, 0)
	elseif y <= z then
		return Vector3.new(0, if q.Y < 0 then -e else e, 0)
	end
	return Vector3.new(0, 0, if q.Z < 0 then -e else e)
end

local function tick(mask: Mask, bodies: { CFrame }, blow: Vector3)
	local feel = MaskSim.FEEL
	local p, old = mask.p, mask.old
	local head, torso = bodies[1], bodies[2]
	mask.time += STEP
	local time = mask.time
	local keep, sq = math.exp(-feel.calm * STEP), STEP * STEP
	local fall = Vector3.new(0, -feel.gravity * sq, 0)
	local push, drag, wave, flap, lee, top, shape = feel.push, feel.drag, feel.wave, feel.flap, feel.lee, feel.top, feel.shape
	local behind, up = head.ZVector, head.YVector
	for j = MaskNet.PINNED, ROWS - 1 do
		local row = (j - 1) / (ROWS - 2)
		local kept = shape[j + 1]
		for i = 1, COLS do
			local n = j * COLS + i
			local at = p[n]
			local across = p[if i < COLS then n + 1 else n] - p[if i > 1 then n - 1 else n]
			local down = p[if j < ROWS - 1 then n + COLS else n] - p[n - COLS]
			local out = across:Cross(down)
			local size = out.Magnitude
			out = if size > 1e-6 then out / size else Vector3.zero
			local v = (at - old[n]) * keep
			local air = blow - v / STEP
			local back = -air:Dot(behind) -- the head stands between the cloth and what blows from behind
			if back > 0 then
				air += behind * (back * (1 - lee))
			end
			local speed = air.Magnitude
			if speed > top then
				air *= top / speed
				speed = top
			end
			local side = air:Dot(out)
			local ripple = (wave * speed * row + flap * push * math.abs(side) * row * row)
				* (math.sin(row * 5.5 - time * (5 + speed * 0.3) + (i - 1) * 0.8) + 0.45 * math.sin(row * 3 - time * (8.3 + speed * 0.41) - (i - 1) * 1.7))
			old[n] = at
			at += v + fall + out * ((push * side * (1 + math.abs(side) / 34) + ripple) * sq) + air * (drag * sq)
			p[n] = at + (head * REST[n] - at) * kept
		end
	end
	for n = 1, TIGHT do
		old[n] = p[n]
		p[n] = head * REST[n]
	end
	for _ = 1, MaskSim.ROUNDS do
		for c, a in FROM do
			local b = TO[c]
			local pa, pb = p[a], p[b]
			local gap = pb - pa
			local d = gap.Magnitude
			local e = (d - LENGTH[c]) / (d + 1e-9)
			p[a] = pa + gap * (e * KA[c])
			p[b] = pb - gap * (e * KB[c])
		end
		for n = TIGHT + 1, COUNT do
			local at, o = p[n], old[n]
			if n > COLS * 4 then -- not by the jaw: there it has no room between the two
				for k = 3, #bodies do
					local go = outOfArm(bodies[k]:PointToObjectSpace(at))
					if go then
						at += bodies[k]:VectorToWorldSpace(go)
						o += (at - o) * 0.1 -- what it slid along the body is partly lost
					end
				end
			end
			local go = outOfChest(torso:PointToObjectSpace(at))
			if go then
				at += torso:VectorToWorldSpace(go)
				o += (at - o) * 0.2
			end
			go = outOfFace(head:PointToObjectSpace(at))
			if go then
				at += head:VectorToWorldSpace(go)
				o += (at - o) * 0.25
			end
			old[n] = o
			-- it may lift till it stands out in front, but it never covers his eyes; and it never gets longer
			local pin = p[TIGHT - COLS + 1 + (n - 1) % COLS]
			local r = at - pin
			local over = r:Dot(up) + ROPE[n] * 0.12
			if over > 0 then
				r -= up * over
			end
			local long = r.Magnitude
			p[n] = pin + (if long > ROPE[n] then r * (ROPE[n] / long) else r)
		end
	end
end

local now: { CFrame } = {}
-- Moves the cloth on. `bodies` = where the head, the torso and the arms are now, `air` = the wind there.
function MaskSim.step(mask: Mask, dt: number, bodies: { CFrame }, air: Vector3)
	local last = mask.last
	if #last ~= #bodies or (bodies[1].Position - last[1].Position).Magnitude > FAR then -- born, or put somewhere else
		MaskSim.reset(mask, bodies)
		return
	end
	mask.left = math.min(mask.left + dt, 1 / 20)
	local ticks = math.floor(mask.left / STEP + 1e-6)
	if ticks == 0 then
		return
	end
	mask.left -= ticks * STEP
	local carried = (bodies[1].Position - last[1].Position) * MaskSim.FEEL.follow
	local p, old = mask.p, mask.old
	for n = TIGHT + 1, COUNT do
		p[n] += carried
		old[n] += carried
	end
	table.clear(now)
	for k = 1, ticks do
		-- all of them on the way at the same time: a chest that is ahead of the head would kick the cloth every frame
		for b, cf in bodies do
			now[b] = last[b]:Lerp(cf, k / ticks)
		end
		tick(mask, now, air)
	end
	for b, cf in bodies do
		last[b] = cf
	end
end

-- How the net is turned at a point (across, down).
local function facing(p: { Vector3 }, n: number): CFrame
	local i, j = (n - 1) % COLS + 1, (n - 1) // COLS
	local across = p[if i < COLS then n + 1 else n] - p[if i > 1 then n - 1 else n]
	local down = p[if j < ROWS - 1 then n + COLS else n] - p[n - COLS]
	local up = -down.Unit
	local x = (across - up * across:Dot(up)).Unit
	return CFrame.fromMatrix(p[n], x, up, x:Cross(up))
end

local HOME: { CFrame } = {} -- bone at rest <- how the net is turned there
for n = TIGHT + 1, COUNT do
	HOME[n] = facing(REST, n):Inverse() * CFrame.new(REST[n])
end

-- Where each bone goes, as Bone.Transform (from its own rest, in the space of the head). Fills `into`, from the first
-- point that is not tight.
function MaskSim.pose(mask: Mask, into: { CFrame })
	local head = mask.last[1]
	if head == nil then
		return
	end
	local home = head:Inverse()
	for n = TIGHT + 1, COUNT do
		into[n - TIGHT] = CFrame.new(-REST[n]) * home * facing(mask.p, n) * HOME[n]
	end
end

return MaskSim

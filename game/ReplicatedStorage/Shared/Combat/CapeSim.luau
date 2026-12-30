--!strict
--!native
--!optimize 2
-- How a cape hangs, sways and flies. Sums only, and no animation: it is told where the torso is, how it moved and how
-- the air blows, and a small net of points (CapeNet: 5 x 7, the first two rows sewn under the cowl) finds its own way.
-- Each shape of cape has its net (CapeNet = the Magnet's mantle, SinisterNet); a net is worked out once (CapeSim.cloth).
-- The first version, approved by the owner, is docs/animacoes/capa.js. CapeController draws it with the mesh's bones.
-- Lengths are studs; in the space of a torso the back is +Z.

local CapeNet = require(script.Parent.CapeNet)

local CapeSim = {}

export type Net = { COLS: number, ROWS: number, PINNED: number, SKIN: number?, CENTRE: Vector3, REST: { Vector3 } }

CapeSim.FEEL = {
	gravity = 40, -- heavy cloth: it falls soon and never floats
	push = 1.15, -- how much the air pushes the face of the cloth
	drag = 0.35, -- and slides along it
	follow = 0.3, -- share of the body's own movement the cloth gets for free (less whip on a dash)
	calm = 1.5, -- how fast a swing dies
	bend = 0.3, -- how much a fold resists
	wave = 0.42, -- ripples that run down to the hem when air passes
	fine = 0.7, -- the same with "Capas: Detalhada"
	top = 60, -- air faster than this (studs/s) pushes no harder
}
CapeSim.STEP = 1 / 60
CapeSim.ROUNDS = 4 -- the body is only felt in every other one
local SKIN = 0.2 -- the cloth stays this far from the body: the folds need room
local STEP = CapeSim.STEP

export type Block = { cf: CFrame, half: Vector3 }
-- A net worked out. What holds two points together: from, to, its length at rest and the share of a round each end moves.
-- rope = how far down its column a point is: the cloth is never longer; home = bone at rest <- how the net is turned there.
export type Cloth = {
	net: Net, sewn: number, count: number, skin: number,
	from: { number }, to: { number }, length: { number }, ka: { number }, kb: { number }, rope: { number }, home: { CFrame },
}
export type Cape = { cloth: Cloth, p: { Vector3 }, old: { Vector3 }, last: CFrame?, was: { CFrame }, left: number, time: number }

-- How the net is turned at a point (across, down).
local function facing(net: Net, p: { Vector3 }, n: number, i: number, j: number): CFrame
	local COLS = net.COLS
	local across = p[if i < COLS then n + 1 else n] - p[if i > 1 then n - 1 else n]
	local down = p[if j < net.ROWS - 1 then n + COLS else n] - p[n - COLS]
	local up = -down.Unit
	local x = (across - up * across:Dot(up)).Unit
	return CFrame.fromMatrix(p[n], x, up, x:Cross(up))
end

local cloths: { [Net]: Cloth } = {}
function CapeSim.cloth(net: Net): Cloth
	if cloths[net] then
		return cloths[net]
	end
	local COLS, ROWS, REST = net.COLS, net.ROWS, net.REST
	local SEWN = COLS * net.PINNED
	local c: Cloth = { net = net, sewn = SEWN, count = #REST, skin = net.SKIN or SKIN, from = {}, to = {}, length = {}, ka = {}, kb = {}, rope = {}, home = {} }
	local function link(a: number, b: number, k: number)
		local wa, wb = if a <= SEWN then 0 else 1, if b <= SEWN then 0 else 1
		if wa + wb > 0 then
			table.insert(c.from, a)
			table.insert(c.to, b)
			table.insert(c.length, (REST[a] - REST[b]).Magnitude)
			table.insert(c.ka, k * wa / (wa + wb))
			table.insert(c.kb, k * wb / (wa + wb))
		end
	end
	local bend = CapeSim.FEEL.bend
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
			c.rope[n] = if n <= SEWN then 0 else c.rope[n - COLS] + (REST[n] - REST[n - COLS]).Magnitude
			if n > SEWN then
				c.home[n] = facing(net, REST, n, i, j):Inverse() * CFrame.new(REST[n])
			end
		end
	end
	cloths[net] = c
	return c
end

-- The wind at a place: a steady part, and gusts that travel with it. `toward` = the way it blows, radians about Y (0 = +Z).
function CapeSim.wind(t: number, at: Vector3, toward: number, force: number): Vector3
	local dx, dz = math.sin(toward), math.cos(toward)
	local along = (at.X * dx + at.Z * dz) / 22
	local p = t * 0.9 - along
	local gust = 0.5 + 0.5 * math.sin(p) * math.sin(p * 0.43 + 1.3) + 0.22 * math.sin(p * 2.7 + 0.6)
	local side = 0.3 * math.sin(t * 0.61 - along * 0.7) + 0.12 * math.sin(t * 1.9 + along)
	local f = force * (0.45 + 0.75 * math.max(gust, 0))
	return Vector3.new((dx + dz * side) * f, f * 0.1 * math.sin(t * 1.3 - along * 1.6), (dz - dx * side) * f)
end

-- `net`: which shape (nil = the Magnet's mantle).
function CapeSim.new(net: Net?): Cape
	local cloth = CapeSim.cloth(net or CapeNet)
	return { cloth = cloth, p = table.create(cloth.count, Vector3.zero), old = table.create(cloth.count, Vector3.zero), last = nil, was = {}, left = 0, time = 0 }
end

-- Back to how it hangs at rest.
function CapeSim.reset(cape: Cape, torso: CFrame)
	for n, rest in cape.cloth.net.REST do
		local at = torso * rest
		cape.p[n], cape.old[n] = at, at
	end
	cape.last, cape.left = torso, 0
	table.clear(cape.was)
end

-- A block, ready for the question "how far along `back` until I am out?" (e = the face on that side, i = 1 / speed).
type Wall = { at: Vector3, x: Vector3, y: Vector3, z: Vector3, hx: number, hy: number, hz: number, ex: number, ey: number, ez: number, ix: number, iy: number, iz: number }
local function wall(block: Block, back: Vector3, skin: number): Wall
	local cf, half = block.cf, block.half
	local x, y, z = cf.XVector, cf.YVector, cf.ZVector
	local dx, dy, dz = back:Dot(x), back:Dot(y), back:Dot(z)
	local hx, hy, hz = half.X + skin, half.Y + skin, half.Z + skin
	local function inverse(d: number): number
		return if math.abs(d) > 1e-3 then 1 / d else 1e3
	end
	local ix, iy, iz = inverse(dx), inverse(dy), inverse(dz)
	return {
		at = cf.Position, x = x, y = y, z = z, hx = hx, hy = hy, hz = hz, ix = ix, iy = iy, iz = iz,
		ex = if ix > 0 then hx else -hx, ey = if iy > 0 then hy else -hy, ez = if iz > 0 then hz else -hz,
	}
end

local function tick(cape: Cape, torso: CFrame, blocks: { Block }, blow: Vector3, floor: number, ripples: number?)
	local feel = CapeSim.FEEL
	local p, old = cape.p, cape.old
	local cloth = cape.cloth
	local COLS, ROWS, REST = cloth.net.COLS, cloth.net.ROWS, cloth.net.REST
	local SEWN, COUNT, PINNED = cloth.sewn, cloth.count, cloth.net.PINNED
	local FROM, TO, LENGTH, KA, KB, ROPE = cloth.from, cloth.to, cloth.length, cloth.ka, cloth.kb, cloth.rope
	cape.time += STEP
	local time = cape.time
	local keep, sq = math.exp(-feel.calm * STEP), STEP * STEP
	local fall = Vector3.new(0, -feel.gravity * sq, 0)
	local push, drag, wave, top = feel.push, feel.drag, ripples or feel.wave, feel.top
	for j = PINNED, ROWS - 1 do
		local row = j / (ROWS - 1)
		for i = 1, COLS do
			local n = j * COLS + i
			local at = p[n]
			-- which way the cloth faces here
			local across = p[if i < COLS then n + 1 else n] - p[if i > 1 then n - 1 else n]
			local down = p[if j < ROWS - 1 then n + COLS else n] - p[n - COLS]
			local out = across:Cross(down)
			local size = out.Magnitude
			out = if size > 1e-6 then out / size else Vector3.zero
			local v = (at - old[n]) * keep
			local air = blow - v / STEP
			local speed = air.Magnitude
			if speed > top then
				air *= top / speed
				speed = top
			end
			local face = air:Dot(out)
			local ripple = wave * speed * row * math.sin(row * 6.5 - time * (3.2 + speed * 0.16) + i * 0.75)
			old[n] = at
			p[n] = at + v + fall + out * ((push * face * (1 + math.abs(face) / 34) + ripple) * sq) + air * (drag * sq)
		end
	end
	for n = 1, SEWN do
		old[n] = p[n]
		p[n] = torso * REST[n]
	end
	local back, up = torso.ZVector, torso.YVector
	local walls = table.create(#blocks) :: { Wall }
	for k, block in blocks do
		walls[k] = wall(block, back, cloth.skin)
	end
	for round = 1, CapeSim.ROUNDS do
		for c, a in FROM do
			local b = TO[c]
			local pa, pb = p[a], p[b]
			local gap = pb - pa
			local d = gap.Magnitude
			local e = (d - LENGTH[c]) / (d + 1e-9)
			p[a] = pa + gap * (e * KA[c])
			p[b] = pb - gap * (e * KB[c])
		end
		if round % 2 == 1 then
			continue
		end
		for n = SEWN + 1, COUNT do
			local at = p[n]
			-- out of the body, towards its back
			for _, w in walls do
				local r = at - w.at
				local qz = r:Dot(w.z)
				if qz < w.hz and qz > -w.hz then
					local qx = r:Dot(w.x)
					if qx < w.hx and qx > -w.hx then
						local qy = r:Dot(w.y)
						if qy < w.hy and qy > -w.hy then
							local move = math.min(0.9, (w.ex - qx) * w.ix, (w.ey - qy) * w.iy, (w.ez - qz) * w.iz)
							at += back * move
							old[n] += (at - old[n]) * 0.2 -- cloth on the body drags instead of sliding
						end
					end
				end
			end
			-- it stays behind the back and never turns over the head
			local pin = p[SEWN - COLS + 1 + (n - 1) % COLS]
			local r = at - pin
			local high = r:Dot(up) - r.Magnitude * 0.3
			if high > 0 then
				at -= up * high
			end
			local front = -0.3 - r:Dot(back)
			if front > 0 then
				at += back * front
			end
			r = at - pin
			local long = r.Magnitude
			if long > ROPE[n] then
				at = pin + r * (ROPE[n] / long)
			end
			if at.Y < floor then
				at = Vector3.new(at.X, floor, at.Z)
				local o = old[n]
				old[n] = Vector3.new(o.X + (at.X - o.X) * 0.3, o.Y, o.Z + (at.Z - o.Z) * 0.3)
			end
			p[n] = at
		end
	end
end

local moving: { Block } = {}
-- Moves the cape on. `torso` where it is now, `blocks` what the cloth must not cross, `air` the wind at the body,
-- `floor` the height of the ground, `ripples` instead of FEEL.wave.
function CapeSim.step(cape: Cape, dt: number, torso: CFrame, blocks: { Block }, air: Vector3, floor: number, ripples: number?)
	local last = cape.last
	if last == nil or (torso.Position - last.Position).Magnitude > 25 then -- born, or put somewhere else
		CapeSim.reset(cape, torso)
		return
	end
	cape.left = math.min(cape.left + dt, 1 / 20)
	local ticks = math.floor(cape.left / STEP + 1e-6)
	if ticks == 0 then
		return
	end
	cape.left -= ticks * STEP
	local carried = (torso.Position - last.Position) * (CapeSim.FEEL.follow / ticks)
	local p, old = cape.p, cape.old
	local was = cape.was -- where the blocks were at the last step
	table.clear(moving)
	for k = 1, ticks do
		-- the blocks are on the way together with the torso: ahead of it, they would kick the cloth every frame
		for b, block in blocks do
			moving[b] = { cf = if was[b] then was[b]:Lerp(block.cf, k / ticks) else block.cf, half = block.half }
		end
		for n = cape.cloth.sewn + 1, cape.cloth.count do
			p[n] += carried
			old[n] += carried
		end
		tick(cape, last:Lerp(torso, k / ticks), moving, air, floor, ripples)
	end
	for b, block in blocks do
		was[b] = block.cf
	end
	cape.last = torso
end

-- Where each bone goes, as Bone.Transform (from its own rest, in the space of the torso). Fills `into`, from the first
-- point that is not sewn. `folds`: the small folds of "Capas: Detalhada", which only show and never move the net.
-- `stiff` (0..1): how much of it is the hard cape of "Simples".
function CapeSim.pose(cape: Cape, into: { CFrame }, folds: boolean?, stiff: number?)
	local last = cape.last
	if last == nil then
		return
	end
	local p = cape.p
	local cloth = cape.cloth
	local net, HOME = cloth.net, cloth.home
	local COLS, ROWS, REST, SEWN, COUNT = net.COLS, net.ROWS, net.REST, cloth.sewn, cloth.count
	local hard = stiff or 0
	if folds or hard > 0 then
		local back, t = last.ZVector, cape.time
		p = table.create(COUNT, Vector3.zero)
		for n = 1, COUNT do
			local i, j = (n - 1) % COLS, (n - 1) // COLS
			local row = math.max(0, j - 1) / (ROWS - 2)
			local fold = if folds then row * (0.15 * math.sin(t * 7.5 - j * 1.9 + i * 2.4) + 0.08 * math.sin(t * 12.3 + j * 2.7 - i * 1.6)) else 0
			p[n] = cape.p[n]:Lerp(last * REST[n], hard) + back * (fold * (1 - hard))
		end
	end
	for n = SEWN + 1, COUNT do
		local rest = REST[n]
		local now = last:ToObjectSpace(facing(net, p, n, (n - 1) % COLS + 1, (n - 1) // COLS) * HOME[n])
		into[n - SEWN] = CFrame.new(-rest) * now
	end
end

return CapeSim

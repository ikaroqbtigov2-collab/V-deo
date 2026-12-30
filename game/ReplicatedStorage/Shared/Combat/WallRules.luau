--!strict
-- Climbing as pure sums: he sticks to a wall he pushes against and goes wherever the stick says, corners and edges too.
-- No Instances: WebController brings the rays and moves the own body with what comes out, WebLine (server) reads WALL, the
-- tests climb with a body of their own. Studs and seconds; the body is a point at the middle of the chest.

local WallRules = {}

WallRules.WALL = {
	gap = 1.55, -- from the wall to the middle of his chest (the clips are made for this)
	reach = 3.3, -- he takes hold from this far
	slope = 0.35, -- a face that leans more than this is no wall
	tall = 2.3, -- and it must go on this far over his chest: a car or a wall to vault is not climbed
	thin = 0.7, -- half as wide as this: a pole is not either
	speed = 21, start = 11, -- studs/s, and how fast he gets there
	carry = 52, ease = 2.6, -- speed along the wall he may bring with him (a swing into a wall runs up it), and how it dies out
	out = 3, -- what sticks out of the wall this far is climbed over; more (a marquee) is gone round in one leap
	leap = 13, -- up to this far out
	edge = 1.9, -- studs ahead of the chest he looks for the end of the wall
	turn = 10, -- 1/s his head goes to where he is going
	jump = { out = 36, up = 40, along = 0.6 },
	drop = 9, -- letting go
	again = 0.4, -- s before he takes hold again
	stride = 7.4, -- studs one round of the climbing clip is worth
	check = 0.3, -- the server looks this often whether there is a wall
}

export type Hit = { at: Vector3, normal: Vector3, far: number }
export type Ray = (from: Vector3, dir: Vector3, far: number) -> Hit?
export type Bend = { from: Vector3, mid: Vector3, to: Vector3, n: Vector3, age: number, long: number, over: boolean, leap: boolean }
export type Wall = {
	n: Vector3, -- out of the wall, level
	v: Vector3, -- along it
	head: number, -- where his head points, radians from straight up towards his right hand
	walked: number, -- studs, for the clip
	sign: number?, -- is "forward" up? Settled when the stick is pushed, so turning the camera does not turn him round
	bend: Bend?, -- round a corner or over the edge: a short way of its own
}

local W = WallRules.WALL
local UP = Vector3.yAxis

-- His right hand, facing the wall.
local function across(n: Vector3): Vector3
	return UP:Cross(n).Unit
end

local function flatten(n: Vector3): Vector3
	return (n * Vector3.new(1, 0, 1)).Unit
end

local function face(hit: Hit?): boolean
	return hit ~= nil and math.abs(hit.normal.Y) < W.slope
end

-- Pushing against a wall from close by: takes hold. v = the speed he comes with. nil: nothing to hold.
function WallRules.meet(ray: Ray, p: Vector3, v: Vector3, move: Vector3): Wall?
	local flat = move * Vector3.new(1, 0, 1)
	if flat.Magnitude < 0.3 then
		return nil
	end
	local dir = flat.Unit
	local hit = ray(p, dir, W.reach + math.max(v:Dot(dir), 0) * 0.03)
	if hit == nil or not face(hit) then
		return nil
	end
	local n = flatten(hit.normal)
	if dir:Dot(n) > -0.55 then
		return nil
	end
	local far = hit.far + 3
	local side = across(n) * W.thin
	if not face(ray(p + UP * W.tall, -n, far)) or not face(ray(p + side, -n, far)) or not face(ray(p - side, -n, far)) then
		return nil
	end
	local along = v - n * v:Dot(n)
	-- what he had going into the wall turns up it, as far as he was going up or flying at all
	along += UP * math.max(-v:Dot(n), 0) * (if v.Y > -20 then 0.5 else 0)
	along = Vector3.new(along.X, math.max(along.Y, -18), along.Z)
	if along.Magnitude > W.carry then
		along = along.Unit * W.carry
	end
	return { n = n, v = along, head = 0, walked = 0, sign = 1, bend = nil }
end

-- The stick (world, level) as a way on the wall: X to his right, Y up.
function WallRules.want(w: Wall, move: Vector3, look: Vector3): Vector2
	local flat = Vector3.new(move.X, 0, move.Z)
	if flat.Magnitude < 0.12 then
		w.sign = nil
		return Vector2.zero
	end
	local sign = w.sign or (if look:Dot(w.n) > 0.35 then -1 else 1)
	w.sign = sign
	local out = Vector2.new(flat:Dot(across(w.n)), -flat:Dot(w.n) * sign)
	return if out.Magnitude > 1 then out.Unit else out
end

-- What he would stand on beyond the edge at the top of this wall: where his feet go, and the height of the edge.
local function top(ray: Ray, p: Vector3, n: Vector3, near: number): (Vector3?, number)
	local rim, stand = -math.huge, nil
	for _, deep in { 0.3, 0.7, 1.5, 2.6 } do
		local hit = ray(p + UP * 6.5 - n * (near + deep), -UP, 13)
		if hit and hit.normal.Y > 0.7 then
			if hit.at.Y > p.Y - 3 then
				rim = math.max(rim, hit.at.Y)
			end
			-- further in is better, unless the roof lies far below its edge
			if rim > -math.huge and rim - hit.at.Y < 5 and ray(hit.at + UP * 0.2, UP, 5.2) == nil then
				stand = hit.at
			end
		end
	end
	if stand == nil or ray(p, UP, rim + 3.4 - p.Y) then
		return nil, 0 -- a window, or something hangs over it
	end
	return stand, rim
end

local function bend(w: Wall, from: Vector3, middle: Vector3, to: Vector3, n: Vector3, speed: number, over: boolean, leap: boolean)
	local long = math.clamp(((middle - from).Magnitude + (to - middle).Magnitude) / speed, 0.18, 0.75)
	-- through the middle, not only towards it
	w.bend = { from = from, mid = middle * 2 - (from + to) / 2, to = to, n = n, age = 0, long = long, over = over, leap = leap }
end

-- Something is in the way (`dir`: up, down or along): the next hold beyond it, out and round.
local function past(w: Wall, ray: Ray, p: Vector3, dir: Vector3): boolean
	local n = w.n
	for out = 0, W.leap do
		local a = p + n * out
		if out > 0 and ray(a - n, n, 2) then
			return false -- another wall behind him
		end
		if ray(a, dir, 4.4) == nil then
			for _, high in { 3.2, 5, 7, 9 } do
				if ray(a, dir, high + 1.4) then
					break
				end
				local q = a + dir * high
				local hit = ray(q, -n, out + 5)
				if hit and face(hit) and hit.normal:Dot(n) > 0.7 and hit.far > math.min(out, 1) then
					bend(w, p, p + n * (out + 0.6) + dir * high * 0.5, hit.at + n * W.gap, flatten(hit.normal), 36, false, true)
					return true
				end
			end
		end
	end
	return false
end

-- One frame. Returns the speed of the body, and what became of him: nil he climbs on | "top" he stands up there | "street" his
-- feet are on something | "lost" there is no wall any more.
function WallRules.step(w: Wall, ray: Ray, p: Vector3, want: Vector2, dt: number): (Vector3, string?)
	local b = w.bend
	if b then
		b.age += dt
		local u = math.min(b.age / b.long, 1)
		local goal = b.from:Lerp(b.mid, u):Lerp(b.mid:Lerp(b.to, u), u)
		if b.age >= b.long + 0.02 then
			w.bend = nil
			w.n = b.n
			if b.over then
				return Vector3.zero, "top"
			end
		end
		local v = (goal - p) / math.max(dt, 1 / 240)
		return if v.Magnitude > 90 then v.Unit * 90 else v, nil
	end
	local n = w.n
	local right = across(n)
	local pushed = want.Magnitude > 0.05
	local goal = (right * want.X + UP * want.Y) * W.speed
	w.v = w.v - n * w.v:Dot(n)
	local fast = w.v.Magnitude > W.speed * 1.15 and (not pushed or w.v:Dot(goal) > 0)
	w.v = w.v:Lerp(goal, 1 - math.exp(-dt * (if fast and pushed then W.ease else W.start)))
	local dir = if pushed then goal.Unit elseif w.v.Magnitude > 2 then w.v.Unit else Vector3.zero

	-- how near the wall is, here and a little ahead: whatever sticks out pushes him out in time
	local long = W.out + W.gap + 2.6
	local function feel(off: Vector3): Hit?
		local hit = ray(p + off + n * W.out, -n, long)
		return if hit and face(hit) and hit.normal:Dot(n) > 0.5 then hit else nil
	end
	-- is there more of it that way, maybe after a gap?
	local function more(way: Vector3, from: number): boolean
		for far = from, from + 3.6, 0.9 do
			if feel(way * far) then
				return true
			end
		end
		return false
	end
	local here, ahead, behind = feel(Vector3.zero), feel(dir * W.edge), feel(dir * -1.4)
	local near = math.huge
	for _, h in { here or false, ahead or false, behind or false } do
		near = if h then math.min(near, h.far - W.out) else near
	end
	if near == math.huge then
		if not (more(UP, 0.9) or more(-UP, 0.9) or more(right, 0.9) or more(-right, 0.9)) then
			return w.v, "lost"
		end
		near = W.gap
	end

	local along = dir - UP * dir.Y
	if along.Magnitude > 0.08 then
		local out = along.Unit
		local wall = ray(p, out, W.gap + 0.5)
		if wall and face(wall) and wall.normal:Dot(out) < -0.5 then
			if along.Magnitude > 0.5 then -- a corner that closes: on to the other wall
				w.n = flatten(wall.normal)
				w.v = UP * w.v.Y
				return w.v, nil
			end
			w.v -= out * math.max(w.v:Dot(out), 0)
		elseif not more(out, 0.9) then -- a corner that opens: round it, if he means it
			local turned = false
			if along.Magnitude > 0.5 then
				for _, deep in { 0.4, 1, 2.2 } do
					local other = ray(p + out * 3.4 - n * (near + deep), -out, 4.6)
					if other and face(other) and other.normal:Dot(out) > 0.5 then
						local m = flatten(other.normal)
						local to = other.at + m * W.gap
						if ray(p, out, (to - p):Dot(out) + 0.8) == nil then
							bend(w, p, (p + to) / 2 + (out + n) * 0.35, to, m, 24, false, false)
							w.n = m
							w.v = across(m) * w.v:Dot(right) + UP * w.v.Y
							turned = true
						end
						break
					end
				end
			end
			if turned then
				return w.v, nil
			end
			w.v -= out * math.max(w.v:Dot(out), 0) -- nothing to hold there
		end
	end

	if math.abs(dir.Y) > 0.05 then
		local means = math.abs(dir.Y) > 0.4 -- only drifting that way: he stops at the edge
		local way = UP * math.sign(dir.Y)
		local block = ray(p, way, 2.7)
		if means and way.Y > 0 and ahead == nil and not feel(way * W.edge) then
			local at, rim = top(ray, p, n, near)
			if at then
				local up = math.max(rim, at.Y) + 3.4
				bend(w, p, Vector3.new(p.X, up, p.Z) - n * 0.3, at + UP * 3.05, n, 26, true, false)
				return w.v, nil
			end
		end
		if way.Y < 0 and block and block.normal.Y > 0.7 and ray(p + n * W.out, way, 4) then
			return Vector3.zero, "street"
		end
		local ends = not more(way, 0.9) or (not means and feel(way * W.edge) == nil)
		if ends or (block and ray(p + n * (W.out + 0.4), way, 3.4)) then
			if means and past(w, ray, p, way) then
				return w.v, nil
			end
			w.v = Vector3.new(w.v.X, 0, w.v.Z)
		elseif block then
			w.v = Vector3.new(w.v.X, w.v.Y * 0.4, w.v.Z) -- it only sticks out a little: he is being pushed round it
		end
	end
	if here then
		w.n = flatten(w.n:Lerp(flatten(here.normal), 1 - math.exp(-dt * 18)))
	end
	if w.v.Magnitude > 3 then -- the shortest way round
		local to = math.atan2(w.v:Dot(right), w.v.Y)
		local off = (to - w.head + math.pi) % (2 * math.pi) - math.pi
		w.head += off * (1 - math.exp(-dt * W.turn))
	end
	w.walked += w.v.Magnitude * dt
	return w.v + n * math.clamp((W.gap - near) * 14, -30, 40), nil
end

-- How the whole body is turned: chest to the wall, head where he goes.
function WallRules.turn(w: Wall): CFrame
	local up = UP * math.cos(w.head) + across(w.n) * math.sin(w.head)
	return CFrame.lookAlong(Vector3.zero, -w.n, up)
end

-- The jump off it, away and up; the stick takes him sideways.
function WallRules.leap(w: Wall, move: Vector3): Vector3
	local right = across(w.n)
	return w.n * W.jump.out + UP * W.jump.up + right * (move:Dot(right) * W.jump.out * W.jump.along)
end

-- The clip and its frame for somebody on a wall who has gone this far.
function WallRules.clip(speed: number, walked: number): (string, number?)
	if speed < 3 then
		return "web_parede", nil
	end
	return "web_escala", (walked / W.stride % 1) * 32
end

return WallRules

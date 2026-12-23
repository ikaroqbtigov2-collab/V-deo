--!strict
-- Who is inside a van, a truck or a bus: the driver, and in a bus the passengers. Pure: the same people for the same
-- vehicle on every machine, with nothing sent. A bus takes a random number of them on every lap of its route (from
-- none to every seat taken and a few standing); they change while it waits at the stop at the end of the lap.

local PedKit = require(script.Parent:WaitForChild("PedKit"))

local Riders = {}

-- `at`: the seat (or the floor under somebody standing), from the vehicle's origin on the road. `frames`: the six
-- blocks from there.
export type Rider = { look: PedKit.Look, at: CFrame, frames: PedKit.Frames }
type Post = { seat: Vector3, wheel: Vector3, grip: number }

local DRIVER: { [string]: Post } = {
	van = { seat = Vector3.new(-1.6, 2.75, -2.95), wheel = Vector3.new(0, 1.42, -1.62), grip = 0.55 },
	truck = { seat = Vector3.new(-2, 3.65, -7.35), wheel = Vector3.new(0, 1.12, -1.9), grip = 0.6 },
	bus = { seat = Vector3.new(-2.2, 2.9, -13.25), wheel = Vector3.new(0, 1.35, -1.1), grip = 0.66 },
}

-- One person to each pair of seats: with their arms, two do not fit side by side.
local SEATS: { Vector3 } = {}
for row = 0, 10 do
	local z = -10.4 + 2.45 * row
	table.insert(SEATS, Vector3.new(-2.35, 3, z))
	if z < -3.4 or z > 3.2 then -- the right side has a door in the middle
		table.insert(SEATS, Vector3.new(2.35, 3, z))
	end
end
local STANDING = { Vector3.new(1.75, 1.6, -2.7), Vector3.new(1.85, 1.6, -0.2), Vector3.new(1.75, 1.6, 2.2) }
Riders.SEATS = #SEATS
Riders.MOST = #SEATS + #STANDING

local DOWN = Vector3.new(0, -1, 0)
local FORWARD = CFrame.Angles(math.pi / 2, 0, 0) -- a leg along the seat

local function arm(shoulder: Vector3, fist: Vector3): CFrame
	local dir = (fist - shoulder).Unit
	local axis = DOWN:Cross(dir)
	local turn = if axis.Magnitude < 1e-4 then CFrame.identity else CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(DOWN:Dot(dir), -1, 1)))
	return CFrame.new(fist - dir) * turn
end

local function head(torso: CFrame, turn: number, nod: number): CFrame
	return CFrame.new(torso * Vector3.new(0, 1, 0)) * CFrame.Angles(0, turn, 0) * CFrame.Angles(nod, 0, 0) * CFrame.new(0, 0.5, 0)
end

local function sitting(torso: CFrame, turn: number, nod: number, left: Vector3, right: Vector3): PedKit.Frames
	return {
		torso,
		head(torso, turn, nod),
		arm(torso * Vector3.new(-1.12, 0.45, 0), left),
		arm(torso * Vector3.new(1.12, 0.45, 0), right),
		CFrame.new(-0.5, 0.48, -0.7) * FORWARD,
		CFrame.new(0.5, 0.48, -0.7) * FORWARD,
	}
end

-- Looking out of the window, ahead, or down at a phone.
local function passenger(rng: Random, window: number): PedKit.Frames
	local mood = rng:NextNumber()
	local torso = CFrame.new(0, 1, 0.02) * CFrame.Angles(0.05, 0, 0)
	if mood < 0.3 then -- phone: one hand up in front of the chest
		return sitting(torso, rng:NextNumber(-0.1, 0.1), -0.27, Vector3.new(-0.7, 0.75, -1.05), Vector3.new(0.45, 1.25, -1.2))
	end
	local turn = if mood < 0.65 then -window * rng:NextNumber(0.5, 1.1) else rng:NextNumber(-0.25, 0.25)
	return sitting(torso, turn, rng:NextNumber(-0.08, 0.05), Vector3.new(-0.6, 0.7, -1.05), Vector3.new(0.6, 0.7, -1.05))
end

-- On their feet, the outer hand on the pole.
local function standing(rng: Random): PedKit.Frames
	local torso = CFrame.new(0, 3, 0) * CFrame.Angles(0, rng:NextNumber(-0.2, 0.2), 0)
	return {
		torso,
		head(torso, rng:NextNumber(-0.5, 0.5), rng:NextNumber(-0.15, 0.05)),
		arm(torso * Vector3.new(-1.2, 0.5, 0), torso * Vector3.new(-0.75, 1.1, -1.2)),
		arm(torso * Vector3.new(1.2, 0.5, 0), torso * Vector3.new(1.2, -1, -0.1)),
		CFrame.new(-0.5, 1, 0.1),
		CFrame.new(0.52, 1, -0.12),
	}
end

local function seed(id: string, trip: number): Random
	local n = 11
	for i = 1, #id do
		n = (n * 31 + id:byte(i)) % 1000003
	end
	return Random.new(n * 7 + trip * 7919)
end

-- How many passengers bus `id` carries on this lap.
function Riders.count(id: string, trip: number): number
	return seed(id, trip):NextInteger(0, Riders.MOST)
end

-- Everybody inside, the driver first.
function Riders.inside(kind: string, id: string, trip: number): { Rider }
	local post = DRIVER[kind]
	if post == nil then
		return {}
	end
	local w, g = post.wheel, post.grip
	local out: { Rider } = { {
		look = PedKit.lookOf(id),
		at = CFrame.new(post.seat),
		frames = sitting(CFrame.new(0, 1, 0) * CFrame.Angles(0.04, 0, 0), 0, -0.03, w + Vector3.new(-g, 0, 0), w + Vector3.new(g, 0, 0)),
	} }
	if kind ~= "bus" then
		return out
	end
	local rng = seed(id, trip)
	local count = rng:NextInteger(0, Riders.MOST) -- the same draw as Riders.count
	local free = table.clone(SEATS)
	for _ = 1, math.min(count, #SEATS) do
		local at = table.remove(free, rng:NextInteger(1, #free)) :: Vector3
		table.insert(out, { look = PedKit.randomLook(rng), at = CFrame.new(at), frames = passenger(rng, math.sign(at.X)) })
	end
	for i = 1, count - #SEATS do
		table.insert(out, { look = PedKit.randomLook(rng), at = CFrame.new(STANDING[i]), frames = standing(rng) })
	end
	return out
end

return Riders

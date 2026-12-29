--!strict
-- Shots in flight. The server owns where they are and what they touch; clients draw them on their own
-- from "Shot" (start, velocity, gravity) until "ShotEnd". Used by the hero kits.

local Workspace = game:GetService("Workspace")

local Projectiles = {}

export type Info = {
	owner: any, -- Combatant
	style: string, -- how clients draw it: "bolt" | "scrap" | "ball" | "rubble"
	colors: { Color3 }?, -- rubble: what it is made of
	from: Vector3,
	velocity: Vector3,
	gravity: number?,
	size: number, -- diameter
	range: number,
	onEnd: (pos: Vector3, victim: any?, normal: Vector3) -> (),
}
type Shot = Info & { id: number, pos: Vector3, vel: Vector3, left: number, params: RaycastParams, ignore: { Instance } }

local MAX_CAST = 3 -- a huge ball still fits between two walls
local NEAR_WALL = 0.05

local shots: { [number]: Shot } = {}
local serial = 0

-- ctx = the API CombatService gives the kits
function Projectiles.fire(ctx: any, info: Info): number
	serial += 1
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { info.owner.character, ctx.own(info.owner), ctx.effects() }
	params.FilterDescendantsInstances = ignore
	local shot = table.clone(info) :: any
	shot.id, shot.pos, shot.vel, shot.left = serial, info.from, info.velocity, info.range
	shot.params, shot.ignore = params, ignore
	shots[serial] = shot
	ctx.fx("Shot", {
		id = serial,
		who = info.owner.character,
		style = info.style,
		from = info.from,
		vel = info.velocity,
		gravity = info.gravity or 0,
		size = info.size,
		colors = info.colors,
		life = info.range / math.max(info.velocity.Magnitude, 1) + 0.3,
	})
	return serial
end

local function finish(ctx: any, shot: Shot, pos: Vector3, victim: any?, normal: Vector3)
	shots[shot.id] = nil
	ctx.fx("ShotEnd", { id = shot.id, pos = pos, normal = normal, hit = victim ~= nil })
	shot.onEnd(pos, victim, normal)
end

local function advance(ctx: any, shot: Shot, dt: number)
	local travel = shot.vel * dt - Vector3.new(0, 0.5 * (shot.gravity or 0) * dt * dt, 0)
	local length = travel.Magnitude
	if length < 1e-4 then
		return
	end
	if length > shot.left then
		travel *= shot.left / length
		length = shot.left
	end
	local hit = Workspace:Spherecast(shot.pos, math.min(shot.size / 2, MAX_CAST), travel, shot.params)
	if hit then
		local victim = ctx.find(hit.Instance)
		if victim and not ctx.canDamage(shot.owner, victim) then
			table.insert(shot.ignore, victim.character) -- passes through friends
			shot.params.FilterDescendantsInstances = shot.ignore
		else
			finish(ctx, shot, hit.Position + hit.Normal * NEAR_WALL, victim, hit.Normal)
			return
		end
	end
	shot.pos += travel
	shot.vel -= Vector3.new(0, (shot.gravity or 0) * dt, 0)
	shot.left -= length
	if shot.left <= 0.01 or shot.pos.Y < -60 then
		finish(ctx, shot, shot.pos, nil, Vector3.yAxis)
	end
end

function Projectiles.step(ctx: any, dt: number)
	for _, shot in shots do
		if shot.owner.character.Parent == nil then
			shots[shot.id] = nil
			ctx.fx("ShotEnd", { id = shot.id, pos = shot.pos, normal = Vector3.yAxis, hit = false })
		else
			advance(ctx, shot, dt)
		end
	end
end

-- Position and velocity of a shot still in flight.
function Projectiles.where(id: number): (Vector3?, Vector3?)
	local shot = shots[id]
	if shot then
		return shot.pos, shot.vel
	end
	return nil, nil
end

-- Who sent the shot that reaches `pos` within `seconds`, passing no farther than `wide` (WebLine: what his head feels).
function Projectiles.toward(pos: Vector3, seconds: number, wide: number, foe: (owner: any) -> boolean): any?
	for _, shot in shots do
		local v = shot.vel
		local d = pos - shot.pos
		local at = if v.Magnitude > 1 then d:Dot(v) / v:Dot(v) else -1
		if at > 0 and at <= seconds and at * v.Magnitude <= shot.left + wide and (d - v * at).Magnitude <= wide + shot.size / 2 and foe(shot.owner) then
			return shot.owner
		end
	end
	return nil
end

function Projectiles.count(): number
	local n = 0
	for _ in shots do
		n += 1
	end
	return n
end

return Projectiles

--!strict
-- What the ability kits share: who is standing, who is in sight, where the aim lands, a throw's arc, and the short
-- scripts the longer moves are written as (perform). ctx = the API CombatService gives the kits.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Combat = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Combat")
local ColoradoRules = require(Combat:WaitForChild("ColoradoRules"))

local KitTools = {}

local FEET = 3 -- from the root down

function KitTools.standing(v: any): boolean
	return v.humanoid.Health > 0 and v.character.Parent ~= nil
end

function KitTools.flat(v: Vector3, fallback: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else fallback
end

-- Rays that see the city only: no bodies, no cars at the wheel, no effects.
function KitTools.cityOnly(ctx: any): RaycastParams
	local ignore: { Instance } = { ctx.effects() }
	for _, v in ctx.all() do
		table.insert(ignore, v.character)
		if v.driving then
			table.insert(ignore, v.driving)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	return params
end

-- Nothing solid between two points.
function KitTools.clear(ctx: any, from: Vector3, to: Vector3): boolean
	return Workspace:Raycast(from, to - from, KitTools.cityOnly(ctx)) == nil
end

-- The enemy a move goes for (ColoradoRules.pick), in plain sight. `want` narrows it down.
function KitTools.choose(ctx: any, c: any, range: number, cone: number, nearCone: number?, want: ((any) -> boolean)?): any?
	local who: { any }, marks: { ColoradoRules.Mark } = {}, {}
	for _, v in ctx.all() do
		if ctx.canDamage(c, v) and (want == nil or want(v)) then
			local offset = v.root.Position - c.root.Position
			if offset.Magnitude <= range and KitTools.clear(ctx, c.root.Position, v.root.Position) then
				table.insert(who, v)
				table.insert(marks, { offset = offset })
			end
		end
	end
	local i = ColoradoRules.pick(marks, c.aim, range, cone, nearCone)
	return if i then who[i] else nil
end

-- Studs between a body's feet and what is under it.
function KitTools.height(ctx: any, v: any): number
	local hit = Workspace:Raycast(v.root.Position, Vector3.new(0, -200, 0), KitTools.cityOnly(ctx))
	return if hit then math.max(hit.Distance - FEET, 0) else 200
end

-- The place on the ground the aim marks.
function KitTools.groundTarget(ctx: any, c: any, range: number): Vector3
	local params = KitTools.cityOnly(ctx)
	local origin = c.root.Position + Vector3.new(0, 1.5, 0)
	local hit = Workspace:Raycast(origin, c.aim * range, params)
	local over = if hit then hit.Position - c.aim * 2 else origin + c.aim * range
	local down = Workspace:Raycast(over + Vector3.new(0, 2, 0), Vector3.new(0, -600, 0), params)
	return if down then down.Position else Vector3.new(over.X, c.root.Position.Y - FEET, over.Z)
end

-- Where somebody is really aiming: an enemy close to the line (cos `assist`), or the first solid thing under the aim.
function KitTools.aimPoint(ctx: any, c: any, reach: number, assist: number): Vector3
	local origin = c.root.Position + Vector3.new(0, 1.5, 0)
	local best, bestDot = nil, assist
	for _, v in ctx.all() do
		if ctx.canDamage(c, v) then
			local to = v.root.Position - origin
			if to.Magnitude > 1 and to.Magnitude < reach then
				local dot = to.Unit:Dot(c.aim)
				if dot > bestDot then
					best, bestDot = v, dot
				end
			end
		end
	end
	if best then
		return best.root.Position
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { c.character, ctx.effects() }
	local hit = Workspace:Raycast(origin, c.aim * reach, params)
	return if hit then hit.Position else origin + c.aim * reach
end

-- Velocity from `from` to `to` at about `speed`, aimed a little high for the fall on the way.
function KitTools.lob(from: Vector3, to: Vector3, speed: number, gravity: number): Vector3
	local offset = to - from
	if offset.Magnitude < 1 then
		return Vector3.new(0, -speed, 0)
	end
	local seconds = offset.Magnitude / speed
	return offset.Unit * speed + Vector3.new(0, 0.5 * gravity * seconds, 0)
end

-- A move told in order. `body` runs inside the ability's channel and waits with `s`:
--   s.wait(seconds)          the times add up exactly, whatever the frame rate
--   s.till(limit, done)      every frame until done() or the limit; returns whether it was done
-- The channel ends when the body returns, or earlier like any other (stun, death, end of the match): `stop` runs once.
export type Script = { wait: (number) -> (), till: (number, () -> boolean) -> boolean, clock: () -> number }

function KitTools.perform(ctx: any, c: any, spec: any, kind: string, body: (Script) -> (), stop: (string) -> (), extra: { [string]: any }?)
	local clock, wake, frame = 0, 0, false
	local s: Script = {
		wait = function(seconds: number)
			wake += seconds
			coroutine.yield()
		end,
		till = function(limit: number, done: () -> boolean): boolean
			local over = wake + limit
			while true do
				if done() then
					wake = clock
					return true
				elseif clock >= over then
					wake = over
					return false
				end
				frame = true
				coroutine.yield()
			end
		end,
		clock = function(): number
			return clock
		end,
	}
	local co = coroutine.create(body)
	local channel: any = extra or {}
	channel.kind, channel.slot, channel.spec, channel.maxTime, channel.stop = kind, spec.slot, spec, spec.maxTime, stop
	channel.step = function(_, t: number)
		clock = t
		while frame or clock >= wake do
			frame = false
			local ok, err = coroutine.resume(co, s)
			if not ok then
				warn(`[{spec.id}] {err}`)
			end
			if c.channel ~= channel then
				return -- it was ended from inside
			elseif coroutine.status(co) == "dead" then
				ctx.close(c, "done")
				return
			elseif frame then
				return -- the next frame goes on
			end
		end
	end
	ctx.open(c, channel)
end

return KitTools

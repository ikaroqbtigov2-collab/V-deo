--!strict
-- The laser hero's abilities, server side.
--   bolts   a blink fires a burst of bolts from the eyes, following the aim
--   beam    a continuous beam while the key is held; it slows whoever stands in it, throws them after a
--           while and cuts through buildings. The special ("solar") is the same beam, huge, piercing
--           and free of heat
--   thrust  the eyes against the ground: a blast that jumps (a tap) and hovers (held)
-- Every use heats the eyes (HeatRules). Overheated: the ability in use stops, all of them lock and the
-- player is blind for a moment. The client moves its own body; the server decides time, heat and hits.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Combat = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Combat")
local CombatConfig = require(Combat:WaitForChild("CombatConfig"))
local HeatRules = require(Combat:WaitForChild("HeatRules"))
local Projectiles = require(script.Parent:WaitForChild("Projectiles"))

local LaserKit = {}

local EYES = Vector3.new(0, 1.65, 0) -- from the root
local BODY = 1.9 -- how wide a body is for a beam
local PUBLISH_EVERY = 0.1

local rng = Random.new()

local function eyes(c: any): Vector3
	return c.root.Position + EYES
end

-- The eyes give out: everything with laser locks and the player goes blind.
local function overheat(ctx: any, c: any)
	local h = c.heat
	ctx.close(c, "overheat")
	for _, slot in { "Q", "E", "R" } do
		ctx.cooldown(c, slot, h.overheatUntil - ctx.now())
	end
	c.character:SetAttribute("BlindUntil", h.blindUntil)
	c.character:SetAttribute("OverheatUntil", h.overheatUntil)
	c.character:SetAttribute("Channel", "Blind")
	ctx.fx("Overheat", { who = c.character, seconds = CombatConfig.Heat.blindSeconds })
end

-- Returns false when it overheated.
local function warm(ctx: any, c: any, amount: number): boolean
	if c.heat and amount > 0 and HeatRules.add(c.heat, amount, ctx.now()) then
		overheat(ctx, c)
		return false
	end
	return true
end

-- What a beam from `origin` along `dir` meets: where it ends, whether that is a wall, and the enemies in it.
local function trace(ctx: any, c: any, origin: Vector3, dir: Vector3, spec: any): (Vector3, boolean, { any })
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { ctx.effects() }
	for _, v in ctx.all() do
		table.insert(ignore, v.character)
		if v.driving then
			table.insert(ignore, v.driving) -- a beam goes through a car to its driver
		end
	end
	params.FilterDescendantsInstances = ignore
	local wall = Workspace:Raycast(origin, dir * spec.range, params)
	local length = if wall then (wall.Position - origin).Magnitude else spec.range
	local found: { { who: any, along: number } } = {}
	for _, v in ctx.all() do
		if ctx.canDamage(c, v) then
			local to = v.root.Position - origin
			local along = to:Dot(dir)
			if along > 0 and along < length + BODY and (to - dir * along).Magnitude < spec.width + BODY then
				table.insert(found, { who = v, along = along })
			end
		end
	end
	table.sort(found, function(a, b)
		return a.along < b.along
	end)
	local victims = {}
	for _, f in found do
		table.insert(victims, f.who)
		if not spec.pierce then
			return origin + dir * f.along, false, victims
		end
	end
	return origin + dir * length, wall ~= nil, victims
end

local function bolts(ctx: any, c: any, spec: any, aim: Vector3)
	if not warm(ctx, c, spec.heat) then
		return
	end
	local fired = 0
	ctx.open(c, {
		kind = "Volley", slot = spec.slot, spec = spec, maxTime = spec.windup + spec.count * spec.interval + 0.1,
		step = function(_, t: number)
			while fired < spec.count and t >= spec.windup + fired * spec.interval do
				fired += 1
				local spread = math.rad(spec.spread)
				local dir = (CFrame.lookAt(Vector3.zero, c.aim) * CFrame.Angles(rng:NextNumber(-spread, spread), rng:NextNumber(-spread, spread), 0)).LookVector
				local side = c.root.CFrame.RightVector * (if fired % 2 == 0 then 0.22 else -0.22) -- one eye, then the other
				Projectiles.fire(ctx, {
					owner = c, style = "bolt", from = eyes(c) + side + dir * 1.2, velocity = dir * spec.speed, size = spec.size, range = spec.range,
					onEnd = function(pos: Vector3, victim: any?)
						if victim then
							ctx.hit(c, victim, {
								amount = spec.damage, stun = spec.stun, knock = dir * spec.knock + Vector3.new(0, spec.lift, 0),
								guardCost = 0.6, source = spec.id,
							})
						elseif ctx.inMatch() then
							ctx.hooks.impact(pos, 2.5, spec.carvePower, c.player)
						end
					end,
				})
			end
		end,
	})
end

local function beam(ctx: any, c: any, spec: any, aim: Vector3)
	if not warm(ctx, c, spec.heat) then
		return
	end
	local nextTick = spec.windup
	local cutFrom: Vector3? = nil
	local inside: { [any]: number } = {} -- seconds each victim has been in it
	local function burn(v: any, dir: Vector3)
		local seconds = (inside[v] or 0) + spec.tick
		inside[v] = seconds
		local throw = seconds >= spec.launchAfter
		if throw then
			inside[v] = 0
		end
		ctx.hit(c, v, {
			amount = spec.damage,
			stun = if throw then (spec.launchStun or 0.7) else 0,
			knock = if throw then dir * spec.launch + Vector3.new(0, 18, 0) else nil,
			guardCost = if throw then 1.5 else 0.3,
			heavy = throw, ragdoll = throw, tick = not throw, source = spec.id,
		})
		ctx.slow(v, spec.slow or 0.5, 0.25)
	end
	ctx.open(c, {
		kind = if spec.solar then "Solar" else "Beam", slot = spec.slot, spec = spec,
		minTime = spec.windup + (spec.minTime or 0), maxTime = spec.windup + spec.maxTime,
		step = function(dt: number, t: number)
			if t < spec.windup or not warm(ctx, c, spec.heatPerSecond * dt) then
				return
			end
			if t < nextTick then
				return
			end
			nextTick = math.max(nextTick + spec.tick, t)
			local dir = c.aim
			local finish, wall, victims = trace(ctx, c, eyes(c), dir, spec)
			for _, v in victims do
				burn(v, dir)
			end
			if wall and ctx.inMatch() then
				-- the cut goes from the last burnt point to this one, a bit into the wall
				local from = if cutFrom and (cutFrom - finish).Magnitude < 26 then cutFrom else finish
				ctx.hooks.sweep(from, finish + dir * 2, spec.carveRadius, spec.carvePower, c.player)
			end
			cutFrom = if wall then finish else nil
		end,
		stop = function(reason: string)
			if reason ~= "overheat" then
				ctx.cooldown(c, spec.slot, spec.cooldown)
			end
			if spec.heatAfter and c.heat then
				c.heat.value = math.max(c.heat.value, spec.heatAfter)
				c.heat.usedAt = ctx.now()
			end
		end,
	})
end

local function thrust(ctx: any, c: any, spec: any)
	if not warm(ctx, c, spec.heat) then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { c.character, ctx.own(c), ctx.effects() }
	local ground = Workspace:Raycast(c.root.Position, Vector3.new(0, -16, 0), params)
	if ground then
		ctx.fx("Blast", { who = c.character, pos = ground.Position, normal = ground.Normal, radius = spec.blastRadius })
		ctx.area(c, {
			id = spec.id, damage = spec.blastDamage, stun = spec.stun, knock = spec.knock, lift = spec.lift, destroy = spec.carvePower,
		}, ground.Position, spec.blastRadius)
	end
	ctx.open(c, {
		kind = "Thrust", slot = spec.slot, spec = spec, maxTime = spec.maxTime,
		step = function(dt: number, t: number)
			if t > CombatConfig.Thrust.holdAfter then
				warm(ctx, c, spec.heatPerSecond * dt)
			end
		end,
		stop = function(reason: string)
			if reason ~= "overheat" then
				ctx.cooldown(c, spec.slot, spec.cooldown)
			end
		end,
	})
end

LaserKit.run = {
	bolts = bolts,
	beam = beam,
	thrust = thrust,
} :: { [string]: (ctx: any, c: any, spec: any, aim: Vector3) -> () }

-- Cooling, the end of the blindness and what clients see of it (character attribute Heat, 0..1).
local sincePublish = 0
function LaserKit.step(ctx: any, dt: number)
	sincePublish += dt
	local publish = sincePublish >= PUBLISH_EVERY
	if publish then
		sincePublish = 0
	end
	local now = ctx.now()
	for _, c in ctx.all() do
		local h = c.heat
		if h == nil then
			continue
		end
		HeatRules.cool(h, now, dt)
		if publish then
			local shown = math.floor(h.value * 50 + 0.5) / 50
			if c.character:GetAttribute("Heat") ~= shown then
				c.character:SetAttribute("Heat", shown)
			end
			if c.channel == nil and c.character:GetAttribute("Channel") == "Blind" and now >= h.blindUntil then
				c.character:SetAttribute("Channel", nil)
			end
		end
	end
end

return LaserKit

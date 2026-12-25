--!strict
-- El Colorado's abilities, server side. He does little damage alone: he opens the door for the others.
--   hammer    both hands over the head and one blow. Throws the target back; a flier loses height, and close to the
--             ground it falls for a moment (it can take off again as soon as it is back on its feet)
--   horn      three squeezes of the rubber bulb, three waves ahead. The first enemy a wave meets is paralysed
--             (CombatService: freeze / thaw; the damage kept meanwhile is FreezeRules)
--   antennae  stops, listens and points: one variant shown to his side for a few seconds, only roughly where
--   surprise  the special: heroic pose, a run at one enemy, a series of blows and the last one that throws it far and
--             down. Any hit he takes before the end stops it
-- The client moves the body (ColoradoController); the server decides whom, when and how much.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = Shared:WaitForChild("Combat")
local ColoradoRules = require(Combat:WaitForChild("ColoradoRules"))
local CombatRules = require(Combat:WaitForChild("CombatRules"))
local Teams = require(Combat:WaitForChild("Teams"))
local CityLayout = require(Shared:WaitForChild("City"):WaitForChild("CityLayout"))

local ColoradoKit = {}

local rng = Random.new()

type Later = { at: number, run: () -> () }
type Trace = { id: number, owner: any, victim: any, untilT: number, nextAt: number, spec: any }
local later: { Later } = {} -- waves on their way, bodies about to drop
local traces: { Trace } = {}
local lastTrace = 0

local function after(ctx: any, seconds: number, run: () -> ())
	table.insert(later, { at = ctx.now() + seconds, run = run })
end

local function standing(v: any): boolean
	return v.humanoid.Health > 0 and v.character.Parent ~= nil
end

local function flat(v: Vector3, fallback: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else fallback
end

-- Nothing solid between two points (bodies, cars at the wheel and effects do not count).
local function clear(ctx: any, from: Vector3, to: Vector3): boolean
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
	return Workspace:Raycast(from, to - from, params) == nil
end

-- The enemy he goes for (ColoradoRules.pick), in plain sight.
local function choose(ctx: any, c: any, range: number, cone: number, nearCone: number?): any?
	local who: { any }, marks: { ColoradoRules.Mark } = {}, {}
	for _, v in ctx.all() do
		if ctx.canDamage(c, v) then
			local offset = v.root.Position - c.root.Position
			if offset.Magnitude <= range and clear(ctx, c.root.Position, v.root.Position) then
				table.insert(who, v)
				table.insert(marks, { offset = offset })
			end
		end
	end
	local i = ColoradoRules.pick(marks, c.aim, range, cone, nearCone)
	return if i then who[i] else nil
end

-- Studs between a body and what is under it.
local function height(ctx: any, v: any): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { ctx.effects() }
	for _, o in ctx.all() do
		table.insert(ignore, o.character)
	end
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(v.root.Position, Vector3.new(0, -200, 0), params)
	return if hit then math.max(hit.Distance - 3, 0) else 200
end

-- Skill 1 ----------------------------------------------------------------------------------------------

local function hammer(ctx: any, c: any, spec: any)
	local struck = false
	local target = choose(ctx, c, spec.reach, 0.3, 9)
	if target and (target.root.Position - c.root.Position).Magnitude > ColoradoRules.STANDOFF + 0.6 then
		ctx.rush(c, { target = target.character, speed = spec.hopSpeed, standoff = ColoradoRules.STANDOFF, seconds = spec.contact, reach = spec.reach + 4 })
	end
	ctx.open(c, {
		kind = "Hammer", slot = spec.slot, spec = spec, maxTime = spec.maxTime,
		step = function(_, t: number)
			if struck or t < spec.contact then
				return
			end
			struck = true
			local from = c.root.Position
			local look = flat(if target and standing(target) then target.root.Position - from else c.aim, c.root.CFrame.LookVector)
			local met = false
			for _, v in ctx.all() do
				local offset = v.root.Position - from
				local dist = offset.Magnitude
				if ctx.canDamage(c, v) and dist <= spec.range and (dist < 3 or offset.Unit:Dot(look) > spec.cone or v == target) then
					local flying = v.character:GetAttribute("Flying") == true
					local low = flying and height(ctx, v) < spec.lowHeight
					local knock = look * spec.knock + Vector3.new(0, spec.lift, 0)
					if flying then -- knocked off balance: back and down
						knock = look * spec.airKnock - Vector3.new(0, spec.airDrop, 0)
					end
					local landed = ctx.hit(c, v, { amount = spec.damage, stun = spec.stun, knock = knock, guardCost = 2, heavy = true, ragdoll = true, source = spec.id })
					met = met or landed
					if landed and low and not v.frozen and not v.state.blocking then
						ctx.setFlying(v, false) -- a short fall; it may take off again after the stun
					end
				end
			end
			local at = from + look * 4
			ctx.fx("Hammer", { who = c.character, pos = Vector3.new(at.X, from.Y, at.Z), dir = look, met = met })
			if ctx.inMatch() and ctx.hooks.impact then
				ctx.hooks.impact(at, spec.breakRadius, spec.carvePower, c.seat)
			end
		end,
		stop = function()
			ctx.rush(c, nil)
			ctx.cooldown(c, spec.slot, spec.cooldown)
		end,
	})
end

-- Skill 2 ----------------------------------------------------------------------------------------------

local function horn(ctx: any, c: any, spec: any)
	local done, caught = 0, false
	ctx.open(c, {
		kind = "Horn", slot = spec.slot, spec = spec, maxTime = spec.maxTime,
		step = function(_, t: number)
			local at = spec.squeezes[done + 1]
			if at == nil or t < at then
				return
			end
			done += 1
			ctx.fx("Horn", { who = c.character, dir = c.aim, n = done })
			if caught then
				return
			end
			local v = choose(ctx, c, spec.range, spec.cone, 8)
			if v == nil then
				return
			end
			caught = true
			after(ctx, (v.root.Position - c.root.Position).Magnitude / spec.waveSpeed, function()
				if not standing(v) then
					return
				end
				if not ctx.freeze(c, v, spec.seconds) and c.player then
					ctx.tell(c.player, "Notice", { text = "A variante resistiu à buzina" })
				end
			end)
		end,
		stop = function()
			ctx.cooldown(c, spec.slot, if caught then spec.cooldown else spec.missCooldown)
		end,
	})
end

-- Skill 3 ----------------------------------------------------------------------------------------------

-- Is the alert of the news on, at most a block away from there?
local function threatened(ctx: any, pos: Vector3): boolean
	local state = ReplicatedStorage:FindFirstChild("CityState")
	local region = state and state:GetAttribute("AlertRegion")
	if state == nil or type(region) ~= "string" or region == "" or ctx.now() > (state:GetAttribute("AlertUntil") or 0) then
		return false
	end
	for _, off in { Vector3.zero, Vector3.new(90, 0, 0), Vector3.new(-90, 0, 0), Vector3.new(0, 0, 90), Vector3.new(0, 0, -90) } do
		if CityLayout.regionAt(pos + off) == region then
			return true
		end
	end
	return false
end

local function tellSide(ctx: any, owner: any, payload: any)
	for _, p in ctx.all() do
		if p.player and (p == owner or Teams.friends(owner, p)) then
			ctx.tell(p.player, "Trace", payload)
		end
	end
end

local function showTrace(ctx: any, tr: Trace, first: boolean)
	local real = tr.victim.root.Position
	local pos = ColoradoRules.blur(real, tr.spec.error, rng)
	tellSide(ctx, tr.owner, {
		id = tr.id, pos = pos, region = CityLayout.Regions[CityLayout.regionAt(real)].name, threat = threatened(ctx, real),
		untilT = tr.untilT, error = tr.spec.error, first = first,
	})
end

local function antennae(ctx: any, c: any, spec: any)
	local found: any = nil
	local revealed = false
	ctx.open(c, {
		kind = "Sense", slot = spec.slot, spec = spec, maxTime = spec.maxTime,
		step = function(_, t: number)
			if revealed or t < spec.revealAt then
				return
			end
			revealed = true
			local who: { any }, list: { ColoradoRules.Trace } = {}, {}
			for _, v in ctx.all() do
				if v.team ~= "Dummy" and ctx.canDamage(c, v) then
					local dist = (v.root.Position - c.root.Position).Magnitude
					table.insert(who, v)
					table.insert(list, { dist = dist, seen = dist < 160 and clear(ctx, c.root.Position, v.root.Position) })
				end
			end
			local i = ColoradoRules.sense(list)
			found = if i then who[i] else nil
			ctx.fx("Sense", { who = c.character, dir = if found then flat(found.root.Position - c.root.Position, c.root.CFrame.LookVector) else nil })
			if found == nil then
				if c.player then
					ctx.tell(c.player, "Notice", { text = "As anteninhas não sentiram ninguém" })
				end
				return
			end
			for k = #traces, 1, -1 do
				if traces[k].owner == c then
					table.remove(traces, k)
				end
			end
			lastTrace += 1
			local now = ctx.now()
			local tr: Trace = { id = lastTrace, owner = c, victim = found, untilT = now + spec.seconds, nextAt = now + spec.refresh, spec = spec }
			table.insert(traces, tr)
			showTrace(ctx, tr, true)
		end,
		stop = function()
			ctx.cooldown(c, spec.slot, if found then spec.cooldown else spec.missCooldown)
		end,
	})
end

-- The special ------------------------------------------------------------------------------------------

local function surprise(ctx: any, c: any, spec: any)
	local stage, since = "pose", 0
	local target: any = nil
	local blows, winding = 0, false
	local function reachable(limit: number): boolean
		return target ~= nil and standing(target) and (target.root.Position - c.root.Position).Magnitude <= limit
	end
	local function go(name: string, t: number)
		stage, since = name, t
	end
	local function miss(t: number)
		ctx.rush(c, nil)
		go("miss", t)
		ctx.fx("Pose", { who = c.character, pose = "SurpriseMiss", contact = 0.2 })
	end
	local function pose(name: string, contact: number)
		ctx.fx("Pose", { who = c.character, pose = name, contact = contact })
	end
	ctx.open(c, {
		kind = "Surprise", slot = spec.slot, spec = spec, maxTime = spec.maxTime, fragile = true,
		step = function(_, t: number)
			local e = t - since
			if stage == "pose" then
				if e >= spec.posing then
					target = choose(ctx, c, spec.range, spec.cone, 16)
					if target == nil then
						miss(t)
						return
					end
					go("run", t)
					pose("SurpriseRun", 0.12)
					ctx.fx("SurpriseRun", { who = c.character })
					ctx.rush(c, { target = target.character, speed = spec.speed, standoff = ColoradoRules.STANDOFF, seconds = spec.maxTime, reach = spec.range + 14 })
				end
			elseif stage == "run" then
				if reachable(ColoradoRules.STANDOFF + 2.6) then
					go("combo", t)
				elseif e > spec.runMax then
					miss(t)
				end
			elseif stage == "combo" then
				local at = spec.blows[blows + 1]
				if at then
					if not winding and e >= at - spec.blowContact then
						winding = true
						pose(`SurpriseHit{blows % 3 + 1}`, spec.blowContact)
					elseif winding and e >= at then
						winding = false
						blows += 1
						if not reachable(spec.keep) then
							miss(t)
							return
						end
						local from, to = c.root.Position, target.root.Position
						local dir = if (to - from).Magnitude > 0.5 then (to - from).Unit else c.root.CFrame.LookVector
						ctx.hit(c, target, {
							amount = spec.damage, stun = 0.9, hold = CombatRules.holdPoint(from, dir), air = true, guardCost = 1,
							heavy = blows == #spec.blows, source = spec.id,
						})
						ctx.fx("HammerTap", { who = c.character, pos = to, dir = dir, n = blows })
					end
				elseif not winding and e >= spec.finalAt - spec.finalContact then
					winding = true
					pose("SurpriseFinal", spec.finalContact)
				elseif winding and e >= spec.finalAt then
					ctx.rush(c, nil)
					if not reachable(spec.keep) then
						miss(t)
						return
					end
					go("end", t)
					local v = target
					local dir = flat(v.root.Position - c.root.Position, c.root.CFrame.LookVector)
					local kept = v.frozen ~= nil
					local wasFlying = v.character:GetAttribute("Flying") == true
					if not kept and wasFlying then
						ctx.setFlying(v, false)
					end
					local landed = ctx.hit(c, v, {
						amount = spec.finalDamage, stun = spec.stun, knock = dir * spec.launch + Vector3.new(0, spec.launchLift, 0), guardCost = 100,
						heavy = true, ragdoll = true, source = spec.id,
					})
					ctx.fx("SurpriseFinal", { who = c.character, victim = v.character, pos = v.root.Position, dir = dir, landed = landed })
					if landed and not kept and v.driving == nil then
						v.character:SetAttribute("KnockUntil", ctx.now() + spec.dropAfter + 0.7)
						after(ctx, spec.dropAfter, function() -- and the steep fall
							if standing(v) and not v.frozen then
								ctx.shove(v, { vel = dir * spec.launch * 0.45 - Vector3.new(0, spec.dropSpeed, 0), ragdoll = true, face = c.root.Position, seconds = 0.8, air = false })
							end
						end)
					end
				end
			elseif (stage == "end" and e >= spec.outro) or (stage == "miss" and e >= 0.9) then
				ctx.close(c, "done")
			end
		end,
		stop = function(reason: string)
			ctx.rush(c, nil)
			if (reason == "hurt" or reason == "stunned" or stage == "miss") and blows == 0 then
				ctx.charge(c, spec.refund) -- nothing came of it: part of the charge comes back
			end
			ctx.fx("SurpriseEnd", { who = c.character, reason = reason })
		end,
	})
end

ColoradoKit.run = { hammer = hammer, horn = horn, antennae = antennae, surprise = surprise } :: { [string]: (any, any, any, Vector3) -> () }

function ColoradoKit.step(ctx: any, _dt: number)
	local now = ctx.now()
	for i = #later, 1, -1 do
		local l = later[i]
		if now >= l.at then
			table.remove(later, i)
			l.run()
		end
	end
	for i = #traces, 1, -1 do
		local tr = traces[i]
		if now >= tr.untilT or not standing(tr.victim) or not ctx.inMatch() then
			table.remove(traces, i)
			tellSide(ctx, tr.owner, { id = tr.id, gone = true })
		elseif now >= tr.nextAt then
			tr.nextAt = now + tr.spec.refresh
			showTrace(ctx, tr, false)
		end
	end
end

function ColoradoKit.reset()
	table.clear(later)
	table.clear(traces)
end

return ColoradoKit

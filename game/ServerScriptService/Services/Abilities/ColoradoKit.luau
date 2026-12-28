--!strict
-- El Colorado's abilities, server side. He does little damage alone: he opens the door for the others.
--   hammer    somebody near: both hands over the head and one blow. Throws the target back; a flier loses height, and
--             close to the ground it falls for a moment (it can take off again as soon as it is back on its feet)
--             somebody far: he throws it. A flier falls. About a second without it, with his fists free, and it is back
--             somebody his horn holds: he leaps there, in the air too, and stays for a combo
--   horn      three squeezes of the rubber bulb, three waves ahead. The first enemy a wave meets is paralysed
--             (CombatService: freeze / thaw; the damage kept meanwhile is FreezeRules). The hammer is ready at once,
--             and his own blows on it bring the horn back sooner
--   antennae  stops, listens and points: one variant shown to his side for a few seconds, only roughly where.
--             For a few seconds the next blow is dodged by itself, and whoever gave it from near is left open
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
local KitTools = require(script.Parent:WaitForChild("KitTools"))

local ColoradoKit = {}

local rng = Random.new()

type Later = { at: number, run: () -> () }
type Trace = { id: number, owner: any, victim: any, untilT: number, nextAt: number, spec: any }
local later: { Later } = {} -- waves on their way, bodies about to drop
local traces: { Trace } = {}
local lastTrace = 0
type Thrown = { spec: any, target: any, pos: Vector3, dir: Vector3, gone: number, backAt: number? }
local thrown: { [any]: Thrown } = {} -- his hammer on its way, by who threw it
local clings: { [any]: any } = {} -- who hangs on to whom

local function after(ctx: any, seconds: number, run: () -> ())
	table.insert(later, { at = ctx.now() + seconds, run = run })
end

local standing, flat, clear, choose, height = KitTools.standing, KitTools.flat, KitTools.clear, KitTools.choose, KitTools.height

-- Skill 1 ----------------------------------------------------------------------------------------------

-- Everybody the hammer could go for now, and what it does with them (ColoradoRules.hammer).
local function plan(ctx: any, c: any, spec: any): (string, any?)
	local who: { any }, marks: { ColoradoRules.HammerMark } = {}, {}
	local now = ctx.now()
	for _, v in ctx.all() do
		if ctx.canDamage(c, v) then
			local offset = v.root.Position - c.root.Position
			if offset.Magnitude <= math.max(spec.throwRange, spec.leapRange) and clear(ctx, c.root.Position, v.root.Position) then
				table.insert(who, v)
				local mine = v.frozen ~= nil and v.frozen.by == (c.seat or c) and v.frozen.untilT - now > spec.leapContact + 0.1
				table.insert(marks, { offset = offset, held = mine })
			end
		end
	end
	local what, i = ColoradoRules.hammer(marks, c.aim, spec)
	return what, if i then who[i] else nil
end

local function blow(ctx: any, c: any, spec: any, target: any?)
	local struck = false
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
					local landed = ctx.hit(c, v, { amount = spec.damage, stun = spec.stun, knock = knock, guardCost = 2, heavy = true, ragdoll = true, melee = true, source = spec.id })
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

-- Lets go of whoever he hangs on to. `keep`: his body already has something else to do.
local function letGo(ctx: any, c: any, keep: boolean?)
	if clings[c] then
		clings[c] = nil
		c.character:SetAttribute("Clinging", nil)
		if not keep then
			ctx.rush(c, nil)
		end
	end
end

-- To whoever the horn holds: one jump, the hammer on the way down, and then he is right there with his fists. Somebody
-- in the air he hangs on to until the horn lets them go (his client keeps him there; the step below ends it).
local function leap(ctx: any, c: any, spec: any, target: any)
	local up = height(ctx, target) > 4
	local hanging = false
	ctx.fx("Pose", { who = c.character, pose = if up then "HammerLeapAir" else "HammerLeap", contact = spec.leapContact, guessed = true })
	ctx.rush(c, {
		target = target.character, speed = spec.hopSpeed, standoff = ColoradoRules.STANDOFF, reach = spec.leapRange + 8,
		wait = spec.leapWait, land = spec.leapContact, lift = spec.leapLift,
		seconds = if up then target.frozen.untilT - ctx.now() + 0.2 else spec.leapContact + 0.15,
	})
	ctx.open(c, {
		kind = "HammerLeap", slot = spec.slot, spec = spec, maxTime = spec.maxTime,
		step = function(_, t: number)
			if t < spec.leapContact then
				return
			end
			local offset = target.root.Position - c.root.Position
			if standing(target) and offset.Magnitude <= spec.range then
				local dir = if offset.Magnitude > 0.5 then offset.Unit else c.root.CFrame.LookVector
				ctx.fx("HammerTap", { who = c.character, pos = target.root.Position - dir * 1.2, dir = dir, n = 0 })
				ctx.hit(c, target, { amount = spec.damage, stun = spec.stun, knock = dir * spec.knock, guardCost = 2, heavy = true, ragdoll = true, melee = true, source = spec.id })
				if up and target.frozen then
					hanging = true
					clings[c] = target
					c.character:SetAttribute("Clinging", target.frozen.untilT)
				end
			end
			ctx.close(c, "done")
		end,
		stop = function()
			if not hanging then
				ctx.rush(c, nil)
			end
			ctx.cooldown(c, spec.slot, spec.cooldown)
		end,
	})
end

-- One hand, over the head, and the hammer goes. It flies on the server (stepThrown); his hands are free meanwhile.
local function throw(ctx: any, c: any, spec: any, target: any)
	local gone = false
	ctx.fx("Pose", { who = c.character, pose = "HammerThrow", contact = spec.throwContact, guessed = true })
	ctx.fx("HammerAim", { who = c.character, target = target.character, seconds = spec.throwContact })
	ctx.open(c, {
		kind = "HammerThrow", slot = spec.slot, spec = spec, maxTime = spec.maxTime,
		step = function(_, t: number)
			if not gone and t >= spec.throwContact then
				gone = true
				local from = c.root.Position + Vector3.new(0, 1.5, 0)
				local dir = if c.aim.Magnitude > 0 then c.aim else c.root.CFrame.LookVector
				if standing(target) then
					local to = target.root.Position - from
					to += target.root.AssemblyLinearVelocity * math.min(to.Magnitude / spec.throwSpeed, 0.4)
					if to.Magnitude > 0.5 then
						dir = to.Unit
					end
				end
				thrown[c] = { spec = spec, target = target, pos = from, dir = dir, gone = 0, backAt = nil }
				ctx.fx("HammerThrow", { who = c.character, target = target.character, dir = dir, speed = spec.throwSpeed })
			elseif gone and t >= spec.throwContact + 0.12 then
				ctx.close(c, "done")
			end
		end,
		stop = function()
			ctx.cooldown(c, spec.slot, spec.cooldown)
		end,
	})
end

-- One frame of a hammer on its way: somebody, a wall or the end of its reach, and it turns back.
local function stepThrown(ctx: any, c: any, h: Thrown, dt: number)
	local spec = h.spec
	if not standing(c) then
		thrown[c] = nil
		return
	elseif h.backAt then
		if ctx.now() >= h.backAt then
			thrown[c] = nil
		end
		return
	end
	if standing(h.target) then
		h.dir = ColoradoRules.steer(h.dir, h.target.root.Position - h.pos, 1.1 * dt)
	end
	local step = h.dir * spec.throwSpeed * dt
	local wall = Workspace:Raycast(h.pos, step, KitTools.cityOnly(ctx))
	local to = if wall then wall.Position else h.pos + step
	local met: any, near = nil, spec.throwWidth
	for _, v in ctx.all() do
		if ctx.canDamage(c, v) then
			local along = math.clamp((v.root.Position - h.pos):Dot(h.dir), 0, (to - h.pos).Magnitude)
			local d = (v.root.Position - (h.pos + h.dir * along)).Magnitude
			if d <= near then
				met, near = v, d
			end
		end
	end
	h.gone += step.Magnitude
	h.pos = to
	if met == nil and wall == nil and h.gone < spec.throwRange + 8 then
		return
	end
	local landed = false
	if met then
		local flying = met.character:GetAttribute("Flying") == true
		local knock = flat(h.dir, h.dir) * spec.throwKnock + Vector3.new(0, if flying then -spec.throwDrop else 14, 0)
		h.pos = met.root.Position - h.dir
		landed = ctx.hit(c, met, { amount = spec.throwDamage, stun = spec.throwStun, knock = knock, guardCost = 2, heavy = true, ragdoll = true, source = spec.id })
		if landed and flying and not met.frozen and not met.state.blocking then
			ctx.setFlying(met, false)
		end
	elseif wall and ctx.inMatch() and ctx.hooks.impact then
		ctx.hooks.impact(wall.Position, spec.breakRadius, spec.carvePower, c.seat)
	end
	local seconds = math.clamp((h.pos - c.root.Position).Magnitude / 45, spec.backMin, spec.backMax)
	h.backAt = ctx.now() + seconds
	ctx.fx("HammerBack", { who = c.character, pos = h.pos, dir = h.dir, seconds = seconds, met = landed, wall = wall ~= nil and met == nil })
end

local function hammer(ctx: any, c: any, spec: any)
	letGo(ctx, c)
	if thrown[c] then -- only with the wait switched off (test menu): it jumps back to his hand
		thrown[c] = nil
		ctx.fx("HammerBack", { who = c.character, pos = c.root.Position, seconds = 0 })
	end
	local what, target = plan(ctx, c, spec)
	if what == "leap" then
		leap(ctx, c, spec, target)
	elseif what == "throw" then
		throw(ctx, c, spec, target)
	else
		blow(ctx, c, spec, target)
	end
end

-- Skill 2 ----------------------------------------------------------------------------------------------

-- The horn has somebody: the hammer is ready at once, and every blow of his that is kept brings the horn itself closer.
local function hold(ctx: any, c: any, v: any, spec: any)
	local cuts = 0
	v.frozen.struck = function(by: any)
		if by == c and cuts < spec.cutMost then
			cuts += 1
			ctx.recharge(c, spec.slot, spec.cut)
		end
	end
	ctx.recharge(c, "Q")
end

local function horn(ctx: any, c: any, spec: any)
	local done, caught = 0, false
	local channel: any = {
		kind = "Horn", slot = spec.slot, spec = spec, maxTime = spec.maxTime,
		step = function(self: any, t: number)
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
				elseif ctx.freeze(c, v, spec.seconds) then
					local open = c.channel
					if open and open.kind == "Horn" then
						ctx.close(c, "done") -- his hands are free from here on: the time is running
					end
					hold(ctx, c, v, spec)
					for i = done + 1, #spec.squeezes do -- the last squeezes are only noise, if he does nothing else
						after(ctx, spec.squeezes[i] - spec.squeezes[done], function()
							if standing(c) and c.channel == nil and clings[c] == nil and c.state.swingUntil < ctx.now() then
								ctx.fx("Horn", { who = c.character, dir = c.aim, n = i })
							end
						end)
					end
				elseif c.player then
					ctx.tell(c.player, "Notice", { text = "A variante resistiu à buzina" })
				end
			end)
		end,
		stop = function()
			ctx.cooldown(c, spec.slot, if caught then spec.cooldown else spec.missCooldown)
		end,
	}
	ctx.open(c, channel)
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

-- The next blow does nothing to him: he slips under it. True: this one. Not while he cannot move, not from a grab
-- (Grab stuns first), not the ticks of a beam. A guard that is up does its own work.
local function warn(ctx: any, c: any, spec: any)
	local untilT = ctx.now() + spec.ready
	c.character:SetAttribute("DodgeUntil", untilT)
	c.evade = function(a: any, o: any): boolean
		local now = ctx.now()
		if now >= untilT then
			c.evade = nil
			return false
		elseif o.tick or c.frozen or c.driving or c.lifted or c.state.blocking or now < c.state.iframeUntil or now < c.state.stunUntil then
			return false
		end
		c.evade = nil
		c.evadedAt = now
		c.character:SetAttribute("DodgeUntil", nil)
		c.state.iframeUntil = math.max(c.state.iframeUntil, now + 0.35) -- the rest of the same blow
		local to = a.root.Position - c.root.Position
		local near = to.Magnitude <= spec.openReach
		local free = c.channel == nil and clings[c] == nil
		local side = flat(Vector3.new(-to.Z, 0, to.X), c.root.CFrame.RightVector)
		if not clear(ctx, c.root.Position, c.root.Position + side * 5) then
			side = -side
		end
		if free then
			ctx.fx("Pose", { who = c.character, pose = "Slip", contact = 0.1 })
			ctx.rush(c, { target = a.character, slide = side, speed = 11, standoff = ColoradoRules.STANDOFF, seconds = 0.24, reach = 400 })
		end
		if near then
			local up = a.character:GetAttribute("Flying") == true
			ctx.stun(a, spec.open)
			if not up then
				ctx.fx("Pose", { who = a.character, pose = "Tripped", contact = 0.05 })
			end
		end
		ctx.fx("Slip", { who = c.character, by = a.character, near = near, free = free })
		return true
	end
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
			warn(ctx, c, spec)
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
			ctx.cooldown(c, spec.slot, if revealed then spec.cooldown else spec.missCooldown)
		end,
	})
end

-- The special ------------------------------------------------------------------------------------------

local function surprise(ctx: any, c: any, spec: any)
	letGo(ctx, c)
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
							heavy = blows == #spec.blows, melee = true, source = spec.id,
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
						heavy = true, ragdoll = true, melee = true, source = spec.id,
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

function ColoradoKit.step(ctx: any, dt: number)
	local now = ctx.now()
	for c, h in thrown do
		stepThrown(ctx, c, h, dt)
	end
	for c, v in clings do
		if v.frozen == nil or not standing(v) or not standing(c) or c.frozen or now < c.state.stunUntil or (v.root.Position - c.root.Position).Magnitude > 16 then
			letGo(ctx, c)
		end
	end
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
	table.clear(thrown)
	table.clear(clings)
end

return ColoradoKit

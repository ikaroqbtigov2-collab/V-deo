--!strict
-- What the fight by hand becomes up in the air, server side (AirRules has the numbers): the chase after a final, the
-- stop of whoever is thrown, the exchange of blows, the parry and the leap of who cannot fly. ctx = the kit API of
-- CombatService. Every combatant carries its own notes in c.brawl.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Combat = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Combat")
local AirRules = require(Combat:WaitForChild("AirRules"))
local BrawlData = require(Combat:WaitForChild("BrawlData"))
local CombatRules = require(Combat:WaitForChild("CombatRules"))
local KitTools = require(script.Parent:WaitForChild("KitTools"))

local AirBrawl = {}

local UP = Vector3.yAxis
local FEET = 3
local flat, standing, height = KitTools.flat, KitTools.standing, KitTools.height

export type Notes = {
	chase: { on: any, mode: string, untilT: number }?,
	thrownAt: number?, -- by something it may recover from
	recoverAt: number, -- ready again
	guardAt: number?, -- when the guard went up
	parryAt: number,
	clashAt: number,
	leapAt: number,
	swing: { at: number, lands: number }?, -- the punch on its way
	struck: { by: any, at: number }?, -- the first blow of a combo it has just taken in the air
	hangUntil: number,
}

function AirBrawl.new(): Notes
	return { chase = nil, thrownAt = nil, recoverAt = 0, guardAt = nil, parryAt = 0, clashAt = 0, leapAt = 0, swing = nil, struck = nil, hangUntil = 0 }
end

-- Bodies on their way down from a final.
type Fall = { by: any, untilT: number, speed: number }
local falls: { [any]: Fall } = {}

local function flying(c: any): boolean
	return c.character:GetAttribute("Flying") == true
end

local function look(c: any): Vector3
	return flat(c.root.CFrame.LookVector, Vector3.new(0, 0, -1))
end

local function apart(a: any, b: any): number
	return (a.root.Position - b.root.Position).Magnitude
end

local function show(ctx: any, c: any, name: string, pos: Vector3, dir: Vector3?, scale: number?)
	ctx.fx("VariantFx", { who = c.character, name = name, pos = pos, dir = dir, scale = scale })
end

local function pose(ctx: any, c: any, name: string, contact: number, hold: number?)
	ctx.fx("Pose", { who = c.character, pose = name, contact = contact, hold = hold })
end

local function ground(ctx: any, pos: Vector3): Vector3
	local hit = Workspace:Raycast(pos + UP, Vector3.new(0, -200, 0), KitTools.cityOnly(ctx))
	return if hit then hit.Position else pos - UP * FEET
end

local function smash(ctx: any, c: any, pos: Vector3, radius: number, power: number)
	if ctx.inMatch() and ctx.hooks.impact then
		ctx.hooks.impact(pos, radius, power, c.seat)
	end
end

-- Is this one fighting in the air? In flight, hanging there after a blow, or simply high.
function AirBrawl.up(ctx: any, c: any): boolean
	return flying(c) or ctx.now() < c.brawl.hangUntil or height(ctx, c) > BrawlData.SKY - FEET
end

-- Keeps somebody who does not fly up there for a moment (its client and BotService hold the body: attribute HangUntil).
local function hang(ctx: any, c: any, seconds: number, less: boolean?)
	if flying(c) or (c.character:GetAttribute("Clinging") or 0) > ctx.now() then
		return -- wings of its own, or somebody's back to hang from
	end
	local untilT = ctx.now() + seconds
	c.brawl.hangUntil = if less then math.min(c.brawl.hangUntil, untilT) else math.max(c.brawl.hangUntil, untilT)
	c.character:SetAttribute("HangUntil", c.brawl.hangUntil)
end

local function noStun(ctx: any, c: any)
	local t = ctx.now()
	c.state.stunUntil = math.min(c.state.stunUntil, t)
	c.character:SetAttribute("StunUntil", c.state.stunUntil)
	c.character:SetAttribute("KnockUntil", 0)
	falls[c] = nil
end

local function forgetThrow(c: any)
	if c.brawl.thrownAt then
		c.brawl.thrownAt = nil
		c.character:SetAttribute("ThrownAt", nil)
	end
end

-- `v` was thrown by a blow it may recover from; `mode` "down": it is on its way to the street.
function AirBrawl.thrown(ctx: any, by: any, v: any, mode: string)
	local t = ctx.now()
	v.brawl.thrownAt = t
	v.brawl.struck = nil
	v.character:SetAttribute("ThrownAt", if t >= v.brawl.recoverAt then t else nil)
	if mode == "down" then
		falls[v] = { by = by, untilT = t + AirRules.FALL.seconds, speed = 0 }
	end
end

-- A new blow took hold of `v`: nothing left of the last throw.
function AirBrawl.struck(v: any)
	forgetThrow(v)
	falls[v] = nil
end

-- The punch of `c` starts: remembered for the exchange.
function AirBrawl.swings(ctx: any, c: any, contact: number)
	local t = ctx.now()
	c.brawl.swing = { at = t, lands = t + contact }
end

-- A punch in the air landed on `v`, or on nobody.
function AirBrawl.landed(ctx: any, c: any, v: any?, step: number, mode: string)
	local t = ctx.now()
	if v == nil then
		hang(ctx, c, AirRules.HANG.miss, true)
		return
	elseif step == 1 then
		v.brawl.struck = { by = c, at = t }
	end
	if step < BrawlData.STEPS then
		hang(ctx, c, AirRules.HANG.blow)
		if v.humanoid.Health > 0 then
			hang(ctx, v, AirRules.HANG.blow) -- held there too, for the next one
		end
		return
	end
	hang(ctx, c, AirRules.HANG.final)
	if (v.character:GetAttribute("KnockUntil") or 0) <= t then
		return -- it held: blocked, paralysed, inside a car
	end
	c.brawl.chase = { on = v, mode = mode, untilT = t + AirRules.CHASE.window }
	c.character:SetAttribute("ChaseUntil", t + AirRules.CHASE.window)
	AirBrawl.thrown(ctx, c, v, mode)
end

-- The exchange of blows ---------------------------------------------------------------------------------------------

local CLASH_SPEC = { id = "Clash", speedMult = 0 }

local function clash(ctx: any, a: any, b: any)
	local C = AirRules.CLASH
	local t0 = ctx.now()
	local middle = (a.root.Position + b.root.Position) / 2
	local axis = flat(b.root.Position - a.root.Position, look(a))
	local presses = { [a] = { count = 0, last = -math.huge }, [b] = { count = 0, last = -math.huge } } :: { [any]: AirRules.Presses }
	local over = false
	local stage, beat = 0, 0
	-- opposite each other: side 1 = a's place, -1 = b's
	local function place(c: any, other: any, turn: number, rise: number, speed: number, seconds: number)
		local side = if c == a then -1 else 1
		local way = CFrame.Angles(0, turn, 0):VectorToWorldSpace(axis)
		ctx.leg(c, { to = middle + way * side * C.apart / 2 + UP * rise, speed = speed, seconds = seconds, look = other.character, fly = flying(c), through = true, keep = 0 })
	end
	local function finish(reason: string)
		if over then
			return
		end
		over = true
		for _, c in { a, b } do
			ctx.close(c, reason)
			ctx.leg(c, nil)
		end
		if reason ~= "done" or not standing(a) or not standing(b) then
			return
		end
		local won = AirRules.winner(presses[a].count, presses[b].count)
		local way = flat(b.root.Position - a.root.Position, axis)
		if won == 0 then
			show(ctx, a, "Launch", middle + UP * C.rise, UP, 1.1)
			for c, dir in { [a] = -way, [b] = way } do
				ctx.stun(c, C.partStun)
				ctx.shove(c, { vel = dir * C.part + UP * 6, ragdoll = false, seconds = C.partStun, face = middle, air = true })
				hang(ctx, c, C.partStun)
			end
			return
		end
		local winner, loser = if won == 1 then a else b, if won == 1 then b else a
		local dir = if won == 1 then way else -way
		winner.state.busyUntil = ctx.now() + 0.35
		hang(ctx, winner, AirRules.HANG.final)
		hang(ctx, loser, 0.2)
		ctx.stun(loser, 0.3)
		pose(ctx, winner, "AirShoulder", 0.12, 0.12)
		ctx.later(0.12, function()
			if not standing(winner) or not standing(loser) or apart(winner, loser) > C.reach then
				return
			end
			local at = loser.root.Position
			if ctx.hit(winner, loser, { amount = C.damage, stun = C.stun, knock = dir * C.knock + UP * 8, guardCost = 100, heavy = true, source = "clash", react = "ar_recuar", sky = true }) then
				show(ctx, winner, "Launch", at, dir, 1.3)
				AirBrawl.thrown(ctx, winner, loser, "front")
			end
		end)
	end
	for _, c in { a, b } do
		local other = if c == a then b else a
		c.brawl.clashAt = t0 + C.cooldown
		c.brawl.swing, c.brawl.struck, c.brawl.chase = nil, nil, nil
		forgetThrow(c)
		noStun(ctx, c)
		c.state.blocking = false
		c.state.combo = 0
		c.state.nextSwingAt = t0 + C.seconds
		c.character:SetAttribute("Blocking", false)
		hang(ctx, c, C.seconds + 0.2)
		ctx.open(c, {
			kind = "Clash", slot = "M1", spec = CLASH_SPEC, maxTime = C.seconds,
			press = function()
				if AirRules.press(presses[c], ctx.now()) and c.player then
					ctx.tell(c.player, "ClashPress", { count = presses[c].count, theirs = presses[other].count })
				end
			end,
			step = if c == a
				then function(_dt: number, t: number)
					if stage == 0 and t >= C.setUp then -- up and round, slowly, while they trade blows
						stage = 1
						local seconds = C.seconds - C.setUp
						local speed = (C.rise + C.apart / 2 * C.turn) / seconds * 1.1
						place(a, b, C.turn, C.rise, speed, seconds + 0.2)
						place(b, a, C.turn, C.rise, speed, seconds + 0.2)
					end
					if t >= C.setUp + beat * C.beat and t < C.seconds - 0.1 then
						beat += 1
						local side = if beat % 2 == 0 then 1 else -1
						local at = (a.root.Position + b.root.Position) / 2 + a.root.CFrame.RightVector * side * 0.5 + UP * (0.7 + 0.35 * (beat % 3))
						show(ctx, a, "Punch", at, a.root.CFrame.RightVector * side, 0.75 + (if beat % 4 == 0 then 0.4 else 0))
					end
				end
				else nil,
			stop = finish,
		})
		if c.player then
			ctx.tell(c.player, "Notice", { text = "Troca de golpes: aperte soco sem parar!" })
		end
	end
	place(a, b, 0, 0, 70, C.setUp + 0.3)
	place(b, a, 0, 0, 70, C.setUp + 0.3)
	show(ctx, a, "Parry", middle + UP * 0.8, axis, 1.3)
end

local function mayClash(ctx: any, a: any, b: any): boolean
	local t = ctx.now()
	return ctx.canDamage(a, b) and b.team ~= "Dummy" and a.channel == nil and b.channel == nil and t >= a.brawl.clashAt and t >= b.brawl.clashAt
		and not (a.frozen or b.frozen or a.carrying or b.carrying or a.driving or b.driving or a.lifted or b.lifted)
		and not (a.character:GetAttribute("Grabbed") or b.character:GetAttribute("Grabbed"))
		and AirRules.faceToFace(look(a), look(b), b.root.Position - a.root.Position)
end

-- The punch of `c` is about to land on `v`, whose own is on its way too. True: the fists met.
function AirBrawl.meets(ctx: any, c: any, v: any): boolean
	local s, t = v.brawl.swing, ctx.now()
	if s == nil or t - s.at > AirRules.CLASH.window or t >= s.lands or not mayClash(ctx, c, v) then
		return false
	end
	clash(ctx, c, v)
	return true
end

-- `c` pressed the punch while already hit: if that blow is only a moment old, the two were at the same time.
function AirBrawl.late(ctx: any, c: any): boolean
	local s = c.brawl.struck
	if s == nil or ctx.now() - s.at > AirRules.CLASH.window * 0.5 or not standing(s.by) or not mayClash(ctx, s.by, c) then
		return false
	end
	clash(ctx, s.by, c)
	return true
end

-- The parry ---------------------------------------------------------------------------------------------------------

-- `v` raised the guard just before the punch of `a`: under it, and out behind him. True: the punch met nobody.
function AirBrawl.parry(ctx: any, a: any, v: any): boolean
	local P = AirRules.PARRY
	local n, t = v.brawl, ctx.now()
	if not v.state.blocking or v.channel or not AirRules.parries(n.guardAt, n.parryAt, t) or not AirBrawl.up(ctx, v) then
		return false
	end
	n.parryAt = t + P.cooldown
	n.guardAt = nil
	v.state.blocking = false
	v.state.iframeUntil = math.max(v.state.iframeUntil, t + P.iframes)
	v.state.combo, v.state.nextSwingAt = 0, 0
	v.character:SetAttribute("Blocking", false)
	ctx.stun(a, P.stun)
	hang(ctx, v, AirRules.HANG.blow)
	hang(ctx, a, P.stun)
	local way = flat(a.root.Position - v.root.Position, look(v))
	show(ctx, v, "Parry", (a.root.Position + v.root.Position) / 2, way)
	pose(ctx, v, "FeintSlip", 0.1)
	ctx.leg(v, { to = a.root.Position - UP * P.under, speed = P.speed, seconds = 0.4, look = a.character, fly = flying(v), through = true })
	ctx.later(0.09, function()
		if standing(v) and standing(a) and not CombatRules.stunned(v.state, ctx.now()) and v.channel == nil then
			ctx.leg(v, { to = a.root.Position + way * P.behind, speed = P.speed, seconds = 0.2, look = a.character, fly = flying(v), through = true, keep = 0 })
		end
	end)
	return true
end

function AirBrawl.guard(ctx: any, c: any)
	c.brawl.guardAt = ctx.now()
end

-- Dash: the stop, or the chase ----------------------------------------------------------------------------------------

local function recover(ctx: any, c: any)
	local R = AirRules.RECOVER
	local t = ctx.now()
	c.brawl.recoverAt = t + R.cooldown
	forgetThrow(c)
	noStun(ctx, c)
	c.state.busyUntil, c.state.combo, c.state.nextSwingAt = 0, 0, 0
	c.state.iframeUntil = math.max(c.state.iframeUntil, t + R.iframes)
	hang(ctx, c, R.seconds + 0.25)
	local by = c.lastHitBy
	show(ctx, c, "Dash", c.root.Position, c.root.AssemblyLinearVelocity)
	pose(ctx, c, "Brake", 0.14)
	ctx.leg(c, { dir = Vector3.zero, speed = 0, seconds = R.seconds, look = if by and standing(by) then by.character else nil, fly = flying(c), through = true, keep = 0 })
	ctx.free(c)
end

-- The way to throw somebody: into a building when one is more or less there.
local function onward(ctx: any, from: Vector3, dir: Vector3): Vector3
	if ctx.inMatch() and ctx.hooks.pickBuildings then
		for _, b in ctx.hooks.pickBuildings(from, 90, 3) do
			if b.min and b.max then
				local to = Vector3.new((b.min.X + b.max.X) / 2, math.clamp(from.Y, b.min.Y + 4, math.max(b.max.Y - 4, b.min.Y + 4)), (b.min.Z + b.max.Z) / 2) - from
				if to.Magnitude > 3 and to.Unit:Dot(dir) > 0.6 then
					return to.Unit
				end
			end
		end
	end
	return dir
end

local CHASE_SPEC = { id = "Chase", slot = "M1", speedMult = 0.4, maxTime = 2.2 }

local function again(ctx: any, c: any, v: any, mode: string, s: KitTools.Script)
	local C = AirRules.CHASE
	ctx.leg(c, { target = v.character, speed = C.speed, seconds = C.runMax + 0.5, standoff = C.standoff, fly = flying(c) })
	show(ctx, c, "Dash", c.root.Position, v.root.Position - c.root.Position)
	s.till(C.runMax, function()
		return not standing(v) or apart(c, v) <= C.standoff + 5
	end)
	if not standing(v) or apart(c, v) > C.standoff + 9 then
		return
	end
	local ends = AirRules.follow(mode)
	pose(ctx, c, if ends == "down" then "AirDown" else "AirFront", C.contact)
	s.wait(C.contact)
	ctx.leg(c, nil)
	if not standing(v) or apart(c, v) > C.keep then
		return
	end
	local at = v.root.Position
	local offset = at - c.root.Position
	local dir = if offset.Magnitude > 0.5 then offset.Unit else look(c)
	if ends == "front" then
		dir = onward(ctx, at, flat(dir, look(c)))
	end
	if ctx.hit(c, v, {
		amount = AirRules.chaseDamage(), stun = C.stun, knock = CombatRules.finalKnock(ends, dir), guardCost = 2, heavy = true, 
		melee = true, source = "chase", react = "ar_dobrar", sky = true, size = 2,
	}) then
		AirBrawl.thrown(ctx, c, v, ends)
	end
	s.wait(0.22)
end

local function along(ctx: any, c: any, v: any, s: KitTools.Script)
	local C = AirRules.CHASE
	pose(ctx, c, "Dive", 0.12, 0.9)
	ctx.leg(c, { target = v.character, speed = C.speed, seconds = 1.4, standoff = 2.8, fly = flying(c), land = true })
	local last = c.root.Position
	local down = s.till(1.2, function()
		if ctx.inMatch() and ctx.hooks.sweep and (c.root.Position - last).Magnitude > 2 then
			ctx.hooks.sweep(last, c.root.Position, 4, C.power, c.seat)
		end
		last = c.root.Position
		return not standing(v) or height(ctx, v) < 2.5 or height(ctx, c) < 2.5
	end)
	ctx.leg(c, nil)
	if not down or not standing(v) then
		return
	end
	local at = ground(ctx, v.root.Position)
	pose(ctx, c, "Landing", 0.06, 0.2)
	falls[v] = nil
	if apart(c, v) <= C.keep and ctx.hit(c, v, { amount = AirRules.chaseDamage(), stun = C.stun, guardCost = 2, heavy = true, melee = true, source = "chase", down = "back", ground = true }) then
		show(ctx, c, "Slam", at, UP, AirRules.FALL.scale * 1.15)
		smash(ctx, c, at + UP * 2, C.radius, C.power)
	end
	forgetThrow(v)
	s.wait(0.2)
end

-- The Dash of `c` had an answer to give. True: that was it.
function AirBrawl.dash(ctx: any, c: any, dir: string): boolean
	local t = ctx.now()
	local n = c.brawl
	if AirRules.canRecover(n.thrownAt, n.recoverAt, t) and c.frozen == nil and c.channel == nil and not c.character:GetAttribute("Grabbed") then
		recover(ctx, c)
		return true
	end
	local chase = n.chase
	if dir == "F" and chase and t <= chase.untilT + 0.1 and c.channel == nil and CombatRules.canAct(c.state, t) and standing(chase.on) and ctx.canDamage(c, chase.on) then
		n.chase = nil
		c.character:SetAttribute("ChaseUntil", nil)
		hang(ctx, c, 1.4)
		KitTools.perform(ctx, c, CHASE_SPEC, "Chase", function(s)
			if chase.mode == "down" then
				along(ctx, c, chase.on, s)
			else
				again(ctx, c, chase.on, chase.mode, s)
			end
		end, function()
			ctx.leg(c, nil)
			hang(ctx, c, AirRules.HANG.miss, true)
		end)
		return true
	end
	return false
end

-- The leap ------------------------------------------------------------------------------------------------------------

local LEAP_SPEC = { id = "BrawlLeap", slot = "M1", speedMult = 0.4, maxTime = 1.2 }

function AirBrawl.leap(ctx: any, c: any, model: any)
	local L = AirRules.LEAP
	local t = ctx.now()
	if typeof(model) ~= "Instance" or c.character:GetAttribute("CanFly") or flying(c) or c.channel or c.carrying or c.state.blocking then
		return
	end
	local v = ctx.all()[model]
	if v == nil or t < c.brawl.leapAt or not CombatRules.canAct(c.state, t) or not ctx.canDamage(c, v) or not AirBrawl.up(ctx, v)
		or not AirRules.canLeap(c.root.Position, look(c), v.root.Position, L.slack) or not KitTools.clear(ctx, c.root.Position, v.root.Position) then
		return
	end
	c.brawl.leapAt = t + L.cooldown
	c.character:SetAttribute("LeapAt", c.brawl.leapAt)
	show(ctx, c, "TakeOff", ground(ctx, c.root.Position), UP, 0.8)
	KitTools.perform(ctx, c, LEAP_SPEC, "BrawlLeap", function(s)
		ctx.leg(c, { target = v.character, speed = L.speed, seconds = L.seconds + 0.2, standoff = L.standoff, keep = 0 })
		s.till(L.seconds, function()
			return not standing(v) or apart(c, v) <= L.standoff + 1.8
		end)
		if standing(v) and apart(c, v) <= L.standoff + 7 then
			hang(ctx, c, AirRules.HANG.blow)
			c.state.combo = 0
		end
	end, function()
		ctx.leg(c, nil)
	end)
end

-- Upkeep ----------------------------------------------------------------------------------------------------------------

-- Who is thrown down meets the street.
function AirBrawl.step(ctx: any)
	local t = ctx.now()
	for v, f in falls do
		if t > f.untilT or not standing(v) or v.character:GetAttribute("Grabbed") or v.frozen then
			falls[v] = nil
			continue
		end
		if height(ctx, v) < 2.2 then
			falls[v] = nil
			forgetThrow(v)
			local F = AirRules.FALL
			local at = ground(ctx, v.root.Position)
			if flying(v) then
				ctx.setFlying(v, false)
			end
			show(ctx, f.by, "Slam", at, UP, F.scale)
			smash(ctx, f.by, at + UP * 1.5, F.radius, F.power)
			ctx.lay(v, F.stun, "back")
		end
	end
	for _, c in ctx.all() do
		local n = c.brawl
		if n.chase and t > n.chase.untilT + 0.1 then
			n.chase = nil
			c.character:SetAttribute("ChaseUntil", nil)
		end
		if n.thrownAt and t > n.thrownAt + AirRules.RECOVER.to then
			forgetThrow(c)
		end
	end
end

function AirBrawl.forget(c: any)
	falls[c] = nil
	c.brawl = AirBrawl.new()
	for _, name in { "ChaseUntil", "ThrownAt", "HangUntil", "LeapAt", "DownAt", "DownUntil", "DownWay", "DownLaid" } do
		c.character:SetAttribute(name, nil)
	end
end

return AirBrawl

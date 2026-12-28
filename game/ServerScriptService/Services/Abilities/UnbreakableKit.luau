--!strict
-- Unbreakable's abilities, server side: he flies at somebody, hits with the whole body and does not let go. Written with
-- the same tools as the variants' (VariantKit.tools): short scripts, the client only flies the body and draws.
--   orbit       a hook that sends up (street) or a spinning punch that sends away (air)
--   pursuit     goes after somebody and rams them; the key again: one more blow. A dash leaves him going past
--   express     grabs and gives back: dragged and punched up (street), carried round a curve and down (air)
--   relentless  the special: one target, from hand to hand, until the asphalt
-- `spec.low` = the form with the feet on the ground (AbilityKit `street`, VariantKit.form).
-- A full bar (Passives "momentum") goes into the first strong blow of Q, E or R that lands.

local Combat = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Combat")
local GrabPaths = require(Combat:WaitForChild("GrabPaths"))
local Passives = require(Combat:WaitForChild("Passives"))
local UnbreakableRules = require(Combat:WaitForChild("UnbreakableRules"))
local Grab = require(script.Parent:WaitForChild("Grab"))
local KitTools = require(script.Parent:WaitForChild("KitTools"))
local Tools = require(script.Parent:WaitForChild("VariantKit")).tools

local UnbreakableKit = {}

local standing, flat, choose, height = KitTools.standing, KitTools.flat, KitTools.choose, KitTools.height
local flying, look, apart, towards, pose, show, smash, plough, strike, front = Tools.flying, Tools.look, Tools.apart, Tools.towards, Tools.pose, Tools.show, Tools.smash, Tools.plough, Tools.strike, Tools.front
local ahead, around, groundBelow, reach, hold = Tools.ahead, Tools.around, Tools.groundBelow, Tools.reach, Tools.hold
type Script = KitTools.Script
type Run = { got: boolean }

local UP = Vector3.yAxis
local CLOSE = Tools.CLOSE

-- VariantKit's play, and what a strong move that caught nobody takes from the bar.
local function play(ctx: any, c: any, spec: any, kind: string, body: (Script, Run) -> (), extra: { [string]: any }?)
	Tools.play(ctx, c, spec, kind, function(s: Script, run: Run)
		body(s, run)
		if not run.got and spec.slot ~= "G" then
			ctx.missed(c)
		end
	end, extra)
end

-- The strong blow of a move. With the bar full it goes through a guard, further, and pushes away whoever else is near.
local function heavy(ctx: any, c: any, spec: any, v: any, dir: Vector3, knock: Vector3, damage: number, sure: boolean?): boolean
	local at = v.root.Position
	local full = c.memo.momentum >= 0.999
	if not strike(ctx, c, spec, v, { damage = damage, stun = spec.stun, knock = if full then knock * Passives.MOMENTUM.knock else knock, heavy = true, ragdoll = true, sure = sure or full, guard = 2 }) then
		return false
	end
	show(ctx, c, "Launch", at, dir, if full then 1.5 else 1.1)
	if full then
		ctx.spend(c)
		show(ctx, c, "Wreck", at, dir, 0.8)
		for _, o in around(ctx, c, at, Passives.MOMENTUM.shove) do
			if o ~= v then -- only pushed: the bar never adds damage
				ctx.shove(o, { vel = flat(o.root.Position - at, dir) * 46 + UP * 10, ragdoll = false, hold = nil, face = at, seconds = 0.35, air = false })
			end
		end
	end
	smash(ctx, c, at + dir * 2, spec.breakRadius or 4, (spec.destroy or 35) * (if full then 1.35 else 1))
	return true
end

-- Quebra-órbita -----------------------------------------------------------------------------------------------------

local function orbit(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "Orbit", function(s, run)
		local v = choose(ctx, c, spec.range, 0.4, 10)
		if v then
			ctx.leg(c, { target = v.character, speed = spec.speed, seconds = spec.contact, standoff = 3 })
		else
			ctx.leg(c, { dir = if flying(c) then c.aim else look(c), speed = 40, seconds = 0.2 })
		end
		s.wait(spec.contact)
		ctx.leg(c, nil)
		local struck: { [any]: boolean } = {}
		for _, o in ahead(ctx, c, spec.reach, 0.35, v) do
			struck[o] = true
			local dir = towards(c, o)
			local grounded = height(ctx, o) < 4
			local way = if spec.low then UP else if flying(c) then (o.root.Position - c.root.Position).Unit else dir
			local under = groundBelow(ctx, o.root.Position)
			if heavy(ctx, c, spec, o, way, (if spec.low then dir else way) * spec.knock + UP * spec.lift, spec.damage) then
				run.got = true
				if spec.low and grounded then -- the street under them gives
					show(ctx, c, "Slam", under, UP, 0.6)
					for _, near in around(ctx, c, under + UP * 3, spec.wave) do
						if not struck[near] and height(ctx, near) < 4 then
							struck[near] = true
							strike(ctx, c, spec, near, { damage = spec.damage * 0.3, stun = 0.45, knock = flat(near.root.Position - under, dir) * 30 + UP * 12 })
						end
					end
				end
			end
		end
		s.wait(if run.got then spec.outro else spec.missOutro)
	end)
end

-- Perseguição implacável --------------------------------------------------------------------------------------------

-- Turns after its target only so fast, and not at all in the last studs: whoever dashes then sees him go by.
local function pursuit(ctx: any, c: any, spec: any)
	local again = false
	play(ctx, c, spec, "PursuitStart", function(s, run)
		s.wait(spec.contact)
		local v = choose(ctx, c, spec.range, 0.55, 12)
		local dir = if v then (v.root.Position - c.root.Position).Unit else c.aim
		local low = spec.low and (v == nil or height(ctx, v) < 5)
		if low then
			dir = flat(dir, look(c))
		end
		c.character:SetAttribute("Channel", if low then "PursuitLow" else "Pursuit")
		show(ctx, c, "Dash", c.root.Position, dir)
		local last, turned = c.root.Position, s.clock()
		local met: any = nil
		local gone = false -- too close to turn any more
		ctx.leg(c, { dir = dir, speed = spec.speed, seconds = 0.4, fly = not low })
		s.till(spec.runMax, function()
			local t = s.clock()
			if v and standing(v) and not gone and t - turned >= 0.06 then
				local to = v.root.Position - c.root.Position
				gone = to.Magnitude < spec.commit * spec.speed
				dir = UnbreakableRules.turn(dir, if low then flat(to, dir) else to.Unit, spec.turn * (t - turned))
				turned = t
				ctx.leg(c, { dir = dir, speed = spec.speed, seconds = 0.4, fly = not low })
			elseif t - turned >= 0.25 then
				turned = t
				ctx.leg(c, { dir = dir, speed = spec.speed, seconds = 0.4, fly = not low })
			end
			plough(ctx, c, last, c.root.Position, spec.destroy)
			last = c.root.Position
			for _, o in around(ctx, c, c.root.Position + dir * 2, spec.width) do
				met = if o == v or met == nil then o else met
			end
			return met ~= nil or (gone and v ~= nil and (v.root.Position - c.root.Position):Dot(dir) < -4)
		end)
		if met and standing(met) then
			pose(ctx, c, if low then "PursuitShoulder" else "PursuitBody", 0.083)
			ctx.leg(c, { target = met.character, speed = 90, seconds = 0.3, standoff = 2.9 })
			s.wait(0.083)
			local at = met.root.Position
			local full = c.memo.momentum >= 0.999
			if apart(c, met) <= 9 and strike(ctx, c, spec, met, { damage = spec.damage, stun = spec.stun, hold = front(c, met) + dir * 2, air = not low, heavy = true, guard = 2, sure = full, react = if low then "dobrar" else "ar_dobrar" }) then
				run.got = true
				again = false
				if c.channel then
					c.channel.open = ctx.now() + 0.18 -- for the bots: the key counts from here
				end
				show(ctx, c, "Launch", at, dir, 0.9)
				if full then
					ctx.spend(c)
					show(ctx, c, "Wreck", at, dir, 0.8)
				end
			end
		end
		if not run.got then -- he goes on until the feet hold (or the air does)
			pose(ctx, c, if low then "PursuitSkid" else "Brake", 0.166)
			ctx.leg(c, { dir = dir, speed = spec.speed * 0.45, seconds = spec.carry, keep = 0.1 })
			s.wait(spec.carry + spec.missOutro)
			return
		end
		if s.till(spec.again, function()
			return again or not standing(met)
		end) and standing(met) then
			pose(ctx, c, if low then "PursuitExtra" else "PursuitExtraAir", spec.extraContact)
			ctx.leg(c, { target = met.character, speed = 95, seconds = spec.extraContact, standoff = 3 })
			s.wait(spec.extraContact)
			ctx.leg(c, nil)
			if standing(met) and apart(c, met) <= CLOSE + 2 then
				local way = towards(c, met)
				local at = met.root.Position
				if strike(ctx, c, spec, met, { damage = spec.extraDamage, stun = 0.8, knock = way * spec.knock + UP * spec.lift, heavy = true, ragdoll = true, guard = 1 }) then
					show(ctx, c, "Launch", at, way)
				end
			end
		end
		s.wait(spec.outro)
	end, {
		recast = function()
			again = true
		end,
	})
end

-- Devolução expressa ------------------------------------------------------------------------------------------------

local function express(ctx: any, c: any, spec: any)
	local fast = UnbreakableRules.rush(c.root.AssemblyLinearVelocity.Magnitude, spec.rush) -- how fast he was coming when he opened the arms
	play(ctx, c, spec, "Express", function(s, run)
		s.wait(spec.contact) -- both arms open: any blow stops him here (fragile)
		local v = choose(ctx, c, spec.range, 0.45, 10)
		if v == nil then
			ctx.leg(c, { dir = if flying(c) then c.aim else look(c), speed = 60, seconds = 0.15 })
			s.wait(spec.missOutro)
			return
		end
		local low = spec.low and height(ctx, v) < 5
		if not reach(ctx, c, s, v, spec.speed, spec.runMax, 2.8, not low) or not hold(ctx, c, v, if low then "scrape" else "clinch", spec.carry + 1) then
			ctx.leg(c, nil)
			s.wait(spec.missOutro)
			return
		end
		run.got = true
		if c.channel then
			c.channel.fragile = nil
		end
		show(ctx, c, "Catch", v.root.Position)
		c.character:SetAttribute("Channel", if low then "Drag" else "Curve")
		local dir = if low then flat(c.aim, look(c)) else look(c)
		local side = if c.root.CFrame.RightVector:Dot(c.aim) >= 0 then 1 else -1
		local from, last, said = s.clock(), c.root.Position, -1
		local params = KitTools.cityOnly(ctx)
		if low then
			ctx.leg(c, { dir = dir, speed = spec.carrySpeed, seconds = spec.carry + 0.1, keep = 0.3 })
		end
		s.till(spec.carry, function()
			local t = s.clock() - from
			if low then
				if workspace:Raycast(c.root.Position, dir * 6, params) then
					return true -- a wall: up from here
				end
			elseif t - said > 0.055 then
				said = t
				ctx.leg(c, { dir = UnbreakableRules.curve(dir, side, t / spec.carry), speed = spec.carrySpeed, seconds = 0.3, fly = true })
			end
			plough(ctx, c, last, c.root.Position, spec.destroy)
			last = c.root.Position
			return not standing(v)
		end)
		local path = if low then "yank" else "hurl"
		v.character:SetAttribute("GrabPath", path)
		pose(ctx, c, if low then "ExpressUp" else "ExpressDown", spec.throwContact)
		ctx.leg(c, { dir = if low then dir else UP, speed = if low then 14 else 12, seconds = spec.throwContact })
		s.wait(spec.throwContact)
		ctx.leg(c, nil)
		Grab.drop(v)
		if standing(v) then
			local way = look(c)
			local gift = spec.damage * (1 + spec.boost * fast)
			local strong = 1 + 0.25 * fast
			heavy(ctx, c, spec, v, (way * 0.35 + UP * math.sign(spec.lift)).Unit, (way * spec.knock + UP * (if low then math.abs(spec.lift) else spec.lift)) * strong, gift, true)
		end
		s.wait(spec.outro)
	end, { fragile = true })
end

-- Não vou parar! ----------------------------------------------------------------------------------------------------

-- Both go down together and the street takes it.
local function crash(ctx: any, c: any, s: Script, spec: any, v: any, dir: Vector3, contact: number)
	pose(ctx, c, "RelentlessFinish", contact)
	ctx.leg(c, { target = v.character, speed = spec.dive, seconds = contact + 0.4, standoff = 2.6, fly = true })
	s.wait(contact * 0.7)
	s.till(0.5, function()
		return not standing(v) or apart(c, v) <= CLOSE
	end)
	if not standing(v) or apart(c, v) > spec.keep then
		return
	end
	show(ctx, c, "Launch", v.root.Position, dir * 0.2 - UP, 1.5)
	if Grab.take(ctx, c, v, 1.4, CFrame.new(0, -1.7, -2.2) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.rad(74), 0, 0)) then
		local ground = groundBelow(ctx, v.root.Position)
		pose(ctx, c, "RelentlessFinish", 0.1, 1)
		ctx.leg(c, { to = ground + UP * 4, speed = spec.dive, seconds = 1.2, fly = true, land = true })
		s.till(1.1, function()
			return c.root.Position.Y - ground.Y < 9
		end)
		Grab.drop(v)
	end
	local at = groundBelow(ctx, v.root.Position)
	show(ctx, c, "Slam", at, UP, 1.6)
	strike(ctx, c, spec, v, { damage = spec.finalDamage, stun = spec.stun, knock = dir * 36 + UP * 32, heavy = true, ragdoll = true, sure = true })
	for _, o in around(ctx, c, at, spec.radius) do
		if o ~= v then
			strike(ctx, c, spec, o, { damage = spec.finalDamage * 0.4, stun = 0.8, knock = flat(o.root.Position - at, dir) * 66 + UP * 24, heavy = true, ragdoll = true, guard = 2 })
		end
	end
	smash(ctx, c, at + UP * 2, spec.breakRadius, spec.destroy)
	s.wait(spec.outro)
end

local function relentless(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "Relentless", function(s, run)
		s.wait(spec.contact)
		local v = choose(ctx, c, spec.range, 0.35, 16)
		if v == nil then
			s.wait(0.3)
			return
		end
		local low = spec.low and height(ctx, v) < 5
		c.character:SetAttribute("Channel", if low then "PursuitLow" else "Pursuit")
		show(ctx, c, "Dash", c.root.Position, towards(c, v))
		if not reach(ctx, c, s, v, spec.speed, spec.runMax, nil, not low) then
			return
		end
		c.character:SetAttribute("Channel", "Relentless")
		local function blow(name: string, contact: number, more: { [string]: any }): boolean
			pose(ctx, c, name, contact)
			s.wait(contact)
			if not standing(v) or apart(c, v) > spec.keep then
				return false
			end
			local at = v.root.Position
			local b: any = { damage = spec.damage, stun = 1, guard = 1, air = not low }
			for k, x in more do
				b[k] = x
			end
			b.hold = if b.knock then nil else front(c, v)
			strike(ctx, c, spec, v, b)
			show(ctx, c, if b.knock then "Launch" else "Punch", at, towards(c, v), 1.1)
			run.got = true
			return true
		end
		local function chase(speed: number, limit: number)
			ctx.leg(c, { target = v.character, speed = speed, seconds = spec.maxTime, fly = not low })
			s.till(limit, function()
				return not standing(v) or apart(c, v) <= CLOSE
			end)
		end
		-- takes hold for one spin and lets go at the end of it
		local function spin(path: string, clip: string, knock: Vector3): boolean
			if not standing(v) or apart(c, v) > spec.keep or not hold(ctx, c, v, path, 1.1) then
				return false
			end
			ctx.leg(c, nil)
			show(ctx, c, "Catch", v.root.Position)
			local seconds = GrabPaths.seconds(path)
			pose(ctx, c, clip, seconds)
			s.wait(seconds)
			Grab.drop(v)
			if not standing(v) then
				return false
			end
			strike(ctx, c, spec, v, { damage = spec.damage, stun = 1.4, knock = knock, heavy = true, sure = true })
			show(ctx, c, "Launch", v.root.Position, knock.Unit, 1.3)
			return true
		end
		local dir = towards(c, v)
		if low then
			-- the shoulder, after them, two punches, once round, up, and down on top of them
			if not blow("PursuitShoulder", 0.083, { knock = dir * 54, stands = true, heavy = true }) then
				return
			end
			s.wait(0.12)
			chase(spec.speed, 0.4)
			if not blow("RushPunch1", 0.133, {}) then
				return
			end
			s.wait(0.05)
			if not blow("RushPunch2", 0.133, {}) then
				return
			end
			s.wait(0.05)
			if not spin("spin", "RelentlessSpin", UP * spec.toss + dir * 6) then
				return
			end
			s.wait(0.2)
		else
			-- punches on the way in, past them, the back, up by the collar, once round, down, and after them
			ctx.leg(c, { target = v.character, speed = 90, seconds = spec.maxTime, fly = true })
			for i = 1, 2 do
				if not blow(`AirBlow{i}`, 0.117, { damage = spec.damage * 0.75 }) then
					return
				end
				s.wait(0.05)
			end
			dir = towards(c, v)
			show(ctx, c, "Dash", c.root.Position, dir)
			ctx.leg(c, { to = v.root.Position + dir * 6 + UP * 1.5, speed = 190, seconds = 0.3, fly = true })
			s.wait(0.11)
			ctx.leg(c, { target = v.character, speed = 120, seconds = spec.maxTime, fly = true })
			if not blow("RelentlessBehind", 0.15, {}) then
				return
			end
			s.wait(0.06)
			if not standing(v) or not hold(ctx, c, v, "collar", 2.2) then
				return
			end
			show(ctx, c, "Catch", v.root.Position)
			c.character:SetAttribute("Channel", "Climb")
			ctx.leg(c, { dir = (UP * 3 + look(c)).Unit, speed = 120, seconds = 0.45, fly = true })
			s.wait(0.42)
			Grab.drop(v)
			c.character:SetAttribute("Channel", "Relentless")
			dir = look(c)
			if not spin("spin_down", "RelentlessSpinAir", dir * 10 - UP * 95) then
				return
			end
			s.wait(0.1)
			c.character:SetAttribute("Channel", "Plunge")
			ctx.leg(c, { target = v.character, speed = spec.dive, seconds = 1, standoff = 2.6, fly = true })
			local seen = 0
			s.till(0.55, function()
				if s.clock() - seen > 0.16 and standing(v) and apart(c, v) < CLOSE then
					seen = s.clock()
					strike(ctx, c, spec, v, { damage = spec.damage * 0.4, stun = 1, sure = true })
					show(ctx, c, "Punch", v.root.Position, -UP)
				end
				return not standing(v) or height(ctx, v) < 12
			end)
			c.character:SetAttribute("Channel", "Relentless")
		end
		crash(ctx, c, s, spec, v, dir, if low then 0.36 else 0.2)
	end)
end

UnbreakableKit.run = { orbit = orbit, pursuit = pursuit, express = express, relentless = relentless } :: { [string]: (any, any, any, Vector3) -> () }

return UnbreakableKit

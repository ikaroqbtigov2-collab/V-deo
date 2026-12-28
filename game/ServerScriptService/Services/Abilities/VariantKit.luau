--!strict
-- The variants' abilities, server side (docs/MOVESETS_VARIANTES.md). Each one is a short script (KitTools.perform):
-- what the body does (ctx.leg), when a blow lands and what it breaks. The client flies the body, plays the clips and
-- draws (VariantController); the server decides whom, when and how much.
--   Calvo        flurry riposte skybreak supremacy     combos and answers
--   Prisioneiro  wreck debris meteorfall ruin          slow, heavy, breaks the city
--   Mascarado    swoop zigzag snatch hunt              never stands still
--   Invasor      feint quake intercept dominion        reads the fight, brings fliers down
-- With the feet on the ground the ones made for the sky change (VariantKit.form, AbilityKit `street`):
--   skybreak -> hoist   meteorfall -> charge   swoop -> sweep   intercept -> capture   snatch -> haul
--   hunt and dominion run from one to the next instead of flying (spec.low)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Combat = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Combat")
local AbilityKit = require(Combat:WaitForChild("AbilityKit"))
local CombatRules = require(Combat:WaitForChild("CombatRules"))
local GrabPaths = require(Combat:WaitForChild("GrabPaths"))
local LegRules = require(Combat:WaitForChild("LegRules"))
local Grab = require(script.Parent:WaitForChild("Grab"))
local KitTools = require(script.Parent:WaitForChild("KitTools"))
local Projectiles = require(script.Parent:WaitForChild("Projectiles"))

local VariantKit = {}

local standing, flat, choose, height = KitTools.standing, KitTools.flat, KitTools.choose, KitTools.height
type Script = KitTools.Script

local rng = Random.new()
local UP = Vector3.yAxis
local CLOSE = LegRules.STANDOFF + 2.8 -- studs: near enough for the blow that follows a run
local IN_HANDS = CFrame.new(0, 0.3, -2.4) * CFrame.Angles(0, math.pi, 0) -- held in front, face to face

local function flying(c: any): boolean
	return c.character:GetAttribute("Flying") == true
end

local function look(c: any): Vector3
	return flat(c.root.CFrame.LookVector, Vector3.new(0, 0, -1))
end

local function apart(c: any, v: any): number
	return (v.root.Position - c.root.Position).Magnitude
end

-- From one to the other, flat; the way it faces when they are in the same place.
local function towards(c: any, v: any): Vector3
	return flat(v.root.Position - c.root.Position, look(c))
end

local function pose(ctx: any, c: any, name: string, contact: number, hold: number?)
	ctx.fx("Pose", { who = c.character, pose = name, contact = contact, hold = hold })
end

-- A drawing on every client (VariantController), with its sound and its shake.
local function show(ctx: any, c: any, name: string, pos: Vector3, dir: Vector3?, scale: number?, more: { [string]: any }?)
	local p: any = more or {}
	p.who, p.name, p.pos, p.dir, p.scale = c.character, name, pos, dir, scale
	ctx.fx("VariantFx", p)
end

local function smash(ctx: any, c: any, pos: Vector3, radius: number, power: number)
	if ctx.inMatch() and ctx.hooks.impact then
		ctx.hooks.impact(pos, radius, power, c.seat)
	end
end

-- What a fast body goes through on its way.
local function plough(ctx: any, c: any, from: Vector3, to: Vector3, power: number)
	if ctx.inMatch() and ctx.hooks.sweep and (to - from).Magnitude > 2 then
		ctx.hooks.sweep(from, to, 4, power, c.seat)
	end
end

local function topple(ctx: any, c: any, range: number)
	if ctx.inMatch() and ctx.hooks.pickBuildings and ctx.hooks.demolish then
		local near = ctx.hooks.pickBuildings(c.root.Position, range, 1)[1]
		if near then
			ctx.hooks.demolish(near.model, c.seat)
		end
	end
end

type Blow = { damage: number, stun: number, knock: Vector3?, hold: Vector3?, air: boolean?, heavy: boolean?, ragdoll: boolean?, guard: number?, sure: boolean?, down: string?, laid: boolean?, react: string?, stands: boolean? }

-- One blow by hand. `sure`: it goes through a block (it came out of a hold or closes a special).
local function strike(ctx: any, c: any, spec: any, v: any, b: Blow): boolean
	return ctx.hit(c, v, {
		amount = b.damage, stun = b.stun, knock = b.knock, hold = b.hold, air = b.air, heavy = b.heavy, ragdoll = b.ragdoll,
		guardCost = if b.sure then 100 else b.guard or 1, melee = true, source = spec.id,
		down = b.down, laid = b.laid, react = b.react, stands = b.stands,
	})
end

-- The place right in front of `c` where a combo keeps whoever it hits.
local function front(c: any, v: any): Vector3
	local offset = v.root.Position - c.root.Position
	return CombatRules.holdPoint(c.root.Position, if offset.Magnitude > 0.5 then offset.Unit else c.root.CFrame.LookVector)
end

-- Everybody in front, `v` included when it is near.
local function ahead(ctx: any, c: any, range: number, cone: number, v: any?): { any }
	local out = {}
	local way = if v and standing(v) then towards(c, v) else look(c)
	for _, o in ctx.all() do
		if ctx.canDamage(c, o) then
			local offset = o.root.Position - c.root.Position
			local d = offset.Magnitude
			if d <= range and (o == v or d < 3 or offset.Unit:Dot(way) > cone) then
				table.insert(out, o)
			end
		end
	end
	return out
end

local function around(ctx: any, c: any, pos: Vector3, range: number): { any }
	local out = {}
	for _, o in ctx.all() do
		if ctx.canDamage(c, o) and (o.root.Position - pos).Magnitude <= range then
			table.insert(out, o)
		end
	end
	return out
end

local function groundBelow(ctx: any, pos: Vector3): Vector3
	local hit = Workspace:Raycast(pos + UP, Vector3.new(0, -400, 0), KitTools.cityOnly(ctx))
	return if hit then hit.Position else pos - Vector3.new(0, 3, 0)
end

-- Where a dive lands: under the enemy it looks at, or the ground the aim marks.
local function landingPlace(ctx: any, c: any, range: number): Vector3
	local v = choose(ctx, c, range, 0.93, nil)
	return if v then groundBelow(ctx, v.root.Position) else KitTools.groundTarget(ctx, c, range)
end

-- Runs one move: lets go of everything and stops the body however it ends. `got` = it caught or hurt somebody.
type Run = { got: boolean }
local function play(ctx: any, c: any, spec: any, kind: string, body: (Script, Run) -> (), extra: { [string]: any }?)
	local run: Run = { got = false }
	KitTools.perform(ctx, c, spec, kind, function(s)
		body(s, run)
	end, function(_reason: string)
		ctx.leg(c, nil)
		Grab.release(c)
		if not run.got then
			if spec.refund then
				ctx.charge(c, spec.refund) -- the special found nobody: part of the charge comes back
			end
			ctx.cooldown(c, spec.slot, spec.missCooldown or spec.cooldown)
		else
			ctx.cooldown(c, spec.slot, spec.cooldown)
		end
	end, extra)
end

-- Goes to `v` and says whether it got there.
local function reach(ctx: any, c: any, s: Script, v: any, speed: number, limit: number, standoff: number?, fly: boolean?): boolean
	ctx.leg(c, { target = v.character, speed = speed, seconds = limit + 0.6, standoff = standoff, fly = fly })
	local near = (standoff or LegRules.STANDOFF) + 2.8
	return s.till(limit, function()
		return not standing(v) or apart(c, v) <= near
	end) and standing(v)
end

-- Takes hold of somebody and moves them along a path (GrabPaths) while the hands do the rest.
local function hold(ctx: any, c: any, v: any, path: string, seconds: number): boolean
	if not Grab.take(ctx, c, v, seconds, GrabPaths.at(path, 0)) then
		return false
	end
	v.character:SetAttribute("GrabPose", GrabPaths.PATHS[path].pose)
	v.character:SetAttribute("GrabPath", path)
	return true
end

-- Puts them down where the path ends: lying there, the root upright again under the body.
local function putDown(ctx: any, c: any, v: any, path: string): Vector3
	local at = (c.root.CFrame * GrabPaths.at(path, GrabPaths.seconds(path))).Position
	local ground = groundBelow(ctx, Vector3.new(at.X, c.root.Position.Y, at.Z))
	Grab.drop(v)
	local pos = Vector3.new(at.X, ground.Y + 3, at.Z)
	if standing(v) then
		v.root.AssemblyLinearVelocity = Vector3.zero
		v.root.CFrame = CFrame.lookAt(pos, pos - look(c))
	end
	return ground
end

-- What the street does to those standing next to somebody slammed into it.
local function shakeOff(ctx: any, c: any, spec: any, v: any, at: Vector3)
	for _, o in around(ctx, c, at, spec.radius) do
		if o ~= v and height(ctx, o) < 5 then
			strike(ctx, c, spec, o, { damage = spec.damage * 0.35, stun = 0.5, knock = flat(o.root.Position - at, look(c)) * 34 + UP * 14, guard = 1 })
		end
	end
	smash(ctx, c, at + UP * 1.5, spec.breakRadius, spec.destroy)
end

-- Calvo ------------------------------------------------------------------------------------------------------------

-- Four punches and a kick that throws.
local function flurry(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "Flurry", function(s, run)
		local v = choose(ctx, c, spec.range, 0.35, 10)
		if v then
			ctx.leg(c, { target = v.character, speed = spec.speed, seconds = spec.maxTime })
			s.till(0.25, function()
				return apart(c, v) <= CLOSE
			end)
		else
			ctx.leg(c, { dir = look(c), speed = 34, seconds = 0.2 })
		end
		local missed = 0
		for i = 1, spec.blows do
			if i > 1 then
				pose(ctx, c, `Flurry{(i - 1) % 2 + 1}`, spec.blowContact)
			end
			s.wait(spec.blowContact)
			local met = false
			for _, o in ahead(ctx, c, spec.reach, 0.3, v) do
				local at = o.root.Position
				if strike(ctx, c, spec, o, { damage = spec.damage, stun = 0.6, hold = front(c, o), air = flying(c) or flying(o) }) then
					met = true
					show(ctx, c, "Punch", at, towards(c, o))
				end
			end
			missed = if met then 0 else missed + 1
			run.got = run.got or met
			if missed >= 2 then
				return -- swinging at nobody: it stops there
			end
			s.wait(spec.gap)
		end
		pose(ctx, c, "FlurryKick", spec.kickContact)
		s.wait(spec.kickContact)
		ctx.leg(c, nil)
		for _, o in ahead(ctx, c, spec.reach + 1, 0.2, v) do
			local dir = towards(c, o)
			local at = o.root.Position
			if strike(ctx, c, spec, o, { damage = spec.kickDamage, stun = spec.stun, knock = dir * spec.knock + UP * spec.lift, heavy = true, ragdoll = true, guard = 2 }) then
				show(ctx, c, "Launch", at, dir + UP * 0.25)
			end
		end
		smash(ctx, c, c.root.Position + look(c) * 5, spec.breakRadius, spec.destroy)
		s.wait(spec.outro)
	end)
end

-- Waits with the guard up; the next blow by hand does nothing to him and is answered on the spot.
local function riposte(ctx: any, c: any, spec: any)
	local from: any = nil
	play(ctx, c, spec, "Riposte", function(s, run)
		if not s.till(spec.duration, function()
			return from ~= nil
		end) then
			return
		end
		run.got = true
		c.state.iframeUntil = math.max(c.state.iframeUntil, ctx.now() + 0.3)
		c.character:SetAttribute("Channel", "Answer")
		ctx.stun(from, spec.answerAt + 0.5)
		show(ctx, c, "Parry", (c.root.Position + from.root.Position) / 2, towards(c, from))
		pose(ctx, c, "RiposteAnswer", spec.answerAt)
		ctx.leg(c, { target = from.character, speed = 95, seconds = spec.answerAt + 0.1 })
		s.wait(spec.answerAt)
		ctx.leg(c, nil)
		if standing(from) and apart(c, from) <= spec.reach then
			local dir = towards(c, from)
			local at = from.root.Position
			if strike(ctx, c, spec, from, { damage = spec.damage, stun = spec.stun, knock = dir * spec.knock + UP * spec.lift, heavy = true, ragdoll = true, sure = true }) then
				show(ctx, c, "Launch", at, dir)
			end
		end
		s.wait(spec.outro)
	end, {
		guard = function(a: any, o: any): boolean -- CombatService asks before anything of the blow happens
			if o.melee and from == nil and apart(c, a) <= spec.guardReach then
				from = a
			end
			return o.melee == true and from == a
		end,
	})
end

-- Catches, throws up and is there before it comes down.
local function skybreak(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "Skybreak", function(s, run)
		local v = choose(ctx, c, spec.range, 0.4, 10)
		if v == nil then
			ctx.leg(c, { dir = look(c), speed = 60, seconds = 0.18 })
			s.wait(0.45)
			return
		end
		if not reach(ctx, c, s, v, spec.speed, spec.runMax, 2.6) or not Grab.take(ctx, c, v, 1.2, IN_HANDS) then
			s.wait(0.3)
			return
		end
		run.got = true
		ctx.leg(c, nil)
		show(ctx, c, "Catch", v.root.Position)
		s.wait(0.12)
		pose(ctx, c, "SkyToss", 0.2)
		s.wait(0.2)
		Grab.drop(v)
		strike(ctx, c, spec, v, { damage = spec.tossDamage, stun = 1.3, knock = UP * spec.toss, heavy = true, sure = true })
		show(ctx, c, "Launch", v.root.Position, UP)
		s.wait(0.24)
		pose(ctx, c, "SkySlam", 0.42)
		ctx.leg(c, { target = v.character, speed = 175, seconds = 1, standoff = 2.8, fly = true })
		s.wait(0.42)
		s.till(0.35, function()
			return apart(c, v) <= CLOSE
		end)
		ctx.leg(c, nil)
		if standing(v) and apart(c, v) <= spec.reach then
			local dir = towards(c, v)
			local at = v.root.Position
			if strike(ctx, c, spec, v, { damage = spec.damage, stun = spec.stun, knock = dir * spec.knock - UP * spec.drop, heavy = true, ragdoll = true, sure = true }) then
				show(ctx, c, "Launch", at, dir * 0.4 - UP, 1.2)
			end
		end
		s.wait(spec.outro)
	end)
end

-- The same key on the street: over the head and into the ground.
local function hoist(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "Hoist", function(s, run)
		local v = choose(ctx, c, spec.range, 0.4, 10)
		if v == nil then
			ctx.leg(c, { dir = look(c), speed = 60, seconds = 0.18 })
			s.wait(0.45)
			return
		end
		if not reach(ctx, c, s, v, spec.speed, spec.runMax, 2.8) or not hold(ctx, c, v, "hoist", 1.4) then
			s.wait(0.3)
			return
		end
		run.got = true
		ctx.leg(c, nil)
		local seconds = GrabPaths.seconds("hoist")
		show(ctx, c, "Catch", v.root.Position)
		pose(ctx, c, "Hoist", seconds)
		s.wait(seconds)
		local at = putDown(ctx, c, v, "hoist")
		strike(ctx, c, spec, v, { damage = spec.damage, stun = spec.stun, heavy = true, sure = true, down = "back", laid = true })
		show(ctx, c, "Slam", at, UP, 1.3)
		shakeOff(ctx, c, spec, v, at)
		s.wait(spec.outro)
	end)
end

-- The special: on the ground, up in the air, and one blow that takes both back to the street.
local function supremacy(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "Supremacy", function(s, run)
		s.wait(spec.contact)
		local v = choose(ctx, c, spec.range, 0.35, 16)
		if v == nil then
			s.wait(0.3)
			return
		end
		pose(ctx, c, "SupremacyRun", 0.1, spec.runMax)
		if not reach(ctx, c, s, v, spec.speed, spec.runMax) then
			return
		end
		ctx.leg(c, { target = v.character, speed = 90, seconds = spec.maxTime })
		local function blow(name: string, contact: number, damage: number, air: boolean): boolean
			pose(ctx, c, name, contact)
			s.wait(contact)
			if not standing(v) or apart(c, v) > spec.keep then
				return false
			end
			local at = v.root.Position
			strike(ctx, c, spec, v, { damage = damage, stun = 0.9, hold = front(c, v), air = air, guard = 1 })
			show(ctx, c, "Punch", at, towards(c, v), 1.1)
			run.got = true
			return true
		end
		for i = 1, spec.ground do
			if not blow(`Flurry{(i - 1) % 2 + 1}`, 0.11, spec.damage, flying(c)) then
				return
			end
			s.wait(0.07)
		end
		pose(ctx, c, "SkyToss", 0.2)
		s.wait(0.2)
		if not standing(v) or apart(c, v) > spec.keep then
			return
		end
		strike(ctx, c, spec, v, { damage = spec.damage, stun = 1.3, knock = UP * spec.toss, heavy = true, sure = true })
		show(ctx, c, "Launch", v.root.Position, UP, 1.2)
		s.wait(0.22)
		ctx.leg(c, { target = v.character, speed = 180, seconds = spec.maxTime, fly = true })
		s.till(0.6, function()
			return apart(c, v) <= CLOSE
		end)
		for i = 1, spec.air do
			if not blow(`AirBlow{(i - 1) % 2 + 1}`, 0.12, spec.damage, true) then
				return
			end
			s.wait(0.08)
		end
		pose(ctx, c, "SkySlam", 0.36)
		s.wait(0.36)
		if not standing(v) or apart(c, v) > spec.keep then
			return
		end
		local dir = towards(c, v)
		show(ctx, c, "Launch", v.root.Position, dir * 0.2 - UP, 1.5)
		if Grab.take(ctx, c, v, 1.2, CFrame.new(0, -1.6, -2) * CFrame.Angles(math.rad(-70), 0, 0)) then -- down with it
			local ground = groundBelow(ctx, v.root.Position)
			pose(ctx, c, "Dive", 0.1, 1)
			ctx.leg(c, { to = ground + UP * 4, speed = spec.dive, seconds = 1.2, fly = true, land = true })
			s.till(1.1, function()
				return c.root.Position.Y - ground.Y < 9
			end)
			Grab.drop(v)
		end
		local at = groundBelow(ctx, v.root.Position)
		show(ctx, c, "Slam", at, UP, 1.6)
		pose(ctx, c, "Landing", 0.06, 0.4)
		strike(ctx, c, spec, v, { damage = spec.finalDamage, stun = spec.stun, knock = dir * 40 + UP * 34, heavy = true, ragdoll = true, sure = true })
		for _, o in around(ctx, c, at, spec.radius) do
			if o ~= v then
				strike(ctx, c, spec, o, { damage = spec.finalDamage * 0.4, stun = 0.8, knock = flat(o.root.Position - at, dir) * 70 + UP * 26, heavy = true, ragdoll = true, guard = 2 })
			end
		end
		smash(ctx, c, at + UP * 2, spec.breakRadius, spec.destroy)
		s.wait(spec.outro)
	end)
end

-- Prisioneiro ------------------------------------------------------------------------------------------------------

-- All the weight in one punch; the air in front of it bursts.
local function wreck(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "Wreck", function(s, run)
		s.wait(spec.contact - 0.12)
		local v = choose(ctx, c, spec.radius + 8, 0.5, 8)
		local dir = if v then towards(c, v) else flat(c.aim, look(c))
		if flying(c) and v then
			dir = (v.root.Position - c.root.Position).Unit
		end
		ctx.leg(c, { dir = dir, speed = spec.step, seconds = 0.14 })
		s.wait(0.12)
		local at = c.root.Position + dir * (spec.offset + 1)
		show(ctx, c, "Wreck", at, dir, 1)
		for _, o in around(ctx, c, at, spec.radius) do
			local away = flat(o.root.Position - c.root.Position, dir)
			local near = 1 - math.clamp((o.root.Position - at).Magnitude / spec.radius, 0, 1) * 0.35 -- weaker at the edge
			if strike(ctx, c, spec, o, { damage = spec.damage * near, stun = spec.stun, knock = (dir * 2 + away).Unit * spec.knock + UP * spec.lift, heavy = true, ragdoll = true, guard = 3 }) then
				run.got = true
			end
		end
		smash(ctx, c, at, spec.breakRadius, spec.destroy)
		s.wait(spec.outro)
	end)
end

-- What is torn off: the wall in front, or the ground.
local function quarry(ctx: any, c: any): (Vector3, { Color3 }, boolean)
	local params = KitTools.cityOnly(ctx)
	local from = c.root.Position
	local wall = Workspace:Raycast(from, look(c) * 14, params)
	local hit = wall or Workspace:Raycast(from, Vector3.new(0, -12, 0), params)
	local color = if hit and hit.Instance:IsA("BasePart") then (hit.Instance :: BasePart).Color else Color3.fromRGB(104, 100, 96)
	return if hit then hit.Position else from + look(c) * 4 - UP * 3, { color, color:Lerp(Color3.new(), 0.28), color:Lerp(Color3.new(1, 1, 1), 0.14) }, wall ~= nil
end

-- Rips a block out of the city and throws it, with two loose pieces beside it.
local function debris(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "Debris", function(s, run)
		s.wait(spec.contact)
		local at, colors, wall = quarry(ctx, c)
		show(ctx, c, "Rip", at, UP, 1, { colors = colors, hold = spec.throwAt - spec.contact, size = spec.size })
		if wall then
			smash(ctx, c, at, spec.size * 0.9, spec.destroy)
		end
		s.wait(spec.throwAt - spec.contact)
		run.got = true
		local to = KitTools.aimPoint(ctx, c, spec.range, 0.94)
		local right = c.root.CFrame.RightVector
		for i, side in { 0, -1, 1 } do
			local big = i == 1
			local from = c.root.Position + UP * 4.6 + look(c) * 2 + right * side * 3
			local goal = to + right * side * 5
			local velocity = KitTools.lob(from, goal, spec.speed, spec.gravity)
			Projectiles.fire(ctx, {
				owner = c, style = "rubble", from = from, velocity = velocity, gravity = spec.gravity, size = if big then spec.size else spec.size * 0.4,
				range = spec.range, colors = colors,
				onEnd = function(pos: Vector3, victim: any?)
					local share = if big then 1 else spec.smallShare
					if big then
						show(ctx, c, "Burst", pos, UP, 1, { colors = colors })
						for _, o in around(ctx, c, pos, spec.explode) do
							local dir = flat(o.root.Position - pos, velocity.Unit)
							ctx.hit(c, o, { amount = spec.damage * (if o == victim then 1 else 0.6), stun = spec.stun, knock = dir * spec.knock + UP * spec.lift, guardCost = 2, heavy = true, ragdoll = true, source = spec.id })
						end
					elseif victim then
						ctx.hit(c, victim, { amount = spec.damage * share, stun = 0.4, knock = velocity.Unit * 26, guardCost = 1, source = spec.id })
					end
					smash(ctx, c, pos, spec.breakRadius * share ^ 0.5, spec.destroy)
				end,
			})
		end
		s.wait(spec.outro)
	end)
end

-- The dive two of them share: from wherever it is to the marked ground.
local function dive(ctx: any, c: any, s: Script, ground: Vector3, speed: number, limit: number)
	pose(ctx, c, "Dive", 0.12, limit)
	ctx.leg(c, { to = ground + UP * 3.2, speed = speed, seconds = limit + 0.2, fly = true, land = true })
	local last = c.root.Position
	s.till(limit, function()
		local pos = c.root.Position
		plough(ctx, c, last, pos, 45)
		last = pos
		return (pos - ground).Magnitude < 7
	end)
	ctx.leg(c, nil)
end

local function landing(ctx: any, c: any, spec: any, run: Run, at: Vector3, scale: number)
	show(ctx, c, "Slam", at, UP, scale)
	pose(ctx, c, "Landing", 0.06, 0.25)
	for _, o in around(ctx, c, at, spec.radius) do
		local d = (o.root.Position - at).Magnitude
		local near = 1 - math.clamp(d / spec.radius, 0, 1) * 0.4
		if strike(ctx, c, spec, o, { damage = spec.damage * near, stun = spec.stun, knock = flat(o.root.Position - at, look(c)) * spec.knock + UP * spec.lift, heavy = true, ragdoll = true, guard = 2 }) then
			run.got = true
		end
	end
	smash(ctx, c, at + UP * 2, spec.breakRadius, spec.destroy)
end

local function meteorfall(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "Meteor", function(s, run)
		s.wait(0.12)
		show(ctx, c, "TakeOff", groundBelow(ctx, c.root.Position), UP)
		ctx.leg(c, { to = c.root.Position + UP * spec.rise, speed = spec.riseSpeed, seconds = 0.8, fly = true })
		s.wait(0.62)
		local ground = landingPlace(ctx, c, spec.range)
		show(ctx, c, "Mark", ground, UP, 1, { radius = spec.radius, seconds = 0.7 })
		s.wait(spec.hang)
		dive(ctx, c, s, ground, spec.speed, 0.9)
		landing(ctx, c, spec, run, groundBelow(ctx, c.root.Position), 1.7)
		s.wait(spec.outro)
	end)
end

-- The same key on the street: the shoulder first, and whoever is on it goes along until a wall stops them.
local function charge(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "Charge", function(s, run)
		local v = choose(ctx, c, spec.range, 0.55, 10)
		local dir = if v then towards(c, v) else flat(c.aim, look(c))
		s.wait(0.12)
		ctx.leg(c, if v then { target = v.character, speed = spec.speed, seconds = spec.runMax + 0.3, standoff = 2.8 } else { dir = dir, speed = spec.speed, seconds = 0.45 })
		local caught = s.till(if v then spec.runMax else 0.45, function()
			if v == nil or not standing(v) then
				for _, o in around(ctx, c, c.root.Position, spec.reach) do
					v = o -- somebody else in the way will do
				end
			end
			return v ~= nil and standing(v) and apart(c, v) <= spec.reach
		end)
		if not caught or v == nil or not hold(ctx, c, v, "shoulder", spec.carry / spec.carrySpeed + 0.8) then
			ctx.leg(c, nil)
			s.wait(0.35)
			return
		end
		run.got = true
		dir = towards(c, v)
		show(ctx, c, "Launch", v.root.Position, dir, 0.9)
		strike(ctx, c, spec, v, { damage = spec.tick, stun = 1.2, heavy = true, sure = true })
		ctx.leg(c, { dir = dir, speed = spec.carrySpeed, seconds = spec.carry / spec.carrySpeed + 0.2, keep = 0.1 })
		local from, wall = c.root.Position, nil :: RaycastResult?
		local params = KitTools.cityOnly(ctx)
		s.till(spec.carry / spec.carrySpeed, function()
			wall = Workspace:Raycast(c.root.Position + UP * 0.5, dir * 5.2, params)
			return wall ~= nil or not standing(v) or (c.root.Position - from).Magnitude >= spec.carry
		end)
		ctx.leg(c, nil)
		Grab.drop(v)
		if not standing(v) then
			return
		end
		local at = v.root.Position
		if wall then
			pose(ctx, c, "IntoWall", 0.06, 0.3)
			show(ctx, c, "Wreck", (wall :: RaycastResult).Position, -dir, 0.9)
			strike(ctx, c, spec, v, { damage = spec.damage, stun = spec.stun, heavy = true, sure = true, down = "front" })
			smash(ctx, c, (wall :: RaycastResult).Position + dir * 1.5, spec.breakRadius, spec.destroy)
		else
			pose(ctx, c, "IntoWall", 0.06, 0.2)
			show(ctx, c, "Launch", at, dir)
			strike(ctx, c, spec, v, { damage = spec.open, stun = 0.9, knock = dir * spec.knock + UP * spec.lift, heavy = true, ragdoll = true, sure = true })
		end
		s.wait(spec.outro)
	end)
end

-- The special: four blows on the ground, each wider than the last, and the buildings around come down.
local function ruin(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "Ruin", function(s, run)
		if height(ctx, c) > 3 then
			dive(ctx, c, s, groundBelow(ctx, c.root.Position), 190, 0.8)
		end
		for i, radius in spec.waves do
			local last = i == #spec.waves
			local contact = if last then spec.lastContact else spec.contact
			if i > 1 or s.clock() > 0.1 then
				pose(ctx, c, if last then "RuinLast" else `Ruin{(i - 1) % 2 + 1}`, contact)
			end
			s.wait(contact)
			local at = groundBelow(ctx, c.root.Position + look(c) * 2.5)
			show(ctx, c, "Slam", at, UP, 1.1 + i * 0.3)
			for _, o in around(ctx, c, at, radius) do
				if height(ctx, o) < spec.reachUp then
					local away = flat(o.root.Position - at, look(c))
					local hit = strike(ctx, c, spec, o, {
						damage = spec.damages[i], stun = if last then spec.stun else 0.7, knock = if last then away * spec.knock + UP * spec.lift else away * 14 + UP * 20,
						heavy = true, ragdoll = last, guard = 2, sure = last,
					})
					run.got = run.got or hit
				end
			end
			smash(ctx, c, at + UP * 3, math.min(radius * 0.7, 16), spec.destroy)
			if i > 1 then
				topple(ctx, c, spec.topple)
			end
			s.wait(spec.gap)
		end
		run.got = true
		s.wait(spec.outro)
	end)
end

-- Mascarado --------------------------------------------------------------------------------------------------------

local function swoop(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "Swoop", function(s, run)
		local ground = landingPlace(ctx, c, spec.range)
		local up = height(ctx, c)
		if up < 16 then
			ctx.leg(c, { to = c.root.Position + UP * (20 - up) + look(c) * 6, speed = 120, seconds = 0.3, fly = true })
			s.wait(0.2)
		end
		dive(ctx, c, s, ground, spec.speed, 0.75)
		landing(ctx, c, spec, run, groundBelow(ctx, c.root.Position), 1.15)
		ctx.leg(c, { dir = flat(c.aim, look(c)), speed = 75, seconds = 0.16 }) -- skims on
		s.wait(spec.outro)
	end)
end

-- The same key on the street: slides under the fists and takes the legs away. While he is down there nothing thrown by
-- hand reaches him.
local function sweep(ctx: any, c: any, spec: any)
	local low = true
	play(ctx, c, spec, "Sweep", function(s, run)
		local v = choose(ctx, c, spec.range, 0.45, 10)
		local dir = if v then towards(c, v) else flat(c.aim, look(c))
		local far = if v then apart(c, v) else 14
		local speed = math.clamp(far / spec.contact, spec.least, spec.speed)
		if v then
			ctx.leg(c, { target = v.character, speed = speed, seconds = spec.contact + 0.2, standoff = 1.6 })
		else
			ctx.leg(c, { dir = dir, speed = speed, seconds = spec.contact })
		end
		s.wait(spec.contact)
		dir = if v and standing(v) then towards(c, v) else dir
		for _, o in ahead(ctx, c, spec.reach, 0.2, v) do
			if height(ctx, o) < 4 then
				local at = o.root.Position
				o.state.blocking = false -- under the guard, not through it
				o.character:SetAttribute("Blocking", false)
				if strike(ctx, c, spec, o, { damage = spec.damage, stun = spec.stun, heavy = true, sure = true, down = "back" }) then
					run.got = true
					show(ctx, c, "Punch", at - UP * 2, dir, 1.4)
				end
			end
		end
		-- past them, and up again
		ctx.leg(c, { dir = dir, speed = spec.past / 0.16, seconds = 0.16, keep = 0.1 })
		s.wait(0.16)
		low = false
		s.wait(spec.outro)
	end, {
		guard = function(_a: any, o: any): boolean
			return low and o.melee == true
		end,
	})
end

-- Three dashes, each where the aim is when it starts.
local function zigzag(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "Zigzag", function(s, run)
		for i = 1, spec.dashes do
			local v = choose(ctx, c, spec.range, 0.72, nil)
			local dir = if v then (v.root.Position - c.root.Position).Unit else c.aim
			local low = not flying(c) and height(ctx, c) < 4
			if low and dir.Y < 0.35 then
				dir = flat(dir, look(c)) -- along the street
			end
			if i > 1 then
				pose(ctx, c, `Zigzag{(i - 1) % 2 + 1}`, 0.08, spec.seconds)
			end
			show(ctx, c, "Dash", c.root.Position, dir)
			ctx.leg(c, { dir = dir, speed = spec.speed, seconds = spec.seconds, fly = not low or dir.Y >= 0.35, keep = 0.1 })
			local once: { [any]: boolean } = {}
			local last = c.root.Position
			s.till(spec.seconds, function()
				for _, o in around(ctx, c, c.root.Position, spec.width) do
					if not once[o] then
						once[o] = true
						local at = o.root.Position
						if strike(ctx, c, spec, o, { damage = spec.damage, stun = 0.7, knock = dir * 16 + UP * 6, air = true, heavy = i == spec.dashes }) then
							run.got = true
							show(ctx, c, "Punch", at, dir)
						end
					end
				end
				plough(ctx, c, last, c.root.Position, spec.destroy)
				last = c.root.Position
				return false
			end)
			ctx.leg(c, nil)
			s.wait(spec.gap)
		end
	end)
end

-- Takes somebody for a flight; the key again lets go of them earlier.
local function snatch(ctx: any, c: any, spec: any)
	local letGo = false
	play(ctx, c, spec, "Snatch", function(s, run)
		local v = choose(ctx, c, spec.range, 0.5, 10)
		if v == nil then
			ctx.leg(c, { dir = if flying(c) then c.aim else look(c), speed = 90, seconds = 0.2 })
			s.wait(0.45)
			return
		end
		if not reach(ctx, c, s, v, spec.speed, spec.runMax, 2.6) or not Grab.take(ctx, c, v, spec.carry + 0.6, IN_HANDS) then
			s.wait(0.25)
			return
		end
		run.got = true
		letGo = false
		show(ctx, c, "Catch", v.root.Position)
		c.character:SetAttribute("Channel", "Carry")
		ctx.leg(c, { steer = true, speed = spec.carrySpeed, seconds = spec.carry + 0.3, fly = true })
		local last = c.root.Position
		s.till(spec.carry, function()
			plough(ctx, c, last, c.root.Position, spec.destroy)
			last = c.root.Position
			return not standing(v) or (letGo and s.clock() > 0.5)
		end)
		pose(ctx, c, "SnatchThrow", 0.2)
		s.wait(0.2)
		ctx.leg(c, nil)
		Grab.drop(v)
		if standing(v) then
			local at = v.root.Position
			strike(ctx, c, spec, v, { damage = spec.damage, stun = spec.stun, knock = c.aim * spec.throw + UP * 8, heavy = true, ragdoll = true, sure = true })
			show(ctx, c, "Launch", at, c.aim, 1.2)
		end
		s.wait(spec.outro)
	end, {
		recast = function()
			letGo = true
		end,
	})
end

-- The same key on the street: runs with somebody in the hands, over whatever is in the way.
local function haul(ctx: any, c: any, spec: any)
	local letGo = false
	play(ctx, c, spec, "Snatch", function(s, run)
		local v = choose(ctx, c, spec.range, 0.5, 10)
		if v == nil then
			ctx.leg(c, { dir = look(c), speed = 80, seconds = 0.2 })
			s.wait(0.45)
			return
		end
		if not reach(ctx, c, s, v, spec.speed, spec.runMax, 2.6) or not hold(ctx, c, v, "drag", spec.carry + 0.6) then
			s.wait(0.25)
			return
		end
		run.got = true
		letGo = false
		show(ctx, c, "Catch", v.root.Position)
		c.character:SetAttribute("Channel", "Haul")
		local params = KitTools.cityOnly(ctx)
		local way, said = Vector3.zero, -1
		s.till(spec.carry, function()
			local ahead_ = flat(c.aim, look(c))
			local wall = Workspace:Raycast(c.root.Position - UP * 1.5, ahead_ * 5, params) or Workspace:Raycast(c.root.Position + UP * 1.5, ahead_ * 5, params)
			local over = height(ctx, c)
			-- up the wall in front; past its top, on and down again
			local want = if wall then ahead_ * 0.12 + UP else (ahead_ - UP * (if over > 1 then math.min(over * 0.14, 0.9) else 0)).Unit
			if want:Dot(way) < 0.985 or s.clock() - said > 0.3 then
				way, said = want, s.clock()
				ctx.leg(c, { dir = want, speed = if wall then spec.climb else spec.carrySpeed, seconds = 0.5 })
			end
			return not standing(v) or (letGo and s.clock() > 0.5)
		end)
		pose(ctx, c, "SnatchThrow", 0.2)
		s.wait(0.2)
		ctx.leg(c, nil)
		Grab.drop(v)
		if standing(v) then
			local at = v.root.Position
			local dir = Vector3.new(c.aim.X, math.max(c.aim.Y, 0.06), c.aim.Z).Unit
			strike(ctx, c, spec, v, { damage = spec.damage, stun = spec.stun, knock = dir * spec.throw + UP * 8, heavy = true, ragdoll = true, sure = true })
			show(ctx, c, "Launch", at, dir, 1.2)
		end
		s.wait(spec.outro)
	end, {
		recast = function()
			letGo = true
		end,
	})
end

-- Of all buildings near, the one to throw somebody into.
local function wallFor(ctx: any, from: Vector3, fallback: Vector3): Vector3
	local b = if ctx.inMatch() and ctx.hooks.pickBuildings then ctx.hooks.pickBuildings(from, 130, 1)[1] else nil
	if b and b.min and b.max then
		local middle = (b.min + b.max) / 2
		local to = Vector3.new(middle.X, math.clamp(from.Y, b.min.Y + 6, math.max(b.max.Y - 4, b.min.Y + 6)), middle.Z) - from
		if to.Magnitude > 4 then
			return to.Unit
		end
	end
	return (fallback + UP * 0.15).Unit
end

-- The special: hits it from every side while it hangs there, then into a building.
local function hunt(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "Hunt", function(s, run)
		s.wait(spec.contact)
		local v = choose(ctx, c, spec.range, 0.35, 18)
		if v == nil then
			s.wait(0.3)
			return
		end
		local low = spec.low and height(ctx, v) < 5 -- on foot: it runs through them instead
		local place = v.root.Position + UP * (if low then 0 elseif height(ctx, v) < 8 then 8 else 0)
		local turn = 1
		for i = 1, spec.passes do
			if not standing(v) then
				return
			end
			turn = -turn
			local to = LegRules.beyond(c.root.Position, v.root.Position, spec.past, turn * math.rad(if low then 42 else 34), if low then 0 else rng:NextNumber(-3, 5))
			pose(ctx, c, `Zigzag{(i - 1) % 2 + 1}`, 0.08, spec.each)
			show(ctx, c, "Dash", c.root.Position, to - c.root.Position)
			ctx.leg(c, { to = to, speed = if i == 1 then spec.speed * 1.15 else spec.speed, seconds = 0.8, fly = not low })
			local dir = (to - c.root.Position).Unit
			local met = s.till(if i == 1 then spec.runMax else spec.each, function()
				return not standing(v) or apart(c, v) <= spec.width
			end)
			if met and standing(v) then
				local at = v.root.Position
				strike(ctx, c, spec, v, { damage = spec.damage, stun = 1, hold = place, air = not low, guard = 1 })
				show(ctx, c, "Punch", at, dir, 1.2)
				run.got = true
			elseif i == 1 then
				return -- it never got there
			end
			s.wait(spec.each * 0.55)
		end
		pose(ctx, c, "HuntLast", 0.34)
		ctx.leg(c, { target = v.character, speed = spec.speed, seconds = 0.6, fly = not low })
		s.wait(0.34)
		s.till(0.3, function()
			return apart(c, v) <= CLOSE
		end)
		ctx.leg(c, nil)
		if standing(v) and apart(c, v) <= spec.keep then
			local at = v.root.Position
			local dir = wallFor(ctx, at, towards(c, v))
			strike(ctx, c, spec, v, { damage = spec.finalDamage, stun = spec.stun, knock = dir * spec.knock, heavy = true, ragdoll = true, sure = true })
			v.character:SetAttribute("KnockUntil", ctx.now() + 1.1) -- it goes on through the walls
			show(ctx, c, "Launch", at, dir, 1.7)
		end
		s.wait(spec.outro)
	end)
end

-- Invasor ----------------------------------------------------------------------------------------------------------

-- Comes straight at somebody, slips to the side and hits from behind, where no guard helps.
local function feint(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "Feint", function(s, run)
		local v = choose(ctx, c, spec.range, 0.4, 12)
		if v == nil then
			ctx.leg(c, { dir = look(c), speed = 80, seconds = 0.16 })
			s.wait(0.2)
			ctx.leg(c, { dir = -look(c), speed = 70, seconds = 0.14 })
			s.wait(0.2)
			return
		end
		ctx.leg(c, { target = v.character, speed = spec.speed, seconds = 0.6, standoff = 8 })
		s.till(spec.lure, function()
			return apart(c, v) < 9.5
		end)
		if not standing(v) then
			return
		end
		local back = -flat(v.root.CFrame.LookVector, look(c))
		local side = UP:Cross(back)
		if side:Dot(c.root.Position - v.root.Position) < 0 then
			side = -side
		end
		pose(ctx, c, "FeintSlip", 0.1)
		show(ctx, c, "Dash", c.root.Position, side)
		ctx.leg(c, { to = v.root.Position + side * 6.5, speed = spec.slip, seconds = 0.4 })
		s.wait(0.13)
		if not standing(v) then
			return
		end
		pose(ctx, c, "FeintStrike", 0.3)
		ctx.leg(c, { to = v.root.Position + back * 3.4, speed = spec.slip, seconds = 0.4 })
		s.wait(0.18)
		ctx.leg(c, { target = v.character, speed = 80, seconds = 0.3 })
		s.wait(0.12)
		ctx.leg(c, nil)
		if standing(v) and apart(c, v) <= spec.reach then
			local dir = towards(c, v)
			local at = v.root.Position
			if strike(ctx, c, spec, v, { damage = spec.damage, stun = spec.stun, knock = dir * spec.knock + UP * spec.lift, heavy = true, guard = 2 }) then
				run.got = true
				show(ctx, c, "Launch", at, dir, 0.8)
			end
		end
		s.wait(spec.outro)
	end)
end

local function quake(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "Quake", function(s, run)
		if height(ctx, c) > 3 then
			dive(ctx, c, s, groundBelow(ctx, c.root.Position), 180, 0.7)
			pose(ctx, c, "Quake", spec.contact)
		end
		s.wait(spec.contact)
		local at = groundBelow(ctx, c.root.Position + look(c) * 2.5)
		show(ctx, c, "Slam", at, UP, 1.45)
		for _, o in around(ctx, c, at, spec.radius) do
			if height(ctx, o) < spec.reachUp then
				if flying(o) then
					ctx.setFlying(o, false) -- low fliers come down too
				end
				if strike(ctx, c, spec, o, { damage = spec.damage, stun = spec.stun, knock = flat(o.root.Position - at, look(c)) * spec.knock + UP * spec.lift, heavy = true, ragdoll = true, guard = 2 }) then
					run.got = true
				end
			end
		end
		smash(ctx, c, at + UP * 2, spec.breakRadius, spec.destroy)
		s.wait(spec.outro)
	end)
end

-- Goes up after somebody in the air and brings them down. Somebody on the ground only from close.
local function intercept(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "Intercept", function(s, run)
		s.wait(0.08)
		local function up(v: any): boolean
			return flying(v) or height(ctx, v) > 7
		end
		local v = choose(ctx, c, spec.range, 0.45, 20, up)
		local caughtFlying = v ~= nil
		if v == nil then
			v = choose(ctx, c, spec.near, 0.5, 10)
		end
		if v == nil then
			ctx.leg(c, { dir = c.aim, speed = 120, seconds = 0.2, fly = flying(c) })
			s.wait(0.4)
			return
		end
		show(ctx, c, "TakeOff", c.root.Position - UP * 2.5, UP, 0.7)
		if not reach(ctx, c, s, v, spec.speed, spec.runMax, 2.6, caughtFlying) or not Grab.take(ctx, c, v, 1, IN_HANDS) then
			s.wait(0.3)
			return
		end
		run.got = true
		ctx.leg(c, nil)
		show(ctx, c, "Catch", v.root.Position)
		s.wait(0.1)
		pose(ctx, c, "InterceptThrow", 0.26)
		s.wait(0.26)
		Grab.drop(v)
		local dir = towards(c, v)
		local at = v.root.Position
		if caughtFlying then
			ctx.setFlying(v, false)
			strike(ctx, c, spec, v, { damage = spec.damage, stun = spec.stun, knock = dir * spec.knock - UP * spec.drop, heavy = true, ragdoll = true, sure = true })
			show(ctx, c, "Launch", at, dir * 0.35 - UP, 1.3)
		else
			strike(ctx, c, spec, v, { damage = spec.damage * 0.7, stun = spec.stun * 0.8, knock = dir * spec.knock * 1.6 + UP * 14, heavy = true, ragdoll = true, sure = true })
			show(ctx, c, "Launch", at, dir)
		end
		s.wait(spec.outro)
	end)
end

-- The same key on the street: takes the arm, even in the middle of a punch, and throws them over the shoulder.
local function capture(ctx: any, c: any, spec: any)
	local open = true
	local from: any = nil
	play(ctx, c, spec, "Capture", function(s, run)
		local v = choose(ctx, c, spec.range, 0.4, 10)
		if v then
			ctx.leg(c, { target = v.character, speed = spec.speed, seconds = spec.runMax + 0.5, standoff = 2.9 })
		end
		s.till(if v then spec.runMax else 0.45, function()
			return from ~= nil or (v ~= nil and (not standing(v) or apart(c, v) <= 5.4))
		end)
		v = from or v
		open = false
		if v == nil or not standing(v) or apart(c, v) > spec.guardReach or not hold(ctx, c, v, "capture", 1.2) then
			ctx.leg(c, nil)
			s.wait(0.3)
			return
		end
		run.got = true
		ctx.leg(c, nil)
		local seconds = GrabPaths.seconds("capture")
		show(ctx, c, if from then "Parry" else "Catch", v.root.Position)
		pose(ctx, c, "Capture", seconds)
		s.wait(seconds)
		local at = putDown(ctx, c, v, "capture")
		strike(ctx, c, spec, v, { damage = spec.damage, stun = spec.stun, heavy = true, sure = true, down = "back", laid = true })
		show(ctx, c, "Slam", at, UP, 1.1)
		shakeOff(ctx, c, spec, v, at)
		s.wait(spec.outro)
	end, {
		guard = function(a: any, o: any): boolean
			if open and o.melee and from == nil and apart(c, a) <= spec.guardReach and height(ctx, a) < 5 then
				from = a -- that arm
			end
			return o.melee == true and from == a
		end,
	})
end

-- The special: from one hero to the next faster than they can turn, then all of them thrown at once.
local function dominion(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "Dominion", function(s, run)
		s.wait(spec.contact)
		local list = {}
		for _, v in around(ctx, c, c.root.Position, spec.range) do
			if KitTools.clear(ctx, c.root.Position, v.root.Position) then
				table.insert(list, v)
			end
		end
		table.sort(list, function(a, b)
			return apart(c, a) < apart(c, b)
		end)
		local places: { [any]: Vector3 }, times: { [any]: number } = {}, {}
		for _, v in list do
			places[v] = v.root.Position + UP * (if height(ctx, v) < 5 and not spec.low then 4 else 0)
		end
		for i = 1, LegRules.strikes(#list) do
			local v = list[(i - 1) % #list + 1]
			if not standing(v) then
				continue
			end
			if i % 2 == 1 or #list > 1 then
				show(ctx, c, "Dash", c.root.Position, v.root.Position - c.root.Position)
			end
			ctx.leg(c, { target = v.character, speed = spec.speed, seconds = 0.6, standoff = 3, fly = not spec.low or height(ctx, v) > 5 })
			pose(ctx, c, if flying(c) then `AirBlow{(i - 1) % 2 + 1}` else `Flurry{(i - 1) % 2 + 1}`, 0.14)
			s.wait(0.14)
			s.till(0.2, function()
				return apart(c, v) <= CLOSE
			end)
			if apart(c, v) <= spec.keep then
				times[v] = (times[v] or 0) + 1
				local at = v.root.Position
				strike(ctx, c, spec, v, { damage = spec.damage * LegRules.worth(times[v]), stun = 1, hold = places[v], air = height(ctx, v) > 2, guard = 1 })
				show(ctx, c, "Punch", at, towards(c, v), 1.1)
				run.got = true
			end
			s.wait(0.06)
		end
		if not run.got then
			return
		end
		if flying(c) or not spec.low then
			ctx.leg(c, { dir = UP, speed = 40, seconds = 0.2, fly = true })
		end
		pose(ctx, c, "DominionLast", 0.34)
		s.wait(0.34)
		local from = c.root.Position
		show(ctx, c, "Wreck", from, UP, 1.5)
		for v in times do
			if standing(v) and apart(c, v) < spec.range then
				strike(ctx, c, spec, v, { damage = spec.finalDamage, stun = spec.stun, knock = flat(v.root.Position - from, look(c)) * spec.knock + UP * spec.lift, heavy = true, ragdoll = true, sure = true })
			end
		end
		smash(ctx, c, from, spec.breakRadius, spec.destroy)
		s.wait(spec.outro)
	end)
end

VariantKit.run = {
	flurry = flurry, riposte = riposte, skybreak = skybreak, supremacy = supremacy,
	wreck = wreck, debris = debris, meteorfall = meteorfall, ruin = ruin,
	swoop = swoop, zigzag = zigzag, snatch = snatch, hunt = hunt,
	feint = feint, quake = quake, intercept = intercept, dominion = dominion,
	hoist = hoist, charge = charge, sweep = sweep, haul = haul, capture = capture,
} :: { [string]: (any, any, any, Vector3) -> () }

-- What a key is right now: with the feet on the ground, the form made for the street.
function VariantKit.form(ctx: any, c: any, spec: any): any
	if spec.street == nil or flying(c) or height(ctx, c) > 4 then
		return spec
	elseif spec.kind == "intercept" and choose(ctx, c, spec.range, 0.45, 20, function(v)
		return flying(v) or height(ctx, v) > 7
	end) then
		return spec -- somebody up there: it goes after them, as always
	end
	return AbilityKit.grounded(spec)
end

-- What UnbreakableKit builds with too.
VariantKit.tools = {
	CLOSE = CLOSE, flying = flying, look = look, apart = apart, towards = towards, pose = pose, show = show, smash = smash, plough = plough, strike = strike, front = front,
	ahead = ahead, around = around, groundBelow = groundBelow, play = play, reach = reach, hold = hold, putDown = putDown,
}

function VariantKit.reset()
	Grab.reset()
end

return VariantKit

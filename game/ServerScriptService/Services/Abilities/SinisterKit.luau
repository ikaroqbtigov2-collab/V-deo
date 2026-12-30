--!strict
-- Sinister's abilities, server side (moveset "Variante 1", made his own): he picks one and does not stop. Written with the
-- variants' tools (VariantKit.tools): short scripts, the client only flies the body and draws.
--   maul       straight at somebody, too fast to turn: takes them by the face and drags them, into a wall or away
--   breaker    three blows, each one harder; the second goes through a guard
--   stalk      marks one hero: he is quicker and always knows where they are; the key again: he lands on them
--   execution  the special: up by the throat, down with everything, and both feet after
-- `spec.low` = the form with the feet on the ground (AbilityKit `street`, VariantKit.form).
-- Passive "mercy" (Passives): whoever has little health left takes more.

local Workspace = game:GetService("Workspace")

local Combat = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Combat")
local GrabPaths = require(Combat:WaitForChild("GrabPaths"))
local Grab = require(script.Parent:WaitForChild("Grab"))
local KitTools = require(script.Parent:WaitForChild("KitTools"))
local Tools = require(script.Parent:WaitForChild("VariantKit")).tools

local SinisterKit = {}

local standing, flat, choose, height = KitTools.standing, KitTools.flat, KitTools.choose, KitTools.height
local flying, look, apart, towards, pose, show, smash, plough, strike, front = Tools.flying, Tools.look, Tools.apart, Tools.towards, Tools.pose, Tools.show, Tools.smash, Tools.plough, Tools.strike, Tools.front
local ahead, around, groundBelow, play, reach, hold, putDown = Tools.ahead, Tools.around, Tools.groundBelow, Tools.play, Tools.reach, Tools.hold, Tools.putDown

local UP = Vector3.yAxis
local CLOSE = Tools.CLOSE

-- What the street does to those standing next to where somebody lands.
local function shock(ctx: any, c: any, spec: any, v: any, at: Vector3, damage: number, push: number)
	for _, o in around(ctx, c, at, spec.radius) do
		if o ~= v and height(ctx, o) < 5 then
			strike(ctx, c, spec, o, { damage = damage, stun = 0.7, knock = flat(o.root.Position - at, look(c)) * push + UP * 20, heavy = push > 50, ragdoll = push > 50, guard = 1 })
		end
	end
	smash(ctx, c, at + UP * 1.5, spec.breakRadius, spec.destroy)
end

-- Investida brutal --------------------------------------------------------------------------------------------------

-- The way is chosen before he leaves and never changes: a step to the side is enough to see him go by.
local function maul(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "MaulStart", function(s, run)
		s.wait(spec.contact)
		local v = choose(ctx, c, spec.range, 0.55, 10)
		local dir = if v then (v.root.Position - c.root.Position).Unit elseif flying(c) then c.aim else flat(c.aim, look(c))
		local low = spec.low and (v == nil or height(ctx, v) < 5)
		if low then
			dir = flat(dir, look(c))
		end
		c.character:SetAttribute("Channel", if low then "Maul" else "MaulAir")
		show(ctx, c, "Dash", c.root.Position, dir)
		ctx.leg(c, { dir = dir, speed = spec.speed, seconds = spec.runMax + 0.1, fly = not low, keep = 0.15 })
		local last, met = c.root.Position, nil :: any
		s.till(spec.runMax, function()
			plough(ctx, c, last, c.root.Position, spec.destroy)
			last = c.root.Position
			for _, o in around(ctx, c, c.root.Position + dir * 2.5, spec.width) do
				met = if o == v or met == nil then o else met
			end
			return met ~= nil
		end)
		local drag = if low then "face" else "face_air"
		if met == nil or not hold(ctx, c, met, drag, spec.carry / spec.carrySpeed + 1.2) then
			pose(ctx, c, if low then "PursuitSkid" else "Brake", 0.166)
			ctx.leg(c, { dir = dir, speed = spec.speed * 0.4, seconds = 0.2, keep = 0.1 })
			s.wait(spec.missOutro)
			return
		end
		run.got = true
		show(ctx, c, "Catch", met.root.Position)
		strike(ctx, c, spec, met, { damage = spec.grab, stun = 1.6, sure = true })
		c.character:SetAttribute("Channel", if low then "MaulDrag" else "MaulDragAir")
		ctx.leg(c, { dir = dir, speed = spec.carrySpeed, seconds = spec.carry / spec.carrySpeed + 0.2, fly = not low, keep = 0.1 })
		local from, wall = c.root.Position, nil :: RaycastResult?
		local params = KitTools.cityOnly(ctx)
		s.till(spec.carry / spec.carrySpeed, function()
			wall = Workspace:Raycast(c.root.Position + UP * 0.5, dir * 6.5, params)
			return wall ~= nil or not standing(met) or (c.root.Position - from).Magnitude >= spec.carry
		end)
		if not standing(met) then
			return
		end
		if wall then
			ctx.leg(c, nil)
			local seconds = GrabPaths.seconds("face_wall")
			met.character:SetAttribute("GrabPath", "face_wall")
			pose(ctx, c, "MaulWall", seconds, 0.35)
			s.wait(seconds)
			Grab.drop(met)
			show(ctx, c, "Wreck", (wall :: RaycastResult).Position, -dir, 1)
			strike(ctx, c, spec, met, { damage = spec.damage, stun = spec.stun, heavy = true, sure = true, down = "front" })
			smash(ctx, c, (wall :: RaycastResult).Position + dir * 1.5, spec.breakRadius, spec.destroy)
		else
			ctx.leg(c, { dir = dir, speed = spec.carrySpeed * 0.4, seconds = spec.throwContact, fly = not low, keep = 0.1 })
			met.character:SetAttribute("GrabPath", "face_throw")
			pose(ctx, c, if low then "MaulThrow" else "MaulThrowAir", spec.throwContact)
			s.wait(spec.throwContact)
			ctx.leg(c, nil)
			Grab.drop(met)
			show(ctx, c, "Launch", met.root.Position, dir, 1.1)
			strike(ctx, c, spec, met, { damage = spec.open, stun = 0.95, knock = dir * spec.throw + UP * spec.lift, heavy = true, ragdoll = true, sure = true })
		end
		s.wait(spec.outro)
	end)
end

-- Quebra-defesa -----------------------------------------------------------------------------------------------------

local function breaker(ctx: any, c: any, spec: any)
	local suffix = if spec.low then "" else "Air"
	play(ctx, c, spec, "Breaker", function(s, run)
		local v = choose(ctx, c, spec.range, 0.35, 10)
		if v then
			ctx.leg(c, { target = v.character, speed = spec.speed, seconds = spec.maxTime })
		else
			ctx.leg(c, { dir = look(c), speed = 34, seconds = 0.2 })
		end
		s.wait(spec.contact)
		if v and standing(v) then
			s.till(0.14, function()
				return apart(c, v) <= CLOSE
			end)
		end
		for i, damage in spec.blows do
			if i > 1 then
				pose(ctx, c, `Break{i}{suffix}`, spec.nextContact)
				s.wait(spec.nextContact)
			end
			local met = false
			for _, o in ahead(ctx, c, spec.reach, 0.3, v) do
				local at = o.root.Position
				-- the first one takes the arm away, the second goes in whatever is left in front of it
				if strike(ctx, c, spec, o, { damage = damage, stun = 0.7, hold = front(c, o), air = flying(c) or flying(o), guard = 2, sure = i > 1, react = if flying(o) then "ar_dobrar" else "dobrar" }) then
					met = true
					show(ctx, c, "Punch", at, towards(c, o) - UP * 0.6, 1 + i * 0.15)
				end
			end
			run.got = run.got or met
			if not met and i > 1 or (i == 1 and v == nil and not met) then
				ctx.leg(c, nil)
				s.wait(spec.missOutro)
				return
			end
			s.wait(spec.gap)
		end
		pose(ctx, c, `Break3{suffix}`, spec.lastContact)
		s.wait(spec.lastContact)
		ctx.leg(c, nil)
		for _, o in ahead(ctx, c, spec.reach + 0.5, 0.2, v) do
			local dir = towards(c, o)
			local at = o.root.Position
			if strike(ctx, c, spec, o, { damage = spec.damage, stun = spec.stun, knock = dir * spec.knock + UP * spec.lift, heavy = true, ragdoll = true, sure = true }) then
				run.got = true
				show(ctx, c, "Launch", at, dir, 1.25)
			end
		end
		smash(ctx, c, c.root.Position + look(c) * 5, spec.breakRadius, spec.destroy)
		s.wait(spec.outro)
	end)
end

-- Caçada ------------------------------------------------------------------------------------------------------------

export type Prey = { who: any, untilT: number }

-- Whom he marked and still hunts.
function SinisterKit.prey(ctx: any, c: any): any?
	local p: Prey? = (c.memo :: any).prey
	if p == nil then
		return nil
	elseif ctx.now() >= p.untilT or not standing(p.who) then
		(c.memo :: any).prey = nil
		return nil
	end
	return p.who
end

local function forget(ctx: any, c: any)
	(c.memo :: any).prey = nil
	if c.player then
		ctx.tell(c.player, "Prey", { gone = true })
	end
end

local function mark(ctx: any, c: any, spec: any)
	-- marked: the key is ready again at once, for the leap. Nobody marked: the short wait
	local first = setmetatable({ cooldown = spec.again }, { __index = spec })
	play(ctx, c, first, "Stalk", function(s, run)
		pose(ctx, c, if spec.low then "Mark" else "MarkAir", spec.contact)
		s.wait(spec.contact)
		local v = choose(ctx, c, spec.range, 0.6, 14)
		if v == nil then
			s.wait(0.2)
			return
		end
		run.got = true
		local prey: Prey = { who = v, untilT = ctx.now() + spec.seconds }
		(c.memo :: any).prey = prey
		ctx.haste(c, spec.haste, spec.seconds)
		if c.player then
			ctx.tell(c.player, "Prey", { who = v.character, untilT = prey.untilT, reach = spec.pounce })
		end
		if v.player then
			ctx.tell(v.player, "Notice", { text = "Você está sendo caçado" })
		end
		ctx.later(spec.seconds, function() -- let them get away: the whole wait, less what was spent hunting
			if (c.memo :: any).prey == prey and c.channel == nil then
				forget(ctx, c)
				ctx.cooldown(c, spec.slot, spec.missCooldown - 2)
			end
		end)
		s.wait(0.12)
	end)
end

local function pounce(ctx: any, c: any, spec: any, v: any)
	play(ctx, c, spec, "Pounce", function(s, run)
		local low = spec.low and height(ctx, v) < 5
		forget(ctx, c)
		c.state.speedMultUntil = math.min(c.state.speedMultUntil or 0, ctx.now())
		c.character:SetAttribute("HasteUntil", 0)
		show(ctx, c, "Dash", c.root.Position, towards(c, v))
		if not reach(ctx, c, s, v, spec.speed, spec.runMax, if low then 2.8 else nil, not low) then
			pose(ctx, c, if low then "PursuitSkid" else "Brake", 0.166)
			ctx.leg(c, nil)
			s.wait(spec.missOutro)
			return
		end
		if not low then -- both heels between the shoulders, and the street does the rest
			pose(ctx, c, "PounceAir", 0.13)
			s.wait(0.13)
			ctx.leg(c, nil)
			if standing(v) and apart(c, v) <= spec.keep then
				local at = v.root.Position
				if strike(ctx, c, spec, v, { damage = spec.first + spec.damage, stun = spec.stun, knock = look(c) * spec.knock - UP * spec.drop, heavy = true, ragdoll = true, sure = true }) then
					run.got = true
					show(ctx, c, "Launch", at, -UP, 1.3)
				end
			end
			s.wait(spec.outro)
			return
		end
		if not hold(ctx, c, v, "pin", 1.3) then
			ctx.leg(c, nil)
			s.wait(spec.missOutro)
			return
		end
		run.got = true
		ctx.leg(c, nil)
		pose(ctx, c, "PounceLand", 0.1)
		s.wait(0.1)
		local at = groundBelow(ctx, v.root.Position)
		show(ctx, c, "Slam", at, UP, 0.8)
		strike(ctx, c, spec, v, { damage = spec.first, stun = 1, sure = true })
		shock(ctx, c, spec, v, at, spec.first * 0.6, 34)
		s.wait(0.417) -- the fist goes up, and comes down
		if not standing(v) then
			return
		end
		at = putDown(ctx, c, v, "pin")
		strike(ctx, c, spec, v, { damage = spec.damage, stun = spec.stun, heavy = true, sure = true, down = "back", laid = true })
		show(ctx, c, "Slam", at, UP, 1.1)
		s.wait(spec.outro)
	end)
end

local function stalk(ctx: any, c: any, spec: any)
	local v = SinisterKit.prey(ctx, c)
	if v == nil then
		mark(ctx, c, spec)
	elseif apart(c, v) > spec.pounce then
		ctx.cooldown(c, spec.slot, spec.again)
		if c.player then
			ctx.tell(c.player, "Notice", { text = "Longe demais para o salto" })
		end
	else
		pounce(ctx, c, spec, v)
	end
end

-- Execução ----------------------------------------------------------------------------------------------------------

local function execution(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "Execution", function(s, run)
		s.wait(spec.contact)
		local v = choose(ctx, c, spec.range, 0.35, 16)
		if v == nil then
			s.wait(0.3)
			return
		end
		local low = spec.low and height(ctx, v) < 5
		c.character:SetAttribute("Channel", if low then "Maul" else "MaulAir")
		show(ctx, c, "Dash", c.root.Position, towards(c, v))
		if not reach(ctx, c, s, v, spec.speed, spec.runMax, 2.8, not low) then
			return
		end
		c.character:SetAttribute("Channel", "Execution")
		pose(ctx, c, if low then "Throat" else "ThroatAir", 0.08)
		s.wait(0.08)
		if not standing(v) or apart(c, v) > spec.keep or not hold(ctx, c, v, "throat", 4.5) then
			s.wait(0.3)
			return
		end
		run.got = true
		ctx.leg(c, nil)
		show(ctx, c, "Catch", v.root.Position)
		strike(ctx, c, spec, v, { damage = spec.grab, stun = 3.4, heavy = true, sure = true })
		s.wait(spec.lift) -- off the ground, one hand. No hurry
		if not standing(v) then
			return
		end
		local from = c.root.Position
		show(ctx, c, "TakeOff", from - UP * 3, UP)
		c.character:SetAttribute("Channel", "Gallows")
		ctx.leg(c, { dir = UP, speed = spec.riseSpeed, seconds = spec.rise / spec.riseSpeed + 0.15, fly = true, keep = 0.05 })
		local last = from
		s.till(spec.rise / spec.riseSpeed, function()
			plough(ctx, c, last, c.root.Position, spec.destroy)
			last = c.root.Position
			return not standing(v)
		end)
		ctx.leg(c, { dir = UP, speed = 3, seconds = spec.hang + spec.throwContact, fly = true, keep = 0 })
		s.wait(spec.hang)
		if not standing(v) then
			return
		end
		v.character:SetAttribute("GrabPath", "throat_down")
		pose(ctx, c, "GallowsThrow", spec.throwContact)
		s.wait(spec.throwContact)
		Grab.drop(v)
		if not standing(v) then
			return
		end
		show(ctx, c, "Launch", v.root.Position, -UP, 1.5)
		ctx.stun(v, 2.2)
		strike(ctx, c, spec, v, { damage = 1, stun = 2.2, knock = look(c) * 6 - UP * spec.fall, heavy = true, ragdoll = true, sure = true })
		s.wait(0.1)
		c.character:SetAttribute("Channel", "Stomp")
		ctx.leg(c, { target = v.character, speed = spec.dive, seconds = 1.6, standoff = 2, fly = true, land = true })
		-- the street first
		s.till(1, function()
			return not standing(v) or height(ctx, v) < 2.5
		end)
		local at = groundBelow(ctx, v.root.Position)
		show(ctx, c, "Slam", at, UP, 1.5)
		strike(ctx, c, spec, v, { damage = spec.damage, stun = 1.4, heavy = true, sure = true, down = "back" })
		smash(ctx, c, at + UP * 2, spec.breakRadius * 0.7, spec.destroy)
		-- then him
		s.till(0.9, function()
			return not standing(v) or c.root.Position.Y - at.Y < 11
		end)
		pose(ctx, c, "StompLand", 0.067)
		s.wait(0.067)
		ctx.leg(c, nil)
		at = groundBelow(ctx, if standing(v) then v.root.Position else c.root.Position)
		show(ctx, c, "Slam", at, UP, 1.7)
		if standing(v) and apart(c, v) <= spec.radius then
			strike(ctx, c, spec, v, { damage = spec.finalDamage, stun = spec.stun, heavy = true, sure = true, down = "back", laid = true })
		end
		shock(ctx, c, spec, v, at, spec.finalDamage * 0.4, 72)
		s.wait(spec.outro)
	end)
end

SinisterKit.run = { maul = maul, breaker = breaker, stalk = stalk, execution = execution } :: { [string]: (any, any, any, Vector3) -> () }

return SinisterKit

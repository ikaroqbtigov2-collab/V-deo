--!strict
-- Web-Man's abilities, server side, with the same tools as the variants' (VariantKit.tools): short scripts, the client only
-- moves the body and draws. He has no wings: what he does up there he does hanging from a line or from whoever he hits.
--   webdance  round the fist, two punches, the leg, the knee (street); in, under them and away (air)
--   webwhip   two webs, the knee, once round on the line, a kick that sends far. Too heavy to pull: he is the one who goes
--   ambush    a web to something near, over them, down on the back. Nothing near to hold on to: over the shoulders by himself
--   webstorm  the special: web after web, blows from every side, tied up, and one that sinks the street
-- `spec.low` is told by whether the victim stands on the street too. His swing and his blows from somebody's back: WebLine.

local Workspace = game:GetService("Workspace")

local KitTools = require(script.Parent:WaitForChild("KitTools"))
local Tools = require(script.Parent:WaitForChild("VariantKit")).tools
local WebLine = require(script.Parent:WaitForChild("WebLine"))

local WebManKit = {}

local standing, flat, choose, height = KitTools.standing, KitTools.flat, KitTools.choose, KitTools.height
local look, apart, towards, pose, show, smash, strike, front = Tools.look, Tools.apart, Tools.towards, Tools.pose, Tools.show, Tools.smash, Tools.strike, Tools.front
local around, groundBelow, play = Tools.around, Tools.groundBelow, Tools.play
local web, wrap = WebLine.draw, WebLine.wrap
type Script = KitTools.Script
type Run = { got: boolean }

local UP = Vector3.yAxis
local CLOSE = Tools.CLOSE
local TURN = 2 * math.pi

-- Nobody pulls these off their feet.
WebManKit.HEAVY = { Butcher = true } :: { [string]: boolean }

local function channel(c: any, kind: string)
	c.character:SetAttribute("Channel", kind)
end

-- One blow of a chain on `v`, who stays in front of him unless it throws. False: it was not there any more.
local function chain(ctx: any, c: any, spec: any, s: Script, run: Run, v: any)
	return function(name: string, contact: number, damage: number, more: { [string]: any }?): boolean
		pose(ctx, c, name, contact)
		s.wait(contact)
		if not standing(v) or apart(c, v) > spec.keep then
			return false
		end
		local at = v.root.Position
		local dir = towards(c, v)
		local air = height(ctx, v) > 3
		local b: any = { damage = damage, stun = 0.75, guard = 1, air = air, react = if air then "ar_recuar" else "recuar" }
		for k, x in more or {} do
			b[k] = x
		end
		if b.knock == nil then
			b.hold = front(c, v)
		end
		if strike(ctx, c, spec, v, b) then
			run.got = true
			show(ctx, c, if b.heavy then "Launch" else "Punch", at, if b.knock and b.knock.Magnitude > 1 then b.knock.Unit else dir, if b.heavy then 1.1 else 0.9)
			return true
		end
		return false
	end
end

local function chase(ctx: any, c: any, s: Script, v: any, speed: number, limit: number, seconds: number, standoff: number?): boolean
	ctx.leg(c, { target = v.character, speed = speed, seconds = seconds, standoff = standoff })
	return s.till(limit, function()
		return not standing(v) or apart(c, v) <= (standoff or 3.3) + 2.8
	end) and standing(v)
end

-- Where a web finds something to hold on to: up there first, on the way to them (nil: nothing near).
local WAYS = { { 0, 60 }, { 35, 50 }, { -35, 50 }, { 75, 35 }, { -75, 35 }, { 180, 45 }, { 0, 25 }, { 110, 20 }, { -110, 20 } }
function WebManKit.anchor(ctx: any, c: any, dir: Vector3, range: number): Vector3?
	local params = KitTools.cityOnly(ctx)
	local from = c.root.Position + UP
	for _, w in WAYS do
		local rise = math.rad(w[2])
		local way = CFrame.Angles(0, math.rad(w[1]), 0):VectorToWorldSpace(dir) * math.cos(rise) + UP * math.sin(rise)
		local hit = Workspace:Raycast(from, way * range, params)
		if hit and hit.Distance > 6 and hit.Position.Y > from.Y + 4 then
			return hit.Position
		end
	end
	return nil
end

-- Dança aracnídea --------------------------------------------------------------------------------------------------------

local function dance(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "WebDance", function(s, run)
		local v = choose(ctx, c, spec.range, 0.35, 10)
		if v == nil then
			ctx.leg(c, { dir = if spec.slip then look(c) else c.aim, speed = 50, seconds = 0.25 })
			s.wait(spec.contact + spec.missOutro)
			return
		end
		local dir = towards(c, v)
		local blow = chain(ctx, c, spec, s, run, v)
		local low = spec.slip ~= nil and height(ctx, v) < 5
		if spec.slip then
			c.state.iframeUntil = math.max(c.state.iframeUntil, ctx.now() + spec.slip) -- the fist goes past his ear
			local side = Vector3.new(-dir.Z, 0, dir.X) * (if (ctx.now() * 10) % 2 < 1 then 1 else -1)
			ctx.leg(c, { to = v.root.Position + side * 2.4 - dir * 2.6, speed = spec.speed, seconds = spec.contact + 0.05, look = v.character })
			s.wait(spec.contact)
		else
			ctx.leg(c, { target = v.character, speed = spec.speed, seconds = spec.contact + 0.5 })
			s.wait(spec.contact)
			s.till(0.3, function()
				return not standing(v) or apart(c, v) <= CLOSE
			end)
		end
		ctx.leg(c, { target = v.character, speed = 85, seconds = spec.maxTime, standoff = 3 })
		local done = false
		if low then
			done = blow("WebTwo", 0.083, spec.damage) and blow("WebTwo", 0.117, spec.damage * 0.8, { react = "girar" })
				and blow("WebHand", 0.2, spec.damage, { react = "dobrar" })
				and blow("WebKnee", 0.183, spec.finalDamage, { knock = dir * spec.knock + UP * spec.lift, stun = spec.stun, stands = true, heavy = true, react = "recuar", guard = 2 })
		else
			done = blow("WebTwoAir", 0.083, spec.damage) and blow("WebPunchAir", 0.117, spec.damage * 0.8)
				and blow("WebUnder", 0.133, spec.damage, { react = "ar_girar" })
				and blow("WebRise", 0.233, spec.damage, { react = "ar_recuar", stun = 1, hold = v.root.Position + UP * 4.5 })
			if done then
				ctx.leg(c, { target = v.character, speed = 95, seconds = 0.6, standoff = 3 })
				done = blow("WebShove", 0.183, spec.finalDamage, { knock = towards(c, v) * spec.knock + UP * spec.lift, stun = spec.stun, heavy = true, ragdoll = true, react = "ar_dobrar", guard = 2 })
				ctx.leg(c, { dir = -towards(c, v), speed = 26, seconds = 0.12, look = v.character, keep = 1 })
			end
		end
		if done and low then
			ctx.leg(c, nil)
		end
		s.wait(if run.got then spec.outro else spec.missOutro)
	end)
end

-- Chicote de teia --------------------------------------------------------------------------------------------------------

local function flyingKick(ctx: any, c: any, spec: any, s: Script, run: Run, v: any, damage: number, knock: Vector3?): boolean
	channel(c, "WebFly")
	ctx.leg(c, { target = v.character, speed = spec.speed * 1.15, seconds = 0.7, standoff = 2.6 })
	if not s.till(0.6, function()
		return not standing(v) or apart(c, v) <= CLOSE
	end) or not standing(v) then
		return false
	end
	local dir = (v.root.Position - c.root.Position + Vector3.new(0, 1e-3, 0)).Unit
	return chain(ctx, c, spec, s, run, v)("WebFlyHit", 0.067, damage, { knock = knock or dir * spec.knock + UP * spec.lift, stun = spec.stun, heavy = true, ragdoll = true, guard = 2, react = "ar_dobrar" })
end

local function whip(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "WebWhip", function(s, run)
		s.wait(spec.contact)
		local v = choose(ctx, c, spec.range, 0.55, 10)
		if v == nil then
			for _, hand in { 1, -1 } do
				web(ctx, c, c.root.Position + c.aim * spec.range * 0.8, hand, 0.3)
			end
			s.wait(spec.missOutro)
			return
		end
		web(ctx, c, v, 1, spec.pull + spec.spin + 0.3)
		web(ctx, c, v, -1, spec.pull + spec.spin + 0.3)
		s.wait(math.min(apart(c, v) / 420, 0.1) + 0.05)
		local low = spec.street == nil and height(ctx, v) < 5
		local blow = chain(ctx, c, spec, s, run, v)
		local dir = towards(c, v)
		if WebManKit.HEAVY[v.id] or v.carrying then -- too heavy: he pulls himself in, feet first
			flyingKick(ctx, c, spec, s, run, v, spec.damage + spec.finalDamage, dir * spec.knock * 0.7 + UP * 10)
			s.wait(if run.got then spec.outro else spec.missOutro)
			return
		end
		if low then
			if not strike(ctx, c, spec, v, { damage = spec.damage * 0.5, stun = 1, hold = c.root.Position + dir * 3.2 + UP * 0.6, air = true, guard = 1, react = "dobrar" }) or v.state.blocking then
				s.wait(spec.missOutro) -- held it with the guard, or it met a dash
				return
			end
			run.got = true
			show(ctx, c, "Dash", v.root.Position, -dir)
			s.till(spec.pull, function()
				return not standing(v) or apart(c, v) <= CLOSE
			end)
			if not blow("WebKneel", 0.117, spec.damage, { stun = 1.1, react = "golpeado" }) then
				s.wait(spec.outro)
				return
			end
		else
			if not chase(ctx, c, s, v, spec.speed, spec.pull, 0.9) or not blow("WebKneeAir", 0.1, spec.damage * 0.5, { stun = 1.1 }) then
				s.wait(spec.missOutro)
				return
			end
		end
		-- once round on the line, which goes round them too
		channel(c, "WebCircle")
		wrap(ctx, v, spec.spin + 1, 5, spec.spin)
		ctx.leg(c, { target = v.character, speed = 85, seconds = spec.spin + 0.1, orbit = 5, turn = TURN / spec.spin, rise = if low then 0.4 else 1 })
		s.wait(spec.spin)
		channel(c, "WebWhip")
		dir = towards(c, v)
		ctx.leg(c, { target = v.character, speed = 85, seconds = 1.2, standoff = 3 })
		if low then
			blow("WebFar", 0.167, spec.finalDamage, { knock = dir * spec.knock + UP * spec.lift, stun = spec.stun, heavy = true, ragdoll = true, guard = 2, react = "dobrar" })
		elseif blow("WebKicks", 0.117, spec.damage, { stun = 1 }) then
			s.wait(0.05)
			if blow("WebKickAir", 0.117, spec.damage * 0.6, { stun = 1.2 }) then
				ctx.leg(c, { dir = -towards(c, v), speed = 60, seconds = 0.14, look = v.character })
				s.wait(0.14)
				flyingKick(ctx, c, spec, s, run, v, spec.finalDamage)
			end
		end
		ctx.leg(c, nil)
		s.wait(spec.outro)
	end)
end

-- Emboscada aracnídea ----------------------------------------------------------------------------------------------------

local function ambush(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "WebAmbush", function(s, run)
		local v = choose(ctx, c, spec.range, 0.45, 12)
		local dir = if v then towards(c, v) else flat(c.aim, look(c))
		local hold = WebManKit.anchor(ctx, c, dir, spec.anchor)
		if hold then
			web(ctx, c, hold, 1, spec.contact + 0.45)
		else
			pose(ctx, c, "WebOver", 0.2)
		end
		s.wait(spec.contact)
		if v == nil then
			ctx.leg(c, { dir = (dir + UP * 0.9).Unit, speed = 62, seconds = 0.25, keep = 1 })
			s.wait(spec.missOutro)
			return
		end
		local blow = chain(ctx, c, spec, s, run, v)
		if spec.over and height(ctx, v) < 5 then
			-- up and over their head, down on the back, and the way he came from
			local top = if hold then spec.over else spec.over * 0.62 -- without a line: off their shoulders
			ctx.leg(c, { to = v.root.Position + UP * top - dir * 2, speed = spec.speed, seconds = 0.4, look = v.character })
			s.till(0.36, function()
				return not standing(v) or c.root.Position.Y - v.root.Position.Y > top * 0.75
			end)
			if hold then
				pose(ctx, c, "WebOver", 0.2)
			else
				show(ctx, c, "Punch", v.root.Position + UP * 2, UP, 0.5)
			end
			if not standing(v) then
				return
			end
			dir = towards(c, v)
			dir = if flat(v.root.Position - c.root.Position, dir):Dot(dir) > 0 then dir else -dir
			ctx.leg(c, { to = v.root.Position + dir * 3.4 + UP * 1.5, speed = spec.speed, seconds = 0.4, look = v.character })
			s.wait(0.13)
			if not blow("WebHeel", 0.2, spec.damage, { stun = 1.05, react = "dobrar", guard = 2 }) then
				ctx.leg(c, nil)
				s.wait(spec.missOutro)
				return
			end
			ctx.leg(c, { target = v.character, speed = 80, seconds = 0.6, standoff = 3 })
			s.wait(0.22)
			blow("WebFarPunch", 0.183, spec.finalDamage, { knock = towards(c, v) * spec.knock + UP * spec.lift, stun = spec.stun, heavy = true, ragdoll = true, guard = 2, react = "recuar" })
			smash(ctx, c, c.root.Position + towards(c, v) * 5, 4, 35)
		else
			-- a line to the side, a sharp turn, and he is behind them
			local side = Vector3.new(-dir.Z, 0, dir.X) * (if hold and (hold - c.root.Position):Dot(Vector3.new(-dir.Z, 0, dir.X)) < 0 then -1 else 1)
			ctx.leg(c, { to = v.root.Position + side * 8 + UP * 3, speed = spec.speed, seconds = 0.5, look = v.character })
			s.till(0.42, function()
				return not standing(v) or (v.root.Position + side * 8 + UP * 3 - c.root.Position).Magnitude < 5
			end)
			if not standing(v) then
				return
			end
			show(ctx, c, "Dash", c.root.Position, -side)
			ctx.leg(c, { to = v.root.Position + dir * 3.6, speed = spec.speed * 1.1, seconds = 0.2, look = v.character })
			s.wait(0.08)
			ctx.leg(c, { target = v.character, speed = 110, seconds = 1.6, standoff = 3 })
			if blow("WebKneeAir", 0.15, spec.damage, { stun = 1, react = "ar_dobrar", guard = 2 }) then
				s.wait(0.1)
				if blow("WebKickAir", 0.133, spec.damage * 0.8, { stun = 1.05, react = "ar_girar" }) then
					s.wait(0.13)
					if blow("WebShove", 0.183, spec.finalDamage, { knock = towards(c, v) * spec.knock + UP * spec.lift, stun = spec.stun, heavy = true, ragdoll = true, guard = 2, react = "ar_dobrar" }) then
						ctx.leg(c, { dir = (-towards(c, v) + UP * 0.6).Unit, speed = 34, seconds = 0.12, look = v.character, keep = 1 })
					end
				end
			end
		end
		ctx.leg(c, if run.got and height(ctx, c) > 6 then { dir = UP, speed = 6, seconds = 0.12, keep = 1 } else nil)
		s.wait(if run.got then spec.outro else spec.missOutro)
	end)
end

-- Teia sem fim! ----------------------------------------------------------------------------------------------------------

-- The last blow lands: the street gives, and whoever stood near feels it.
local function crater(ctx: any, c: any, spec: any, v: any, dir: Vector3)
	local at = groundBelow(ctx, v.root.Position)
	show(ctx, c, "Slam", at, UP, 1.6)
	for _, o in around(ctx, c, at, spec.radius) do
		if o ~= v then
			strike(ctx, c, spec, o, { damage = spec.finalDamage * 0.35, stun = 0.7, knock = flat(o.root.Position - at, dir) * 58 + UP * 22, heavy = true, ragdoll = true, guard = 2 })
		end
	end
	smash(ctx, c, at + UP * 2, spec.breakRadius, spec.destroy)
end

local function storm(ctx: any, c: any, spec: any)
	play(ctx, c, spec, "WebStorm", function(s, run)
		local v = choose(ctx, c, spec.range, 0.4, 14)
		s.wait(spec.contact)
		if v == nil or not standing(v) then
			web(ctx, c, c.root.Position + c.aim * 40, 1, 0.4)
			s.wait(0.35)
			return
		end
		local low = spec.street == nil and height(ctx, v) < 5
		local blow = chain(ctx, c, spec, s, run, v)
		local function hit(damage: number, more: { [string]: any }?): { [string]: any }
			local b: any = { stun = 1.5, sure = run.got }
			for k, x in more or {} do
				b[k] = x
			end
			return b
		end
		-- web after web
		channel(c, if low then "WebVolley" else "WebVolleyAir")
		ctx.leg(c, { dir = UP, speed = 0, seconds = 0.8, look = v.character })
		for i = 1, spec.webs do
			web(ctx, c, v, if i % 2 == 0 then -1 else 1, 0.9)
			if i == 2 and not strike(ctx, c, spec, v, { damage = spec.damage * 0.5, stun = 1.6, hold = v.root.Position, air = not low, guard = 2 }) then
				s.wait(0.3)
				return
			elseif i == 2 and v.state.blocking then
				s.wait(0.3) -- behind the guard the webs hold nothing
				return
			end
			s.wait(0.08)
		end
		run.got = true
		channel(c, "WebStorm")
		local dir = towards(c, v)
		if low then
			pose(ctx, c, "WebPull", 0.233)
			s.wait(0.2)
			strike(ctx, c, spec, v, { damage = spec.damage * 0.5, stun = 1.5, hold = c.root.Position + dir * 3.2 + UP * 0.6, air = true, sure = true, react = "dobrar" })
			s.till(0.75, function()
				return not standing(v) or apart(c, v) <= CLOSE
			end)
			if not standing(v) or not chase(ctx, c, s, v, 120, 0.4, 0.7) or not blow("WebKneel", 0.117, spec.damage, hit(1)) then
				return
			end
			-- over them on a line, and round them
			local hold = WebManKit.anchor(ctx, c, dir, 60)
			web(ctx, c, hold or c.root.Position + UP * 40 + dir * 12, 1, 0.4)
			pose(ctx, c, "WebUp", 0.117)
			ctx.leg(c, { to = v.root.Position + UP * 9 - dir, speed = 95, seconds = 0.3, look = v.character })
			s.wait(0.22)
			pose(ctx, c, "WebOver", 0.15)
			ctx.leg(c, { to = v.root.Position + dir * 3.2, speed = 110, seconds = 0.4, look = v.character })
			s.wait(0.24)
			ctx.leg(c, { target = v.character, speed = 90, seconds = spec.maxTime, standoff = 3 })
			for _, b in { { "WebTwo", 0.083 }, { "WebHand", 0.2 }, { "WebSpin", 0.133 } } :: { { any } } do
				if not blow(b[1], b[2], spec.damage, hit(1)) then
					return
				end
				s.wait(0.1)
			end
		else
			pose(ctx, c, "WebPullAir", 0.233)
			s.wait(0.15)
			if not chase(ctx, c, s, v, spec.speed, 0.6, 1.2) then
				return
			end
			-- hangs on and goes round them, a blow from each side
			for i, b in { { "WebTwoAir", 0.083 }, { "WebKickAir", 0.133 }, { "WebKneeAir", 0.15 }, { "WebPunchAir", 0.133 } } :: { { any } } do
				if not blow(b[1], b[2], spec.damage, hit(1)) then
					return
				end
				ctx.leg(c, { target = v.character, speed = 85, seconds = 0.4, orbit = 3.8, turn = 7.5 * (if i % 2 == 0 then -1 else 1), rise = if i % 2 == 0 then 1.6 else -0.6 })
				s.wait(0.17)
				ctx.leg(c, { target = v.character, speed = 90, seconds = 0.6, standoff = 3 })
			end
			pose(ctx, c, "WebOver", 0.18)
			ctx.leg(c, { to = v.root.Position + UP * 4.4 + look(c) * 3.4, speed = 80, seconds = 0.3, look = v.character })
			s.wait(0.24)
		end
		if not standing(v) or apart(c, v) > spec.keep + 6 then
			return
		end
		-- tied up: arms and chest, one turn after another
		channel(c, if low then "WebWrap" else "WebWrapAir")
		ctx.stun(v, spec.wrap + 1.6)
		ctx.shove(v, { vel = Vector3.zero, hold = v.root.Position, ragdoll = false, seconds = spec.wrap + 1.2, face = c.root.Position, air = not low })
		wrap(ctx, v, spec.wrap + 2.6, if low then 16 else 8, spec.wrap, true)
		web(ctx, c, v, 1, spec.wrap)
		web(ctx, c, v, -1, spec.wrap)
		ctx.leg(c, { target = v.character, speed = 95, seconds = spec.wrap + 0.1, orbit = 4.6, turn = TURN * (if low then 2 else 1) / spec.wrap, rise = if low then 0 else 0.5 })
		s.wait(spec.wrap)
		channel(c, "WebStorm")
		dir = towards(c, v)
		if low then
			pose(ctx, c, "WebPull", 0.2)
			ctx.leg(c, { to = v.root.Position + UP * 10.5 - dir * 4, speed = 90, seconds = 0.34, look = v.character })
			s.wait(0.26)
			if not standing(v) then
				return
			end
			web(ctx, c, v, 1, 0.4)
			web(ctx, c, v, -1, 0.4)
			pose(ctx, c, "WebHammer", 0.333, 0.6)
			s.wait(0.12)
			ctx.leg(c, { target = v.character, speed = 150, seconds = 0.4, standoff = 3 })
			s.wait(0.213)
			s.till(0.2, function()
				return apart(c, v) <= CLOSE
			end)
			ctx.leg(c, nil)
			if standing(v) and apart(c, v) <= spec.keep then
				strike(ctx, c, spec, v, { damage = spec.finalDamage, stun = spec.stun, heavy = true, sure = true, down = "back" })
				crater(ctx, c, spec, v, dir)
			end
		else
			if not flyingKick(ctx, c, spec, s, run, v, spec.damage, dir * 12 + UP * 6) then
				return
			end
			channel(c, "WebVolleyAir")
			ctx.leg(c, { dir = -dir, speed = 40, seconds = 0.16, look = v.character })
			wrap(ctx, v, 2.4, 6, 0.3, true, true)
			for i = 1, 5 do
				web(ctx, c, v, if i % 2 == 0 then -1 else 1, 0.9)
				s.wait(0.06)
			end
			channel(c, "WebStorm")
			pose(ctx, c, "WebHurl", 0.3, 0.3)
			s.wait(0.3)
			if not standing(v) then
				return
			end
			show(ctx, c, "Launch", v.root.Position, -UP, 1.4)
			strike(ctx, c, spec, v, { damage = spec.finalDamage * 0.35, stun = 1.6, knock = dir * 14 - UP * spec.drop, heavy = true, ragdoll = true, sure = true })
			channel(c, "WebDive")
			s.till(1.3, function()
				return not standing(v) or height(ctx, v) < 5
			end)
			if standing(v) then
				strike(ctx, c, spec, v, { damage = spec.finalDamage * 0.65, stun = spec.stun, heavy = true, sure = true, down = "back" })
			end
			crater(ctx, c, spec, v, dir)
			-- and down after them, on a line of his own
			local ground = groundBelow(ctx, c.root.Position)
			ctx.leg(c, { to = ground + UP * 3.2, speed = 120, seconds = 1, keep = 0 })
			s.till(0.9, function()
				return c.root.Position.Y - ground.Y < 6
			end)
			channel(c, "WebStorm")
			pose(ctx, c, "WebLand", 0.02, 0.24)
		end
		s.wait(spec.outro)
	end)
end

WebManKit.run = { webdance = dance, webwhip = whip, ambush = ambush, webstorm = storm } :: { [string]: (any, any, any, Vector3) -> () }

return WebManKit

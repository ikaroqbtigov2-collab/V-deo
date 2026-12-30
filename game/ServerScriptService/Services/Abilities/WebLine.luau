--!strict
-- Web-Man's lines and what his head feels, server side. The client swings (WebController, WebRules); here the server says
-- which web holds, for how long, and what the blows from it do. ctx = the kit API of CombatService. His notes: c.web.
--   a wall     only a point to hang from: checked and shown to everybody
--   a body     TIE: it goes on flying and fighting; every dash of theirs, every punch and every blow on him wears the line
--   climbing   (WallRules) his client moves him; here only: is there a wall, so that everybody sees him on it (attribute Wall)
--   their back within TIE.close he holds on: five blows of his own (HANG), nobody is stopped by them, and then he jumps off
-- Sense (Passives.SENSE): warn() and feel() tell him what is coming; dodge() is asked on every blow: a dash just before it is a
--   perfect one, and with the reflex ready the blow misses by itself. SenseAt (attribute) = when the reflex is ready again.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Combat = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Combat")
local CombatRules = require(Combat:WaitForChild("CombatRules"))
local Passives = require(Combat:WaitForChild("Passives"))
local WallRules = require(Combat:WaitForChild("WallRules"))
local WebRules = require(Combat:WaitForChild("WebRules"))
local Projectiles = require(script.Parent:WaitForChild("Projectiles"))
local KitTools = require(script.Parent:WaitForChild("KitTools"))
local Tools = require(script.Parent:WaitForChild("VariantKit")).tools

local WebLine = {}

local TIE, KICK, HANG, WEB, SENSE = WebRules.TIE, WebRules.KICK, WebRules.HANG, WebRules.WEB, Passives.SENSE
local UP = Vector3.yAxis
local standing, choose = KitTools.standing, KitTools.choose
local apart, towards, pose, show, strike = Tools.apart, Tools.towards, Tools.pose, Tools.show, Tools.strike

export type Line = { kind: string, at: Vector3?, on: any?, left: number, full: number } -- kind "wall" | "tie" | "back"
export type Notes = {
	line: Line?,
	ready: number, -- the next one on a body
	letAt: number, -- when the last one ended
	kickAt: number,
	cycle: number, -- the blow from their back
	blowAt: number,
	dashedAt: number,
	senseAt: number, -- the next perfect dodge
	reflexAt: number, -- the next blow that misses by itself
	feltAt: number,
	warnAt: number,
	wall: Vector3?, -- the way out of the wall he climbs
	wallAt: number, -- when it is looked at again
	answer: { on: any, untilT: number, full: boolean }?, -- full: a perfect dodge; after the reflex it hits less hard,
}

function WebLine.new(): Notes
	return { line = nil, ready = 0, letAt = -math.huge, kickAt = 0, cycle = 0, blowAt = 0, dashedAt = -math.huge, senseAt = 0, reflexAt = 0, feltAt = 0, warnAt = 0, wall = nil, wallAt = 0, answer = nil }
end

-- A web of a move, drawn by everybody: from his hand to a point or a body.
function WebLine.draw(ctx: any, c: any, to: any, hand: number, seconds: number)
	ctx.fx("WebFx", { who = c.character, kind = "line", to = if typeof(to) == "Vector3" then to else to.character, hand = hand, seconds = seconds })
end

-- Bands round a body; arms = tied down along the sides.
function WebLine.wrap(ctx: any, v: any, seconds: number, bands: number, over: number, arms: boolean?, legs: boolean?)
	ctx.fx("WebFx", { who = v.character, kind = "wrap", seconds = seconds, bands = bands, over = over, arms = arms, legs = legs })
	if arms then
		v.character:SetAttribute("WrapUntil", ctx.now() + seconds)
	end
end

-- On their back the two bodies would push each other apart.
local function untouch(c: any, v: any?)
	for _, d in c.character:GetChildren() do
		if d:IsA("NoCollisionConstraint") and d.Name == "WebHold" then
			d:Destroy()
		end
	end
	if v == nil then
		return
	end
	for _, mine in { "Torso", "Head", "HumanoidRootPart" } do
		for _, theirs in { "Torso", "Head", "HumanoidRootPart" } do
			local a, b = c.character:FindFirstChild(mine), v.character:FindFirstChild(theirs)
			if a and b then
				local n = Instance.new("NoCollisionConstraint")
				n.Name, n.Part0, n.Part1 = "WebHold", a, b
				n.Parent = c.character
			end
		end
	end
end

local function publish(c: any)
	local l = c.web.line
	c.character:SetAttribute("Web", if l then l.kind else nil)
	c.character:SetAttribute("WebOn", if l and l.on then l.on.character.Name else nil)
	c.character:SetAttribute("WebLeft", if l and l.on then math.clamp(math.floor(l.left / l.full * 20 + 0.5) / 20, 0, 1) else nil)
end

-- why: nil he let go | "broke" the line gave | "thrown" off their back | "hit" a blow took him out of it
function WebLine.release(ctx: any, c: any, why: string?)
	local w = c.web
	if w == nil or w.line == nil then
		return
	end
	local l = w.line
	w.line = nil
	w.letAt = ctx.now()
	if l.kind == "back" then
		untouch(c, nil)
	end
	if l.on then
		w.ready = ctx.now() + TIE.pause
	end
	publish(c)
	ctx.fx("WebOff", { who = c.character, why = why })
	if why == "thrown" and l.on and standing(l.on) then
		ctx.shove(c, { vel = -Tools.look(l.on) * 48 + UP * 14, ragdoll = false, seconds = 0.3, face = l.on.root.Position, air = true })
	end
end

-- Is there something solid that way? (He may be going round a corner.)
local function walled(ctx: any, c: any, n: Vector3): boolean
	local params, from = KitTools.cityOnly(ctx), c.root.Position
	for _, off in { Vector3.zero, UP * 2, -UP * 2, Vector3.new(-n.Z, 0, n.X) * 2, Vector3.new(n.Z, 0, -n.X) * 2 } do
		local hit = Workspace:Raycast(from + off + n * 2, -n * 9, params)
		if hit and hit.Instance.Anchored then
			return true
		end
	end
	return false
end

function WebLine.unstick(ctx: any, c: any)
	local w = c.web
	if w and w.wall then
		w.wall = nil
		w.letAt = ctx.now()
		c.character:SetAttribute("Wall", nil)
	end
end

local function able(ctx: any, c: any): boolean
	return c.web ~= nil and ctx.inMatch() and c.channel == nil and not CombatRules.stunned(c.state, ctx.now()) and not (c.frozen or c.carrying or c.driving or c.lifted) and c.character:GetAttribute("Grabbed") == nil
end

local function finite(v: any): boolean
	return typeof(v) == "Vector3" and v == v and v.Magnitude < 1e5
end

-- On a wall, where his client says there is one.
local function stick(ctx: any, c: any, n: any)
	if not able(ctx, c) or not finite(n) or n.Magnitude < 0.5 or math.abs(n.Unit.Y) > 0.5 or not walled(ctx, c, n.Unit) then
		return
	end
	WebLine.release(ctx, c, "off")
	c.web.wall, c.web.wallAt = n.Unit, ctx.now() + WallRules.WALL.check
	c.state.blocking = false
	c.character:SetAttribute("Blocking", false)
	c.character:SetAttribute("Wall", n.Unit)
end

-- A web on something solid, where his client says it saw it.
function WebLine.shoot(ctx: any, c: any, at: any, hand: any)
	if not able(ctx, c) or not finite(at) then
		return
	end
	local from = c.root.Position
	local offset = at - from
	local far = offset.Magnitude
	if far < 4 or far > WEB.range + 30 or offset.Y < 2 then
		return
	end
	local hit = Workspace:Raycast(from + UP * 1.5, (at - from - UP * 1.5) * 1.05, KitTools.cityOnly(ctx))
	if hit == nil or (hit.Position - at).Magnitude > 12 + far * 0.1 then
		return -- nothing there: he hangs from nobody's air
	end
	c.web.line = { kind = "wall", at = at, on = nil, left = 1, full = 1 }
	c.state.blocking = false
	c.character:SetAttribute("Blocking", false)
	publish(c)
	ctx.fx("Web", { who = c.character, at = at, normal = hit.Normal, hand = if hand == -1 then -1 else 1 })
end

function WebLine.tie(ctx: any, c: any, model: any, hand: any)
	if not able(ctx, c) or typeof(model) ~= "Instance" or ctx.now() < c.web.ready then
		return
	end
	local v = ctx.all()[model]
	if v == nil or v == c or not ctx.canDamage(c, v) or apart(c, v) > WEB.range + 15 or not KitTools.clear(ctx, c.root.Position, v.root.Position) then
		return
	elseif ctx.now() < v.state.iframeUntil then
		c.web.ready = ctx.now() + 0.5 -- it went past them
		return
	end
	c.web.line = { kind = "tie", at = nil, on = v, left = TIE.hold, full = TIE.hold }
	c.web.cycle = 0
	c.state.blocking = false
	c.character:SetAttribute("Blocking", false)
	publish(c)
	ctx.fx("Web", { who = c.character, on = v.character, hand = if hand == -1 then -1 else 1 })
	if v.player then
		ctx.tell(v.player, "Notice", { text = "Uma teia prendeu você: esquive para arrebentar" })
	end
end

-- Hand over hand all the way: on their back.
local function climb(ctx: any, c: any)
	local l = c.web.line
	if l and l.kind == "tie" and apart(c, l.on) <= TIE.close + 3 then
		c.web.line = { kind = "back", at = nil, on = l.on, left = TIE.body, full = TIE.body }
		c.web.cycle, c.web.blowAt = 0, 0
		untouch(c, l.on)
		publish(c)
		ctx.fx("Web", { who = c.character, on = l.on.character, back = true, hand = 1 })
	end
end

-- One of the five from there. Nobody is held by them: a variant with him on its back flies on and fights on.
local function blow(ctx: any, c: any)
	local w, t = c.web, ctx.now()
	local l = w.line
	if l == nil or l.kind ~= "back" or t < w.blowAt - 0.06 then
		return
	end
	local v = l.on
	w.cycle += 1
	local last = w.cycle >= #HANG
	local b = HANG[math.min(w.cycle, #HANG)]
	w.blowAt = t + b.wait
	l.left = math.max(l.left, b.wait + 0.3)
	pose(ctx, c, b.pose, b.contact)
	if w.cycle == 4 then -- both webs on the neck
		WebLine.draw(ctx, c, v, 1, 0.45)
		WebLine.draw(ctx, c, v, -1, 0.45)
	end
	ctx.later(b.contact, function()
		if w.line == nil or w.line.on ~= v or not standing(v) or not standing(c) then
			return
		end
		local at = v.root.Position
		local dir = Tools.look(v) * 0.6 - UP * (if last then 1 else 0.1)
		if strike(ctx, c, { id = "WebHang" }, v, { damage = b.damage, stun = if last then 0.45 else 0, guard = 1, sure = true }) then
			show(ctx, c, if last then "Launch" else "Punch", at + UP * 1.2, dir.Unit, 0.6 + b.damage / 14)
		end
		if last then
			ctx.later(b.wait - b.contact, function()
				if w.line and w.line.on == v then
					WebLine.release(ctx, c, "off")
				end
			end)
		end
	end)
end

-- Out of a swing at somebody, feet first.
local KICK_SPEC = { id = "WebKick", slot = "M1", speedMult = 1, maxTime = KICK.seconds + 0.6 }
function WebLine.kick(ctx: any, c: any, aim: any): boolean
	local w, t = c.web, ctx.now()
	if not able(ctx, c) or t < w.kickAt then
		return false
	end
	if finite(aim) and aim.Magnitude > 0.1 then
		c.aim = aim.Unit
	end
	local l = w.line
	if l == nil and w.wall == nil and c.player and t - w.letAt > KICK.after then
		return false
	end
	local v = if l and l.kind == "tie" and apart(c, l.on) < KICK.range * 1.4 then l.on else choose(ctx, c, KICK.range, KICK.cone, nil)
	if v == nil then
		return false
	end
	WebLine.release(ctx, c, "kick")
	WebLine.unstick(ctx, c)
	w.kickAt = t + KICK.again
	local speed = WebRules.kickSpeed(c.root.AssemblyLinearVelocity.Magnitude)
	KitTools.perform(ctx, c, KICK_SPEC, "WebFly", function(s)
		WebLine.draw(ctx, c, v, 1, KICK.seconds)
		show(ctx, c, "Dash", c.root.Position, (v.root.Position - c.root.Position).Unit)
		ctx.leg(c, { target = v.character, speed = speed, seconds = KICK.seconds + 0.2, standoff = 2.6 })
		if not s.till(KICK.seconds, function()
			return not standing(v) or apart(c, v) <= KICK.reach
		end) or not standing(v) then
			ctx.leg(c, nil)
			s.wait(0.25)
			return
		end
		local dir = (v.root.Position - c.root.Position + Vector3.new(0, 1e-3, 0)).Unit
		local at = v.root.Position
		pose(ctx, c, "WebFlyHit", 0.067)
		if strike(ctx, c, KICK_SPEC, v, { damage = WebRules.kickDamage(speed), stun = KICK.stun, knock = dir * KICK.knock + UP * KICK.lift, heavy = true, ragdoll = true, guard = 2 }) then
			show(ctx, c, "Launch", at, dir, 1.2)
		end
		ctx.leg(c, { dir = (-dir * KICK.back + UP * KICK.up).Unit, speed = math.sqrt(KICK.back ^ 2 + KICK.up ^ 2), seconds = 0.12, look = v.character, keep = 1 })
		s.wait(0.3)
	end, function()
		ctx.leg(c, nil)
	end)
	return true
end

-- The remote "Web": Stick(normal) | Unstick | Shoot(at, hand) | Tie(model, hand) | Climb | Blow | Kick(aim) | Off
function WebLine.act(ctx: any, c: any, what: any, a: any, b: any)
	if c.web == nil then
		return
	elseif what == "Off" then
		WebLine.release(ctx, c, "off")
	elseif what == "Unstick" then
		WebLine.unstick(ctx, c)
	elseif what == "Stick" then
		stick(ctx, c, a)
	elseif not able(ctx, c) then
		return
	elseif what == "Shoot" then
		WebLine.shoot(ctx, c, a, b)
	elseif what == "Tie" then
		WebLine.tie(ctx, c, a, b)
	elseif what == "Climb" then
		climb(ctx, c)
	elseif what == "Blow" then
		blow(ctx, c)
	elseif what == "Kick" then
		WebLine.kick(ctx, c, a)
	end
end

-- Something strains the lines on `v` (a dash, a punch of theirs) or on whoever hangs there.
function WebLine.strain(ctx: any, v: any, amount: number)
	for _, c in ctx.all() do
		local l = c.web and c.web.line
		if l and l.on == v then
			l.left -= amount
		end
	end
end

-- `c` has taken a blow.
function WebLine.hurt(ctx: any, c: any, knock: Vector3?, stun: number)
	local l = c.web and c.web.line
	if l == nil then
		return
	elseif (knock and knock.Magnitude > TIE.breakKnock) or l.kind == "wall" or stun >= 0.7 then
		WebLine.release(ctx, c, "hit")
	else
		l.left -= TIE.hurt
	end
end

-- Sense ---------------------------------------------------------------------------------------------------------------

-- Somebody starts a blow: whoever it is meant for and feels such things is told.
function WebLine.warn(ctx: any, a: any, range: number, cone: number)
	local t = ctx.now()
	local look = a.aim
	for _, c in ctx.all() do
		if c.passive == "sense" and c.web and t >= c.web.warnAt and ctx.canDamage(a, c) then
			local d = c.root.Position - a.root.Position
			local flat = Tools.look(a)
			if d.Magnitude <= range and (d.Magnitude < 5 or math.max(d.Unit:Dot(look), d.Unit:Dot(flat)) >= cone) then
				c.web.warnAt = t + 0.45
				c.sensedAt = t -- bots answer
				ctx.fx("WebFx", { who = c.character, kind = "sense", from = a.character })
			end
		end
	end
end

-- Before any blow: somebody charges at him from afar, or something thrown is on its way.
local function feel(ctx: any, c: any, t: number)
	local w = c.web
	if t < w.feltAt or t < w.warnAt then
		return
	end
	w.feltAt = t + 0.08
	local pos = c.root.Position
	local from = Projectiles.toward(pos, SENSE.ahead, SENSE.wide, function(owner: any): boolean
		return ctx.canDamage(owner, c)
	end)
	if from == nil then
		for _, a in ctx.all() do
			if ctx.canDamage(a, c) and standing(a) then
				local d = pos - a.root.Position
				local far = d.Magnitude
				local v = a.root.AssemblyLinearVelocity
				local closing = if far > 1 then v:Dot(d / far) else 0
				if far > 12 and closing > SENSE.closing and closing > v.Magnitude * 0.93 and far / closing <= SENSE.ahead then
					from = a
					break
				end
			end
		end
	end
	if from then
		w.warnAt = t + 0.45
		w.feltAt = t + 1.4
		ctx.fx("WebFx", { who = c.character, kind = "sense", from = from.character })
	end
end

function WebLine.dashed(ctx: any, c: any)
	if c.web then
		c.web.dashedAt = ctx.now()
	end
end

-- True: the blow `o` of `a` misses him. Only what is aimed at him by hand; what fills an area still lands.
function WebLine.dodge(ctx: any, c: any, a: any, o: any): boolean
	local w, t = c.web, ctx.now()
	if c.passive ~= "sense" or w == nil or not o.melee or c.frozen or c.character:GetAttribute("Grabbed") then
		return false
	end
	local perfect = t >= w.senseAt and t - w.dashedAt <= SENSE.window and not CombatRules.stunned(c.state, t)
	if not perfect then
		local down = (c.character:GetAttribute("KnockUntil") or 0) > t
		local special = a.channel and a.channel.slot == "G"
		if t < w.reflexAt or down or special or o.guardCost >= 100 or c.channel or c.state.blocking or c.driving or c.lifted then
			return false
		end
	end
	w.senseAt = t + SENSE.again
	w.reflexAt = if perfect then w.reflexAt - SENSE.perfect else t + SENSE.reflex
	w.answer = { on = a, untilT = t + SENSE.answer, full = perfect }
	c.evadedAt = t
	c.state.iframeUntil = math.max(c.state.iframeUntil, t + (if perfect then 0.25 else SENSE.safe))
	c.state.busyUntil = math.min(c.state.busyUntil, t)
	if not perfect then -- out of whatever held him, a long step to the side of the fist
		c.state.stunUntil = math.min(c.state.stunUntil, t)
		c.character:SetAttribute("StunUntil", c.state.stunUntil)
		if w.line == nil then
			local way = towards(a, c)
			local side = Vector3.new(-way.Z, 0, way.X)
			side = if side.Magnitude > 0.1 then side.Unit else c.root.CFrame.RightVector
			local move = c.root.AssemblyLinearVelocity
			local k = if math.abs(move:Dot(side)) > 6 then math.sign(move:Dot(side)) elseif w.cycle % 2 == 0 then 1 else -1
			ctx.leg(c, { dir = (side * k + Vector3.new(way.X, 0, way.Z) * 0.45).Unit, speed = SENSE.slip, seconds = SENSE.slipSeconds, look = a.character, through = true, keep = 0.25 })
		end
	end
	ctx.haste(c, SENSE.speed, if perfect then SENSE.seconds else SENSE.brief)
	c.character:SetAttribute("AnswerUntil", t + SENSE.answer)
	pose(ctx, c, "WebDodge", 0.15, 0.1)
	ctx.fx("WebFx", { who = c.character, kind = "sense", from = a.character, perfect = true })
	return true
end

-- The punch pressed right after a dodge of the sense: a web to the face, and the knee.
local ANSWER_SPEC = { id = "WebAnswer", slot = "M1", speedMult = 0.3, maxTime = 1.6 }
function WebLine.answer(ctx: any, c: any): boolean
	local w, t = c.web, ctx.now()
	local ready = w and w.answer
	if ready == nil then
		return false
	end
	w.answer = nil
	c.character:SetAttribute("AnswerUntil", nil)
	local v = ready.on
	if t > ready.untilT or not able(ctx, c) or not standing(v) or not ctx.canDamage(c, v) or apart(c, v) > 40 then
		return false
	end
	KitTools.perform(ctx, c, ANSWER_SPEC, "WebAnswer", function(s)
		pose(ctx, c, "WebAnswer", 0.133)
		WebLine.draw(ctx, c, v, 1, 0.6)
		ctx.leg(c, { target = v.character, speed = 30, seconds = 0.4, standoff = 6 })
		s.wait(0.133)
		local at = v.root.Position
		if not standing(v) or not strike(ctx, c, ANSWER_SPEC, v, { damage = if ready.full then 4 else 3, stun = if ready.full then 0.8 else 0.5, hold = c.root.Position + towards(c, v) * 3.2, air = Tools.flying(v), guard = 1, react = "golpeado" }) then
			s.wait(0.2)
			return
		end
		show(ctx, c, "Punch", at, -towards(c, v), 0.8)
		ctx.leg(c, { target = v.character, speed = 90, seconds = 0.5, standoff = 2.8 })
		s.till(0.35, function()
			return apart(c, v) <= Tools.CLOSE
		end)
		pose(ctx, c, "WebKnee", 0.183)
		s.wait(0.183)
		if standing(v) and apart(c, v) <= 9 then
			local dir = towards(c, v)
			at = v.root.Position
			if strike(ctx, c, ANSWER_SPEC, v, { damage = if ready.full then 10 else 6, stun = if ready.full then 0.9 else 0.6, knock = dir * 66 + UP * 16, heavy = true, guard = 1 }) then
				show(ctx, c, "Launch", at, dir, 0.9)
			end
		end
		s.wait(0.15)
	end, function()
		ctx.leg(c, nil)
	end)
	return true
end

-- Every frame: the lines on a body wear out, or are pulled too far.
function WebLine.step(ctx: any, dt: number)
	for _, c in ctx.all() do
		local w = c.web
		local l = w and w.line
		if w and c.passive == "sense" then
			if c.character:GetAttribute("SenseAt") ~= w.reflexAt then
				c.character:SetAttribute("SenseAt", w.reflexAt)
			end
			if ctx.inMatch() and not c.driving then
				feel(ctx, c, ctx.now())
			end
		end
		if w and w.wall and ctx.now() >= w.wallAt then
			w.wallAt = ctx.now() + WallRules.WALL.check
			if not able(ctx, c) or not (walled(ctx, c, w.wall) or walled(ctx, c, -c.root.CFrame.LookVector)) then
				WebLine.unstick(ctx, c)
			end
		end
		if l == nil then
			continue
		elseif l.kind == "wall" then
			if (l.at - c.root.Position).Magnitude > WEB.range + 60 then
				WebLine.release(ctx, c, "broke")
			end
			continue
		end
		l.left -= dt
		local far = apart(c, l.on)
		if not standing(l.on) or not ctx.canDamage(c, l.on) or l.on.driving then
			WebLine.release(ctx, c, "off")
		elseif l.left <= 0 or far > (if l.kind == "back" then 26 else WEB.range + TIE.slack) then
			WebLine.release(ctx, c, if l.kind == "back" and far <= 26 then "thrown" else "broke")
		else
			publish(c)
		end
	end
end

function WebLine.reset(ctx: any, c: any)
	if c.web then
		WebLine.release(ctx, c, "off")
		WebLine.unstick(ctx, c)
		c.web = WebLine.new()
		c.character:SetAttribute("AnswerUntil", nil)
	end
	c.character:SetAttribute("WrapUntil", nil)
end

return WebLine

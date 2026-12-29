--!strict
-- What somebody on the street decides. Pure: it reads the situation and answers with a plan (PedRules.State); the
-- PedestrianService asks, keeps the answer and tells the players.
--
-- Everyone has a character of their own (`trait`). Most run for cover and stay there until it has been quiet for a while,
-- then look before they get up; the timid freeze where they are when it is right on top of them; the bold stop and film
-- from far away; some go and help whoever is hurt.
-- A blow takes health away and breaks bones. Who survives lies there for a while, and then gets up holding an arm, limps
-- or drags themselves to the wall and waits there. PedestrianService.hurt() lists them (bones, health, place).

local City = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("City")
local PedKit = require(City:WaitForChild("PedKit"))
local PedPaths = require(City:WaitForChild("PedPaths"))
local PedRules = require(City:WaitForChild("PedRules"))
local CityConfig = require(City.Parent:WaitForChild("Config"):WaitForChild("CityConfig"))

local CFG = CityConfig.Pedestrians
local MIND = CFG.Mind
local HURT = CFG.Hurt
local BONES = PedRules.BONES
local FLAT = Vector3.new(1, 0, 1)

local PedMind = {}

export type Trait = { nerve: number, kind: boolean, films: boolean, pace: number, react: number }
-- goal: "hide" | "cower" | "far" | "watch" | "home" | "hurt" | "help" | "helped"
export type Mind = {
	id: number, goal: string, health: number, bones: number,
	danger: Vector3, -- where the last one was
	calmAt: number, -- it has been quiet since
	spot: PedPaths.Spot?,
	helps: number?, helper: number?,
	since: number, -- of the goal
	settled: number, -- hurt: when they are where they will stay
	tries: number,
	land: Vector3?, place: Vector3?, -- hurt: where they fell, where they will sit
}
export type World = {
	now: number,
	states: { [number]: PedRules.State },
	danger: (at: Vector3, within: number) -> Vector3?, -- the closest thing to be afraid of
	covers: (at: Vector3, radius: number) -> { PedPaths.Cover },
	hiding: (key: string) -> number, -- how many hide there already
	resting: (id: number, pos: Vector3) -> boolean, -- does somebody else who is hurt sit too close to it?
	rng: Random,
}

function PedMind.trait(id: number, life: number): Trait
	local rng = Random.new(id * 13 + life * 7919 + 5)
	local nerve = rng:NextNumber()
	return {
		nerve = nerve, kind = rng:NextNumber() < 0.45, films = rng:NextNumber() < 0.55, pace = rng:NextNumber(0.88, 1.12),
		react = 0.28 + 0.35 * rng:NextNumber(),
	}
end

local function newMind(id: number, now: number): Mind
	return {
		id = id, goal = "", health = Random.new(id + math.floor(now)):NextNumber(HURT.Health[1], HURT.Health[2]), bones = 0, danger = Vector3.zero,
		calmAt = now, spot = nil, helps = nil, helper = nil, since = now, settled = 0, tries = 0,
	}
end
PedMind.new = newMind

local function plan(st: PedRules.State?, now: number, pos: Vector3, bones: number, shift: number, steps: { PedRules.Step }, stay: boolean): PedRules.State
	return {
		kind = "plan", at = now, pos = pos, shift = if st then st.shift else shift, life = if st then st.life else 0, bones = bones, stay = stay,
		steps = steps, push = Vector3.zAxis, far = 0, drop = 0,
	}
end

local function legs(bones: number): number
	return (if bit32.band(bones, BONES.LeftLeg) ~= 0 then 1 else 0) + (if bit32.band(bones, BONES.RightLeg) ~= 0 then 1 else 0)
end
PedMind.legs = legs

-- What they can be interrupted at: not while they fly, lie or cannot walk.
local BUSY = { hit = true, lie = true, writhe = true, rise = true, crawl = true, limp = true, sit = true, down = true, gone = true, pull = true }

-- Back to what they were doing: up to their own loop, and into it when the clock says so.
local function goHome(id: number, st: PedRules.State, from: Vector3, pace: string)
	local s = PedRules.nearest(id, from)
	if s == nil then -- thrown to another block: they wait there, and somebody else takes their place when nobody looks
		table.insert(st.steps, PedRules.stop("phone", 1, PedRules.yawTo(from, PedPaths.center(from)) + math.pi))
		st.stay = true
		return
	end
	local to = PedRules.place(PedRules.route(id), s, 1)
	table.insert(st.steps, PedRules.go(pace, from, { to }))
	PedRules.resume(id, st, s)
end

-- Fear ------------------------------------------------------------------------------------------------------

-- Something to be afraid of is at `danger`. nil: they go on with what they are doing.
function PedMind.scare(m: Mind, w: World, danger: Vector3, sudden: boolean): PedRules.State?
	local id, now = m.id, w.now
	local st = w.states[id]
	local pos, _, mode = PedRules.where(id, st, now)
	if BUSY[mode] or legs(m.bones) > 0 then
		return nil
	end
	m.danger, m.calmAt = danger, now
	local far = ((pos - danger) * FLAT).Magnitude
	local trait = PedMind.trait(id, if st then st.life else 0)
	local afraid = m.goal == "hide" or m.goal == "far" or m.goal == "cower"
	if afraid and mode ~= "hide" and mode ~= "peek" and mode ~= "look" and mode ~= "cower" then
		return nil -- already running
	end
	if mode == "cower" and far < 30 and now - m.since < 12 then
		return nil
	end
	local toIt = PedRules.yawTo(pos, danger)
	local shift = PedRules.route(id).phase
	m.helps = nil
	if not afraid and far > MIND.Watch[1] and trait.nerve > 0.62 and not sudden then
		if m.goal == "watch" then
			return nil
		end
		m.goal, m.since = "watch", now
		local new = plan(st, now, pos, m.bones, shift, {
			PedRules.stop("look", 0.8 + trait.react * 2, toIt), PedRules.stop(if trait.films then "film" else "look", w.rng:NextNumber(5, 10), toIt),
		}, false)
		goHome(id, new, pos, "hurry")
		return new
	end
	if not afraid and far > MIND.Fear then
		return nil
	end
	local steps: { PedRules.Step } = {}
	if not afraid then
		table.insert(steps, PedRules.stop("startle", trait.react + math.min(far / 200, 0.35), toIt))
	end
	-- too close, and no nerve for it: down on the spot
	if far < 22 and trait.nerve < 0.3 and mode ~= "cower" and m.goal ~= "hide" then
		local side = PedPaths.onto(pos, PedPaths.WALL)
		if ((side - pos) * FLAT).Magnitude < 6 then
			m.goal, m.since, m.spot = "cower", now, nil
			table.insert(steps, PedRules.go("run", pos, { side }, trait.pace))
			table.insert(steps, PedRules.stop("cower", 1, PedRules.yawTo(side, PedPaths.center(side))))
			return plan(st, now, pos, m.bones, shift, steps, true)
		end
	end
	local best, spot, way = -math.huge, nil :: PedPaths.Spot?, nil :: { Vector3 }?
	for _, s in PedPaths.spots(pos, danger, w.covers(pos, MIND.CoverRange)) do
		local gap = ((s.pos - danger) * FLAT).Magnitude
		if gap < MIND.TooClose + 4 then
			continue
		end
		local points, cost = PedPaths.walk(pos, s.pos, danger)
		local own = m.spot ~= nil and m.spot.key == s.key
		local score = s.good * 55 + math.min(gap, 70) * 0.6 - cost * 0.55 - w.hiding(s.key) * 26 + (trait.nerve - 0.5) * 8 + w.rng:NextNumber(0, 14)
			- (if own and mode ~= "peek" then 30 else 0)
		if score > best then
			best, spot, way = score, s, points
		end
	end
	if spot and way and best > -45 then
		m.goal, m.since, m.spot = "hide", now, spot
		table.insert(steps, PedRules.go("run", pos, way, trait.pace))
		table.insert(steps, PedRules.stop("hide", 1, PedRules.yawTo(spot.pos, if spot.cover then spot.cover.at.Position else danger)))
		return plan(st, now, pos, m.bones, shift, steps, true)
	end
	local to = PedPaths.farthest(pos, danger)
	local points = PedPaths.walk(pos, to, danger)
	m.goal, m.since, m.spot = "far", now, nil
	table.insert(steps, PedRules.go("run", pos, points, trait.pace))
	table.insert(steps, PedRules.stop("look", w.rng:NextNumber(3, 6), PedRules.yawTo(to, danger)))
	local new = plan(st, now, pos, m.bones, shift, steps, false)
	goHome(id, new, to, "hurry")
	return new
end

-- A blow ------------------------------------------------------------------------------------------------------

local ORDER = { "Ribs", "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Head" }

-- What `harm` breaks. Head and both legs only with the hard ones.
function PedMind.breaks(harm: number, had: number, rng: Random): number
	local count = if harm < 34 then (if rng:NextNumber() < 0.65 then 1 else 0) elseif harm < 58 then 1 + (if rng:NextNumber() < 0.4 then 1 else 0) else rng:NextInteger(2, 3)
	local bones = had
	for _ = 1, count do
		local pick = ORDER[rng:NextInteger(1, if harm > 45 then 6 else 5)]
		bones = bit32.bor(bones, (BONES :: any)[pick])
	end
	return bones
end

-- Thrown by a blow worth `harm`: `far` and `drop` from PedestrianService.landing.
function PedMind.strike(m: Mind, w: World, push: Vector3, far: number, drop: number, harm: number): PedRules.State?
	local id, now = m.id, w.now
	local st = w.states[id]
	local pos, _, mode = PedRules.where(id, st, now)
	if mode == "down" or mode == "gone" or mode == "hit" then
		return nil
	end
	local new = PedMind.hurtAt(m, w, pos, push, far, drop, harm, st, if st then st.shift else PedRules.route(id).phase)
	return new
end

-- The same for somebody without a loop (the driver of a car): `st` is only their looks and their clock.
function PedMind.hurtAt(m: Mind, w: World, pos: Vector3, push: Vector3, far: number, drop: number, harm: number, st: PedRules.State?, shift: number): PedRules.State
	local rng = w.rng
	harm *= rng:NextNumber(0.75, 1.3)
	m.health -= harm + math.max(drop - 6, 0) * 4
	m.helps, m.spot = nil, nil
	if m.health <= 0 or drop > HURT.DeadlyDrop then
		m.goal, m.since = "dead", w.now
		return {
			kind = "down", at = w.now, pos = pos, shift = if st then st.shift else shift, life = if st then st.life else 0, bones = 0, stay = false, steps = {},
			push = push, far = far, drop = drop,
		}
	end
	m.bones = PedMind.breaks(harm, m.bones, rng)
	m.goal, m.since, m.helper, m.tries = "hurt", w.now, nil, 0
	local air = PedKit.air(drop) + 1.1
	local land = PedRules.standing(pos + push * (PedKit.REACH * far))
	local back = math.atan2(push.X, push.Z)
	local out = bit32.band(m.bones, BONES.Head) ~= 0
	local steps: { PedRules.Step } = {
		{ act = "hit", seconds = air, yaw = back, points = { land } },
		PedRules.stop("lie", if out then rng:NextNumber(6, 11) else rng:NextNumber(1.5, 4), back),
		PedRules.stop("writhe", rng:NextNumber(2.5, 4.5), back),
	}
	local new = plan(st, w.now, pos, m.bones, shift, steps, true)
	new.push, new.far, new.drop = push, far, drop
	local covers = w.covers(land, 40)
	local wall = PedRules.standing(PedPaths.slide(PedPaths.onto(land, PedPaths.WALL), function(at)
		return PedPaths.open(at, covers, 1.6) and not w.resting(id, at)
	end))
	m.land, m.place = land, wall
	local gap = ((wall - land) * FLAT).Magnitude
	local way = { wall }
	if gap > 5 then -- along the open side of the sidewalk, not over whoever sits by the wall
		way = { PedRules.standing(PedPaths.onto(land:Lerp(wall, 0.2), 109.6)), PedRules.standing(PedPaths.onto(land:Lerp(wall, 0.85), 109.6)), wall }
	end
	local broken = legs(m.bones)
	local from = wall - PedPaths.center(wall) -- their back to the building
	local outward = PedRules.yawTo(Vector3.zero, if math.abs(from.X) > math.abs(from.Z) then Vector3.new(from.X, 0, 0) else Vector3.new(0, 0, from.Z))
	if broken == 0 then
		table.insert(steps, PedRules.stop("rise", PedKit.RISE, back))
		table.insert(steps, PedRules.stop("look", rng:NextNumber(1.2, 2.4), back + math.pi))
		if m.id < PedRules.EXTRAS then
			goHome(m.id, new, land, "walk")
		else
			table.insert(steps, PedRules.go("walk", land, { wall }))
			table.insert(steps, PedRules.stop("sit", 1, outward))
		end
	elseif broken == 1 and rng:NextNumber() < 0.55 then
		table.insert(steps, PedRules.stop("rise", PedKit.RISE * 1.3, back))
		table.insert(steps, PedRules.go("limp", land, way))
		table.insert(steps, PedRules.stop("sit", 1, outward))
	elseif broken == 1 or gap < 14 then
		table.insert(steps, PedRules.go("crawl", land, way))
		table.insert(steps, PedRules.stop("sit", 1, outward))
	else
		table.insert(steps, PedRules.stop("lie", 1, back))
	end
	m.settled = w.now + PedRules.seconds(new)
	return new
end

-- Every half a second or so --------------------------------------------------------------------------------------

-- What is next for somebody with a plan. nil: they go on. Second: true when there is nothing left to think about.
function PedMind.think(m: Mind, w: World): (PedRules.State?, boolean)
	local id, now = m.id, w.now
	local st = w.states[id]
	if st == nil or st.kind ~= "plan" then
		return nil, true
	end
	local pos, _, mode = PedRules.where(id, st, now)
	if m.goal == "hurt" and legs(m.bones) > 0 then
		return nil, false
	end
	if PedRules.free(st, now) then
		return nil, m.bones == 0
	end
	local danger = w.danger(pos, MIND.Fear)
	if m.goal == "hide" and (mode == "hide" or mode == "peek" or mode == "sneak") then
		if danger then
			m.calmAt = now
			local far = ((pos - danger) * FLAT).Magnitude
			m.danger = danger
			if far < MIND.TooClose then
				return PedMind.scare(m, w, danger, true), false
			end
			-- it goes around: so do they, on their knees, or they look for another place
			local spot = m.spot
			if spot and mode ~= "sneak" then
				local cover = spot.cover
				if cover then
					local better = PedPaths.behind(cover, danger)
					local gap = if better then ((better - pos) * FLAT).Magnitude else math.huge
					if better == nil or gap > 9 then
						if far < 60 and now - m.since > 2 then
							return PedMind.scare(m, w, danger, true), false
						end
					elseif gap > 2.2 then
						spot.pos = better
						return plan(st, now, pos, m.bones, st.shift, {
							PedRules.go("sneak", pos, { better }), PedRules.stop("hide", 1, PedRules.yawTo(better, cover.at.Position)),
						}, true), false
					end
				elseif far < 60 and now - m.since > 2 and not PedPaths.walled(danger, pos) then
					return PedMind.scare(m, w, danger, true), false
				end
			end
			return nil, false
		end
		local calm = MIND.Calm[1] + (MIND.Calm[2] - MIND.Calm[1]) * (1 - PedMind.trait(id, st.life).nerve)
		if now - m.calmAt > calm then
			return PedMind.leave(m, w, pos), false
		end
	elseif m.goal == "cower" and mode == "cower" then
		local far = if danger then ((pos - danger) * FLAT).Magnitude else math.huge
		if danger and far > 26 then
			m.goal = ""
			return PedMind.scare(m, w, danger, true), false
		elseif danger then
			m.calmAt = now
		elseif now - m.calmAt > MIND.Calm[2] then
			return PedMind.leave(m, w, pos), false
		end
	elseif danger and ((pos - danger) * FLAT).Magnitude < MIND.Close and (mode == "look" or mode == "film" or mode == "help" or mode == "call" or mode == "walk" or mode == "phone" or mode == "stand") then
		if m.goal ~= "hide" then
			m.goal = ""
		end
		return PedMind.scare(m, w, danger, false), false
	end
	return nil, false
end

-- It has been quiet: a look over the cover, up, one more look around, and home.
function PedMind.leave(m: Mind, w: World, pos: Vector3): PedRules.State
	local st = w.states[m.id]
	local yaw = PedRules.yawTo(pos, m.danger)
	m.goal, m.since, m.spot = "home", w.now, nil
	local new = plan(st, w.now, pos, m.bones, st.shift, { PedRules.stop("peek", w.rng:NextNumber(2.5, 4), yaw), PedRules.stop("look", w.rng:NextNumber(1.5, 3), yaw) }, false)
	goHome(m.id, new, pos, "hurry")
	return new
end

-- Goes to whoever is hurt at `at`, kneels beside them, calls for help and leaves.
function PedMind.help(m: Mind, w: World, at: Vector3): PedRules.State?
	local st = w.states[m.id]
	local pos = PedRules.where(m.id, st, w.now)
	local c = PedPaths.center(at)
	local out = at - c
	-- on the street side of them, a little to one side
	local covers = w.covers(at, 14)
	local to = at
	for _, way in { 1, -1 } do
		to = at + (if math.abs(out.X) > math.abs(out.Z) then Vector3.new(math.sign(out.X) * 1.6, 0, 2.3 * way) else Vector3.new(2.3 * way, 0, math.sign(out.Z) * 1.6))
		if PedPaths.open(to, covers, 1) then
			break
		end
	end
	if PedPaths.center(pos) ~= c then
		return nil
	end
	local yaw = PedRules.yawTo(to, at)
	local new = plan(st, w.now, pos, m.bones, PedRules.route(m.id).phase, {
		PedRules.stop("look", 0.9, PedRules.yawTo(pos, at)), PedRules.go("hurry", pos, (PedPaths.walk(pos, to))), PedRules.stop("help", w.rng:NextNumber(14, 24), yaw),
		PedRules.stop("call", w.rng:NextNumber(7, 11), yaw),
	}, false)
	m.goal, m.since = "help", w.now
	goHome(m.id, new, to, "walk")
	return new
end

-- Healed: gets up and goes on with their day.
function PedMind.mend(m: Mind, w: World): PedRules.State?
	local st = w.states[m.id]
	local pos, dir, mode = PedRules.where(m.id, st, w.now)
	if mode == "hit" or mode == "down" or mode == "gone" then
		return nil
	end
	m.bones, m.health, m.goal, m.since, m.helper = 0, HURT.Health[2], "home", w.now, nil
	local yaw = math.atan2(-dir.X, -dir.Z)
	local lying = mode == "lie" or mode == "writhe" or mode == "sit" or mode == "crawl"
	local new = plan(st, w.now, pos, 0, PedRules.route(m.id).phase, {
		PedRules.stop(if lying then "rise" else "look", PedKit.RISE, yaw), PedRules.stop("look", 1.5, yaw),
	}, false)
	goHome(m.id, new, pos, "walk")
	return new
end

return PedMind

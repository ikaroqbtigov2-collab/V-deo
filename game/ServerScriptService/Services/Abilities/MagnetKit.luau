--!strict
-- The magnetism hero's abilities, server side.
--   metalThrow  pulls the nearest car to the hand while the key is held and throws it at the aim
--   metalBall   gathers cars and scrap over the head into a ball that grows while held, then hurls it
--   metalRide   a car slides under the feet: free flight standing on it; the key again throws the car
--   skyfall     tears up to two buildings off the ground and drops them on the marked place
-- With no car within reach every move still works with scrap, which only clients draw.
-- Cars are real physics cars owned by the server: held, they chase their place by velocity.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Combat = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Combat")
local CombatConfig = require(Combat:WaitForChild("CombatConfig"))
local VehicleKit = require(Combat.Parent:WaitForChild("City"):WaitForChild("VehicleKit"))
local Projectiles = require(script.Parent:WaitForChild("Projectiles"))

local MagnetKit = {}

local METAL = CombatConfig.Metal
local FEET = 3 -- from the root down
local MOUNT_AT = 7 -- studs: a car this close to the feet snaps under them
local LOW_ROOF = 4.2 -- studs from the middle of the chassis to the roof
local MOUNT_BY = 0.7 -- seconds: or after this long, wherever it is
local BALL_CARS = 2
local AIM_REACH = 260

local rng = Random.new()

type Ball = { shot: number, cars: { Model } }
local balls: { Ball } = {}

local function limit(v: Vector3, max: number): Vector3
	return if v.Magnitude > max then v.Unit * max else v
end

-- Moves a held car towards `goal`; `drift` is the goal's own speed.
local function chase(car: Model, goal: Vector3, drift: Vector3, dt: number)
	local chassis = car.PrimaryPart
	if chassis then
		chassis.AssemblyLinearVelocity = drift + limit((goal - chassis.Position) * METAL.pull, METAL.maxPull) + Vector3.new(0, Workspace.Gravity * dt, 0)
		chassis.AssemblyAngularVelocity = Vector3.new(0.5, 1.3, 0.35)
	end
end

local function present(car: Model?): boolean
	return car ~= nil and car.Parent ~= nil and car.PrimaryPart ~= nil
end

-- Where the player is really aiming: the first solid thing under the aim, or an enemy close to the line.
local function aimPoint(ctx: any, c: any): Vector3
	local origin = c.root.Position + Vector3.new(0, 1.5, 0)
	local best, bestDot = nil, METAL.aimAssist
	for _, v in ctx.all() do
		if ctx.canDamage(c, v) then
			local to = v.root.Position - origin
			if to.Magnitude > 1 and to.Magnitude < AIM_REACH then
				local dot = to.Unit:Dot(c.aim)
				if dot > bestDot then
					best, bestDot = v, dot
				end
			end
		end
	end
	if best then
		return best.root.Position
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { c.character, ctx.effects() }
	local hit = Workspace:Raycast(origin, c.aim * AIM_REACH, params)
	return if hit then hit.Position else origin + c.aim * AIM_REACH
end

-- Velocity from `from` to `to` at about `speed`, aimed a little high for the fall on the way.
local function lob(from: Vector3, to: Vector3, speed: number, gravity: number): Vector3
	local offset = to - from
	if offset.Magnitude < 1 then
		return Vector3.new(0, -speed, 0)
	end
	local seconds = offset.Magnitude / speed
	return offset.Unit * speed + Vector3.new(0, 0.5 * gravity * seconds, 0)
end

local function throwCar(ctx: any, c: any, car: Model, speed: number)
	local chassis = car.PrimaryPart
	if chassis then
		ctx.letCar(c, car, lob(chassis.Position, aimPoint(ctx, c), speed, Workspace.Gravity), true)
	end
end

-- A fan of scrap when there was no car to throw.
local function throwScraps(ctx: any, c: any, spec: any)
	local from = c.root.Position + Vector3.new(0, 3.5, 0)
	local to = aimPoint(ctx, c)
	for i = 1, spec.scraps do
		local side = (i - (spec.scraps + 1) / 2) * 1.8
		local start = from + c.root.CFrame.RightVector * side + Vector3.new(0, rng:NextNumber(-0.6, 0.9), 0)
		local velocity = lob(start, to + Vector3.new(rng:NextNumber(-2, 2), rng:NextNumber(-1, 1), rng:NextNumber(-2, 2)), spec.scrapSpeed, 30)
		Projectiles.fire(ctx, {
			owner = c, style = "scrap", from = start, velocity = velocity, gravity = 30, size = 1.8, range = 200,
			onEnd = function(pos: Vector3, victim: any?)
				if victim then
					ctx.hit(c, victim, {
						amount = spec.scrapDamage, stun = 0.4, knock = velocity.Unit * spec.knock + Vector3.new(0, spec.lift, 0),
						guardCost = 1, source = spec.id,
					})
				elseif ctx.inMatch() then
					ctx.hooks.impact(pos, 3, 30, c.player)
				end
			end,
		})
	end
end

local function metalThrow(ctx: any, c: any, spec: any)
	local car = ctx.takeCar(c, spec.grab) :: Model?
	ctx.open(c, {
		kind = "Hold", slot = spec.slot, spec = spec, minTime = spec.minTime, maxTime = spec.maxTime,
		step = function(dt: number)
			if car and present(car) then
				local cf = c.root.CFrame
				local goal = cf.Position + cf.RightVector * METAL.holdSide + Vector3.new(0, METAL.holdUp, 0) + cf.LookVector * METAL.holdAhead
				chase(car, goal, c.root.AssemblyLinearVelocity, dt)
			end
		end,
		stop = function(reason: string)
			ctx.cooldown(c, spec.slot, spec.cooldown)
			if reason == "done" then
				ctx.fx("Pose", { who = c.character, pose = "Hurl", contact = 0.1 })
				if car and present(car) then
					throwCar(ctx, c, car, spec.speed)
				else
					throwScraps(ctx, c, spec)
				end
			elseif car and present(car) then
				ctx.letCar(c, car, nil, false)
			end
		end,
	})
	ctx.fx("Metal", { who = c.character, kind = "Hold", cars = { car } })
end

local function metalBall(ctx: any, c: any, spec: any)
	local cars: { Model } = {}
	local nextCar = 0
	local charge = 0
	local function radius(): number
		return spec.radiusMin + (spec.radiusMax - spec.radiusMin) * charge
	end
	local function center(): Vector3
		return c.root.Position + Vector3.new(0, 4.5 + radius(), 0)
	end
	ctx.open(c, {
		kind = "Ball", slot = spec.slot, spec = spec, minTime = spec.minTime, maxTime = spec.maxTime,
		step = function(dt: number, t: number)
			charge = math.clamp(t / spec.maxTime, 0, 1)
			if #cars < BALL_CARS and t >= nextCar then
				nextCar = t + 0.45
				local car = ctx.takeCar(c, spec.grab) :: Model?
				if car then
					table.insert(cars, car)
					ctx.fx("Metal", { who = c.character, kind = "Ball", cars = { car } })
				end
			end
			for i, car in cars do
				if present(car) then
					local angle = t * 2.2 + i * math.pi
					chase(car, center() + Vector3.new(math.cos(angle), math.sin(angle * 0.7) * 0.6, math.sin(angle)) * radius() * 0.5, c.root.AssemblyLinearVelocity, dt)
				end
			end
		end,
		stop = function(reason: string)
			ctx.cooldown(c, spec.slot, spec.cooldown)
			if reason ~= "done" then
				for _, car in cars do
					ctx.letCar(c, car, nil, false)
				end
				return
			end
			ctx.fx("Pose", { who = c.character, pose = "HurlBig", contact = 0.12 })
			local size = radius()
			local from = center()
			local damage = spec.damage + (spec.damageMax - spec.damage) * charge
			local ball: Ball = { shot = 0, cars = cars }
			ball.shot = Projectiles.fire(ctx, {
				owner = c, style = "ball", from = from, velocity = lob(from, aimPoint(ctx, c), spec.speed, spec.gravity), gravity = spec.gravity,
				size = size * 2, range = spec.range,
				onEnd = function(pos: Vector3)
					ctx.area(c, {
						id = spec.id, damage = damage, stun = spec.stun, knock = spec.knock, lift = spec.lift, destroy = spec.carvePower,
					}, pos, size + spec.blast)
					for _, car in cars do -- the ball bursts and its cars fly out
						local out = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(0.6, 1.2), rng:NextNumber(-1, 1)).Unit
						ctx.letCar(c, car, out * rng:NextNumber(35, 60), false)
					end
				end,
			})
			table.insert(balls, ball)
		end,
	})
end

-- How high the car's roof is over its chassis centre (the sign of a taxi does not count).
local function roofHeight(car: Model, chassis: BasePart): number
	local top = chassis.Size.Y / 2
	for _, p in car:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= "TaxiSign" then
			top = math.max(top, chassis.CFrame:PointToObjectSpace(p.Position).Y + p.Size.Y / 2)
		end
	end
	return top
end

local function metalRide(ctx: any, c: any, spec: any)
	local car = ctx.takeCar(c, spec.grab, VehicleKit.voxel) :: Model? -- a car or a taxi if there is one: those carry a passenger
	local weld: Weld? = nil
	local mounted = false
	local throwOnEnd = false
	local function mount()
		mounted = true
		local chassis = if car and present(car) then car.PrimaryPart else nil
		if car and chassis then
			local w = Instance.new("Weld")
			w.Name = "RideWeld"
			w.Part0 = c.root
			w.Part1 = chassis
			local roof = roofHeight(car, chassis)
			w.C0 = CFrame.new(0, -FEET - roof, 0)
			chassis.AssemblyAngularVelocity = Vector3.zero
			pcall(function()
				(chassis :: any):SetNetworkOwnershipAuto() -- it moves with its rider
			end)
			w.Parent = chassis
			weld = w
			if c.channel and roof < LOW_ROOF then
				c.channel.car = car -- a car, not a van: a hand reaches the street from its roof (LiftService)
				c.character:SetAttribute("RideCar", true)
			end
			local _, size = car:GetBoundingBox()
			c.character:SetAttribute("RideClear", FEET + math.max(size.Y, roof) + 0.25)
		end
		c.character:SetAttribute("CanFly", true)
		ctx.setFlying(c, true)
		ctx.fx("Mount", { who = c.character, car = car })
	end
	ctx.open(c, {
		kind = "Ride", slot = spec.slot, spec = spec, maxTime = spec.maxTime, free = true,
		step = function(dt: number, t: number)
			if mounted then
				if car and not present(car) then
					ctx.close(c, "lost")
				end
				return
			end
			if car and present(car) then
				local feet = c.root.Position - Vector3.new(0, FEET + 2, 0)
				chase(car, feet, c.root.AssemblyLinearVelocity, dt)
				if ((car.PrimaryPart :: BasePart).Position - feet).Magnitude < MOUNT_AT or t > MOUNT_BY then
					mount()
				end
			elseif t > 0.25 then
				mount()
			end
		end,
		recast = function()
			if mounted then
				throwOnEnd = true
				ctx.close(c, "done")
			end
		end,
		stop = function()
			ctx.cooldown(c, spec.slot, spec.cooldown)
			if ctx.hooks.endLift then
				ctx.hooks.endLift(c, if throwOnEnd then "throw" else "lost") -- whoever rides along is off before the car goes
			end
			c.character:SetAttribute("RideCar", nil)
			c.character:SetAttribute("RideClear", nil)
			c.character:SetAttribute("CanFly", false)
			ctx.setFlying(c, false)
			if weld then
				weld:Destroy()
			end
			if throwOnEnd then
				ctx.fx("Pose", { who = c.character, pose = "Hurl", contact = 0.1 })
			end
			if car and present(car) then
				if throwOnEnd then
					throwCar(ctx, c, car, spec.launchSpeed)
				else
					ctx.letCar(c, car, c.root.AssemblyLinearVelocity * 0.5, false)
				end
			end
		end,
	})
	ctx.fx("Metal", { who = c.character, kind = "Ride", cars = { car } })
end

-- The place on the ground the aim marks.
local function groundTarget(ctx: any, c: any, range: number): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { ctx.effects() }
	for _, v in ctx.all() do
		table.insert(ignore, v.character)
	end
	params.FilterDescendantsInstances = ignore
	local origin = c.root.Position + Vector3.new(0, 1.5, 0)
	local hit = Workspace:Raycast(origin, c.aim * range, params)
	local over = if hit then hit.Position - c.aim * 2 else origin + c.aim * range
	local down = Workspace:Raycast(over + Vector3.new(0, 2, 0), Vector3.new(0, -600, 0), params)
	return if down then down.Position else Vector3.new(over.X, c.root.Position.Y - FEET, over.Z)
end

local function skyfall(ctx: any, c: any, spec: any)
	local target = groundTarget(ctx, c, spec.range)
	local picked: { any } = if ctx.inMatch() and ctx.hooks.pickBuildings then ctx.hooks.pickBuildings(c.root.Position, spec.grab, spec.buildings) else {}
	local count = math.max(#picked, 1)
	ctx.fx("Skyfall", {
		who = c.character, target = target, radius = spec.radius, rise = spec.rise, impactAt = spec.impactAt, gap = spec.gap,
		buildings = picked, scrap = #picked == 0,
	})
	local torn = false
	ctx.open(c, {
		kind = "Skyfall", slot = spec.slot, spec = spec, maxTime = spec.impactAt,
		step = function(_, t: number)
			if torn or t < spec.rise then
				return
			end
			torn = true -- from here on they fall whatever happens to the caster
			for i = 1, count do
				local flight = spec.impactAt - spec.rise + (i - 1) * spec.gap
				local colors: { Color3 } = {}
				local b = picked[i]
				if b then
					colors = ctx.hooks.uproot(b.model, target, flight, c.player) or colors
				end
				task.delay(flight, function()
					ctx.area(c, {
						id = spec.id, damage = spec.damage / (if i == 1 then 1 else 2), stun = spec.stun, knock = spec.knock, lift = spec.lift,
						destroy = spec.carvePower,
					}, target, spec.radius)
					ctx.fx("SkyfallHit", { pos = target, radius = spec.radius, last = i == count })
					if #colors > 0 and ctx.inMatch() then
						ctx.hooks.heap(target, spec.radius, colors)
					end
				end)
			end
		end,
	})
end

MagnetKit.run = {
	metalThrow = metalThrow,
	metalBall = metalBall,
	metalRide = metalRide,
	skyfall = skyfall,
} :: { [string]: (ctx: any, c: any, spec: any, aim: Vector3) -> () }

-- Cars inside a thrown ball travel with it.
function MagnetKit.step(_ctx: any, dt: number)
	for i = #balls, 1, -1 do
		local pos, vel = Projectiles.where(balls[i].shot)
		if pos == nil or vel == nil then
			table.remove(balls, i)
			continue
		end
		for j, car in balls[i].cars do
			if present(car) then
				chase(car, pos + Vector3.new(if j == 1 then 1.5 else -1.5, if j == 1 then 1 else -1, 0), vel, dt)
			end
		end
	end
end

return MagnetKit

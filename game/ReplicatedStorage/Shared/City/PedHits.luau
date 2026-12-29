--!strict
-- Where a variant's attack strikes people. Pure: reads the CombatFx events the server sends and answers with zones;
-- PedestrianService tests the pedestrians and the civilians against them. Only variants.

local Combat = script.Parent.Parent:WaitForChild("Combat")
local AbilityKit = require(Combat:WaitForChild("AbilityKit"))
local CombatConfig = require(Combat:WaitForChild("CombatConfig"))

local PedHits = {}

-- after: seconds from the event; seconds: how long it lasts; at = a fixed place, or offset = from the attacker's root;
-- car: it follows that car; harm: out of the 80 to 125 a person has (CityConfig.Pedestrians.Hurt.Health).
export type Zone = { after: number, seconds: number, radius: number, at: Vector3?, offset: Vector3?, car: Model?, burst: boolean, harm: number }

local VARIANT: { [string]: number } = { Punch = 3, Slam = 9, Wreck = 9, Burst = 8, Launch = 4 } -- VariantKit's blows, studs at size 1
local BODY = 1.6 -- half a person, added to every reach

local function flat(v: any): Vector3
	local f = if typeof(v) == "Vector3" then Vector3.new(v.X, 0, v.Z) else Vector3.zero
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
end

function PedHits.zone(kind: string, p: any): Zone?
	if type(p) ~= "table" then
		return nil
	end
	if kind == "Swing" then
		local reach = CombatConfig.M1.range
		return { after = 0.07, seconds = 0.08, radius = reach / 2 + BODY, offset = Vector3.new(0, 0, -reach / 2 - 0.5), burst = false, harm = 42 }
	elseif kind == "Impact" and typeof(p.pos) == "Vector3" then
		return { after = 0, seconds = 0, radius = math.max(tonumber(p.size) or 0, 2) + BODY, at = p.pos, burst = true, harm = 55 }
	elseif kind == "VariantFx" and typeof(p.pos) == "Vector3" and VARIANT[p.name] then
		return { after = 0, seconds = 0, radius = VARIANT[p.name] * (tonumber(p.scale) or 1) + BODY, at = p.pos, burst = true, harm = if p.name == "Punch" then 48 else 78 }
	elseif kind == "CarThrow" and typeof(p.car) == "Instance" then
		return { after = 0, seconds = 2, radius = 7, car = p.car, burst = false, harm = 100 }
	elseif kind == "Ability" and type(p.id) == "string" then
		local wait = tonumber(p.windup) or 0
		local radius = tonumber(p.radius) or 0
		if p.echo and typeof(p.pos) == "Vector3" then -- the ground hit at the end of a dash
			return { after = 0, seconds = 0, radius = radius + BODY, at = p.pos, burst = true, harm = 78 }
		elseif p.kind == "area" then
			local spec = AbilityKit.get({ id = p.id, kind = p.kind }, if type(p.slot) == "string" then p.slot else "Q")
			local lasts = ((spec.hits or 1) - 1) * (spec.interval or 0.2)
			return { after = wait, seconds = lasts, radius = radius + BODY, offset = Vector3.new(0, 0, -(spec.offset or 0)), burst = true, harm = 74 }
		elseif p.kind == "dash" then
			return { after = wait, seconds = tonumber(p.duration) or 0.3, radius = 4.5 + BODY, offset = Vector3.zero, burst = false, harm = 62 }
		elseif p.kind == "pull" then
			return { after = wait, seconds = 0.1, radius = 5 + BODY, offset = Vector3.new(0, 0, -5), burst = false, harm = 40 }
		end
	end
	return nil
end

-- Just moving fast is enough: flying low through a crowd, or driving over it. Studs around the root, 0 = harmless.
function PedHits.ram(velocity: Vector3, flying: boolean, driving: boolean, wide: boolean?): number
	local speed = velocity.Magnitude
	if driving then
		return if speed > 18 then (if wide then 6 else 5.4) else 0
	end
	return if flying and speed > 55 then 3.4 else 0
end

-- What being run over (or flown into) at this speed does.
function PedHits.ramHarm(speed: number, wide: boolean?): number
	return math.clamp(speed * 1.15, 24, 130) * (if wide then 1.35 else 1)
end

-- The way someone at `pos` is thrown.
function PedHits.push(pos: Vector3, from: Vector3, look: Vector3, burst: boolean): Vector3
	local away = pos - from
	if burst and Vector3.new(away.X, 0, away.Z).Magnitude > 0.5 then
		return flat(away)
	end
	return flat(look)
end

return PedHits

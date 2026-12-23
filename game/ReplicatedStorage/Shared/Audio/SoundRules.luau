--!strict
-- What should be heard, as pure functions (no Instances; SoundSpec tests them). SoundController asks them.

local SoundRules = {}

SoundRules.LAST_MINUTE = 60
local STRIDE_WALK, STRIDE_RUN = 5.4, 7.6 -- studs between two steps
local GEARS = 4

-- The music for a moment. nil = silence (the end of a match belongs to the result).
function SoundRules.music(phase: any, inCity: boolean, left: number?): string?
	if phase == "Result" then
		return nil
	elseif phase == "Match" and inCity then
		return if left and left <= SoundRules.LAST_MINUTE then "LastMinuteMusic" else "FightMusic"
	end
	return "LobbyMusic"
end

function SoundRules.stride(speed: number): number
	return STRIDE_WALK + (STRIDE_RUN - STRIDE_WALK) * math.clamp((speed - 16) / 12, 0, 1)
end

-- Playback speed and volume (0..1) of an engine: it climbs through gears instead of one endless slide.
function SoundRules.engine(speed: number, top: number): (number, number)
	local share = math.clamp(math.abs(speed) / math.max(top, 1), 0, 1)
	local at = share * GEARS
	local gear = math.min(math.floor(at), GEARS - 1)
	local inGear = at - gear
	return 0.85 + gear * 0.13 + inGear * 0.5, 0.55 + 0.45 * share
end

-- Wind around a body: silent when slow, full at the speed of an Impulso.
function SoundRules.wind(speed: number): (number, number)
	local share = math.clamp((speed - 26) / 150, 0, 1)
	return 0.85 + share * 0.7, share ^ 0.8
end

-- How much of the street reaches an ear this high.
function SoundRules.height(y: number): number
	return math.clamp(1 - (y - 30) / 320, 0.12, 1)
end

-- One batch of broken pieces -> the few sounds it is worth: { name = nearest place }.
function SoundRules.breaks(list: any, ear: Vector3): { [string]: Vector3 }
	local out: { [string]: Vector3 } = {}
	local best: { [string]: number } = {}
	local volume = 0
	if type(list) ~= "table" then
		return out
	end
	for _, item in list do
		if type(item) ~= "table" or typeof(item.p) ~= "Vector3" or typeof(item.s) ~= "Vector3" then
			continue
		end
		local name = if item.k == "Glass" then "Glass" elseif item.k == "StreetProp" then "Prop" else "Wall"
		if name == "Wall" then
			volume += item.s.X * item.s.Y * item.s.Z
		end
		local far = (item.p - ear).Magnitude
		if best[name] == nil or far < best[name] then
			best[name], out[name] = far, item.p
		end
	end
	if out.Wall and volume > 420 then
		out.WallBig, out.Wall = out.Wall, nil
	end
	return out
end

-- True once, in the step where a clock goes past `at`.
function SoundRules.passed(before: number, t: number, at: number): boolean
	return before < at and t >= at and t - before < 1
end

return SoundRules

--!strict
-- "Guerra bot" (the test menu's live camera): which fight between bots is worth watching now. Pure; tested.
-- WarCamService asks a few times a second; how a fight is filmed is the client's business (Combat/WarShots).

local WarRules = {}

WarRules.HOLD = 7 -- a fight stays on the screen at least this long (unless somebody falls)
WarRules.BORED = 24 -- after this long another one is preferred
WarRules.SIDE = 3 -- how many bots a side gets when it has none

export type Fight = {
	key: string, -- the same two are the same fight, whoever goes for whom
	dist: number, -- between the two
	quiet: number, -- seconds since either of them hit, was hit or used an ability
	speed: number, -- the faster one's
	health: number, -- the weaker one's, 0..1
	power: boolean, -- somebody holds a beam, a car...
}

function WarRules.key(a: string, b: string): string
	return if a < b then `{a}|{b}` else `{b}|{a}`
end

-- How good a fight looks. Blows and beams close together first; a chase is better than two who are looking for each other.
function WarRules.score(f: Fight): number
	return 100
		- math.min(f.dist, 300) * 0.45
		+ 70 * math.clamp(1 - f.quiet / 6, 0, 1)
		+ math.min(f.speed, 160) * 0.22
		+ (1 - math.clamp(f.health, 0, 1)) * 25
		+ (if f.power then 35 else 0)
end

-- The index of the fight to show, or nil with none. `current`: what is on now, for `held` seconds. `another`: whoever
-- watches asked for a different one.
function WarRules.pick(list: { Fight }, current: string?, held: number, another: boolean?): number?
	local best, bestScore = nil :: number?, -math.huge
	local now: number? = nil
	for i, f in list do
		local score = WarRules.score(f)
		if f.key == current then
			now = i
			score += if held > WarRules.BORED then -60 else 40 -- no jumping between two that are as good
		end
		if score > bestScore then
			best, bestScore = i, score
		end
	end
	if now == nil or (not another and held >= WarRules.HOLD) then
		return best
	elseif not another or #list == 1 then
		return now
	end
	-- the best of the others
	best, bestScore = nil, -math.huge
	for i, f in list do
		if i ~= now and WarRules.score(f) > bestScore then
			best, bestScore = i, WarRules.score(f)
		end
	end
	return best
end

-- How many bots to add to each side so that there is a war: none if both have somebody, else as many as the other side
-- has, or SIDE each. Returns (heroes, variants).
function WarRules.reinforce(heroes: number, variants: number): (number, number)
	if heroes > 0 and variants > 0 then
		return 0, 0
	elseif heroes == 0 and variants == 0 then
		return WarRules.SIDE, WarRules.SIDE
	end
	return if heroes == 0 then math.min(variants, WarRules.SIDE) else 0, if variants == 0 then math.min(heroes, WarRules.SIDE) else 0
end

return WarRules

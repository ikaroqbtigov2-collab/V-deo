--!strict
-- Pure profile schema: defaults, version migration and settings validation.

local ProfileSchema = {}

ProfileSchema.CURRENT_VERSION = 1

type SettingSpec = { kind: "number", min: number, max: number } | { kind: "boolean" } | { kind: "enum", values: { string } }

ProfileSchema.SETTINGS = {
	musicVolume = { kind = "number", min = 0, max = 1 },
	sfxVolume = { kind = "number", min = 0, max = 1 },
	quality = { kind = "enum", values = { "Auto", "Low", "High" } },
	cameraShake = { kind = "number", min = 0, max = 1 },
	sensitivity = { kind = "number", min = 0.2, max = 3 },
	reduceFlashes = { kind = "boolean" },
	touchControls = { kind = "enum", values = { "Auto", "On", "Off" } },
	carDetail = { kind = "enum", values = { "Auto", "Low", "Medium", "High" } }, -- DriveConfig.Look
	carDistance = { kind = "number", min = 20, max = 160 },
} :: { [string]: SettingSpec }

local function defaultSettings()
	return {
		musicVolume = 0.6,
		sfxVolume = 0.8,
		quality = "Auto",
		cameraShake = 1,
		sensitivity = 1,
		reduceFlashes = false,
		touchControls = "Auto",
		carDetail = "Auto",
		carDistance = 60,
	}
end

local function defaultStats()
	return {
		matches = 0,
		wins = 0,
		eliminations = 0,
		assists = 0,
		timesVariant = 0,
		lastWasVariant = false,
		creditsEarned = 0,
	}
end

function ProfileSchema.default(freeHeroIds: { string }, startingCredits: number): { [string]: any }
	local owned = {}
	for _, id in freeHeroIds do
		owned[id] = true
	end
	return {
		version = ProfileSchema.CURRENT_VERSION,
		credits = startingCredits,
		ownedHeroes = owned,
		ownedSkins = {},
		equippedHero = freeHeroIds[1] or "",
		equippedSkins = {},
		stats = defaultStats(),
		settings = defaultSettings(),
		tutorialDone = false,
	}
end

-- Fills missing keys with defaults, keeps known values whose type matches the default.
local function mergeDefaults(value: any, default: any): any
	if type(default) ~= "table" then
		if type(value) == type(default) then
			return value
		end
		return default
	end
	if type(value) ~= "table" then
		return table.clone(default)
	end
	local out = {}
	for k, v in value do
		out[k] = v
	end
	for k, dv in default do
		out[k] = mergeDefaults(value[k], dv)
	end
	return out
end

-- Migrations from version N to N+1 go here: MIGRATIONS[1] upgrades a v1 profile to v2, etc.
local MIGRATIONS: { [number]: (any) -> any } = {}

-- Accepts nil (new player), an older version or a damaged table. Always returns a valid profile.
function ProfileSchema.migrate(raw: any, freeHeroIds: { string }, startingCredits: number): { [string]: any }
	local base = ProfileSchema.default(freeHeroIds, startingCredits)
	if type(raw) ~= "table" then
		return base
	end
	local data = raw
	local version = if type(data.version) == "number" then data.version else 0
	while version < ProfileSchema.CURRENT_VERSION do
		local step = MIGRATIONS[version]
		if step then
			data = step(data)
		end
		version += 1
	end
	local profile = mergeDefaults(data, base)
	profile.version = ProfileSchema.CURRENT_VERSION
	if type(profile.credits) ~= "number" or profile.credits ~= profile.credits or profile.credits < 0 then
		profile.credits = 0
	end
	profile.credits = math.floor(profile.credits)
	for _, id in freeHeroIds do
		profile.ownedHeroes[id] = true
	end
	if not profile.ownedHeroes[profile.equippedHero] then
		profile.equippedHero = freeHeroIds[1] or ""
	end
	return profile
end

-- Returns (ok, cleanValue).
function ProfileSchema.validateSetting(key: any, value: any): (boolean, any)
	if type(key) ~= "string" then
		return false, nil
	end
	local spec = ProfileSchema.SETTINGS[key]
	if spec == nil then
		return false, nil
	end
	if spec.kind == "number" then
		if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
			return false, nil
		end
		return true, math.clamp(value, spec.min, spec.max)
	elseif spec.kind == "boolean" then
		if type(value) ~= "boolean" then
			return false, nil
		end
		return true, value
	else
		if type(value) ~= "string" or #value > 16 then
			return false, nil
		end
		for _, allowed in spec.values do
			if allowed == value then
				return true, value
			end
		end
		return false, nil
	end
end

return ProfileSchema

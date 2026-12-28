--!strict
-- Pure profile schema: defaults, version migration and settings validation.

local ProfileSchema = {}

ProfileSchema.CURRENT_VERSION = 1
ProfileSchema.WHEEL_SLOTS = 8 -- EmoteData.SLOTS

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
	carDistance = { kind = "number", min = 20, max = 160 }, -- how far cars and street furniture keep the full model
	-- "Gráficos avançados" (GraphicsConfig)
	capeQuality = { kind = "enum", values = { "Simple", "Normal", "Detailed" } },
	drawDistance = { kind = "number", min = 100, max = 700 },
	shadows = { kind = "boolean" },
	particles = { kind = "enum", values = { "Low", "Medium", "High" } },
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
		capeQuality = "Normal",
		drawDistance = 700,
		shadows = true,
		particles = "High",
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

-- The free emotes start in the wheel.
local function defaultWheel(freeEmoteIds: { string }): { string }
	local out = table.create(ProfileSchema.WHEEL_SLOTS, "")
	for i = 1, ProfileSchema.WHEEL_SLOTS do
		out[i] = freeEmoteIds[i] or ""
	end
	return out
end

function ProfileSchema.default(freeHeroIds: { string }, startingCredits: number, freeEmoteIds: { string }?): { [string]: any }
	local owned = {}
	for _, id in freeHeroIds do
		owned[id] = true
	end
	local emotes = {}
	for _, id in freeEmoteIds or {} do
		emotes[id] = true
	end
	return {
		version = ProfileSchema.CURRENT_VERSION,
		credits = startingCredits,
		ownedHeroes = owned,
		ownedSkins = {},
		equippedHero = freeHeroIds[1] or "",
		equippedSkins = {},
		ownedEmotes = emotes,
		emoteWheel = defaultWheel(freeEmoteIds or {}),
		stats = defaultStats(),
		settings = defaultSettings(),
		tutorialDone = false,
		purchaseIds = {}, -- Robux receipts already paid out (RobuxService)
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
function ProfileSchema.migrate(raw: any, freeHeroIds: { string }, startingCredits: number, freeEmoteIds: { string }?): { [string]: any }
	local base = ProfileSchema.default(freeHeroIds, startingCredits, freeEmoteIds)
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
	for key in ProfileSchema.SETTINGS do -- a value from before a limit changed comes back inside it
		local ok, clean = ProfileSchema.validateSetting(key, profile.settings[key])
		profile.settings[key] = if ok then clean else base.settings[key]
	end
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
	local fresh = {} -- free emotes that came out after this profile was saved
	local had = if type(data.ownedEmotes) == "table" then data.ownedEmotes else {}
	for _, id in freeEmoteIds or {} do
		if type(data.emoteWheel) == "table" and not had[id] then
			table.insert(fresh, id)
		end
		profile.ownedEmotes[id] = true
	end
	local wheel, seen = table.create(ProfileSchema.WHEEL_SLOTS, ""), {} -- owned emotes, one place each
	for i = 1, ProfileSchema.WHEEL_SLOTS do
		local id = profile.emoteWheel[i]
		if type(id) == "string" and id ~= "" and profile.ownedEmotes[id] == true and not seen[id] then
			seen[id] = true
			wheel[i] = id
		end
	end
	for _, id in fresh do -- they arrive in the first empty place, once
		local free = table.find(wheel, "")
		if free and not seen[id] then
			wheel[free] = id
		end
	end
	profile.emoteWheel = wheel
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

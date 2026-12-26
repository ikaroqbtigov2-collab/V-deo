--!strict
-- The music of an emote, kept in step with its moves. Without a confirmed id in AssetIds there is no
-- sound at all: the emote plays silent. Volume follows the "Música" setting.

local Config = script.Parent.Parent:WaitForChild("Config")
local AssetIds = require(Config:WaitForChild("AssetIds"))
local EmoteData = require(Config:WaitForChild("EmoteData"))

local EmoteSound = {}

local LEVEL = 0.8
local LATE = 0.25 -- seconds out of step before it jumps

local function idOf(def: EmoteData.EmoteDef): string?
	local id = if def.sound then (AssetIds.Sounds :: any)[def.sound] else nil
	return if type(id) == "string" and AssetIds.has(id) then id else nil
end

-- Whether there is music to hear (the shop says so on the card).
function EmoteSound.has(def: EmoteData.EmoteDef): boolean
	return idOf(def) ~= nil
end

function EmoteSound.new(def: EmoteData.EmoteDef, parent: Instance): Sound?
	local id = idOf(def)
	if id == nil then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.Name = "EmoteSound"
	sound.SoundId = id
	sound.Volume = 0
	sound.PlaybackSpeed = def.soundSpeed or 1
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 14
	sound.RollOffMaxDistance = 110
	sound.Parent = parent
	return sound
end

-- Where in the music it is `elapsed` seconds into the emote; nil = silence until the next round.
function EmoteSound.position(def: EmoteData.EmoteDef, elapsed: number): number?
	local t = math.max(elapsed, 0) % def.seconds
	return if t < def.soundSeconds then t * (def.soundSpeed or 1) else nil
end

function EmoteSound.follow(sound: Sound, def: EmoteData.EmoteDef, elapsed: number, volume: number)
	sound.Volume = LEVEL * math.clamp(volume, 0, 1)
	local at = EmoteSound.position(def, elapsed)
	if at == nil then
		if sound.Playing then
			sound:Stop()
		end
		return
	end
	if not sound.IsLoaded then
		return
	end
	if not sound.Playing then
		sound.TimePosition = at
		sound:Play()
		sound.TimePosition = at -- Play may start from the top
	elseif math.abs(sound.TimePosition - at) > LATE then
		sound.TimePosition = at
	end
end

return EmoteSound

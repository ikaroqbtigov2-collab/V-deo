--!strict
-- The pose of an emote at a time: reads EmoteFrames (text keys per joint, see its header) once, then
-- turns straight between the two keys around the frame. Poses are ClipPlayer.Pose, like every other layer.

local ClipPlayer = require(script.Parent.ClipPlayer)
local EmoteFrames = require(script.Parent.EmoteFrames)

local EmotePose = {}

type Track = { at: { number }, cf: { CFrame } }
type Clip = { len: number, tracks: { [string]: Track } }

local FPS = 60
local KEY = 15 -- characters
local ABC = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local value: { [number]: number } = {}
for i = 1, #ABC do
	value[string.byte(ABC, i)] = i - 1
end

local clips: { [string]: Clip } = {}

local function read(source: string, range: number): Track
	local text = string.gsub(source, "%s", "")
	local at: { number }, cf: { CFrame } = {}, {}
	local frame = 0
	for i = 1, #text, KEY do
		local b = { string.byte(text, i, i + KEY - 1) }
		frame += value[b[1]]
		local v = table.create(7, 0)
		for k = 1, 7 do
			v[k] = (value[b[2 * k]] * 64 + value[b[2 * k + 1]] - 2047) / 2047
		end
		table.insert(at, frame)
		table.insert(cf, CFrame.new(v[1] * range, v[2] * range, v[3] * range, v[4], v[5], v[6], v[7]))
	end
	return { at = at, cf = cf }
end

local function load(id: string): Clip?
	local data = (EmoteFrames :: any)[id]
	if data == nil then
		return nil
	end
	local tracks = {}
	for _, part in ClipPlayer.PARTS do
		tracks[part] = read(data[part], data.range)
	end
	local clip = { len = data.len, tracks = tracks }
	clips[id] = clip
	return clip
end

function EmotePose.exists(id: string): boolean
	return (EmoteFrames :: any)[id] ~= nil
end

local function sample(track: Track, f: number): CFrame
	local at = track.at
	local low, high = 1, #at
	while high - low > 1 do
		local mid = (low + high) // 2
		if at[mid] <= f then
			low = mid
		else
			high = mid
		end
	end
	local w = (f - at[low]) / (at[high] - at[low])
	return track.cf[low]:Lerp(track.cf[high], math.clamp(w, 0, 1))
end

-- Seconds since the emote began; it repeats.
function EmotePose.at(id: string, seconds: number): ClipPlayer.Pose
	local clip = clips[id] or load(id)
	assert(clip, `emote clip {id} does not exist`)
	local f = (math.max(seconds, 0) * FPS) % clip.len
	local out: any = {}
	for part, track in clip.tracks do
		out[part] = sample(track, f)
	end
	return out
end

return EmotePose

--!strict
-- Plays the sounds of SoundData on this client: pooled one-shots, and loops that fade.
-- Nothing here decides when; SoundController does (and a few controllers whose own action must be heard at once).
-- The server never plays sound: each client applies its own volume.

local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local SoundData = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("SoundData"))

local SoundKit = {}

type Voice = { sound: Sound, at: Attachment?, untilT: number, full: number, fadeFrom: number? }
export type Loop = {
	name: string,
	sound: Sound,
	at: Attachment?,
	level: number, -- where the volume is, 0..1
	goal: number,
	rate: number, -- level per second
	ended: boolean,
}

local List = SoundData.List
local DEFAULT_VOICES = 2
local CUT_FADE = 0.25
local rng = Random.new()
local mobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local limit = if mobile then SoundData.MaxVoicesPhone else SoundData.MaxVoices

local holder: BasePart? = nil -- carries the places of the 3D sounds
local pool: { [string]: { [number]: { Voice } } } = {} -- name -> id -> voices
local lastAt: { [string]: number } = {}
local lastId: { [string]: number } = {}
local loops: { Loop } = {}
local cutting: { Voice } = {}
local volumes = { music = 0.6, sfx = 0.8 }

local function home(): BasePart
	if holder == nil or holder.Parent == nil then
		local p = Instance.new("Part")
		p.Name = "ClientSounds"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 1
		p.Size = Vector3.one
		p.Position = Vector3.zero
		p.Parent = Workspace
		holder = p
	end
	return holder :: BasePart
end

local function bus(def: SoundData.Def): number
	return if def.music then volumes.music else volumes.sfx
end

local function make(def: SoundData.Def, id: number, name: string): (Sound, Attachment?)
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = `rbxassetid://{id}`
	s.Volume = 0
	s.Looped = def.loop == true
	local at: Attachment? = nil
	if def.far then
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = def.near or 10
		s.RollOffMaxDistance = def.far
		local a = Instance.new("Attachment")
		a.Name = name
		a.Parent = home()
		at = a
		s.Parent = a
	else
		s.Parent = SoundService
	end
	return s, at
end

local function voicesOf(name: string, id: number): { Voice }
	local byId = pool[name]
	if byId == nil then
		byId = {}
		pool[name] = byId
	end
	local voices = byId[id]
	if voices == nil then
		voices = {}
		byId[id] = voices
	end
	return voices
end

local function addVoice(name: string, def: SoundData.Def, id: number): Voice
	local s, at = make(def, id, name)
	local v: Voice = { sound = s, at = at, untilT = 0, full = 0 }
	table.insert(voicesOf(name, id), v)
	return v
end

local function active(now: number): number
	local n = 0
	for _, byId in pool do
		for _, voices in byId do
			for _, v in voices do
				if v.untilT > now then
					n += 1
				end
			end
		end
	end
	return n
end

local function ear(): Vector3
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.Position else Vector3.zero
end
SoundKit.ear = ear

local function draw(name: string, def: SoundData.Def): number
	local n = #def.ids
	local i = rng:NextInteger(1, n)
	if n > 1 and i == lastId[name] then
		i = i % n + 1
	end
	lastId[name] = i
	return def.ids[i]
end

-- Plays a sound once. `where` = its place (needed by 3D sounds). `volume` scales it, `pitch` multiplies it.
-- Too far, too soon after the last one, too many already, or still downloading: nothing plays.
function SoundKit.play(name: string, where: Vector3?, volume: number?, pitch: number?): boolean
	local def = List[name]
	if def == nil or def.loop then
		return false
	end
	local now = os.clock()
	if now - (lastAt[name] or -math.huge) < (def.gap or 0.03) then
		return false
	end
	local loud = def.volume * bus(def) * (volume or 1)
	if loud <= 0.001 or (def.far and (where == nil or (where - ear()).Magnitude > def.far)) then
		return false
	end
	if def.far and active(now) >= limit then
		return false
	end
	local id = draw(name, def)
	local voices = voicesOf(name, id)
	local free: Voice? = nil
	for _, v in voices do
		if v.untilT <= now then
			free = v
			break
		end
	end
	if free == nil then
		if #voices >= (def.voices or DEFAULT_VOICES) then
			return false
		end
		free = addVoice(name, def, id)
	end
	local v = free :: Voice
	local s = v.sound
	if not s.IsLoaded and not def.music then
		return false -- a hit heard a second late is worse than one not heard
	end
	lastAt[name] = now
	if v.at and where then
		v.at.WorldPosition = where
	end
	local range = def.pitch
	local speed = (if range then rng:NextNumber(range[1], range[2]) else 1) * (pitch or 1)
	local length = if s.TimeLength > 0 then (s.TimeLength - (def.from or 0)) / speed else 3
	v.fadeFrom = nil
	if def.cut and def.cut < length then
		length = def.cut
		v.fadeFrom = now + length - CUT_FADE
		if table.find(cutting, v) == nil then
			table.insert(cutting, v)
		end
	end
	v.untilT = now + length
	v.full = loud
	s.Volume = loud
	s.PlaybackSpeed = speed
	s.TimePosition = def.from or 0
	s:Play()
	if def.from then
		s.TimePosition = def.from -- Play may start from the top
	end
	if def.with then
		SoundKit.play(def.with, where, volume, pitch)
	end
	return true
end

-- A sound that stays. It starts silent: fade it in with SoundKit.fade. `pick` chooses among several ids.
function SoundKit.loop(name: string, pick: number?): Loop
	local def = List[name]
	assert(def and def.loop, `not a loop: {name}`)
	local s, at = make(def, def.ids[((pick or 1) - 1) % #def.ids + 1], name)
	local l: Loop = { name = name, sound = s, at = at, level = 0, goal = 0, rate = 2, ended = false }
	table.insert(loops, l)
	return l
end

-- Where a loop's volume (0..1) goes, and in how many seconds a full fade takes.
function SoundKit.fade(l: Loop, goal: number, seconds: number?)
	l.goal = math.clamp(goal, 0, 1)
	l.rate = 1 / math.max(seconds or 0.4, 0.02)
end

function SoundKit.place(l: Loop, where: Vector3)
	if l.at then
		l.at.WorldPosition = where
	end
end

-- Fades out and goes away.
function SoundKit.finish(l: Loop, seconds: number?)
	SoundKit.fade(l, 0, seconds)
	l.ended = true
end

local function discard(l: Loop)
	l.sound:Destroy()
	if l.at then
		l.at:Destroy()
	end
end

function SoundKit.step(dt: number)
	for i = #loops, 1, -1 do
		local l = loops[i]
		local def = List[l.name]
		local d = l.goal - l.level
		l.level += math.clamp(d, -l.rate * dt, l.rate * dt)
		local loud = l.level * def.volume * bus(def)
		if loud > 0.001 then
			l.sound.Volume = loud
			if not l.sound.Playing then
				l.sound:Play()
			end
		elseif l.ended then
			discard(l)
			loops[i] = loops[#loops]
			loops[#loops] = nil
		elseif l.sound.Playing then
			l.sound:Stop()
		end
	end
	if #cutting > 0 then
		local now = os.clock()
		for i = #cutting, 1, -1 do
			local v = cutting[i]
			local from = v.fadeFrom
			if from == nil or now >= v.untilT then
				if from then
					v.sound:Stop()
				end
				cutting[i] = cutting[#cutting]
				cutting[#cutting] = nil
			elseif now > from then
				v.sound.Volume = v.full * math.clamp((v.untilT - now) / CUT_FADE, 0, 1)
			end
		end
	end
end

function SoundKit.setVolumes(music: number, sfx: number)
	volumes.music, volumes.sfx = math.clamp(music, 0, 1), math.clamp(sfx, 0, 1)
end

-- Stops a one-shot that is still playing (the train when the camera leaves, a victory cut short).
function SoundKit.stop(name: string)
	for _, voices in pool[name] or {} do
		for _, v in voices do
			v.sound:Stop()
			v.untilT = 0
		end
	end
end

-- One voice of every effect, downloaded in the background a few at a time. Music streams when it is needed.
function SoundKit.prepare()
	local batch: { Instance } = {}
	local batches: { { Instance } } = {}
	for name, def in List do
		if def.loop or def.music then
			continue
		end
		for _, id in def.ids do
			if #voicesOf(name, id) == 0 then
				table.insert(batch, addVoice(name, def, id).sound)
				if #batch >= 8 then
					table.insert(batches, batch)
					batch = {}
				end
			end
		end
	end
	table.insert(batches, batch)
	task.spawn(function()
		for _, b in batches do
			pcall(function()
				ContentProvider:PreloadAsync(b)
			end)
		end
	end)
end

-- For checks: how many one-shots and loops exist right now.
function SoundKit.count(): (number, number)
	return active(os.clock()), #loops
end

-- Everything away (edit-mode checks).
function SoundKit.clear()
	for _, l in loops do
		discard(l)
	end
	table.clear(loops)
	table.clear(cutting)
	for _, byId in pool do
		for _, voices in byId do
			for _, v in voices do
				v.sound:Destroy()
			end
		end
	end
	table.clear(pool)
	table.clear(lastAt)
	if holder then
		holder:Destroy()
		holder = nil
	end
end

return SoundKit

--!strict
-- Plays the moves of the test dummy (DummyClips, exported from the approved page): one move at a time, each one starting
-- from wherever the last one had him, back to standing when it ends. Sums only; GraphicsShow puts them on DummyBody.
-- Same as `player` in docs/animacoes/graficos_boneco.js.

local Shared = script.Parent.Parent
local ClipPlayer = require(Shared:WaitForChild("Combat"):WaitForChild("ClipPlayer"))
local DummyClips = require(script.Parent:WaitForChild("DummyClips"))

local DummyPlayer = {}

local PRE = "Dummy_"
local FPS = 60
local FACE = { open = 1, brow = 0, lift = 0, x = 0, y = 0, smile = 0, say = 0 } :: { [string]: number }
ClipPlayer.learn(PRE, DummyClips.clips)

-- Degrees, brought to -180..180.
function DummyPlayer.near(a: number): number
	return (a + 180) % 360 - 180
end

function DummyPlayer.ease(k: number): number
	local s = math.clamp(k, 0, 1)
	return s * s * (3 - 2 * s)
end

-- A list of { frame, number } at a frame: at rest at each key, never past one.
function DummyPlayer.at(list: DummyClips.Track?, f: number, rest: number): number
	if list == nil then
		return rest
	end
	local i = 1
	while i < #list and list[i + 1][1] <= f do
		i += 1
	end
	local a, c = list[i], list[i + 1]
	if c == nil or f <= a[1] then
		return a[2]
	end
	return a[2] + (c[2] - a[2]) * DummyPlayer.ease((f - a[1]) / (c[1] - a[1]))
end

function DummyPlayer.len(id: string): number
	return DummyClips.clips[id].len
end

export type State = { yaw: number, up: number, blink: number, idle: number, eyes: { [string]: number }, pose: ClipPlayer.Pose }
export type Player = {
	id: string,
	frame: number,
	held: boolean,
	state: State,
	play: (id: string, hold: boolean?, blendIn: number?) -> (),
	step: (dt: number) -> (),
}

function DummyPlayer.new(onCue: (name: string, id: string) -> ()): Player
	local rng = Random.new()
	local from: ClipPlayer.Pose? = nil
	local was: { [string]: number }? = nil
	local mix, speed, twist, high = 1, 1 / 14, 0, 0
	local stride, lastYaw, blink = 0, 0, 2
	local self: Player
	local state: State = { yaw = 0, up = 0, blink = 1, idle = 1, eyes = table.clone(FACE), pose = ClipPlayer.sample(PRE .. "parado", 0) }
	local function play(id: string, hold: boolean?, blendIn: number?)
		local act = DummyClips.acts[id]
		from, was = state.pose, state.eyes
		twist = DummyPlayer.near(state.yaw - DummyPlayer.at(act.yaw, 0, 0))
		high = state.up - DummyPlayer.at(act.up, 0, 0)
		mix, speed = 0, 1 / (blendIn or 14)
		self.id, self.frame, self.held = id, 0, hold == true
	end
	self = {
		id = "parado",
		frame = 0,
		held = false,
		state = state,
		play = play,
		step = function(dt: number)
			local act = DummyClips.acts[self.id]
			local before, f = self.frame, self.frame + dt * FPS
			for _, cue in act.cues or {} do
				if before < cue[1] and f >= cue[1] then
					onCue(cue[2], self.id)
				end
			end
			local hold = act.hold
			if hold and self.held and f >= hold[2] then
				f = hold[1] + (f - hold[2]) % (hold[2] - hold[1])
			end
			self.frame = f
			if not DummyClips.clips[self.id].loop and f >= DummyClips.clips[self.id].len then
				play("parado", false, 26)
				act, f = DummyClips.acts.parado, 0
			end
			mix = math.min(1, mix + dt * FPS * speed)
			local k = DummyPlayer.ease(mix)
			local pose = ClipPlayer.sample(PRE .. self.id, f)
			state.idle += ((if self.id == "parado" then 1 else 0) - state.idle) * (1 - math.exp(-dt * 6))
			state.yaw = DummyPlayer.at(act.yaw, f, 0) + twist * (1 - k)
			state.up = DummyPlayer.at(act.up, f, 0) + high * (1 - k)
			local out = table.clone(if from and k < 1 then ClipPlayer.lerp(from, pose, k) else pose) :: any
			-- turning on the spot: the feet come up in turns
			local turned = math.abs(DummyPlayer.near(state.yaw - lastYaw))
			lastYaw = state.yaw
			stride += turned / 62
			local rate = if state.up > 0.05 then 0 else math.min(1, turned / math.max(dt, 0.001) / 220)
			local lift = math.sin(stride * math.pi) * 0.3 * rate
			out.RL += Vector3.new(0, math.max(0, lift), 0)
			out.LL += Vector3.new(0, math.max(0, -lift), 0)
			state.pose = out
			local eyes = {}
			for name, rest in FACE do
				local v = DummyPlayer.at(act.face[name], f, rest)
				eyes[name] = if was and k < 1 then was[name] + (v - was[name]) * k else v
			end
			state.eyes = eyes
			blink -= dt
			state.blink = if blink < 0.13 then math.abs(blink - 0.065) / 0.065 else 1
			if blink <= 0 then
				blink = 1.8 + rng:NextNumber() * 3.4
			end
		end,
	}
	return self
end

return DummyPlayer

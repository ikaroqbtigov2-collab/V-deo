--!strict
-- The capes on screen (tag "Cape": the Magnet's mantle and Sinister's cape, meshes with bones). Client only, nothing goes over the network:
-- every client works out its own cloth. It never looks at which animation plays. Each frame, after everybody has been
-- posed (cinematics too), it reads where the torso and the limbs are and lets CapeSim move the net; the bones follow.
-- Far capes, and those past the limit of the setting "Gráficos", hang still. "Capas" (Gráficos avançados): on "Simples"
-- all of them hang still, as the hard cape did; on "Detalhada" the cloth has small folds and more of them move.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CapeNet = require(Shared:WaitForChild("Combat"):WaitForChild("CapeNet"))
local SinisterNet = require(Shared:WaitForChild("Combat"):WaitForChild("SinisterNet"))
local CapeSim = require(Shared:WaitForChild("Combat"):WaitForChild("CapeSim"))
local Quality = require(Shared:WaitForChild("Util"):WaitForChild("Quality"))

local SettingsController = require(script.Parent:WaitForChild("SettingsController"))

local CapeController = {}

local TAG = "Cape"
local LIMBS = { "Right Arm", "Left Arm", "Right Leg", "Left Leg" }
local NETS: { [string]: CapeSim.Net } = { SinisterNet = SinisterNet } -- by the attribute Net of the piece; without it, the mantle
local HALF_TIME = 70 -- studs: from here on a cape moves every other frame
local GROUND_EVERY = 0.12 -- seconds between two looks at the ground
local BREEZE, HIGH_WIND = 7, 13 -- studs/s in the street and over the roofs
local ROOFS = 120

type Entry = {
	piece: BasePart,
	model: Instance,
	torso: BasePart,
	blocks: { CapeSim.Block },
	parts: { BasePart },
	bones: { Bone },
	into: { CFrame },
	cape: CapeSim.Cape,
	floor: number,
	lookAt: number,
	saved: number, -- time not yet spent (half rate)
	awake: boolean,
	distance: number,
}
local entries: { [BasePart]: Entry } = {}
local clock = 0
local quality = "Normal" -- "Simple" | "Normal" | "Detailed"
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

-- The wind of the whole city: it turns slowly, and blows harder up high. Everybody has the same (server time).
function CapeController.air(t: number, at: Vector3): Vector3
	local toward = 0.7 + 0.8 * math.sin(t / 41) + 0.3 * math.sin(t / 13)
	local high = math.clamp(at.Y / ROOFS, 0, 1)
	return CapeSim.wind(t, at, toward, BREEZE + (HIGH_WIND - BREEZE) * high)
end

function CapeController.look(which: string)
	quality = which
end

local function still(e: Entry)
	if e.awake then
		e.awake = false
		e.cape.last = nil
		for _, bone in e.bones do
			bone.Transform = CFrame.identity
		end
	end
end

-- Takes a cape in, once its body is complete. Only those that stand in the world: templates and shop figures hang still.
function CapeController.add(piece: Instance): boolean
	if not piece:IsA("BasePart") or entries[piece] or not piece:IsDescendantOf(Workspace) then
		return false
	end
	local model = piece.Parent
	local torso = model and model:FindFirstChild("Torso")
	if model == nil or torso == nil or not torso:IsA("BasePart") then
		return false
	end
	local net = NETS[piece:GetAttribute("Net") :: any] or CapeNet
	local bones: { Bone } = {}
	local SEWN = net.COLS * net.PINNED
	for n = SEWN + 1, #net.REST do
		local bone = piece:FindFirstChild(`Cape{n}`, true)
		if bone == nil or not bone:IsA("Bone") then
			return false
		end
		bones[n - SEWN] = bone
	end
	local parts: { BasePart } = { torso }
	local blocks: { CapeSim.Block } = { { cf = torso.CFrame, half = torso.Size / 2 } }
	for _, name in LIMBS do
		local limb = model:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			table.insert(parts, limb)
			table.insert(blocks, { cf = limb.CFrame, half = limb.Size / 2 })
		end
	end
	entries[piece] = {
		piece = piece,
		model = model,
		torso = torso,
		parts = parts,
		blocks = blocks,
		bones = bones,
		into = table.create(#bones, CFrame.identity),
		cape = CapeSim.new(net),
		floor = -math.huge,
		lookAt = 0,
		saved = 0,
		awake = false,
		distance = 0,
	}
	return true
end

function CapeController.remove(piece: Instance)
	entries[piece :: any] = nil
end

function CapeController.count(): number
	local n = 0
	for _ in entries do
		n += 1
	end
	return n
end

-- The height the hem cannot go under.
local function ground(e: Entry): number
	if e.model:GetAttribute("Driving") == true then
		return e.torso.Position.Y - 1.05 -- the seat
	end
	if clock >= e.lookAt then
		e.lookAt = clock + GROUND_EVERY
		rayParams.FilterDescendantsInstances = { e.model }
		local hit = Workspace:Raycast(e.torso.Position, Vector3.new(0, -7, 0), rayParams)
		e.floor = if hit then hit.Position.Y + 0.06 else -math.huge
	end
	return e.floor
end

local function move(e: Entry, dt: number, t: number)
	if not e.awake then
		e.awake = true
		e.lookAt = 0
		CapeSim.reset(e.cape, e.torso.CFrame)
	end
	for k, part in e.parts do
		e.blocks[k].cf = part.CFrame
	end
	local torso = e.torso.CFrame
	local air = CapeController.air(t, torso.Position)
	if e.model:GetAttribute("Driving") == true then
		air = e.torso.AssemblyLinearVelocity -- behind the glass the air rides along
	end
	local fine = quality == "Detailed"
	CapeSim.step(e.cape, dt, torso, e.blocks, air, ground(e), if fine then CapeSim.FEEL.fine else nil)
	CapeSim.pose(e.cape, e.into, fine)
	for k, bone in e.bones do
		bone.Transform = e.into[k]
	end
end

local near: { Entry } = {}
local function closer(a: Entry, b: Entry): boolean
	return a.distance < b.distance
end

function CapeController.step(dt: number, focus: Vector3, t: number)
	clock += dt
	local reach = if quality == "Simple" then -1 else Quality.pick(80, 150, 240)
	table.clear(near)
	for piece, e in entries do
		e.distance = (e.torso.Position - focus).Magnitude
		if not piece:IsDescendantOf(Workspace) then
			entries[piece] = nil
		elseif e.distance > reach then
			still(e)
		else
			table.insert(near, e)
		end
	end
	table.sort(near, closer)
	local most = if quality == "Detailed" then Quality.pick(3, 6, 14) else Quality.pick(2, 4, 8)
	for k, e in near do
		if k > most then
			still(e)
			continue
		end
		e.saved += dt
		if e.distance < HALF_TIME or e.saved >= 1 / 32 then
			move(e, e.saved, t)
			e.saved = 0
		end
	end
end

function CapeController.start()
	CapeController.look(SettingsController.get("capeQuality"))
	SettingsController.changed:Connect(function(key: string, value: any)
		if key == "capeQuality" then
			CapeController.look(value)
		end
	end)
	local waiting: { [Instance]: boolean } = {}
	local function arrived(piece: Instance)
		if waiting[piece] then
			return
		end
		waiting[piece] = true
		task.spawn(function() -- a body can arrive in pieces
			for _ = 1, 20 do
				if CapeController.add(piece) or not piece:IsDescendantOf(Workspace) then
					break
				end
				task.wait(0.25)
			end
			waiting[piece] = nil
		end)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(arrived)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(CapeController.remove)
	for _, piece in CollectionService:GetTagged(TAG) do
		arrived(piece)
	end
	RunService:BindToRenderStep("Capes", Enum.RenderPriority.Last.Value + 10, function(dt: number)
		if next(entries) == nil then
			return
		end
		local camera = Workspace.CurrentCamera
		if camera then
			CapeController.step(dt, camera.CFrame.Position, Workspace:GetServerTimeNow())
		end
	end)
end

return CapeController

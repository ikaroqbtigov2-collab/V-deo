--!strict
-- The cloth masks on screen (tag "ClothMask": the Masked variant's, a mesh with bones). Client only, nothing goes over the
-- network. As with the capes, it never looks at which animation plays: after everybody has been posed (cinematics too) it
-- reads where the head, the torso and the arms are and lets MaskSim move the net; the bones follow. Far masks and those
-- past the limit of "Gráficos" hang still, and so do all of them with "Capas" on "Simples".

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MaskNet = require(Shared:WaitForChild("Combat"):WaitForChild("MaskNet"))
local MaskSim = require(Shared:WaitForChild("Combat"):WaitForChild("MaskSim"))
local Quality = require(Shared:WaitForChild("Util"):WaitForChild("Quality"))

local CapeController = require(script.Parent:WaitForChild("CapeController"))
local SettingsController = require(script.Parent:WaitForChild("SettingsController"))

local MaskController = {}

local TAG = "ClothMask"
local BODIES = { "Head", "Torso", "Right Arm", "Left Arm" }
local TIGHT = MaskNet.COLS * MaskNet.PINNED
local HALF_TIME = 45 -- studs: from here on a mask moves every other frame

type Entry = {
	piece: BasePart,
	model: Instance,
	parts: { BasePart },
	bodies: { CFrame },
	bones: { Bone },
	into: { CFrame },
	mask: MaskSim.Mask,
	saved: number, -- time not yet spent (half rate)
	awake: boolean,
	distance: number,
}
local entries: { [BasePart]: Entry } = {}
local quality = "Normal"

function MaskController.look(which: string)
	quality = which
end

local function still(e: Entry)
	if e.awake then
		e.awake = false
		table.clear(e.mask.last)
		for _, bone in e.bones do
			bone.Transform = CFrame.identity
		end
	end
end

-- Takes a mask in, once its body is complete. Only those that stand in the world: templates and shop figures hang still.
function MaskController.add(piece: Instance): boolean
	if not piece:IsA("BasePart") or entries[piece] or not piece:IsDescendantOf(Workspace) then
		return false
	end
	local model = piece.Parent
	if model == nil then
		return false
	end
	local parts: { BasePart } = {}
	for _, name in BODIES do
		local part = model:FindFirstChild(name)
		if part == nil or not part:IsA("BasePart") then
			return false
		end
		table.insert(parts, part)
	end
	local bones: { Bone } = {}
	for n = TIGHT + 1, #MaskNet.REST do
		local bone = piece:FindFirstChild(`Mask{n}`, true)
		if bone == nil or not bone:IsA("Bone") then
			return false
		end
		bones[n - TIGHT] = bone
	end
	entries[piece] = {
		piece = piece,
		model = model,
		parts = parts,
		bodies = table.create(#parts, CFrame.identity),
		bones = bones,
		into = table.create(#bones, CFrame.identity),
		mask = MaskSim.new(),
		saved = 0,
		awake = false,
		distance = 0,
	}
	return true
end

function MaskController.remove(piece: Instance)
	entries[piece :: any] = nil
end

function MaskController.count(): number
	local n = 0
	for _ in entries do
		n += 1
	end
	return n
end

local function move(e: Entry, dt: number, t: number)
	e.awake = true
	for k, part in e.parts do
		e.bodies[k] = part.CFrame
	end
	local air = CapeController.air(t, e.bodies[1].Position)
	if e.model:GetAttribute("Driving") == true then
		air = e.parts[1].AssemblyLinearVelocity -- behind the glass the air rides along
	end
	MaskSim.step(e.mask, dt, e.bodies, air)
	MaskSim.pose(e.mask, e.into)
	for k, bone in e.bones do
		bone.Transform = e.into[k]
	end
end

local near: { Entry } = {}
local function closer(a: Entry, b: Entry): boolean
	return a.distance < b.distance
end

function MaskController.step(dt: number, focus: Vector3, t: number)
	local reach = if quality == "Simple" then -1 else Quality.pick(45, 80, 130) -- smaller than a cape: gone sooner
	table.clear(near)
	for piece, e in entries do
		e.distance = (e.parts[1].Position - focus).Magnitude
		if not piece:IsDescendantOf(Workspace) then
			entries[piece] = nil
		elseif e.distance > reach then
			still(e)
		else
			table.insert(near, e)
		end
	end
	table.sort(near, closer)
	local most = Quality.pick(1, 2, 5)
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

function MaskController.start()
	MaskController.look(SettingsController.get("capeQuality"))
	SettingsController.changed:Connect(function(key: string, value: any)
		if key == "capeQuality" then
			MaskController.look(value)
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
				if MaskController.add(piece) or not piece:IsDescendantOf(Workspace) then
					break
				end
				task.wait(0.25)
			end
			waiting[piece] = nil
		end)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(arrived)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(MaskController.remove)
	for _, piece in CollectionService:GetTagged(TAG) do
		arrived(piece)
	end
	RunService:BindToRenderStep("ClothMasks", Enum.RenderPriority.Last.Value + 10, function(dt: number)
		if next(entries) == nil then
			return
		end
		local camera = Workspace.CurrentCamera
		if camera then
			MaskController.step(dt, camera.CFrame.Position, Workspace:GetServerTimeNow())
		end
	end)
end

return MaskController

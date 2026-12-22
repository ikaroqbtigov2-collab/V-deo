--!strict
-- Edit-mode builder (run_luau, target edit), after builders/lobby.luau:
--   * StarterPlayer.StarterCharacter = the R6 lobby body (forces R6 for every LoadCharacter)
--   * StarterPlayer.DevTouchMovementMode = Scriptable (TouchController draws its own stick)
--   * the training dummies become CharacterBuilder R6 rigs (standard joints, so they can be posed),
--     keeping their health tag, target plate, stand and 1000 health.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local cbModule = (ReplicatedStorage :: any).Shared.Character.CharacterBuilder:Clone()
cbModule.Parent = (ReplicatedStorage :: any).Shared.Character
local CharacterBuilder = require(cbModule) :: any
cbModule:Destroy()

-- 1. StarterCharacter
local old = StarterPlayer:FindFirstChild("StarterCharacter")
if old then
	old:Destroy()
end
local starter = CharacterBuilder.starter() -- plain person (no costume), version-stamped
starter.Name = "StarterCharacter"
starter.Parent = StarterPlayer

-- 2. touch movement handled by TouchController
StarterPlayer.DevTouchMovementMode = Enum.DevTouchMovementMode.Scriptable

-- 3. dummies
local folder = (Workspace :: any).Lobby.Training.Dummies :: Folder
local DUMMY = {
	primary = Color3.fromRGB(150, 128, 96),
	secondary = Color3.fromRGB(60, 70, 90),
	accent = Color3.fromRGB(176, 148, 92),
}
local rebuilt = 0
for _, dummy in folder:GetChildren() do
	if not dummy:IsA("Model") then
		continue
	end
	local root = dummy:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil then
		continue
	end
	local rootCf = root.CFrame
	-- feet on top of the stand (safe to run again: it reads the stand, not the old root)
	local standPart = dummy:FindFirstChild("Stand") :: BasePart?
	local feetY = if standPart then standPart.Position.Y + standPart.Size.Y / 2 else rootCf.Position.Y - 3
	local feet = CFrame.new(rootCf.Position.X, feetY, rootCf.Position.Z) * rootCf.Rotation
	local rig = CharacterBuilder.rig(dummy.Name, feet)
	rig.Name = dummy.Name
	for _, n in { "Torso", "Left Arm", "Right Arm" } do
		(rig :: any)[n].Color = DUMMY.primary
	end
	for _, n in { "Left Leg", "Right Leg" } do
		(rig :: any)[n].Color = DUMMY.secondary
	end
	(rig :: any).Head.Color = Color3.fromRGB(186, 160, 120)
	local hrp = rig:FindFirstChild("HumanoidRootPart") :: BasePart
	hrp.Anchored = true
	local humanoid = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.MaxHealth = 1000
	humanoid.Health = 1000
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	-- keep the health tag, the target plate and the stand
	local tag = dummy:FindFirstChild("HealthTag", true)
	local head = rig:FindFirstChild("Head") :: BasePart
	if tag and tag:IsA("BillboardGui") then
		tag.Adornee = head
		tag.Parent = head
	end
	local target = dummy:FindFirstChild("Target")
	local torso = rig:FindFirstChild("Torso") :: BasePart
	if target and target:IsA("BasePart") then
		target.CFrame = torso.CFrame * CFrame.new(0, 0.2, -0.55)
		for _, w in target:GetChildren() do
			if w:IsA("WeldConstraint") or w:IsA("Weld") then
				w:Destroy()
			end
		end
		local w = Instance.new("WeldConstraint")
		w.Part0 = torso
		w.Part1 = target
		w.Parent = target
		target.Parent = rig
	end
	local stand = dummy:FindFirstChild("Stand")
	if stand then
		stand.Parent = rig
	end
	rig.Parent = folder
	dummy:Destroy()
	rebuilt += 1
end

return { starter = StarterPlayer:FindFirstChild("StarterCharacter") ~= nil, dummies = rebuilt, touchMode = tostring(StarterPlayer.DevTouchMovementMode) }

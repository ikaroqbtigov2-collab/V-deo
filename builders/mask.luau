-- Run in edit mode (run_luau). Gives the Masked variant his own cloth mask as one mesh with 45 bones (tools/mask_mesh.py; the
-- very model of the store piece "Shiesty Mark Variant" by Skat3rWolfLight, whose permission the owner has; uploaded on 28/12
-- with the owner's yes), in the place of the store piece, which could not bend. The picture is still the author's. Safe to
-- run again. The bones stand where MaskNet says; MaskController moves them in the game.
local MESH = "rbxassetid://80382683161847"
local PICTURE = "rbxassetid://75314902422443"
local OLD = "92850082903394"
local source = game.ReplicatedStorage.Shared.Combat.MaskNet
local copy = source:Clone() -- not the cached one
copy.Parent = source.Parent
local Net = require(copy)
copy:Destroy()
local rig = game.ReplicatedStorage.VariantRigs.Comet
local piece = game:GetService("AssetService"):CreateMeshPartAsync(Content.fromUri(MESH), { CollisionFidelity = Enum.CollisionFidelity.Box })
for _, d in rig:GetChildren() do
	local handle = d:IsA("Accessory") and d:FindFirstChild("Handle")
	local mesh = handle and handle:FindFirstChildWhichIsA("SpecialMesh")
	if d.Name == "ClothMask" or (mesh and mesh.MeshId:find(OLD)) then
		d:Destroy()
	end
end
local head = rig.Head
piece:ClearAllChildren()
piece.Name = "ClothMask"
piece.Material = Enum.Material.SmoothPlastic
piece.Color = Color3.new(1, 1, 1)
piece.TextureID = PICTURE
piece.DoubleSided = true -- a gust shows the inside of the cloth
piece.CanCollide, piece.CanQuery, piece.CanTouch = false, false, false
piece.Massless = true
piece.Anchored = head.Anchored
piece.CFrame = head.CFrame * CFrame.new(Net.CENTRE)
piece:SetAttribute("Costume", true) -- CharacterBuilder.wear copies it to the player's body
local root = Instance.new("Bone")
root.Name = "Mask"
root.Parent = piece
for n = Net.COLS * Net.PINNED + 1, #Net.REST do
	local bone = Instance.new("Bone")
	bone.Name = `Mask{n}`
	bone.CFrame = CFrame.new(Net.REST[n] - Net.CENTRE)
	bone.Parent = root
end
local hold = Instance.new("Weld")
hold.Name = "Hold"
hold.Part0, hold.Part1 = head, piece
hold.C0 = CFrame.new(Net.CENTRE)
hold.Parent = piece
piece:AddTag("ClothMask")
piece.Parent = rig
return `{rig.Name}: {piece.MeshId} {piece.Size}`

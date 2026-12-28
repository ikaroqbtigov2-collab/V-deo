-- Run in edit mode (run_luau). Gives the Magnet and the Charlie skin their mantle: one mesh of our own with 25 bones in the
-- cape (tools/cape_mesh.py models it; second shape, close to the old one, uploaded on 28/12 with the owner's yes), in the place of the store piece that
-- could not bend. Safe to run again. The bones stand where CapeNet says; CapeController moves them in the game.
local MESH = "rbxassetid://106523696361710"
local OLD = "rbxassetid://87869721048068" -- the store piece (mantle and stiff cape in one)
local COLOR = Color3.fromRGB(34, 34, 37)
local AssetService = game:GetService("AssetService")
local rigs = game.ReplicatedStorage.HeroRigs
local source = game.ReplicatedStorage.Shared.Combat.CapeNet
local copy = source:Clone() -- not the cached one
copy.Parent = source.Parent
local Net = require(copy)
copy:Destroy()
local made = AssetService:CreateMeshPartAsync(Content.fromUri(MESH), { CollisionFidelity = Enum.CollisionFidelity.Box })
local out = {}
for _, name in { "Magnet", "MagnetCharlie" } do
	local rig = rigs[name]
	for _, d in rig:GetChildren() do
		local handle = d:IsA("Accessory") and d:FindFirstChild("Handle")
		local mesh = handle and handle:FindFirstChildWhichIsA("SpecialMesh")
		if d.Name == "Mantle" or (mesh and mesh.MeshId == OLD) then
			d:Destroy()
		end
	end
	local torso = rig.Torso
	local piece = made:Clone()
	piece:ClearAllChildren()
	piece.Name = "Mantle"
	piece.Material = Enum.Material.SmoothPlastic
	piece.Color = COLOR
	piece.CanCollide, piece.CanQuery, piece.CanTouch = false, false, false
	piece.Massless = true
	piece.Anchored = torso.Anchored
	piece.CFrame = torso.CFrame * CFrame.new(Net.CENTRE)
	piece:SetAttribute("Costume", true) -- CharacterBuilder.wear copies it to the player's body
	local root = Instance.new("Bone")
	root.Name = "Mantle"
	root.Parent = piece
	for n = Net.COLS * Net.PINNED + 1, #Net.REST do
		local bone = Instance.new("Bone")
		bone.Name = `Cape{n}`
		bone.CFrame = CFrame.new(Net.REST[n] - Net.CENTRE)
		bone.Parent = root
	end
	local hold = Instance.new("Weld")
	hold.Name = "Hold"
	hold.Part0, hold.Part1 = torso, piece
	hold.C0 = CFrame.new(Net.CENTRE)
	hold.Parent = piece
	piece:AddTag("Cape")
	piece.Parent = rig
	table.insert(out, `{name}: {piece.MeshId} {piece.Size}`)
end
made:Destroy()
local left = 0
for _, d in game:GetDescendants() do
	if d.ClassName == "SpecialMesh" and d.MeshId == OLD then
		left += 1
		table.insert(out, "ainda usa a antiga: " .. d:GetFullName())
	end
end
return table.concat(out, "\n")

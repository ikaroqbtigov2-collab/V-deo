-- El Colorado's look, on the owner's rig (ReplicatedStorage.HeroRigs.Colorado): his own shirt and trousers, and his hood
-- with our picture (art/fx/hood.png, made by tools/hood_texture.py) in the red and the folds of the shirt.
-- What the pictures leave open (the ends of the arms) is skin, not grey. Safe to run again.

local rig = game:GetService("ReplicatedStorage").HeroRigs.Colorado
local HOOD = "rbxassetid://113405895525222"
local SHIRT, PANTS = "http://www.roblox.com/asset/?id=81739913723221", "http://www.roblox.com/asset/?id=74025977593215"
local SKIN = rig.Head.Color
local RED = Color3.fromRGB(200, 32, 46) -- the shirt's

for _, d in rig:GetChildren() do
	if d:IsA("Clothing") or (d:IsA("BasePart") and d:GetAttribute("Suit")) then
		d:Destroy()
	end
end
local look = { Torso = RED, ["Left Arm"] = SKIN, ["Right Arm"] = SKIN, ["Left Leg"] = RED, ["Right Leg"] = RED }
for name, color in look do
	rig[name].Color = color
end
local colors = rig:FindFirstChildOfClass("BodyColors")
if colors then
	colors.TorsoColor3, colors.LeftArmColor3, colors.RightArmColor3, colors.LeftLegColor3, colors.RightLegColor3 = RED, SKIN, SKIN, RED, RED
end
local shirt = Instance.new("Shirt")
shirt.Name, shirt.ShirtTemplate = "Shirt", SHIRT
shirt.Parent = rig
local pants = Instance.new("Pants")
pants.Name, pants.PantsTemplate = "Pants", PANTS
pants.Parent = rig
if HOOD ~= "" then
	for _, d in rig:GetDescendants() do
		if d:IsA("SpecialMesh") and d.MeshType == Enum.MeshType.FileMesh then
			d.TextureId = HOOD
		end
	end
end
return "ok"

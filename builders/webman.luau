-- Web-Man's body (ReplicatedStorage.HeroRigs.WebMan): the owner's rig, built again from its own measures: a plain R6 with his
-- shirt (without the maker's mark, art/fx/web_shirt.png) and trousers, and the round head with the mask painted on it
-- (tools/web_head_texture.py) in place of the loose mask. Safe to run again.
local rigs = game:GetService("ReplicatedStorage").HeroRigs
local old = rigs:FindFirstChild("WebMan")
if old then
	old:Destroy()
end
local rig = rigs.Unbreakable:Clone() -- the same stock R6: joints, attachments, humanoid
rig.Name = "WebMan"
for _, d in rig:GetChildren() do
	if d:IsA("Accessory") or d:IsA("Clothing") or d:IsA("CharacterMesh") then
		d:Destroy()
	end
end
for name in rig:GetAttributes() do
	rig:SetAttribute(name, nil)
end
local RED, GREY = Color3.fromHex("b20d11"), Color3.fromHex("808080")
for _, d in rig:GetDescendants() do
	if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
		d.Color = if d.Name == "Head" then RED else GREY
		d.Material = Enum.Material.Plastic
	elseif d:IsA("Decal") then
		d:Destroy()
	end
end
local mesh = rig.Head:FindFirstChildOfClass("SpecialMesh")
mesh.MeshType, mesh.MeshId, mesh.TextureId = Enum.MeshType.FileMesh, "rbxassetid://111614813145298", "rbxassetid://131498006963351"
mesh.Scale, mesh.Offset, mesh.VertexColor = Vector3.one, Vector3.zero, Vector3.one
local colors = rig:FindFirstChildOfClass("BodyColors")
if colors then
	colors.HeadColor3 = RED
	colors.TorsoColor3, colors.LeftArmColor3, colors.RightArmColor3, colors.LeftLegColor3, colors.RightLegColor3 = GREY, GREY, GREY, GREY, GREY
end
local shirt = Instance.new("Shirt")
shirt.Name, shirt.ShirtTemplate, shirt.Parent = "Shirt", "rbxassetid://108564384272997", rig
local pants = Instance.new("Pants")
pants.Name, pants.PantsTemplate, pants.Parent = "Pants", "http://www.roblox.com/asset/?id=16072291666", rig
rig.Parent = rigs
return "ok"

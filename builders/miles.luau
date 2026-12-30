-- The Miles skin's body (ReplicatedStorage.HeroRigs.WebManMiles): the owner's rig "Miles" from the workspace, whole, with his hood,
-- mask and clothes. Only what the game never uses comes off (shop thumbnails, the stock face under the mask). Safe to run again.
local rigs = game:GetService("ReplicatedStorage").HeroRigs
local source = (workspace:FindFirstChild("Miles") or game:GetService("ServerStorage").OwnerRigs.Miles) or rigs:FindFirstChild("WebManMiles")
assert(source, "no Miles")
local rig = source:Clone()
rig.Name = "WebManMiles"
for _, d in rig:GetDescendants() do
	if d:IsA("Configuration") or d:IsA("LuaSourceContainer") or (d:IsA("Decal") and (d.Name == "face" or d.Texture == "")) then
		d:Destroy()
	elseif d:IsA("BasePart") then
		d.Anchored = false
		d.Material = Enum.Material.Plastic
		if d.Name == "Head" then
			d.Color = Color3.fromHex("0d0c0f") -- the mask's own black, in the gap between mask and hood
		end
	end
end
local colors = rig:FindFirstChildOfClass("BodyColors")
if colors then
	colors.HeadColor3 = Color3.fromHex("0d0c0f")
end
rig:SetAttribute("Frames", 12) -- the shop shows him at the same 12 frames a second (RigPreview)
rig:PivotTo(rigs.WebMan:GetPivot())
local old = rigs:FindFirstChild("WebManMiles")
rig.Parent = rigs
if old then
	old:Destroy()
end
local out = {}
for name, value in rigs.WebMan:GetAttributes() do
	table.insert(out, `{name}={tostring(value)}`)
end
local a, b = rigs.WebMan, rig
for _, m in a:GetDescendants() do
	if m:IsA("Motor6D") then
		local n = b:FindFirstChild(m.Name, true)
		table.insert(out, `{m.Name} {n ~= nil and n.C0 == m.C0 and n.C1 == m.C1}`)
	end
end
table.insert(out, `hip {a.Humanoid.HipHeight} {b.Humanoid.HipHeight} rig {b.Humanoid.RigType.Name}`)
return table.concat(out, " | ")

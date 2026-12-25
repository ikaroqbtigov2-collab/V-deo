-- Rebuilds ReplicatedStorage.FxTextures: one ready emitter and one Decal for each of our particle pictures.
-- Run in edit mode after changing AssetIds.Particles. The pictures must be written in the place itself, not only in
-- code: when the ids were only in scripts, the particles did not show in the published game (the hood of El Colorado,
-- whose id is on the rig, did). VfxKit clones these emitters and loads the pictures on joining.
local RS = game:GetService("ReplicatedStorage")
local ids = require(RS.Shared.Config.AssetIds:Clone())
local kit = require(RS.Shared.Vfx.VfxKit)

local old = RS:FindFirstChild("FxTextures")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "FxTextures"
for name, id in ids.Particles do
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Enabled = false
	kit.dress(e, id)
	e.Parent = folder
	local d = Instance.new("Decal")
	d.Name = `{name}Image`
	d.Texture = id
	d.Parent = folder
end
folder.Parent = RS
return #folder:GetChildren()

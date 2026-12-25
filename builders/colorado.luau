-- El Colorado's clothes, on the owner's rig (ReplicatedStorage.HeroRigs.Colorado). His shirt and trousers pictures had
-- another red than the hood, grey hands and the grey lines of the template at the edges; these are the same clothes as
-- plain pieces in the hood's own red. Welded as Costume, so CharacterBuilder.wear copies them. Safe to run again.

local rig = game:GetService("ReplicatedStorage").HeroRigs.Colorado
local RED = Color3.fromRGB(189, 1, 0) -- the hood's
local YELLOW = Color3.fromRGB(255, 198, 10) -- his belt, shoes and heart
local SKIN = rig.Head.Color
local INK = Color3.fromRGB(24, 16, 14)

for _, d in rig:GetChildren() do
	if d:IsA("Clothing") or (d:IsA("BasePart") and d:GetAttribute("Suit")) then
		d:Destroy()
	end
end
for _, name in { "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" } do
	rig[name].Color = RED
end
local colors = rig:FindFirstChildOfClass("BodyColors")
if colors then
	colors.TorsoColor3, colors.LeftArmColor3, colors.RightArmColor3, colors.LeftLegColor3, colors.RightLegColor3 = RED, RED, RED, RED, RED
end
for _, d in rig:GetDescendants() do
	if d:IsA("BasePart") then
		d.Material = Enum.Material.SmoothPlastic
	end
end

local n = 0
local function add(limb: string, name: string, size: Vector3, at: CFrame, color: Color3, shape: Enum.PartType?)
	local onto = rig[limb]
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
	p.CastShadow = false
	p.CFrame = onto.CFrame * at
	p:SetAttribute("Costume", true)
	p:SetAttribute("Suit", true)
	local w = Instance.new("Weld")
	w.Part0, w.Part1, w.C0 = onto, p, at
	w.Parent = p
	p.Parent = rig
	n += 1
end
local V, C = Vector3.new, CFrame.new
local CYL = Enum.PartType.Cylinder
local FACE = CFrame.Angles(0, math.pi / 2, 0) -- a cylinder seen from the front

-- Torso: belt with its thin dark line, and the heart with "CH"
add("Torso", "Belt", V(2.05, 0.46, 1.05), C(0, -0.775, 0), YELLOW)
add("Torso", "BeltLine", V(2.06, 0.05, 1.06), C(0, -0.53, 0), INK)
local Y, S = 0.3, 0.76 -- the heart: a square on its corner and two discs
local q = S / (2 * math.sqrt(2))
add("Torso", "Heart", V(S, S, 0.06), C(0, Y, -0.51) * CFrame.Angles(0, 0, math.pi / 4), YELLOW)
for _, side in { -1, 1 } do
	add("Torso", "HeartTop", V(0.06, S, S), C(q * side, Y + q, -0.51) * FACE, YELLOW, CYL)
end
local function stroke(x: number, y: number, w: number, h: number) -- x to his right, as the front is seen
	add("Torso", "Letter", V(w, h, 0.03), C(-x, Y + 0.12 + y, -0.55), RED)
end
stroke(-0.33, 0, 0.07, 0.32)
stroke(-0.2, 0.125, 0.22, 0.07)
stroke(-0.2, -0.125, 0.22, 0.07)
stroke(0.1, 0, 0.07, 0.32)
stroke(0.33, 0, 0.07, 0.32)
stroke(0.215, 0, 0.2, 0.07)

for _, arm in { "Left Arm", "Right Arm" } do
	add(arm, "Hand", V(1.03, 0.3, 1.03), C(0, -0.865, 0), SKIN)
	add(arm, "Cuff", V(1.05, 0.08, 1.05), C(0, -0.7, 0), YELLOW)
end
for _, limb in { "Left Leg", "Right Leg" } do
	add(limb, "Shorts", V(1.03, 0.44, 1.03), C(0, 0.785, 0), YELLOW)
	add(limb, "Shoe", V(1.05, 0.38, 1.05), C(0, -0.82, 0), YELLOW)
	add(limb, "ShoeSole", V(1.07, 0.09, 1.1), C(0, -0.965, -0.02), Color3.fromRGB(206, 148, 8))
	add(limb, "ShoeTop", V(0.05, 0.68, 0.68), C(0, -0.65, -0.505) * FACE, YELLOW, CYL)
end
return n

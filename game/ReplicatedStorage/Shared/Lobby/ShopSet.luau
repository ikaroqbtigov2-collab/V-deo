--!strict
-- The room behind the character in the shop: a small tailor's shop inside the station. Panelled enamel walls, a
-- shelf with folded cloth and boxes, a mirror, two lamps, a tiled floor. The figure stands at the origin, on
-- RigPreview's stand, facing -z; the camera is out there. Everything is Part + SmoothPlastic.

local Theme = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("Theme"))

local ShopSet = {}

local C = Theme.color
local WALL, PANEL, RIB = Color3.fromRGB(52, 66, 62), Color3.fromRGB(43, 55, 52), Color3.fromRGB(64, 80, 75)
local STONE = { Color3.fromRGB(134, 130, 121), Color3.fromRGB(120, 116, 108), Color3.fromRGB(127, 123, 115) }
local INLAY = Color3.fromRGB(74, 82, 78)
local WOOD, WOOD_DARK = Color3.fromRGB(92, 66, 48), Color3.fromRGB(66, 47, 35)
local BRASS = Color3.fromRGB(150, 122, 70)
local CLOTH = { Color3.fromRGB(52, 78, 116), Color3.fromRGB(122, 44, 46), Color3.fromRGB(196, 188, 172), Color3.fromRGB(70, 74, 82), Color3.fromRGB(112, 104, 88), Color3.fromRGB(44, 52, 50) }

function ShopSet.build(parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = "ShopSet"
	local rng = Random.new(12)
	local function box(x: number, y: number, z: number, w: number, h: number, d: number, color: Color3, glow: boolean?): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = not glow
		p.Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Size = Vector3.new(w, h, d)
		p.CFrame = CFrame.new(x, y, z)
		p.Color = color
		p.Parent = m
		return p
	end
	local F = -0.26 -- under the stand
	-- floor: big slabs with a dark inlay between them
	box(0, F - 0.4, 0, 34, 0.7, 26, INLAY)
	for ix = -5, 5 do
		for iz = -4, 3 do
			box(ix * 3, F - 0.02, iz * 3 + 1.5, 2.84, 0.1, 2.84, STONE[(ix + iz * 2) % 3 + 1])
		end
	end
	-- back wall: base, panels between ribs, rail, upper wall, cornice
	local Z = 7
	box(0, 6, Z + 0.6, 34, 14, 1, WALL)
	box(0, F + 0.45, Z - 0.1, 34, 0.9, 0.5, RIB)
	box(0, F + 0.9, Z - 0.16, 34, 0.1, 0.62, PANEL)
	for i = -5, 5 do
		local x = i * 3
		box(x, 2.35, Z + 0.06, 2.3, 3.1, 0.16, PANEL)
		box(x, 2.35, Z - 0.04, 1.8, 2.6, 0.12, WALL)
		box(x + 1.5, 2.3, Z - 0.04, 0.34, 3.6, 0.3, RIB)
	end
	box(0, 4.25, Z - 0.14, 34, 0.26, 0.6, RIB)
	box(0, 4.44, Z - 0.2, 34, 0.1, 0.72, BRASS)
	box(0, 12.4, Z - 0.2, 34, 0.6, 0.8, RIB)
	box(0, 11.9, Z - 0.05, 34, 0.3, 0.4, PANEL)
	-- shelves on both sides, with folded cloth, hat boxes and rolls
	for _, side in { -1, 1 } do
		local cx = side * 7.2
		box(cx - 2.75, 7.6, Z - 0.7, 0.22, 6, 1.3, WOOD_DARK)
		box(cx + 2.75, 7.6, Z - 0.7, 0.22, 6, 1.3, WOOD_DARK)
		box(cx, 7.6, Z - 0.12, 5.4, 6, 0.12, WOOD_DARK)
		for row = 0, 3 do
			local y = 4.75 + row * 1.9
			box(cx, y, Z - 0.7, 5.7, 0.16, 1.4, WOOD)
			box(cx, y, Z - 1.42, 5.7, 0.2, 0.06, WOOD_DARK)
			if row == 3 then
				continue
			end
			local x = cx - 2.4
			while x < cx + 2.1 do
				local kind = rng:NextInteger(1, 4)
				if kind == 1 then -- a hat box
					local w = rng:NextNumber(0.9, 1.15)
					local color = CLOTH[rng:NextInteger(1, #CLOTH)]
					box(x + w / 2, y + 0.48, Z - 0.75, w, 0.8, 0.95, color)
					box(x + w / 2, y + 0.92, Z - 0.75, w + 0.08, 0.16, 1.03, color:Lerp(Color3.new(), 0.22))
					box(x + w / 2, y + 0.48, Z - 1.24, 0.14, 0.8, 0.02, C.cream)
					x += w + 0.18
				elseif kind == 2 then -- standing rolls of cloth
					for _ = 1, rng:NextInteger(2, 4) do
						local h = rng:NextNumber(1.1, 1.5)
						box(x + 0.14, y + 0.08 + h / 2, Z - 0.8, 0.27, h, 0.34, CLOTH[rng:NextInteger(1, #CLOTH)])
						box(x + 0.14, y + 0.08 + h, Z - 0.8, 0.1, 0.06, 0.12, WOOD)
						x += 0.32
					end
					x += 0.1
				else -- folded cloth
					local w = rng:NextNumber(0.95, 1.3)
					local layers = rng:NextInteger(3, 6)
					for k = 0, layers - 1 do
						box(x + w / 2, y + 0.18 + k * 0.19, Z - 0.78, w - rng:NextNumber(0, 0.1), 0.17, 1, CLOTH[rng:NextInteger(1, #CLOTH)])
					end
					x += w + 0.16
				end
			end
		end
	end
	-- between them: a tall mirror and the lamps
	box(0, 7.4, Z - 0.06, 3.5, 5.6, 0.2, WOOD_DARK)
	box(0, 7.4, Z - 0.16, 3.16, 5.26, 0.1, BRASS)
	box(0, 7.4, Z - 0.2, 2.96, 5.06, 0.1, Color3.fromRGB(116, 132, 132))
	box(-0.5, 7.9, Z - 0.26, 0.5, 4, 0.02, Color3.fromRGB(136, 151, 150))
	box(0.15, 7.6, Z - 0.26, 0.16, 4.4, 0.02, Color3.fromRGB(136, 151, 150))
	for _, side in { -1, 1 } do
		box(side * 2.7, 9.4, Z - 0.2, 0.3, 0.7, 0.4, BRASS)
		box(side * 2.7, 9.55, Z - 0.65, 0.12, 0.12, 0.8, BRASS)
		box(side * 2.7, 9.2, Z - 1, 0.5, 0.7, 0.5, Color3.fromRGB(255, 232, 190), true)
		box(side * 2.7, 9.62, Z - 1, 0.7, 0.14, 0.7, BRASS)
		box(side * 2.7, 8.78, Z - 1, 0.6, 0.12, 0.6, BRASS)
	end
	-- a tailor's dummy and a trunk, out of the figure's way
	box(-6.3, F + 1.2, 3.4, 0.14, 2.5, 0.14, WOOD_DARK)
	box(-6.3, F + 0.08, 3.4, 1.4, 0.14, 0.24, WOOD_DARK)
	box(-6.3, F + 0.08, 3.4, 0.24, 0.14, 1.4, WOOD_DARK)
	box(-6.3, F + 3.3, 3.4, 1.7, 1.9, 0.9, CLOTH[4])
	box(-6.3, F + 3.75, 2.92, 0.5, 1, 0.06, C.cream)
	box(-6.3, F + 4.4, 3.4, 0.5, 0.34, 0.5, WOOD)
	box(6.4, F + 0.8, 3.7, 3, 1.5, 1.7, WOOD)
	box(6.4, F + 1.66, 3.7, 3.1, 0.26, 1.8, WOOD_DARK)
	for _, x in { 5.2, 7.6 } do
		box(x, F + 0.86, 3.68, 0.2, 1.72, 1.86, BRASS)
	end
	box(6.4, F + 1.3, 2.8, 0.4, 0.36, 0.1, BRASS)
	m.Parent = parent
	return m
end

return ShopSet

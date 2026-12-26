--!strict
-- What the emote "Edit" is built of: matte blocks, rounds and soft light spots, collected into a Piece that is moved as a
-- whole (BulkMoveTo). No textures except our own soft glow, tinted: a set must look right without it too.
-- Offsets are in the space of the piece: x right, y up, z toward the viewer.

local Workspace = game:GetService("Workspace")

local AssetIds = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("AssetIds"))

local EditParts = {}
EditParts.__index = EditParts

export type Piece = typeof(setmetatable(
	{} :: { parts: { BasePart }, offsets: { CFrame }, frames: { CFrame }, folder: Folder, scale: number, shade: boolean },
	EditParts
))

local PLASTIC = Enum.Material.SmoothPlastic
local LIE = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder's axis is x: this stands it up
local FACE = CFrame.Angles(0, math.rad(90), 0) -- and this turns it to the viewer
local AWAY = CFrame.new(0, -400, 0)

function EditParts.color(hex: string): Color3
	return Color3.fromHex(hex)
end

-- `shade` = its parts cast shadows. `scale` = everything in it is this many times bigger.
function EditParts.new(name: string, scale: number?, shade: boolean?): Piece
	local folder = Instance.new("Folder")
	folder.Name = name
	return setmetatable({ parts = {}, offsets = {}, frames = {}, folder = folder, scale = scale or 1, shade = shade == true }, EditParts)
end

function EditParts.add(self: Piece, className: string, size: Vector3, color: Color3, at: CFrame): BasePart
	local p = Instance.new(className) :: BasePart
	local k = self.scale
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = self.shade
	p.Material = PLASTIC
	p.Color = color
	p.Size = size * k
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = AWAY
	p.Parent = self.folder
	table.insert(self.parts, p)
	table.insert(self.offsets, CFrame.new(at.Position * k) * at.Rotation)
	return p
end

function EditParts.box(self: Piece, w: number, h: number, d: number, color: Color3, at: CFrame): BasePart
	return self:add("Part", Vector3.new(w, h, d), color, at)
end

-- A cylinder: standing (axis up), or facing the viewer.
function EditParts.drum(self: Piece, r: number, h: number, color: Color3, at: CFrame, facing: boolean?): BasePart
	local p = self:add("Part", Vector3.new(h, r * 2, r * 2), color, at * (if facing then FACE else LIE)) :: Part
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- An ellipsoid, by its three radii.
function EditParts.ball(self: Piece, rx: number, ry: number, rz: number, color: Color3, at: CFrame): BasePart
	local p = self:add("Part", Vector3.new(rx, ry, rz) * 2, color, at)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- A flat heart, `s` wide: a turned block and two rounds.
function EditParts.heart(self: Piece, s: number, depth: number, color: Color3, at: CFrame)
	local a = s * 0.5858
	local low = -0.12 * s
	self:box(a, a, depth, color, at * CFrame.new(0, low, 0) * CFrame.Angles(0, 0, math.rad(45)))
	for _, side in { -1, 1 } do
		self:drum(a / 2, depth, color, at * CFrame.new(side * a * 0.35355, low + a * 0.35355, 0), true)
	end
end

-- A star of five points facing the viewer, `r` to its tips and `inner` of that to its notches.
function EditParts.star(self: Piece, r: number, inner: number, depth: number, color: Color3, at: CFrame)
	local notch = r * inner
	local half, tall = notch * math.sin(math.rad(36)), r - notch * math.cos(math.rad(36))
	local mid = r - tall / 2
	for i = 0, 4 do
		local arm = at * CFrame.Angles(0, 0, math.rad(-72 * i))
		-- a wedge slopes along its z: two of them, back to back, make the point
		for _, side in { -1, 1 } do
			self:add("WedgePart", Vector3.new(depth, tall, half), color, arm * CFrame.new(side * half / 2, mid, 0) * CFrame.Angles(0, math.rad(-90 * side), 0))
		end
	end
	self:drum(notch, depth, color, at, true)
end

-- A soft spot of colour, `w` by `h`, facing the viewer.
function EditParts.glow(self: Piece, x: number, y: number, z: number, w: number, h: number, color: Color3, alpha: number): BasePart
	local p = self:add("Part", Vector3.new(w, h, 0.05), color, CFrame.new(x, y, z))
	p.Transparency = 1
	p.CastShadow = false
	local d = Instance.new("Decal")
	d.Texture = AssetIds.Particles.Glow
	d.Color3 = color
	d.Transparency = 1 - alpha
	d.Face = Enum.NormalId.Back
	d.Parent = p
	return p
end

-- A painted wall from height `low` to `high`: its colours run from the top one to the bottom one in fine steps.
-- stops = { { height, colour }, ... } from the top down.
function EditParts.wash(self: Piece, wide: number, low: number, high: number, z: number, stops: { { any } }, steps: number?): (number) -> Color3
	local n = steps or 22
	local function at(y: number): Color3
		if y >= stops[1][1] then
			return stops[1][2]
		end
		for i = 2, #stops do
			local a, b = stops[i - 1], stops[i]
			if y >= b[1] then
				return (b[2] :: Color3):Lerp(a[2], (y - b[1]) / (a[1] - b[1]))
			end
		end
		return stops[#stops][2]
	end
	local tall = (high - low) / n
	for i = 1, n do
		local y = low + (i - 0.5) * tall
		self:box(wide, tall + 0.02, 0.4, at(y), CFrame.new(0, y, z - 0.2))
	end
	return at
end

-- Moves the whole piece.
function EditParts.place(self: Piece, at: CFrame)
	local frames, offsets = self.frames, self.offsets
	if not self.folder:IsDescendantOf(Workspace) then -- in a ViewportFrame there is no bulk move
		for i, p in self.parts do
			p.CFrame = at * offsets[i]
		end
		return
	end
	for i, offset in offsets do
		frames[i] = at * offset
	end
	Workspace:BulkMoveTo(self.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

function EditParts.show(self: Piece, parent: Instance?)
	if self.folder.Parent ~= parent then
		self.folder.Parent = parent
	end
end

function EditParts.destroy(self: Piece)
	self.folder:Destroy()
	table.clear(self.parts)
end

return EditParts

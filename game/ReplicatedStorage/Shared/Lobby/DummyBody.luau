--!strict
-- The test dummy of "Gráficos avançados" in his hero clothes: matte blocks only, the same as docs/animacoes/
-- graficos_boneco.js, and the game's own mantle (HeroRigs.Magnet) dyed red. Six groups follow six part places; the face
-- is blocks too. Client only, made when the screen opens. Offsets are in the space of each R6 part: x right, y up, front -z.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = script.Parent.Parent
local CapeNet = require(Shared:WaitForChild("Combat"):WaitForChild("CapeNet"))
local CapeSim = require(Shared:WaitForChild("Combat"):WaitForChild("CapeSim"))

local DummyBody = {}

export type Places = { [string]: CFrame } -- T, H, RA, LA, RL, LL: the middle of each part, in the world
export type Face = { [string]: number }

local D = math.rad
local function hex(s: string): Color3
	return Color3.fromHex(s)
end
local SKIN, SEAM, SUIT, FOLD, RED = hex("c9b083"), hex("6f5f44"), hex("42596a"), hex("334856"), hex("96392e")
local DARK, PLATE, SOLE, CREAM = hex("24282b"), hex("33393d"), hex("15181a"), hex("ddd5c1")
local BRASS, BLACK, LENS, BROW, MOUTH = hex("a98a4e"), hex("121416"), hex("e9e2d0"), hex("5c1f19"), hex("260e0c")
local CAPE = hex("a03c30")

DummyBody.PARTS = { "T", "H", "RA", "LA", "RL", "LL" }
DummyBody.HALF = { T = Vector3.new(1, 1, 0.5), H = Vector3.new(0.6, 0.6, 0.6), RA = Vector3.new(0.5, 1, 0.5), LA = Vector3.new(0.5, 1, 0.5), RL = Vector3.new(0.5, 1, 0.5), LL = Vector3.new(0.5, 1, 0.5) }

type Block = { w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, turn: Vector3?, round: boolean? }
local function b(w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, turn: Vector3?): Block
	return { w = w, h = h, d = d, x = x, y = y, z = z, color = color, turn = turn }
end
-- a standing drum of radius r
local function drum(r: number, h: number, y: number, color: Color3): Block
	return { w = r * 2, h = h, d = r * 2, x = 0, y = y, z = 0, color = color, round = true }
end

-- The mark of the crash tests, two dark quarters and two light ones, on the side (x) or on the front (z) of a part.
local function mark(list: { Block }, axis: string, s: number, size: number, x: number, y: number, z: number)
	local h = size / 2
	for _, i in { -1, 1 } do
		for _, k in { -1, 1 } do
			local c = if i * k > 0 then BLACK else CREAM
			table.insert(list, if axis == "x" then b(0.05, h, h, x, y + i * h / 2, z + k * h / 2 * s, c) else b(h, h, 0.05, x + k * h / 2 * s, y + i * h / 2, z, c))
		end
	end
end

local function arm(s: number): { Block }
	local list = {
		b(1, 0.5, 1, 0, 0.75, 0, SUIT), b(1.02, 0.09, 1.02, 0, 0.47, 0, FOLD), b(1, 0.62, 1, 0, 0.13, 0, SUIT),
		b(1.12, 0.14, 1.12, 0, -0.2, 0, CREAM), b(1.09, 0.16, 1.09, 0, -0.33, 0, RED), -- cuff
		b(1.04, 0.6, 1.04, 0, -0.68, 0, DARK), b(0.18, 0.34, 0.7, s * 0.5, -0.62, 0, PLATE), b(0.14, 0.3, 0.36, -s * 0.53, -0.72, -0.22, PLATE),
	}
	for _, z in { -0.33, -0.11, 0.11, 0.33 } do
		table.insert(list, b(0.9, 0.12, 0.17, 0, -0.97, z, PLATE)) -- knuckles
	end
	mark(list, "x", s, 0.44, s * 0.5, 0.74, 0)
	return list
end
local function leg(s: number): { Block }
	return {
		b(1, 0.78, 1, 0, 0.6, 0, SUIT), b(1.02, 0.08, 1.02, 0, 0.2, 0, FOLD), b(1, 0.34, 1, 0, 0, 0, SUIT),
		b(0.16, 0.74, 0.5, s * 0.47, 0.6, 0, FOLD), b(0.7, 0.46, 0.14, 0, 0.04, -0.5, CREAM), b(0.5, 0.1, 0.16, 0, 0.04, -0.53, hex("b9af98")), -- knee pad
		b(1.12, 0.13, 1.12, 0, -0.26, 0, CREAM), b(1.09, 0.13, 1.09, 0, -0.38, 0, RED),
		b(1.05, 0.46, 1.05, 0, -0.64, 0, DARK), b(1.02, 0.22, 0.3, 0, -0.78, -0.55, PLATE), b(1.09, 0.13, 1.32, 0, -0.935, -0.1, SOLE),
		b(0.5, 0.05, 0.06, 0, -0.62, -0.54, hex("4a5156")), b(0.5, 0.05, 0.06, 0, -0.48, -0.54, hex("4a5156")),
	}
end
local function torso(): { Block }
	local list = {
		b(2, 1.1, 1, 0, 0.4, 0, SUIT), b(1.998, 0.56, 0.998, 0, -0.42, 0, SUIT), b(2.02, 0.3, 1.02, 0, -0.85, 0, RED), -- trunks
		b(2.08, 0.2, 1.1, 0, -0.66, 0, DARK), b(0.52, 0.32, 0.1, 0, -0.66, -0.57, BRASS),
		b(0.3, 0.26, 0.14, -0.72, -0.67, -0.56, PLATE), b(0.3, 0.26, 0.14, 0.72, -0.67, -0.56, PLATE),
		drum(0.34, 0.2, 1.06, SEAM), -- neck
	}
	mark(list, "z", 1, 0.22, 0, -0.66, -0.62)
	mark(list, "z", 1, 0.5, 0, -0.16, -0.66)
	return list
end
local function head(): { Block }
	local list = {
		drum(0.606, 0.03, -0.38, SEAM), -- the seam of the two halves
		drum(0.636, 0.4, 0.14, RED), -- mask
		b(0.24, 0.22, 0.14, 0, 0.13, 0.65, RED), b(0.16, 0.5, 0.07, -0.16, -0.12, 0.7, RED, Vector3.new(-14, 0, -18)), b(0.16, 0.42, 0.07, 0.15, -0.09, 0.71, RED, Vector3.new(-20, 0, 22)), -- its knot
		b(0.17, 0.06, 0.17, 0, 0.6, 0, SEAM), b(0.11, 0.06, 0.11, 0, 0.65, 0, BRASS), -- the ring they hang him by
	}
	for _, s in { -1, 1 } do
		mark(list, "x", s, 0.26, s * 0.59, -0.12, 0.02)
	end
	return list
end

export type Dummy = {
	folder: Folder,
	hits: { [BasePart]: string },
	cape: MeshPart?,
	place: (at: Places) -> (),
	face: (f: Face) -> (),
	flow: (dt: number, at: Places, air: Vector3, floor: number, quality: string) -> (),
	settle: (at: Places) -> (),
	shade: (on: boolean) -> (),
	destroy: () -> (),
}

local function plain(name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

function DummyBody.new(parent: Instance): Dummy
	local folder = Instance.new("Folder")
	folder.Name = "Dummy"
	local parts: { BasePart } = {}
	local owner: { string } = {}
	local offsets: { CFrame } = {}
	local frames: { CFrame } = {}
	local function add(part: BasePart, name: string, at: CFrame): number
		part.Parent = folder
		table.insert(parts, part)
		table.insert(owner, name)
		table.insert(offsets, at)
		return #parts
	end
	for name, list in { T = torso(), H = head(), RA = arm(1), LA = arm(-1), RL = leg(1), LL = leg(-1) } do
		for _, k in list do
			local p = plain(name)
			p.Color = k.color
			local at = CFrame.new(k.x, k.y, k.z)
			if k.turn then
				at *= CFrame.Angles(D(k.turn.X), D(k.turn.Y), D(k.turn.Z))
			end
			if k.round then
				p.Shape = Enum.PartType.Cylinder
				p.Size = Vector3.new(k.h, k.w, k.d)
				at *= CFrame.Angles(0, 0, D(90))
			else
				p.Size = Vector3.new(k.w, k.h, k.d)
			end
			add(p, name, at)
		end
	end
	local skull = plain("H")
	skull.Color = SKIN
	skull.Size = Vector3.new(2, 1, 1)
	local round = Instance.new("SpecialMesh")
	round.MeshType = Enum.MeshType.Head
	round.Scale = Vector3.new(1.2, 1.2, 1.2)
	round.Parent = skull
	add(skull, "H", CFrame.identity)

	-- the face: two lenses with their balls and brows, and a mouth of five pieces along the curve of the head
	local eyes = {}
	for _, s in { -1, 1 } do
		local lens, ball, brow = plain("Lens"), plain("Ball"), plain("Brow")
		lens.Color, ball.Color, brow.Color = LENS, BLACK, BROW
		lens.Size, ball.Size, brow.Size = Vector3.new(0.27, 0.27, 0.05), Vector3.new(0.12, 0.16, 0.05), Vector3.new(0.34, 0.075, 0.09)
		table.insert(eyes, {
			s = s, lens = lens, ball = ball,
			at = CFrame.new(s * 0.232, 0.14, -0.598) * CFrame.Angles(0, D(-s * 21), 0),
			iLens = add(lens, "H", CFrame.identity), iBall = add(ball, "H", CFrame.identity), iBrow = add(brow, "H", CFrame.identity),
		})
	end
	local lips = {}
	for i = -2, 2 do
		local p = plain("Lip")
		p.Color = MOUTH
		p.Size = Vector3.new(0.096, 0.05, 0.04)
		table.insert(lips, { i = i, part = p, n = add(p, "H", CFrame.identity) })
	end

	-- what the finger finds: six plain boxes
	local hits: { [BasePart]: string } = {}
	for name, half in DummyBody.HALF do
		local p = plain("Hit" .. name)
		p.Transparency = 1
		p.CastShadow = false
		p.CanQuery = true
		p.Size = half * 2.16
		hits[p] = name
		add(p, name, CFrame.identity)
	end
	for _, p in parts do
		p.CastShadow = p.Transparency < 1 and p.Size.Magnitude > 0.5
	end

	-- the cape: the one of the game, moved by its own bones
	local cape: MeshPart? = nil
	local bones: { Bone } = {}
	local hold = CFrame.new(CapeNet.CENTRE)
	local rigs = ReplicatedStorage:FindFirstChild("HeroRigs")
	local magnet = rigs and rigs:FindFirstChild("Magnet")
	local mantle = magnet and magnet:FindFirstChild("Mantle")
	if mantle and mantle:IsA("MeshPart") then
		local copy = mantle:Clone()
		for _, tag in copy:GetTags() do
			copy:RemoveTag(tag) -- CapeController would take it for a cape of the city
		end
		for _, d in copy:GetChildren() do
			if d:IsA("JointInstance") then
				d:Destroy()
			end
		end
		copy.Color = CAPE
		copy.Anchored = true
		copy.CanCollide, copy.CanQuery, copy.CanTouch = false, false, false
		copy.Parent = folder
		for n = CapeNet.COLS * CapeNet.PINNED + 1, #CapeNet.REST do
			local bone = copy:FindFirstChild(`Cape{n}`, true)
			if bone and bone:IsA("Bone") then
				table.insert(bones, bone)
			end
		end
		cape = copy
	end
	local sim = CapeSim.new()
	local into: { CFrame } = {}
	local stiff = 0
	local blocks: { CapeSim.Block } = {}
	for _, name in { "T", "RA", "LA", "RL", "LL" } do
		table.insert(blocks, { cf = CFrame.identity, half = DummyBody.HALF[name] })
	end
	folder.Parent = parent

	return {
		folder = folder,
		hits = hits,
		cape = cape,
		place = function(at: Places)
			for i, offset in offsets do
				frames[i] = at[owner[i]] * offset
			end
			Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end,
		face = function(f: Face)
			local say, smile = math.max(0, f.say), f.smile
			local bend = smile * (1 - 0.55 * say)
			for _, l in lips do
				local i = l.i
				local tall = 0.042 + say * 0.17 * (1 - i * i * 0.15)
				local y = -0.27 + bend * (i * i - 1.6) * 0.017 + math.max(0, smile) * say * (0.212 - tall) / 2 -- laughing, the upper edge stays straight
				local a = D(i * 7.6)
				l.part.Size = Vector3.new(0.096, tall, 0.04)
				offsets[l.n] = CFrame.new(math.sin(a) * 0.603, y, -math.cos(a) * 0.603) * CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, math.atan(bend * i * 0.43) * (1 - say))
			end
			local open = math.max(0.07, f.open)
			for _, e in eyes do
				e.lens.Size = Vector3.new(0.27, 0.27 * open, 0.05)
				e.ball.Size = Vector3.new(0.12, 0.16 * open, 0.05)
				offsets[e.iLens] = e.at
				offsets[e.iBall] = e.at * CFrame.new(f.x * 0.065, f.y * 0.05 * open, -0.018)
				offsets[e.iBrow] = CFrame.new(e.s * 0.235, 0.345 + f.lift * 0.09, -0.606) * CFrame.Angles(0, D(-e.s * 21), 0) * CFrame.Angles(0, 0, D(-e.s * f.brow))
			end
		end,
		-- `quality`: "Simple" hardens the cape little by little, "Detailed" gives it folds
		flow = function(dt: number, at: Places, air: Vector3, floor: number, quality: string)
			for i, name in { "T", "RA", "LA", "RL", "LL" } do
				blocks[i].cf = at[name]
			end
			stiff = math.clamp(stiff + (if quality == "Simple" then dt else -dt) * 3.2, 0, 1)
			local fine = quality == "Detailed"
			CapeSim.step(sim, dt, at.T, blocks, air, floor, if fine then CapeSim.FEEL.fine else nil)
			CapeSim.pose(sim, into, fine, stiff * stiff * (3 - 2 * stiff))
			if cape then
				cape.CFrame = at.T * hold
				for i, bone in bones do
					bone.Transform = into[i] or CFrame.identity
				end
			end
		end,
		settle = function(at: Places)
			CapeSim.reset(sim, at.T)
			stiff = 0
		end,
		shade = function(on: boolean)
			for _, p in parts do
				p.CastShadow = on and p.Transparency < 1 and p.Size.Magnitude > 0.5
			end
			if cape then
				cape.CastShadow = on
			end
		end,
		destroy = function()
			folder:Destroy()
		end,
	}
end

return DummyBody

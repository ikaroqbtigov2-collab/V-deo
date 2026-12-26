--!strict
-- What the emote "Edit" puts round a body: bass, microphone, strawberry and star in the hands, the cloth in the wind, the
-- hearts. Used on the stage of whoever dances (EditStage) and on the bodies of the others in the world (EditController).
-- Client only. The body is posed by whoever owns it; step() only follows its parts.

local Workspace = game:GetService("Workspace")

local EditParts = require(script.Parent:WaitForChild("EditParts"))
local EditScript = require(script.Parent:WaitForChild("EditScript"))

local EditKit = {}

export type Body = { model: Model, scale: number, forward: number } -- forward: a round head pushes the star this much ahead
export type Kit = { step: (body: Body, t: number, floor: CFrame, yaw: number) -> (), destroy: () -> () }

local hex = EditParts.color
local AWAY = CFrame.new(0, -400, 0)
local D = math.rad
local STARS = { [0] = hex("#d9ad3a"), hex("#a58bc4"), hex("#7c4a35") }

-- Instruments and hand props, built round their handle -------------------------------------------------

local TOOLS: { [string]: (EditParts.Piece, Color3?) -> () } = {}

function TOOLS.guitar(b, tone)
	local wood, dark, pale, neck = tone or hex("#7d2f2a"), hex("#2a2320"), hex("#d9cfb8"), hex("#7c5a3a")
	local T = CFrame.Angles(0, 0, D(-22))
	local function box(w: number, h: number, d: number, c: Color3, x: number, y: number, z: number, turn: number?)
		b:box(w, h, d, c, T * CFrame.new(x, y, z) * CFrame.Angles(0, 0, D(turn or 0)))
	end
	b:drum(0.62, 0.26, wood, T * CFrame.new(0.35, -0.05, 0), true)
	b:drum(0.5, 0.26, wood, T * CFrame.new(-0.42, 0.02, 0), true)
	box(0.7, 0.8, 0.25, wood, 0, 0, 0)
	box(0.5, 0.3, 0.25, wood, -0.72, 0.42, 0, 24)
	box(0.42, 0.26, 0.25, wood, -0.66, -0.42, 0, -24)
	box(0.62, 0.42, 0.03, pale, 0.12, -0.18, -0.15)
	box(0.14, 0.4, 0.06, dark, 0.42, 0, -0.16)
	box(0.12, 0.36, 0.06, dark, -0.16, 0, -0.16)
	box(2.5, 0.17, 0.14, neck, -1.75, 0.02, -0.06)
	box(2.5, 0.13, 0.03, dark, -1.75, 0.02, -0.14)
	for i = 0, 8 do
		box(0.05, 0.15, 0.05, pale, -0.75 - i * 0.25, 0.02, -0.14)
	end
	box(0.55, 0.26, 0.12, wood, -3.2, 0.06, -0.05)
	for i = 0, 3 do
		box(0.05, 0.1, 0.05, pale, -3.02 - i * 0.12, 0.24, -0.05)
	end
end

function TOOLS.bass(b)
	TOOLS.guitar(b, hex("#c9bfa6"))
end

function TOOLS.drums(b)
	local shell, skin, steel, brass = hex("#5f2a2c"), hex("#e4ddcd"), hex("#8d9296"), hex("#b99a4e")
	local function tom(r: number, h: number, x: number, y: number, z: number)
		b:drum(r, h, shell, CFrame.new(x, y, z))
		b:drum(r * 0.98, 0.05, skin, CFrame.new(x, y + h / 2 + 0.01, z))
		for i = 0, 5 do
			b:box(0.05, h * 0.8, 0.05, steel, CFrame.new(x + math.sin(i * 1.05) * r, y, z + math.cos(i * 1.05) * r))
		end
	end
	local function plate(x: number, y: number, z: number, lean: number)
		b:box(0.06, y, 0.06, steel, CFrame.new(x, y / 2, z))
		b:drum(0.72, 0.05, brass, CFrame.new(x, y, z) * CFrame.Angles(D(lean), 0, D(lean / 2)))
	end
	b:drum(1.15, 0.95, shell, CFrame.new(0, 1.15, -2.1), true)
	b:drum(1.08, 0.06, skin, CFrame.new(0, 1.15, -2.6), true)
	tom(0.52, 0.5, -0.6, 2.5, -1.9)
	tom(0.52, 0.5, 0.6, 2.5, -1.9)
	tom(0.6, 0.4, 1.55, 1.75, -1.2)
	tom(0.7, 0.95, -1.6, 1.2, -1.1)
	plate(1.9, 3.5, -2, -14)
	plate(-1.95, 3.7, -1.9, -16)
end

function TOOLS.organ(b)
	local wood, top, white, black = hex("#5d3524"), hex("#3f2419"), hex("#e9e3d5"), hex("#1d1a19")
	b:box(3.7, 1.35, 1.3, wood, CFrame.new(0, 1.55, -1.95))
	b:box(3.9, 0.16, 1.5, top, CFrame.new(0, 2.28, -1.95))
	b:box(3.4, 0.1, 0.5, white, CFrame.new(0, 2.4, -1.5))
	for i = 0, 13 do
		if i % 7 ~= 2 and i % 7 ~= 6 then
			b:box(0.1, 0.08, 0.28, black, CFrame.new(-1.5 + i * 0.23, 2.47, -1.62))
		end
	end
	b:box(3.5, 0.5, 0.5, wood, CFrame.new(0, 2.6, -2.35))
	b:box(0.25, 1.5, 0.9, top, CFrame.new(-1.6, 0.75, -1.95))
	b:box(0.25, 1.5, 0.9, top, CFrame.new(1.6, 0.75, -1.95))
	b:box(3.1, 0.1, 0.5, top, CFrame.new(0, 0.55, -1.95))
end

function TOOLS.mic(b)
	b:drum(0.12, 1, hex("#26292c"), CFrame.new(0, 0.1, 0))
	b:drum(0.16, 0.09, hex("#8f9599"), CFrame.new(0, 0.62, 0))
	b:ball(0.24, 0.24, 0.24, hex("#62696d"), CFrame.new(0, 0.82, 0))
end

function TOOLS.stand(b)
	b:drum(0.55, 0.07, hex("#26292c"), CFrame.new(0, 0.04, 0))
	b:box(0.07, 3.6, 0.07, hex("#3a3f42"), CFrame.new(0, 1.85, 0))
	local head = CFrame.new(0, 3.75, 0.1) * CFrame.Angles(D(-62), 0, 0)
	b:drum(0.11, 0.7, hex("#26292c"), head)
	b:ball(0.22, 0.22, 0.22, hex("#62696d"), head * CFrame.new(0, 0.45, 0))
end

function TOOLS.berry(b)
	local red = hex("#a92b2c")
	b:ball(0.31, 0.42, 0.31, red, CFrame.new(0, -0.06, 0))
	for i = 0, 4 do
		local a = i * 1.257
		b:box(0.13, 0.05, 0.3, hex("#4c7a3a"), CFrame.Angles(0, a, 0) * CFrame.new(0, 0.31, 0.15) * CFrame.Angles(D(18), 0, 0))
	end
	for i = 0, 15 do
		local y = 0.14 - i % 4 * 0.14
		b:box(0.05, 0.07, 0.05, hex("#e3c06a"), CFrame.Angles(0, i * 2.4, 0) * CFrame.new(0, y, 0.31 * math.sqrt(1 - ((y + 0.06) / 0.42) ^ 2) - 0.012))
	end
end

function TOOLS.star(b)
	b:star(0.49, 0.5, 0.16, STARS[0], CFrame.identity)
end

-- One instrument, `scale` times its size. Whoever asks for it places and destroys it.
function EditKit.tool(name: string, scale: number): EditParts.Piece
	local piece = EditParts.new(name, scale, true)
	TOOLS[name](piece)
	return piece
end

function EditKit.color(piece: EditParts.Piece, kind: number)
	for _, p in piece.parts do
		p.Color = STARS[kind] or STARS[0]
	end
end

-- Where a prop goes: the bass hangs on the chest; the rest is where the hand ends, turned with the head.
function EditKit.hold(name: string, arm: string, body: Body): CFrame?
	local model, k = body.model, body.scale
	local limb, head = model:FindFirstChild(arm), model:FindFirstChild("Head")
	if limb == nil or head == nil or not limb:IsA("BasePart") or not head:IsA("BasePart") then
		return nil
	end
	if arm == "Torso" then
		return limb.CFrame * CFrame.new(0.1 * k, -0.55 * k, -0.8 * k)
	end
	local hand = limb.CFrame * Vector3.new(0, -limb.Size.Y / 2, 0)
	local look = head.CFrame.Rotation
	if name == "mic" then -- from the hand to the mouth
		local up = (head.Position + look * Vector3.new(0, -0.2, -0.95) * k - hand).Unit
		local side = up:Cross(look.LookVector)
		side = if side.Magnitude > 0.05 then side.Unit else look.RightVector
		return CFrame.fromMatrix(hand + up * 0.15 * k, side, up)
	elseif name == "star" then
		local ahead = Vector3.new(0.15, 0.62, -1) * body.forward
		return CFrame.new(hand + look * (Vector3.new(0.3, 0.74, -0.12) * k + ahead)) * look
	end
	return CFrame.new(hand + look * Vector3.new(0, 0.5, -0.05) * k) * look
end

-- Hearts and cloth -------------------------------------------------------------------------------------

type Pool = { kind: string, list: { { { BasePart } } }, size: { { number } } }

local function flat(shape: string, color: Color3, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	p.Size = Vector3.one
	p.CFrame = AWAY
	-- meshes scale without touching the part: the size changes on every frame
	local mesh: DataModelMesh
	if shape == "block" then
		mesh = Instance.new("BlockMesh")
	else
		local special = Instance.new("SpecialMesh")
		special.MeshType = if shape == "round" then Enum.MeshType.Cylinder elseif shape == "wedge" then Enum.MeshType.Wedge else Enum.MeshType.Sphere
		mesh = special
	end
	mesh.Name = "Mesh"
	mesh.Parent = p
	p.Parent = parent
	return p
end

local SHAPES = { heart = { "block", "round", "round" }, dash = { "block" }, spark = { "ball", "ball" } }
local SAME = 0.015 -- studs
local FACING = CFrame.Angles(0, D(90), 0)
local QUARTER = CFrame.Angles(0, 0, D(45))

-- `share` (0 to 1) = how many of the hearts and how fine the cloth.
function EditKit.new(parent: Instance, share: number): Kit
	local folder = Instance.new("Folder")
	folder.Name = "EditKit"
	folder.Parent = parent
	local bits: { EditScript.Bit } = {}
	local pools: { [string]: { { BasePart } } } = { heart = {}, dash = {}, spark = {} }
	local used = { heart = 0, dash = 0, spark = 0 }
	local tools: { [string]: EditParts.Piece } = {}
	local parts: { BasePart }, frames: { CFrame } = {}, {}

	-- the cloth: a sheet of flat triangles, each made of two wedges back to back
	local NU, NV = math.floor(6 + 6 * share), math.floor(3 + 2 * share)
	local cells: { BasePart } = {}
	local points: { Vector3 } = table.create((NU + 1) * (NV + 1), Vector3.zero)
	local sheet = false

	local meshes: { [BasePart]: DataModelMesh } = {}
	local scales: { [BasePart]: Vector3 } = {}
	local function put(p: BasePart, at: CFrame, scale: Vector3)
		table.insert(parts, p)
		table.insert(frames, at)
		local m = meshes[p]
		if m == nil then
			m = p:FindFirstChildWhichIsA("DataModelMesh") :: DataModelMesh
			meshes[p] = m
		end
		-- writing a size costs more than moving the part: only a change that shows is written
		local was = scales[p]
		if was == nil or math.abs(was.X - scale.X) > SAME or math.abs(was.Y - scale.Y) > SAME or math.abs(was.Z - scale.Z) > SAME then
			scales[p] = scale
			m.Scale = scale
		end
	end

	local function take(kind: string, color: number): { BasePart }
		local n = (used :: any)[kind] + 1;
		(used :: any)[kind] = n
		local item = pools[kind][n]
		if item == nil then
			item = {}
			for _, shape in (SHAPES :: any)[kind] do
				table.insert(item, flat(shape, EditScript.PINK[color], folder))
			end
			pools[kind][n] = item
		end
		if item[1].Color ~= EditScript.PINK[color] then
			for _, p in item do
				p.Color = EditScript.PINK[color]
			end
		end
		return item
	end

	local function hearts(t: number, field: CFrame, k: number)
		local before = table.clone(used)
		used.heart, used.dash, used.spark = 0, 0, 0
		local n = EditScript.bits(t, bits, share)
		for i = 1, n do
			local b = bits[i]
			local item = take(b.kind, b.color)
			local at = field * CFrame.new(b.x * k, b.y * k, b.z * k) * CFrame.Angles(0, 0, D(b.turn))
			local s = b.size * k
			if b.kind == "dash" then
				put(item[1], at, Vector3.new(b.long * k, s, 0.05 * k))
			elseif b.kind == "spark" then
				put(item[1], at, Vector3.new(s * 0.17, s, 0.05))
				put(item[2], at, Vector3.new(s, s * 0.17, 0.05))
			else -- a turned block and two rounds, like EditParts.heart
				local a, deep = s * 0.5858, math.max(0.05, s * 0.1)
				local low = at * CFrame.new(0, -0.12 * s, 0)
				put(item[1], low * QUARTER, Vector3.new(a, a, deep))
				put(item[2], low * CFrame.new(-a * 0.35355, a * 0.35355, 0) * FACING, Vector3.new(deep, a, a))
				put(item[3], low * CFrame.new(a * 0.35355, a * 0.35355, 0) * FACING, Vector3.new(deep, a, a))
			end
		end
		for kind, pool in pools do
			for i = (used :: any)[kind] + 1, before[kind] do
				for _, p in pool[i] do
					table.insert(parts, p)
					table.insert(frames, AWAY)
				end
			end
		end
	end

	-- One triangle, on wedges i and i + 1.
	local function facet(i: number, a: Vector3, b: Vector3, c: Vector3)
		local ab, ac, bc = b - a, c - a, c - b
		local d1, d2, d3 = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
		if d1 > d2 and d1 > d3 then -- the longest side lies between b and c
			a, c = c, a
		elseif d2 > d3 and d2 > d1 then
			a, b = b, a
		end
		ab, ac, bc = b - a, c - a, c - b
		local right = ac:Cross(ab)
		if right.Magnitude < 1e-5 then
			for k = i, i + 1 do
				table.insert(parts, cells[k])
				table.insert(frames, AWAY)
			end
			return
		end
		right = right.Unit
		local up, back = bc:Cross(right).Unit, bc.Unit
		local tall = math.abs(ab:Dot(up))
		put(cells[i], CFrame.fromMatrix((a + b) / 2, right, up, back), Vector3.new(0.012, tall + SAME, math.abs(ab:Dot(back)) + SAME))
		put(cells[i + 1], CFrame.fromMatrix((a + c) / 2, -right, up, -back), Vector3.new(0.012, tall + SAME, math.abs(ac:Dot(back)) + SAME))
	end

	local function wind(t: number, body: Body, floor: CFrame)
		local c = EditScript.cloth(t)
		if c == nil then
			if sheet then
				sheet = false
				for _, p in cells do
					table.insert(parts, p)
					table.insert(frames, AWAY)
				end
			end
			return
		end
		local right, left = body.model:FindFirstChild("Right Arm"), body.model:FindFirstChild("Left Arm")
		if right == nil or left == nil then
			return
		end
		sheet = true
		if #cells == 0 then
			for i = 1, NU * NV * 4 do
				cells[i] = flat("wedge", hex("#d3ccbe"), folder)
			end
		end
		local reach = Vector3.new(0, -0.9 * body.scale, 0)
		local r = floor:PointToObjectSpace((right :: BasePart).CFrame * reach)
		local l = floor:PointToObjectSpace((left :: BasePart).CFrame * reach)
		for j = 0, NV do
			for i = 0, NU do
				points[j * (NU + 1) + i + 1] = floor * EditScript.clothPoint(c, i / NU, j / NV, t, r, l)
			end
		end
		for j = 0, NV - 1 do
			for i = 0, NU - 1 do
				local a, b = points[j * (NU + 1) + i + 1], points[j * (NU + 1) + i + 2]
				local e, f = points[(j + 1) * (NU + 1) + i + 1], points[(j + 1) * (NU + 1) + i + 2]
				local first = (j * NU + i) * 4 + 1
				if (a - f):Dot(a - f) < (b - e):Dot(b - e) then -- cut along the shorter diagonal
					facet(first, a, b, f)
					facet(first + 2, a, f, e)
				else
					facet(first, a, b, e)
					facet(first + 2, b, f, e)
				end
			end
		end
	end

	return {
		-- `floor` = under the dancer, facing where the dancer faces; `yaw` = which way round the hearts look (0 = the front)
		step = function(body, t, floor, yaw)
			table.clear(parts)
			table.clear(frames)
			hearts(t, floor * CFrame.Angles(0, yaw + math.pi, 0), body.scale)
			wind(t, body, floor)
			if #parts > 0 then
				Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
			end
			local now = EditScript.props(t)
			for name, piece in tools do
				local on = false
				for _, p in now do
					on = on or p.name == name
				end
				if not on then
					piece:show(nil)
				end
			end
			for _, p in now do
				local piece = tools[p.name]
				if piece and piece.scale ~= body.scale then
					piece:destroy()
					piece = nil :: any
				end
				if piece == nil then
					piece = EditKit.tool(p.name, body.scale)
					tools[p.name] = piece
				end
				local at = EditKit.hold(p.name, p.arm, body)
				if at then
					piece:show(folder)
					if p.name == "star" and piece.parts[1].Color ~= STARS[p.kind] then
						EditKit.color(piece, p.kind)
					end
					piece:place(at)
				end
			end
		end,
		destroy = function()
			for _, piece in tools do
				piece:destroy()
			end
			folder:Destroy()
		end,
	}
end

return EditKit

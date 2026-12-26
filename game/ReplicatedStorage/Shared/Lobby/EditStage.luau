--!strict
-- The stage of the emote "Edit", for the screen of whoever dances: a copy of their own body, the cast, thirteen sets and
-- the camera of each shot. It stands far above the city and exists on this client only; everybody else sees the real body
-- dance. Like VariantEntrance, a function of the time: show(t) puts everything in its place and answers what the camera
-- does. The picture that comes in over the present one is drawn in a ViewportFrame, already in the pose it opens with.

local Shared = script.Parent.Parent
local CharacterBuilder = require(Shared:WaitForChild("Character"):WaitForChild("CharacterBuilder"))
local EmotePose = require(Shared:WaitForChild("Combat"):WaitForChild("EmotePose"))
local EditKit = require(script.Parent:WaitForChild("EditKit"))
local EditLight = require(script.Parent:WaitForChild("EditLight"))
local EditParts = require(script.Parent:WaitForChild("EditParts"))
local EditScript = require(script.Parent:WaitForChild("EditScript"))
local EditSets = require(script.Parent:WaitForChild("EditSets"))
local RigPreview = require(script.Parent:WaitForChild("RigPreview"))

local EditStage = {}

export type Look = { cf: CFrame, fov: number, dark: number, blur: number, next: EditScript.Next? }
export type Stage = {
	show: (t: number, aspect: number, calm: boolean) -> Look,
	draw: (view: ViewportFrame, shot: number, aspect: number) -> number, -- the next picture; how dark its corners are
	work: () -> boolean, -- builds one more thing ahead of time; false = all there
	destroy: () -> (),
}
type Actor = { rig: Model, posed: RigPreview.Posed, root: BasePart, body: EditKit.Body, tall: number, back: number, low: number, away: boolean }
type Room = { piece: EditParts.Piece, live: EditSets.Live?, at: CFrame? }

EditStage.SITE = CFrame.new(0, 1000, 0)
local AWAY = CFrame.new(0, -400, 0)
local D = math.rad
local CLIP = "edit"
local FPS = 60

-- Who dances round the player, the smallest first. back = studs the camera steps away for a bigger head, low = studs a
-- close shot looks lower, forward = studs a round head pushes the star ahead.
local CAST = { "PimFlare", "MysticBe", "Flare", "MagnetCharlie", "Comet" }
local FIT: { [string]: { number } } = { PimFlare = { 1.5, 0.4, 1.1 }, MysticBe = { 0.7, 0, 0 }, MagnetCharlie = { 1.3, 0, 0 } }
local PLAIN = { primary = Color3.fromRGB(90, 96, 100), secondary = Color3.fromRGB(60, 64, 68), accent = Color3.fromRGB(160, 160, 160) }

-- How high the head reaches over the floor, hair and hats that sit on it included (within reason).
function EditStage.top(rig: Model): number
	local root, head = rig:FindFirstChild("HumanoidRootPart") :: BasePart?, rig:FindFirstChild("Head") :: BasePart?
	if root == nil or head == nil then
		return 5.5
	end
	local ground = root.Position.Y - 3
	local mesh = head:FindFirstChildWhichIsA("SpecialMesh")
	local top = head.Position.Y + head.Size.Y / 2 * (if mesh and mesh.MeshType == Enum.MeshType.Head then mesh.Scale.Y else 1)
	for _, p in rig:GetChildren() do
		if p:IsA("BasePart") and p:GetAttribute("Costume") and (p.Position - head.Position).Magnitude < 1.6 then
			local cf, s = p.CFrame, p.Size
			local half = (math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z) / 2
			top = math.max(top, math.min(p.Position.Y + half, head.Position.Y + 1.5))
		end
	end
	return top - ground
end

-- Camera of shot i at time t, in the dancer's space (floor at 0, facing -z). Pure; tested against the page.
function EditStage.camera(i: number, t: number, aspect: number, fit: { tall: number, back: number, low: number }, calm: boolean?): (CFrame, number)
	local s, c = EditScript.SHOTS[i], EditScript.place(i, t)
	local group = #s.cast > 0
	local tall = fit.tall
	local at = Vector3.new(c.p.X * tall, c.p.Y * tall - (if c.d < 5 and not group then fit.low else 0), c.p.Z * (if group then 1 else tall))
	local a, up = D(c.a), D(c.up)
	local far = if group then c.d * math.max(tall, 0.95) else c.d * tall + fit.back
	local eye = at + Vector3.new(-math.sin(a) * math.cos(up), math.sin(up), -math.cos(a) * math.cos(up)) * far
	eye = Vector3.new(eye.X, math.max(0.3, eye.Y), eye.Z)
	local cf = CFrame.new(eye) * CFrame.Angles(0, if calm then 0 else D(-c.pan), 0) * CFrame.lookAt(eye, at).Rotation * CFrame.Angles(0, 0, D(c.roll))
	-- a narrow picture sees a little more, so the group still fits
	local fov = 2 * math.deg(math.atan(math.tan(D(EditScript.FOV) / 2) * math.max(1, 1.45 / aspect)))
	return cf, math.min(fov, 110)
end

local function base(i: number): number
	local s = EditScript.SHOTS[i]
	return (s.from.a + s.to.a) / 2
end

-- Where the dancer stands in the space of the set of shot i: the set always faces the camera.
local function spot(i: number): CFrame
	local s = EditScript.SHOTS[i]
	return CFrame.Angles(0, -(D(s.face or base(i)) + math.pi), 0)
end

-- One room with its people: the stage in the world, or the small one behind the next picture.
local function newRoom(parent: Instance, dress: (Model) -> (), own: string?, share: number, inView: boolean)
	local actors: { [number]: Actor } = {}
	local rooms: { [string]: Room } = {}
	local tools: { [string]: EditParts.Piece } = {}
	local open: string? = nil
	local kit = if inView then nil else EditKit.new(parent, share)
	local names: { string } = {}
	for _, name in CAST do
		if name ~= own and #names < 4 then
			table.insert(names, name)
		end
	end

	local function actor(slot: number): Actor
		local a = actors[slot]
		if a then
			return a
		end
		local name = if slot == 0 then own else names[slot]
		local rig: Model
		if slot == 0 then
			rig = CharacterBuilder.rig("Dancer", AWAY)
			dress(rig)
			for _, d in rig:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
				end
			end
		else
			rig = RigPreview.build(PLAIN, AWAY, nil, true, name)
		end
		local human = rig:FindFirstChildOfClass("Humanoid")
		if human then
			human.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			human.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		end
		local scale: number = rig:GetAttribute("BodyScale") or 1
		local top = EditStage.top(rig)
		local fit = if name then FIT[name] else nil
		a = {
			rig = rig,
			posed = RigPreview.poser(rig, AWAY),
			root = rig:FindFirstChild("HumanoidRootPart") :: BasePart,
			body = { model = rig, scale = scale, forward = if fit then fit[3] else 0 },
			tall = if scale == 1 then math.clamp((top - 0.35) / 5.15, 1, 1.25) else top / 5.15,
			back = if fit then fit[1] else 0,
			low = if fit then fit[2] else 0,
			away = true,
		}
		rig.Parent = parent
		actors[slot] = a
		return a
	end

	local function room(name: string): Room
		local r = rooms[name]
		if r == nil then
			local set = EditSets[name]
			local piece = EditParts.new(name, 1, false)
			-- what is past the painted wall: only a fast turn sees it
			for _, w in { { 400, 260, 0, 0, -58 }, { 200, 260, -110, 90, 20 }, { 200, 260, 110, -90, 20 } } do
				piece:box(w[1], w[2], 1, set.behind, CFrame.new(w[3], 20, w[5]) * CFrame.Angles(0, D(w[4]), 0))
			end
			local live = set.build(piece)
			r = { piece = piece, live = live, at = nil }
			rooms[name] = r
		end
		return r
	end

	local function tool(name: string, slot: number, scale: number): EditParts.Piece
		local key = `{name}{slot}`
		local p = tools[key]
		if p == nil then
			p = EditKit.tool(name, scale)
			tools[key] = p
		end
		return p
	end

	local out = {}

	-- `at` = the set in the world. Returns whoever dances in this shot.
	function out.arrange(i: number, t: number, at: CFrame): Actor
		local s = EditScript.SHOTS[i]
		if open ~= s.set then
			if open then
				local old = rooms[open]
				old.piece:show(nil)
				if old.live then
					old.live.piece:show(nil)
				end
			end
			open = s.set
		end
		local r = room(s.set)
		r.piece:show(parent)
		if r.at ~= at then
			r.at = at
			r.piece:place(at)
		end
		if r.live then
			r.live.step(t, t - s.t)
			r.live.piece:show(parent)
			r.live.piece:place(at)
		end

		local floor = at * spot(i)
		local lead = actor(s.who)
		local here: { [Actor]: boolean } = { [lead] = true }
		lead.away = false
		lead.root.CFrame = floor * CFrame.new(0, 3, 0)
		lead.posed.set(EmotePose.at(CLIP, t))
		local busy: { [string]: boolean } = {}
		for _, m in s.cast do
			local a = actor(m.slot)
			here[a] = true
			a.away = false
			local stand = floor * CFrame.new(m.x, m.up, m.z) * CFrame.Angles(0, D(m.turn), 0)
			a.root.CFrame = stand * CFrame.new(0, 3, 0)
			a.posed.set(EmotePose.at(m.role, t))
			local name = m.tool
			if name then
				local k = a.body.scale
				local p = tool(name, m.slot, if name == "guitar" or name == "bass" or k == 1 then k else k * 1.12)
				busy[`{name}{m.slot}`] = true
				p:show(parent)
				p:place(if name == "guitar" or name == "bass" then EditKit.hold(name, "Torso", a.body) or AWAY else stand)
			end
		end
		if s.set == "estudio" and #s.cast > 0 then -- the singer's microphone
			local k = lead.body.scale
			busy.stand0 = true
			local p = tool("stand", 0, k * 1.12)
			p:show(parent)
			p:place(floor * CFrame.new(0, 0, -1.75 * k) * CFrame.Angles(0, math.pi, 0))
		end
		if kit then
			kit.step(lead.body, t, floor, D(base(i)))
		else
			for _, prop in EditScript.props(t) do
				local p = tool(prop.name, 0, lead.body.scale)
				busy[`{prop.name}0`] = true
				p:show(parent)
				p:place(EditKit.hold(prop.name, prop.arm, lead.body) or AWAY)
			end
		end
		for key, p in tools do
			if not busy[key] then
				p:show(nil)
			end
		end
		for _, a in actors do
			if not here[a] and not a.away then
				a.away = true
				a.root.CFrame = AWAY
				a.posed.set(EmotePose.at(CLIP, 0))
			end
		end
		return lead
	end

	-- What to build before it is needed, in the order of the shots.
	function out.jobs(all: boolean): { () -> () }
		local list: { () -> () } = {}
		local seen: { [any]: boolean } = {}
		local function add(key: any, make: () -> ())
			if not seen[key] then
				seen[key] = true
				table.insert(list, make)
			end
		end
		for _, s in EditScript.SHOTS do
			if not all and s.by ~= "window" and s.by ~= "rise" then
				continue
			end
			add(s.who, function()
				actor(s.who)
			end)
			for _, m in s.cast do
				add(m.slot, function()
					actor(m.slot)
				end)
			end
			add(s.set, function()
				room(s.set)
			end)
		end
		return list
	end

	function out.destroy()
		if kit then
			kit.destroy()
		end
		for _, a in actors do
			a.rig:Destroy()
		end
		for _, p in tools do
			p:destroy()
		end
		for _, r in rooms do
			r.piece:destroy()
			if r.live then
				r.live.piece:destroy()
			end
		end
	end
	return out
end

-- `dress` puts the dancer's own looks on a plain body; `own` = the rig it wears, so nobody stands beside a twin.
-- `share` (0 to 1) = how many hearts; `view` = where the next picture is drawn (nil: pictures only cut).
function EditStage.new(parent: Instance, dress: (Model) -> (), own: string?, share: number, view: ViewportFrame?): Stage
	local folder = Instance.new("Folder")
	folder.Name = "EditStage"
	folder.Parent = parent
	local world = newRoom(folder, dress, own, share, false)
	local small = if view then newRoom(view, dress, own, 0, true) else nil
	local jobs = world.jobs(true)
	if small then
		for _, job in small.jobs(false) do
			table.insert(jobs, job)
		end
	end
	local nextJob = 1
	local lit, site = "", EditStage.SITE
	local drawn = 0

	return {
		show = function(t, aspect, calm)
			local p = EditScript.picture(t)
			local s = EditScript.SHOTS[p.shot]
			local set = EditSets[s.set]
			if lit ~= s.set then
				lit = s.set
				site = EditStage.SITE * CFrame.Angles(0, EditLight.apply(set), 0)
			end
			local lead = world.arrange(p.shot, t, site)
			local cf, fov = EditStage.camera(p.shot, t, aspect, lead, calm)
			return {
				cf = site * spot(p.shot) * cf,
				fov = fov,
				dark = set.dark,
				blur = if calm then 0 else math.min(math.abs(p.zoom) * 70 + math.abs(p.pan) * 1.6, 22),
				next = p.next,
			}
		end,
		draw = function(box, shot, aspect)
			local s = EditScript.SHOTS[shot]
			local set = EditSets[s.set]
			if small and drawn ~= shot then
				drawn = shot
				local lead = small.arrange(shot, s.t + 0.001, CFrame.identity)
				local cf, fov = EditStage.camera(shot, s.t + 0.001, aspect, lead)
				local camera = box.CurrentCamera or Instance.new("Camera")
				camera.CFrame, camera.FieldOfView = spot(shot) * cf, fov
				camera.Parent = box
				box.CurrentCamera = camera
				box.LightDirection = -set.key.Unit
				box.LightColor = set.tone:Lerp(Color3.new(), 0.25)
				box.Ambient = set.air
				box.BackgroundColor3 = set.behind
			end
			return set.dark
		end,
		work = function()
			local job = jobs[nextJob]
			if job then
				nextJob += 1
				job()
			end
			return job ~= nil
		end,
		destroy = function()
			world.destroy()
			if small then
				small.destroy()
			end
			folder:Destroy()
		end,
	}
end

return EditStage

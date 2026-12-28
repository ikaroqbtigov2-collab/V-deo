-- More of the engine for the offline checks: humanoids, bodies that can be cloned, rays against boxes. Runs inside the shim's env, before a spec.
local probe = Instance.new("Part")
local Inst = getmetatable(probe)
local new = Instance.new
local DEFAULTS = {
	Humanoid = { Health = 100, MaxHealth = 100, WalkSpeed = 16, JumpPower = 50, JumpHeight = 7.2, PlatformStand = false, AutoRotate = true, FloorMaterial = Enum.Material.Plastic, HipHeight = 0, Sit = false, UseJumpPower = true },
	Motor6D = { C0 = CFrame.new(), C1 = CFrame.new(), Transform = CFrame.new() }, Weld = { C0 = CFrame.new(), C1 = CFrame.new() },
}
Instance.new = function(class, parent)
	local o = new(class)
	for k, v in DEFAULTS[class] or {} do o.props[k] = v end
	if o.props.CFrame then o.props.AssemblyLinearVelocity = Vector3.new() o.props.AssemblyAngularVelocity = Vector3.new() o.props.CanTouch = true end
	if parent then o.Parent = parent end
	return o
end
function Inst.Clone(o)
	local c = Instance.new(o.ClassName)
	for k, v in o.props do c.props[k] = v end
	for k, v in o.attrs do c.attrs[k] = v end
	if rawget(o, "source") then rawset(c, "source", rawget(o, "source")) end
	local map = { [o] = c }
	for _, kid in o.kids do local k = kid:Clone() k.Parent = c end
	-- references inside the copy
	local function pair(a, b) map[a] = b for i, x in a.kids do pair(x, b.kids[i]) end end
	pair(o, c)
	for _, b in map do for k, v in b.props do if type(v) == "table" and rawget(v, "__inst") and map[v] then b.props[k] = map[v] end end end
	return c
end
function Inst.TakeDamage(o, n) o.Health = math.max(o.Health - n, 0) end
function Inst.ChangeState() end function Inst.SetStateEnabled() end function Inst.SetNetworkOwner() end function Inst.Move() end
function Inst.GetMass() return 1 end function Inst.ApplyImpulse() end function Inst.FindFirstAncestorOfClass(o, n) local p = o.Parent while p do if p.ClassName == n then return p end p = p.Parent end return nil end
function Inst.IsAncestorOf(a, b) return b:IsDescendantOf(a) end function Inst.GetExtentsSize() return Vector3.new(4, 6, 2) end function Inst.GetPlayers() return {} end function Inst.GetPlayerFromCharacter() return nil end
function Inst.BreakJoints() end
function Inst.GetState() return Enum.HumanoidStateType.Running end
-- Health never leaves its range
local set = Inst.__newindex
Inst.__newindex = function(o, k, v)
	if k == "Health" then v = math.clamp(v, 0, o.props.MaxHealth or math.huge) end
	if k == "CFrame" and rawget(o, "parent") then -- the whole body goes along
		local m = o.Parent
		if m.ClassName == "Model" and o.props.Name == "HumanoidRootPart" then
			local d = v * o.props.CFrame:Inverse()
			for _, p in m.kids do if p ~= o and p.props.CFrame then p.props.CFrame = d * p.props.CFrame end end
		end
	end
	set(o, k, v)
	if k == "Parent" then local function tell(d) local x = d.sig.AncestryChanged if x then x:Fire(o, v) end for _, kid in d.kids do tell(kid) end end tell(o) end
end
RaycastParams = { new = function() return { FilterDescendantsInstances = {}, FilterType = Enum.RaycastFilterType.Exclude } end } OverlapParams = RaycastParams
rayParts = nil -- a test may name what a ray can hit
local function solid() local out = {} for _, d in workspace:GetDescendants() do if d.props.CFrame and d.props.CanQuery ~= false then table.insert(out, d) end end return out end
function Inst.Raycast(_, from, dir, params)
	local best, at, normal = math.huge, nil, nil
	local list = params and params.FilterDescendantsInstances or {}
	local include = params and params.FilterType == Enum.RaycastFilterType.Include
	for _, p in rayParts or solid() do
		local inside = false
		for _, f in list do if p == f or p:IsDescendantOf(f) then inside = true break end end
		if inside == (include == true) then
			local o, d, h = p.CFrame:PointToObjectSpace(from), p.CFrame:VectorToObjectSpace(dir), p.Size / 2
			local t0, t1, n = -math.huge, math.huge, nil
			for _, k in { "X", "Y", "Z" } do
				if math.abs(d[k]) < 1e-9 then if math.abs(o[k]) > h[k] then t0 = math.huge end
				else local a, b = (-h[k] - o[k]) / d[k], (h[k] - o[k]) / d[k] if a > b then a, b = b, a end if a > t0 then t0 = a n = k end t1 = math.min(t1, b) end
			end
			if t0 <= t1 and t0 >= 0 and t0 <= 1 and t0 < best then best, at = t0, p normal = Vector3.new(if n == "X" then -math.sign(d.X) else 0, if n == "Y" then -math.sign(d.Y) else 0, if n == "Z" then -math.sign(d.Z) else 0) end
		end
	end
	if at == nil then return nil end
	return { Position = from + dir * best, Distance = dir.Magnitude * best, Instance = at, Normal = normal, Material = Enum.Material.Plastic }
end
function Inst.GetPartBoundsInRadius(_, pos, r) local out = {} for _, p in solid() do if (p.Position - pos).Magnitude < r + p.Size.Magnitude / 2 then table.insert(out, p) end end return out end
Inst.GetPartBoundsInBox = function(_, c, s) return Inst.GetPartBoundsInRadius(nil, c.Position, s.Magnitude / 2) end
function Inst.Spherecast(_, a, _, d, p) return Inst.Raycast(nil, a, d, p) end function Inst.Blockcast(_, c, _, d, p) return Inst.Raycast(nil, c.Position, d, p) end
local function sig() local x = { fns = {} } function x.Connect(_, f) table.insert(x.fns, f) return { Connected = true, Disconnect = function() local i = table.find(x.fns, f) if i then table.remove(x.fns, i) end end } end x.Once = x.Connect function x.Fire(_, ...) for _, f in table.clone(x.fns) do f(...) end end return x end
for _, n in { "Died", "AncestryChanged", "Touched", "HealthChanged", "StateChanged", "Destroying", "ChildAdded", "ChildRemoved", "DescendantAdded", "PlayerAdded", "PlayerRemoving", "OnClientEvent", "OnServerEvent" } do
	local get = Inst.__index
	Inst.__index = function(o, k) if k == n then if o.sig[n] == nil then o.sig[n] = sig() end return o.sig[n] end return get(o, k) end
end
local base = Inst.__index
Inst.__index = function(o, k) if k == "Source" then return rawget(o, "source") end if (k == "Size" or k == "Mass" or k == "AssemblyMass") and o.props.Size then return if k == "Size" then o.props.Size else 1 end return base(o, k) end
getmetatable(CFrame.new()).ToAxisAngle = function(c) -- shim rows
	local r = c.r local t = math.acos(math.clamp((r[1] + r[5] + r[9] - 1) / 2, -1, 1))
	if t < 1e-6 then return Vector3.new(1, 0, 0), 0 end
	local v = Vector3.new(r[8] - r[6], r[3] - r[7], r[4] - r[2]) return if v.Magnitude > 1e-6 then v.Unit else Vector3.new(1, 0, 0), t
end
workspace.props.Gravity = 196.2
local MAT = getmetatable(Enum)
local ok = pcall(function() return Enum.KeyCode:FromName("Q") end)
function runSpec(name)
	local tests = game:GetService("ServerStorage").Tests
	local r = require(tests.TestRunner).runSpec(tests:FindFirstChild(name))
	print(`{name}: {r.passed} ok, {#r.failed} fail`)
	for _, e in r.failed do print("  FAIL " .. string.sub(e, 1, 600)) end
end
for _, n in { "Camera", "Character", "Input", "Last", "First" } do rawset(Enum.RenderPriority[n], "Value", 200) end
getmetatable(CFrame.new()).GetComponents = function(c) return c.p.X, c.p.Y, c.p.Z, table.unpack(c.r) end
getmetatable(Vector3.new()).Angle = function(a, b) return math.acos(math.clamp(a.Unit:Dot(b.Unit), -1, 1)) end
for _, n in { "FireAllClients", "FireClient", "FireServer", "LoadAnimation", "Play", "Stop" } do Inst[n] = Inst[n] or function() end end
getmetatable(CFrame.new()).ToOrientation = function(c) local r = c.r return math.asin(math.clamp(-r[6], -1, 1)), math.atan2(r[3], r[9]), math.atan2(r[4], r[5]) end

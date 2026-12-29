-- A small stand-in for the engine: enough to run the city modules in the luau command line.
local V3, V2, CF, C3 = {}, {}, {}, {}
local env = setmetatable({}, { __index = getfenv() })
local function vec(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3) end
V3.__index = function(t, k)
	if k == "Magnitude" then return math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z) end
	if k == "Unit" then local m = t.Magnitude return vec(t.X / m, t.Y / m, t.Z / m) end
	return V3[k]
end
V3.__add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V3.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V3.__unm = function(a) return vec(-a.X, -a.Y, -a.Z) end
V3.__mul = function(a, b)
	if type(a) == "number" then return vec(a * b.X, a * b.Y, a * b.Z) end
	if type(b) == "number" then return vec(a.X * b, a.Y * b, a.Z * b) end
	return vec(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V3.__div = function(a, b) if type(b) == "number" then return vec(a.X / b, a.Y / b, a.Z / b) end return vec(a.X / b.X, a.Y / b.Y, a.Z / b.Z) end
V3.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
V3.__tostring = function(a) return `{a.X}, {a.Y}, {a.Z}` end
function V3:Dot(b) return self.X * b.X + self.Y * b.Y + self.Z * b.Z end
function V3:Cross(b) return vec(self.Y * b.Z - self.Z * b.Y, self.Z * b.X - self.X * b.Z, self.X * b.Y - self.Y * b.X) end
function V3:Lerp(b, a) return self + (b - self) * a end
function V3:Min(b) return vec(math.min(self.X, b.X), math.min(self.Y, b.Y), math.min(self.Z, b.Z)) end
function V3:Max(b) return vec(math.max(self.X, b.X), math.max(self.Y, b.Y), math.max(self.Z, b.Z)) end
env.Vector3 = { new = vec, zero = vec(0, 0, 0), one = vec(1, 1, 1), xAxis = vec(1, 0, 0), yAxis = vec(0, 1, 0), zAxis = vec(0, 0, 1) }
V2.__index = function(t, k) if k == "Magnitude" then return math.sqrt(t.X * t.X + t.Y * t.Y) end return V2[k] end
env.Vector2 = { new = function(x, y) return setmetatable({ X = x or 0, Y = y or 0 }, V2) end }
env.Vector2.zero = env.Vector2.new()

local function cf(p, r) return setmetatable({ p = p, r = r }, CF) end
local I = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
local function rv(r, v) return vec(r[1] * v.X + r[2] * v.Y + r[3] * v.Z, r[4] * v.X + r[5] * v.Y + r[6] * v.Z, r[7] * v.X + r[8] * v.Y + r[9] * v.Z) end
local function rm(a, b)
	local o = {}
	for i = 0, 2 do for j = 1, 3 do o[i * 3 + j] = a[i * 3 + 1] * b[j] + a[i * 3 + 2] * b[3 + j] + a[i * 3 + 3] * b[6 + j] end end
	return o
end
local function rt(r) return { r[1], r[4], r[7], r[2], r[5], r[8], r[3], r[6], r[9] } end
CF.__index = function(t, k)
	if k == "Position" then return t.p elseif k == "X" then return t.p.X elseif k == "Y" then return t.p.Y elseif k == "Z" then return t.p.Z
	elseif k == "Rotation" then return cf(vec(), t.r)
	elseif k == "LookVector" then return vec(-t.r[3], -t.r[6], -t.r[9]) elseif k == "RightVector" then return vec(t.r[1], t.r[4], t.r[7]) elseif k == "UpVector" or k == "YVector" then return vec(t.r[2], t.r[5], t.r[8]) elseif k == "XVector" then return vec(t.r[1], t.r[4], t.r[7]) elseif k == "ZVector" then return vec(t.r[3], t.r[6], t.r[9]) end
	return CF[k]
end
CF.__mul = function(a, b) if getmetatable(b) == V3 then return rv(a.r, b) + a.p end return cf(rv(a.r, b.p) + a.p, rm(a.r, b.r)) end
CF.__add = function(a, b) return cf(a.p + b, a.r) end
CF.__sub = function(a, b) return cf(a.p - b, a.r) end
CF.__eq = function(a, b) if a.p ~= b.p then return false end for i = 1, 9 do if a.r[i] ~= b.r[i] then return false end end return true end
function CF:Inverse() local r = rt(self.r) return cf(-rv(r, self.p), r) end
function CF:ToObjectSpace(b) return self:Inverse() * b end
function CF:ToWorldSpace(b) return self * b end
function CF:PointToObjectSpace(v) return rv(rt(self.r), v - self.p) end
function CF:PointToWorldSpace(v) return self * v end
function CF:VectorToWorldSpace(v) return rv(self.r, v) end
function CF:VectorToObjectSpace(v) return rv(rt(self.r), v) end
local function quat(x, y, z, w)
	return { 1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w), 2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w), 2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y) }
end
local function axisAngle(a, t) local s = math.sin(t / 2) return quat(a.X * s, a.Y * s, a.Z * s, math.cos(t / 2)) end
local function toQuat(r)
	local w = math.sqrt(math.max(0, 1 + r[1] + r[5] + r[9])) / 2
	if w > 1e-4 then return (r[8] - r[6]) / (4 * w), (r[3] - r[7]) / (4 * w), (r[4] - r[2]) / (4 * w), w end
	local x, y, z = math.sqrt(math.max(0, 1 + r[1] - r[5] - r[9])) / 2, math.sqrt(math.max(0, 1 - r[1] + r[5] - r[9])) / 2, math.sqrt(math.max(0, 1 - r[1] - r[5] + r[9])) / 2
	if x >= y and x >= z then return x, (r[2] + r[4]) / (4 * x), (r[3] + r[7]) / (4 * x), 0 elseif y >= z then return (r[2] + r[4]) / (4 * y), y, (r[6] + r[8]) / (4 * y), 0 end
	return (r[3] + r[7]) / (4 * z), (r[6] + r[8]) / (4 * z), z, 0
end
env.toQuat = toQuat
function CF:Lerp(b, a)
	local x, y, z, w = toQuat((self:Inverse() * b).r)
	local t = 2 * math.acos(math.clamp(w, -1, 1)) local s = math.sqrt(x * x + y * y + z * z)
	local r = if s < 1e-6 then self.r else rm(self.r, axisAngle(vec(x / s, y / s, z / s), t * a))
	return cf(self.p:Lerp(b.p, a), r)
end
local function look(at, to, up)
	local z = -(to - at).Unit local x = (up or vec(0, 1, 0)):Cross(z).Unit local y = z:Cross(x)
	return cf(at, { x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z })
end
local function angles(x, y, z) return cf(vec(), rm(rm(axisAngle(vec(1, 0, 0), x), axisAngle(vec(0, 1, 0), y)), axisAngle(vec(0, 0, 1), z))) end
env.CFrame = {
	new = function(x, y, z, a, b, c, d, e, f, g, h, i)
		if x == nil then return cf(vec(), I) end
		if getmetatable(x) == V3 then return if y then look(x, y) else cf(x, I) end
		if e then return cf(vec(x, y, z), { a, b, c, d, e, f, g, h, i }) end
		if d then local m = math.sqrt(a * a + b * b + c * c + d * d) return cf(vec(x, y, z), quat(a / m, b / m, c / m, d / m)) end
		return cf(vec(x, y, z), I)
	end,
	identity = cf(vec(), I), Angles = angles, lookAt = look, lookAlong = function(p, d, up) return look(p, p + d, up) end,
	fromOrientation = function(x, y, z) return cf(vec(), rm(rm(axisAngle(vec(0, 1, 0), y), axisAngle(vec(1, 0, 0), x)), axisAngle(vec(0, 0, 1), z))) end,
	fromMatrix = function(p, x, y, z) z = z or x:Cross(y).Unit return cf(p, { x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z }) end,
	fromAxisAngle = function(a, t) return cf(vec(), axisAngle(a.Unit, t)) end,
}
local function col(r, g, b) return setmetatable({ R = r, G = g, B = b }, C3) end
C3.__index = C3
C3.__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end
function C3:Lerp(b, a) return col(self.R + (b.R - self.R) * a, self.G + (b.G - self.G) * a, self.B + (b.B - self.B) * a) end
env.Color3 = { new = function(r, g, b) return col(r or 0, g or 0, b or 0) end, fromRGB = function(r, g, b) return col(r / 255, g / 255, b / 255) end,
	fromHex = function(h) h = h:gsub("#", "") assert(#h == 6, "hex " .. h) return col(tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255) end }
local U2 = {} U2.__index = U2
local function u2(a, b, c, d) return setmetatable({ X = { Scale = a or 0, Offset = b or 0 }, Y = { Scale = c or 0, Offset = d or 0 } }, U2) end
U2.__add = function(a, b) return u2(a.X.Scale + b.X.Scale, a.X.Offset + b.X.Offset, a.Y.Scale + b.Y.Scale, a.Y.Offset + b.Y.Offset) end
U2.__sub = function(a, b) return u2(a.X.Scale - b.X.Scale, a.X.Offset - b.X.Offset, a.Y.Scale - b.Y.Scale, a.Y.Offset - b.Y.Offset) end
env.UDim2 = { new = u2, fromOffset = function(x, y) return u2(0, x, 0, y) end, fromScale = function(x, y) return u2(x, 0, y, 0) end }
env.Font = { new = function(...) return { ... } end }
env.UDim = { new = function(...) return { ... } end }
env.Enum = setmetatable({}, { __index = function(t, k) local e = setmetatable({}, { __index = function(s, n) local v = setmetatable({ Name = n }, { __tostring = function() return k .. "." .. n end }) rawset(s, n, v) return v end }) rawset(t, k, e) return e end })
for _, n in { "NumberRange", "NumberSequence", "ColorSequence", "NumberSequenceKeypoint", "ColorSequenceKeypoint", "TweenInfo", "RaycastParams", "OverlapParams", "PhysicalProperties", "Rect", "BrickColor", "Region3", "Ray" } do env[n] = { new = function(...) return { ... } end } end
env.typeof = function(v) local m = getmetatable(v) return if m == V3 then "Vector3" elseif m == CF then "CFrame" elseif m == C3 then "Color3" elseif type(v) == "table" and rawget(v, "__inst") then "Instance" else type(v) end
-- random
env.Random = { new = function(seed)
	local s = (math.floor(seed or 1) * 2654435 + 12345) % 2147483647 if s == 0 then s = 1 end
	local function nxt() s = (s * 48271) % 2147483647 return s / 2147483647 end for _ = 1, 4 do nxt() end
	return { NextNumber = function(_, a, b) return if a then a + (b - a) * nxt() else nxt() end, NextInteger = function(_, a, b) return a + math.floor(nxt() * (b - a + 1)) end }
end }
-- instances
local Inst = {}
local PARTS = { Part = true, WedgePart = true, MeshPart = true, BasePart = true }
local tags, added, removed = {}, {}, {}
local function signal() local s = { fns = {} } function s:Connect(f) table.insert(s.fns, f) return { Disconnect = function() end } end s.Once = s.Connect function s:Fire(...) for _, f in s.fns do f(...) end end return s end
local ROOTS = {}
local GUI = { Frame = true, TextLabel = true, TextButton = true, ImageLabel = true, ImageButton = true, ViewportFrame = true, ScrollingFrame = true }
local EVENTS = { Activated = true, MouseEnter = true, MouseLeave = true, MouseButton1Down = true, MouseButton1Up = true, InputBegan = true, InputEnded = true, InputChanged = true, SelectionGained = true, SelectionLost = true }
local function inTree(o) while o do if ROOTS[o] then return true end o = rawget(o, "parent") end return false end
local function walk(o, f) f(o) for _, c in table.clone(o.kids) do walk(c, f) end end
local function new(class)
	local o = { __inst = true, ClassName = class, kids = {}, attrs = {}, tagset = {}, props = { Name = class }, sig = {} }
	if PARTS[class] then local p = o.props p.LocalTransparencyModifier = 0 p.Size, p.CFrame, p.Transparency, p.Color, p.Anchored, p.CanCollide, p.CanQuery, p.AssemblyMass = vec(4, 1, 2), cf(vec(), I), 0, col(.6, .6, .6), false, true, true, 1 end
	if GUI[class] then o.props.Position, o.props.Size, o.props.Visible = env.UDim2.new(), env.UDim2.new(), true end
	return setmetatable(o, Inst)
end
local function setParent(o, p)
	local was = inTree(o)
	local old = rawget(o, "parent")
	if old then local i = table.find(old.kids, o) if i then table.remove(old.kids, i) end end
	rawset(o, "parent", p)
	if p then table.insert(p.kids, o) end
	local is = inTree(o)
	if was ~= is then walk(o, function(d) for t in d.tagset do local s = (if is then added else removed)[t] if s then s:Fire(d) end end end) end
end
Inst.__index = function(o, k)
	local m = Inst[k] if m then return m end
	if k == "Parent" then return rawget(o, "parent") end
	if k == "Position" and o.props.CFrame then return o.props.CFrame.p end
	if k == "Orientation" then return vec() end
	local v = o.props[k] if v ~= nil then return v end
	for _, c in o.kids do if c.props.Name == k then return c end end
	if EVENTS[k] then o.props[k] = signal() return o.props[k] end
	return nil
end
Inst.__newindex = function(o, k, v) if k == "Parent" then setParent(o, v) elseif k == "Position" and o.props.CFrame then o.props.CFrame = cf(v, o.props.CFrame.r) else assert(v == nil or not (o.ClassName == "Part" and k == "Size" and not (v.X > 0 and v.Y > 0 and v.Z > 0)), "size") o.props[k] = v end end
Inst.__eq = rawequal
Inst.__tostring = function(o) return o.props.Name end
function Inst:IsA(c) return self.ClassName == c or (PARTS[self.ClassName] and (c == "BasePart" or c == "PVInstance")) or (c == "Light" and self.ClassName:find("Light$") ~= nil) or (c == "GuiObject" and GUI[self.ClassName] == true) or (c == "GuiButton" and self.ClassName:find("Button$") ~= nil) or c == "Instance" end
function Inst:GetChildren() return table.clone(self.kids) end
function Inst:GetDescendants() local out = {} walk(self, function(d) if d ~= self then table.insert(out, d) end end) return out end
function Inst:FindFirstChild(n, deep) for _, c in self.kids do if c.props.Name == n then return c end end if deep then for _, c in self.kids do local f = c:FindFirstChild(n, true) if f then return f end end end return nil end
function Inst:WaitForChild(n) return self:FindFirstChild(n) or error("no child " .. n .. " in " .. self.props.Name, 2) end
function Inst:FindFirstChildOfClass(n) for _, c in self.kids do if c.ClassName == n then return c end end return nil end
function Inst:FindFirstChildWhichIsA(n, deep) for _, c in self.kids do if c:IsA(n) then return c end if deep then local f = c:FindFirstChildWhichIsA(n, true) if f then return f end end end return nil end
function Inst:IsDescendantOf(a) local p = rawget(self, "parent") while p do if rawequal(p, a) then return true end p = rawget(p, "parent") end return false end
function Inst:GetAttribute(k) return self.attrs[k] end
function Inst:SetAttribute(k, v) self.attrs[k] = v end
function Inst:GetAttributes() return self.attrs end
function Inst:GetAttributeChangedSignal() return signal() end
function Inst:GetPropertyChangedSignal() return signal() end
function Inst:Destroy() setParent(self, nil) end
function Inst:AddTag(t) env.game:GetService("CollectionService"):AddTag(self, t) end
function Inst:HasTag(t) return self.tagset[t] == true end
function Inst:RemoveTag(t) self.tagset[t] = nil end
function Inst:GetTags() local out = {} for t in self.tagset do table.insert(out, t) end return out end
function Inst:Emit() end
function Inst:Create() return { Play = function() end, Cancel = function() end, Completed = signal() } end
function Inst:GetPivot() return self.props.PrimaryPart.props.CFrame end
function Inst:GetFullName() return self.props.Name end
function Inst:PivotTo(c) local d = c * self:GetPivot():Inverse() for _, p in self:GetDescendants() do if p.props.CFrame then p.props.CFrame = d * p.props.CFrame end end end
env.Instance = { new = function(c, p) local o = new(c) if p then setParent(o, p) end return o end }
-- tasks: a coroutine per spawn, resumed by env.tick
local threads = {}
local function spawn(f, ...) local co = if type(f) == "thread" then f else coroutine.create(f) local ok, e = coroutine.resume(co, ...) if not ok then error(debug.traceback(co, e), 0) end if coroutine.status(co) ~= "dead" then table.insert(threads, co) end return co end
env.task = { spawn = spawn, defer = spawn, delay = function(_, f, ...) end, wait = function() coroutine.yield() return 0.016 end, cancel = function() end }
env.tick = function(n) for _ = 1, n or 1 do local list = threads threads = {} for _, co in list do spawn(co) end end end
-- services
local game = new("DataModel") game.props.Name = "game" ROOTS[game] = true
local services = {}
function Inst:GetService(n) local s = services[n] if s == nil then s = new(n) s.props.Name = n services[n] = s setParent(s, game) end return s end
env.game, env.workspace = game, game:GetService("Workspace")
local W = env.workspace
W.props.CurrentCamera = new("Camera") W.props.CurrentCamera.props.CFrame = cf(vec(), I)
env.clock = 0
function Inst:GetServerTimeNow() return env.clock end
function Inst:BulkMoveTo(parts, places) assert(#parts == #places, "lists") for i, p in parts do p.props.CFrame = places[i] end end
local CS = game:GetService("CollectionService")
rawset(CS, "AddTag", function(_, o, t) o.tagset[t] = true tags[t] = tags[t] or {} tags[t][o] = true if inTree(o) and added[t] then added[t]:Fire(o) end end)
rawset(CS, "HasTag", function(_, o, t) return o.tagset[t] == true end)
rawset(CS, "GetTagged", function(_, t) local out = {} for o in tags[t] or {} do if inTree(o) then table.insert(out, o) end end return out end)
rawset(CS, "GetInstanceAddedSignal", function(_, t) added[t] = added[t] or signal() return added[t] end)
rawset(CS, "GetInstanceRemovedSignal", function(_, t) removed[t] = removed[t] or signal() return removed[t] end)
local RS = game:GetService("RunService") RS.props.Heartbeat = signal() RS.props.RenderStepped = signal() rawset(RS, "BindToRenderStep", function(_, n, p, f) env.bound = env.bound or {} env.bound[n] = f end) rawset(RS, "IsClient", function() return true end) rawset(RS, "IsStudio", function() return false end) rawset(RS, "IsServer", function() return false end)
local UIS = game:GetService("UserInputService") UIS.props.TouchEnabled, UIS.props.KeyboardEnabled = false, true
game:GetService("Players")
-- modules
local cache = {}
env.require = function(m)
	if type(m) == "table" and m.stub then return m.stub end
	assert(m, "require nil")
	if cache[m] == nil then
		local src = rawget(m, "source") assert(src, "no source " .. m.props.Name)
		local f, e = loadstring(src, "=" .. m.props.Name) assert(f, e)
		setfenv(f, setmetatable({ script = m }, { __index = env }))
		cache[m] = { f() }
	end
	return cache[m][1]
end
env.addModule = function(path, src)
	local at = game:GetService(path[1])
	for i = 2, #path do local c = at:FindFirstChild(path[i]) if c == nil then c = new(if i == #path then "ModuleScript" else "Folder") c.props.Name = path[i] setParent(c, at) end at = c end
	rawset(at, "source", src)
end
env.stub = function(path, value) env.addModule(path, "return nil") local at = game for _, n in path do at = if at == game then game:GetService(n) else at:FindFirstChild(n) end cache[at] = { value } end
env.sg = env
return env

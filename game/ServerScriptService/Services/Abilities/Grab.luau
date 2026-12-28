--!strict
-- Somebody held by somebody: the two bodies are welded, so whoever carries moves both on one machine and nobody lags
-- behind. The attribute Grabbed (the name of who holds) tells the clients: no flight, no controls, the caught pose.
-- Whoever takes also lets go: every path out of the ability must end in drop().

local Grab = {}

type Was = { massless: boolean, collide: boolean }
export type Held = { by: any, victim: any, weld: Weld, parts: { [BasePart]: Was } }

local held: { [any]: Held } = {} -- by victim

function Grab.of(v: any): Held?
	return held[v]
end

-- Can `v` be caught now? Not inside a car, not paralysed (the horn anchored it), not in the middle of a dodge.
function Grab.catchable(ctx: any, c: any, v: any): boolean
	return ctx.canDamage(c, v) and held[v] == nil and held[c] == nil and v.driving == nil and v.frozen == nil and v.home == nil
		and v.humanoid.Health > 0 and ctx.now() >= v.state.iframeUntil
end

-- Takes hold of `v` for at most `seconds` (it is stunned meanwhile; blocking does not help). `at` = its place seen
-- from the root of `c`. False: it got away.
function Grab.take(ctx: any, c: any, v: any, seconds: number, at: CFrame): boolean
	if not Grab.catchable(ctx, c, v) then
		return false
	end
	ctx.stun(v, seconds) -- ends what it was doing and drops the car in its hands
	local parts: { [BasePart]: Was } = {}
	for _, p in v.character:GetDescendants() do
		if p:IsA("BasePart") then
			parts[p] = { massless = p.Massless, collide = p.CanCollide }
			p.Massless = true
			p.CanCollide = false
		end
	end
	v.root.AssemblyLinearVelocity = Vector3.zero
	v.root.CFrame = c.root.CFrame * at
	local weld = Instance.new("Weld")
	weld.Name = "GrabWeld"
	weld.Part0, weld.Part1, weld.C0 = c.root, v.root, at
	weld.Parent = v.root
	v.humanoid.PlatformStand = true
	pcall(function()
		c.root:SetNetworkOwner(c.player) -- one machine moves both
	end)
	held[v] = { by = c, victim = v, weld = weld, parts = parts }
	v.character:SetAttribute("KnockUntil", 0)
	v.character:SetAttribute("Grabbed", c.character.Name)
	return true
end

function Grab.drop(v: any)
	local h = held[v]
	if h == nil then
		return
	end
	held[v] = nil
	h.weld:Destroy()
	for p, was in h.parts do
		p.Massless, p.CanCollide = was.massless, was.collide
	end
	if v.character.Parent == nil then
		return
	end
	v.humanoid.PlatformStand = false
	pcall(function()
		v.root:SetNetworkOwner(v.player)
	end)
	v.character:SetAttribute("GrabPath", nil)
	v.character:SetAttribute("GrabPose", nil)
	v.character:SetAttribute("Grabbed", nil)
end

-- Everything `c` holds.
function Grab.release(c: any)
	for v, h in held do
		if h.by == c then
			Grab.drop(v)
		end
	end
end

function Grab.reset()
	for v in held do
		Grab.drop(v)
	end
end

return Grab

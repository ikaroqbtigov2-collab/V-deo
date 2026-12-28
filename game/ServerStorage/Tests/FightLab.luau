--!strict
-- Two or more fighters end to end on the server, with a fake clock and fake remotes: the bodies follow the legs, knocks
-- and holds the server gives (LegRules), as a client would. Used by VariantSpec and AirSpec. Nothing presses Play.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local AT = Vector3.new(-7000, 200, 7000)
local FRAME = 1 / 60
local FEET = Vector3.new(0, 3, 0)

return function(t: any): ((any) -> ()) -> ()
	local Shared = ReplicatedStorage.Shared
	local LegRules = t.fresh(Shared.Combat.LegRules)
	local BrawlData = t.fresh(Shared.Combat.BrawlData)
	local CharacterBuilder = t.fresh(Shared.Character.CharacterBuilder)
	local VariantData = t.fresh(Shared.Config.VariantData)
	local HeroData = t.fresh(Shared.Config.HeroData)

	return function(body: (l: any) -> ())
		local folder = Instance.new("Folder")
		folder.Name = "VariantLab"
		local floor = Instance.new("Part")
		floor.Anchored = true
		floor.Size = Vector3.new(600, 4, 600)
		floor.Position = AT - Vector3.new(0, 2, 0)
		floor.Parent = folder
		folder.Parent = Workspace
		local hadEffects = Workspace:FindFirstChild("CombatEffects") ~= nil
		local S = t.fresh(ServerScriptService.Services.CombatService)
		local l: any = { S = S, folder = folder, clock = 1000, sent = {}, impacts = {}, fallen = {}, bodies = {}, buildings = {} }
		S.prepare({
			FireAllClients = function(_, kind: string, p: any)
				table.insert(l.sent, { kind = kind, p = p })
			end,
			FireClient = function() end,
		}, function()
			return l.clock
		end)
		S.setHooks({
			phase = function()
				return "Match"
			end,
			impact = function(pos: Vector3, radius: number, power: number, by: any)
				table.insert(l.impacts, { pos = pos, radius = radius, power = power, by = by })
				return 1
			end,
			sweep = function()
				return 0
			end,
			pickBuildings = function()
				return l.buildings
			end,
			demolish = function(model: any)
				table.insert(l.fallen, model)
			end,
		})
		-- a body that moves as it is told: legs, knocks and holds, without physics
		function l.body(id: string, at: Vector3, sky: boolean?, grounded: boolean?): any
			local flies = not grounded
			local variant = VariantData[id] ~= nil
			local def = if variant then VariantData[id] else HeroData[id]
			local rig = CharacterBuilder.rig(id)
			local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
			rig.Parent = folder
			root.Anchored = true
			root.CFrame = CFrame.new(AT + at + FEET)
			rig:SetAttribute("CanFly", flies)
			local seat = Instance.new("Folder")
			seat.Name = id
			seat.Parent = folder
			local team = if variant then "Variant" else "Hero"
			local c = S.register(rig, { team = team, kind = team, id = id, seat = seat, abilities = def.abilities })
			c.seat = seat
			c.humanoid.MaxHealth = 2000
			c.humanoid.Health = 2000
			c.state.charge = 1
			local b = { c = c, leg = nil, vel = Vector3.zero, air = false }
			c.onLeg = function(leg: any?)
				b.leg, b.untilT = leg, if leg then l.clock + leg.seconds else nil
				b.vel = Vector3.zero
				if leg and leg.fly then
					S.act(rig, "Fly", true)
				end
			end
			c.onKnock = function(p: any)
				b.vel = if p.hold then Vector3.zero else p.vel
				b.hold = p.hold
				b.air = true
				b.knocks = (b.knocks or 0) + 1
				b.last = p
			end
			table.insert(l.bodies, b)
			c.b = b
			if sky then
				S.act(rig, "Fly", true)
			end
			return c
		end
		local function move(b: any)
			local root = b.c.root
			if b.c.character:GetAttribute("Grabbed") then
				local weld = root:FindFirstChild("GrabWeld")
				root.CFrame = weld.Part0.CFrame * weld.C0
				b.vel = Vector3.zero
				return
			end
			local pos = root.Position
			local face = root.CFrame.LookVector
			if b.leg and b.untilT and l.clock > b.untilT then
				b.leg, b.untilT, b.vel, b.air = nil, nil, Vector3.zero, true
			end
			if b.leg then
				local target = if b.leg.target then b.leg.target.PrimaryPart else nil
				b.vel = LegRules.velocity(pos, b.leg, if target then target.Position else nil, b.c.aim, pos.Y - AT.Y)
				local way = if target then target.Position - pos else b.vel
				if Vector3.new(way.X, 0, way.Z).Magnitude > 0.5 then
					face = Vector3.new(way.X, 0, way.Z).Unit
				end
			elseif b.hold then
				pos = b.hold
			elseif (b.c.character:GetAttribute("HangUntil") or 0) > l.clock and (b.c.character:GetAttribute("KnockUntil") or 0) < l.clock then
				b.vel, b.air = Vector3.zero, true -- up there without wings, for a moment
			elseif b.air and b.c.character:GetAttribute("Flying") ~= true then
				b.vel -= Vector3.new(0, 196 * FRAME, 0)
			end
			pos += b.vel * FRAME
			if pos.Y < AT.Y + 3 then
				pos = Vector3.new(pos.X, AT.Y + 3, pos.Z)
				b.vel, b.air = Vector3.zero, false
			end
			root.CFrame = CFrame.lookAt(pos, pos + face)
		end
		function l.run(seconds: number, each: ((number) -> ())?)
			for i = 1, math.ceil(seconds / FRAME) do
				l.clock += FRAME
				for _, b in l.bodies do
					if b.on then
						b.c.aim = (b.on - b.c.root.Position).Unit -- keeps looking at it
					end
				end
				S.stepAbilities(FRAME)
				for _, b in l.bodies do
					move(b)
				end
				if each then
					each(i * FRAME)
				end
			end
		end
		function l.cast(c: any, slot: string, at: any)
			local to = if typeof(at) == "Vector3" then at else at.root.Position
			c.b.on = if c.specs[slot].kind == "meteorfall" then to else nil -- from up there it looks down
			S.act(c.character, "Ability", slot, (to - c.root.Position).Unit)
		end
		-- the punch as a client sends it: it goes along with whoever it is for
		function l.punch(c: any, v: any?, asked: any, airborne: boolean?): any
			local sky = l.up(c)
			S.act(c.character, "M1", if v then { v.character } else {}, asked, airborne == true)
			local style = BrawlData.style(c.id, sky)
			local b = BrawlData.blow(style, math.max(c.state.combo, 1), asked)
			if v and c.channel == nil then
				c.b.leg = { target = v.character, speed = if sky then 130 else 58, seconds = b.contact, standoff = b.gap }
				c.b.untilT = l.clock + b.contact + 0.03
			end
			return b
		end
		-- a whole combo, as fast as it goes
		function l.combo(c: any, v: any, asked: any)
			for _ = 1, 4 do
				local b = l.punch(c, v, asked)
				l.run(if c.state.combo == 4 then b.contact + 0.05 else b.wait + 0.02)
			end
		end
		function l.up(c: any): boolean
			return c.character:GetAttribute("Flying") == true or (c.character:GetAttribute("HangUntil") or 0) > l.clock or c.root.Position.Y - AT.Y > BrawlData.SKY
		end
		function l.hurt(c: any): number
			return 2000 - c.humanoid.Health
		end
		function l.shown(name: string): number
			local n = 0
			for _, m in l.sent do
				n += if m.kind == "VariantFx" and m.p.name == name then 1 else 0
			end
			return n
		end
		local ok, err = pcall(body, l)
		S.resetAll()
		folder:Destroy()
		if not hadEffects then
			local made = Workspace:FindFirstChild("CombatEffects")
			if made then
				made:Destroy()
			end
		end
		if not ok then
			error(err, 0)
		end
	end
end

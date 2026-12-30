--!strict
-- The Miles skin: drawn at 12 frames a second with smears (FilmFrames), on his own rig, in edit mode with a made-up clock.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AT = Vector3.new(-7000, 200, 7000)
local ID, SKIN = "WebMan", "WebManMiles"

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local SkinData = t.fresh(Shared.Config.SkinData)
	local CharacterBuilder = t.fresh(Shared.Character.CharacterBuilder)
	local BrawlData = t.fresh(Shared.Combat.BrawlData)
	local Poses = t.fresh(Shared.Combat.Poses)
	local LIMBS = { "Right Arm", "Left Arm", "Right Leg", "Left Leg" }

	-- A tracked body; `frame` is called after each 1/60 s with how the limbs stand and the smear strips on screen,
	-- how many limbs are gone and how many copies stand on their way.
	local function film(skin: string, speed: number, seconds: number, before: ((any, Model, number, number) -> ())?, frame: (any, number, number, number, number, number) -> ())
		local RigAnimator = t.fresh(Shared.Combat.RigAnimator)
		local rig = CharacterBuilder.rig(ID)
		CharacterBuilder.wear(rig, CharacterBuilder.template(if skin == SKIN then SKIN else ID))
		rig:SetAttribute("CharacterId", ID)
		rig:SetAttribute("Skin", skin)
		rig.Parent = Workspace
		local ok, err = pcall(function()
			local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
			root.CFrame = CFrame.new(AT)
			root.AssemblyLinearVelocity = Vector3.new(0, 0, -speed)
			t.ok(RigAnimator.track(rig), "animado")
			local clock = 100
			for f = 1, math.round(seconds * 60) do
				if before then
					before(RigAnimator, rig, f, clock)
				end
				clock += 1 / 60
				RigAnimator.step(1 / 60, AT + Vector3.new(14, 4, 6), clock)
				local strips = 0
				for _, d in root:GetChildren() do
					if d:IsA("Beam") and d.Enabled then
						strips += 1
					end
				end
				local state = RigAnimator.tracked()[rig]
				local gone, copies = 0, 0
				for _, name in LIMBS do
					gone += if (rig:FindFirstChild(name) :: BasePart).LocalTransparencyModifier > 0 then 1 else 0
				end
				for _, c in if state.film then state.film.copies else {} do
					for limb in c.at do
						copies += 1
						t.ok(c.parts[limb].LocalTransparencyModifier == 0 and (c.parts[limb].Position - root.Position).Magnitude < 7, `quadro {f}: a cópia acompanha o corpo`)
					end
				end
				t.ok(gone <= 1 and copies <= 2, `quadro {f}: um membro some ou se multiplica de cada vez`)
				t.ok(gone == 0 or (strips > 0 and state.film.smearEnd ~= nil), `quadro {f}: só some com o borrão no lugar`)
				frame(state, f, clock, strips, gone, copies)
			end
			RigAnimator.untrack(rig)
			for _, d in root:GetDescendants() do
				t.ok(string.sub(d.Name, 1, 5) ~= "Smear", "nada fica no corpo depois")
			end
			t.eq((Workspace.CurrentCamera :: Camera):FindFirstChild("SmearCopy"), nil, "as cópias também saem")
		end)
		rig:Destroy()
		t.ok(ok, tostring(err))
	end
	local function joint(state: any): string
		local out = {}
		for _, part in { "T", "RA", "LA", "RL", "LL" } do
			table.insert(out, tostring(state.motors[part].C0))
		end
		return table.concat(out, "|")
	end

	t.test("na loja: é do Web-Man, com o rig dele inteiro e as cores da roupa", function()
		local skin = SkinData.ById[SKIN]
		t.ok(skin ~= nil and skin.owner == ID and skin.rig == SKIN and skin.price > 0, "à venda")
		t.ok(skin.film.rate == 12 and #skin.film.arm == 4 and #skin.film.leg == 4, "12 quadros e quatro cores por membro")
		local rig = CharacterBuilder.template(SKIN) :: Model
		local items = 0
		for _, d in rig:GetDescendants() do
			t.ok(not d:IsA("LuaSourceContainer"), "sem script")
			items += if d:IsA("Accessory") then 1 else 0
		end
		t.eq(items, 2, "capuz e máscara")
		t.ok(rig:FindFirstChildOfClass("Shirt") ~= nil and rig:FindFirstChildOfClass("Pants") ~= nil, "jaqueta e calça")
		for _, other in SkinData.List do
			t.ok(other.id == SKIN or other.film == nil, `{other.id}: normal`)
		end
	end)

	t.test("12 quadros: a pose muda 12 vezes por segundo, e na corrida o borrão só passa", function()
		for _, speed in { 0, 24, 34 } do
			local last, changes, smeared, most = "", 0, 0, 0
			film(SKIN, speed, 3, nil, function(state, _, _, strips, gone, copies)
				t.ok(gone == 0 and copies == 0, "correndo, os membros ficam junto do borrão")
				local now = joint(state)
				changes += if now ~= last then 1 else 0
				last = now
				smeared += if state.film.smearEnd then 1 else 0
				most = math.max(most, strips)
			end)
			t.ok(changes >= 34 and changes <= 52, `a {speed}: {changes} desenhos em 3 s`)
			if speed == 0 then
				t.eq(most, 0, "parado não borra")
			else
				t.ok(smeared > 6 and smeared < 60, `a {speed}: borrão em {smeared} de 180 quadros`)
			end
			t.ok(most <= 230, `{most} fitas no máximo`)
		end
		local last, changes = "", 0
		film("Default", 24, 1, nil, function(state)
			local now = joint(state)
			changes += if now ~= last then 1 else 0
			last = now
			t.eq(state.film, nil, "o Web-Man normal continua liso")
		end)
		t.ok(changes > 55, `normal: {changes} poses em 1 s`)
	end)

	t.test("soco: borrão logo antes e a pose do contato na hora exata, os quatro golpes", function()
		local style = BrawlData.style(ID, false)
		local press = { [12] = 1, [31] = 2, [50] = 3, [69] = 4 }
		local lands: { number } = {}
		local smears, held, last = {} :: { [number]: boolean }, {} :: { [number]: boolean }, ""
		local away, multiplied = {} :: { [number]: boolean }, 0
		film(SKIN, 0, 2, function(RigAnimator, rig, f, clock)
			local step = press[f]
			if step then
				local contact = BrawlData.blow(style, step).contact
				RigAnimator.play(rig, Poses.blow(style, step), contact, 0, clock)
				lands[step] = f - 1 + math.ceil(contact * 60 - 0.25) -- the first frame at or after it
			end
		end, function(state, f, _, strips, gone, copies)
			away[f] = gone == 1
			multiplied += if copies > 0 then 1 else 0
			smears[f] = state.film.smearEnd ~= nil and strips > 0
			local now = joint(state)
			held[f] = now == last
			last = now
		end)
		for step, f in lands do
			t.ok(smears[f - 1] or smears[f - 2], `soco {step}: borrão antes do quadro {f}`)
			t.ok(away[f - 1] or away[f - 2], `soco {step}: o membro que bate some e o borrão fica no lugar`)
			t.ok(not away[f + 1], `soco {step}: e está de volta no contato`)
			t.ok(not (smears[f] and smears[f + 1]), `soco {step}: limpo no contato`)
			t.ok(not held[f] or not held[f + 1], `soco {step}: a pose do contato entra na hora`)
			t.ok(held[f + 2] and held[f + 3] and held[f + 4], `soco {step}: e fica um desenho inteiro`)
		end
		t.ok(multiplied > 0, "em alguma volta o membro se multiplica")
	end)

	t.test("parada do golpe, carro e troca de skin: o borrão some e nada trava", function()
		local style = BrawlData.style(ID, false)
		local put, cleared, driven = false, false, 0
		film(SKIN, 24, 3, function(RigAnimator, rig, f, clock)
			if f == 60 then
				RigAnimator.play(rig, Poses.blow(style, 1), BrawlData.blow(style, 1).contact, 0, clock)
			elseif f == 100 then
				rig:SetAttribute("Driving", true)
			elseif f == 150 then
				rig:SetAttribute("Driving", false)
				rig:SetAttribute("Skin", "Default")
			end
		end, function(state, f, clock, strips)
			if state.film and state.film.smearEnd and not put then
				put = true
				state.freezeUntil = clock + 3 / 60
			elseif put and not cleared then
				cleared = true
				t.eq(strips, 0, "na parada o borrão sai")
			end
			if f > 101 and f < 150 then
				driven += strips
			elseif f > 151 then
				t.eq(state.film, nil, "sem a skin, sem o efeito")
			end
		end)
		t.ok(put and cleared, "houve borrão")
		t.eq(driven, 0, "no carro não borra")
	end)

	t.test("barato: um corpo correndo custa pouco por quadro", function()
		-- only the animation, and against an ordinary body in the same moment: the clock of a busy machine says little by itself
		local function cost(skin: string): number
			local RigAnimator = t.fresh(Shared.Combat.RigAnimator)
			local rig = CharacterBuilder.rig(ID)
			CharacterBuilder.wear(rig, CharacterBuilder.template(if skin == SKIN then SKIN else ID))
			rig:SetAttribute("CharacterId", ID)
			rig:SetAttribute("Skin", skin)
			rig.Parent = Workspace
			local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
			root.CFrame = CFrame.new(AT)
			root.AssemblyLinearVelocity = Vector3.new(0, 0, -34)
			RigAnimator.track(rig)
			local clock, best = 100, math.huge
			for round = 1, 5 do -- the first one builds the strips
				local at = os.clock()
				for _ = 1, 60 do
					clock += 1 / 60
					RigAnimator.step(1 / 60, AT + Vector3.new(14, 4, 6), clock)
				end
				if round > 1 then
					best = math.min(best, (os.clock() - at) / 60)
				end
			end
			RigAnimator.untrack(rig)
			rig:Destroy()
			return best
		end
		local plain, drawn = cost(""), cost(SKIN)
		t.ok(drawn < plain * 7 and drawn < 0.003, `{math.floor(drawn * 1e6)} µs por quadro; um corpo comum {math.floor(plain * 1e6)}`)
	end)
end

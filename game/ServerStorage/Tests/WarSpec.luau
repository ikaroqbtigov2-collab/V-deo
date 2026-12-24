--!strict
-- The neutral team's rules and "Guerra bot": which fight is shown, which takes it gets, and the camera itself on a made-up
-- fight over the real city, frame by frame (nothing presses Play).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local Teams = t.fresh(Shared.Combat.Teams)
	local WarShots = t.fresh(Shared.Combat.WarShots)
	local WarRules = t.fresh(ServerScriptService.Rules.WarRules)
	local CityLayout = require(Shared.City.CityLayout) :: any

	t.test("time neutro: bots ignoram; bate em todos, até em outro neutro; ajuda todos", function()
		local me, you = { team = "Neutral", player = 1, seat = 1 }, { team = "Neutral", player = 2, seat = 2 }
		local hero, villain = { team = "Hero", player = 3, seat = 3 }, { team = "Variant", player = 4, seat = 4 }
		local bot, foe = { team = "Hero", seat = 5 }, { team = "Variant", seat = 6 }
		for _, other in { you, hero, villain, bot, foe } do
			t.eq(Teams.rivals(me, other), true, "o neutro bate")
			t.eq(Teams.friends(me, other), true, "e ajuda")
		end
		for _, who in { hero, villain } do
			t.eq(Teams.rivals(who, me), true, "gente bate nele")
			t.eq(Teams.friends(who, me), true, "e ajuda")
		end
		for _, who in { bot, foe } do
			t.eq(Teams.rivals(who, me), false, "bot não")
			t.eq(Teams.friends(who, me), false, "nem ajuda")
		end
		t.eq(Teams.rivals(hero, bot), false, "os times de sempre")
		t.eq(Teams.friends(hero, bot), true)
		t.eq(Teams.rivals(bot, foe), true)
		t.eq(Teams.friends(bot, foe), false)
		t.eq(Teams.friends(me, { team = "Lobby", player = 7, seat = 7 }), false)
		t.eq(Teams.role("Neutral", "Variant"), "Variant")
		t.eq(Teams.role("Lobby", "Hero"), "Lobby")
	end)

	t.test("guerra bot: fica com a briga boa, larga a velha, e troca quando pedem", function()
		local function fight(key: string, dist: number, quiet: number): any
			return { key = key, dist = dist, quiet = quiet, speed = 10, health = 1, power = false }
		end
		local punches, search = fight("a|b", 8, 0), fight("c|d", 250, 20)
		t.eq(WarRules.pick({}, nil, 0), nil)
		t.eq(WarRules.pick({ search, punches }, nil, 0), 2, "a que tem soco")
		t.eq(WarRules.pick({ search, punches }, "c|d", 3), 1, "não corta antes da hora")
		t.eq(WarRules.pick({ search, punches }, "c|d", 8), 2)
		t.eq(WarRules.pick({ punches, fight("e|f", 9, 0) }, "a|b", 10), 1, "duas iguais: fica")
		t.eq(WarRules.pick({ punches, fight("e|f", 9, 0) }, "a|b", 30), 2, "cansou")
		t.eq(WarRules.pick({ search, punches }, "a|b", 1, true), 1, "pediram outra")
		t.eq(WarRules.pick({ punches }, "a|b", 1, true), 1, "só tem essa")
		t.eq(WarRules.key("Bot 2", "Bot 1"), WarRules.key("Bot 1", "Bot 2"))
		local h, v = WarRules.reinforce(0, 0)
		t.ok(h == 3 and v == 3)
		h, v = WarRules.reinforce(0, 2)
		t.ok(h == 2 and v == 0)
		h, v = WarRules.reinforce(1, 4)
		t.ok(h == 0 and v == 0)
	end)

	t.test("takes: nunca o mesmo duas vezes, e combinam com a briga", function()
		local rng = Random.new(4)
		for i = 1, 60 do
			local last = ({ "orbit", "chase", "hunt" })[i % 3 + 1]
			for _, v in { { dist = 10, speed = 5 }, { dist = 70, speed = 90 }, { dist = 70, speed = 10 }, { dist = math.huge, speed = 90 } } do
				local deck = WarShots.deck({ dist = v.dist, speed = v.speed, hit = 9, last = last }, rng)
				t.ok(#deck > 0)
				t.eq(table.find(deck, last), nil, "repetiu")
				for _, kind in deck do
					t.ok(WarShots.Seconds[kind], kind)
					t.ok(not (v.speed < 45 and v.dist < 110 and (kind == "chase" or kind == "flyby")), "perseguição de quem está parado")
					t.ok(not (v.dist > 110 and WarShots.PAIR[kind]), "os dois juntos, longe demais")
				end
			end
		end
	end)

	-- Is `p` inside the picture of this camera?
	local function inside(eye: Vector3, target: Vector3, fov: number, aspect: number, p: Vector3): boolean
		local o = CFrame.lookAt(eye, target):PointToObjectSpace(p)
		local k = math.tan(math.rad(fov) / 2)
		return o.Z < 0 and math.abs(o.Y) <= -o.Z * k and math.abs(o.X) <= -o.Z * k * aspect
	end

	t.test("takes: os lutadores aparecem no quadro em PC, celular deitado e em pé", function()
		local rng = Random.new(9)
		for _, aspect in { 16 / 9, 2.16, 0.46 } do
			for _, gap in { Vector3.new(5, 0, 0), Vector3.new(20, 14, 6), Vector3.new(60, 30, -40) } do
				local a = { pos = Vector3.new(0, 100, 0), vel = gap.Unit * 60, heading = Vector3.new(gap.X, 0, gap.Z).Unit }
				local b = { pos = a.pos + gap, vel = Vector3.zero, heading = -a.heading }
				local scene = { a = a, b = b, line = a.heading, aspect = aspect }
				for kind in WarShots.Seconds do
					if kind == "fall" then
						continue
					end
					for _, side in { 1, -1 } do
						local shot = WarShots.new(kind, scene, side, "a", rng)
						for _, x in { 0, 0.5, 1 } do
							local eye, target, fov = WarShots.frame(shot, scene, shot.seconds * x)
							t.ok(eye == eye and fov > 5 and fov < 90, `{kind}: {fov}`)
							t.ok(inside(eye, target, fov, aspect, a.pos), `{kind} {aspect}: o principal saiu do quadro`)
							if WarShots.PAIR[kind] then
								t.ok(inside(eye, target, fov, aspect, b.pos), `{kind} {aspect} {gap}: o outro saiu do quadro`)
							end
							-- the camera stays on its side of the line between the two
							local out = scene.line:Cross(Vector3.yAxis) * side
							if kind == "orbit" or kind == "long" or kind == "wide" or kind == "low" or kind == "shoulder" then
								t.ok((eye - a.pos):Dot(out) > 0, `{kind} trocou de lado`)
							end
						end
					end
				end
			end
		end
	end)

	t.test("seguir: sem atraso em voo reto, sem balançar, e um corpo novo não é perseguido", function()
		local s = { pos = Vector3.zero, vel = Vector3.zero, heading = Vector3.zAxis }
		local at, over = Vector3.zero, 0
		for i = 1, 180 do
			at += Vector3.new(150 / 60, 0, 0)
			WarShots.follow(s, at, Vector3.xAxis, 1 / 60)
			if i > 60 then
				over = math.max(over, (s.pos - at).Magnitude)
			end
		end
		t.ok(over < 1.5, `atraso de {over} studs a 150`)
		t.ok(s.heading.X > 0.98, "vira para onde vai")
		WarShots.follow(s, Vector3.new(0, 0, 900), Vector3.xAxis, 1 / 60)
		t.eq(s.pos, Vector3.new(0, 0, 900))
	end)

	t.test("câmera: um minuto de briga na cidade, sem parede na frente, sem pulo dentro do take", function()
		local Cam = t.fresh(StarterPlayer.StarterPlayerScripts.Controllers.WarCamController)
		local made = {}
		local function body(name: string): any
			local m = Instance.new("Model")
			m.Name = name
			local root = Instance.new("Part")
			root.Name = "HumanoidRootPart"
			root.Size = Vector3.new(2, 2, 1)
			root.Anchored, root.CanCollide, root.CanQuery, root.Transparency = true, false, false, 1
			root.Parent = m
			m.PrimaryPart = root
			m.Parent = Workspace
			table.insert(made, m)
			return root
		end
		local a, b = body("WarA"), body("WarB")
		local ok, err = pcall(function()
			local k = Cam.newTake("WarA|WarB", Random.new(12))
			t.eq(Cam.ready(k), true)
			local street = CityLayout.streetCoord(0)
			local dt = 1 / 30
			local eyeBefore: Vector3?
			local hidden, frames, cuts, worst, worstKind = 0, 0, 0, 0, ""
			local kinds: { [string]: boolean } = {}
			local by: { [string]: number } = {}
			for i = 0, 1799 do
				local x = i * dt
				-- twenty seconds hand to hand, twenty of a chase along the street, twenty above the roofs
				if i == 600 or i == 1200 then -- another fight
					k, eyeBefore = Cam.newTake("WarA|WarB", Random.new(12 + i)), nil
				end
				local pa, pb
				if x < 20 then
					pa = Vector3.new(street + math.sin(x) * 3, 4, 60 + math.cos(x * 0.7) * 4)
					pb = pa + Vector3.new(math.cos(x * 0.6), 0, math.sin(x * 0.6)) * (4 + math.sin(x * 2) * 2)
				elseif x < 40 then
					pa = Vector3.new(street, 14, 60 + (x - 20) * 26)
					pb = pa + Vector3.new(math.sin(x) * 4, math.cos(x) * 3, 34 + math.sin(x * 0.5) * 12)
				else
					pa = Vector3.new(street + math.sin((x - 40) * 0.5) * 120, 330, 580 - (x - 40) * 22)
					pb = pa + Vector3.new(24, math.sin(x) * 8, 20)
				end
				a.CFrame = CFrame.lookAt(pa, Vector3.new(pb.X, pa.Y, pb.Z))
				b.CFrame = CFrame.lookAt(pb, Vector3.new(pa.X, pb.Y, pa.Z))
				if i % 90 == 0 and x < 20 then
					Cam.onHit(k, { victim = b.Parent, heavy = true })
				end
				t.eq(Cam.watch(k, dt, 16 / 9), true)
				local eye, target, fov, new = Cam.step(k, dt)
				t.ok(eye == eye and target == target and fov > 5, "conta quebrada")
				kinds[k.shot.kind] = true
				frames += 1
				local before = eyeBefore
				if new then
					cuts += 1
				elseif before then
					if (eye - before).Magnitude > worst then
						worst, worstKind = (eye - before).Magnitude, `{k.shot.kind} aos {math.floor(x * 10) / 10}s, puxada {math.floor(k.pull * 100)}%`
					end
				end
				eyeBefore = eye
				local lead = if k.shot.lead == "b" then pb else pa
				local params = RaycastParams.new()
				params.FilterDescendantsInstances = made
				local wall = Workspace:Raycast(lead + Vector3.yAxis, eye - lead - Vector3.yAxis, params)
				if wall then
					hidden += 1
					local what = `{k.shot.kind}: {wall.Instance:GetFullName()}`
					by[what] = (by[what] or 0) + 1
				end
			end
			local n = 0
			for _ in kinds do
				n += 1
			end
			local list = {}
			for what, times in by do
				table.insert(list, `{what} x{times}`)
			end
			t.ok(hidden / frames < 0.04, `escondido em {math.floor(hidden / frames * 100)}% do tempo: {table.concat(list, "; ")}`)
			t.ok(cuts >= 10 and cuts <= 32, `{cuts} cortes em um minuto`)
			t.ok(worst < 6, `pulo de {worst} studs dentro de um take: {worstKind}`)
			t.ok(n >= 6, `só {n} tipos de take`)
		end)
		for _, m in made do
			m:Destroy()
		end
		if not ok then
			error(err, 0)
		end
	end)

	t.test("câmera: um prédio caindo perto da briga entra no filme; longe, não", function()
		local Cam = t.fresh(StarterPlayer.StarterPlayerScripts.Controllers.WarCamController)
		local k = Cam.newTake("X|Y", Random.new(3))
		k.scene = { a = { pos = Vector3.new(0, 1000, 0), vel = Vector3.zero, heading = Vector3.zAxis }, b = nil, line = Vector3.xAxis, aspect = 1.7 }
		Cam.onCollapse(k, { min = Vector3.new(900, 900, 0), max = Vector3.new(960, 1000, 60) })
		t.eq(k.fall, nil)
		Cam.onCollapse(k, { min = Vector3.new(90, 900, 0), max = Vector3.new(150, 1000, 60) })
		t.ok(k.fall)
		t.eq(Cam.choose(k).kind, "fall")
		t.eq(k.fall, nil)
	end)

	t.test("câmera: botões de dedo, dentro da tela e fora das barras, nos três formatos", function()
		local Cam = t.fresh(StarterPlayer.StarterPlayerScripts.Controllers.WarCamController)
		local Kit = require(Shared.Ui.Kit) :: any
		for _, v in { { 1280, 720, false }, { 844, 390, true }, { 390, 844, true } } do
			local gui = Instance.new("Folder")
			local view = Kit.view(v[1], v[2], v[3])
			local panel = Cam.draw(gui, view, function() end)
			local c = panel.controls
			t.ok(c.Position.X.Offset >= 0 and c.Position.X.Offset + c.Size.X.Offset <= view.w, "fora da tela")
			t.ok(c.Position.Y.Offset + c.Size.Y.Offset <= view.h, "embaixo da tela")
			local n = 0
			for _, b in c:GetDescendants() do
				if b:IsA("GuiButton") then
					n += 1
					t.ok(b.Size.X.Offset >= 44 and b.Size.Y.Offset >= 44, b.Name)
				end
			end
			t.eq(n, 3)
			gui:Destroy()
		end
	end)
end

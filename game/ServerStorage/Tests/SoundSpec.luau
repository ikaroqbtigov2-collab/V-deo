--!strict
-- Sound: the table is sane, every name the code asks for exists, and the rules of what is heard.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local SoundData = t.fresh(Shared.Config.SoundData)
	local SoundRules = t.fresh(Shared.Audio.SoundRules)

	t.test("tabela de sons: ids, volumes e distâncias fazem sentido", function()
		local n = 0
		for name, d in SoundData.List do
			n += 1
			t.ok(#d.ids > 0 and #d.label > 2, `{name}: id e nome`)
			for _, id in d.ids do
				t.ok(id > 1000000000 and id % 1 == 0, `{name}: id {id}`)
			end
			t.ok(d.volume > 0 and d.volume <= 0.8, `{name}: volume`)
			t.ok((d.near == nil) == (d.far == nil) and (d.far == nil or d.far > d.near), `{name}: distância`)
			if d.pitch then
				t.ok(d.pitch[1] >= 0.5 and d.pitch[1] <= d.pitch[2] and d.pitch[2] <= 2, `{name}: tom`)
			end
			t.ok(not (d.cut and d.loop), `{name}: um laço não tem corte`)
			t.ok(d.with == nil or (SoundData.List[d.with] ~= nil and SoundData.List[d.with].with == nil), `{name}: acompanhamento`)
		end
		t.eq(#SoundData.Order, n, "ordem do menu de teste")
	end)

	t.test("todo som pedido no código existe, e todo som é usado", function()
		local all = ""
		for _, m in StarterPlayer.StarterPlayerScripts.Controllers:GetChildren() do
			if m:IsA("ModuleScript") then
				all ..= m.Source
			end
		end
		all ..= Shared.Audio.SoundRules.Source .. Shared.Config.SoundData.Source
		for _, call in { "play", "loop", "stop" } do
			for name in string.gmatch(all, `SoundKit%.{call}%("(%w+)"`) do
				t.ok(SoundData.List[name], `som pedido e não existe: {name}`)
			end
		end
		for name in SoundData.List do
			local used = string.find(all, `"{name}"`, 1, true) ~= nil or name == "Dash" or name == "Impulse"
				or string.find(all, `out.{name}`, 1, true) ~= nil or string.find(all, `backs.{name}`, 1, true) ~= nil
			t.ok(used, `som que ninguém toca: {name}`)
		end
	end)

	t.test("música: saguão, luta, último minuto e silêncio no resultado", function()
		t.eq(SoundRules.music("Intermission", false, 20), "LobbyMusic", "saguão")
		t.eq(SoundRules.music("Match", false, 20), "LobbyMusic", "quem ficou no saguão")
		t.eq(SoundRules.music("Match", true, 300), "FightMusic", "luta")
		t.eq(SoundRules.music("Match", true, 60), "LastMinuteMusic", "último minuto")
		t.eq(SoundRules.music("Match", true, nil), "FightMusic", "partida sem fim")
		t.eq(SoundRules.music("Result", true, 5), nil, "resultado")
	end)

	t.test("motor sobe de marcha, vento cresce, passada acompanha a corrida", function()
		local idle, quiet = SoundRules.engine(0, 78)
		local top, loud = SoundRules.engine(78, 78)
		t.ok(idle < 1 and top > 1.5 and loud > quiet, "motor")
		local before = SoundRules.engine(19, 78)
		local after = SoundRules.engine(20, 78)
		t.ok(after < before, "a rotação cai na troca de marcha")
		local _, still = SoundRules.wind(10)
		local _, fast = SoundRules.wind(180)
		t.eq(still, 0, "sem vento parado")
		t.ok(fast > 0.9, "vento no impulso")
		t.ok(SoundRules.stride(28) > SoundRules.stride(16), "passada")
		t.ok(SoundRules.height(0) == 1 and SoundRules.height(900) < 0.2, "a rua some no alto")
	end)

	t.test("um lote de pedaços vira poucos sons, no lugar mais perto", function()
		local list = {}
		for i = 1, 20 do
			table.insert(list, { p = Vector3.new(i * 10, 0, 0), s = Vector3.new(1, 1, 1), k = "Glass" })
			table.insert(list, { p = Vector3.new(i * 10, 5, 0), s = Vector3.new(2, 2, 2), k = "Chunk" })
		end
		local out = SoundRules.breaks(list, Vector3.zero)
		t.eq(out.Glass, Vector3.new(10, 0, 0), "vidro mais perto")
		t.ok(out.Wall ~= nil and out.WallBig == nil, "parede pequena")
		table.insert(list, { p = Vector3.new(50, 0, 0), s = Vector3.new(10, 10, 10), k = "Chunk" })
		out = SoundRules.breaks(list, Vector3.zero)
		t.ok(out.WallBig ~= nil and out.Wall == nil, "parede grande")
		t.eq(next(SoundRules.breaks("x", Vector3.zero)), nil, "lixo não quebra")
	end)

	t.test("um aviso com hora toca uma vez só", function()
		t.ok(SoundRules.passed(0.9, 1.1, 1), "passou")
		t.ok(not SoundRules.passed(1.1, 1.3, 1), "já tinha passado")
		t.ok(not SoundRules.passed(-1, 14, 1), "quem chega no meio não ouve o começo")
	end)

	t.test("tocador: laço entra e sai sem sobrar nada, e o volume segue o ajuste", function()
		local Kit = t.fresh(Shared.Audio.SoundKit)
		local before = #SoundService:GetChildren()
		Kit.setVolumes(1, 0.5)
		local l = Kit.loop("Fire")
		Kit.fade(l, 1, 0.2)
		for _ = 1, 10 do
			Kit.step(0.05)
		end
		t.ok(math.abs(l.sound.Volume - SoundData.List.Fire.volume * 0.5) < 0.01, "volume do ajuste")
		Kit.setVolumes(1, 0)
		Kit.step(0.05)
		t.ok(l.sound.Volume <= 0.001 or not l.sound.Playing, "mudo é mudo")
		Kit.finish(l, 0.1)
		for _ = 1, 6 do
			Kit.step(0.05)
		end
		local _, loops = Kit.count()
		t.eq(loops, 0, "laço removido")
		t.ok(not Kit.play("NaoExiste"), "nome errado não quebra")
		t.ok(not Kit.play("Hit", Vector3.new(9e4, 0, 0)), "longe demais não toca")
		Kit.clear()
		t.eq(Workspace:FindFirstChild("ClientSounds"), nil, "sem peça sobrando")
		t.eq(#SoundService:GetChildren(), before, "sem som sobrando")
	end)
end

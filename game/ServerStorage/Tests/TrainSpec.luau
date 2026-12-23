--!strict
-- The lobby train's timeline (TrainTimeline) and the built train in Workspace.Lobby.Platform.Train.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

return function(t: any)
	local TrainTimeline = t.fresh(ReplicatedStorage.Shared.Lobby.TrainTimeline)
	local MatchConfig = t.fresh(ReplicatedStorage.Shared.Config.MatchConfig)
	local T = TrainTimeline

	t.test("o trem espera no túnel, chega, para e vai embora", function()
		t.eq(T.trainX(-5), -T.FAR, "antes: túnel oeste")
		t.eq(T.trainX(0.5), -T.FAR, "ainda no túnel")
		t.eq(T.trainX(T.ARRIVE1), 0, "parado na plataforma")
		t.eq(T.trainX(12), 0, "parado durante o embarque")
		t.eq(T.trainX(T.LEAVE1), T.FAR, "saiu pelo túnel leste")
		t.eq(T.trainX(T.TOTAL + 1), -T.FAR, "depois: volta a esperar no oeste")
		local last = -math.huge
		for s = T.ARRIVE0, T.ARRIVE1, 0.25 do
			local x = T.trainX(s)
			t.ok(x >= last, `chegada sempre avança ({s})`)
			last = x
		end
		t.ok(T.trainX(7) > -2, "freia no fim: a 1 s do fim já está a menos de 2 studs")
		t.ok(T.moving(4) and not T.moving(12) and T.moving(20), "só se move na chegada e na saída")
	end)

	t.test("portas e lâmpadas", function()
		t.eq(T.doorOpen(5), 0, "fechadas na chegada")
		t.eq(T.doorOpen(10), 1, "abertas no embarque")
		t.eq(T.doorOpen(T.CLOSE1), 0, "fecham antes de sair")
		t.eq(T.doorOpen(20), 0, "fechadas na saída")
		local blinked = false
		for s = T.OPEN0 - 0.6, T.OPEN1, 0.02 do
			blinked = blinked or T.lampOn(s)
		end
		t.ok(blinked, "a lâmpada pisca antes de abrir")
		t.eq(T.lampOn(12), false, "apagada com as portas paradas")
	end)

	t.test("câmera entra e a tela escurece", function()
		t.eq(T.cameraAlpha(T.CAM0), 0, "começa na câmera do jogador")
		t.eq(T.cameraAlpha(T.CAM1), 1, "termina na porta")
		t.eq(T.fade(10), 0, "sem escurecer no começo do movimento")
		t.eq(T.fade(T.CAM1), 1, "preto ao entrar")
		t.eq(T.fade(14), 1, "continua preto até o teleporte")
		t.ok(T.title(13.5) > 0.9, "título PARTIDA no preto")
		t.ok(T.doorOpen(T.CAM0) > 0.8, "portas já abertas quando a câmera sai")
	end)

	t.test("teleporte no fim do sorteio", function()
		t.eq(MatchConfig.DraftSeconds, T.TELEPORT, "DraftSeconds = momento do teleporte")
		t.ok(T.CAM1 < T.TELEPORT and T.TELEPORT <= T.CLOSE0, "preto cobre o teleporte; portas fecham depois")
	end)

	t.test("portas por time", function()
		t.eq(T.doorFor("Hero", 1), "A1", "herói 1")
		t.eq(T.doorFor("Hero", 4), "A1", "herói 4 volta para a porta 1")
		t.eq(T.doorFor("Variant", 3), "B3", "variante 3")
		t.eq(T.doorX("B2"), 34, "porta B2")
		t.eq(T.doorX("C1"), nil, "porta inválida")
		local cf = T.cameraEnd("A1")
		t.ok(cf ~= nil, "fim da câmera")
		local lp = T.LOBBY_ORIGIN:PointToObjectSpace((cf :: CFrame).Position)
		t.ok(lp.Z > 36.2 and lp.Z < 38.5, "câmera termina no vão da porta")
		t.ok((cf :: CFrame).LookVector.Z > 0.9, "olhando para dentro do vagão")
	end)

	t.test("trem pelo menu: trechos da mesma linha do tempo, câmera parada na plataforma", function()
		local Train = t.fresh(game:GetService("StarterPlayer").StarterPlayerScripts.Controllers.TrainController)
		for name, show in Train.SHOWS do
			t.ok(show.from >= 0 and show.to > show.from + 5 and show.to <= T.TOTAL, name)
			local at = Train.VIEWS[name].Position
			t.ok(at.Z < T.TRACK_Z - 8 and at.Y > 4 and at.Y < 14, `{name}: fora dos trilhos, em pé na plataforma`)
		end
		t.eq(T.trainX(Train.SHOWS.Arrive.to), 0, "chegou")
		t.eq(T.doorOpen(Train.SHOWS.Arrive.to), 1, "abriu as portas")
		t.eq(T.fade(Train.SHOWS.Board.to), 1, "o embarque acaba no preto")
		t.ok(T.trainX(Train.SHOWS.Leave.to) > 80, "saiu")
	end)

	t.test("trem montado no lobby", function()
		local train = Workspace:FindFirstChild("Lobby") and Workspace.Lobby:FindFirstChild("Platform")
			and Workspace.Lobby.Platform:FindFirstChild("Train")
		t.ok(train, "Lobby.Platform.Train existe")
		for _, name in { "CarA", "CarB" } do
			local car = train:FindFirstChild(name)
			t.ok(car, name)
			t.eq(#car.Doors:GetChildren(), 6, `{name}: 6 folhas de porta`)
			t.eq(#car.Wheels:GetChildren(), 8, `{name}: 8 rodas`)
			local parts = 0
			for _, d in car:GetDescendants() do
				if d:IsA("BasePart") then
					parts += 1
					if d.CanCollide then
						error(`{name}: {d.Name} colide (o trem é só visual)`, 0)
					end
				end
			end
			t.ok(parts > 1000, `{name}: {parts} peças`)
		end
		local barrier = Workspace.Lobby.Platform:FindFirstChild("EdgeBarrier") :: BasePart?
		t.ok(barrier and barrier.CanCollide and barrier.Transparency == 1, "barreira invisível na beira")
	end)
end

--!strict
-- Rate limiter, pt-BR formatting and the remote list.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

return function(t: any)
	local Util = ReplicatedStorage.Shared.Util
	local RateLimiter = t.fresh(Util.RateLimiter)
	local Format = t.fresh(Util.Format)
	local Net = t.fresh(Util.Net)

	t.test("limite de frequência: rajada, bloqueio e recarga", function()
		local clock = 0
		local limiter = RateLimiter.new(3, 2, function()
			return clock
		end)
		t.ok(limiter:allow("p"), "1")
		t.ok(limiter:allow("p"), "2")
		t.ok(limiter:allow("p"), "3")
		t.eq(limiter:allow("p"), false, "4 bloqueado")
		t.ok(limiter:allow("q"), "outro jogador independente")
		clock = 0.5
		t.ok(limiter:allow("p"), "recarregou 1 token")
		t.eq(limiter:allow("p"), false, "sem token de novo")
		limiter:forget("p")
		t.ok(limiter:allow("p"), "esquecido volta cheio")
	end)

	t.test("formato brasileiro", function()
		t.eq(Format.number(1500), "1.500", "milhar")
		t.eq(Format.number(7500000), "7.500.000", "milhões")
		t.eq(Format.number(600), "600", "centena")
		t.eq(Format.clock(600), "10:00", "10 minutos")
		t.eq(Format.clock(75.2), "1:16", "arredonda para cima")
		t.eq(Format.clock(-3), "0:00", "negativo")
	end)

	t.test("remotes declarados com direção", function()
		for name, dir in Net.Remotes do
			t.ok(dir == "S2C" or dir == "C2S", `{name} sem direção`)
		end
	end)
end

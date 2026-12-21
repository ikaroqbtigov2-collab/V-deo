--!strict
-- Profile defaults, migration, settings validation and session locking with a fake store.

local ServerScriptService = game:GetService("ServerScriptService")

-- Fake DataStore with UpdateAsync semantics: nil from the transform cancels the write.
local function fakeStore()
	local data: { [string]: any } = {}
	local store = { failNext = false, data = data }
	function store.UpdateAsync(self: any, key: string, transform: (any) -> any)
		if self.failNext then
			self.failNext = false
			error("DataStore request failed (simulated)")
		end
		local current = data[key]
		local copy = if current ~= nil then table.clone(current) else nil
		local result = transform(copy)
		if result ~= nil then
			data[key] = result
		end
		return result
	end
	return store
end

return function(t: any)
	local Rules = ServerScriptService.Rules
	local Schema = t.fresh(Rules.ProfileSchema)
	local Store = t.fresh(Rules.ProfileStore)
	local FREE = { "Rookie", "Dash" }

	local function migrate(raw)
		return Schema.migrate(raw, FREE, 0)
	end

	t.test("perfil novo tem os heróis grátis e versão atual", function()
		local p = migrate(nil)
		t.eq(p.version, Schema.CURRENT_VERSION, "versão")
		t.ok(p.ownedHeroes.Rookie and p.ownedHeroes.Dash, "heróis grátis")
		t.eq(p.equippedHero, "Rookie", "equipado")
		t.eq(p.credits, 0, "créditos")
	end)

	t.test("perfil danificado é consertado sem perder o que é válido", function()
		local p = migrate({ version = 0, credits = -50, ownedHeroes = { Titan = true }, equippedHero = "Volt", settings = { musicVolume = "alto" } })
		t.eq(p.credits, 0, "créditos negativos")
		t.ok(p.ownedHeroes.Titan, "manteve herói comprado")
		t.ok(p.ownedHeroes.Rookie, "garantiu grátis")
		t.eq(p.equippedHero, "Rookie", "equipado sem posse volta ao grátis")
		t.eq(p.settings.musicVolume, 0.6, "configuração com tipo errado volta ao padrão")
		t.eq(type(p.stats), "table", "stats criado")
	end)

	t.test("configurações: aceita válidas, recusa lixo", function()
		t.ok(Schema.validateSetting("musicVolume", 0.3), "volume")
		local ok, v = Schema.validateSetting("sensitivity", 99)
		t.ok(ok and v == 3, "limitado ao máximo")
		t.eq((Schema.validateSetting("musicVolume", 0 / 0)), false, "NaN")
		t.eq((Schema.validateSetting("musicVolume", math.huge)), false, "infinito")
		t.eq((Schema.validateSetting("credits", 1)), false, "chave não permitida")
		t.eq((Schema.validateSetting("quality", "Ultra")), false, "enum fora da lista")
		t.eq((Schema.validateSetting("reduceFlashes", "sim")), false, "boolean com tipo errado")
		t.eq((Schema.validateSetting(nil, 1)), false, "chave nil")
	end)

	t.test("trava de sessão: carrega, bloqueia outro servidor, salva e libera", function()
		local s = fakeStore()
		local result, data = Store.load(s, "u_1", "serverA", 1000, migrate)
		t.eq(result, "ok", "primeira carga")
		data.credits = 300
		t.eq((Store.save(s, "u_1", "serverA", data, 1010, false)), "ok", "salvar com trava")
		local r2 = Store.load(s, "u_1", "serverB", 1020, migrate)
		t.eq(r2, "locked", "outro servidor não pega")
		t.eq((Store.save(s, "u_1", "serverA", data, 1030, true)), "ok", "liberar")
		local r3, d3 = Store.load(s, "u_1", "serverB", 1040, migrate)
		t.eq(r3, "ok", "depois de liberar")
		t.eq(d3.credits, 300, "dados preservados")
	end)

	t.test("trava abandonada expira", function()
		local s = fakeStore()
		Store.load(s, "u_2", "crashed", 0, migrate)
		local result = Store.load(s, "u_2", "serverB", Store.LOCK_TTL + 1, migrate)
		t.eq(result, "ok", "trava velha")
	end)

	t.test("servidor que perdeu a trava não sobrescreve", function()
		local s = fakeStore()
		local _, data = Store.load(s, "u_3", "serverA", 0, migrate)
		Store.load(s, "u_3", "serverB", Store.LOCK_TTL + 5, migrate)
		data.credits = 999999
		t.eq((Store.save(s, "u_3", "serverA", data, Store.LOCK_TTL + 6, false)), "lost", "perdeu")
		t.eq(s.data.u_3.data.credits, 0, "dados do outro servidor intactos")
	end)

	t.test("falha do DataStore vira 'error' sem quebrar", function()
		local s = fakeStore()
		s.failNext = true
		local result = Store.load(s, "u_4", "serverA", 0, migrate)
		t.eq(result, "error", "carga")
		Store.load(s, "u_4", "serverA", 0, migrate)
		s.failNext = true
		t.eq((Store.save(s, "u_4", "serverA", migrate(nil), 1, false)), "error", "salvar")
	end)
end

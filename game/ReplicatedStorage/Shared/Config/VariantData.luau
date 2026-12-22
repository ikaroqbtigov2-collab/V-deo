--!strict
-- Variants: villains drawn at random by the server. All of them fly.
-- Adding a variant = adding an entry here (+ 2 skins in SkinData).
local Types = require(script.Parent.Parent.Types)

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local VariantData: { [string]: Types.VariantDef } = {
	Tyrant = {
		id = "Tyrant",
		name = "Tirano",
		health = 1000,
		style = "Equilibrado",
		order = 1,
		description = "Voa, agarra e arremessa. Sem ponto fraco claro e sem ponto forte também.",
		abilities = {
			Q = { id = "TyrantFlyingCharge", name = "Investida voadora", kind = "dash" },
			E = { id = "TyrantGrabThrow", name = "Agarrar e arremessar", kind = "pull" },
			R = { id = "TyrantSonicClap", name = "Palma sônica", kind = "area" },
			G = { id = "TyrantMeteorDrop", name = "Queda Meteoro", kind = "area" },
		},
		palette = { primary = rgb(150, 20, 30), secondary = rgb(30, 30, 35), accent = rgb(230, 190, 60), effect = rgb(255, 80, 60) },
	},
	Butcher = {
		id = "Butcher",
		name = "Carniceiro",
		health = 1150,
		style = "Lento e pesado",
		order = 2,
		description = "Muita vida, anda devagar. Joga carros e derruba prédios inteiros.",
		abilities = {
			Q = { id = "ButcherChargedPunch", name = "Soco carregado", kind = "dash" },
			E = { id = "ButcherCarThrow", name = "Arremessar carro", kind = "projectile" },
			R = { id = "ButcherStomp", name = "Pisão", kind = "area" },
			G = { id = "ButcherBuildingDown", name = "Prédio Abaixo", kind = "area" },
		},
		palette = { primary = rgb(110, 40, 30), secondary = rgb(80, 80, 85), accent = rgb(200, 60, 40), effect = rgb(255, 120, 60) },
	},
	Comet = {
		id = "Comet",
		name = "Cometa",
		health = 800,
		style = "Muito rápido",
		order = 3,
		description = "O mais rápido da cidade. Bate em sequência e foge antes da resposta.",
		abilities = {
			Q = { id = "CometStrafe", name = "Rasante", kind = "dash" },
			E = { id = "CometBarrage", name = "Golpes em sequência", kind = "area" },
			R = { id = "CometAirSpin", name = "Giro no ar", kind = "area" },
			G = { id = "CometSoundBarrier", name = "Barreira do Som", kind = "dash" },
		},
		palette = { primary = rgb(200, 30, 60), secondary = rgb(255, 150, 40), accent = rgb(255, 240, 200), effect = rgb(255, 170, 70) },
	},
	Eclipse = {
		id = "Eclipse",
		name = "Eclipse",
		health = 900,
		style = "Controle",
		order = 4,
		description = "Deixa os heróis lentos e puxa quem chega perto. O especial apaga a tela deles.",
		abilities = {
			Q = { id = "EclipseDarkPulse", name = "Pulso sombrio", kind = "projectile" },
			E = { id = "EclipsePull", name = "Puxão", kind = "pull" },
			R = { id = "EclipseSlowZone", name = "Zona lenta", kind = "area" },
			G = { id = "EclipseTotalNight", name = "Noite Total", kind = "status" },
		},
		palette = { primary = rgb(60, 20, 70), secondary = rgb(20, 20, 25), accent = rgb(200, 30, 50), effect = rgb(170, 60, 200) },
	},
	Ember = {
		id = "Ember",
		name = "Brasa",
		health = 900,
		style = "Área",
		order = 5,
		description = "Atira raio pelos olhos e deixa um rastro que queima quem pisa.",
		abilities = {
			Q = { id = "EmberEyeBeam", name = "Raio dos olhos", kind = "projectile" },
			E = { id = "EmberBurst", name = "Explosão curta", kind = "area" },
			R = { id = "EmberHotTrail", name = "Rastro quente", kind = "area" },
			G = { id = "EmberFallenSun", name = "Sol Caído", kind = "area" },
		},
		palette = { primary = rgb(210, 50, 20), secondary = rgb(50, 25, 20), accent = rgb(255, 190, 40), effect = rgb(255, 130, 30) },
	},
	Warden = {
		id = "Warden",
		name = "Carcereiro",
		health = 1100,
		style = "Defesa",
		order = 6,
		description = "Puxa com corrente e levanta muralha no caminho. Devolve quem ataca de frente.",
		abilities = {
			Q = { id = "WardenChain", name = "Corrente", kind = "pull" },
			E = { id = "WardenWall", name = "Muralha", kind = "shield" },
			R = { id = "WardenCounter", name = "Contra-ataque", kind = "status" },
			G = { id = "WardenAerialPrison", name = "Prisão Aérea", kind = "status" },
		},
		palette = { primary = rgb(70, 75, 85), secondary = rgb(160, 30, 35), accent = rgb(180, 180, 190), effect = rgb(255, 70, 70) },
	},
	Howl = {
		id = "Howl",
		name = "Uivo",
		health = 850,
		style = "Som",
		order = 7,
		description = "Grita em cone e estoura vidros. Bom para destruir rápido.",
		abilities = {
			Q = { id = "HowlConeScream", name = "Grito em cone", kind = "area" },
			E = { id = "HowlEcho", name = "Eco", kind = "projectile" },
			R = { id = "HowlSonicLeap", name = "Salto sônico", kind = "dash" },
			G = { id = "HowlShatteredGlass", name = "Vidro Quebrado", kind = "area" },
		},
		palette = { primary = rgb(170, 30, 90), secondary = rgb(40, 35, 50), accent = rgb(230, 230, 240), effect = rgb(255, 90, 160) },
	},
	Mirror = {
		id = "Mirror",
		name = "Reflexo",
		health = 850,
		style = "Engano",
		order = 8,
		description = "Cria cópias falsas e troca de lugar com elas. Confunde o time inteiro.",
		abilities = {
			Q = { id = "MirrorFakeCopy", name = "Cópia falsa", kind = "status" },
			E = { id = "MirrorSwap", name = "Troca de lugar", kind = "dash" },
			R = { id = "MirrorReturnBlow", name = "Devolver golpe", kind = "shield" },
			G = { id = "MirrorThreeOfMe", name = "Três de Mim", kind = "status" },
		},
		palette = { primary = rgb(190, 30, 40), secondary = rgb(200, 205, 215), accent = rgb(90, 90, 110), effect = rgb(255, 110, 120) },
	},
}

return VariantData

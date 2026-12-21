--!strict
-- Heroes the player buys and equips. Adding a hero = adding an entry here (+ 2 skins in SkinData).
-- Ability `kind` names the reusable combat block that Slice 3 wires up.
local Types = require(script.Parent.Parent.Types)

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local HeroData: { [string]: Types.HeroDef } = {
	Rookie = {
		id = "Rookie",
		name = "Novato",
		flies = true,
		price = 0,
		health = 650,
		order = 1,
		description = "Recém-chegado à cidade, voa rápido e não desiste nunca.",
		abilities = {
			Q = { id = "RookieForwardPunch", name = "Soco avante", kind = "dash" },
			E = { id = "RookieQuickRise", name = "Subida rápida", kind = "dash" },
			R = { id = "RookieGuard", name = "Guarda", kind = "shield" },
			G = { id = "RookieLastStand", name = "Última Força", kind = "status" },
		},
		palette = { primary = rgb(52, 120, 220), secondary = rgb(245, 245, 245), accent = rgb(255, 205, 60), effect = rgb(120, 200, 255) },
	},
	Dash = {
		id = "Dash",
		name = "Disparo",
		flies = false,
		price = 0,
		health = 600,
		order = 2,
		description = "A pessoa mais rápida do bairro. Corre pelas paredes atrás de quem voa.",
		abilities = {
			Q = { id = "DashSprint", name = "Corrida", kind = "dash" },
			E = { id = "DashSlide", name = "Rasteira", kind = "dash" },
			R = { id = "DashSpinKick", name = "Chute giratório", kind = "area" },
			G = { id = "DashThousandSteps", name = "Mil Passos", kind = "dash" },
		},
		palette = { primary = rgb(255, 170, 40), secondary = rgb(40, 40, 48), accent = rgb(255, 240, 120), effect = rgb(255, 210, 90) },
	},
	Skylark = {
		id = "Skylark",
		name = "Cotovia",
		flies = true,
		price = 1500,
		health = 580,
		order = 3,
		description = "Domina o vento entre os prédios e ataca de cima.",
		abilities = {
			Q = { id = "SkylarkDive", name = "Mergulho", kind = "dash" },
			E = { id = "SkylarkWindGust", name = "Rajada de vento", kind = "projectile" },
			R = { id = "SkylarkAirDodge", name = "Esquiva aérea", kind = "dash" },
			G = { id = "SkylarkHurricaneEye", name = "Olho do Furacão", kind = "pull" },
		},
		palette = { primary = rgb(120, 210, 200), secondary = rgb(250, 250, 240), accent = rgb(60, 110, 160), effect = rgb(200, 255, 245) },
	},
	Hook = {
		id = "Hook",
		name = "Gancho",
		flies = false,
		price = 2000,
		health = 620,
		order = 4,
		description = "Atravessa a cidade pendurado em cabos de aço.",
		abilities = {
			Q = { id = "HookGrapple", name = "Gancho", kind = "projectile" },
			E = { id = "HookYank", name = "Puxar inimigo", kind = "pull" },
			R = { id = "HookSwingKick", name = "Chute de balanço", kind = "dash" },
			G = { id = "HookCableWeb", name = "Teia de Cabos", kind = "area" },
		},
		palette = { primary = rgb(90, 90, 100), secondary = rgb(230, 70, 60), accent = rgb(250, 220, 80), effect = rgb(200, 200, 210) },
	},
	Bastion = {
		id = "Bastion",
		name = "Baluarte",
		flies = false,
		price = 3500,
		health = 850,
		order = 5,
		description = "Escudo vivo do time. Segura a variante enquanto os outros batem.",
		abilities = {
			Q = { id = "BastionShield", name = "Escudo", kind = "shield" },
			E = { id = "BastionShove", name = "Empurrão", kind = "area" },
			R = { id = "BastionTaunt", name = "Provocar", kind = "status" },
			G = { id = "BastionFortress", name = "Fortaleza", kind = "shield" },
		},
		palette = { primary = rgb(70, 140, 90), secondary = rgb(220, 210, 180), accent = rgb(200, 160, 60), effect = rgb(150, 255, 170) },
	},
	Volt = {
		id = "Volt",
		name = "Volt",
		flies = true,
		price = 4500,
		health = 600,
		order = 6,
		description = "Carrega a energia da rede elétrica da cidade.",
		abilities = {
			Q = { id = "VoltBolt", name = "Raio", kind = "projectile" },
			E = { id = "VoltBlink", name = "Teleporte curto", kind = "dash" },
			R = { id = "VoltField", name = "Campo elétrico", kind = "area" },
			G = { id = "VoltStorm", name = "Tempestade", kind = "area" },
		},
		palette = { primary = rgb(40, 50, 90), secondary = rgb(255, 225, 50), accent = rgb(120, 220, 255), effect = rgb(255, 240, 110) },
	},
	Medic = {
		id = "Medic",
		name = "Socorro",
		flies = true,
		price = 5000,
		health = 600,
		order = 7,
		description = "Socorrista voadora. Mantém o time de pé.",
		abilities = {
			Q = { id = "MedicHeal", name = "Cura em alvo", kind = "status" },
			E = { id = "MedicBarrier", name = "Barreira", kind = "shield" },
			R = { id = "MedicBoost", name = "Impulso", kind = "status" },
			G = { id = "MedicRescue", name = "Resgate", kind = "status" },
		},
		palette = { primary = rgb(245, 245, 245), secondary = rgb(230, 60, 80), accent = rgb(110, 200, 140), effect = rgb(160, 255, 190) },
	},
	Titan = {
		id = "Titan",
		name = "Titã",
		flies = false,
		price = 7500,
		health = 900,
		order = 8,
		description = "Força bruta a favor da cidade. Ergue o que estiver na frente.",
		abilities = {
			Q = { id = "TitanLeap", name = "Salto enorme", kind = "dash" },
			E = { id = "TitanLift", name = "Erguer objeto", kind = "projectile" },
			R = { id = "TitanQuake", name = "Terremoto", kind = "area" },
			G = { id = "TitanColossalFist", name = "Punho Colossal", kind = "area" },
		},
		palette = { primary = rgb(130, 90, 60), secondary = rgb(60, 70, 110), accent = rgb(240, 190, 70), effect = rgb(255, 200, 120) },
	},
}

return HeroData

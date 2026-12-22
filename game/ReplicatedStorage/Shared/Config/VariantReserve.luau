--!strict
-- Ability kits waiting for a rig: not drawn, not shown in the shop. To bring one back, put its rig in
-- ReplicatedStorage.VariantRigs, move the entry to VariantData and add `rig = "<id>"`.
local Types = require(script.Parent.Parent.Types)

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local VariantReserve: { [string]: Types.VariantDef } = {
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

return VariantReserve

--!strict
-- Heroes the player buys and equips. Adding a hero = adding an entry here, its numbers in AbilityKit
-- and, for a whole body of its own, a rig in ReplicatedStorage.HeroRigs (`rig`).
-- Ability `kind` names the block that runs it: the shared ones live in CombatService, the eye laser
-- in Services/Abilities/LaserKit, the magnetism in MagnetKit, El Colorado's hammer and horn in ColoradoKit
-- and Unbreakable's in UnbreakableKit.
local Types = require(script.Parent.Parent.Types)

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local HeroData: { [string]: Types.HeroDef } = {
	Flare = {
		id = "Flare",
		name = "Fulgor",
		flies = false,
		travel = "Plana com o laser e dirige",
		car = "drive",
		price = 0,
		health = 640,
		order = 1,
		rig = "Flare",
		description = "Atira laser pelos olhos, plana se mirar no chão e dirige os carros da rua. Se os olhos esquentarem demais, fica cego e sem laser por um tempo.",
		abilities = {
			Q = { id = "FlareBolts", name = "Rajada Ocular", kind = "bolts" },
			E = { id = "FlareBeam", name = "Raio Contínuo", kind = "beam" },
			R = { id = "FlareThrust", name = "Propulsão", kind = "thrust" },
			G = { id = "FlareSolar", name = "Olhar Solar", kind = "beam", text = "Um raio enorme que atravessa tudo por três segundos, sem superaquecer." },
		},
		palette = { primary = rgb(52, 50, 54), secondary = rgb(150, 24, 26), accent = rgb(255, 226, 214), effect = rgb(255, 46, 34) },
	},
	Magnet = {
		id = "Magnet",
		name = "Ímã",
		flies = false,
		travel = "Voa em cima de carro",
		price = 0,
		health = 700,
		order = 2,
		rig = "Magnet",
		description = "Puxa carros e sucata para arremessar, voa em cima deles e, no especial, arranca prédios do chão.",
		abilities = {
			Q = { id = "MagnetThrow", name = "Arremesso de Carro", kind = "metalThrow" },
			E = { id = "MagnetBall", name = "Esfera de Sucata", kind = "metalBall" },
			R = { id = "MagnetRide", name = "Montaria de Aço", kind = "metalRide" },
			G = { id = "MagnetSkyfall", name = "Queda dos Prédios", kind = "skyfall" },
		},
		palette = { primary = rgb(46, 42, 54), secondary = rgb(92, 40, 150), accent = rgb(226, 204, 255), effect = rgb(160, 66, 255) },
	},
	Colorado = {
		id = "Colorado",
		name = "El Colorado",
		flies = false,
		travel = "Anda, pula em cima do alvo e dirige",
		car = "drive",
		price = 0,
		health = 660,
		order = 3,
		rig = "Colorado",
		description = "Atrapalhado e corajoso. A buzina paralisa uma variante, até no ar, e guarda os golpes do time para o final. Sozinho, ele salta até ela e bate enquanto dá tempo.",
		abilities = {
			Q = { id = "ColoradoHammer", name = "Chipote Chillón", kind = "hammer" },
			E = { id = "ColoradoHorn", name = "Buzina Paralisadora", kind = "horn" },
			R = { id = "ColoradoAntennae", name = "Anteninhas de Vinil", kind = "antennae" },
			G = { id = "ColoradoSurprise", name = "Combo Surpresa", kind = "surprise" },
		},
		palette = { primary = rgb(176, 28, 30), secondary = rgb(238, 190, 44), accent = rgb(255, 240, 200), effect = rgb(255, 196, 58) },
	},
	Unbreakable = {
		id = "Unbreakable",
		name = "Unbreakable",
		flies = true,
		travel = "Voa e corre atrás do alvo",
		price = 0,
		health = 760,
		order = 4,
		rig = "Unbreakable",
		description = "Voa, persegue e bate de perto, no céu e na rua. Quase não tem ataque de longe: errou, fica aberto.",
		passive = { id = "momentum", name = "Sangue quente", text = "Acertar enche o impulso. Cheio, o próximo golpe forte vence o bloqueio e empurra todos em volta." },
		abilities = {
			Q = { id = "UnbreakableOrbit", name = "Quebra-órbita", kind = "orbit", text = "No chão, um gancho que joga para cima. No ar, um giro e um soco que manda longe. Se errar, demora a se recompor." },
			E = { id = "UnbreakablePursuit", name = "Perseguição implacável", kind = "pursuit", text = "Escolhe um alvo e avança até bater com o corpo. Se acertar, aperte de novo para mais um golpe. Dá para desviar." },
			R = { id = "UnbreakableExpress", name = "Devolução expressa", kind = "express", text = "Agarra e joga: para cima, se estiver no chão, ou contra a rua, se estiver no ar. Chegar rápido aumenta o impacto." },
			G = { id = "UnbreakableRelentless", name = "Não vou parar!", kind = "relentless", text = "Persegue um só alvo com socos, agarrão e arremesso, e termina com ele no asfalto." },
		},
		palette = { primary = rgb(22, 24, 30), secondary = rgb(30, 150, 205), accent = rgb(236, 206, 176), effect = rgb(96, 176, 214) },
	},
	WebMan = {
		id = "WebMan",
		name = "Web-Man",
		flies = false,
		webs = true, -- WebLine, WebController
		travel = "Teias e paredes",
		car = "drive",
		price = 0,
		health = 680,
		order = 5,
		rig = "WebMan",
		description = "Balança pelos prédios, escala paredes, se prende nas variantes que voam e emenda golpes rápidos. Escapa do primeiro golpe por reflexo, mas não aguenta apanhar em sequência.",
		passive = { id = "sense", name = "Sentido aracnídeo", text = "Sente quem vem para cima. A cada 10 s escapa sozinho de um golpe. Depois, ou na esquiva certa, soque e puxe quem atacou." },
		abilities = {
			Q = { id = "WebManDance", name = "Dança aracnídea", kind = "webdance", text = "Passo para o lado, dois socos, rasteira e joelhada. No ar, avança, bate por baixo e chuta para longe." },
			E = { id = "WebManWhip", name = "Chicote de teia", kind = "webwhip", text = "Duas teias puxam o alvo para uma joelhada, uma volta no fio e um chute. Se ele for pesado demais, quem vai é você." },
			R = { id = "WebManAmbush", name = "Emboscada aracnídea", kind = "ambush", text = "Prende uma teia por perto, passa por cima e bate pelas costas. Sem lugar para prender, ele vai no salto." },
			G = { id = "WebManEndless", name = "Teia sem fim!", kind = "webstorm", text = "Teia atrás de teia, golpes por todos os lados, o alvo amarrado e um soco que afunda a rua." },
		},
		palette = { primary = rgb(150, 24, 32), secondary = rgb(28, 46, 98), accent = rgb(226, 222, 210), effect = rgb(206, 204, 194) },
	},
}

return HeroData

--!strict
-- Heroes the player buys and equips. Adding a hero = adding an entry here, its numbers in AbilityKit
-- and, for a whole body of its own, a rig in ReplicatedStorage.HeroRigs (`rig`).
-- Ability `kind` names the block that runs it: the shared ones live in CombatService, the eye laser
-- in Services/Abilities/LaserKit, the magnetism in MagnetKit and El Colorado's hammer and horn in ColoradoKit.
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
}

return HeroData

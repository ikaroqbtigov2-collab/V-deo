--!strict
-- Variants: villains drawn at random by the server. All of them fly.
-- Each one's body is a whole R6 rig in ReplicatedStorage.VariantRigs (CharacterBuilder.wear).
-- Adding a variant = a rig there + an entry here. VariantReserve holds four ability kits without a
-- rig, ready to move here. With fewer variants than a team has players, a variant repeats.
local Types = require(script.Parent.Parent.Types)

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local VariantData: { [string]: Types.VariantDef } = {
	Tyrant = {
		id = "Tyrant",
		name = "Calvo",
		health = 1000,
		style = "Equilibrado",
		order = 1,
		description = "Voa, agarra e arremessa. Sem ponto fraco claro e sem ponto forte também.",
		rig = "Tyrant", -- the body: ReplicatedStorage.VariantRigs
		abilities = {
			Q = { id = "TyrantFlyingCharge", name = "Investida voadora", kind = "dash" },
			E = { id = "TyrantGrabThrow", name = "Agarrar e arremessar", kind = "pull" },
			R = { id = "TyrantSonicClap", name = "Palma sônica", kind = "area" },
			G = { id = "TyrantMeteorDrop", name = "Queda Meteoro", kind = "area" },
		},
		palette = { primary = rgb(22, 26, 34), secondary = rgb(14, 16, 22), accent = rgb(24, 128, 190), effect = rgb(70, 170, 230) },
	},
	Butcher = {
		id = "Butcher",
		name = "Prisioneiro",
		health = 1150,
		style = "Lento e pesado",
		order = 2,
		description = "Muita vida, anda devagar. Joga carros e derruba prédios inteiros.",
		rig = "Butcher", -- the body: ReplicatedStorage.VariantRigs
		abilities = {
			Q = { id = "ButcherChargedPunch", name = "Soco carregado", kind = "dash" },
			E = { id = "ButcherCarThrow", name = "Arremessar carro", kind = "projectile" },
			R = { id = "ButcherStomp", name = "Pisão", kind = "area" },
			G = { id = "ButcherBuildingDown", name = "Prédio Abaixo", kind = "area" },
		},
		palette = { primary = rgb(92, 88, 100), secondary = rgb(176, 170, 178), accent = rgb(150, 74, 66), effect = rgb(214, 120, 84) },
	},
	Comet = {
		id = "Comet",
		name = "Mascarado",
		health = 800,
		style = "Muito rápido",
		order = 3,
		description = "O mais rápido da cidade. Bate em sequência e foge antes da resposta.",
		rig = "Comet", -- the body: ReplicatedStorage.VariantRigs
		abilities = {
			Q = { id = "CometStrafe", name = "Rasante", kind = "dash" },
			E = { id = "CometBarrage", name = "Golpes em sequência", kind = "area" },
			R = { id = "CometAirSpin", name = "Giro no ar", kind = "area" },
			G = { id = "CometSoundBarrier", name = "Barreira do Som", kind = "dash" },
		},
		palette = { primary = rgb(38, 110, 160), secondary = rgb(200, 172, 40), accent = rgb(24, 30, 38), effect = rgb(232, 200, 90) },
	},
	Ember = {
		id = "Ember",
		name = "Invasor",
		health = 900,
		style = "Área",
		order = 4,
		description = "Atira raio pelos olhos e deixa um rastro que queima quem pisa.",
		rig = "Ember", -- the body: ReplicatedStorage.VariantRigs
		abilities = {
			Q = { id = "EmberEyeBeam", name = "Raio dos olhos", kind = "projectile" },
			E = { id = "EmberBurst", name = "Explosão curta", kind = "area" },
			R = { id = "EmberHotTrail", name = "Rastro quente", kind = "area" },
			G = { id = "EmberFallenSun", name = "Sol Caído", kind = "area" },
		},
		palette = { primary = rgb(20, 122, 130), secondary = rgb(206, 206, 212), accent = rgb(58, 66, 74), effect = rgb(255, 130, 30) },
	},
}

return VariantData

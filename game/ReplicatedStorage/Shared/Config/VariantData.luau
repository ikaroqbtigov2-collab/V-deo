--!strict
-- Variants: villains drawn at random by the server. All of them fly.
-- Each one's body is a whole R6 rig in ReplicatedStorage.VariantRigs (CharacterBuilder.wear).
-- Adding a variant = a rig there + an entry here. VariantReserve holds four ability kits without a
-- rig, ready to move here (docs/MOVESETS_VARIANTES.md has four more movesets). With fewer variants than a team has players, a variant repeats.
local Types = require(script.Parent.Parent.Types)

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- passive.id: Shared/Combat/Passives. The kinds of the abilities: Services/Abilities/VariantKit; Sinister's: SinisterKit.
local VariantData: { [string]: Types.VariantDef } = {
	Tyrant = {
		id = "Tyrant",
		name = "Calvo",
		health = 1000,
		style = "Equilibrado",
		order = 1,
		description = "Emenda golpe em golpe e responde a quem tenta pará-lo. Fica mais perigoso a cada acerto.",
		rig = "Tyrant", -- the body: ReplicatedStorage.VariantRigs
		passive = { id = "adrenaline", name = "Adrenalina", text = "Cada golpe seguido que acerta aumenta o dano em 4%, até 28%. Passa depois de 4 segundos sem acertar." },
		abilities = {
			Q = { id = "TyrantFlurry", name = "Combo brutal", kind = "flurry", text = "Quatro socos seguidos e um chute que joga longe. Se errar dois socos, para." },
			E = { id = "TyrantRiposte", name = "Contra-ataque", kind = "riposte", text = "Levanta a guarda. O próximo golpe corpo a corpo não machuca e é respondido na hora." },
			R = { id = "TyrantSkybreak", name = "Rompe-céus", kind = "skybreak", text = "Agarra, lança para cima e bate no ar. No chão, levanta e crava na rua. Vence o bloqueio." },
			G = { id = "TyrantSupremacy", name = "Supremacia", kind = "supremacy", text = "Combo longo no chão e no ar, que termina com os dois caindo em cima da rua." },
		},
		palette = { primary = rgb(22, 26, 34), secondary = rgb(14, 16, 22), accent = rgb(24, 128, 190), effect = rgb(70, 170, 230) },
	},
	Butcher = {
		id = "Butcher",
		name = "Prisioneiro",
		health = 1450,
		style = "Lento e pesado",
		order = 2,
		description = "Muita vida, anda devagar. Cada golpe abre um buraco e os prédios não aguentam.",
		rig = "Butcher", -- the body: ReplicatedStorage.VariantRigs
		passive = { id = "siege", name = "Força devastadora", text = "Os golpes quebram 40% mais e abrem buracos maiores em prédios e estruturas." },
		abilities = {
			Q = { id = "ButcherWreck", name = "Soco demolidor", kind = "wreck", text = "Junta força em um soco só. A explosão acerta todos na frente e fura paredes." },
			E = { id = "ButcherDebris", name = "Arremesso de destroços", kind = "debris", text = "Arranca um pedaço da rua ou da parede e joga onde a mira aponta." },
			R = { id = "ButcherMeteor", name = "Queda meteórica", kind = "meteorfall", text = "Cai do alto no lugar mirado. No chão, corre com o herói no ombro até bater numa parede." },
			G = { id = "ButcherRuin", name = "Cidade em ruínas", kind = "ruin", text = "Quatro golpes no chão, cada um maior. Derruba prédios em volta e joga os heróis longe." },
		},
		palette = { primary = rgb(92, 88, 100), secondary = rgb(176, 170, 178), accent = rgb(150, 74, 66), effect = rgb(214, 120, 84) },
	},
	Comet = {
		id = "Comet",
		name = "Mascarado",
		health = 800,
		style = "Muito rápido",
		order = 3,
		description = "O mais rápido da cidade. Entra, bate e some antes da resposta.",
		rig = "Comet", -- the body: ReplicatedStorage.VariantRigs
		passive = { id = "predator", name = "Instinto predatório", text = "Depois de acertar alguém, corre 25% mais e voa 15% mais rápido por 3 segundos." },
		abilities = {
			Q = { id = "CometSwoop", name = "Rasante", kind = "swoop", text = "Mergulha no ponto mirado. No chão, desliza por baixo do soco e do bloqueio e derruba." },
			E = { id = "CometZigzag", name = "Zigue-zague", kind = "zigzag", text = "Três avanços seguidos. Cada um vai para onde a mira estiver." },
			R = { id = "CometSnatch", name = "Agarrão aéreo", kind = "snatch", text = "Agarra e voa com o herói. No chão, corre e sobe paredes com ele. Aperte de novo: arremessa." },
			G = { id = "CometHunt", name = "Caçada aérea", kind = "hunt", text = "Acerta o alvo de todos os lados e joga contra o prédio mais próximo. No chão, faz correndo." },
		},
		palette = { primary = rgb(38, 110, 160), secondary = rgb(200, 172, 40), accent = rgb(24, 30, 38), effect = rgb(232, 200, 90) },
	},
	Ember = {
		id = "Ember",
		name = "Invasor",
		health = 900,
		style = "Controle",
		order = 4,
		description = "Luta com a cabeça. Engana, derruba quem voa e aprende os golpes de quem insiste.",
		rig = "Ember", -- the body: ReplicatedStorage.VariantRigs
		passive = { id = "reading", name = "Leitura de combate", text = "Depois de 4 golpes seguidos do mesmo herói, sofre 30% menos dano dele enquanto ele insistir." },
		abilities = {
			Q = { id = "EmberFeint", name = "Finta", kind = "feint", text = "Finge que vai de frente, desvia e bate pelas costas, onde o bloqueio não ajuda." },
			E = { id = "EmberQuake", name = "Impacto sísmico", kind = "quake", text = "Golpeia o chão e derruba quem estiver perto, até quem voa baixo." },
			R = { id = "EmberIntercept", name = "Interceptação", kind = "intercept", text = "Pega quem está no ar e joga no chão. No chão, agarra o braço até no meio do soco e joga." },
			G = { id = "EmberDominion", name = "Domínio aéreo", kind = "dominion", text = "Vai de herói em herói, no ar ou no chão, e no fim joga todos longe de uma vez." },
		},
		palette = { primary = rgb(20, 122, 130), secondary = rgb(206, 206, 212), accent = rgb(58, 66, 74), effect = rgb(255, 130, 30) },
	},
	Sinister = {
		id = "Sinister",
		name = "Sinister",
		health = 1000,
		style = "Executor",
		order = 5,
		description = "Escolhe um herói e não larga mais. Quanto mais perto do fim, mais forte ele bate.",
		rig = "Sinister", -- the body: ReplicatedStorage.VariantRigs
		passive = { id = "mercy", name = "Sem misericórdia", text = "Causa 25% mais dano em heróis com menos de 35% da vida." },
		abilities = {
			Q = { id = "SinisterMaul", name = "Investida brutal", kind = "maul", text = "Avança em linha reta, agarra pelo rosto e arrasta até uma parede ou arremessa. Não faz curva." },
			E = { id = "SinisterBreaker", name = "Quebra-defesa", kind = "breaker", text = "Três golpes, cada um mais forte. O segundo quebra o bloqueio e o último joga longe." },
			R = { id = "SinisterStalk", name = "Caçada", kind = "stalk", text = "Marca um herói por 7 segundos: corre mais e vê onde ele está. De novo: salta em cima dele." },
			G = { id = "SinisterExecution", name = "Execução", kind = "execution", text = "Ergue pela garganta, sobe aos céus, joga contra a rua e cai com os dois pés em cima." },
		},
		palette = { primary = rgb(22, 22, 24), secondary = rgb(212, 176, 42), accent = rgb(58, 52, 38), effect = rgb(206, 168, 62) },
	},
}

return VariantData

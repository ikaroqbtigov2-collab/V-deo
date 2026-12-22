--!strict
-- Skins: 2 per hero and 2 per variant (32 total), plus each character's default look ("Default").
-- Skins only change looks and effect colour, never strength. Price comes from the rarity table.
local Types = require(script.Parent.Parent.Types)

local RARITY_PRICE: { [Types.Rarity]: number } = {
	Common = 600,
	Rare = 1500,
	Legendary = 4000,
}

local RARITY_NAME: { [Types.Rarity]: string } = {
	Common = "Comum",
	Rare = "Rara",
	Legendary = "Lendária",
}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local list: { Types.SkinDef } = {}

local function skin(
	id: string,
	owner: string,
	ownerKind: Types.Team,
	name: string,
	theme: string,
	rarity: Types.Rarity,
	primary: Color3,
	secondary: Color3,
	accent: Color3,
	effect: Color3
)
	table.insert(list, {
		id = id,
		owner = owner,
		ownerKind = ownerKind,
		name = name,
		theme = theme,
		rarity = rarity,
		price = RARITY_PRICE[rarity],
		palette = { primary = primary, secondary = secondary, accent = accent, effect = effect },
	})
end

-- Heroes ---------------------------------------------------------------------------------------
skin("RookieNightShift", "Rookie", "Hero", "Plantão Noturno", "Uniforme escuro de quem patrulha de madrugada", "Common",
	rgb(30, 40, 80), rgb(90, 100, 140), rgb(255, 220, 90), rgb(140, 170, 255))
skin("RookieComicStar", "Rookie", "Hero", "Capa de Gibi", "Cores fortes de revista em quadrinhos de banca", "Rare",
	rgb(220, 40, 50), rgb(250, 220, 60), rgb(40, 90, 200), rgb(255, 230, 90))

skin("DashTrackStar", "Dash", "Hero", "Atleta de Pista", "Agasalho de corrida com faixas laterais", "Common",
	rgb(30, 150, 90), rgb(245, 245, 245), rgb(20, 60, 40), rgb(120, 255, 170))
skin("DashNeonCourier", "Dash", "Hero", "Entregador Neon", "Mochila de entrega e detalhes que brilham", "Rare",
	rgb(30, 30, 40), rgb(0, 230, 210), rgb(255, 60, 170), rgb(0, 255, 230))

skin("SkylarkSunrise", "Skylark", "Hero", "Aurora", "Tons de nascer do sol sobre o porto", "Rare",
	rgb(255, 150, 90), rgb(255, 230, 170), rgb(200, 80, 120), rgb(255, 200, 140))
skin("SkylarkStormFront", "Skylark", "Hero", "Frente Fria", "Capa cinza de nuvem carregada", "Legendary",
	rgb(90, 100, 120), rgb(200, 210, 225), rgb(60, 170, 255), rgb(170, 220, 255))

skin("HookDockWorker", "Hook", "Hero", "Estivador", "Macacão laranja do porto e cabo grosso", "Common",
	rgb(240, 130, 40), rgb(60, 70, 80), rgb(250, 230, 90), rgb(255, 170, 80))
skin("HookCableCar", "Hook", "Hero", "Bondinho", "Inspirado nos bondinhos e cabos da cidade alta", "Rare",
	rgb(200, 40, 40), rgb(245, 235, 210), rgb(60, 60, 60), rgb(255, 120, 100))

skin("BastionFirefighter", "Bastion", "Hero", "Brigada", "Roupa de bombeiro com escudo de porta de caminhão", "Rare",
	rgb(200, 40, 30), rgb(250, 210, 60), rgb(60, 60, 60), rgb(255, 160, 60))
skin("BastionMonument", "Bastion", "Hero", "Monumento", "Pedra clara de estátua da praça central", "Legendary",
	rgb(210, 205, 190), rgb(150, 145, 135), rgb(200, 170, 80), rgb(255, 245, 200))

skin("VoltSubstation", "Volt", "Hero", "Subestação", "Placas de aviso e fios amarelos", "Common",
	rgb(250, 210, 40), rgb(40, 40, 45), rgb(240, 240, 240), rgb(255, 230, 80))
skin("VoltBlueArc", "Volt", "Hero", "Arco Azul", "Eletricidade fria e azul-clara", "Legendary",
	rgb(20, 60, 140), rgb(180, 230, 255), rgb(255, 255, 255), rgb(90, 200, 255))

skin("MedicNightRound", "Medic", "Hero", "Ronda da Noite", "Jaleco azul-marinho de plantão", "Common",
	rgb(40, 60, 110), rgb(230, 235, 245), rgb(230, 60, 80), rgb(130, 200, 255))
skin("MedicFieldUnit", "Medic", "Hero", "Equipe de Campo", "Colete verde com bolsos de resgate", "Rare",
	rgb(70, 130, 80), rgb(230, 225, 200), rgb(240, 240, 240), rgb(150, 255, 160))

skin("TitanConstruction", "Titan", "Hero", "Canteiro", "Capacete, colete refletivo e luvas de obra", "Rare",
	rgb(250, 170, 30), rgb(60, 70, 80), rgb(240, 240, 240), rgb(255, 200, 80))
skin("TitanBronzeGiant", "Titan", "Hero", "Gigante de Bronze", "Corpo de estátua de bronze polido", "Legendary",
	rgb(170, 110, 50), rgb(110, 70, 35), rgb(240, 200, 120), rgb(255, 190, 110))

-- Variants -------------------------------------------------------------------------------------
skin("TyrantCrimsonCrown", "Tyrant", "Variant", "Coroa Rubra", "Manto vermelho com coroa de pontas", "Rare",
	rgb(170, 10, 25), rgb(240, 200, 70), rgb(30, 25, 30), rgb(255, 60, 60))
skin("TyrantObsidian", "Tyrant", "Variant", "Obsidiana", "Armadura negra com rachaduras vermelhas", "Legendary",
	rgb(25, 20, 25), rgb(70, 60, 70), rgb(230, 40, 40), rgb(255, 40, 40))

skin("ButcherScrapyard", "Butcher", "Variant", "Ferro-Velho", "Placas de lata e pneus amarrados", "Common",
	rgb(120, 90, 60), rgb(90, 90, 95), rgb(200, 60, 40), rgb(255, 140, 70))
skin("ButcherWreckingBall", "Butcher", "Variant", "Bola de Demolição", "Corrente pesada e capacete amassado", "Rare",
	rgb(60, 60, 65), rgb(250, 200, 30), rgb(200, 40, 30), rgb(255, 210, 60))

skin("CometRedline", "Comet", "Variant", "Linha Vermelha", "Traje de corrida com listras de velocidade", "Common",
	rgb(220, 20, 40), rgb(30, 30, 35), rgb(255, 255, 255), rgb(255, 60, 80))
skin("CometSolarFlare", "Comet", "Variant", "Erupção Solar", "Laranja e dourado de cauda de cometa", "Legendary",
	rgb(255, 120, 20), rgb(255, 220, 90), rgb(180, 30, 30), rgb(255, 180, 40))

skin("EclipseNewMoon", "Eclipse", "Variant", "Lua Nova", "Roxo profundo com prata", "Rare",
	rgb(50, 30, 90), rgb(190, 190, 210), rgb(120, 60, 200), rgb(180, 140, 255))
skin("EclipseBloodMoon", "Eclipse", "Variant", "Lua de Sangue", "Preto com aro vermelho de eclipse", "Legendary",
	rgb(25, 15, 20), rgb(150, 20, 30), rgb(255, 110, 60), rgb(230, 40, 40))

skin("EmberCharcoal", "Ember", "Variant", "Carvão", "Brasa escondida sob o carvão", "Common",
	rgb(45, 40, 40), rgb(110, 30, 20), rgb(255, 120, 30), rgb(255, 100, 30))
skin("EmberBlueFlame", "Ember", "Variant", "Chama Azul", "Fogo de maçarico, azul e branco", "Legendary",
	rgb(30, 60, 160), rgb(220, 240, 255), rgb(255, 150, 40), rgb(90, 170, 255))

skin("WardenRustIron", "Warden", "Variant", "Ferro Enferrujado", "Correntes velhas e cadeados", "Common",
	rgb(140, 80, 50), rgb(70, 65, 60), rgb(190, 50, 40), rgb(255, 110, 70))
skin("WardenHighSecurity", "Warden", "Variant", "Segurança Máxima", "Armadura blindada branca e vermelha", "Rare",
	rgb(225, 225, 230), rgb(170, 25, 30), rgb(50, 55, 65), rgb(255, 80, 80))

skin("HowlStaticNoise", "Howl", "Variant", "Chiado", "Listras de TV fora do ar", "Common",
	rgb(110, 110, 120), rgb(30, 30, 35), rgb(230, 60, 120), rgb(240, 240, 255))
skin("HowlSubwoofer", "Howl", "Variant", "Grave Máximo", "Caixas de som no peito e luz pulsante", "Rare",
	rgb(30, 25, 45), rgb(220, 40, 120), rgb(80, 220, 255), rgb(255, 60, 180))

skin("MirrorGlassHouse", "Mirror", "Variant", "Casa de Vidro", "Placas espelhadas de prédio comercial", "Rare",
	rgb(150, 190, 220), rgb(60, 70, 90), rgb(200, 30, 40), rgb(170, 220, 255))
skin("MirrorInverted", "Mirror", "Variant", "Invertido", "Cores trocadas, como num negativo", "Legendary",
	rgb(40, 210, 200), rgb(50, 45, 40), rgb(240, 240, 240), rgb(60, 255, 230))

-- Each skin is its own figure: these pieces go on top of the body (CharacterBuilder.PIECES).
local LOOKS: { [string]: { string } } = {
	RookieNightShift = { "Cap", "Vest" },
	RookieComicStar = { "Mantle", "BigMark" },
	DashTrackStar = { "Stripes", "Headband" },
	DashNeonCourier = { "Backpack", "Cap" },
	SkylarkSunrise = { "Goggles", "Scarf" },
	SkylarkStormFront = { "Mantle", "Hood" },
	HookDockWorker = { "Helmet", "Bandolier" },
	HookCableCar = { "Pads", "Bandolier" },
	BastionFirefighter = { "Helmet", "Shield" },
	BastionMonument = { "Mantle", "Pads" },
	VoltSubstation = { "Helmet", "Stripes" },
	VoltBlueArc = { "Visor", "Pads" },
	MedicNightRound = { "Coat", "Cap" },
	MedicFieldUnit = { "Vest", "Bandolier" },
	TitanConstruction = { "Helmet", "Vest" },
	TitanBronzeGiant = { "Plates", "Pads" },
	TyrantCrimsonCrown = { "Crown", "Mantle" },
	TyrantObsidian = { "Plates", "Horns" },
	ButcherScrapyard = { "Plates", "Tires" },
	ButcherWreckingBall = { "Helmet", "Chain" },
	CometRedline = { "Visor", "Stripes" },
	CometSolarFlare = { "Scarf", "Goggles" },
	EclipseNewMoon = { "Hood", "Halo" },
	EclipseBloodMoon = { "Halo", "Coat" },
	EmberCharcoal = { "Plates", "Hood" },
	EmberBlueFlame = { "Visor", "Gauntlets" },
	WardenRustIron = { "Chain", "Pads" },
	WardenHighSecurity = { "Helmet", "Plates" },
	HowlStaticNoise = { "Stripes", "Headphones" },
	HowlSubwoofer = { "Speakers", "Headphones" },
	MirrorGlassHouse = { "Plates", "Visor" },
	MirrorInverted = { "Visor", "Mantle" },
}
for _, def in list do
	def.look = LOOKS[def.id]
end

local byId: { [string]: Types.SkinDef } = {}
for _, def in list do
	byId[def.id] = def
end

local SkinData = {
	DEFAULT_ID = "Default",
	RarityPrice = RARITY_PRICE,
	RarityName = RARITY_NAME,
	List = list,
	ById = byId,
}

function SkinData.forOwner(ownerId: string): { Types.SkinDef }
	local out = {}
	for _, def in list do
		if def.owner == ownerId then
			table.insert(out, def)
		end
	end
	return out
end

return SkinData

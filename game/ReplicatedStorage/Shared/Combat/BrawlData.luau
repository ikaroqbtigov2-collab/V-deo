--!strict
-- How each one fights by hand: the four blows of a combo, on the ground and up in the air. Numbers only.
-- The clips come from the page the owner approved (BrawlClips); the distances and the reactions are the page's too.
--   contact  seconds from the press until it lands
--   wait     seconds until the next one may start; of the last blow, the rest after the combo
--   gap      studs between the two when it lands
--   push     studs the victim gives way (and the next blow follows)
--   rise     studs up, in the air
--   react    how the victim takes it (RigAnimator.react); side = -1: the other way round
-- The damage per second of a whole combo is the same for everyone (CombatConfig.M1: 33 every 2.13 s).

export type Blow = {
	clip: string,
	contact: number,
	wait: number,
	gap: number,
	push: number,
	rise: number?,
	damage: number,
	stun: number,
	react: string?,
	side: number?,
	size: number, -- of the drawing where it lands
}
-- `final` = what the last blow does on the ground (CombatRules.m1Knock): knock, far, bury, drop, push
export type Style = { id: string, sky: boolean?, final: string, steps: { Blow }, ends: { [string]: Blow }? }

local BrawlData = {}

BrawlData.STEPS = 4
BrawlData.PER_SECOND = 33 / (0.32 * 4 + 0.85)

-- Up here (studs under the body) the feet do not count: it is a fight in the air.
BrawlData.SKY = 11

local F = 1 / 60

local function blow(clip: string, hit: number, wait: number, b: any): Blow
	b.clip, b.contact, b.wait = clip, hit * F, wait
	b.stun = b.stun or 0.55
	b.size = b.size or 1
	return b
end

-- Heroes, and anybody in the lobby: the usual fists.
BrawlData.Usual = {
	id = "Usual",
	final = "knock",
	steps = {
		blow("soco1", 7.8, 0.32, { gap = 3.4, push = 0, damage = 7 }),
		blow("soco2", 7.8, 0.32, { gap = 3.4, push = 0, damage = 7 }),
		blow("soco3", 7.8, 0.32, { gap = 3.4, push = 0, damage = 7 }),
		blow("chute", 7.8, 1.17, { gap = 3.4, push = 0, damage = 12, stun = 0.9 }),
	},
} :: Style

BrawlData.Ground = {
	-- Calvo: boxing, and a kick that sends far
	Tyrant = {
		id = "Tyrant",
		final = "far",
		steps = {
			blow("calvo_soco1", 8, 0.317, { gap = 3.4, push = 1, damage = 7, react = "recuar" }),
			blow("calvo_soco2", 8, 0.317, { gap = 3.4, push = 1, damage = 7, react = "girar" }),
			blow("calvo_corpo", 8, 0.317, { gap = 3.2, push = 0.6, damage = 7, react = "dobrar", size = 1.2 }),
			blow("calvo_chute", 14, 1.179, { gap = 3.8, push = 0, damage = 12, stun = 0.9, react = "dobrar", size = 1.9 }),
		},
	},
	-- Prisioneiro: slow and heavy; both fists at the end bury where he stands
	Butcher = {
		id = "Butcher",
		final = "bury",
		steps = {
			blow("pris_braco", 11, 0.45, { gap = 3.6, push = 2.2, damage = 8, stun = 0.72, react = "girar", size = 1.4 }),
			blow("pris_costas", 11, 0.45, { gap = 3.7, push = 2, damage = 8, stun = 0.72, react = "girar", side = -1, size = 1.4 }),
			blow("pris_cabeca", 11, 0.45, { gap = 3.1, push = 0.8, damage = 9, stun = 0.8, react = "recuar", size = 1.5 }),
			blow("pris_martelo", 22, 1.167, { gap = 3.6, push = 0, damage = 14, stun = 0.75, react = "dobrar", size = 2 }),
		},
	},
	-- Mascarado: four quick kicks, the last one comes down with the heel
	Comet = {
		id = "Comet",
		final = "drop",
		steps = {
			blow("masc_baixo", 7, 0.267, { gap = 3.3, push = 1, damage = 6, stun = 0.5, react = "recuar" }),
			blow("masc_sola", 7, 0.267, { gap = 4, push = 2.2, damage = 6, stun = 0.5, react = "dobrar" }),
			blow("masc_giro", 10, 0.32, { gap = 4.1, push = 2, damage = 6, stun = 0.55, react = "girar", size = 1.3 }),
			blow("masc_machado", 16, 1.082, { gap = 3.7, push = 0, damage = 12, stun = 0.75, react = "dobrar", size = 1.8 }),
		},
	},
	-- Invasor: elbow, knee, elbow and both palms, glued to whoever he fights
	Ember = {
		id = "Ember",
		final = "push",
		steps = {
			blow("inv_cotovelo", 8, 0.317, { gap = 2.9, push = 0.9, damage = 7, react = "girar" }),
			blow("inv_joelho", 8, 0.317, { gap = 3, push = 0.5, damage = 7, react = "dobrar", size = 1.2 }),
			blow("inv_cotovelo_alto", 8, 0.317, { gap = 2.9, push = 0.8, damage = 7, react = "recuar" }),
			blow("inv_palmas", 15, 1.179, { gap = 3.9, push = 0, damage = 12, stun = 0.9, react = "dobrar", size = 1.7 }),
		},
	},
	-- Sinister: only where it hurts. The throat, the shin, the jaw, and the face into the street
	Sinister = {
		id = "Sinister",
		final = "drop",
		steps = {
			blow("sin_garganta", 8, 0.317, { gap = 3.5, push = 0.9, damage = 7, react = "recuar" }),
			blow("sin_canela", 8, 0.317, { gap = 3.2, push = 0.5, damage = 7, react = "girar" }),
			blow("sin_cotovelo", 8, 0.317, { gap = 2.9, push = 0.6, damage = 7, react = "recuar", size = 1.2 }),
			blow("sin_crava", 14, 1.179, { gap = 3.3, push = 0, damage = 12, stun = 0.9, react = "dobrar", size = 1.8 }),
		},
	},
	-- Unbreakable: an overhand, a hook, the shoulder, and a punch that takes him off the ground
	Unbreakable = {
		id = "Unbreakable",
		final = "far",
		steps = {
			blow("unb_soco1", 8, 0.317, { gap = 3.4, push = 1.4, damage = 7, react = "recuar" }),
			blow("unb_gancho", 8, 0.317, { gap = 3.3, push = 1.2, damage = 7, react = "girar" }),
			blow("unb_ombro", 8, 0.317, { gap = 3, push = 1.8, damage = 7, react = "dobrar", size = 1.2 }),
			blow("unb_voador", 14, 1.179, { gap = 3.6, push = 0, damage = 12, stun = 0.9, react = "dobrar", size = 1.9 }),
		},
	},
	-- Web-Man: jab, cross, a spinning kick, and a somersault that ends with both heels
	WebMan = {
		id = "WebMan",
		final = "far",
		steps = {
			blow("web_jab", 8, 0.317, { gap = 3.5, push = 1.4, damage = 7, react = "recuar", size = 0.9 }),
			blow("web_cruzado", 8, 0.317, { gap = 3.6, push = 1.4, damage = 7, react = "girar" }),
			blow("web_giro", 8, 0.317, { gap = 3.5, push = 1.6, damage = 7, react = "girar", side = -1, size = 1.3 }),
			blow("web_mortal", 14, 1.179, { gap = 4.1, push = 0, damage = 12, stun = 0.9, react = "dobrar", size = 1.8 }),
		},
		-- the punch held down: once round and in with the sole. It costs the turn, and no guard holds it
		ends = { ["break"] = blow("web_quebra", 18, 1.4, { gap = 3.8, push = 0, damage = 13, stun = 1, react = "recuar", size = 1.9 }) },
	},
} :: { [string]: Style }

-- In the air everybody fights like this; each blow carries both a few studs on.
BrawlData.Air = {
	id = "Air",
	sky = true,
	final = "front",
	steps = {
		blow("ar_ombro", 9, 0.317, { gap = 4, push = 4.4, rise = 1.2, damage = 7, stun = 0.62, react = "ar_recuar", size = 1.3 }),
		blow("ar_joelho", 8, 0.333, { gap = 3.1, push = 3.4, rise = 1.4, damage = 7, stun = 0.62, react = "ar_dobrar", size = 1.2 }),
		blow("ar_chute", 11, 0.35, { gap = 3.7, push = 4, rise = 0.8, damage = 7, stun = 0.68, react = "ar_girar", size = 1.4 }),
		blow("ar_frente", 17, 1.13, { gap = 3.8, push = 0, damage = 12, stun = 0.9, react = "ar_dobrar", size = 2 }),
	},
	ends = {
		front = blow("ar_frente", 17, 1.13, { gap = 3.8, push = 0, damage = 12, stun = 0.9, react = "ar_dobrar", size = 2 }),
		up = blow("ar_cima", 16, 1.13, { gap = 3.1, push = 0, damage = 12, stun = 0.9, react = "ar_recuar", size = 1.9 }),
		down = blow("ar_baixo", 17, 1.13, { gap = 3.4, push = 0, damage = 12, stun = 0.9, react = "ar_dobrar", size = 2 }),
	},
} :: Style

-- El Colorado up there: he hangs on to them and hits as he can.
BrawlData.AirClumsy = {
	id = "AirClumsy",
	sky = true,
	final = "front",
	steps = {
		blow("colorado_pendurado1", 13, 0.317, { gap = 2.4, push = 1.6, rise = -0.4, damage = 7, stun = 0.62, react = "ar_recuar" }),
		blow("colorado_pendurado2", 13, 0.333, { gap = 2.4, push = 1.6, rise = 0.3, damage = 7, stun = 0.62, react = "ar_dobrar" }),
		blow("colorado_pendurado3", 13, 0.35, { gap = 2.4, push = 1.6, rise = -0.4, damage = 7, stun = 0.68, react = "ar_girar" }),
		blow("colorado_pendurado4", 17, 1.13, { gap = 2.6, push = 0, damage = 12, stun = 0.9, react = "ar_dobrar", size = 1.8 }),
	},
} :: Style

-- Web-Man up there: a punch, a side kick, under them, and both heels from below, which send them up.
BrawlData.AirWeb = {
	id = "AirWeb",
	sky = true,
	final = "up",
	steps = {
		blow("web_ar_soco", 8, 0.317, { gap = 3.6, push = 2.4, rise = 0.6, damage = 7, stun = 0.62, react = "ar_recuar" }),
		blow("web_ar_lado", 8, 0.333, { gap = 3.9, push = 2, rise = 0.6, damage = 7, stun = 0.62, react = "ar_dobrar", size = 1.2 }),
		blow("web_ar_passa", 8, 0.35, { gap = 2.6, push = 0.6, rise = 2.4, damage = 7, stun = 0.68, react = "ar_girar" }),
		blow("web_ar_sobe", 14, 1.13, { gap = 3.1, push = 0, damage = 12, stun = 0.9, react = "ar_recuar", size = 1.9 }),
	},
	ends = {
		up = blow("web_ar_sobe", 14, 1.13, { gap = 3.1, push = 0, damage = 12, stun = 0.9, react = "ar_recuar", size = 1.9 }),
		front = blow("web_ar_empurra", 11, 1.13, { gap = 3.4, push = 0, damage = 12, stun = 0.9, react = "ar_dobrar", size = 1.8 }),
		down = blow("web_ar_desce", 16, 1.13, { gap = 3, push = 0, damage = 12, stun = 0.9, react = "ar_dobrar", size = 1.9 }),
	},
} :: Style

-- Low, high, hard: what each final gives the victim, studs/s along the blow and up.
BrawlData.KNOCK = {
	far = { along = 88, up = 26 },
	bury = { along = 0, up = 0, down = true },
	drop = { along = 0, up = 0, down = true },
	["break"] = { along = 34, up = 0, stands = true },
	push = { along = 58, up = 0, stands = true },
	front = { along = 96, up = 8 },
	up = { along = 14, up = 92 },
	down = { along = 24, up = -98 },
} :: { [string]: { along: number, up: number, down: boolean?, stands: boolean? } }

function BrawlData.style(id: any, sky: boolean?): Style
	if sky then
		return if id == "Colorado" then BrawlData.AirClumsy elseif id == "WebMan" then BrawlData.AirWeb else BrawlData.Air
	end
	return if type(id) == "string" then BrawlData.Ground[id] or BrawlData.Usual else BrawlData.Usual
end

function BrawlData.byId(id: any): Style
	if id == "Air" then
		return BrawlData.Air
	elseif id == "AirClumsy" then
		return BrawlData.AirClumsy
	elseif id == "AirWeb" then
		return BrawlData.AirWeb
	end
	return BrawlData.style(id, false)
end

-- One blow of a style; the last one in the air is the end he chose.
function BrawlData.blow(style: Style, step: number, mode: string?): Blow
	local b = style.steps[math.clamp(step, 1, BrawlData.STEPS)]
	if step >= BrawlData.STEPS and style.ends and mode then
		return style.ends[mode] or b
	end
	return b
end

-- The whole combo: damage per second when it is done over and over.
function BrawlData.perSecond(style: Style): number
	local damage, seconds = 0, 0
	for _, b in style.steps do
		damage += b.damage
		seconds += b.wait
	end
	return damage / seconds
end

return BrawlData

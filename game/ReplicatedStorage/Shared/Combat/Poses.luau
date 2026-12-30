--!strict
-- Which clip (Clips / ClipPlayer) each move uses.

local BrawlData = require(script.Parent.BrawlData)

local Poses = {}

-- M1 step (1..4) and finisher mode -> clip
function Poses.m1(step: number, mode: string?): string
	if step == 1 then
		return "soco1"
	elseif step == 2 then
		return "soco2"
	elseif step == 3 then
		return "soco3"
	elseif mode == "uppercut" then
		return "gancho"
	elseif mode == "slam" then
		return "martelo"
	end
	return "chute"
end

-- The same of a style (BrawlData): the fists of the usual one still have a hook up and a hammer down.
function Poses.blow(style: BrawlData.Style, step: number, mode: string?): string
	if step >= BrawlData.STEPS and (mode == "uppercut" or mode == "slam") then
		return Poses.m1(step, mode)
	end
	return BrawlData.blow(style, step, mode).clip
end

Poses.DASH = { F = "dash_frente", B = "dash_tras", L = "dash_esq", R = "dash_dir" }
function Poses.dash(dir: string): string
	return Poses.DASH[dir] or "dash_frente"
end

-- El Colorado hanging on to somebody who is paralysed in the air (attribute Clinging): his four blows from there
function Poses.cling(step: number): string
	return `colorado_pendurado{math.clamp(step, 1, 4)}`
end
-- the clips that end hanging there, and go on until he lets go
Poses.HANGS = { colorado_salto_ar = true, colorado_pendurado1 = true, colorado_pendurado2 = true, colorado_pendurado3 = true, colorado_pendurado4 = true }
-- Played through a stun: they are the stun.
Poses.THROUGH_STUN = { guarda_quebrada = true, desviado = true }
-- Seconds these stay after the blow even when the body still carries speed (it has just flown there).
Poses.STAYS = { colorado_salto = 0.25, colorado_salto_ar = 9, colorado_pendurado1 = 9, colorado_pendurado2 = 9, colorado_pendurado3 = 9, colorado_pendurado4 = 9 }

-- AbilityKit pose name -> clip
Poses.ABILITY = {
	Lunge = "investida",
	Slam = "pancada_chao",
	Point = "apontar",
	Yank = "puxar",
	Guard = "bloquear",
	PowerUp = "poder",
	Slide = "deslizar",
	EyeSnap = "laser_rajada",
	Hurl = "ima_lancar",
	HurlBig = "ima_arremesso",
	TearDown = "ima_predios",
	Hammer = "colorado_marreta",
	Horn = "colorado_buzina",
	HammerThrow = "colorado_arremesso",
	HammerCatch = "colorado_pegar",
	HammerLeap = "colorado_salto",
	HammerLeapAir = "colorado_salto_ar",
	Sense = "colorado_anteninhas_curta",
	Slip = "colorado_desvio",
	Tripped = "desviado",
	SensePoint = "colorado_achei",
	Surprise = "colorado_heroico",
	SurpriseRun = "colorado_investida",
	SurpriseHit1 = "colorado_combo1",
	SurpriseHit2 = "colorado_combo2",
	SurpriseHit3 = "colorado_combo3",
	SurpriseFinal = "colorado_final",
	SurpriseMiss = "colorado_errou",
	Flurry1 = "calvo_soco1",
	Flurry2 = "calvo_soco2",
	FlurryKick = "calvo_chute",
	RiposteAnswer = "calvo_resposta",
	GrabReach = "variante_agarrar",
	Gather = "variante_concentrar",
	SkyToss = "calvo_lancar",
	SkySlam = "calvo_martelo_aereo",
	SupremacyRun = "calvo_corrida",
	AirBlow1 = "variante_aereo1",
	AirBlow2 = "variante_aereo2",
	Leap = "variante_subir",
	Dive = "variante_mergulho",
	Landing = "variante_pouso",
	Wreck = "prisioneiro_demolidor",
	Debris = "prisioneiro_destrocos",
	Ruin1 = "prisioneiro_chao1",
	Ruin2 = "prisioneiro_chao2",
	RuinLast = "prisioneiro_chao_final",
	Zigzag1 = "mascarado_zigue1",
	Zigzag2 = "mascarado_zigue2",
	SnatchThrow = "variante_arremessar",
	HuntLast = "mascarado_final",
	FeintShow = "invasor_finta",
	FeintSlip = "invasor_desvio",
	FeintStrike = "invasor_costas",
	Quake = "invasor_sismico",
	InterceptThrow = "invasor_derrubar",
	DominionLast = "invasor_dominio",
	Hoist = "calvo_cravar",
	IntoWall = "pris_parede",
	Sweep = "masc_rasteira",
	Capture = "inv_captura",
	AirDown = "ar_baixo",
	AirUp = "ar_cima",
	AirFront = "ar_frente",
	AirShoulder = "ar_ombro",
	Brake = "ar_frear",
	Orbit = "unb_orbita",
	OrbitAir = "unb_giro",
	PursuitShoulder = "unb_desequilibra",
	PursuitBody = "unb_corpo",
	PursuitExtra = "unb_extra",
	PursuitExtraAir = "unb_extra_ar",
	PursuitSkid = "unb_derrapa",
	ExpressReach = "unb_agarra",
	ExpressReachAir = "unb_agarra_ar",
	ExpressUp = "unb_devolve",
	ExpressDown = "unb_arremessa",
	RelentlessStart = "unb_arranque",
	RushPunch1 = "unb_soco1",
	RushPunch2 = "unb_gancho",
	RelentlessSpin = "unb_rodopio",
	RelentlessSpinAir = "unb_rodopio_ar",
	RelentlessBehind = "unb_costas",
	RelentlessFinish = "unb_final",
	Maul = "sin_bote",
	MaulThrow = "sin_larga",
	MaulThrowAir = "sin_larga_ar",
	MaulWall = "sin_parede",
	Break1 = "sin_quebra1",
	Break2 = "sin_quebra2",
	Break3 = "sin_quebra3",
	Break1Air = "sin_quebra1_ar",
	Break2Air = "sin_quebra2_ar",
	Break3Air = "sin_quebra3_ar",
	Mark = "sin_marca",
	MarkAir = "sin_marca_ar",
	PounceLand = "sin_cai",
	PounceAir = "sin_pisa_ar",
	Throat = "sin_agarra",
	ThroatAir = "sin_agarra_ar",
	GallowsThrow = "sin_arremessa",
	StompLand = "sin_pisa",
	WebStep = "web_passo",
	WebTwo = "web_dois",
	WebHand = "web_mao",
	WebKnee = "web_joelho",
	WebTwoAir = "web_ar_dois",
	WebUnder = "web_ar_passa",
	WebRise = "web_ar_sobe",
	WebShove = "web_ar_empurra",
	WebPair = "web_duas",
	WebPairAir = "web_duas_ar",
	WebFar = "web_longe",
	WebKicks = "web_ar_chutes",
	WebFlyHit = "web_voadora_bate",
	WebKneel = "web_joelhada",
	WebUp = "web_cima",
	WebSide = "web_lado",
	WebOver = "web_sobre",
	WebHeel = "web_calcanhar",
	WebFarPunch = "web_soco_longe",
	WebKneeAir = "web_ar_joelho",
	WebKickAir = "web_ar_lado",
	WebPunchAir = "web_ar_soco",
	WebSpin = "web_giro",
	WebPull = "web_puxao",
	WebPullAir = "web_puxao_ar",
	WebHammer = "web_martelo",
	WebHurl = "web_arremessa",
	WebDodge = "web_esquiva",
	WebAnswer = "web_contra",
	WebShootR = "web_atira",
	WebShootL = "web_atira_e",
	WebLetR = "web_solta",
	WebLetL = "web_solta_e",
	WebLand = "web_pouso",
	WebRoll = "web_rola",
	WebLedge = "web_beirada",
	WebHang1 = "web_preso_soco",
	WebHang2 = "web_preso_soco",
	WebHang3 = "web_preso_lado",
	WebHang4 = "web_preso_puxa",
	WebHang5 = "web_preso_mortal",
}
function Poses.ability(name: string): string
	return Poses.ABILITY[name] or "apontar"
end

-- Abilities that last while the character attribute "Channel" is set: the clip that loops meanwhile.
Poses.CHANNEL = {
	Beam = "laser_raio",
	Solar = "laser_raio",
	Thrust = "laser_propulsao",
	Hold = "ima_segurar",
	Ball = "ima_bola",
	Ride = "ima_surf",
	Blind = "laser_cego",
	Riposte = "calvo_espera",
	Carry = "mascarado_carregar",
	Haul = "mascarado_carregar",
	Charge = "pris_carga",
	Clash = "ar_troca",
	PursuitLow = "unb_deslize",
	Pursuit = "unb_lanca",
	Drag = "unb_arrasta",
	Curve = "unb_curva",
	Climb = "unb_subida",
	Plunge = "unb_mergulho",
	Maul = "sin_investida",
	MaulAir = "sin_investida_ar",
	MaulDrag = "sin_arrasta",
	MaulDragAir = "sin_arrasta_ar",
	Pounce = "sin_salto",
	Gallows = "sin_subida",
	Stomp = "sin_mergulho",
	WebCircle = "web_roda",
	WebFly = "web_voadora",
	WebVolley = "web_rajada",
	WebVolleyAir = "web_rajada_ar",
	WebWrap = "web_enrola",
	WebWrapAir = "web_enrola_ar",
	WebDive = "web_mergulho",
}
-- In these the head follows the character attribute "AimDir".
Poses.HEAD_AIMS = { Volley = true, Beam = true, Solar = true, Hold = true }

-- These clips own the legs too, even when the body is moving (the move itself carries the body).
Poses.FULL_BODY = {
	ar_troca = true, ar_frear = true, calvo_cravar = true, pris_carga = true, pris_parede = true, masc_rasteira = true, inv_captura = true,
	chute = true,
	investida = true,
	deslizar = true,
	pancada_chao = true,
	dash_frente = true,
	dash_tras = true,
	dash_esq = true,
	dash_dir = true,
	guarda_quebrada = true,
	laser_propulsao = true,
	ima_surf = true,
	ima_arremesso = true,
	ima_predios = true,
	colorado_marreta = true,
	colorado_anteninhas = true,
	colorado_anteninhas_curta = true,
	colorado_salto = true,
	colorado_salto_ar = true,
	colorado_pendurado1 = true,
	colorado_pendurado2 = true,
	colorado_pendurado3 = true,
	colorado_pendurado4 = true,
	colorado_pouso = true,
	colorado_desvio = true,
	desviado = true,
	colorado_achei = true,
	colorado_heroico = true,
	colorado_investida = true,
	colorado_combo1 = true,
	colorado_combo2 = true,
	colorado_combo3 = true,
	colorado_final = true,
	colorado_errou = true,
	calvo_soco1 = true,
	calvo_soco2 = true,
	calvo_chute = true,
	calvo_resposta = true,
	variante_agarrar = true,
	variante_concentrar = true,
	calvo_lancar = true,
	calvo_martelo_aereo = true,
	calvo_corrida = true,
	variante_aereo1 = true,
	variante_aereo2 = true,
	variante_subir = true,
	variante_mergulho = true,
	variante_pouso = true,
	prisioneiro_demolidor = true,
	prisioneiro_destrocos = true,
	prisioneiro_chao1 = true,
	prisioneiro_chao2 = true,
	prisioneiro_chao_final = true,
	mascarado_zigue1 = true,
	mascarado_zigue2 = true,
	variante_arremessar = true,
	mascarado_final = true,
	invasor_finta = true,
	invasor_desvio = true,
	invasor_costas = true,
	invasor_sismico = true,
	invasor_derrubar = true,
	invasor_dominio = true,
	calvo_espera = true,
	mascarado_carregar = true,
	unb_orbita = true,
	unb_giro = true,
	unb_deslize = true,
	unb_desequilibra = true,
	unb_lanca = true,
	unb_corpo = true,
	unb_extra = true,
	unb_extra_ar = true,
	unb_derrapa = true,
	unb_agarra = true,
	unb_agarra_ar = true,
	unb_arrasta = true,
	unb_devolve = true,
	unb_curva = true,
	unb_arremessa = true,
	unb_arranque = true,
	unb_rodopio = true,
	unb_rodopio_ar = true,
	unb_costas = true,
	unb_subida = true,
	unb_mergulho = true,
	unb_final = true,
}
-- Web-Man's: every one of them moves the whole body
for _, id in { "web_jab", "web_cruzado", "web_giro", "web_mortal", "web_ar_soco", "web_ar_lado", "web_ar_passa", "web_ar_sobe", "web_quebra", "web_ar_desce", "web_passo", "web_dois", "web_mao", "web_joelho", "web_ar_joelho", "web_ar_dois", "web_ar_empurra", "web_duas", "web_duas_ar", "web_roda", "web_longe", "web_ar_chutes", "web_voadora", "web_voadora_bate", "web_joelhada", "web_cima", "web_lado", "web_sobre", "web_calcanhar", "web_soco_longe", "web_rajada", "web_rajada_ar", "web_puxao", "web_puxao_ar", "web_enrola", "web_enrola_ar", "web_martelo", "web_arremessa", "web_esquiva", "web_contra", "web_balanco", "web_atira", "web_solta", "web_queda", "web_mergulho", "web_recolhe", "web_pouso", "web_rola", "web_agarrado", "web_preso_soco", "web_preso_lado", "web_preso_puxa", "web_preso_mortal", "web_amarrado", "web_balanco_e", "web_atira_e", "web_solta_e" } do
	Poses.FULL_BODY[id] = true
end

-- Sinister's: the same
for _, id in { "sin_bote", "sin_investida", "sin_investida_ar", "sin_arrasta", "sin_arrasta_ar", "sin_larga", "sin_larga_ar", "sin_parede", "sin_quebra1", "sin_quebra2", "sin_quebra3", "sin_quebra1_ar", "sin_quebra2_ar", "sin_quebra3_ar", "sin_marca_ar", "sin_salto", "sin_cai", "sin_pisa_ar", "sin_agarra", "sin_agarra_ar", "sin_subida", "sin_arremessa", "sin_mergulho", "sin_pisa" } do
	Poses.FULL_BODY[id] = true
end

for _, style in { BrawlData.Ground.Tyrant, BrawlData.Ground.Butcher, BrawlData.Ground.Comet, BrawlData.Ground.Ember, BrawlData.Ground.Sinister, BrawlData.Ground.Unbreakable, BrawlData.Ground.WebMan, BrawlData.Air, BrawlData.AirWeb, BrawlData.AirClumsy } do
	for _, b in style.steps do
		Poses.FULL_BODY[b.clip] = true
	end
	for _, b in style.ends or {} do
		Poses.FULL_BODY[b.clip] = true
	end
end

-- Characters who stand, walk, run and take a hit their own way (by the character attribute CharacterId). The clips have
-- the length and the stride of the usual ones.
export type Style = { idle: string, walk: string, run: string, hit: string, hardHit: string, thrown: string, win: string?, defeat: string?, clumsy: boolean?, guard: string?, air: { rise: string, fall: string, dive: string, fight: string }? } -- guard: fists up; air: without wings, over the street
Poses.STYLE = {
	Colorado = {
		idle = "colorado_parado", walk = "colorado_andar", run = "colorado_correr", hit = "colorado_golpeado", hardHit = "colorado_golpe_forte",
		thrown = "colorado_nocaute", win = "colorado_vitoria", defeat = "colorado_derrota", clumsy = true,
	},
	Unbreakable = { idle = "unb_parado", guard = "unb_guarda", walk = "andar", run = "correr", hit = "golpeado", hardHit = "golpe_forte", thrown = "nocaute", win = "unb_vitoria" },
	Sinister = { idle = "sin_parado", guard = "sin_guarda", walk = "andar", run = "correr", hit = "golpeado", hardHit = "golpe_forte", thrown = "nocaute", win = "sin_vitoria" },
	WebMan = {
		idle = "web_parado", guard = "web_guarda", walk = "andar", run = "correr", hit = "golpeado", hardHit = "golpe_forte", thrown = "nocaute",
		air = { rise = "pulo", fall = "web_queda", dive = "web_mergulho", fight = "web_ar_guarda" },
	},
} :: { [string]: Style }
Poses.USUAL = { idle = "parado", walk = "andar", run = "correr", hit = "golpeado", hardHit = "golpe_forte", thrown = "nocaute" } :: Style
function Poses.style(character: any): Style
	return if type(character) == "string" then Poses.STYLE[character] or Poses.USUAL else Poses.USUAL
end

return Poses

--!strict
-- Which clip (Clips / ClipPlayer) each move uses.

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

Poses.DASH = { F = "dash_frente", B = "dash_tras", L = "dash_esq", R = "dash_dir" }
function Poses.dash(dir: string): string
	return Poses.DASH[dir] or "dash_frente"
end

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
	Sense = "colorado_anteninhas",
	SensePoint = "colorado_achei",
	Surprise = "colorado_heroico",
	SurpriseRun = "colorado_investida",
	SurpriseHit1 = "colorado_combo1",
	SurpriseHit2 = "colorado_combo2",
	SurpriseHit3 = "colorado_combo3",
	SurpriseFinal = "colorado_final",
	SurpriseMiss = "colorado_errou",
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
}
-- In these the head follows the character attribute "AimDir".
Poses.HEAD_AIMS = { Volley = true, Beam = true, Solar = true, Hold = true }

-- These clips own the legs too, even when the body is moving (the move itself carries the body).
Poses.FULL_BODY = {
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
	colorado_achei = true,
	colorado_heroico = true,
	colorado_investida = true,
	colorado_combo1 = true,
	colorado_combo2 = true,
	colorado_combo3 = true,
	colorado_final = true,
	colorado_errou = true,
}

-- Characters who stand, walk, run and take a hit their own way (by the character attribute CharacterId). The clips have
-- the length and the stride of the usual ones.
export type Style = { idle: string, walk: string, run: string, hit: string, hardHit: string, thrown: string, win: string?, defeat: string?, clumsy: boolean? }
Poses.STYLE = {
	Colorado = {
		idle = "colorado_parado", walk = "colorado_andar", run = "colorado_correr", hit = "colorado_golpeado", hardHit = "colorado_golpe_forte",
		thrown = "colorado_nocaute", win = "colorado_vitoria", defeat = "colorado_derrota", clumsy = true,
	},
} :: { [string]: Style }
Poses.USUAL = { idle = "parado", walk = "andar", run = "correr", hit = "golpeado", hardHit = "golpe_forte", thrown = "nocaute" } :: Style
function Poses.style(character: any): Style
	return if type(character) == "string" then Poses.STYLE[character] or Poses.USUAL else Poses.USUAL
end

return Poses

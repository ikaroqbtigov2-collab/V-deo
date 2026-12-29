--!strict
-- What the test menu's window can play (Lobby/AnimationStage): every move of the bodies, by group. ScreenSpec checks
-- that no clip of Combat/Clips is missing here.
--   clip   a clip of Combat/Clips        emote   Combat/EmoteFrames
--   car    getting in and out, driving ("van.enter": of a van)   lift    two people on a flying car

local DriveConfig = require(script.Parent.DriveConfig)

export type Move = { name: string, kind: "clip" | "emote" | "car" | "lift", id: string, air: boolean? } -- air: no floor under it
export type Group = { id: string, name: string, list: { Move } }

local function clip(name: string, id: string, air: boolean?): Move
	return { name = name, kind = "clip", id = id, air = air }
end

-- A van, a truck or a bus. other: it also has a door on the right.
local function big(kind: string, name: string, other: boolean): Group
	local list: { Move } = { { name = DriveConfig.say("enter", kind), kind = "car", id = `{kind}.enter` } }
	if other then
		table.insert(list, { name = "Entrar pela outra porta", kind = "car", id = `{kind}.enterRight` })
	end
	for _, m in { { "steal", DriveConfig.say("steal", kind) }, { "drive", "Dirigir" }, { "exit", DriveConfig.say("exit", kind) }, { "leap", "Sair em movimento" } } do
		table.insert(list, { name = m[2], kind = "car", id = `{kind}.{m[1]}` })
	end
	return { id = kind, name = name, list = list }
end

local Groups: { Group } = {
	{
		id = "Move",
		name = "Movimento",
		list = {
			clip("Parado", "parado"),
			clip("Andar", "andar"),
			clip("Correr", "correr"),
			clip("Pulo", "pulo"),
			clip("Queda", "queda", true),
			clip("Levitar", "levitar", true),
			clip("Voar", "voar", true),
			clip("Voo com impulso", "impulso", true),
			clip("Voo de lado", "voo_lado", true),
			clip("Pose da entrada das variantes", "entrada"),
		},
	},
	{
		id = "Fight",
		name = "Luta",
		list = {
			clip("Guarda", "guarda"),
			clip("Soco 1", "soco1"),
			clip("Soco 2", "soco2"),
			clip("Soco 3", "soco3"),
			clip("Chute", "chute"),
			clip("Gancho", "gancho"),
			clip("Martelo", "martelo"),
			clip("Bloquear", "bloquear"),
			clip("Guarda quebrada", "guarda_quebrada"),
			clip("Golpeado", "golpeado"),
			clip("Golpe forte recebido", "golpe_forte"),
			clip("Arremessado", "nocaute", true),
			clip("Esquiva para frente", "dash_frente"),
			clip("Esquiva para trás", "dash_tras"),
			clip("Esquiva para a esquerda", "dash_esq"),
			clip("Esquiva para a direita", "dash_dir"),
		},
	},
	{
		id = "Skill",
		name = "Golpes",
		list = {
			clip("Fulgor: Rajada Ocular", "laser_rajada"),
			clip("Fulgor: Raio Contínuo", "laser_raio"),
			clip("Fulgor: Propulsão", "laser_propulsao", true),
			clip("Fulgor: olhos superaquecidos", "laser_cego"),
			clip("Ímã: segurar o carro", "ima_segurar"),
			clip("Ímã: lançar", "ima_lancar"),
			clip("Ímã: bola de metal", "ima_bola"),
			clip("Ímã: arremesso grande", "ima_arremesso"),
			clip("Ímã: em cima do carro", "ima_surf", true),
			clip("Ímã: puxar os prédios", "ima_predios"),
			clip("Calvo: soco 1", "calvo_soco1"),
			clip("Calvo: soco 2", "calvo_soco2"),
			clip("Calvo: chute do combo", "calvo_chute"),
			clip("Calvo: guarda do contra-ataque", "calvo_espera"),
			clip("Calvo: resposta", "calvo_resposta"),
			clip("Calvo: lançar para cima", "calvo_lancar"),
			clip("Calvo: martelo no ar", "calvo_martelo_aereo"),
			clip("Calvo: corrida da Supremacia", "calvo_corrida"),
			clip("Prisioneiro: Soco demolidor", "prisioneiro_demolidor"),
			clip("Prisioneiro: Arremesso de destroços", "prisioneiro_destrocos"),
			clip("Prisioneiro: soco no chão 1", "prisioneiro_chao1"),
			clip("Prisioneiro: soco no chão 2", "prisioneiro_chao2"),
			clip("Prisioneiro: último golpe no chão", "prisioneiro_chao_final"),
			clip("Mascarado: Zigue-zague 1", "mascarado_zigue1"),
			clip("Mascarado: Zigue-zague 2", "mascarado_zigue2"),
			clip("Mascarado: carregando alguém", "mascarado_carregar", true),
			clip("Mascarado: fim da Caçada", "mascarado_final"),
			clip("Invasor: Finta", "invasor_finta"),
			clip("Invasor: desvio", "invasor_desvio"),
			clip("Invasor: golpe pelas costas", "invasor_costas"),
			clip("Invasor: Impacto sísmico", "invasor_sismico"),
			clip("Invasor: jogar no chão", "invasor_derrubar"),
			clip("Invasor: fim do Domínio", "invasor_dominio"),
			clip("Variantes: agarrar", "variante_agarrar"),
			clip("Variantes: concentrar", "variante_concentrar"),
			clip("Variantes: golpe no ar 1", "variante_aereo1"),
			clip("Variantes: golpe no ar 2", "variante_aereo2"),
			clip("Variantes: subir", "variante_subir", true),
			clip("Variantes: mergulho", "variante_mergulho", true),
			clip("Variantes: pouso", "variante_pouso"),
			clip("Variantes: arremessar", "variante_arremessar"),
			clip("Herói agarrado", "agarrado", true),
			clip("Colorado: Chipote Chillón", "colorado_marreta"),
			clip("Colorado: Buzina Paralisadora", "colorado_buzina"),
			clip("Colorado: arremessa a marreta", "colorado_arremesso"),
			clip("Colorado: pega a marreta", "colorado_pegar"),
			clip("Colorado: salta na vítima", "colorado_salto"),
			clip("Colorado: salta em quem voa", "colorado_salto_ar", true),
			clip("Colorado: pendurado, golpe 1", "colorado_pendurado1", true),
			clip("Colorado: pendurado, golpe 2", "colorado_pendurado2", true),
			clip("Colorado: pendurado, golpe 3", "colorado_pendurado3", true),
			clip("Colorado: pendurado, cabeçada", "colorado_pendurado4", true),
			clip("Colorado: cai de pé", "colorado_pouso"),
			clip("Colorado: Anteninhas", "colorado_anteninhas_curta"),
			clip("Colorado: desvia sozinho", "colorado_desvio"),
			clip("Quem errou o Colorado", "desviado"),
			clip("Colorado: achou a variante", "colorado_achei"),
			clip("Colorado: pose heroica", "colorado_heroico"),
			clip("Colorado: corrida do combo", "colorado_investida"),
			clip("Colorado: combo 1", "colorado_combo1"),
			clip("Colorado: combo 2", "colorado_combo2"),
			clip("Colorado: combo 3", "colorado_combo3"),
			clip("Colorado: golpe final", "colorado_final"),
			clip("Colorado: errou o combo", "colorado_errou"),
			clip("Colorado: parado", "colorado_parado"),
			clip("Colorado: andar", "colorado_andar"),
			clip("Colorado: correr", "colorado_correr"),
			clip("Colorado: apanhando", "colorado_golpeado"),
			clip("Colorado: golpe forte", "colorado_golpe_forte"),
			clip("Colorado: arremessado", "colorado_nocaute", true),
			clip("Colorado: vitória", "colorado_vitoria"),
			clip("Colorado: derrota", "colorado_derrota"),
			clip("Unbreakable: parado", "unb_parado"),
			clip("Unbreakable: guarda", "unb_guarda"),
			clip("Unbreakable: soco por cima", "unb_soco1"),
			clip("Unbreakable: gancho de esquerda", "unb_gancho"),
			clip("Unbreakable: ombro", "unb_ombro"),
			clip("Unbreakable: soco com salto", "unb_voador"),
			clip("Unbreakable: Quebra-órbita no chão", "unb_orbita"),
			clip("Unbreakable: Quebra-órbita no ar", "unb_giro", true),
			clip("Unbreakable: Perseguição no chão", "unb_deslize"),
			clip("Unbreakable: ombro que desequilibra", "unb_desequilibra"),
			clip("Unbreakable: Perseguição no ar", "unb_lanca", true),
			clip("Unbreakable: choque no ar", "unb_corpo", true),
			clip("Unbreakable: golpe a mais", "unb_extra"),
			clip("Unbreakable: golpe a mais no ar", "unb_extra_ar", true),
			clip("Unbreakable: derrapa quando erra", "unb_derrapa"),
			clip("Unbreakable: abre os braços", "unb_agarra"),
			clip("Unbreakable: abre os braços no ar", "unb_agarra_ar", true),
			clip("Unbreakable: arrasta pela rua", "unb_arrasta"),
			clip("Unbreakable: devolve para cima", "unb_devolve"),
			clip("Unbreakable: curva com alguém nas mãos", "unb_curva", true),
			clip("Unbreakable: arremessa para baixo", "unb_arremessa", true),
			clip("Unbreakable: começo do especial", "unb_arranque"),
			clip("Unbreakable: gira e joga para cima", "unb_rodopio"),
			clip("Unbreakable: gira e joga para baixo", "unb_rodopio_ar", true),
			clip("Unbreakable: cotovelada pelas costas", "unb_costas", true),
			clip("Unbreakable: sobe segurando", "unb_subida", true),
			clip("Unbreakable: mergulho com socos", "unb_mergulho", true),
			clip("Unbreakable: fim do especial", "unb_final"),
			clip("Unbreakable: vitória", "unb_vitoria"),
			clip("Paralisado pela buzina", "paralisado", true),
			clip("Investida", "investida"),
			clip("Pancada no chão", "pancada_chao"),
			clip("Apontar", "apontar"),
			clip("Puxar", "puxar"),
			clip("Poder", "poder"),
			clip("Deslizar", "deslizar"),
			clip("Carregar um carro", "carregar"),
		},
	},
	{
		id = "Car",
		name = "Carro",
		list = {
			{ name = "Entrar no carro", kind = "car", id = "enter" },
			{ name = "Entrar pela outra porta", kind = "car", id = "enterRight" },
			{ name = "Roubar o carro", kind = "car", id = "steal" },
			{ name = "Dirigir", kind = "car", id = "drive" },
			{ name = "Sair do carro", kind = "car", id = "exit" },
			{ name = "Sair com o carro andando", kind = "car", id = "leap" },
		},
	},
	big("van", "Van", true),
	big("truck", "Caminhão", true),
	big("bus", "Ônibus", false),
	{
		id = "Lift",
		name = "Carona",
		list = {
			{ name = "Oferecer a mão", kind = "lift", id = "offer" },
			{ name = "Subir no carro", kind = "lift", id = "board" },
			{ name = "Voar juntos", kind = "lift", id = "ride" },
			{ name = "Saltar do carro", kind = "lift", id = "hop" },
		},
	},
	{
		id = "Emote",
		name = "Emotes",
		list = {
			{ name = "BirdBrain", kind = "emote", id = "danca" },
			{ name = "Konton Boogie", kind = "emote", id = "konton" },
			{ name = "Edit", kind = "emote", id = "edit" },
		},
	},
}

return Groups

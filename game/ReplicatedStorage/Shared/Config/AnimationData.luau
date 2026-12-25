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
			clip("Colorado: Chipote Chillón", "colorado_marreta"),
			clip("Colorado: Buzina Paralisadora", "colorado_buzina"),
			clip("Colorado: Anteninhas", "colorado_anteninhas"),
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
		},
	},
}

return Groups

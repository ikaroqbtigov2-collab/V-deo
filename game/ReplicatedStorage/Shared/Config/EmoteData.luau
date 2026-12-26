--!strict
-- The emotes: what the shop shows, what the wheel plays. The moves are baked in Combat/EmoteFrames
-- (key `clip`), generated from docs/animacoes by tools/export_dance.mjs. An emote repeats until the
-- player moves. price 0 = everyone has it.

export type EmoteDef = {
	id: string,
	name: string, -- player-facing (pt-BR)
	description: string,
	credit: string?, -- whose moves these are
	price: number,
	order: number,
	clip: string, -- EmoteFrames
	seconds: number, -- one round of the moves
	still: number, -- the moment shown on cards and in the wheel, seconds
	sound: string?, -- AssetIds.Sounds
	soundSeconds: number, -- the music stops here and waits for the next round
	soundSpeed: number?, -- how much faster than recorded it plays
	show: string?, -- whoever dances sees it staged, through a camera of its own: "edit" (EditController)
}

local List: { EmoteDef } = {
	{
		id = "HandOnChin",
		name = "BirdBrain",
		description = "Passo com a mão no queixo, aviãozinho, marcha e um giro no final.",
		credit = "Dança de um vídeo de @tigerterritory",
		price = 0,
		order = 1,
		clip = "danca",
		seconds = 31.5,
		still = 4.03,
		sound = "EmoteDanca",
		soundSeconds = 31.5, -- the song is longer: it starts over with the moves
	},
	{
		id = "KontonBoogie",
		name = "Konton Boogie",
		description = "Pulinhos com palmas no alto, cotovelos, chutes de lado, um giro e o dedo para cima.",
		credit = "Dança dos vídeos de @hiroskar64 e @marilumique",
		price = 0,
		order = 2,
		clip = "konton",
		seconds = 1517 / 60,
		still = 23.4,
		sound = "EmoteKonton",
		soundSeconds = 1517 / 60, -- the music turns with the moves
	},
	{
		id = "Edit",
		name = "Edit",
		description = "Uma edit ao vivo: a câmera corta na batida, com cenários, elenco, banda e corações. Os outros veem só a dança.",
		credit = "Edição de @world__103",
		price = 0,
		order = 3,
		clip = "edit",
		seconds = 769 / 60,
		still = 0.2,
		sound = "EmoteEdit",
		soundSeconds = 769 / 60,
		soundSpeed = 1.08,
		show = "edit",
	},
}

local EmoteData = { List = List, ById = {} :: { [string]: EmoteDef }, SLOTS = 8 }

for _, def in List do
	EmoteData.ById[def.id] = def
end

function EmoteData.freeIds(): { string }
	local out = {}
	for _, def in List do
		if def.price <= 0 then
			table.insert(out, def.id)
		end
	end
	return out
end

-- The wheel as one text (player attribute EmoteWheel): ids split by commas, empty places stay empty.
function EmoteData.pack(wheel: { string }): string
	local out = table.create(EmoteData.SLOTS, "")
	for i = 1, EmoteData.SLOTS do
		out[i] = wheel[i] or ""
	end
	return table.concat(out, ",")
end

function EmoteData.unpack(text: any): { string }
	local out = table.create(EmoteData.SLOTS, "")
	if type(text) == "string" then
		for i, id in string.split(text, ",") do
			if i <= EmoteData.SLOTS and EmoteData.ById[id] then
				out[i] = id
			end
		end
	end
	return out
end

return EmoteData

--!strict
-- "Gráficos avançados" (the page docs/animacoes/graficos.html): the five signs, what each choice says and weighs.
-- `key` is the setting of the profile (ProfileSchema.SETTINGS); GraphicsController shows them, and who obeys is:
--   capeQuality   CapeController          carDistance  CarController, StreetPropController
--   drawDistance  DrawDistanceController  shadows, particles  QualityController (Quality)

local GraphicsConfig = {}

export type Option = { value: any, name: string, note: string }
export type Sign = { key: string, name: string, move: string, options: { Option }?, min: number, max: number, step: number, note: string }

GraphicsConfig.SIGNS = {
	{
		key = "capeQuality", name = "Capas", move = "cape", min = 0, max = 0, step = 0, note = "",
		options = {
			{ value = "Simple", name = "Simples", note = "A capa fica dura, como era antes. É a mais leve." },
			{ value = "Normal", name = "Normal", note = "A capa balança com o vento e com o corpo." },
			{ value = "Detailed", name = "Detalhada", note = "O pano ganha dobras pequenas e mais capas mexem ao mesmo tempo. Pesa mais." },
		},
	},
	{
		key = "carDistance", name = "Distância do detalhe", move = "detail", options = nil, min = 20, max = 160, step = 10,
		note = "Até onde a rua usa o modelo completo. Aqui, o que está cinza é o modelo leve.",
	},
	{
		key = "drawDistance", name = "Distância de desenho", move = "draw", options = nil, min = 300, max = 1500, step = 100,
		note = "Até onde a cidade aparece. É o que mais pesa no celular.",
	},
	{
		key = "shadows", name = "Sombras", move = "shadow", min = 0, max = 0, step = 0, note = "",
		options = {
			{ value = false, name = "Desligadas", note = "Ninguém faz sombra no chão. Ajuda bastante um celular fraco." },
			{ value = true, name = "Ligadas", note = "Prédios, carros e pessoas fazem sombra." },
		},
	},
	{
		key = "particles", name = "Partículas", move = "dust", min = 0, max = 0, step = 0, note = "",
		options = {
			{ value = "Low", name = "Poucas", note = "Pouca poeira e poucos cacos em cada golpe." },
			{ value = "Medium", name = "Médias", note = "Pouco mais da metade da poeira e dos cacos." },
			{ value = "High", name = "Todas", note = "Poeira, cacos, vidro e fogo por inteiro." },
		},
	},
} :: { Sign }

GraphicsConfig.START = "Mude um ajuste e ele mostra a diferença."
-- with "Gráficos" on "Leve" the sun makes no shadow, whatever this sign says
GraphicsConfig.LOW_SHADOWS = "Com Gráficos no Leve, a cidade continua sem sombras."

GraphicsConfig.DEFAULT = { capeQuality = "Normal", carDistance = 60, drawDistance = 1200, shadows = true, particles = "High" } :: { [string]: any }
GraphicsConfig.NO_LIMIT = 1500 -- a drawDistance from here on hides nothing

local CAPE: { [string]: number } = { Simple = 0, Normal = 0.09, Detailed = 0.2 }
local DUST: { [string]: number } = { Low = 0, Medium = 0.075, High = 0.15 }

-- How heavy a set of choices is, 0 to 1 (an estimate, in the measures of the page), and its word.
function GraphicsConfig.weight(set: { [string]: any }): (number, string)
	local w = (CAPE[set.capeQuality] or 0) + (set.carDistance - 20) / 140 * 0.22 + (set.drawDistance - 300) / 1200 * 0.28
		+ (if set.shadows then 0.15 else 0) + (DUST[set.particles] or 0)
	return w, if w < 0.36 then "Leve" elseif w < 0.72 then "Médio" else "Pesado"
end

function GraphicsConfig.sign(key: string): Sign?
	for _, s in GraphicsConfig.SIGNS do
		if s.key == key then
			return s
		end
	end
	return nil
end

return GraphicsConfig

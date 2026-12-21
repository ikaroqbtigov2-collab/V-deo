--!strict
-- Match rules and timings. Every tunable number for the round loop lives here.

local MatchConfig = {
	MaxPlayers = 10,
	TeamSize = 5, -- per team on a full server
	MinPlayers = 4, -- smallest match (2 v 2)

	-- Intermission: a full server starts after FullWaitSeconds; otherwise, once
	-- PartialWaitSeconds have passed, any even count >= MinPlayers starts.
	FullWaitSeconds = 30,
	PartialWaitSeconds = 60,
	WaitingRecheckSeconds = 5,

	DraftSeconds = 8,
	MatchSeconds = 600,
	ResultSeconds = 12,

	HeroLives = 3,
	HeroRespawnSeconds = 15,
	LobbyRespawnSeconds = 3,

	-- Weight for being drafted as a variant when the player was a variant last match (1 = normal).
	RepeatVariantWeight = 0.35,

	-- Damage dealt within this window counts towards elimination / assist.
	AssistWindowSeconds = 10,

	PhaseNames = {
		Intermission = "Intervalo",
		Draft = "Sorteio",
		Match = "Partida",
		Result = "Resultado",
	},

	TeamNames = {
		Hero = "Heróis",
		Variant = "Variantes",
	},

	TeamColors = {
		Hero = Color3.fromRGB(45, 130, 235),
		Variant = Color3.fromRGB(220, 40, 45),
	},
}

return MatchConfig

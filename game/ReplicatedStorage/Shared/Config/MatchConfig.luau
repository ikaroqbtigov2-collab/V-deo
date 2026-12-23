--!strict
-- Match rules and timings. Every tunable number for the round loop lives here.

local MatchConfig = {
	MaxPlayers = 10,
	TeamSize = 5, -- per team on a full server
	MinPlayers = 2, -- smallest match (1 v 1)

	-- Intermission: a full server starts after FullWaitSeconds; otherwise, once
	-- PartialWaitSeconds have passed, any count >= MinPlayers starts; with an odd one the heroes are one more (MatchRules.teamSizes).
	FullWaitSeconds = 30,
	PartialWaitSeconds = 60,
	WaitingRecheckSeconds = 5,

	DraftSeconds = 16, -- the lobby train: arrives, opens, camera boards, black card, teleport (TrainTimeline.TELEPORT)
	MatchSeconds = 600,
	ResultSeconds = 12,

	-- The arrival of the variants opens a match (VariantEntrance, on every participant's screen at once).
	-- Nobody can hurt anybody until it is over, and the match clock starts after it.
	EntranceDelay = 1.6, -- the teleport and the new bodies settle behind the black screen
	EntranceSeconds = 5.6, -- VariantEntrance.SECONDS
	EntranceAfter = 1, -- the picture comes back before the first punch

	HeroLives = 3,
	HeroRespawnSeconds = 15,
	LobbyRespawnSeconds = 3,
	TestRespawnSeconds = 3, -- in an endless test match (admin's test menu)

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
		Hero = Color3.fromRGB(70, 120, 180),
		Variant = Color3.fromRGB(170, 40, 45),
	},
}

return MatchConfig

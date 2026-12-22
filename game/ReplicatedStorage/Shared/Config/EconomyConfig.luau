--!strict
-- Currency and rewards. The server is the only one that reads these to grant money.

local EconomyConfig = {
	CurrencyName = "Créditos",
	StartingCredits = 0,
	DefaultHero = "Flare", -- who a player is when nothing (valid) is equipped

	Rewards = {
		Participation = 50,
		Win = 150,
		Elimination = 60,
		Assist = 30,
		SavePedestrian = 10,
	},

	-- Destruction as a variant pays per point up to this cap per match.
	DestructionCapPerMatch = 120,

	-- Safety cap for any single grant (catches bugs that would hand out huge sums).
	MaxSingleGrant = 5000,

	-- Test menu: the presents it may give and where they stop.
	TestGifts = { 1000, 5000, 20000 },
	MaxTestCredits = 1000000,
}

return EconomyConfig

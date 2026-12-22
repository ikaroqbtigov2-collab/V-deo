--!strict
-- Every tunable of the city systems (traffic, pedestrians, destruction, news, rescue, lighting).

local CityConfig = {
	Traffic = {
		RenderDistance = 700, -- client draws vehicles closer than this to the camera
		LightsRefresh = 0.25, -- seconds between traffic light colour checks
		PhysicsLifetime = 25, -- a grabbed or knocked car stays a physics car this long
		KnockPower = 30, -- impact power that turns a passing car into a physics car
		MaxPhysical = 8,
	},
	Pedestrians = {
		MaxPC = 40,
		MaxMobile = 18,
		SpawnRadius = 240, -- spawned on sidewalk nodes within this distance of the camera
		DespawnRadius = 330,
		WalkSpeed = 5.5,
		RunSpeed = 17,
		FleeRadius = 70, -- a variant or a fight closer than this makes them run
		FleeSeconds = 6,
		PauseChance = 0.35, -- chance to stop (phone / chat / look) on reaching a corner
		PauseSeconds = { 2, 6 },
		ScreamLines = { "Socorro!", "Corre!", "Aaaah!", "Uma variante!", "Fujam!" },
	},
	Destruction = {
		CellSize = 64, -- spatial hash cell
		GlassPower = 10, -- minimum impact power per kind
		PanelPower = 35,
		PropPower = 15,
		MaxDebris = 220,
		DebrisLife = 6, -- seconds before a debris piece starts fading
		DebrisFade = 1.5,
		PanicInterval = 0.5, -- at most one panic broadcast per this many seconds
		PointsPerBreak = { Glass = 1, Panel = 2, Prop = 1, StreetProp = 1, Chunk = 1 },
		CarvePower = 35, -- impacts this strong cut holes in any building part (Shared.City.Carve)
		CarveMaxHalf = 12, -- the biggest hole (half size, studs), however big the blast
		MaxFragments = 6000, -- new pieces a match may create by carving; past it, only glass and panels break
		MaxPayload = 60, -- debris boxes sent to clients per impact
	},
	News = {
		MinInterval = 12, -- seconds between two news items
		RevealAfter = 45, -- a variant that does not move for this long gets its region revealed
		RevealMoveThreshold = 30, -- studs that count as moving
		BannerSeconds = 6,
		AlertSeconds = 20, -- minimap region blinks this long
		QueueMaxAge = 10, -- queued items older than this are dropped
	},
	Rescue = {
		IntervalSeconds = { 45, 75 },
		MaxActive = 2,
		TimeoutSeconds = 60,
		PromptDistance = 10,
		ServerCheckDistance = 16,
		HoldSeconds = 1,
	},
	Lighting = {
		Weights = { Day = 0.45, Sunset = 0.3, Night = 0.25 },
		Presets = {
			Day = { -- hazy afternoon, warm sun, desaturated
				ClockTime = 15.2,
				Brightness = 2.4,
				Ambient = { 92, 94, 100 },
				OutdoorAmbient = { 118, 118, 122 },
				ColorShiftTop = { 255, 238, 214 },
				AtmosphereColor = { 200, 196, 186 },
				AtmosphereDecay = { 120, 118, 112 },
				AtmosphereDensity = 0.34,
				Tint = { 255, 250, 242 },
				Saturation = -0.12,
				Contrast = 0.08,
			},
			Sunset = { -- low golden sun through haze
				ClockTime = 17.4,
				Brightness = 2.4,
				Ambient = { 120, 100, 92 },
				OutdoorAmbient = { 146, 122, 108 },
				ColorShiftTop = { 255, 176, 112 },
				AtmosphereColor = { 214, 176, 140 },
				AtmosphereDecay = { 150, 96, 80 },
				AtmosphereDensity = 0.3,
				Tint = { 255, 238, 220 },
				Saturation = -0.06,
				Contrast = 0.1,
			},
			Night = { -- sodium street light, readable shapes
				ClockTime = 21.5,
				Brightness = 1.2,
				Ambient = { 76, 80, 96 },
				OutdoorAmbient = { 96, 100, 120 },
				ColorShiftTop = { 150, 160, 200 },
				AtmosphereColor = { 70, 76, 96 },
				AtmosphereDecay = { 40, 44, 60 },
				AtmosphereDensity = 0.3,
				Tint = { 236, 236, 245 },
				Saturation = -0.1,
				Contrast = 0.12,
			},
		},
		WindowLitShare = 0.6, -- share of windows lit at night
		WindowColor = { 255, 214, 140 },
	},
}

return CityConfig

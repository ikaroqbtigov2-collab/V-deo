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
		MaxDebris = 150,
		DebrisLife = 6, -- seconds before a debris piece starts fading
		DebrisFade = 1.5,
		PanicInterval = 0.5, -- at most one panic broadcast per this many seconds
		PointsPerBreak = { Glass = 1, Panel = 2, Prop = 1, StreetProp = 1 },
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
			Day = {
				ClockTime = 14.5,
				Brightness = 2.2,
				Ambient = { 120, 120, 130 },
				OutdoorAmbient = { 140, 140, 150 },
				ColorShiftTop = { 255, 245, 230 },
				AtmosphereColor = { 199, 220, 240 },
				AtmosphereDecay = { 106, 140, 180 },
				AtmosphereDensity = 0.25,
				Tint = { 255, 255, 255 },
				Saturation = 0.06,
				Contrast = 0.08,
			},
			Sunset = {
				ClockTime = 17.4,
				Brightness = 2.6,
				Ambient = { 160, 130, 120 },
				OutdoorAmbient = { 180, 150, 135 },
				ColorShiftTop = { 255, 180, 120 },
				AtmosphereColor = { 255, 205, 170 },
				AtmosphereDecay = { 220, 140, 120 },
				AtmosphereDensity = 0.22,
				Tint = { 255, 240, 226 },
				Saturation = 0.12,
				Contrast = 0.06,
			},
			Night = {
				ClockTime = 21.5,
				Brightness = 1.4,
				Ambient = { 95, 105, 145 },
				OutdoorAmbient = { 120, 130, 175 },
				ColorShiftTop = { 150, 170, 255 },
				AtmosphereColor = { 110, 130, 190 },
				AtmosphereDecay = { 60, 70, 120 },
				AtmosphereDensity = 0.28,
				Tint = { 225, 232, 255 },
				Saturation = 0.04,
				Contrast = 0.1,
			},
		},
		WindowLitShare = 0.6, -- share of windows lit at night
		WindowColor = { 255, 214, 140 },
	},
}

return CityConfig

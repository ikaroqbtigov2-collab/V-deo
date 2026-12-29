--!strict
-- Every tunable of the city systems (traffic, pedestrians, destruction, news, rescue, lighting).

local CityConfig = {
	Traffic = {
		RenderDistance = 700, -- client draws vehicles closer than this to the camera
		LightsRefresh = 0.25, -- seconds between traffic light colour checks
		PhysicsLifetime = 25, -- a grabbed or knocked car stays a physics car this long
		KnockPower = 30, -- impact power that turns a passing car into a physics car
		MaxPhysical = 12,
		ParkedDistance = { other = 320, phone = 200 }, -- parked cars are drawn up to here
	},
	Pedestrians = {
		PerBlock = 28, -- people who live on each block's sidewalks (the same ones for every player)
		MaxPC = 90, -- drawn at once, the closest ones
		MaxMobile = 36,
		NearPC = 14, -- of those, how many with all the details
		NearMobile = 5,
		NearRange = 48, -- studs from the camera
		FullRange = 130, -- beyond it, or behind the camera, they move in fewer steps
		Range = 250,
		WalkSpeed = 5.5,
		RunSpeed = 17,
		PauseSeconds = { 2, 6 },
		LieSeconds = 2.5, -- one a variant struck down fades after this
		BackSeconds = 45, -- and then somebody else takes their place, when no player is this close:
		BackRange = 110,
		Mind = { -- PedMind: how the ones who see danger think
			Fear = 74, -- studs: closer than this they run
			Watch = { 58, 125 }, -- between these, the bold stop and look
			Close = 46, -- whoever is watching or helping leaves
			TooClose = 13, -- closer than this, the hiding place is no good
			CoverRange = 90, -- how far away they look for one
			Calm = { 4, 13 }, -- seconds of quiet before they look out (the bold, the timid)
			Think = 0.5, -- seconds between two thoughts
			Most = 130, -- people with a plan at once, in the whole city
		},
		Hurt = {
			Health = { 80, 125 },
			DeadlyDrop = 12, -- studs of fall nobody survives
			Stay = 150, -- somebody hurt waits this long; then, unseen, they are gone
			HelpRange = 55, -- who comes to help is closer than this
			HelpAfter = 4, -- seconds of quiet first
		},
		Lines = { -- what they say, by what they do; `Share` of them
			Share = 0.45,
			run = { "Socorro!", "Corre!", "Sai da frente!", "Fujam!", "Uma variante!" },
			film = { "Olha aquilo!", "Tá gravando?", "Não acredito." },
			hide = { "Fica quieto.", "Ele viu a gente?", "Por favor, não." },
			peek = { "Já foi?", "Acho que passou." },
			leg = { "Minha perna!", "Não consigo levantar!", "Alguém me ajuda!" },
			arm = { "Meu braço!", "Ai, meu braço..." },
			ribs = { "Não consigo... respirar.", "Minhas costelas..." },
			help = { "Calma, estou aqui.", "Não se mexe.", "Vai ficar tudo bem." },
			call = { "Preciso de uma ambulância!", "Tem gente ferida aqui!" },
		},
		DriverLines = { "Meu carro!", "Ei! Sai daí!", "Leva, leva!", "Socorro!" },
	},
	Destruction = {
		Cell = 32, -- spatial hash cell (studs, 3D)
		GlassPower = 10, -- minimum impact power per kind
		PanelPower = 35,
		PropPower = 15,
		CarvePower = 35, -- walls, floors, roofs, columns
		CarveMaxHalf = 14, -- the biggest hole (half size, studs), however big the blast
		SmallShare = 0.55, -- a hole that takes this share of a part takes the whole part
		MaxFragments = 2600, -- past this many loose pieces, each cut keeps only its two biggest ones
		CutBudget = 0.003, -- seconds of cutting per server frame; the rest waits for the next one
		RemovePerFrame = 90, -- parts of a fallen building taken out per frame (and put back at the end)
		SendInterval = 0.1, -- all the breaks of this long travel in one message
		MaxPayload = 20, -- debris boxes per message
		MaxDebris = 120, -- pieces flying on a computer / on a phone
		MaxDebrisMobile = 50,
		DebrisLife = 6, -- seconds before a debris piece starts fading
		DebrisFade = 1.5,
		PanicInterval = 0.8, -- at most one panic broadcast per this many seconds
		PointsPerBreak = { Glass = 1, Panel = 2, Prop = 1, StreetProp = 1, Solid = 1, Collapse = 25 },
	},
	-- A building is watched floor by floor: how much of what stood there (walls, columns, glass) is
	-- still standing decides whether it smokes, burns or comes down from that floor up.
	Building = {
		Floor = 12, -- studs
		CriticalFloor = 0.78, -- a floor this worn, or
		CriticalTotal = 0.85, -- the whole building this worn: critical (smoke, maybe fire)
		CollapseFloor = 0.58, -- a floor under this gives way: everything above it falls
		FireChance = 0.7,
		MaxFires = 3, -- burning buildings at a time
		FireSeconds = 50,
		BurnEvery = 2.5, -- the fire eats another bit this often
		BurnRadius = 5,
		FallSeconds = 2.6,
		Rubble = 16, -- blocks left where it fell
		CrushDamage = 120, -- to the attacker's enemies under it
		MaxFalling = 220, -- pieces a computer / a phone animates in a collapse
		MaxFallingMobile = 80,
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
			Day = { -- clear afternoon: warm sun down the streets, cool shade, haze far away
				ClockTime = 14.3,
				Latitude = 28,
				Brightness = 2.4,
				Exposure = 0.06,
				Ambient = { 136, 140, 148 },
				OutdoorAmbient = { 170, 174, 184 },
				ColorShiftTop = { 255, 236, 208 },
				Diffuse = 0.75,
				Specular = 0.25,
				AtmosphereColor = { 214, 212, 204 },
				AtmosphereDecay = { 140, 144, 148 },
				AtmosphereDensity = 0.3,
				AtmosphereOffset = 0.2,
				Haze = 1.7,
				Glare = 0.25,
				Tint = { 255, 251, 244 },
				Saturation = -0.14,
				Contrast = 0.12,
				Bloom = 0.25,
				CloudCover = 0.52,
				CloudColor = { 244, 244, 242 },
			},
			Sunset = { -- low golden sun, long shadows, blue shade
				ClockTime = 16.8,
				Latitude = 28,
				Brightness = 2.6,
				Exposure = 0.2,
				Ambient = { 134, 126, 130 },
				OutdoorAmbient = { 168, 154, 154 },
				ColorShiftTop = { 255, 180, 116 },
				Diffuse = 0.55,
				Specular = 0.3,
				AtmosphereColor = { 222, 196, 164 },
				AtmosphereDecay = { 158, 130, 112 },
				AtmosphereDensity = 0.28,
				AtmosphereOffset = 0.15,
				Haze = 1.3,
				Glare = 0.5,
				Tint = { 255, 240, 224 },
				Saturation = -0.12,
				Contrast = 0.12,
				Bloom = 0.35,
				CloudCover = 0.56,
				CloudColor = { 250, 206, 172 },
			},
			Night = { -- sodium street light and lit windows, shapes still readable
				ClockTime = 21.5,
				Latitude = 28,
				Brightness = 1.9,
				Exposure = 0.25,
				Ambient = { 126, 132, 154 },
				OutdoorAmbient = { 138, 146, 174 },
				ColorShiftTop = { 150, 164, 206 },
				Diffuse = 0.35,
				Specular = 0.3,
				AtmosphereColor = { 66, 76, 100 },
				AtmosphereDecay = { 34, 40, 60 },
				AtmosphereDensity = 0.32,
				AtmosphereOffset = 0.05,
				Haze = 1.8,
				Glare = 0,
				Tint = { 238, 240, 250 },
				Saturation = -0.04,
				Contrast = 0.14,
				Bloom = 0.3,
				CloudCover = 0.45,
				CloudColor = { 72, 78, 96 },
			},
		},
		WindowLitShare = 0.36, -- share of windows lit at night
		WindowColor = { 184, 158, 120 },
	},
}

return CityConfig

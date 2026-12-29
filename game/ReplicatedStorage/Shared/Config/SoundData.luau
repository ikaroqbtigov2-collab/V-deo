--!strict
-- Every sound of the game, except the music of an emote (AssetIds + EmoteSound).
-- All ids are public audio of Roblox's official libraries: ProSoundEffects (effects) and APMOfficial (music),
-- each one looked up by its official name and loaded in the editor. To change a sound, change its id here;
-- the test menu (section "Som") plays them one by one.
--
--   ids      one is drawn each time, never the same twice in a row
--   volume   0..1 before the player's own volume settings
--   pitch    lowest and highest playback speed drawn (repeated sounds must not sound like a machine)
--   near/far studs: full volume up to near, silent from far on. Without them the sound has no place (2D)
--   gap      seconds before the same sound may start again
--   voices   how many at the same time
--   from/cut where in the recording it starts, and after how many seconds it fades out
--   with     another sound that plays along (the weight under a hit)

export type Def = {
	label: string,
	ids: { number },
	volume: number,
	pitch: { number }?,
	near: number?,
	far: number?,
	gap: number?,
	voices: number?,
	from: number?,
	cut: number?,
	loop: boolean?,
	music: boolean?,
	with: string?,
}

local function def(d: Def): Def
	return d
end

local SoundData = {}

SoundData.List = {
	-- Music (APM)
	LobbyMusic = def({ label = "Música do saguão", ids = { 9043586313 }, volume = 0.32, loop = true, music = true }), -- The Missing (b)
	FightMusic = def({ label = "Música da luta", ids = { 9044582869, 9047147693 }, volume = 0.27, loop = true, music = true }), -- Fight To the Last Ship (B), Hell Racing Squad C
	LastMinuteMusic = def({ label = "Música do último minuto", ids = { 1843033302 }, volume = 0.36, loop = true, music = true }), -- Tactical Pulse
	Victory = def({ label = "Vitória", ids = { 9041815872 }, volume = 0.55, music = true }), -- The Heroes Return
	Defeat = def({ label = "Derrota", ids = { 1841824473 }, volume = 0.5, music = true }), -- The Power and the Drama (sting)

	-- Places
	CityDay = def({ label = "Cidade de dia", ids = { 9112758136 }, volume = 0.24, loop = true }), -- City Ambience 3
	CityNight = def({ label = "Cidade à noite", ids = { 9112759541 }, volume = 0.24, loop = true }), -- City Night Ambience 1
	Station = def({ label = "Fundo da estação", ids = { 9119643864 }, volume = 0.12, loop = true }), -- Storm Drain Presence 1
	Horn = def({ label = "Buzina ao longe", ids = { 9120386436, 9120386447, 9114402205 }, volume = 0.2, pitch = { 0.9, 1.05 }, near = 30, far = 320, gap = 6 }),
	Scream = def({ label = "Grito de civil", ids = { 9114399323, 9125652139, 9125652956 }, volume = 0.3, pitch = { 0.94, 1.06 }, near = 14, far = 130, gap = 1.6, voices = 2 }),

	-- Moving
	Step = def({ label = "Passo", ids = { 9114523161, 9114523345, 9114523358 }, volume = 0.13, pitch = { 1.15, 1.35 }, near = 8, far = 60, voices = 2 }),
	Land = def({ label = "Cair no chão", ids = { 9113480917 }, volume = 0.35, pitch = { 0.9, 1.05 }, near = 10, far = 90, gap = 0.2 }),
	Dash = def({ label = "Esquiva", ids = { 9126229255, 9126229267 }, volume = 0.32, pitch = { 1, 1.15 }, near = 12, far = 90 }),
	TakeOff = def({ label = "Levantar voo", ids = { 9114377700 }, volume = 0.4, pitch = { 0.95, 1.05 }, near = 16, far = 160, cut = 1.6 }),
	Impulse = def({ label = "Impulso do voo", ids = { 9120705982 }, volume = 0.5, pitch = { 0.95, 1.08 }, near = 24, far = 320 }), -- Whoosh Explosion
	Wind = def({ label = "Vento do voo", ids = { 9113286969 }, volume = 0.55, loop = true }), -- Wind Light Blustery Low Howl
	Heartbeat = def({ label = "Vida baixa", ids = { 9043365727 }, volume = 0.3, loop = true }),

	-- Fighting
	Swing = def({ label = "Soco no ar", ids = { 9120709480, 9120708843 }, volume = 0.26, pitch = { 1, 1.2 }, near = 10, far = 70 }),
	SwingHeavy = def({ label = "Último soco no ar", ids = { 9120728815, 9120729007, 9120729005 }, volume = 0.34, pitch = { 0.95, 1.08 }, near = 12, far = 90 }),
	Hit = def({ label = "Soco que acerta", ids = { 9117969584, 9117969687, 9117969878, 9117969990 }, volume = 0.5, pitch = { 0.94, 1.08 }, near = 14, far = 140, voices = 2 }), -- Punch Kit Beefy Hit
	HitHeavy = def({ label = "Golpe forte", ids = { 9117969717, 9117969892 }, volume = 0.62, pitch = { 0.88, 1 }, near = 18, far = 220, voices = 2, with = "HitWeight" }),
	HitWeight = def({ label = "Peso do golpe forte", ids = { 9113535176 }, volume = 0.5, pitch = { 0.92, 1.04 }, near = 18, far = 220 }), -- Body Slam Low End Thump
	Block = def({ label = "Defesa", ids = { 9113566123, 9113572566 }, volume = 0.42, pitch = { 0.8, 0.9 }, near = 14, far = 120 }), -- Boxing Hits, lower: a guard, not a face
	GuardBreak = def({ label = "Guarda quebrada", ids = { 9118617344 }, volume = 0.55, near = 16, far = 160, with = "HitWeight" }),
	Dodge = def({ label = "Golpe desviado", ids = { 9120708843 }, volume = 0.3, pitch = { 1.3, 1.45 }, near = 12, far = 90 }),
	WebShot = def({ label = "Teia disparada", ids = { 9113612888, 9113612424 }, volume = 0.36, pitch = { 1.05, 1.25 }, near = 14, far = 150, gap = 0.05, voices = 3 }), -- Buggy Whip Quick Swish Crack
	WebWrap = def({ label = "Teia enrolando", ids = { 9113836270, 9113836369 }, volume = 0.3, pitch = { 0.9, 1.05 }, near = 12, far = 110 }), -- Cloth Rip Zippy
	Sense = def({ label = "Sentido aracnídeo", ids = { 9117320784 }, volume = 0.34, pitch = { 1.5, 1.6 }, gap = 0.3 }), -- Piano Sting Slowed Vibrato
	SensePerfect = def({ label = "Esquiva perfeita", ids = { 9119853894 }, volume = 0.4, pitch = { 1.1, 1.2 } }), -- Synth Whip Crack Whoosh
	Slam = def({ label = "Golpe em área", ids = { 9116479357, 9116476848 }, volume = 0.6, pitch = { 0.9, 1.05 }, near = 26, far = 320 }), -- Massive Footstep Impact
	Blast = def({ label = "Explosão", ids = { 9114362774, 9117982449 }, volume = 0.55, pitch = { 0.9, 1.05 }, near = 30, far = 420, gap = 0.08, voices = 2 }),

	-- El Colorado
	Chipote = def({ label = "Marreta do Colorado", ids = { 9125994543, 9125994546, 9125994553, 9125994558, 9125994570 }, volume = 0.5, pitch = { 0.92, 1.08 }, near = 14, far = 150, voices = 2 }), -- Squeeze Toy Squeaky Rubber
	SqueezeHorn = def({ label = "Buzina de apertar", ids = { 9113438364, 9113438365 }, volume = 0.6, pitch = { 0.96, 1.04 }, near = 20, far = 260, voices = 3, cut = 0.42 }), -- Bike Horn Squeeze
	Stunned = def({ label = "Paralisado pela buzina", ids = { 9113496949 }, volume = 0.5, near = 16, far = 180 }), -- Body Hit Comic
	HitKept = def({ label = "Golpe guardado", ids = { 9113566123, 9113572566 }, volume = 0.22, pitch = { 1.2, 1.4 }, near = 12, far = 100, gap = 0.05, voices = 2 }),
	StunRelease = def({ label = "Golpes guardados soltos", ids = { 9114362774, 9117982449 }, volume = 0.55, pitch = { 1, 1.12 }, near = 26, far = 360, with = "HitWeight" }),
	Antennae = def({ label = "Anteninhas", ids = { 9112823813 }, volume = 0.5, pitch = { 1.5, 1.6 }, near = 12, far = 80, cut = 0.8 }), -- Light Bulb Buzz

	-- Lasers and metal
	Bolt = def({ label = "Rajada ocular", ids = { 9118792325 }, volume = 0.32, pitch = { 0.95, 1.12 }, near = 18, far = 200, voices = 3 }), -- Sci-Fi Weapon 9
	BeamStart = def({ label = "Laser começando", ids = { 9116225257 }, volume = 0.42, pitch = { 0.9, 1 }, near = 20, far = 260, cut = 1.4, gap = 0.3 }), -- Laser Blast 101
	Beam = def({ label = "Laser contínuo", ids = { 9114330786 }, volume = 0.42, near = 20, far = 220, loop = true }), -- Energy Field Constant
	Overheat = def({ label = "Superaquecer", ids = { 9119165650 }, volume = 0.5, near = 16, far = 120 }), -- Sizzle
	MetalCatch = def({ label = "Metal puxado", ids = { 9116774591 }, volume = 0.42, pitch = { 0.85, 1 }, near = 18, far = 180, gap = 0.12, voices = 2 }),
	MetalHold = def({ label = "Metal flutuando", ids = { 9116635970 }, volume = 0.2, near = 18, far = 130, loop = true }), -- Metal Groan Grinding
	MetalThrow = def({ label = "Metal arremessado", ids = { 9114156829 }, volume = 0.5, pitch = { 0.9, 1 }, near = 22, far = 240 }),
	Rumble = def({ label = "Prédio arrancado", ids = { 9118749929 }, volume = 0.6, near = 60, far = 700, from = 8, cut = 6, gap = 2 }),

	-- The city breaking
	Glass = def({ label = "Vidro quebrando", ids = { 9114592102, 9114592245, 9114591567 }, volume = 0.36, pitch = { 0.95, 1.1 }, near = 18, far = 200, gap = 0.12, voices = 2 }),
	Wall = def({ label = "Parede quebrando", ids = { 9125869504, 9118617344, 9114855870 }, volume = 0.42, pitch = { 0.8, 0.95 }, near = 22, far = 260, gap = 0.1, voices = 2 }),
	WallBig = def({ label = "Parede inteira", ids = { 9120479801 }, volume = 0.55, pitch = { 0.85, 1 }, near = 30, far = 420, gap = 0.5, voices = 2, cut = 3.6 }), -- Wall Crash 1
	Prop = def({ label = "Objeto da rua", ids = { 9116524151, 9126242477 }, volume = 0.34, pitch = { 0.95, 1.1 }, near = 16, far = 150, gap = 0.12 }),
	Collapse = def({ label = "Prédio desabando", ids = { 9113220485 }, volume = 0.75, pitch = { 0.92, 1 }, near = 70, far = 1000, gap = 1, voices = 2, cut = 9, with = "CollapseBoom" }), -- Avalanche Rocky Destruction
	CollapseBoom = def({ label = "Estouro do desabamento", ids = { 9114224354 }, volume = 0.5, near = 70, far = 1000, cut = 4 }), -- Earthquake Explosion
	FireStart = def({ label = "Fogo pegando", ids = { 9114446852 }, volume = 0.45, near = 26, far = 260, gap = 0.4 }),
	Fire = def({ label = "Fogo", ids = { 9112780462 }, volume = 0.5, near = 18, far = 140, loop = true }),

	-- Cars
	EngineStart = def({ label = "Ligar o motor", ids = { 9125345489 }, volume = 0.4, near = 14, far = 110, cut = 1.7 }),
	Engine = def({ label = "Motor", ids = { 9112988114 }, volume = 0.34, near = 14, far = 160, loop = true }), -- Chevy Pickup Truck Idle
	Skid = def({ label = "Pneu cantando", ids = { 9120079330 }, volume = 0.4, near = 16, far = 170, loop = true }),
	CarDoor = def({ label = "Porta do carro", ids = { 9119630452 }, volume = 0.3, pitch = { 1.25, 1.35 }, near = 10, far = 70, cut = 0.9 }),
	CarCrash = def({ label = "Batida de carro", ids = { 9120270688 }, volume = 0.6, pitch = { 0.95, 1.08 }, near = 22, far = 280, gap = 0.25, voices = 2 }), -- Truck Hit Body
	CarExplode = def({ label = "Carro destruído", ids = { 9114554567, 9114554766 }, volume = 0.65, near = 34, far = 460, gap = 0.15, voices = 2, with = "CarCrash" }), -- Gas Fire Explosion

	-- Train
	Train = def({ label = "Trem", ids = { 9119665017 }, volume = 0.6, near = 34, far = 260 }), -- Subway Train 2
	TrainChime = def({ label = "Aviso das portas", ids = { 9114301847 }, volume = 0.32, near = 40, far = 170 }),
	TrainDoor = def({ label = "Portas do trem", ids = { 9119630180 }, volume = 0.3, near = 26, far = 120 }),

	-- Interface
	Click = def({ label = "Botão", ids = { 9119717529, 9119717523 }, volume = 0.26 }),
	Tick = def({ label = "Sorteio girando", ids = { 9120489791 }, volume = 0.26, pitch = { 1.1, 1.2 }, voices = 2 }),
	Confirm = def({ label = "Escolha feita", ids = { 9119802003 }, volume = 0.24, gap = 0.2 }),
	Error = def({ label = "Não pode", ids = { 9117869243 }, volume = 0.24, gap = 0.5 }),
	Buy = def({ label = "Compra", ids = { 9113728049 }, volume = 0.32, gap = 0.3 }),
	News = def({ label = "Notícia", ids = { 9117060347 }, volume = 0.2, gap = 3 }),
	Beep = def({ label = "Contagem final", ids = { 9119141141 }, volume = 0.18, gap = 0.5 }),
	MatchStart = def({ label = "Começo da partida", ids = { 9040280079 }, volume = 0.45, gap = 2 }), -- Terminal Punch
	Out = def({ label = "Alguém eliminado", ids = { 9040283831 }, volume = 0.3, gap = 1, cut = 3 }), -- Knocked Out
	VariantDrawn = def({ label = "Variante sorteada", ids = { 9043338036 }, volume = 0.45, gap = 1 }), -- BIG IMPACT HIT 11
} :: { [string]: Def }

-- One tone for the whole city breaking at once would be noise: never more than this many at a time.
SoundData.MaxVoices = 34
SoundData.MaxVoicesPhone = 20

-- Names in the order of the test menu.
SoundData.Order = {} :: { string }
for name in SoundData.List do
	table.insert(SoundData.Order, name)
end
table.sort(SoundData.Order, function(a, b)
	return SoundData.List[a].label < SoundData.List[b].label
end)

return SoundData

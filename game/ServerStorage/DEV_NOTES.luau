--[[
DEV_NOTES — Heroes Unbound (old name: Heróis vs Variantes)
Read this first when a session restarts. Source of truth: git repo (folder game/ mirrors the place).

The up-to-date reference is docs/JOGO.md (copy in the place: ServerStorage.GAME_DOC). This file is the diary:
older rounds below describe things that changed later.

STATUS
  Slice 1 (base, data, match, lobby, HUD, spectate): DONE.
  Slice 2 (city, traffic, pedestrians, destruction, news, minimap, day/night): DONE in edit mode.
  Slice 2 REMAKE (user asked for a serious look): sober palette, no Roblox material textures, hollow
  buildings you can cross, lobby moved off the map, sober HUD, MinPlayers 2. Waiting for "próximo". Runtime behaviour (traffic motion, pedestrians, debris, news) needs the user's
  manual test: Play is forbidden here.
  Lobby train + boarding shot + new UI (lobby/match HUD, Loja/Inventário, Ajustes, result, transition):
  built and checked in edit mode. Slice 3 not started.
  UI redesign (after "design meio slop" and "ficou infantil"): station enamel signs, no
  Builder Sans; Theme + Motion modules; still, whole 3D figures in the shop; copy without shouting
  (no URGENTE/ALERTA, no all-caps labels). 70/70 tests. Critique: docs/critica_16_anos.md.
  Slice 3 part 1 (fight): R6 forced, JJS-style M1 combo / block / dash / abilities, double-tap flight,
  phone controls. Server code smoke-run in edit mode (CombatService.act); 80/80 tests. Feel, flight and
  phone controls still need the user's manual test (Play forbidden here).
  Slice 3 part 2: shift lock (engine icon), run forward / walk sideways, faster flight with Impulso,
  barrel roll, banking, speed lines, air aim help + marker, JJS combo hold (in the air too, flight
  survives hits), moving training dummies, skins as rigs (pieces) in lobby, match and shop. 85/85 tests.
  Slice 3 part 3: void holes fixed (parts > 2048 studs were clamped), cars (pick up / throw), bodies and
  fast fliers break through walls, lobby = the player's own avatar (no flight, warning, no abilities). 89/89.

HARD RULES
  - Never start Play/Run (no play tool, no ui_action test/play/run, no run_luau server/client, no send_input).
  - Verify with get_bytecode, run_luau target "edit", get_tree, screenshot/frame_shot, read_output.
  - Game rules live in pure ModuleScripts (ServerScriptService.Rules) so they are testable in edit mode.

STRUCTURE
  ReplicatedStorage.Shared.Types              shared Luau types
  ReplicatedStorage.Shared.Config.*           HeroData, VariantData, SkinData, MatchConfig, EconomyConfig, AssetIds
  ReplicatedStorage.Shared.Util.*             DataValidator, RateLimiter, Format, Net (remote list), Maid
  ReplicatedStorage.Remotes                   created at boot by Net.setup()
  ReplicatedStorage.MatchState (Folder)       attributes: Phase, PhaseEndsAt (server time), StatusText,
                                              HeroesAlive, VariantsAlive, HeroesTotal, VariantsTotal
  ServerScriptService.Main                    entry: Net -> MatchState/CityState -> DataValidator -> Profile ->
                                              Lobby -> Dummy -> Lighting -> Traffic -> News -> Destruction ->
                                              Rescue -> Match
  City services                               LightingService, TrafficService, NewsService,
                                              DestructionService, RescueService (MatchService.onPhase hooks;
                                              "Cleanup" resets everything between matches)
  ServerScriptService.Rules.*                 pure: TeamDraft, VariantPicker, MatchRules, ProfileSchema, ProfileStore
  ServerScriptService.Services.*              ProfileService, EconomyService, LobbyService, DummyService, MatchService
  ServerStorage.Tests.*                       TestRunner + *Spec (run: clone TestRunner, require, runAll)
  ServerStorage.Assets                        empty (Slice 3: character parts / VFX templates)
  StarterPlayerScripts.ClientMain             entry: Hud -> Spectate -> CityHud -> Night -> Traffic ->
                                              Pedestrian -> Debris -> BuildingFx controllers -> ClientReady
  StarterGui.HUD + StarterGui.Transition      built by builders/hud.luau (1280x720 offsets, UIScale "Fit"
                                              per group); groups LobbyStatus, MatchTop,
                                              NewsBanner, CreditsPanel, Nav (LOJA/INVENTÁRIO/AJUSTES), Character
                                              (name, health, lives, charge, Slot1..4), Controls, LastMatch,
                                              Minimap, Toasts, Banner, Warning, Respawn,
                                              Spectate. Transition = boarding black + "Partida" card.
  ReplicatedStorage.Shared.Ui.Theme           UI tokens: enamel / lip / well / cream / muted / brass ("amber")
                                              / hero / variant; Roboto Condensed; radius 2; lip gradient.
                                              Both UI builders require it (clone), so it restyles everything.
  ReplicatedStorage.Shared.Ui.Motion          tweens with reduced-motion support: to, button (press/hover),
                                              open/close windows, count (number roll). One idle loop only:
                                              the special's key badge while charged.
  StarterGui.Shop + StarterGui.Settings       built by builders/menus.luau: one window for Loja and
                                              Inventário (list / details / skins views, RigView 3D preview,
                                              confirm, toast) and the AJUSTES window (Row_<settingKey>).
  ServerScriptService.Services.ShopService    validated shop (Buy/Equip Hero/Skin/SkinDefault), lobby-only
                                              buying, rate 6 burst / 3 per s. Pure decision: ShopService.check.
  ReplicatedStorage.Shared.Lobby.*            TrainTimeline (pure train/camera/fade timeline, shared by
                                              server and client), RigPreview (placeholder block rig for the
                                              shop preview until Slice 3/4 rigs exist)
  Controllers (client)                        Hud, Shop, Settings, Train (poses the train locally with
                                              BulkMoveTo, plays the boarding shot), Spectate, CityHud, ...
  Workspace.Lobby                             built by builders/lobby.luau: "Estação Central", a closed
                                              train-station hall at (0, 60, 2000), OFF the map. Board
                                              (departures board = telão), Podiums (lineup under the board),
                                              Clock, Spawns (face the board), Scoreboard (platform
                                              indicator), Platform (track, open tunnel mouths at x +-92,
                                              Tunnels to x +-330, EdgeBarrier), ShopEntrance (east wall),
                                              Cafe, Training (west, glazed), EndWalls, Furniture. ~710 parts.
                                              Stages: shell, fixtures, platform, rooms, lighting (set STAGE).
  Workspace.Lobby.Platform.Train              2 voxel cars (CarA west, turned; CarB east), 2764 parts, built by
                                              tools/train_build.py from builders/train/train.json (exported
                                              from ui/mockups/trem/index.html). Body/Roof models, Doors.Leaf1..6
                                              (attrs Dir, Base), Wheels.Wheel1..8 (attr Base). Never collides.
                                              ModelStreamingMode Persistent. The SERVER LEAVES IT AT REST at
                                              the platform: clients take offsets from that pose.
  Workspace.MatchSpawns.Hero/Variant          8 + 8 sidewalk corners (CityBuilder.buildMatchSpawns)
  Workspace.City                              Ground (sea, quay, hills), Streets (roads + centre lines),
                                              Intersections/Row_k (zebras + traffic lights),
                                              Regions/<Region>/Block_i_j (one Model per block)
  Workspace.CityDynamic                       runtime: physics cars, civilians in danger (server)
  ReplicatedStorage.Shared.City.*             CityLayout (grid/regions/routes/ped graph), TrafficRules,
                                              NewsRules (pure), VehicleKit, PedKit (part figures)
  ReplicatedStorage.Shared.Config.CityConfig  every city tunable
  ReplicatedStorage.CityState (Folder)        TimeOfDay, NewsText/NewsKind/NewsRegion/NewsAt,
                                              AlertRegion/AlertUntil, Taken_<vehicleId>
  ServerStorage.DevTools                      CityKit (part kit, hollow buildings) + CityBuilder (edit-mode builder)

PLAYER ATTRIBUTES (server-set)
  Credits, EquippedHero, ProfileLoaded, ProfileTemporary,
  Team ("Hero"/"Variant"/""), InMatch, Alive, Eliminated, Lives, CharacterId, CharacterName, RespawnAt,
  TrainDoor ("A1".."A3" heroes, "B1".."B3" variants; set at Draft, cleared with the match attributes)
  Read by the HUD when present (Slice 3 sets them): Cooldown_Q/E/R (server time ready), Charge (0..1, G),
  RevealAt (server time a still variant is revealed)
MATCHSTATE extra: TrainArriveAt (server time the draw started = train timeline t 0)

REMOTES
  S2C Notify(kind, text)         kinds: Warning, Elimination, Info
  S2C MatchEvent(kind, payload)  kinds: Phase, Draft, Roulette, Entrance, Result, Profile
  C2S Match(action)              "Lobby": leave the result screen before the others
  S2C CityEvent(kind, payload)   kinds: Breaks {from, power, list}, Panic {pos, radius}, Reset {}
  C2S ClientReady()              rate 2 burst / 0.5 per s
  C2S SetSetting(key, value)     validated by ProfileSchema.SETTINGS, rate 10 burst / 5 per s
  C2S ShopAction(action, kind, id)  Sync | Buy Hero/Skin | Equip Hero/Skin/SkinDefault (ShopService)
  S2C ShopState(snapshot, result?)  snapshot {credits, ownedHeroes[], ownedSkins[], equippedHero, equippedSkins}

DECISIONS
  - Players.CharacterAutoLoads = false; MatchService spawns everyone (lobby / podium / match spawn).
  - MinPlayers = 2 (1 v 1). Full match 5 v 5.
  - Odd player counts: everyone plays and the extra player is a hero, since a variant is stronger
    (3 = 1 v 2, 5 = 2 v 3, 7 = 3 v 4, 9 = 4 v 5; MatchRules.teamSizes).
  - Repeat-variant weight 0.35 (MatchConfig.RepeatVariantWeight); persisted as profile.stats.lastWasVariant.
  - Session lock: ProfileStore over DataStore UpdateAsync, LOCK_TTL 300 s, autosave 60 s refreshes it,
    BindToClose saves+releases (25 s cap). Lock owner = JobId or a GUID when JobId is empty.
  - DataStore failure or lock never freed -> temporary profile, warning shown, never saved.
  - A server that loses its lock stops saving that player (switches to temporary) instead of overwriting.
  - Kill credit: last attacker within 10 s = elimination (60), others = assist (30). Combat must call
    MatchService.reportHit(attacker, victim) (Slice 3).
  - Destruction credits: EconomyService.rewardDestruction(player, points), capped 120/match (Slice 2/3 call it).
  - SavePedestrian reward exists in EconomyConfig; Slice 2 pedestrian events call EconomyService.reward(p, "SavePedestrian").
  - USER RULE: never use Roblox material textures (Brick, Concrete, Glass...). Only Plastic / SmoothPlastic,
    Neon only for light sources. Detail via SurfaceType: Smooth walls/glass, Inlet trims, Universal bases,
    Studs floors/roofs/lawns. Muted, serious palette (Kit.Palettes), no pastels.
  - Lighting base: Soft, ClockTime 15.2, hazy Atmosphere (density 0.34, haze 1.6), CC saturation -0.12,
    contrast +0.08, weak Bloom, DepthOfField disabled. Day/sunset/night draw per match: LightingService (CityConfig.Lighting).
  - Lobby screen (telão) is updated by the server (LobbyService) twice per second.
  - Characters are default avatars for now; CharacterBuilder (R6 blocky looks + skins) is Slice 3.
    Humanoid MaxHealth already comes from HeroData / VariantData at spawn.
  - Shop entrance is decorative; the shop opens from the LOJA button (lobby only). Inventário and Ajustes too.
  - Lobby train timeline (TrainTimeline, seconds after TrainArriveAt): arrive 1-8, doors 8.3-9.1, camera
    9-12 (one straight move into the player's door, no "walking" motion), black from 11.2, "PARTIDA" card
    12.6-15.4, teleport 16 (= DraftSeconds 16), doors close 16-16.8, leaves 17-24. Black holds until the
    player is in the city (or 8 s), then fades out in 0.6 s and the Custom camera comes back.
  - Variants are never bought (they come from the draw); their skins are. A hero skin can be viewed before
    the hero is owned but only bought after it (ShopService.check). Skins show as palette swaps on the
    placeholder rig until the real skin rigs exist (Slice 4).
  - Part budget: world <= 35k (test), the train has its own cap of 3k.

CITY (Slice 2)
  - Grid: 11 x 11 blocks of 250 studs (street 28, sidewalk 6, lot 210), city ~2780 studs + sea to the east.
    Block (0,0) is the Prefeitura (city hall, colonnade, lawn). Regions: CityLayout.regionOf. Rebuild a block:
      local B = require(<clone of ServerStorage.DevTools>.CityBuilder); B.buildBlock(i, j)
    Order for a full rebuild: buildGround, buildStreets, buildIntersectionsRow(-6..5) (zebras, lights, street signs), buildBlock(all),
    buildMatchSpawns. One call per run_luau (< ~400 parts each); save_place between batches.
  - Style: parts only (no meshes, no textures). Kit.building(spec) = hollow shell: slab per storey,
    unbreakable piers/corners, per-storey breakable Spandrel (Panel) + Window (Glass), storefront glass on
    street faces. Styles: glass (curtain wall + mullions), masonry, classic. Attributes Hollow, Style, Floors;
    HasInterior when it has a reception desk. Break both facades of a storey and you can cross it
    (CityWorldSpec checks this). Hotels: classic base + setback tower (stacked Kit.building with baseY).
  - Budget: ~34k parts in Workspace (test cap 35k). Residential (Casas) is the biggest region.
  - Tags: Breakable (+ BreakKind Glass|Panel|Prop), StreetProp (whole model), WindowGlass, NightLight,
    TrafficLight, RescueSpot (Attachment), HeroOnlyPrompt, Civilian.
  - Traffic: TrafficRules timelines from the shared server clock, light cycle 28 s (NS green 0-12, EW 14-26).
    Vehicles of one route are spaced whole cycles apart; the client draws only those within 700 studs.
    Server API: TrafficService.nearestVehicle(pos, r), take(id) -> physics Model, release(id),
    knock(pos, r, power). Slice 3 "grab car" uses nearestVehicle + take.
  - Destruction API (Slice 3 abilities call it): DestructionService.impact(pos, radius, power, attacker)
    power >= 10 glass, >= 15 props, >= 35 panels; >= 30 also knocks cars. panic(pos, r) for fights.
  - News: NewsService.report(kind, pos, detail) kinds Destruction|Fight|Danger|Reveal|Rescue; min 12 s apart;
    variant still for 45 s -> Reveal. Slice 3 combat should call report("Fight", pos) on hero-vs-variant hits.
  - TrafficRules.all = the vehicles on their routes + parked(): 560 empty cars at the kerb of lanes no route uses.
    A taken car that had a driver carries DriverAt; PedestrianService.carTaken lets the same person out.
  - StreetPropController covers the plain StreetProp / CargoBox props with PropModel near the camera (PropRules reads them,
    StreetConfig says how far); the plain ones stay for collisions and breaking. TrafficRules.place = both axles on the lane.
  - PedHits (pure) turns a variant's CombatFx events into zones that strike pedestrians; heroes never do.
  - Pedestrians: PedRules (pure) places everybody by the server clock; PedMind (pure, server) thinks for whoever is
    afraid or hurt (hide, peek, broken bones, help); PedestrianService runs it and sends the plans (PedEvent, a buffer);
    hurt()/injury()/onHurt()/heal() are there for the owner's next mechanic; PedestrianController draws the closest ones (90 PC / 36 mobile). Figures: PedKit +
    PedModel (tools/ped_export.js). Civilians in danger are server NPCs on rooftops (RescueService), prompt only for
    heroes, reward SavePedestrian; a variant's attack takes them off (RescueService.strike).
  - Lighting: LightingService draws Day/Sunset/Night at "Match"; NightController lights windows and lamps.

FIGHT (Slice 3)
  ReplicatedStorage.Shared.Combat:
    CombatConfig    every tunable (speeds, M1 rhythm/damage/knock, block, dash, charge, fly, rates, shake)
    CombatRules     pure rules shared by both sides: m1 combo (4 steps, chain window, end lag, server slack),
                    finisher (ground knock / uppercut with jump held / slam in the air), block + guard break,
                    dodge i-frames, shield, counter, charge, speed, dash direction, flight speed, double tap
    AbilityKit      every data ability -> a spec of 6 kinds (dash, area, projectile, pull, shield, status);
                    OVERRIDES keyed by the real ability ids (CombatSpec checks every id exists); slot G = ult
                    (scaled by ULT_SCALE, paid with Charge = 1)
    Poses           which clip each M1 step / dash / ability uses (Clips = data, ClipPlayer = sampler; Round 18; ClipRows = decoder of the short form that tools/clip_pack.mjs writes; WebManClips2 = second half of WebManClips)
    RigAnimator     client pose engine: locomotion (walk, jump/fall, fly), attribute layers (Knocked, Hurt,
                    Block), one-shot actions; writes C0 (Transform does not move parts here). Rigs > 320 studs culled.
    CombatVfx       client effects (Neon cubes, rings, streaks, Highlight flash, camera shake); options from Ajustes.
  ReplicatedStorage.Shared.Character.CharacterBuilder: R6 rig (standard joints, Neck C1 for the 1.25 head),
    costume pieces welded and tagged Costume (cape only on fliers), starter(), isR6().
  ServerScriptService.Services.CharacterService: StarterPlayer.StarterCharacter = R6 body (builders/characters.luau
    saves it in the place), forceR6 rebuilds any non-R6 body, prepare(player, character) on every spawn
    (removes Animate, dresses by team/hero, sets Team/Kind/CharacterId/CanFly/Flying, walk/jump values,
    CombatService.register). DevTouchMovementMode = Scriptable.
  ServerScriptService.Services.CombatService: server authority. Remote "Combat" (C2S) actions
    M1(candidates, jumpHeld, airborne) / Block(on) / Dash(dir) / Ability(slot, aim) / Fly(on), rate-limited;
    "CombatFx" (S2C) Swing / Hit / Ability / Impact / Dash / Knock / Fly. Knock-back is sent to the victim's
    client (it owns its physics); dummies get velocity directly. Hooks (no require cycles): phase, reportHit
    (MatchService), impact (DestructionService), news (NewsService "Fight"). CombatService.act(char, action, ...)
    runs an action without the remote (tests, AI later). Character attributes: Team, Kind, CharacterId, CanFly,
    Flying, Blocking, StunUntil, KnockUntil, Shield*, Fade, Blind; player: Charge, Cooldown_<slot>.
  Client controllers (ClientMain order: ... Spectate, Touch, Flight, Combat, City...):
    TouchController   StarterGui.TouchControls (stick + Pad + HintGroup, scale "TouchFit" = min(Y/390, X/600));
                      setting "Controles de toque" Auto/On/Off; Auto = touch seen or touch without keyboard.
                      Sets player attribute TouchControls; HudController then hides Slots/Controls/Minimap and
                      moves MatchTop/Character/News/Toasts (TOUCH_LAYOUT).
    FlightController  double tap jump (Space, ButtonA or Pular) toggles flight; start impulse that decays,
                      speed builds up while flying straight, Space/Pular up, Shift down, lands near the ground.
    CombatController  input map (M1 click / R2, block F / L2, dash Ctrl / B, Q E R G / X Y R1 L1), local
                      prediction with the same rules, aim assist, poses, hit-stop, effects.
                      Air aim help (CombatConfig.AirAssist): in the air M1 homes on the target picked by
                      CombatRules.airAssistPick (camera cone) and fires the remote on arrival; abilities aim
                      at it; StarterGui.AimMarker (BillboardGui brackets) shows it. Knock payload with
                      `hold` keeps the own body at the point for the stun (air = gravity cancelled).
    MovementController running (WalkSpeed = WalkBase attribute from the server x Speed.runMult when the move
                      points within runCone of the camera's forward) and shift lock (Shift / StarterGui.ShiftLock
                      button with rbxasset://textures/ui/mouseLock_off|on.png; CameraOffset 1.75 right, body
                      follows the camera, mouse LockCenter). EnableMouseLockOption is turned off.
    FlightController  Impulso = dash in the air forward (Fly.impulse 220 peak, own cooldown, server "Impulse"
                      fx = ring); sideways dash = barrel roll; banking from yaw rate; dive faster / climb slower;
                      C goes down (Shift is shift lock); hold / knock (tumble) / override from the fight.
  Combo hold (server): M1 steps 1..3 send hold = attacker + dir * holdDistance (dir 3D in the air); step 4
    while flying = mode "air", thrown along the punch; a flier keeps flying (KnockUntil = tumble time).
  Cars: "Grab" (V / DPadUp / touch "Pegar carro", which shows only near a car): TrafficService.grab
    takes the nearest car (physics or still on its route), CombatService welds it over the head
    (massless, no collision, attribute Carrying -> pose Carry). V again or M1 throws it along the camera
    (air aim target if any): Car.damage + knock to whoever it meets for Car.flySeconds, walls on the way
    break (sweep). A hard hit (knock > 40) drops it. Match only, heroes and variants.
  Walls: CombatService.stepSmash sweeps every thrown body (KnockUntil) and every flier faster than
    Smash.flySpeed with DestructionService.sweep(from, to + vel * lookAhead): glass and panels break; a
    thrown victim takes Smash.slamDamage once. The client makes Breakable parts just ahead non-colliding
    for itself (CombatController.passThrough) so the body goes through instead of bouncing.
  Lobby: CharacterService wears the player's avatar (GetHumanoidDescriptionFromUserId + ApplyDescription
    on the R6 body), CanFly false, no abilities (punches only, for the dummies). A double jump there shows
    HudController.notice("Só dá para voar durante a partida"). Match bodies strip the avatar and wear the
    hero / variant with the equipped skin. catchFalls puts anyone under Y -40 back on a street / lobby spawn.
  Training dummies: anchored root moved by CombatService (moveDummy / stepDummies): held, thrown with
    gravity and drag, back home after Dummy.returnAfter. Their Stand is a sibling part, not jointed.
  (Newer: a skin is a whole rig, or the player's avatar kept in ReplicatedStorage.Avatars: CharacterBuilder.rigOf / keepAvatar.)
  Skins as rigs: SkinData LOOKS gives each skin 2+ CharacterBuilder.PIECES (Cap, Hood, Helmet, Crown,
    Horns, Visor, Goggles, Headband, Headphones, Halo, Scarf, Vest, BigMark, Mantle, Coat, Backpack,
    Bandolier, Chain, Speakers, Tires, Pads, Gauntlets, Shield, Stripes, Plates). ProfileService publishes
    player attributes Skin_<character id>; CharacterService dresses lobby and match bodies with them and
    redresses a lobby body when EquippedHero / Skin_* change. RigPreview (shop) builds the same rig.

RUSTUDIO NOTES
  - Web build on Android through the relay; the tab must stay in the foreground. A reload resets the window
    to an empty Baseplate: reopen /sdcard/Download/HeroesUnbound.rbxl, or re-push from the repo
    (tools/push.py, then builders/lobby.luau, builders/characters.luau, builders/hud.luau, builders/menus.luau,
    builders/adminmenu.luau
    via run_luau).
  - save_place only writes under /sdcard/Download.
  - Screenshots are tiny (viewport 249x163). StarterGui is not drawn in edit screenshots: HUD is previewed by
    projecting a clone on a temporary SurfaceGui panel (SizingMode PixelsPerStud; FixedSize did not draw),
    shot in 4 quadrants and stitched (scratchpad hud/shotN.sh does N x N tiles). ViewportFrames do not
    show in that preview: RigPreview is checked by building the rig in the world with the same camera fit.
  - Model:PivotTo pivots about the PrimaryPart here (WorldPivot is ignored): place parts with final CFrames.
  - Builder Sans turns "1/2" into a fraction glyph; Titillium Web and Sarpanch render badly. Roboto
    Condensed renders well in every weight tried.
  - Train animation is checked in edit mode by posing the cars with TrainTimeline values, then posing back
    to rest (dx 0, doors 0) before saving.
  - The user's phone reports TouchEnabled, no keyboard/mouse, PreferredInput Touch, viewport 432x283; touches
    arrive as MouseButton1 too (TouchController takes both). No PlayerModule: movement on touch is ours.
  - Motor6D.Transform does not move parts in edit mode; C0 does. Edit-mode require caches modules by
    instance, also the ones a fresh test clone requires: after pushing, run the scratch freshen script
    (replace every leaf ModuleScript with a :Clone()) before the tests.
  - Parts are clamped to 2048 studs per side: CityKit.part splits longer ones (the old roads and the
    Baseplate ended at +-1024 and left holes to the void). CityWorldSpec rays the whole map for holes.
  - rbxasset://textures/ui/mouseLock_off.png / mouseLock_on.png / MouseLockedCursor.png render here.
  - Probed OK: Spherecast, GetPartBoundsInBox, LinearVelocity, Highlight, Trail, ChangeState, Humanoid:Move,
    ColorCorrectionEffect, LocalTransparencyModifier.
  - Probed OK: GetServerTimeNow, Random, HttpService GUID/JSON, DataStoreService:GetDataStore (edit),
    MaterialVariant, SurfaceType studs, LightingStyle. JobId is "" in edit.

NEXT STEP
  After the user's manual test of the fight: tune CombatConfig from their notes; grab/throw cars
  (TrafficService.take) for the abilities that ask for it; then Slice 4 (shop, skins as rigs, sound, polish).

--- Round 17: clean lobby body, flight attitude, real holes in buildings --------------------------------
  Lobby body:
    * StarterCharacter is a plain person (CharacterBuilder.plain: round R6 head, shirt, trousers, two eyes; no costume),
      version-stamped (StarterVersion; CharacterService.ensureStarterCharacter rebuilds an older one).
      rig() now has the standard R6 accessory attachments, so the avatar's hats / hair sit right.
    * lobby: strip -> plain -> the player's own avatar (ApplyDescription); the drawn eyes go once it lands
      and finishHead leaves one head mesh and a face.
    * an eliminated player goes back to the lobby with InMatch still set: spawnInLobby marks the body
      Team = "Lobby" and CharacterService.infoFor treats that body as lobby (bug: hero skin after a match).
  Flight (FlightController.orient):
    * flying forward (stick forward share > Fly.cruiseCone, or an Impulso) = lying along the flight:
      yaw and pitch from the velocity (up to Fly.maxPitch), banked into turns;
    * sideways / backwards = upright levitation facing the camera, at most Fly.hoverSpeed, leaning
      Fly.hoverLean into the drift; the attitude is smoothed (Fly.turnSmooth);
    * RigAnimator lies down only when the body points along the velocity, else it levitates.
  Destruction: rewritten in Round 19 (see there).
  Debris pieces use SmoothPlastic only (glass = see-through plastic), no engine materials.

--- Round 18: R6 clips in the game, light and city finish ------------------------------------------------
  Animation (Shared.Combat):
    * Clips = GENERATED by tools/export_clips.mjs from docs/animacoes (the page the user approved): edit the
      page's clips.js, run `node tools/export_clips.mjs`, push. ClipPlayer bakes keys to CFrames (monotone
      cubic, 60 fps), same poses as the page (worst difference 0.004 over 96 poses).
    * RigAnimator: base (ground / fight / jump / fall / hover / cruise / boost) < state < action. A change of
      layer keeps the difference to the pose on screen and fades it out (taken once: slerping between two
      moving poses ~180 degrees apart made arms flip). Never mix two far-apart arm poses by weight.
    * play(model, clip, contact, hold): contact = seconds until the fist lands. M1.contact 0.13: the hit is
      instant on the server, so the wind-up on screen is shorter than on the page.
    * Legs walk under punches; Poses.FULL_BODY clips own the legs. Hips turn towards the movement.
    * Edit checks: RigAnimator.still(rig, clip, frame); step(dt, focus, clock) with a made-up clock.
  Graphics:
    * CityConfig.Lighting.Presets hold every light value (sun, exposure, atmosphere, bloom, clouds).
    * CityKit.glassTone varies each window; NightController lights 36% of them in three tones. Neon
      saturates: keep lit-window colours greyish.
    * CityBuilder.buildStreetWear("NS" / "EW"): tyre tracks, repairs, manholes (276 parts). Run after
      buildStreets. The world is at about 34,990 of its 35,000 parts: remove before adding.

--- Round 19: buildings that burn and fall, new variants -------------------------------------------------
  Variants: 4, each a whole rig made by the user, in ReplicatedStorage.VariantRigs (not in the repo: it
  lives in the place file; SourceName = its old name). Ability kits did not change:
    Tyrant = Calvo (Bald), Butcher = Prisioneiro (prisoner), Comet = Mascarado (Long mask),
    Ember = Invasor (flaxan), Sinister = Sinister (SinisterKit, SinisterClips, PreyController). VariantReserve keeps Eclipse, Warden, Howl, Mirror until they get a rig.
    * CharacterBuilder.wear(body, template) copies colours, head mesh, face, clothes and accessories; the
      body keeps its joints. VariantPicker repeats a variant only when a team is bigger than the list (5v5).
    * The 16 old variant skins left SkinData (they were pieces over the old bodies). Old ids still in a
      profile are ignored.
  Destruction (DestructionService, Shared.City.Carve, CityConfig.Destruction / Building):
    * every part above the ground in a block can break; glass and panels are cut too (no whole panes).
      Path hits cut each part once (clip of the path in the part's box).
    * a building = a child model of a Block with attribute Hollow or 9+ children. Per 12-stud floor it
      knows the wall length still standing: < 78% critical (smoke, 70% fire), < 58% that floor gives way
      and everything above falls; stumps + 16 rubble blocks stay. Floor 1 = the whole building.
    * fire: 50 s, a charred hole every 2.5 s, at most 3 buildings; it can bring the building down.
    * budget: 3 ms of cuts per frame (the rest queues), 90 parts of a fall removed per frame, one
      "Breaks" message per 0.1 s, 2600 loose pieces. Indexed in the background (0.35 s of work in all).
    * CityEvent kinds: Breaks, Fire, FireOut, Collapse, Panic, Reset. News kinds: + Collapse, Fire.
    * measured in edit mode, same path: a sweep 2.1 -> 0.13 ms average; worst frame 7.8 -> 4.8 ms.
  Client: DebrisController moves its pieces itself (no physics; 120 PC / 50 mobile). BuildingFxController
    draws smoke / fire (nearest 12 / 6 points) and drops copies of the falling parts (220 / 80).
    Particle pictures are our own (AssetIds.Particles, VfxKit.dress); flipbook sheets play in Rustudio.

--- Round 20: the two new heroes ------------------------------------------------------------------------
  The 8 old heroes and their 16 skins are gone (git has them). A profile that still names one falls back to
  EconomyConfig.DefaultHero (Flare). Now 2 heroes, both free, each a whole rig made by the user in
  ReplicatedStorage.HeroRigs (not in the repo: it lives in the place file; SourceName = its old name):
    Flare "Fulgor": Q bolts, E beam (hold), R thrust (tap = blast jump, hold = hover), G solar beam (invented
      here: the reference had three powers). Every use heats the eyes; at 1 they overheat: 7 s without laser,
      the first 3.2 s blind. The beam aimed at the ground hovers too.
    Magnet "Ímã": Q pulls a car and throws it, E ball of cars and scrap that grows, R rides a car (again =
      throw it, double jump = step off), G tears up to 2 buildings and drops them. No car near = scrap.
  Server: CombatService runs "channels" (one lasting ability per combatant: openChannel / closeChannel /
    stepAbilities) and gives Services/Abilities/LaserKit + MagnetKit the `kit` table; Projectiles owns the
    shots. Pure rules: Shared.Combat.HeatRules, CombatRules.hoverClimb / blindness. Numbers: AbilityKit
    BASE / OVERRIDES, CombatConfig Heat / Thrust / Metal.
    DestructionService.pickBuildings / uproot / heap. CityEvent kind + Uproot.
    Combat actions + "Release" (slot, aim) and "Aim" (aim; own limiter). CombatFx kinds + Shot, ShotEnd, Blast,
    Overheat, Pose, Metal, Mount, Skyfall, SkyfallHit; Hit has `tick` (one of many: no burst, no shake).
    Character attributes + Channel (Volley, Beam, Solar, Thrust, Hold, Ball, Ride, Skyfall, Blind), AimDir, Heat,
    OverheatUntil, BlindUntil.
  Client: ChannelController (own keys, aim, hover, blindness), HeroFxController (draws everyone's abilities),
    Shared.Vfx.VfxKit (pool, beams, arcs, scorch) / LaserVfx / MagnetVfx, BuildingFxController.uproot,
    FlightController "riding", RigAnimator channel layer + head aim, HUD HeatRow.
  Tests: HeroKitSpec runs every ability on the server with a fake clock and fake remotes
    (CombatService.prepare(events, time)). Client logic was only simulated in edit mode with a stand-in player.

-- Round 21: the test menu -----------------------------------------------------------------------
  Asked instead of slice 4 (postponed). Beta: open to everyone (Rules/AdminRules.OpenToAll, server only).
  With OpenToAll = false only the list there has it (username igzfzlhdushccifxu;
  UserIds is empty, fill it in when known: names can change). DebugService drops everyone else silently.
  Credits, purchases and StartOver from the menu are saved in the real profile: before launch close the menu and
  change STORE_NAME in ProfileService. ShopFree (player attribute, set by the server) makes ShopService charge 0.
  ReplicatedStorage.AdminMenu (builders/adminmenu.luau) is cloned to the screen by DebugController only after
  the server answers. Opens with the "Teste" button or F2. A new character needs builders/adminmenu.luau again.
  MatchService: a participant is a "seat" (Player, or a bot's Folder in ServerStorage.MatchBots). Test match =
    `sandbox`: startTest (alone, no train, no clock), addBot, removeBots, setCharacter, setEndless, stopMatch,
    join, leave, respawn, startNow, markTest. EconomyService is paused and profile stats are skipped while it is on. Touching a real match with
    the menu turns it into a test for everyone (they are told). It ends when the last person leaves.
  BotService: bodies simulated by the server; does for them what a client does for a player (held, thrown,
    lunge, dash, flight with a player's speeds and attitude). Fight mode thinks in Services/Bots/BotBrain (plan: attack,
    shoot, circle, search, wreck, retreat, patrol) with the numbers of Rules/BotRules (Temper = character). A bot only
    knows about an enemy it sees or hears. Bots never use thrust, never drive; walkers follow the streets.
    Destruction hooks get the seat, not the player, so what a bot breaks is its own. BotBrain.base = street height (tests).
  CombatService: Combatant.seat / onKnock, setCheats (immortal, free, strong); resetAll clears cheats.
  Tests: DebugSpec copies the whole Services folder with a stand-in player. Physics and Humanoid.Died do not run
    in edit mode, so how bots move is only on the manual list.

CARS AND DRIVING
  Who: everyone, with the "Drive" action (T, DPadRight, touch TouchDrive). HeroData/VariantData `car`: "drive" (Flare)
    cannot lift, so "Grab" gets in too; anything else lifts with "Grab" (default). AbilityKit.atWheel = what works there.
  Model: tools/car_export.js writes Shared/City/CarModel (from the HTML car). CarVisual builds it in four
    levels (detail ~670 blocks welded in 10 groups, near ~310 in 5 without the inside, mid ~60, far ~15). Which one a
    car gets: CarController.levelAt / swap, from DriveConfig.Look and the settings carDetail (Auto = Medium on a
    phone, High elsewhere) and carDistance (studs, 20-160; its sign is in "Gráficos avançados": GraphicsConfig, GraphicsController). Held and driven cars are always "detail". VehicleKit.build(kind, colour)
    is only an invisible shell (Chassis, Cabin, 4 Wheel); CarController draws the car around every shell in
    Workspace.CityDynamic and lends models to TrafficController. Vans, trucks and
    buses: HeavyController (HeavyModel + BlockVisual; people inside from Riders, a random number per lap of the route).
  Movement: Shared/City/DriveRules (pure) with every number in Config/DriveConfig. The shell is welded to the
    driver's root (DriveWeld; "SeatWeld" is the engine's own name), so the driver's machine simulates it: DriveController sets the root's CFrame and
    velocity each Heartbeat (four rays for the height, probe() for walls), holds the camera, and feeds
    CarController.setOwn and RigAnimator.setSway. player attribute AtWheel = driving here.
  No physical collisions while driven (shell and driver): the engine's push on a touch looked like an impossible
    move and threw the driver out. probe() = four Blockcasts (front, back, sides) from the middle outwards: slide
    along the real surface, step aside when only the bumper's corner touches (cornerOf), push out of overlaps.
    Getting out with the button: a slow car = the animation (DrivePose.exit, 1.25 s, free to walk after .62 s), from
    12 studs/s a leap through the door; a blocked door = the other one. DriveService leaves ExitAt / ExitSide / ExitKind /
    ExitCar on the character, RigAnimator shows the body coming out of the car while the root already stands beside it.
    A driver who is thrown out leaves a line in the server output: "[DriveService] ... out of the car: why, ...".
  Server: DriveService owns getting in and out, the speed it measures itself, impossible movement
    (DriveRules.allow: an allowance of 2.5 s of driving, so bursts of late positions are fine; beyond it the car is
    put back with CarBack, and only the fifth time in a row takes the driver out), a lost weld (made again),
    walls (DestructionService.sweep), other cars (TrafficService.take / loose), people run over, bodywork (Life; own crashes
    stop at DriveConfig.Car.wornTo, only an enemy finishes a car),
    Broken. CombatService calls it through hooks: enterCar, leaveCar, carAbsorb, carKick, stealCar, carDriver.
    At the wheel only Q (bolts) and R (thrust = out through the roof) work (Flare's).
  Phone: the car buttons sit in a row at the top edge (TouchController.carSpots) and answer only to a tap that does not slide (bindTap); one long press
    counts once (Enter.settle on the server, lastDown on the client).
  Poses: DrivePose + DriveFrames (tools/drive_pose_export.js, from the HTML animation); RigAnimator's "drive" layer
    reads the character attributes Driving, DriveAt, DriveSide, DriveSteal (thief at the driver's door: DrivePose.steal;
    the car has DoorOut = "steal" and PedestrianService drags the driver out along DrivePose.pulled).
  Vans, trucks and buses: the same code with DriveConfig.of(kind) and DrivePose.of(kind) (DriveFramesVan/Truck/Bus); character
    attribute CarKind. DriveRules.reach measures to their doors; a bus has one, on the right. HeavyController draws them,
    HeavyVisual says where doors, wheels and steering wheel go.
  Test menu: Carro, Van, Caminhão, Ônibus (Cidade). Tests: DriveSpec.
  Not tested in game: how it feels, network delay in crashes, phone steering.

LIFT (a flying hero's car carries an ally)
  LiftService (server) owns offer, acceptance, the weld (LiftWeld: pilot root -> passenger root, massless, no
    collisions) and every way off; CombatService calls it through liftKey, acceptLift, leaveLift, endLift, and MagnetKit
    tells it when the ride ends. Numbers in Config/LiftConfig, rules in Combat/LiftRules (server and buttons).
  The pilot's machine moves both. LiftController: the passenger's body and camera, the key row (HudController.prompt),
    the state of the two car buttons. FlightController holds the car low and still while someone gets on.
  Poses: LiftPose + LiftFrames (tools/lift_pose_export.js, from carona.js). Both bodies are posed in the space of the
    pilot's root and RigAnimator brings them to their own root, so late positions do not open the grip.
  RideCar = the ride is on a car or taxi (a hand reaches the street); RideClear = height the ride keeps.
  Tests: LiftSpec, and the two "carona sozinho" of DebugSpec. Not tested in game: two real players, delay, feel.
]]

return {}

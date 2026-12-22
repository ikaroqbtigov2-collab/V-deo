--[[
DEV_NOTES — Heróis vs Variantes
Read this first when a session restarts. Source of truth: git repo (folder game/ mirrors the place).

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
                                              Pedestrian -> Debris controllers -> ClientReady
  StarterGui.HUD + StarterGui.Transition      built by builders/hud.luau (1280x720 offsets, UIScale "Fit"
                                              per group); groups LobbyStatus, MatchTop,
                                              NewsBanner, CreditsPanel, Nav (LOJA/INVENTÁRIO/AJUSTES), Character
                                              (name, health, lives, charge, Slot1..4), Controls, LastMatch,
                                              Minimap, Toasts, Banner, Roulette, ResultPanel, Warning, Respawn,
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
  S2C MatchEvent(kind, payload)  kinds: Phase, Draft, Roulette, Result, Profile
  S2C CityEvent(kind, payload)   kinds: Breaks {from, power, list}, Panic {pos, radius}, Reset {}
  C2S ClientReady()              rate 2 burst / 0.5 per s
  C2S SetSetting(key, value)     validated by ProfileSchema.SETTINGS, rate 10 burst / 5 per s
  C2S ShopAction(action, kind, id)  Sync | Buy Hero/Skin | Equip Hero/Skin/SkinDefault (ShopService)
  S2C ShopState(snapshot, result?)  snapshot {credits, ownedHeroes[], ownedSkins[], equippedHero, equippedSkins}

DECISIONS
  - Players.CharacterAutoLoads = false; MatchService spawns everyone (lobby / podium / match spawn).
  - MinPlayers = 2 (1 v 1). Full match 5 v 5.
  - Odd player counts: a random subset of the largest even number plays; the rest watch.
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
  - Pedestrians are client-only (40 PC / 18 mobile). Civilians in danger are server NPCs on rooftops
    (RescueService), prompt only for heroes, reward SavePedestrian.
  - Lighting: LightingService draws Day/Sunset/Night at "Match"; NightController lights windows and lamps.

RUSTUDIO NOTES
  - Web build on Android through the relay; the tab must stay in the foreground. A reload resets the window
    to an empty Baseplate: reopen /sdcard/Download/HeroisVsVariantes.rbxl, or re-push from the repo
    (tools/push.py, then builders/lobby.luau and builders/hud.luau via run_luau).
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
  - Probed OK: GetServerTimeNow, Random, HttpService GUID/JSON, DataStoreService:GetDataStore (edit),
    MaterialVariant, SurfaceType studs, LightingStyle. JobId is "" in edit.

NEXT STEP
  Slice 3: heroes and variants (R6 part characters, abilities Q/E/R/G, combat validation). Abilities hook into
  DestructionService.impact, TrafficService.take (grab/throw cars), NewsService.report("Fight").
]]

return {}

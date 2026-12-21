--[[
DEV_NOTES — Heróis vs Variantes
Read this first when a session restarts. Source of truth: git repo (folder game/ mirrors the place).

STATUS
  Slice 1 (base, data, match, lobby, HUD, spectate): DONE, waiting for "próximo".
  Next: Slice 2 — city ~3000x3000 around the lobby plaza (lobby stays at the origin).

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
  ServerScriptService.Main                    entry: Net -> DataValidator -> Profile -> Lobby -> Dummy -> Match
  ServerScriptService.Rules.*                 pure: TeamDraft, VariantPicker, MatchRules, ProfileSchema, ProfileStore
  ServerScriptService.Services.*              ProfileService, EconomyService, LobbyService, DummyService, MatchService
  ServerStorage.Tests.*                       TestRunner + *Spec (run: clone TestRunner, require, runAll)
  ServerStorage.Assets                        empty (Slice 3: character parts / VFX templates)
  StarterPlayerScripts.ClientMain             entry: HudController -> SpectateController -> ClientReady
  StarterGui.HUD                              built by builders/hud.luau (repo), names bound by controllers
  Workspace.Lobby                             built by builders/lobby.luau (plaza, telão, podiums, placar,
                                              training dummies, shop entrance, spawns)
  Workspace.MatchSpawns.Hero/Variant          PLACEHOLDER ring on the baseplate; Slice 2 replaces with city points

PLAYER ATTRIBUTES (server-set)
  Credits, EquippedHero, ProfileLoaded, ProfileTemporary,
  Team ("Hero"/"Variant"/""), InMatch, Alive, Eliminated, Lives, CharacterId, CharacterName, RespawnAt

REMOTES
  S2C Notify(kind, text)         kinds: Warning, Elimination, Info
  S2C MatchEvent(kind, payload)  kinds: Phase, Draft, Roulette, Result, Profile
  C2S ClientReady()              rate 2 burst / 0.5 per s
  C2S SetSetting(key, value)     validated by ProfileSchema.SETTINGS, rate 10 burst / 5 per s

DECISIONS
  - Players.CharacterAutoLoads = false; MatchService spawns everyone (lobby / podium / match spawn).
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
  - No MaterialVariants in the place: studs via SurfaceType (Universal fills, Studs floors, Weld structure).
  - Lighting base: Soft, PrioritizeLightingQuality, ClockTime 14.5, Atmosphere 0.25, CC +0.08/+0.06, weak Bloom,
    DepthOfField disabled. Day/sunset/night draw per match comes in Slice 2.
  - Lobby screen (telão) is updated by the server (LobbyService) twice per second.
  - Characters are default avatars for now; CharacterBuilder (R6 blocky looks + skins) is Slice 3.
    Humanoid MaxHealth already comes from HeroData / VariantData at spawn.
  - Shop entrance is decorative until Slice 4 adds the shop screen (no dead prompt was added).

RUSTUDIO NOTES
  - Web build on Android through the relay; the tab must stay in the foreground. A reload resets the window
    to an empty Baseplate: reopen /sdcard/Download/HeroisVsVariantes.rbxl, or re-push from the repo
    (tools/push.py, then builders/lobby.luau and builders/hud.luau via run_luau).
  - save_place only writes under /sdcard/Download.
  - Screenshots are tiny (viewport 249x163). StarterGui is not drawn in edit screenshots: HUD is previewed by
    projecting a clone on a temporary SurfaceGui panel.
  - Probed OK: GetServerTimeNow, Random, HttpService GUID/JSON, DataStoreService:GetDataStore (edit),
    MaterialVariant, SurfaceType studs, LightingStyle. JobId is "" in edit.

NEXT STEP
  Slice 2: city blocks around the plaza (ring road at |x|,|z| <= 136 already exists), real MatchSpawns,
  regions + news, traffic by server clock, client pedestrians, light destruction, minimap, day/night draw.
]]

return {}

# Heróis vs Variantes

Roblox game built in Rustudio. The `game/` folder mirrors the place (Rojo-style names):

- `*.server.luau` = Script, `*.client.luau` = LocalScript, `*.luau` = ModuleScript, folders = Folder.
- `builders/lobby.luau` and `builders/hud.luau` build `Workspace.Lobby`, `Workspace.MatchSpawns` and `StarterGui.HUD` (run in edit mode).
- `tools/push.py` sends `game/` into the open Rustudio place over MCP (edit mode only, never Play).
- Tests: `ServerStorage.Tests` (clone `TestRunner`, `require`, `runAll()` in the command bar).
- Decisions and the next step: `game/ServerStorage/DEV_NOTES.luau`.

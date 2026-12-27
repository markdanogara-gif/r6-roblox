# r6-roblox

Scripts for the Siege-style Roblox game, synced into Roblox Studio with [Rojo](https://rojo.space).

## How it works
- Only the scripts listed in `default.project.json` are managed by Rojo. Everything else in the place (maps, parts, models, tools, GUIs) stays in Studio and is never touched (`$ignoreUnknownInstances`).
- Edit a script here, save, and Rojo pushes it into the open Studio place.
- Never edit a managed script inside Studio while Rojo is connected: the file wins on the next sync. Edit the file instead.

## Layout (place: Testing map 1)
| Folder | Studio location |
| --- | --- |
| `src/server` | ServerScriptService |
| `src/client` | StarterPlayer.StarterPlayerScripts |
| `src/shared/Guns` | ReplicatedStorage.Guns |
| `src/starterpack/Breach Charge` | StarterPack."Breach Charge" |

## Adding a new script
1. Create the file (`.server.lua` = Script, `.client.lua` = LocalScript, `.lua` = ModuleScript).
2. Add an entry for it in `default.project.json`.

## For AI assistants
Read `AGENTS.md`. Project knowledge is in `Memory/`, an Obsidian vault that starts at `Memory/Index.md`.

## Daily use
1. Open Testing map 1 in Studio.
2. Double-click `start-rojo.bat` (needs `rojo.exe` in this folder).
3. In Studio: Plugins > Rojo > Connect.

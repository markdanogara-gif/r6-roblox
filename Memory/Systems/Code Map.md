# Code Map

Most files open with a comment that explains them, so read the first lines before the whole file. Don't open `*Mesh*.lua`, `MenuTile*.lua`, `MenuPicture.lua`, `UmbraLamps.lua` or `Guns/Skins/`: they're generated data and huge.

| Folder | Studio location |
|---|---|
| `src/server` | ServerScriptService |
| `src/client` | StarterPlayerScripts |
| `src/shared` | ReplicatedStorage (guns in `Guns`) |
| `src/starterpack` | StarterPack |

| Topic | Files |
|---|---|
| Stances, walls, settings, reinforcing | `MechanicsServer`, `FPControls`, `Destruction` |
| Guns | `GunServer`, `GunClient`, `Guns/Config`, `Attachments`, `Reload`, `ShotFx`, `GunSound` |
| Gadgets, drones, cameras | `GadgetServer`, `GadgetClient`, `GrenadeClient`, `CameraClient`, `Guns/Gadgets` |
| Matches and bots | `MatchServer`, `MatchRules`, `MatchMap`, `MatchBots`, `MatchClient` |
| Lobbies, ranked, career | `LobbyServer`, `RankedServer`, `Matchmaker`, `Travel`, `Career` |
| Clear House | `TestGround`, `TestGroundClient`, `TestMenu` |
| Bodies | `OperatorClient`, `Guns/Operator`, `Hitbox`, `Ragdoll`, `Downed` |
| What can be picked | `Loadouts.lua` |
| Sound cues | `Sfx.lua` |
| Map look and FPS tools | `MapLook`, `Guns/LampSight` |

- Remotes are in `ReplicatedStorage.MechRemotes`.
- A new script needs an entry in `default.project.json`.
- Settings worth tuning sit in named tables: `D.*` in `Destruction`, `Gd.INFO`, `M.CFG`, `M.BOT`, `Modes.SETTINGS`, `POSE` in `GunClient`.

**Luau traps**
- A local declared below a function that uses it is nil there. It broke aiming and firing once. Run a code check before pushing.
- Studio's command bar has a different `_G` from the game's scripts. Use attributes to debug.

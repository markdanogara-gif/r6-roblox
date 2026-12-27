# Controls

Defaults are in `src/shared/Binds.lua`. Everything but WASD can be rebound, so scripts must ask `Binds`, never a key.

| Key | Action | Key | Action |
|---|---|---|---|
| Left / right click | Fire or hold to set up a gadget / aim | C / Ctrl | Crouch / prone |
| R / B / I | Reload / fire mode / inspect | W + tap Shift | Sprint |
| 1, 2, wheel | Primary, secondary | Hold Alt | Slow walk |
| 3 | Placed gadget out, or detonate | Q / E | Lean |
| 4 | Detonate | Space | Vault, or hold to rappel |
| Hold F | Reinforce, barricade, pick up, plant, disable, revive | V | Melee |
| Hold X | First thrown gadget (frags cook) | Z / double tap Z | Ping / danger ping with "!" |
| Middle click | Flashbang or second gadget | 5 / 6 | Cameras and drones / throw a drone |
| L | Side and loadout menu | T | Target markers |
| M | Free cursor | P | Settings |
| Hold Tab | Scoreboard | G | Ability (Codex branch only) |

Rope, drone and camera keys: [[Drones, Cameras and Rappel]].

- In Studio, F7 measures what costs frame time and F8 how evenly things move.
- Roblox can't read mouse side buttons. Map them to F13 or F14 in the mouse's software.
- Settings and binds are saved in the DataStore `PlayerSettings_v1`, in the published game only.

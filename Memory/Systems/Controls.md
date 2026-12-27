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

## Controller

Settings > Controller swaps occupied buttons and resets separately from keyboard binds. The server saves validated `Pad_` attributes with PlayerSettings_v1. Each row stays together when moved.

- RT fires, LT aims, Y swaps, tap X to reload or hold X to interact or place an equipped gadget. Placement follows the Interact remap. A vaults or rappels. Tap B to crouch or hold to go prone.
- Click LS to sprint or RS for melee. While aiming these clicks lean left and right.
- LB uses the equipped gadget. RB uses an operator ability on the operator branch or the second gadget on the two-gadget build.
- D-pad up pings, right throws a drone, down opens observation, left cycles fire mode. Holding up for scoreboard and left for Settings are Roblox adaptations. The 0.32 s hold threshold is an estimate.
- In observation, left and right cycle views, Y scans, A hops, LS boosts and B exits.

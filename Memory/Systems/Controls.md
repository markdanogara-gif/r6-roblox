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
| G | Flashbang or second gadget | 5 / 6 | Cameras and drones / throw a drone |
| L | Side and loadout menu | Tab | Practice target markers |
| M | Free cursor | P | Settings |
| Hold Tab | Match scoreboard | Middle click / RB | Equip or put away primary ability |
| T | Team text, /all for public | Roblox mic toggle | Team voice |

Rope, drone and camera keys: [[Drones, Cameras and Rappel]].

- In Studio, F7 measures what costs frame time and F8 how evenly things move.
- Roblox can't read mouse side buttons. Map them to F13 or F14 in the mouse's software.
- Settings and binds are saved in the DataStore `PlayerSettings_v1`, in live games and in Studio with API access enabled. Pending changes flush on leave and shutdown. General only adjusts FOV (60–90, default 70). Saved testing overrides for movement, lean and gun bob are ignored. Opening Settings freezes movement and blocks building.
- GameHUD starts reinforcement and barricade builds after holding Interact (F or X) for 0.32 s. Native keys are parked on F15. GameHUD rejects left click, RT and Fire, and cancels holds it did not start. Release before starting another panel. GunClient hides the crosshair and restores the stowed tool on completion or cancellation.

## Controller

Both tabs remind players to set Roblox camera sensitivity to 1. Mouse assumes one delta unit per count at 1 (verify physically). At 800 DPI and 10 sensitivity, hipfire took 20 cm/turn, ADS 50 took 22.5 cm at 1x and 55 cm at 2.5x. ADS scales linearly, confirmed at 2.5x ADS 100, assumed for 1x and controller. 1.5x keeps prior FOV scaling.

Full stick Gradual at steady speed took 16.8 s for five turns at 10 and 8.4 s at 20. Vertical uses the game's ±1.39 rad limits and 1.6 s end to end at 10, assumed linear. Gradual squares stick input. GunClient also ramps large turns from 30% to full over 0.35 s (estimates), with immediate release. Linear and observation tools bypass this ramp.

Settings opens on the active device. LB/RB cycle Mouse & Keyboard, Key Remapping, Controller, Controller Remapping and General. D-pad or left stick up/down selects rows and left/right adjusts them. A activates and B goes back.

GunClient applies mouse travel directly with no high-speed bypass. Controller look uses right-stick velocity and frame time. Binds.LookOptions defines separate X/Y, inversion, global or 1x/1.5x/2.5x ADS, pad observation speed, response and right dead zone. Defaults are mouse 6/6 and pad 60/30/20. Old SensX, SensY and AdsSens migrate to mouse only.

Settings > Controller Remapping swaps occupied buttons and resets separately from keyboard binds. The server saves validated `Pad_` attributes with PlayerSettings_v1. Each row stays together when moved.

- RT is locked to fire, LT aims, Y swaps, tap X to reload or hold X to interact or place an equipped gadget. Placement follows the Interact remap. A vaults or rappels. Tap B to crouch or hold to go prone.
- Click LS to sprint or RS for melee. While aiming these clicks lean left and right.
- LB uses the equipped gadget. RB toggles operator equipment. Left click or controller X uses the equipped ability. Drone look sensitivity has independent MouseDrone and PadDrone sliders.
- D-pad up pings, right throws a drone, down opens observation, left cycles fire mode. Holding up for scoreboard and left for Settings are Roblox adaptations. The 0.32 s hold threshold is an estimate.
- In observation, left and right cycle views, Y scans, A hops, LS boosts and B exits.
- `GunSensitivity` (GunClient) turns the view by our sensitivity after Roblox's camera has turned by its own, quicker one. The eye has to be placed again round `cam.Focus`, or it slides sideways in fast turns and the room seems to move.

## Owner's cheats

- F2 wallhack (enemies outlined through walls), F3 soft aim (a gentle pull onto an enemy in plain sight while aiming or firing). `DevTools` on both sides. Only for the game's owner (`game.CreatorId`), only in ranked and Custom Games, and in Studio for testing. Off at every join. Its strength (7 degree cone, 7 per second) is a guess. Mark asked for it on 31 December.

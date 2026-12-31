# Movement and Bodies

Scripts: `FPControls`, `MechanicsServer`, `Guns/BodyMotion.lua`, `Operator.lua`, `Hitbox.lua`, `Ragdoll.lua`, `VaultMotion.lua`, `Downed.lua`, `DownedClient`, `Melee.lua`.

**Eye heights** (studs): standing 4.7, crouched 2.65, prone 1.25. Other players are drawn 5.5 studs tall and bulky, with heads about 0.2 above a standing eye.

> These numbers and what depends on them sit in `FPControls`, `MechanicsServer`, `Operator`, `DownedClient`, `BodyMotion` and `Hitbox`. The bomb (`MatchProps`, `BombClient`), window sills and Umbra's furniture follow them. Change them together, or hits and heads stop lining up.

**Speeds** over 15 m (48.75 studs), walking / sprinting before modifiers. Mark supplied these timings. Loadouts.SpeedTiers converts them to studs per second. Slow walk, crouch and prone use 0.5, 0.55 and 0.25 of tier walk speed.
- 1 speed takes 5.5 / 3.6 seconds (walk time assumed).
- 2 speed takes 5 / 3.3 seconds.
- 3 speed takes 4.5 / 3 seconds.

**Sprint and walk feel** (`Guns/Gait.lua`, used by `FPControls`, `GunClient` and `SfxClient`)
- Measured in Siege footage: a step every 0.34 s, the gun swings once in 0.68 to 0.70 s, sight from about 11% to 51% of the screen's width, about 0.35 to 0.4 s to raise and lower, no visible view bob, footfalls at the ends of the swing.
- Estimates: how fast you speed up and stop, walking stride, pistol sprint pose, gun weight.

**Stances and lean**
- Crouch-walk should feel like smooth, slower walking, with no view bobbing.
- Prone takes about 0.6 s down and 0.7 s up. Estimates.
- You can lean while prone, and going prone keeps your lean (Mark). Sprinting still cancels it.
- Vaulting drops up to 12 studs on the far side (`MAX_DROP`), so one floor: over a landing's railing or out of an upstairs window.
- Lean rolls the view 7 degrees in about 0.22 s, measured from Mark's clip, and the gun 11 more (`VIEW_ROLL`, `GUN_ROLL`).

**Vault:** any ledge 0.8 to 4.2 studs high with 2.8 of clearance, including blasted holes and windows. A broken window must be vaulted, not walked through.

**Melee:** a knife for people, timed from Mark's clip. The gun turns sideways for walls. That timing is our own.

**Downed and revive** (bomb matches): 20 health, immune to further combat damage while downed, no blood trail or impact spray, 30 s bleed out, half speed while holding the wound, 5 s to revive. Timings are estimates.

**Deaths:** jointed ragdolls that drop their gun, block nobody and vanish after 5 s.

**What others hear of you** (`SfxClient`, cues `Step*`, `Gear*`, `Heard*` in `Sfx`)
- Every other player and bot gets one boot sound per step, plus clothing when they turn 40 degrees on the spot, lean, crouch or go prone. It replaces Roblox's step loop for everyone but you.
- Aiming in and out and reloading are told to the others by the player's own game (`Sfx.Tell` in `GunClient`). Bots don't aim, so they make no aiming sound.
- Reach in studs: sprint 120, walk 90, slow or crouched walk 50, crawl 42, turning 48, aiming 52, crouching 58, going prone 68. All estimates.
- `Sfx.Walls` counts walls and floors in the way (up to 3). Each takes 24% of the loudness and some treble, for every placed cue, gadgets included. Guns have their own in `GunSound`.
- Your own steps play at about 60% of what they were, so you hear others over yourself.
- Sounds are from Roblox's library, picked by their description without being heard. None is tagged as a zip (Mark hates those).

**Traps**
- `HipHeight` must stay at 0.6 or more, or the body bounces and the camera shakes.
- A character needs a solid part low enough to find the floor, or it can sink in. Offline tests don't show this.
- Roblox moves bodies in 240 Hz physics steps, so a view fixed to the body jitters even at a steady 60 FPS. The view is smoothed in pull request 57. See [[Performance]].
- Roblox's camera keeps the look direction a script leaves on it, so small sways added every frame build up.
- Raising your own eye and everyone's body together only makes doorways feel low. Others look bigger only when they grow relative to your eye.
- Roblox ignores the normal sensitivity setting, so the game rescales the camera's turn itself.

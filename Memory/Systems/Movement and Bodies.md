# Movement and Bodies

Scripts: `FPControls`, `MechanicsServer`, `Guns/BodyMotion.lua`, `Operator.lua`, `Hitbox.lua`, `Ragdoll.lua`, `VaultMotion.lua`, `Downed.lua`, `DownedClient`, `Melee.lua`.

**Eye heights** (studs): standing 4.7, crouched 2.65, prone 1.25. Other players are drawn 5.5 studs tall and bulky, with heads about 0.2 above a standing eye.

> These numbers and what depends on them sit in `FPControls`, `MechanicsServer`, `Operator`, `DownedClient`, `BodyMotion` and `Hitbox`. The bomb (`MatchProps`, `BombClient`), window sills and Umbra's furniture follow them. Change them together, or hits and heads stop lining up.

**Speeds** over 15 m (48.75 studs), walking / sprinting before modifiers. Mark supplied these timings. Loadouts.SpeedTiers converts them to studs per second. Slow walk, crouch and prone use 0.5, 0.55 and 0.25 of tier walk speed.
- 1 speed takes 5.5 / 3.6 seconds (walk time assumed).
- 2 speed takes 5 / 3.3 seconds.
- 3 speed takes 4.5 / 3 seconds.

**Stances and lean**
- Crouch-walk should feel like smooth, slower walking, with no view bobbing.
- Prone takes about 0.6 s down and 0.7 s up. Estimates.
- Lean rolls the view 7 degrees in about 0.22 s, measured from Mark's clip, and the gun 11 more (`VIEW_ROLL`, `GUN_ROLL`).

**Vault:** any ledge 0.8 to 4.2 studs high with 2.8 of clearance, including blasted holes and windows. A broken window must be vaulted, not walked through.

**Melee:** a knife for people, timed from Mark's clip. The gun turns sideways for walls. That timing is our own.

**Downed and revive** (bomb matches): 20 health, immune to further combat damage while downed, no blood trail or impact spray, 30 s bleed out, half speed while holding the wound, 5 s to revive. Timings are estimates.

**Deaths:** jointed ragdolls that drop their gun, block nobody and vanish after 5 s.

**Traps**
- `HipHeight` must stay at 0.6 or more, or the body bounces and the camera shakes.
- A character needs a solid part low enough to find the floor, or it can sink in. Offline tests don't show this.
- Roblox moves bodies in 240 Hz physics steps, so a view fixed to the body jitters even at a steady 60 FPS. The view is smoothed in pull request 57. See [[Performance]].
- Roblox's camera keeps the look direction a script leaves on it, so small sways added every frame build up.
- Raising your own eye and everyone's body together only makes doorways feel low. Others look bigger only when they grow relative to your eye.
- Roblox ignores the normal sensitivity setting, so the game rescales the camera's turn itself.

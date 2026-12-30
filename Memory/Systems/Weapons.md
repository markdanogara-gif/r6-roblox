# Weapons

Data: `src/shared/Guns/Config.lua` (one entry per gun). Attachments: `Guns/Attachments.lua`. Shots are checked by `GunServer`, drawn by `GunClient`.

| Gun (id) | Type | Damage | Magazine |
|---|---|---|---|
| Ridgeback | Rifle | 40 | 30 |
| M4 | Rifle | 44 | 30 |
| R4-C (`R4C`) | Rifle | 39 | 25 |
| AK-12 (`AK12`) | Rifle | 45 | 30 |
| F2 | Rifle | 37 | 25 |
| M590A1 | Pump shotgun | 48 for each of 8 pellets | 6 |
| TCSG12 | Slug shotgun, semi | 50 | 10 |
| SMG 11 (`Hornet`) | Secondary | 27 | 16 |
| Warden P9 (`Warden`) | Pistol secondary | 45 | 15 |

These are `main`'s numbers. The Codex branch adds MP7, MP5 and 9x19VSN and splits guns by side. See [[Operators]].

**Rules**
- Headshots kill. Melee kills in one hit.
- Extended barrels add damage and recoil. Angled and horizontal grips give up recoil control for their benefits.
- Grips go on the F2, M4, R4-C, AK-12, TCSG12 and SMG 11, not on the M590A1 or P9 (from golemsix.com's Siege data).
- The holo sight is black by default.
- Pulling the trigger while sprinting ends the sprint, raises the gun, then fires.
- The SMG 11's recoil was traced from Mark's spray pictures.
- M590A1 spread: 4.8 degrees from the hip, 2.9 aiming. Full damage to 5 m, 75% to 10 m, 45% from 13 m.

**F2 trial.** Uncontrolled recoil turns the gun round until it shoots you in the head. It's on that gun only. The comment under `F2` in the config says how to undo it. The Codex branch replaces the random kick with a deterministic one that good recoil control beats.

**Estimates:** the Ridgeback and SMG 11 damage numbers (our defaults, never confirmed by Mark), cone angles, the size of attachment trade-offs, and most animation timings. No Siege figures are published.

**Traps**
- Sound files that start with silence make shots feel late. `FireStart` and `SoundStart` skip it. Measure new sounds.
- A shiny finish that nothing on screen uses turns white for good in Studio. `Skin.lua` keeps a speck of each in view, and only the last three guns stay polished, to save memory.
- Reinforcing with a gun out grew a second pair of arms, so the gun is put away first.
- Practice targets are R6 humanoids with HipHeight 0, so a figure drawn on them needs 2 studs added. Bots carry the tag `MatchBot` and live in the round's folder.
- A model's children can reach the client after `ChildAdded` fires, so a Humanoid check there can miss targets.

Modelling references: [[Models]].

Patch can pick the P90. Estimated tuning 22 damage, 970 RPM, 50/150. Top feed in Reload.lua. Run Blender with defender_smgs.py -- --p90 REPO_ROOT for models/P90.blend and Skins/P90_Mesh1.lua.

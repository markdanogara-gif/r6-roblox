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
| ITA 12 (`ITA12`) | Short pump shotgun, secondary, Kiln only | 42 for each of 8 pellets (estimate) | 5 |
| SMG 11 (`Hornet`) | Secondary | 27 | 16 |
| Warden P9 (`Warden`) | Pistol secondary | 45 | 15 |

These are `main`'s numbers. The Codex branch adds MP7, MP5 and 9x19VSN and splits guns by side. See [[Operators]].

**Nine guns added 31 December:** L85, AUG, G36C, C416, SR25, M249, UMP, EVO, Vector. Numbers follow published Siege tables; the recoil shapes are our reading of descriptions.
- Models: `tools/models/arsenal.py` (`python3 arsenal.py NAME -v`, needs pip's bpy; `-d` = quick draft), rebuilt that evening after Siege's own inspection screens. They replace the blocky ones of `tools/blender/arsenal.py`. Run two at once only with a different `MODEL_WORK` folder each, or their lettering gets mixed up.
- The Vector is Siege's older body with the triangle stock and long magazine, not the real-life Gen II (Mark). Sights, barrels and grips are attachments, so the L85's and Vector's flip-up sights are left out.
- Bolt, trigger, charging handle and magazine move (`Moves` in `Models.lua`); hand and rail places there were measured off the meshes.

**Gunshots** are real recordings from Roblox's Pro Sound Effects library, used by id with nothing to import (`G.TAKES` in `GunSound.lua`): three takes a gun, never the same twice running, with tone and level fitted to each gun in Siege footage. Exact recordings: M4 and AUG. The others borrow the nearest gun with the same round (the library has none for the L85, G36C, 416, SR-25, M249, UMP, Vector or EVO). R4-C, MP5 and VSN levels are estimates. Generated shots are no longer used: Mark asked for real ones.

**Rules**
- Headshots kill. Melee kills in one hit.
- Extended barrels add damage and recoil. Angled and horizontal grips give up recoil control for their benefits.
- Grips go on the F2, M4, R4-C, AK-12, TCSG12 and SMG 11, not on the M590A1 or P9 (from golemsix.com's Siege data).
- The holo sight is black by default.
- The 1.5x sits .54 studs from the eye, so the view through it is about 36% of the screen's height, measured from Mark's Siege picture of 31 December. Its body widens forward so there's no tunnel.
- Up against a wall the gun stays level and only draws straight back a little (`Near.Back`). Mark rejected tipping the barrel up on 31 December. `Near.Shrink` is what keeps it out of the wall.
- Pulling the trigger while sprinting ends the sprint, raises the gun, then fires.
- The SMG 11's recoil was traced from Mark's spray pictures.
- M590A1 spread: 4.8 degrees from the hip, 2.9 aiming. Full damage to 5 m, 75% to 10 m, 45% from 13 m.

**F2 trial.** Uncontrolled recoil turns the gun round until it shoots you in the head. It's on that gun only. The comment under `F2` in the config says how to undo it. The Codex branch replaces the random kick with a deterministic one that good recoil control beats.

**Skins and charms** (31 December): `Attachments.lua` `A.Looks` = weapon skin, attachment skin, charm. They travel in the same `Att_` string as the attachments (seven fields), are checked by the server, free for everybody. Loadouts, skins and charms save per player (DataStore `Loadouts1`, `TestGround`; `Travel.send` waits for the write). Painted finishes are `"<gun>@<skin>"` in `Skin.lua` (`S.Paints`: Dune, Moss, Frost, Ember, Eclipse, Signal). Parts that sit with iron sights must be named `Cut_Irons_*`.

**Estimates:** every ITA 12 number, the Ridgeback and SMG 11 damage numbers (our defaults, never confirmed by Mark), cone angles, the size of attachment trade-offs, and most animation timings. No Siege figures are published.

**Traps**
- Sound files that start with silence make shots feel late. `FireStart` and `SoundStart` skip it. Measure new sounds.
- A shiny finish that nothing on screen uses turns white for good in Studio. `Skin.lua` keeps a speck of each in view, and only the last three guns stay polished, to save memory.
- Reinforcing with a gun out grew a second pair of arms, so the gun is put away first.
- Practice targets are R6 humanoids with HipHeight 0, so a figure drawn on them needs 2 studs added. Bots carry the tag `MatchBot` and live in the round's folder.
- A model's children can reach the client after `ChildAdded` fires, so a Humanoid check there can miss targets.

Modelling references: [[Models]].

Relay and nobody else has the P90. Estimated tuning 22 damage, 970 RPM, 50/150. Top feed in Reload.lua. Run Blender with defender_smgs.py -- --p90 REPO_ROOT for models/P90.blend and Skins/P90_Mesh1.lua.

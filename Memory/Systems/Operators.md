# Operators

Seventeen, since 31 December: nine Mark asked for by name (they then asked for the most popular Siege roles too, so eight originals were added), plus a Recruit on each side. Forge, Vega, Hush, Trace, Null, Vapor, Patch, Bastion and Rookery are gone from the roster (some of their code is still in GadgetServer and CameraClient, unused). Tuning values are estimates. The list is `Loadouts.lua`.

| Attacker | Mark calls them | Speed | Guns | Gadget, one of | Ability |
|---|---|---|---|---|---|
| Recruit | Recruit | 2 | M4, R4-C, AK-12, F2 | Any two | None: two gadgets |
| Titch | Twitch | 2 | F2 | Smoke, Claymore | Two laser drones. Left click or controller X deploys after equipping. Each starts with two shots and restores one every three seconds. |
| Flare | Blitz | 2 | M4 | Breach charge, Smoke | Flash and temporary frontal shield |
| Kiln | Thermite | 2 | AK-12; pistol or ITA 12 | Flashbang, Claymore | Three remote exothermic charges on solid anchored surfaces. Steel cuts on reinforcement, square blasts on soft surfaces. |
| Kestrel | Ash | 3 | R4-C | Breach charge, Claymore | Ranged soft breach |
| Crag | Sledge | 1 | M590A1 | Frag, Flashbang | Breaching hammer |
| Ferrous | - | see `Loadouts.lua` | L85, M590A1 | | Null Lance: kills electronics behind a wall, 3 uses |
| Morrow | - | | AUG, SR-25 | | Fog Lane: a line of smoke, 2 uses |
| Tern | - | | G36C, R4-C | | Echo Tap: marks moving defenders through walls, 5 uses |
| Quarry | - | | M249, AK-12 | | Seam Charge: three blasts through a soft wall, 3 uses |

| Defender | Mark calls them | Speed | Guns | Ability |
|---|---|---|---|---|
| Recruit | Recruit | 2 | 9x19VSN, TCSG12, Ridgeback | None: two gadgets |
| Fume | Smoke | 2 | M590A1, SMG 11 | Remote gas canister |
| Static | Mute | 1 | MP5 or M590A1, SMG 11 | Jam drones and charges |
| Relay | Doc | 1 | P90 or MP5 | Ranged healing and revive, self-heal without target |
| Dynamo | Bandit | 3 | MP7 | Electrify reinforcement |
| Wren | - | | UMP, MP5 | Listening Post, 2 |
| Bracken | - | | EVO, M590A1 | Bell Snare: slows, 3 |
| Cobalt | - | | Vector, MP7 | Daze Puck, 3 |
| Holt | - | | C416, TCSG12 | Spare Plates for the team, 1 |

- Attackers' guns and gadgets are Mark's own list of 31 December (`primary`, `secondary`, `gadgets` in `Loadouts.lua`; the server checks them in `L.Check`). Static's M590A1 comes from Mark calling it "mute and smokes shotgun". Defenders' gadgets are still open to all of them.
- The SMG 11 belongs to Fume and Static only. Kiln picks the Warden pistol or the ITA 12. Everybody else has the Warden.
- Emblems: original, drawn by `tools/icons/operator_icons.py` into `src/shared/OperatorIcons.lua` (`I.Put`). The picker is a wall of emblems, seven across, laid out like Mark's picture.
- Middle click or RB toggles held ability equipment. Left click or X activates it, including remote detonation. Crag can kill enemies in melee reach and clear a barricade in one strike. A Recruit's second gadget is on RB.
- Armour is 4 minus speed. Health 100, 110 or 125, walk and sprint timings in [[Movement and Bodies]].
- F2: deterministic kick. Loss of control follows uncorrected pitch, the support hand slips off, and it fires on the last beat. Letting go cancels it.
- Models: `tools/blender/defender_smgs.py`, `tools/blender/umbra_optics.py` (repo root as the last argument), meshes in `Skins/MP5_`, `MP7_`, `VSN_Mesh1` `P90_Mesh1` and `Attach_Mesh5/6`. The ITA 12 is `tools/blender/ita12.py` and `Skins/ITA12_Mesh1`. Bodies are shared per side (`tools/models/operators.py`). Each operator's head, vest and gear is `tools/models/kits.py [ids]` -> `Skins/Kit<Id>_*`, put on by `FieldGear.build` and `Operator.Kit`; uniforms are `S.Suits` in `Skin.lua`.

**Still to check with real teammates:** balance, gas damage, cooldowns, defender SMG reloads and first-person F2 framing.

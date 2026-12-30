# Operators

**`main` has one Recruit per side**, speed 2 and armour 2.

Local `codex/controller-studio` has 18 operators. New gadget tuning is estimated.

**The branch `codex/umbra-operators` has ten**, not merged, no pull request. Tuning values are Codex's own choices. Mark asked for five original operators a side with a unique ability and speed and armour from 1 to 3.

| Attacker | Speed | Gun | Ability |
|---|---|---|---|
| Forge | 2 | M4 | Cutter: opens reinforced walls or hatches up close |
| Titch | 2 | F2 | Two laser drones on the Studio branch. Left click or controller X deploys after equipping. Each laser drone starts with two shots and restores one every three seconds. |
| Vega | 3 | R4-C | Pulse: disables electronics round your aim point |
| Hush | 3 | AK-12 | Screen: smoke at your aim point |
| Trace | 1 | M4 | Motion sweep: marks moving enemies within 65 studs |
| Flare | 2 | M4 | Flash and temporary frontal shield |
| Kiln | 2 | AK12 | Three remote exothermic charges on solid anchored surfaces. Steel cuts on reinforcement, square blasts on soft surfaces. |
| Kestrel | 3 | R4C | Ranged soft breach |
| Crag | 1 | F2 | Breaching hammer |

| Defender | Speed | Gun | Ability |
|---|---|---|---|
| Null | 2 | 9x19VSN | Jammer: short-range drone jammer |
| Vapor | 2 | M590A1 | Gas: blocks a route for 8 s |
| Patch | 1 | MP5, P90 or Ridgeback | Trauma kit: heals 40 |
| Bastion | 1 | TCSG12 | Plates: 20 extra health for nearby teammates, once |
| Rookery | 3 | MP7 | Trip sensor: marks passing attackers |
| Static | 1 | MP5 | Jam drones and charges |
| Fume | 2 | M590A1 | Remote gas canister |
| Dynamo | 3 | MP7 | Electrify reinforcement |
| Relay | 1 | P90 | Ranged healing and revive, self-heal without target |

**On that branch**
- Middle click or RB toggles held equipment. Left click or X activates it, including remote detonation. Crag can kill enemies in melee reach and clear a barricade in one strike. Gadget 1 is the ability and gadget 2 is the only one you choose. Primaries are locked (Patch has two).
- Armour is 4 minus speed. Health 100, 110 or 125, walk and sprint timings in [[Movement and Bodies]].
- Attackers have the SMG 11 as secondary, defenders the Warden. Bots use side guns.
- The attackers' SMG 11 takes both magnified sights, 1.5x and 2.5x. The ACOG lost its horizontal lines and keeps two red range marks.
- F2: deterministic kick. Loss of control follows uncorrected pitch, the support hand slips off, and it fires on the last beat. Letting go cancels it.
- Models: `tools/blender/defender_smgs.py`, `tools/blender/umbra_optics.py` (repo root as the last argument), meshes in `Skins/MP5_`, `MP7_`, `VSN_Mesh1` `P90_Mesh1` and `Attach_Mesh5/6`. Operator bodies are shared per side. FieldGear adds individual kit to the eight additions.

**Checked by Codex:** all ten spawns, invalid weapon picks, F2 control and release, both roster screens, a bot match, all 188 scripts against Studio's Edit session, and meshes, kits and scopes in Edit.

**Merging it:** the only conflict with this vault is in the archived handoff. Keep the archive's version, since the branch's lines are already saved in [[Archive Guide|the archive]]. Then update this note, [[Weapons]], [[Gadgets]] and [[Controls]].

**Still to check:** defender SMG reloads, ADS and tuning, the sight picture and gadget cards in a fresh Play session. With real teammates: balance, gas damage, motion marks, cooldowns and first-person F2 framing.

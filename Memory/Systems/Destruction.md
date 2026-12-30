# Destruction

Server: `src/server/Destruction.lua`. Looks: `WallClient`, `HoleClient`, `Guns/WallArt.lua`, `HoleArt.lua`. Reinforcements: `Guns/Plate.lua`, `ReinforceClient`.

**The look** (`docs/references/wall-damage-reference.jpg`, `bullet-holes-dec24-ref.jpg`)
- Ragged holes with a thin white torn edge, a streaky soot halo, broken lath and studs, rubble on the floor. Never perfect circles, never visible columns.
- Punch holes stay clear, with few splinters in the way.
- Bullet holes appear as you shoot. They're drawn on the client.

**How it works**
- A soft wall is plaster until first hit, then plaster skins, lath, studs and a hollow. Holes are cut as one jagged outline.
- About 12 bullets within 0.55 studs open a hole. Fewer only leave marks.
- Floors open onto steel bars. Shotguns can open hatches.
- Reinforcement takes 4.5 s after the 0.32 s input threshold and works from crouch. The team shares 10 a round. Damaged soft walls can be reinforced if at least half is intact.
- MechanicsServer splits double soft walls (over 10 studs wide) on the runtime copy before D.Prepare. Each half has its own prompt, damage and plate. D.PanelLocked awards points and spends stock only after attachment.
- Plate.WallTarget checks the aimed face and body direction. Reach of 4 studs from the face and a 35° cone from perpendicular are estimates. Hatches keep their separate above-only rule.

| Setting | Name | Now |
|---|---|---|
| Soot | `D.SOOT` | Front 0.8, back 0.4, reach 0.95 |
| Rubble | `D.RUBBLE` | 16 shards, 9 boards, 20 s |
| Bullets to open a wall | `D.SOFT` | 12 |
| Punch hole | `MELEE_HOLE` | 0.16 |
| Breach hole | `D.Blast(pos, 3.6, ...)` in `MechanicsServer` | 3.6 |

**Traps**
- Never put an extra part inside the plate model. It breaks the pose and the reinforcement vanishes.
- Anything solid also eats raycasts. A hidden blocker once made barricades unbreakable.
- Umbra's breakable walls take their colours from the `PlasterColor`, `BoardColor` and `CeilingColor` attributes set by `build_game.py`, not from its paint script.
- Each explosion costs more than the old walls did, so limits on pieces, soot and debris matter.

BreakableProps creates hitboxes per map reset for pots, artwork and small decor. Destruction.Damage handles bullets and melee. PropEffects renders pot cracks, ceramic wedges, soil, falling foliage, cracked artwork and flying pages. Umbra has 163 breakables plus 31 shelf proxies that keep emitting pages on repeated hits. Isolated tests passed melee and bullet resets. Melee uses the same 12-point fist outline on walls and floors.

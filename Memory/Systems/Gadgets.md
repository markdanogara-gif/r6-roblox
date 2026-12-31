# Gadgets

Numbers and models: `Guns/Gadgets.lua` (`Gd.INFO`), `Guns/Grenade.lua`, `Guns/BreachCharge.lua`. Server: `GadgetServer`. Hands: `GadgetClient`, `GrenadeClient`. Pickable lists: `Loadouts.lua`. New gadgets also go into the loadout menus.

| Attackers | Defenders |
|---|---|
| Breach charge: 3, 3.6 stud blast | Shield: 1, bulletproof, explosives destroy it |
| Frag: cookable, 3.5 s fuse | Nitro cell: 1, sticks, key 4 sets it off |
| Flashbang: not cookable | Impact grenade: 2, hole radius 2.9 |
| Smoke: 12 s, 7.4 studs tall | Barbed wire: 2, halves speed, two hits clear it, its owner can pick it up (F) |
| Hard breach: 2 s to place, blows 4 s later, 4.1 stud square with rounded corners | Proximity alarm: 2, beeps within 3 m of an attacker |
| Claymore: goes off on crossing its lasers | Bulletproof camera: 1, sees through smoke |
| EMP: switches off defender electronics for 9 s, through walls | |

- You pick 2 kinds on `main` (1 plus an ability on the Codex branch, see [[Operators]]). Uncounted ones come in twos per round.
- Aim impact grenades at chest height for a vaultable hole.
- The smoke cloud is round and slightly taller than a doorway.
- The hard breach also sits on top of reinforcements, and breach charges work on the back of reinforced walls.
- Breach charge look: folded pad that opens in five stages, from `docs/references/breach-charge-reference.jpg`.

**Frag damage:** 142, 120 or 105 by armour 1 to 3 within 3 m, falling to 0 at 6 m. Cover blocks it. Explosives never leave anyone downed.

**Flashbang:** goes off 2 s after first touch, or 3 s in the air. Fully blind to 11 m when facing it, partial to 15 m, always blind within 3 m. Muffled hearing within 8 m.

**Warnings:** an arrow for live throwables within 5 m, red for a frag within 2 m. Grenades roll under the gap in door barricades.

**Traps**
- Placing gadgets once turned the arms white. Pull request 43 fixed it (see the finish trap in [[Weapons]]).
- White or light grey smoke blows out to pure white. Use a grey of about 95 to 115.
- A hold prompt that leaves the screen ends its own hold, so place it after the camera has moved.
- The preview arc and the real throw share one simulation in `Grenade.lua`. Keep it that way.

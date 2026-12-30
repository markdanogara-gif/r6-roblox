# Bomb Mode

Rules and numbers: `src/server/MatchRules.lua` (`M.CFG`, `M.BOT`). Match: `MatchServer`. Client: `MatchClient`, `DefuserClient`, `BombClient`. Bots: `MatchBots.lua`.

**Round:** 20 s loadout, 45 s preparation, 3 min action. Plant and disable take 7 s each. A planted defuser lasts 45 s. One life per round. Hosts can change these, see [[Modes and Ranked]].

- Defenders share 10 reinforcements. The map resets each round.
- Friendly fire is on, except in preparation. Every damage source must ask `Fair.lua`.
- Defenders vote for a site, attackers choose a spawn. Ready shows a team lineup. Once all are ready, allow two seconds within the remaining pick clock. Edit Loadout cancels Ready.
- Enemy eliminations in matches request the killer's camera, FOV and weapon samples through HUDServer. MatchClient replays three seconds before and two after, then spectates teammates. Actor poses come from local history, bot views are estimated and destruction stays live. Respawn and a new pick clear replay state.
- The defuser drops if its carrier dies, and teammates can pick it up. Bots trip gadgets, can't see through smoke, and plant and disable.
- Yellow diamonds stay solid for defenders. Attacker players and drones discover each bomb by line of sight. Discovered diamonds go hollow while the case is dropped. The discovery range of 65 studs and view angle are estimates.
- Planted case shows PROTECT to attackers and DESTROY after defenders locate it. Hold Interact nearby to drive the primary's stock down into it, about one blow every 1.15 s (an estimate) across the disable time, the last landing as it ends. The lid folds back and the screen fails a bit more with each. `Kit.Smash` in `DefuserKit`, sounds `DefuserHit/Crack/Spark/Break`.
- Starting to plant, destroy or revive straightens you out of a lean, and you can't lean until it's over.
- Prep drones start on the ground 20 studs short of the building (an estimate), ahead of their owner's spawn: `drones()` in `MatchMap`. Owners stay at the spawn.
- Planting works anywhere in the site's room, up to its doorways.

**Bomb**

The plain December 26 look: one red lamp blinking, no amber lights and no mist. Mark had Codex's version of those removed on 30 December.
- Modelled in Blender from Mark's two pictures (`tools/blender/bomb.py`), scaled from a real 55 gallon drum because no size is published. Drawn at 3 studs per model metre, so the top bar is at 4.1, under a 4.7 eye.

**Defuser:** a tan hard case with a keyboard, screen and aerial, planted by hand (`Guns/DefuserKit.lua`, `tools/blender/defuser.py`). The attackers' backpack was removed on 26 December.

**Maps** can set their own sites and spawns with tagged parts: `BombSite`, `BombSpot`, `AttackSpawn`, `DefendSpawn`. Details are at the top of `MatchMap.lua`.

**Bots:** 14 damage, 0.7 to 1.2 s reaction. They were made easier after killing players in about 3 seconds.

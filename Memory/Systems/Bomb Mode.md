# Bomb Mode

Rules and numbers: `src/server/MatchRules.lua` (`M.CFG`, `M.BOT`). Match: `MatchServer`. Client: `MatchClient`, `DefuserClient`, `BombClient`. Bots: `MatchBots.lua`.

**Round:** 20 s loadout, 45 s preparation, 3 min action. Plant and disable take 7 s each. A planted defuser lasts 45 s. One life per round. Hosts can change these, see [[Modes and Ranked]].

- Defenders share 10 reinforcements. The map resets each round.
- Friendly fire is on, except in preparation. Every damage source must ask `Fair.lua` (`Fair.deal` returns what reaches the victim). Killing a teammate costs 100 points, shown in red. In Ranked it also turns reverse friendly fire on for that player for the rest of the match: they take the damage they'd do to teammates.
- Each pick opens on Locations (defenders vote for a site, attackers choose a spawn), then Operators, then Loadout. No operator is marked until the player picks one; if time runs out they get the last or first one. With the site on Turn or Random, defenders start on Operators. Ready shows a team lineup. Once all are ready, allow two seconds within the remaining pick clock. Edit Loadout cancels Ready.
- Enemy eliminations in matches request the killer's camera, FOV and weapon samples through HUDServer. MatchClient replays three seconds before and two after, then spectates teammates. At round end everyone sees the round's last kill ("FINAL KILL", `_G.FinalKillcam` in HUDServer): 2.6 s of result, 5 s of replay, with the living held still. Someone who bled out is shown being downed. No kill, no replay. Actor poses come from local history, bot views are estimated and destruction stays live. A death that ends the round is shown once, as the final kill. While one plays `_G.KillcamOn` is "Own" or "Final": the HUD, markers and name tags are hidden and put back after. A new full-screen HUD needs its ScreenGui in `HUDS` (MatchClient) or it lies over the replay. Respawn and a new pick clear replay state.
- The defuser drops if its carrier dies, and teammates can pick it up. Bots trip gadgets, can't see through smoke, and plant and disable.
- Yellow diamonds stay solid for defenders. Attacker players and drones discover them by line of sight, and finding either one marks both for the whole team. Attackers get no message, marker or meter while the defuser is being disabled. Discovered diamonds go hollow while the case is dropped. The discovery range of 65 studs and view angle are estimates.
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
- The planted defuser sounds a constant alarm (four pulses a second) on each client until it's destroyed or the round ends. Its rhythm and the planting's key ticks and pips follow a clip Mark sent on 30 Dec; the sounds are original, from `tools/make_weapon_audio.py`, because the clip appears to be Siege's own audio.

# Tasks

Remove a line when it's done. Put lasting outcomes in the matching note.

## Reported by Mark, open
- 26 Dec: the mechanics in Umbra felt bad and jittery. Pull request 57 aimed to fix it. Not confirmed.
- 120 FPS without losing graphics. Outdoors is about there, rooms weren't. Waiting for Mark's F7 results after pull request 66. See [[Performance]].

## On hold: don't fix unless Mark asks
The project notes say Mark answered "dont fix them" about these two on 27 Dec. That message could no longer be opened, so it's unconfirmed.
- **Crouch feels too low** (27 Dec, 16:34). Mark wanted the crouch unchanged and only the furniture resized. Not traced. The code's crouched eye height is still 2.65, unchanged since 25 Dec, and pull request 67 changed only furniture. Find out first whether the Roblox player really shows a lower view, or the lower furniture only makes it feel low.
- **View bobs while crouched** (27 Dec, 16:34), in the Roblox player, not seen in Studio. Not traced. Look at `eyes()` and `bodyHeight()` in `FPControls`, and `B:Floor` and `B:Hip` in `Guns/BodyMotion.lua`. A real server's delay is one guess.

## Next, in Mark's order
1. Fix what Mark and friends find, together in one pull request.
2. Try downed and revive with real players.
3. Keep polishing the mechanics in Umbra.
4. Five attackers and five defenders: built on `codex/umbra-operators`, needs testing and a merge decision. See [[Operators]].

## Waiting on Mark
- Invite friends (up to 10) and try a lobby code with one of them first.
- Say whether the F2 recoil trial stays.
- Judge crouch-walking, drone sprinting, shooting through floor gaps, the black holo sight, all sounds, and whether anywhere in Umbra is too dark to spot players.
- Say whether the attacker looks too much like the other Siegeblox's. Changing camo, helmet and colours was offered.
- Say whether the normal breach charge should stop unfolding.
- Optional clips: a gun-butt wall hit, a vault, crouch to prone. New barricade recordings if the current ones sound wrong.

## Known bugs
- The death camera is inside your own body for a split second.
- A breach charge can't be placed while aiming at an existing hole.
- The TCSG12 opened a full rotate in 2 of 4 runs. Not measured since it moved to slugs.
- Other players don't see a reinforcing pose.
- Studio warns about assets 203785492 (wrong type) and 81504106 (not found). Neither is in the repo, and nobody has traced them.
- Umbra's floor hatches look nearly black in Studio.
- Several explosions at once may hitch. Never measured.

## Never seen working
- Headglitch cover anywhere but the Lobby desk, or from the opponent's side.
- **Published game only:** joining by code or invite, moving between servers, saved Career stats, rejoining, Ranked (no bots, so it needs ten people).
- Anything with two real players.
- Disabling the defuser (offline tests only), crawling while downed, holding the wound.
- Since the 25 to 26 Dec rebuild: EMP, claymore, barbed wire, proximity alarm, bulletproof camera, and reloads on every gun except the M4.
- Aiming down sights, looking up or down, hatches from below, hopping round a corner on a rope. Remote control can't do these.
- Moving to the next floor after clearing one in Umbra's Clear House.
- Umbra's Cistern water and rocks.

## Not built
- Half reinforcements, Shop and Locker contents, a ringing sound for deafened players, Team Deathmatch (maybe later).
- The menu still says SIEGEBLOX (`NAME` in `MainMenu.client.lua`), while the published name is "SiegeBlox: Operation Eclipse". Mark hasn't been asked about the menu.
- Mark's gadget recordings are parked. See [[Audio]].

## Controller checks
- Test both sticks, hold X to place gadgets and breach charges, prompts, menus, rappel and trigger travel on a physical controller. Confirm saved remaps on a published rejoin. Studio simulated X placed a claymore and RT did not. Other button tests covered swaps, reset, aiming, leaning, fire, reload, stance and drone entry/exit. Studio API access was off.

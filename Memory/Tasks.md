# Tasks

Remove a line when it's done. Put lasting outcomes in the matching note.

- Released publicly 30 Dec (16+, see [[Publishing]]). Live since version 17 (30 Dec, 9:29 PM) and checked in Studio: the view follows the plate again while reinforcing, and bullets go on through pictures and other small props (only a picture was tried; bookshelves are still cover). `claude/project-thread-e1t90q` matches the live scripts. Verify Xbox joining and team voice.

## Reported by Mark, open

- [ ] Live test equipment toggles, X vs reload, laser drone shots, sensitivity and red friendly gadget penalties. Deferred per Mark until earlier work is finished: Crag-only hammer meter and solid-wall swings, lighting and frame-time tuning.

- [ ] Fresh Play check HUD at narrow aspect ratios, pot cracks, page effects and repeatable punch outlines.

- [ ] Check wide door paint and Kiln placement in fresh Play. Isolated tests covered paint spacing, three charges and vent construction.

- [ ] Fresh Play visual check of UmbraLandscape at all spawns and on the roof, including low graphics.

- [ ] Save the Studio draft after Play ends. Fresh Play check for 18 operators, MMB/RB, Tab, falling artwork and pot shards. Test T, /all and mic isolation across team changes with two eligible clients.
- Check live spawn → operator preview → loadout with mouse and pad, then tear down and rebuild an exterior barricade. Isolated checks covered the five defender previews and 44 prebuilt barricades.
- Time the three operator tiers over 15 m on level ground with no movement grip. See [[Movement and Bodies]].
- Recheck blue squares on range shots. Studio client had 137 fully transparent carriers, no selection adornments. Locked the effects against Studio selection. Need a reproduction.
- Playtest Patch P90 ADS and reload, live crosshair and delayed side score for a +10 default camera shot, Umbra spawn exits and roof sightlines, graphics persistence and two-client footstep direction / occlusion.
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
- Check Ranked prep and simultaneous attacker spawns, early exit and return to the operator at Action. Solo Custom Studio prep opened the owner's drone with one spare.
- Verify a completed Custom with friends saves across servers and shows in Career. Studio loaded an empty Custom board and Ranked. Mock results passed paginated friend filtering, ordering, duplicate prevention and three UI pages.

- Verify General shows only FOV and old movement, lean and gun bob settings no longer apply in Clear House.

- Verify physical mouse travel at Roblox sensitivity 1, steady full-stick timings and Gradual feel (see [[Controls]]), both settings reminders and menu settings across rejoin. Studio play server wrote, read uncached and removed a temporary PlayerSettings_v1 record after Mark enabled API access. Isolated Studio math passed for mouse and controller including custom ADS and Gradual ramp at 30/60/144 FPS. Controller tab and advanced settings previously opened by mouse.

- Verify teammate selection updates and a real two-player killcam through to spectating. Studio simulated Ready/edit, a bot spectator banner, and replay camera, gun, fall and cleanup passed separately.

- Defuser smash with real players: the step up to the case, sounds and DESTROY marker (offline tests and rendered pictures only so far).
- The planted defuser's beep will be replaced by a recording Mark is sending (`DefuserBeep` in `Sfx.lua`).
- Verify scoreboard layout and points/assist updates in a live multiplayer match. Detached Studio checks passed for Custom, Ranked, side swaps, winner colour and Training exclusion.
- After an approved publish, check the brief Umbra view before the menu on a cold join. Studio showed the saved eclipse view and loaded Umbra. Retest Clear House and a custom round without the test rig.
- Headglitch cover anywhere but the Lobby desk, or from the opponent's side.
- **Published game only:** joining by code or invite, moving between servers, saved Career stats, rejoining, Ranked (no bots, so it needs ten people).
- Anything with two real players.
- Crawling while downed, holding the wound.
- Retest location selection and the Shooting Range shortcut above Locker on a physical controller and check the reserved range arrival with two players. Studio solo checks covered all seven locations, all ten operators firing, drone discovery, a camera zap and a successful defender stock strike hold against a bot plant.
- Since the 25 to 26 Dec rebuild: EMP, claymore, barbed wire, proximity alarm, bulletproof camera, and reloads on every gun except the M4.
- Aiming down sights, looking up or down, hatches from below, hopping round a corner on a rope. Remote control can't do these.
- Moving to the next floor after clearing one in Umbra's Clear House.
- Umbra's Cistern water and rocks.

## Not built
- Half reinforcements, Shop and Locker contents, a ringing sound for deafened players, Team Deathmatch (maybe later).
- The menu still says SIEGEBLOX (`NAME` in `MainMenu.client.lua`), while the published name is "SiegeBlox: Operation Eclipse". Mark hasn't been asked about the menu.
- Mark's gadget recordings are parked. See [[Audio]].

## Controller checks
- Check the wall and doorway holds on physical hardware and shared stock with two defenders. Studio simulated X reloaded by a wall, reinforced one half, hid the crosshair and restored the pistol. F locked the other half separately. F and X cancelled doorway builds on release and X finished one. P and held D-pad left froze movement in Settings. Studio API access was off, so persistence is unverified.
- Test TestMenu on a physical pad including deploy, vote/ready and returning from Settings. Isolated Studio checks with simulated keys passed both side paths through operator, loadout, attachments, back and bumper tabs.
- Test a fresh Studio launch with a physical controller before clicking the viewport. Studio exposed 24 Gamepad1 states. The startup polling code passed a mock RB hold and event handoff test. Whether state changes reach an unfocused viewport is still unverified.
- Check Settings in a fresh playtest with hold D-pad left and menu A, then focus, tab cycling, single and held slider steps, scrolling through remaps and returning to the main menu. Fixed the startup crash from shadowing the row function. An isolated Studio check registered all 14 controller rows and Reset.
- Check main menu on a pad. Check stick and D-pad without the circle or white box, A, picker, lobby, mouse switching and automatic focus. RB from Shop and LB from Play should open Settings on Controller. Further bumper presses should only change Settings tabs.
- Test both sticks, hold X to place gadgets and breach charges, prompts, menus, rappel and trigger travel on a physical controller. Mock exit/rejoin and shutdown saves passed. Verify real persistence with API access, RT and left click only firing near real build prompts (isolated F15 prompt ignored both simulated inputs), and no virtual cursor in menus or gameplay. Studio simulated X placed a claymore and RT did not. Other button tests covered swaps, reset, aiming, leaning, fire, reload, stance and drone entry/exit. Studio API access was off.

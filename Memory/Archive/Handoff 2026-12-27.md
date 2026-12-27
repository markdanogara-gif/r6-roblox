# R6 in Roblox: full handoff

Written 24 December 2026, about 16:10 UK. This is one handoff for every thread in the project, so a new thread or chat can start from it.

**Updated 25 December 2026, about 21:35 UK:** it now covers the four threads from 25 December (Umbra Observatory, game mechanics, main menu and Siege weapons) and pull requests 35 to 47. Older threads are as first written, except where something has changed since.

**Updated 26 December 2026, about 14:15 UK:** section 3 is now one list of everything still open, checked against GitHub, the code and both open threads.

**Updated 26 December 2026, about 18:30 UK:** it now covers the private beta, Mark's 26 December mechanics list and pull requests 50 to 55. Sections 2 and 3 are rewritten and checked against GitHub, the code and both open threads. Where an older part of section 6 disagrees with sections 2 to 5, go by sections 2 to 5.

**Updated 26 December 2026, about 20:50 UK:** section 0b covers that evening's work in pull request 57. Where it disagrees with anything below, 0b wins.

**Updated 27 December 2026, about 16:45 UK:** section 0 is new and covers the thread "Improve Umbra's map graphics" (pull requests 58 to 67). It wins over everything below it.

## 0. Latest: read this first (27 December)

Pull requests 57 to 67 are merged into `main`. The game is published on Roblox (version 6, 27 December, 13:41) with all of them in it, along with whatever ChatGPT's branch `codex/umbra-operators` had in Studio then.

**Open: Mark's two reports from playing it in the Roblox player (27 December, 16:34). Neither is fixed or traced yet.**
1. **Crouch feels too low.** Mark's words: "it feels like youve made the crouch almost go too low now, i just wanted the crouch to stay the same but for you to change sizing of the furniture".
   - In the code the crouched eye height is still 2.65 studs, and has been since 25 December (`7be4357`). Pull request 67 changed only furniture.
   - Standing eye height went 4.7, 5.2, then back to 4.7 (pull requests 57 and 60), and the crouch body drop went 1.0, 1.2, then back to 1.0 with it.
   - So find out first whether the player shows a lower view than 2.65, or whether lower furniture only makes it feel low. If the crouch height does change, `COVER` in `tools/umbra/art.py` has to change with it (see below).
2. **The view bobs while crouched, in the Roblox player.** Not seen in Studio. The crouched view is made in `eyes()` and `bodyHeight()` in `FPControls.client.lua`, and in `B:Floor` and `B:Hip` in `Guns/BodyMotion.lua`. A real server's delay is a difference worth checking, but that's a guess. Mark's standing rule: crouch-walking has no view bob, and feels like smooth, slower walking.

**What this thread did**

| Pull request | Change |
|---|---|
| 58, 59 | Every room in Umbra has the telescope deck's look, with darker breakable walls. Bombs stand beside a wall or structure |
| 60 | Your own height is back to 4.7 studs at the eyes. Other players stay bulky and are drawn 5.5 studs tall, so their heads sit about 0.2 above your view |
| 61 | The night lighting comes back whenever the map is loaded again |
| 62 | Lamps nobody can see from where you stand are off. The table is `src/shared/Guns/UmbraLamps.lua` |
| 63 | F7 in Studio measures what costs frame time |
| 64 | No room nameplates over the doors |
| 65 | Clear House is played in Umbra (`Modes.HOME`) |
| 66 | People you can't see are posed only four times a second while they stand still |
| 67 | Low furniture became headglitch cover, and the thumbnail and icon were added |

**Headglitch cover.** Mark wants to see just over most furniture from a crouch, so an opponent sees only your head. Tables, desks, counters, cabinets, crates, sofas and armchairs now stop at about 2.2 to 2.35 studs, under the crouched eyes (2.65). Cover must stay above about 2.1, where a crouched body starts to show. Keep new pieces at `COVER` in `tools/umbra/art.py`. Shelves, lockers and racks stay full height. It was seen working at the Lobby desk only: not in every room, and not from the opponent's side.

**Changing Umbra**
- Build it with `tools/umbra/build_game.py`, then import `maps/Umbra.rbxm` under `ServerStorage.Maps` in Studio and delete the old Umbra, so exactly one is left.
- If walls or lamps change, `UmbraLamps.lua` has to be made again with `tools/umbra/lamps.py`. Otherwise Studio's Output shows a "LampSight" warning and every lamp stays on. Pull request 67 didn't need it.

**Frame rate.** Mark wants at least 120 FPS, and doesn't "want it to come at the sacrifice of any graphics". They run the F7 test themselves, so don't run it on their PC.
- Measured in Studio: 121 FPS on the beach, 75 to 85 in the Sea Cave.
- The cost comes from lamps redrawing their shadows when anything moves near them, not from how many lamps there are. With no shadows from the wall lamps, the Sea Cave reached 129.
- Pull request 66 came after those numbers and hasn't been measured. If rooms are still under 120, Mark's F7 results (the `[cost]` lines in the Output) are the next step.

**The published game**
- It's called "SiegeBlox: Operation Eclipse" (it was "Siegeblox Beta"), on the Roblox account loganmclaughlin123. It's private and invite only.
- Mesh and Image API access was turned on on 26 December.
- Private games don't show in search or on the profile. Open it from the [Creator Dashboard](https://create.roblox.com/dashboard/creations).
- To publish: File > Publish in Studio, from the place called "loganmclaughlin123's Place: 12262026_1". Window > Activity History shows whether it worked.
- Name, icon and thumbnail: File > Manage Audience > Edit game details. The pictures are in `tools/launch-art`. The genre is still empty, and can only be changed every 3 months.
- Friends: File > Manage Audience > Invite, up to 10. Inviting is Mark's to do.

**Git on the desktop.** The clone is on `codex/umbra-operators`, ChatGPT's branch, with `main` merged into it. The merge of pull request 67 there isn't on GitHub. Don't switch it or push from it without checking with Mark first.

## 0b. The evening of 26 December

[Pull request 57](https://github.com/markdanogara-gif/r6-roblox/pull/57) holds that evening's game changes and is now merged. Mark stopped the work at 20:44, partly because it was slow and used up their usage.

**What pull request 57 holds** (its description has the details)
- Umbra: smoother walking view, other bodies glide, a lighter minimap, invisible lamp and haze blocks no longer stop bullets, and 20 more breakable inside walls. The walls need the new `maps/Umbra.rbxm` imported into the place.
- Downed and revive in bomb matches.
- Mark's evening list: double-tap Z danger ping, taller and bulkier bodies, level crouch-walk, no field of view change when a drone sprints, planting anywhere in the site's room, a straight rope, the roll onto the roof, F2 grips and the F2 turning round to shoot you, and no wood sound through floor gaps.
- The last commits mute every smoke grenade sound, remove the zip and backpack sounds, and take the backpack off attackers. They were still being loaded into Studio when Mark stopped it, so nobody has confirmed them there.

**State of Studio:** the changes were loaded into the beta place on the desktop and saved, but not published. GitHub Desktop may be on that branch and not on `main`: check before pulling.

**Mark's newest rules**
- Only defenders barricade and reinforce. Only attackers rappel and use drones. Nobody barricades from a rope.
- Never replace sounds Mark provided unless they ask.
- Smoke grenades stay silent for now, with no zip and no backpack sounds, and the attackers wear no backpack.
- Playtest a change before calling it done, and be quick about it.

**Parked: Mark's 16 gadget recordings.** They're uploaded to Mark's Roblox account but not used in the game. `docs/paused/recordings-wiring.patch` has the ids and the code. It was made before the smoke was muted, so it may not apply cleanly. Mark said to forget the sounds for now, so don't apply it until they ask.

**Still open**
1. Mark said the mechanics in Umbra felt bad before pull request 57. They haven't confirmed that it fixes that.
2. Never tried in Studio: crawling while downed, holding the wound, and anything with real players.
3. Mark still has to judge: how crouch-walking feels, sprinting with a drone, and shooting through floor gaps.
4. Body height (1.8 m), the downed and revive timings, and the F2 and roof roll timings are estimates. Eye and head heights sit in several files (FPControls, MechanicsServer, Operator, DownedClient, BodyMotion), so change them together.
5. The beta steps in section 3 still stand: no change to them has been confirmed.

**Where it comes from:** the four 25 December threads were read in full, and checked against GitHub and the project files. Most older threads have been deleted, so their parts come from earlier versions of this file, the project chat and the saved notes. Your own notes doc is private to you, so nothing from it is in here.

## 1. The goal

Make the best Siege-style game on Roblox: first person, breach and defend, with destructible walls and original art, maps and models.

## 2. Where everything stands

| Part | State |
|---|---|
| **The beta** | Published privately on Roblox as "SiegeBlox: Operation Eclipse". Only Mark and collaborators can join until friends are invited (see section 0) |
| **Modes** | Ranked, Clear House and Custom Games, plus a Career page. Custom Games and Clear House ran in Studio against bots or alone. Nothing has been tried with a second real player |
| **Mechanics** | Everything on Mark's 26 December list is built and merged: 9 guns with attachments, 13 gadgets, drones, cameras, rappelling, stances, vaulting, destruction with floors, reinforcing and the new defuser. Most of it was seen working in Studio. Mark is testing it and hasn't sent findings yet |
| **Umbra Observatory** (the beta's one map) | In the game, with breaking walls, floors, hatches, windows and barricades, wall cameras, four bomb sites, three attacker spawns and rounds. It ran at 60 FPS in Studio, on both sides against bots |
| **Testing map 1** (the test house) | Same place file as Umbra. The game swaps between the two |
| **Main menu** | Card layout over Umbra. It says SIEGEBLOX because the name isn't settled. Shop and Locker are empty pages |
| **Summit Station** (ski lodge map) | Parked. Mark said it isn't "exactly playable" and asked for a new map |
| **Scripts on GitHub** | [r6-roblox](https://github.com/markdanogara-gif/r6-roblox). Pull requests 1 to 67 are merged |

**Threads right now**

| Thread | State |
|---|---|
| Finish the final game parts | Stopped by Mark at 20:44 on 26 December. Its work is in pull request 57 |
| Publish the beta with Custom Games | Open. The beta is published. Waiting for Mark's two steps, then a first try with a friend |

Every older thread is finished or gone. Their leftovers are in section 3.

## 3. Everything still open

**Waiting for Mark: the beta**
1. **Done on 26 December: turn on "Allow Mesh / Image APIs", then press Save.** It was in Studio under Experience Settings > Security, near the bottom, and that page was left open on the desktop. Without it, friends won't see the guns and Umbra's models properly. Turning it on means agreeing to Roblox's terms, so Mark has to do it. If it refuses, the account needs ID verification.
2. **Invite friends:** File > Manage Audience > Invite early testers, up to 10. Try a lobby code with one friend first.

**Waiting for Mark: testing**
1. **Play the 26 December mechanics** and send everything that feels off in one go. Claude couldn't check these by remote control:
   - Every sound.
   - Aiming down sights, looking through the black holo sight, and the TCSG12's new crosshair.
   - Firing straight out of a sprint, and aiming earlier in a vault.
   - Looking up and down, so hatches and shooting through ceilings.
   - Drones and thrown gadgets breaking glass, and bullets going through the bomb.
   - Shotgun damage at range, and how the attachment trade-offs feel.
   - Hopping round a corner on a rope.
2. **Say whether the F2 trial stays.** It has wild recoil that hurts the shooter, on that gun only.
3. **Look at Umbra's outside, telescope deck and other rooms.** Is anywhere too dark to spot players? The place should have Lighting > **LightingStyle** on **Realistic**. It was on Soft, and only a person can change it, in Studio's Properties. Nobody has confirmed that it was changed before publishing.

**Smaller things for Mark, whenever**
- The name is picked: "SiegeBlox: Operation Eclipse" (27 December). The menu still says SIEGEBLOX (`NAME` in `MainMenu.client.lua`).
- Import the sounds in `audio/cues` (smoke, drone, claymore and hard breach recordings) and `audio/weapons` (gun, reload, knife, drone and defuser samples). None are in yet. Nothing is silent without them any more, because stand-ins from Roblox's own sound library play instead. Claude finds the ids afterwards.
- Send a video of hitting a wall with the gun. The gun now turns sideways for it, but the timing is Claude's own.
- Send short clips of a vault and of crouch to prone, if the timings should match Siege exactly.
- Record new barricade sounds, if the current ones still sound wrong.
- Say whether the normal breach charge should stop unfolding. The hard breach and the shield already don't fold.
- Say whether the attacker looks too much like Siegeblox's ("bro copied siegeblox"). Claude offered to change the camo, helmet and colours.

**Next for Claude, in Mark's order**
1. Fix whatever Mark and the friends find, all together in one pull request.
2. Downed state (DBNO) and reviving: built in pull request 57, not yet tried with real players.
3. Keep polishing the mechanics on Umbra.
4. Propose five original attackers and five defenders, each with an ability and speed and armour from 1 to 3. For now there's one Recruit on each side.

The holo sight that used to sit in this list is done, from Mark's picture, but Mark hasn't confirmed it. Team Deathmatch may come later, but isn't part of the launch.

**Also open, outside that order**
- **Umbra:** every room now has the telescope deck's look (Mark asked for it on 26 December). It was checked in rendered previews and in a Studio round (Director's Office and around it) on 27 December. Floor hatches still look nearly black there. The finished map is on GitHub as `maps/Umbra.rbxm`, and the scripts that build it are in `tools/umbra`.
- **Menu:** put in the chosen name (`NAME` in `MainMenu.client.lua`), and fill the Shop and the Locker.
- **Public release:** it needs an age check and Roblox's content questions, and starts limited to players aged 16 and over and trusted friends.
- **Half reinforcements** aren't built.

**Known faults**
- For a split second after you die, the death camera is inside your own body.
- A breach charge can't be placed while you aim at a hole that's already there.
- The TCSG12 opened a full rotate in only 2 of 4 test runs. It hasn't been measured again since it switched to slugs.
- Other players don't see a reinforcing pose.
- Studio's output warns about two assets, 203785492 (wrong type) and 81504106 (not found). Neither number is in the repo's scripts, and nobody has traced them.

**Never seen working**
- **Only possible in the published game:** joining by code or invite, moving between servers, saved Career stats, rejoining a match, and Ranked with real players. Ranked has no bots, so it needs ten people.
- **Anything with two real players.** Matches, lobbies and ranked have only been simulated.
- **Disabling the defuser.** Planting works in Studio. Disabling got the same fix, but has only passed tests outside Studio.
- **Since the 25 to 26 December rebuild:** EMP, claymore, barbed wire, proximity alarm and bulletproof camera, and reloads on every gun except the M4.
- **In Umbra:** the Cistern water, the rocks, and the other rooms under Realistic lighting.

## 4. Rules

**The game**
- No jumping, ever. Space vaults.
- Siege proportions: doors 4 wide by 6.5 tall, ceilings 9, floors 10 apart. 1 metre is 3.25 studs.
- Maps must be original. Siege maps and pictures are for reference only.
- Leaning tilts the whole screen about 7 degrees, and the gun a bit further, like Mark's Siege clip. Mark picked this on 25 December, and it replaces the old rule that the screen stays level.
- Only flat soft walls, glass, hatches and barricades break. Door frames, window frames and structure don't. A hard breach charge also opens reinforced walls.
- Bullet and melee holes are irregular and splintered, with realistic debris, not perfect circles. Mark asked for this on 25 December, and it replaces the old "clean holes" rule.
- Rainbow Six Siege is the default reference for every gameplay change unless Mark says otherwise, with original assets. It's saved as the skill `siege-reference`.
- Placing a gadget shows no holographic preview.
- Bodies don't block players and disappear after 5 seconds.
- The wooden layer on a reinforced wall breaks to bare steel. Only a hard breach gets through the steel.
- Single bullets never open a wall. Lots of fire on one spot does.
- Glass cracks from bullets, then breaks after a few more. One punch breaks it, even through the middle of a barricade.
- Window barricades are the same size as door barricades and hang down past the sill. The sill sits level with the bottom edge of the bottom buckle.
- A crouched player should just be able to see out of the bottom slit of a window.
- Going prone takes you out of ADS.
- Everyone is the same height. When you look straight ahead, the reticle lines up with other players' and bots' heads.
- The bomb's top yellow bar sits just below standing eye level, so you can peek over it.
- Impact grenade and hard breach holes must be big enough to vault through. The hard breach hole is square with rounded corners.
- Hold left click to set up gadgets, with a progress bar. Thrown gadgets don't get a bar.
- The hard breach charge and the shield don't fold.
- Bullets hitting walls only use the fifth splinter sound.
- The main menu comes first, then the side menu. The testing ground (Clear House) is separate from the live match.
- The menu uses the card layout (design D). Mark dropped the pared-back version on 25 December: "forget the clean shit".
- The menu background shows Umbra and stays still. The menu has Locker, not Loadout.
- The game's name shouldn't be about the map, because Umbra is only the first season's map. Mark wants "r6 or siege" in it so people can find the game.
- The beta has one map.
- Gadgets work like the ones in Rainbow Six Siege, and new ones go into the loadout menus.
- Nothing floats. Anything cut off a wall falls or vanishes.
- Lighting can be moody, but walls must never glow white.
- Only frags show a red warning. Flashbangs don't, because they aren't lethal.
- Don't speed up Mark's recordings to fit an animation. Trim them.

- Bullets go through the bomb, and it gives off no smoke.
- Body hits show no hitmarker. Only a kill shows the red X. Real player names don't show at the side of the screen.
- The holo sight is black by default.
- Wooden beams inside walls and floors resist normal bullets. Shot-out floors show metal bars.
- The smoke cloud is round and slightly taller than a doorway.
- Gadgets never borrow grenade sounds. The impact grenade is a grenade, so it keeps the bang.
- Extended barrels add damage and recoil. Angled and horizontal grips give up recoil control for their benefits.
- The F2's wild recoil that hurts the shooter is a trial on that gun only.

**Modes and ranked** (Mark, 26 December)
- The game launches with Ranked, Clear House and Custom Games only. Ranked is the only public matchmaking, so queues stay short.
- Custom Games come first, because the beta is for playing with friends. Up to ten people, with team swaps, shuffling by the host, spectators, match settings and a manual start.
- In Ranked, sides swap after three rounds, there are up to six normal rounds, and overtime ends 5–3 or 5–4.
- Five placement matches start from a hidden Copper V: +200 RP for a win and −100 for a loss. After that it's +50 and −30. Each division takes 100 RP.
- Only Ranked counts towards Career. It shows season K/D, games, wins and losses, all-time kills and deaths, the five most-played operators on each side, and the last 10 ranked matches. All of it is saved.

**Working with Mark**
- Merging: ask for each pull request. Mark once picked "Merge this and all my later PRs", but Claude can no longer confirm that it still counts.
- Click Pull origin and run the playtests yourself.
- Never ask for asset ids. Find them in Studio after an import.
- Go easy on parallel agents. On 26 December, after 12 ran at once and hit the usage limit, Mark said "Maybe cut back on the agents a bit".
- When Mark says "new thread", ask what it's for first.
- Don't write in Mark's notes doc.
- Mark allows Claude to use their PC, but finds constant use annoying ("you never needed to use it every 2 seconds before", 24 December). Check work off the PC where possible, and group what really needs Studio into one session.
- Only say something works if it was really seen working. Mark watched an upside down rappel test that failed after Claude had called it working.
- Mark doesn't want to be asked for the same permission again and again.
- Only one Testing map file: "i just want the one testing ground which you update". Never save another copy.
- Don't say testing is finished and then start another round. After two "your PC is free" messages that were each followed by more testing, Mark said "how many times r u gonna tell me its finished" (26 December). Claude then said it wouldn't use the PC again unless asked.
- Mark finds Claude's testing slow ("you take ages to test things"). Keep Studio checks short.
- Mark doesn't want to download a new map file for each update, or import models by hand.

**Working safely**
- After a pull, check that Studio really has the new script before telling Mark it's ready. See section 5.
- Edit scripts in the repo, never in Studio, because Rojo overwrites Studio's copy.
- Maps, parts and models are saved only in the place file, so press Ctrl+S after changing them.
- One thread uses Studio at a time. Check which place is open first, and ask before taking over the screen.
- Close Siege before Claude takes over the screen.
- Umbra and the test house now share one place. Summit Station stays in its own file.
- If two threads change scripts at the same time, agree who edits which files, and say so before merging, pulling or publishing.

## 5. Setup

Mark has two computers, each with its own copy of Testing map 1. Script changes reach both through GitHub. Map changes don't. The old `Testing map 1.rbxl` went to the desktop's Recycle Bin on 25 December, and the online "Testing Map 1" was archived on Roblox. Backups of both files are in `testing-map-backups/`.

| | Desktop (DESKTOP-UPR01AR) | Laptop (Markslaptop) |
|---|---|---|
| Repo folder | `C:\Users\mark\OneDrive - C2k\Documents\GitHub\r6-roblox` | `C:\Users\markd\OneDrive\Documents\GitHub\r6-roblox` |
| Testing map 1 | `Testing map 1 - 25 Dec.rbxl` in the repo folder. It's the only one | In the OneDrive Documents folder. An older copy |

**The beta place.** "SiegeBlox: Operation Eclipse" ("Siegeblox Beta" until 27 December) is a private experience on the Roblox account signed in to Studio on the desktop. It was made from Testing map 1, and Studio lists its place as "loganmclaughlin123's Place: 12262026_1".
- That online place is the one friends play. `Testing map 1 - 25 Dec.rbxl` is a separate local copy.
- **To get a change to players:** merge it, Pull origin, let Rojo sync into the online place, then File > Publish from that place. Tell the beta thread first.
- **Umbra isn't synced by Rojo.** Its 12,626 objects froze the plugin. It sits in `ServerStorage.Maps.Umbra` inside the place. To update it, delete the old model there, then right-click `Maps` > Insert > Import Roblox Model and choose `maps/Umbra.rbxm`.
- Umbra is built by `umbra-observatory/build_game.py`, which overwrites any edit made to it inside Studio.
- Umbra's first load takes about 25 seconds on the desktop. Later matches in the same session load quickly.
- Lobbies between servers, ranked queues and invites don't work in Studio. `tools/tests/servers.luau` runs them on pretend servers.
- Roblox's AI training on the game's data was turned off.

**To start work on the game's scripts:** Pull origin in GitHub Desktop, double-click `start-rojo.bat` and leave it open, open the beta place in Studio, then Plugins > Rojo > Connect (port 34872).

**The old way to view Umbra on its own** (the version from before it joined the game): run `start-umbra-live.bat` in `umbra-live`, open `umbra-live\Umbra Observatory.rbxlx` (on the desktop), then connect Rojo on port **34873**.
- A freshly opened copy has its Rojo panel set to **34872**, which is Testing map 1's port. Change it to 34873 before pressing Connect, or Testing map 1's scripts go into Umbra.
- A freshly opened copy can also show the flat "Soft" lighting. Set Lighting > LightingStyle to Realistic. Rojo on 34873 sets it too, but a script can't.

See the Umbra parts of section 6 for how updates are built and sent.

A new script needs an entry in `default.project.json`, or Rojo won't sync it. If one Pull brings both new scripts and their entries, Rojo on the desktop can miss them. A second Pull that changes `default.project.json` makes them appear.

**If Studio keeps an old script after a pull:** Rojo can miss a changed file while it still says connected. Open `http://localhost:34872/show-instances` in the Claude app's built-in browser to see what it's really sending. Saving `default.project.json` again with the same content, then Disconnect and Connect, fixed it. A running playtest keeps the old code until Stop and Play.

**If a pull arrives during a playtest,** the Rojo plugin can fail with "C stack overflow" and skip it. Stop the playtest, then Disconnect and Connect.

**Right now** (26 December, 18:13) the desktop's GitHub Desktop is on `main` with everything up to PR 55. Studio has the online beta place open, not the local Testing map 1 file, with the Experience Settings page left open for Mark.

## 6. Thread by thread

### Summit Station map (18 to 19 December, original threads gone)
- **Goal:** a ski lodge map that doesn't feel like Chalet.
- **Built:** a basement, two floors and a roof terrace, 4 bomb site pairs, soft walls and a parked gondola. It's saved as `Chalet V2 R6S.rbxl`. [Floor plans](https://claude.ai/artifact/LxU6nwgbVRJayovWhZzwMZ).
- **Failed, then fixed:**
  - The first version was a box with boxy rooms, so it was rebuilt with angled corners.
  - Doors were too big, so everything was rescaled to Siege size.
  - Walls glowed white twice. The lamps now point down and sit away from the walls.
  - It had too many floors, so the hotel was merged into the second floor.
- **Left over if it's picked up again:** turn jumping off in that place and recheck the routes. Moving gondolas are on hold.

### Test map, guns and HUD (19 December, original threads gone)
- **Goal:** a separate place to test mechanics, with guns and a Siege-style HUD.
- **Built:** test walls, a two-storey house, a firing lane, a vault course and a reset pedestal. The gun system started with three guns, and the pistol was removed later.
- **Failed, then fixed:**
  - Gunshots sounded late because the sound files began with silence. The game now skips it.
  - Reinforcing with a gun out grew a second pair of arms. The gun is now put away first.
  - The first reinforcement animation was poor. It was redone to match Mark's clip and takes 5 seconds.
- **Never confirmed by Mark:** the "9" at the top left of the HUD is treated as the team's shared reinforcements. The AR and SMG damage numbers are my defaults (AR kills in 3 body shots, SMG in 4, headshots always kill).

### Set up project notes and goals doc (19 December, finished)
- Made a notes doc, then cleared it because Mark wants it for themselves only. Nothing is left to do, so it can be resolved.

### Set up Git and Rojo for scripts (19 December)
- Put the test map's scripts on GitHub and connected Rojo on the laptop. Finished.

### Continue mechanics test map (19 to 20 December)
- **Built:** crouch and prone, sprint and slow walk, leaning, barricades, grenades, flashbangs, the settings menu, rebindable keys, pings, weapon inspect, one-hit melee, and Blender models for the frag, flashbang and SMG 11.
- **Failed, then fixed:**
  - The camera shook while crouched, because the body sat too low. `HipHeight` must stay at 0.6 or more.
  - Reinforcements vanished after a sound part was put inside the plate model. Keep extra parts out of that model.
  - Barricades couldn't be destroyed because an invisible blocker caught every hit.
  - Aiming and firing broke because two values were used before they were declared. Run a code check before every push.
  - The sensitivity sliders did nothing, because Roblox's camera ignores the usual setting. The game now rescales the camera's turn itself.
- **Can't be done:**
  - Roblox can't read mouse side buttons. Map them to F13 or F14 in the mouse software.
  - Claude can't upload models until the place is published, so Mark imports them with Ctrl+M.
  - Settings only save once the place is published.

### Continue mechanics test map (20 December, pull requests 1 to 8)
- **Built:** the folding breach charge, arrows for nearby grenades, new flashbang and frag damage rules, and Mark's own sounds.
- **Failed, then fixed:**
  - Claude turned off frag cooking by misreading a request. It's back on.
  - Claude's placeholder clank sounds were mixed up with Mark's uploads. Both grenades now use Mark's recordings.
  - Explosions cut off early and were too quiet from far away.
  - Grenades couldn't roll under door barricades.
- **Still missing:** a ringing sound for deafened players (optional).

### Build game mechanics and HUD (20 to 21 December, pull requests 9 to 21)
- **Built:** a new sound system where each sound plays on its own game event, a monochrome HUD, a minimap, vaulting through windows, layered soft walls, and barricades that match Mark's reference with a crowbar teardown.
- **Failed, then fixed:**
  - Sounds were late and out of order. Each one is now loaded at the start and tied to its event.
  - The first minimap drew lines all over the screen. It was rebuilt a different way (ViewportFrame). Don't go back to a CanvasGroup.
  - The barricade build sound had footsteps at the start. They're cut out.
  - Invisible barriers stayed after planks broke. Now only the wood that's left blocks you.
- **Current barricade:** 2.2 seconds to build with 4 staples, 1.5 seconds to tear down. The X is on both sides, and the yellow strips and bolts are only on the builder's side.
- **Still missing:** one flashbang bounce sound never showed up in the uploads. The other two cover it.

### Build game mechanics (21 December, pull requests 22 to 25)
- **Built:** clean bullet holes, no floating chips, and thinner wall strips (0.05 studs) as a test.
- **Failed:** the thinner strips still looked like columns. The 24 December wall work replaced them.

### Set up Rojo on this computer (24 December)
- Rojo now works on the desktop. All 20 scripts matched GitHub. Finished.

### Create dark, original Siege-style map (24 to 25 December, thread deleted)

*Carried on in "Continue Umbra Observatory map", further down. That part wins where the two differ.*

**Goal:** Umbra Observatory, a black stone observatory on a sea cliff under a red eclipse. It's an original map in its own place, built to replace Summit Station as the playable map.

**The map**
- Three floors (basement, ground, top) in the main building. A separate tower connects by a sky bridge at the top, a drain tunnel in the basement and the courtyard outside.
- The middle is a round hall with a giant brass telescope, a curved stair and an open ring that links the floors.
- No floor copies the one below it, and rooms have corners, alcoves and stubs to hold angles from.

| Floor | Bomb sites (A / B) | Other rooms |
|---|---|---|
| Top | Director's Office / Chart Room, and Control Room / Signal Room | Hidden Study, Long Gallery, Dormitory, Washroom, Relay Closet, West and East Landing, Sky Bridge, Tower Top, Telescope Deck, plus the balcony, terrace and roof decks |
| Ground | Optics Lab / Mirror Workshop | Lobby, Porter, Archive, Map Closet, Cloakroom, Dining Hall, Kitchen, Pantry, Boot Room, North Gallery, West and East Hall, Dark Room, Tool Cage, Loading Bay, Transit Tower, Rotunda |
| Basement | Boiler Room / Cistern | West and East Tunnel, Coal Chute, Filter Room, Battery Vault, Sea Cave, Long Drain, Tower Cellar, Pendulum Pit |

- **Attackers** start at Cliff Road, Old Jetty or Pine Ridge. Sprinting to a site takes about 9 to 15 seconds.
- **Meant to break later:** 32 wall pieces, 67 floor pieces and 7 hatches (4 top to ground, 3 ground to basement). They're marked in the map, but nothing breaks yet.
- **Bomb site centrepieces, made in Blender:** eclipse clock (Director's Office), brass sphere (Chart Room), dome controls (Control Room), signal coil (Signal Room), lighthouse lens (Optics Lab), giant mirror (Mirror Workshop), boiler (Boiler Room) and pump engine (Cistern).

**What Mark asked for**
- At least 2 floors and no more than 3, with a dark, ominous style.
- Original. Oregon, Chalet, Clubhouse, Nighthaven Labs and Lair were only examples of good layouts.
- The same character and door scale as Testing map 1.
- Floors that don't overlay each other, and rooms with "loads of corners and bits sticking out". Mark likes the concept and wants it kept.
- Not cramped. Some cover is fine, but not rooms full of big boxes, and no narrow halls, rooms or stairs.
- Realistic, not "robloxy", with more furniture and rooms that blend together.
- Mechanics come later, once the map is right.

**The look Mark asked for on 24 December**
- "Dark and gritty but light enough for it not to be a disadvantage in the game", with soft lighting.
- The lighting of old Siege, not modern Siege. Mark sent pictures of Consulate at night and dusk.
- Mark's own picture of the earlier Umbra look "gets this style pretty accurately", apart from its dirty walls.
- **Mark disliked:** stained walls, rubbish on the floor, lights hanging from every ceiling, harsh pale lighting and the striped wallpaper.
- Reference pictures: `references/umbra-look-dec24-ref.png` and `references/old-siege-lighting-dec24-ref.png`.

**Every version, in order (24 December)**

| Time | What was sent | What happened |
|---|---|---|
| 14:01 | Concept and first floor plans | Mark liked the concept, but the floors matched and the rooms were boxes |
| 14:16 | New blueprint, after studying Ubisoft's official blueprints for the five maps | Approved at 14:31 |
| 14:53 | Bare bones to walk around in. 71 lamps cast live shadows, which was too heavy, so those shadows were turned off | "Way too cramped" at 15:18 |
| 15:20s | Version 2: rooms and halls 1.5 times wider, stairs 1.6 to 2 times wider, indoor cover cut from 98 pieces to 33, minimap added | Mark told Claude to continue |
| 15:41 | Live updates into Studio through Rojo | Ended the downloads |
| 15:54 | First dark art pass, about 8,000 parts | Walls were too orange in Studio, fixed by 16:12 along with room signs and a dim dusk sky |
| 16:19 to 17:15 | Blender models that need no importing | All seen working in Studio |
| 21:24 onwards | Painted textures, realistic lighting, furniture and litter, after Mark called the map "robloxy" | Mark hated the litter, so it was removed at 21:47. At 22:13 they rejected the stained walls and hanging lights |
| 22:48 | Clean pale version: cream walls, wall lights, about 60 FPS, every room viewed in Studio | Rejected as "harsh pale lighting" |
| 23:03 | Dark old Siege look | On 25 December, Mark said the graphics pass "lost all its original aura" |

**The version from 23:03 on 24 December** (every room except the telescope deck still looks like this)
- Warm amber pools of light, dark ceilings, dim corners and a warm dusk haze. Weak extra lights stop any wall from going pure black.
- Plain aged plaster with no stains, dark mahogany panelling, dark floorboards, black and cream tiles, and rough stone in the basement.
- Breakable walls are plain dark olive boards, so players can spot them.
- Nothing hangs from the ceilings. Working rooms and stairs have small caged lamps fixed flat to the ceiling.
- Ground lamps shone up the outside walls, like on Consulate. They were removed on 25 December. It had 8,434 parts.

**What's been checked**
- Every room can be reached in a simulated walk. The check lists 6 failures, and all 6 are false alarms on stairs.
- The map file builds, and all 48 room views were looked at in an off-PC preview.

**How to change the map and send it**
1. Edit the source files in `/mnt/project-files/umbra-observatory/`:
   - Rooms, doors, walls and cover: `layout_v3.py` and `layout_v4.py`. Version 4 widens version 3, so both are needed.
   - Wall colours and how it all gets put together: `build_place.py`
   - Overall lighting: `LOOK` in `build_place.py`
   - Trim, furniture, lamps and scenery: `art.py`
   - The outside and the telescope deck: `aura.py`
   - Every other room's stone, plaster, lanterns and light: `inside.py`
   - Things on tables, pictures and rugs: `litter.py` (an old name, there's no litter in it now)
   - Textures: `surfaces.lua`
   - Blender models: `models/make_props.py` for centrepieces, `models/make_dressing.py` for furniture, `models/make_aura.py` for the outside and deck pieces, and `models/make_rocks.py` for rocks. After changing one, run it again and give it the file to write: `props.json`, `dressing.json`, `aura.json` or `rocks.json` in `models/`.
2. Build it: `python build_place.py OUTPUT.rbxlx umbra-live`. This writes a full place file and refreshes the `umbra-live` folder.
3. Check it with `check_v4.py` (layout) and `check_place.py` (walking test).
4. Copy `UmbraObservatory.rbxmx`, `PlaytestControls.client.lua` and `default.project.json` from `umbra-live` into the `umbra-live` folder inside the repo folder on Mark's desktop. Studio picks them up in seconds through Rojo, without taking over the screen. A running playtest has to be restarted.
5. After Studio or the PC restarts, run `start-umbra-live.bat` and connect Rojo on 34873 again.

A new thread has to reinstall the tools first: Python with numpy, scipy, shapely, pillow, embreex and bpy (Blender), plus Luau and Rojo. The checkers and preview tools read their working files from `/tmp/u`, and the texture tool expects Luau in `/tmp/luau`.

**Previewing without Mark's PC:** `tools/rt.py`, `tools/rtnew.py` and `tools/sel.py` draw rooms with textures, lights and shadows, plus sky, haze and glow. `tools/cam.py` draws any viewpoint. `tools/tex.py` makes the textures they need.

**Files in `umbra-observatory/`**
- `Umbra Observatory latest.rbxlx`: the full current map, from 12:05 on 25 December
- `Umbra Observatory v2.rbxlx`: older, from 17:15. `Umbra Observatory.rbxlx` is the first cramped version
- `old-looks/warm-beige-dec25/`: the look just before the original one came back
- `old-looks/grimy-realism/`: the source of the look in Mark's picture, before the clean version
- `old-looks/clean-pale/`: the source of the rejected clean version
- `umbra-live/`: what gets copied to Mark's PC
- `previews/` and the blueprint pictures

**Lessons that will save time**
- Rojo overwrites hand edits inside `UmbraObservatory` while it's connected.
- A service newly added to the Rojo project only works after Disconnect and Connect. The Lighting technology setting is only stored in the place file.
- Blender models and textures are built by a script when Play starts, so they're invisible while editing. Simpler block versions stay underneath for collision and as a fallback.
- A published game needs "Enable Mesh / Image APIs" turned on, or those models and textures won't show.
- Roblox limits how much memory these textures can use. Six full sets at 1024 pixels was too many.
- In Studio, Glass near lamps turns cream, Brick mortar glows, and Roblox's own Fabric and Wood look coarse on small models.
- Full-screen pictures of Mark's desktop look more colourful than the game really is, so don't tune colours from them.
- Studio's MCP server was off on the desktop on 24 December. Roblox's docs show no MCP tool for importing a local model file, so the scripted models are the way around it.
- Ubisoft's official map blueprints are free zip files linked on each map's page on its site.

### Build more game mechanics (24 December, pull request 26, original thread gone)
- **Goal:** make soft walls break like Mark's Siege screenshot, with a ragged hole, a white torn edge, soot and rubble, and no visible columns.
- **Built:** holes are now cut as one jagged outline instead of strips. Explosions add soot, a scorched floor, smoke, broken boards and rubble.
- **Tested in Studio:** two breach charges, rifle fire and a punch, at 60 FPS with no script errors. A frag next to a soft wall was tested later that day and blew a ragged, sooty hole with no errors. Several explosions close together haven't been tested, and Mark hasn't said if the soot looks right.
- **Failed, then fixed:**
  - The first version was slow, so it was made about 4 times lighter, with limits on pieces, soot and debris.
  - Soot smudges ended in a square edge. They now fade out.
  - The PC froze during the first test. The cause isn't proven: Siege was open, another thread was using Studio, and Claude had just taken over the screen.
- **Weak spot:** each explosion takes more computing than the old walls did, so several at once could cause a hitch.

### Build next game mechanics (24 to 25 December, pull requests 27 to 34, thread deleted)

*Carried on in "Continue building game mechanics", further down. That part wins where the two differ.*

**Goal:** turn Testing map 1 into a playable match, then add the menus, gadgets and polish Mark asked for. It all lives in Testing map 1.

**What was built, in order**

| Pull request | What it added | State |
|---|---|---|
| [27](https://github.com/markdanogara-gif/r6-roblox/pull/27) | Bomb rounds with the defuser, teams, real timer and scores. Also fixed barricades, which hadn't built since PR 26 | Merged |
| [28](https://github.com/markdanogara-gif/r6-roblox/pull/28) | Match bots that see, hear, shoot, plant and disable | Merged. Mark: "they r fine for testing" |
| [29](https://github.com/markdanogara-gif/r6-roblox/pull/29) | New bullet holes, shaped arms, wall and player melee, side and loadout menu, clear-the-house drill | Merged |
| [30](https://github.com/markdanogara-gif/r6-roblox/pull/30) | Smaller, instant bullet holes, plus new window and barricade sizes | Merged |
| [31](https://github.com/markdanogara-gif/r6-roblox/pull/31) | Glass that cracks, then shatters into falling shards, with sounds | Merged |
| [32](https://github.com/markdanogara-gif/r6-roblox/pull/32) | Punches and bullets go through a barricade to the glass behind | Merged |
| [33](https://github.com/markdanogara-gif/r6-roblox/pull/33) | 10 new gadgets, drones, cameras and rappelling | Merged |
| [34](https://github.com/markdanogara-gif/r6-roblox/pull/34) | Drone scan and boost, upside down rappel, prone drops ADS, new bomb with red smoke | Merged Dec 25 |

**Bomb rounds**
- Hold F at the "Bomb match" pedestal left of the spawn to start, and again to end early.
- 45 seconds of prep (30 when you attack alone against bots), 3 minutes of action, one life per round, first to 4 wins. Sides swap every 3 rounds.
- Planting and disabling take 7 seconds each. A planted defuser has to last 45 seconds. It drops if the carrier dies, and teammates can pick it up.
- Defenders share 10 reinforcements. Gadgets are limited each round (see PR 35 further down). The map resets each round.
- **Alone:** you face 3 bots, and sides swap every round.
- **For Umbra later:** any map can set its own bomb sites and spawns with parts tagged `BombSite`, `AttackSpawn` and `DefendSpawn`. The details are at the top of `MatchMap.lua`.

**Menu and testing ground**
- After the main menu, this screen picks a side, an operator (one Recruit per side), guns and 2 gadgets. L opens it again.
- Primary is one of 7 guns (see "Model the Siege weapons"). Secondary is the SMG 11 or the Warden P9 pistol.
- The clear-the-house drill has 7 targets on the first floor and 6 on the second. They stand still and don't shoot. It's separate from bomb matches.

**Gadgets** (in the testing ground, and in bomb rounds since PR 35)

| Attackers | Defenders |
|---|---|
| Breach charge, frag and flashbang (from before) | Deployable shield: bulletproof, but explosives destroy it |
| Smoke: a thick cloud for 12 seconds | Nitro cell: sticks where it lands, 4 sets it off |
| Hard breach charge: burns through reinforced walls | Impact grenade: explodes on contact, opens soft walls and hatches |
| Claymore: goes off when a defender crosses its lasers | Barbed wire: halves attackers' speed, two hits clear it |
| Impact EMP: switches off defender electronics for 9 seconds, even through walls | Proximity alarm: beeps when an attacker is within 3 metres |
| | Bulletproof camera: sees through smoke |

- **Cameras and drones:** defenders have six wall cameras. Attackers throw a drone with 6 and drive it from the camera screen on 5. X puts a red ping on every opponent in view, for the whole side.
- **Rappelling:** attackers only, on walls at least 8 studs tall. Pressing Space at a window swings you in, through glass and any barricade.

**Walls, glass and windows**
- About 12 bullets close together open a breach in a soft wall. Fewer only leave holes.
- Glass cracks for 3 bullets and breaks on the 4th. One punch, a vault or an explosion breaks it straight away.
- Crouched eye level is about 2.6 studs. A window sill at 2.75 hid the view and 2.4 shows it.

**The bomb:** modelled in Blender from Mark's two pictures (`references/bomb-chassis-dec24-ref.png` and `bomb-chassis-ingame-dec24-ref.png`). No official size was found online, so it was scaled from a real 55 gallon drum, then made 8% smaller in PR 41. The game builds it by script, so nothing needs importing. The script is `tools/blender/bomb.py`. One stands next to the "Bomb match" sign to look at.

**Failed, then fixed**
- PR 29's bullet holes were too big, and some were late or missing. They're now about half the size and appear as you shoot.
- PR 29's windows were too low and the window barricades were the wrong size. Mark explained the right fit with a picture (`references/window-barricade-dec24-ref.png`).
- Upside down rappelling flipped the view and then levelled it out, which Mark called failed. It now stays upside down until C is pressed again.
- The drone borrowed grenade sounds, which Mark didn't want. It's silent until its own recordings are in.
- Bots killed players in about 3 seconds, so they were made easier.
- Work on the glass stopped halfway because Claude ended its turn too early.

**Not tested in Studio**
- Anything with two real players.
- Planting or disabling at the new bomb in a match.
- Prone dropping ADS, and swinging in through a window while upside down.
- Claymore kills, alarm beeps and what the EMP switches off. These passed in tests outside Studio.
- Bots disabling the player's defuser, and bots being blinded by flashbangs.
- Clearing a whole floor of the drill, vaulting through unbroken glass, and grenades or breach charges next to glass.

**Known gaps**
- The claymore, smoke and hard breach use borrowed sounds. The drone and the hard breach burn are silent. The defuser's sounds are placeholders.
- Both melee swings are Claude's first versions until Mark's videos arrive.
- Studio's output shows "asset 203785492 failed: type does not match". Nobody has traced it yet.
- A published game needs "Enable Mesh / Image APIs" turned on for the guns, operators, arms, bomb, bullet holes and menu background. Simpler versions show without it.

**Lessons that will save time**
- During a playtest the mouse is locked, so normal clicks don't work in the game. Holding the left button down does, so guns fire and gadgets can be placed. Aiming can't be held. Keys work: the arrow keys turn, and Shift+F5 stops.
- Pasting into Studio's command bar opens a "Stop! Only paste code you trust" box, which is Mark's to answer.
- White or light grey smoke turns pure white in this map's light. A grey of about 95 to 115 looks right.
- Colours painted onto Blender models look darker in Studio than in Blender.
- Roblox's websites are blocked for Claude, but Studio's Toolbox can be used to find a sound's id.
- `match-test/run.luau` simulates whole matches. `tests-offline/r6-mock-tests.tgz` tests the gadgets, cameras and rappelling. They use copies of the scripts, so refresh those first. They need lune 0.10.4 in `/tmp/lune`, the Luau tools in `/tmp/luau`, and the files unpacked to `/tmp/agents`.

### Continue Umbra Observatory map (25 December, thread gone)

*Umbra has since been put into the game with guns, breaking walls and rounds. See "Publish the beta with Custom Games", further down.*

**Goal:** finish the leftovers on Umbra, then win back the mood of the first concept pictures.

**Built**
- **Leftovers:** window sills lowered from 2.8 to 2.4 studs, so a crouched player should just see out. Water back in the Cistern, under iron gratings you can walk on. Modelled rocks in the Sea Cave and outside. Bare strips fixed on angled corners all over the map.
- **Outside:** black stone, roof spires, red and amber windows, lanterns, bare trees, and a big red eclipse in a cold blue sky.
- **Telescope deck:** dark stone walls and dome, shiny brass, wall lanterns, bookcases, and red eclipse light through the roof.
- The layout hasn't changed. The map now has 10,670 parts.

**What Mark said**
- They compared the concept pictures (`umbra-outside.png` and `umbra-telescope-deck.png`) with the current map and said the graphics pass "just lost all its original aura". They agreed to redo the outside and the deck first.
- No verdict on the result yet.

**What went wrong**
- **Lighting style:** Studio was set to "Soft", which takes the shine and proper shadows off every lamp. That was a big part of the flat yellow look. "Realistic" fixed it, but the copy opened at 21:18 looked Soft again, so Mark was told how to set and save it.
- Roblox's own dusk sky is olive and its midnight sky is plain black, so Umbra's sky is made of glowing panels, built in `build_place.py`.
- In the first Studio look, the ground was too black, the telescope too yellow and the sky had gaps. All fixed.

**Checked:** the outside and the deck ran in Studio at about 60 FPS and look close to the concept.

**Not checked**
- The other rooms under Realistic lighting, apart from a look at the lobby.
- The Cistern water, the rocks and the new sills in Studio.
- Two small fixes from 24 December: panelling gaps in the Long Gallery and the dark stairs in the Tower Cellar.

**Left to do**
- Redo the other rooms to match, if Mark likes these two.
- The map's build scripts are only in the project files folder. They aren't on GitHub.

### Continue building game mechanics (25 December, pull requests 35 to 38, 41 to 43 and 45 to 47, finished)

**Goal:** keep building Testing map 1 from Mark's lists, with Siege as the reference.

| Pull request | What it added |
|---|---|
| [35](https://github.com/markdanogara-gif/r6-roblox/pull/35) | Gadgets, drones, wall cameras and rappelling in bomb rounds |
| [36](https://github.com/markdanogara-gif/r6-roblox/pull/36) | Bigger holes you can vault through, no more folding, Siege's shield placement |
| [37](https://github.com/markdanogara-gif/r6-roblox/pull/37) | Hard breach charge sits on top of a reinforced wall, and a try at freeing the mouse on menus |
| [38](https://github.com/markdanogara-gif/r6-roblox/pull/38) | Left click places gadgets instead of F |
| [41](https://github.com/markdanogara-gif/r6-roblox/pull/41) | Mark's "Siege pass" list: lean, crouch, prone, ragdolls, head heights, bomb size, progress bar, menus |
| [42](https://github.com/markdanogara-gif/r6-roblox/pull/42), [43](https://github.com/markdanogara-gif/r6-roblox/pull/43) | Arms no longer turn white after placing a shield, and targets don't come back on top of their own body |
| [45](https://github.com/markdanogara-gif/r6-roblox/pull/45), [46](https://github.com/markdanogara-gif/r6-roblox/pull/46), [47](https://github.com/markdanogara-gif/r6-roblox/pull/47) | Sharp 2560 x 1440 menu background |

**How it works now**
- **Upside down rappel:** W goes down the wall and S goes up. Tested in Studio.
- **Gadgets in a round:** 3 breach charges, 1 nitro cell, 1 shield, 1 bulletproof camera, and 2 of everything else. You carry the 2 kinds you picked. Attackers get 2 drones a round and can drive them in prep.
- **Bots** trip claymores and alarms, can be scanned, can't see through smoke, slow down in barbed wire and knock down shields in their way.
- **Breach holes:** the impact grenade hole has a 2.9 stud radius. Aim it at chest height for a hole you can vault. The hard breach cuts a 4.1 stud square.
- **Lean:** the view tilts 7 degrees in about 0.22 seconds, measured from Mark's clip.
- **Prone:** about 0.6 seconds down and 0.7 up. These are Claude's estimates, because no Siege timings are published.
- **Eye and head height:** 4.7 studs standing, 2.65 crouched, 1.25 prone.
- **Deaths:** bodies go limp, drop their gun and stay for 14 seconds (5 since pull request 49).
- **Drone jump:** 1.5 seconds between jumps. The only Siege number found was 3, which the game already had, but Mark asked for shorter.

**Failed, then fixed**
- Claude told Mark a restart would bring in the upside down rappel fix. It didn't, because Rojo was still sending the old script.
- Vaulting never worked through blasted holes, because it caught on trim and dropped into the hollow inside the wall.
- The first fix for the white arms (PR 42) didn't work. PR 43 did, and it was checked twice in Studio.
- The first menu background was a small picture stretched over the whole screen. PR 45's sharp version didn't reach Studio until PRs 46 and 47 fixed how Rojo saw it.

**Seen working in Studio:** drones and limited gadgets in a match, shield placement, both breach holes and vaulting through them, lean tilt, crouch, prone, head heights, bomb size, the shield's progress bar, ragdolls and the Shop tab.

**Not tested in Studio**
- The sharp menu background.
- How smooth lean, crouch and prone feel in motion.
- The bullet sound, the drone jump, the progress bar on other gadgets, and the camera when you die.
- Placing the normal breach charge with left click.
- Rappelling, scanning a bot and most gadgets inside a bomb round.
- Going prone while aiming.

**Open question:** the mouse sticks in the middle of the loadout, settings and free cursor screens when Claude controls the PC. It's probably only that, but Mark hasn't said if it happens to them.

### Build the next game mechanics (25 to 26 December, pull request 49, finished)

*Carried on in "Continue building game mechanics (26 December)", further down. That part wins where the two differ.*

**Goal:** Mark's final stretch list: bring the testing ground up to Siege quality, using Siege as the default reference for all gameplay work. The rule is saved as the skill `siege-reference`.

**Roadmap from Mark**
1. Finish and playtest the list below.
2. Holographic sights, from pictures Mark will send.
3. Downed state (DBNO) and reviving.
4. Put the finished mechanics into Umbra and polish them there.
5. Propose five original attackers and five defenders, each with an ability and speed and armour from 1 to 3.

**In pull request 49**
- **Movement:** new crouch, crawl and vault movement, less crouch jitter, a new knife swing from Mark's clip, and guns that no longer clip into walls.
- **Bodies:** jointed ragdolls that don't block players and disappear after 5 seconds.
- **Weapons:** tracers, new reloads, shotgun head holes and rotates, attachments (loadout page, keys 5 and 6), and remodelled guns and characters.
- **Sound:** each gun has its own shot, mixed from sounds already in the game until the new samples are imported. Smoke, drone and the hard breach burn are silent until sounds are imported. New samples are in `audio/weapons`.
- **Destruction:** new reinforcements whose wooden layer breaks to bare steel, new wall layers, splintered holes and debris.
- **Placing:** no holographic previews. The hard breach takes 2 seconds to place and blows 4 seconds later.

**Tested:** every script runs together in a mock engine away from the PC, with no errors in game code. The tests are in `/mnt/project-files/siege-pass/tests/`. It then ran in Testing map 1 on 26 December at 60 FPS with no script errors: hip fire, reload, knife, stances, vault, ragdolls, breach charges, reinforcing, barricade, drone and a match round. Three faults found there are fixed: reinforcing never finished, sleeves were powder blue, and hands loaded as blocks.

**Not seen in Studio:** aiming down sights, the wooden side of a reinforced wall, smoke, EMP, claymore, barbed wire, alarm, bulletproof camera, the other guns' reloads, and all sound.

**Known gaps**
- Thin vertical seams showed on walls in the offline pictures, but not in Studio.
- The TCSG12 opened a full rotate in only 2 of 4 test runs.
- Other players don't see a reinforcing pose.
- Movement and animation timings are mostly estimates, because YouTube was blocked.
- Mark's wall-hit melee video hasn't arrived.

**Merging:** 49 was merged on 26 December at 13:06, with Mark's yes.

### Create the game's main menu (25 December, pull request 39, only the name is left)

**Goal:** a clean main menu with Umbra behind it.

**How it got here**
- Mark saw three designs and picked the second one's layout on the first one's background. All the designs are on [one page](https://claude.ai/artifact/4UBvKHgmpVCz3FLFCb6Mx2).
- Then Mark asked for a cleaner screen, Locker instead of Loadout, a bigger Play button, a gamemode picker, and the tabs in the middle.

**What's in the game**
- Tabs for Operators, Locker, Shop and Settings, a gamemode picker and a big Play button.
- **Bomb** starts a match. **Testing ground** opens the side and loadout menu, which has a Main menu link back.
- Operators, Locker and Shop are plain pages for now. Settings opens the normal settings.
- Every tab and both gamemodes were clicked through in Studio. Coming back after a finished match, and a second player pressing Play, weren't.

**The name**
- Totality was turned down because it's about the map. Rebar was next, then Mark chose Siegeblox, and then found another Roblox game with that name.
- Mark wants "r6 or siege" in it, but also said "i also could just use the name anyway".
- Claude's suggestions are Rebar Siege (its pick), Hardwall Siege and Breach Siege. It advised against R6, because that's Ubisoft's brand and also the name of Roblox's old avatar type.
- Already taken: RoSiege, Operations: Siege, Siege Mentality, Breachpoint and Project Breach.

**Also done here:** cut the Testing maps down to one file (see section 5).

### Continue the main menu (25 to 26 December, pull requests 48 and 50, finished)

**Goal:** bring back the first card-style menu (design D), with Mark's later changes kept.

- **[PR 48](https://github.com/markdanogara-gif/r6-roblox/pull/48), merged:** top bar, squad boxes and three cards, with Locker, Shop, centred tabs, a bigger Play button, a gamemode picker and the sharp still background. The squad shows friends in your server, and + opens Roblox's invite window.
- **Checked in Studio:** changing gamemode, the Locker card, the Operators page, starting a bomb match, and going into the testing ground and back.
- **[PR 50](https://github.com/markdanogara-gif/r6-roblox/pull/50), merged as part of PR 54:** the wider gamemode button and the brighter Locker gun. It changes only `MainMenu.client.lua`.

### Model the Siege weapons (25 December, pull requests 40 and 44, finished)

**Goal:** better characters and guns, after Mark played the other Siegeblox and said its models "mog the shit out of mine". Mark thinks their own map design and barricades are better than that game's.

**Built**
- **[PR 40](https://github.com/markdanogara-gif/r6-roblox/pull/40):** an attacker and a defender operator, new gloves and sleeves, and remade Ridgeback AR, SMG 11 and Warden P9. Bots and targets use the operators, with slimmer hitboxes to match.
- **[PR 44](https://github.com/markdanogara-gif/r6-roblox/pull/44):** six Siege guns with moving parts. Both sides can pick any of them.

| Gun | Type | Damage | Magazine |
|---|---|---|---|
| M4 | Assault rifle | 44 | 30 |
| R4-C | Assault rifle | 39 | 25 |
| AK-12 | Assault rifle | 45 | 30 |
| F2 | Assault rifle | 37 | 25 |
| M590A1 | Pump shotgun | 48 for each of 8 pellets | 6 |
| TCSG12 | Slug shotgun, one shot per click | 50 (63 before pull request 49) | 10 |

- The models are original, made in Blender and built by script, so nothing needs importing. The makers are in the repo's `tools/models/`.

**Checked in Studio:** all six guns fire and reload at 60 FPS with no errors, and leaning and crouching look right with them. The operators work on the menus, targets and bots.

**Not checked:** aiming down sights with any gun, the pistol in your hands, and how another real player looks.

**Left over**
- The guns shared one rifle sound. Pull request 49 gave each its own mix, and better samples are waiting to be imported.
- Mark joked "bro copied siegeblox" about the new models. Claude offered to change the attacker's camo, helmet and colours if they look too close, and Mark hasn't answered.

**Lessons that will save time**
- A shiny gun finish that nothing on screen is using turns white for good in Studio. `Skin.lua` keeps a tiny speck of each one in view, and only the last three guns used stay shiny, to save memory.
- Head and eye heights are set in three files: `FPControls`, `MechanicsServer` and `Operator`. Change all three together, or hits and heads stop lining up.

### Continue building game mechanics (26 December, pull requests 51 to 53, open)

**Goal:** Mark's list of 26 December, with Siege as the reference. All of it is built and merged.

**[PR 51](https://github.com/markdanogara-gif/r6-roblox/pull/51), the whole list**
- **Sprint and sight:** pulling the trigger ends the sprint, brings the gun up, then fires. The holo sight is remade in black from Mark's picture.
- **Movement and combat:** lower elbow on the knife, gun turned sideways for wall hits, smoother crouch walk, no wall climbing, earlier aiming in a vault, the same hitboxes for players and bots, blood, and the red X on kills only.
- **Drones and cameras:** stairs work like ramps, no bobbing when parked, a progress bar for scanning, a clear picture, and fast drones and throws break glass.
- **Destruction:** floors open onto steel bars, cleaner punch holes, slightly bigger hatches that shotguns can open, the old stud pattern back, reinforcing from a crouch, and breach charges on the back of reinforced walls (1.3 seconds to place).
- **Rappelling:** rope clipped to the belt, sideways running, a feet-first window swing, and rope and boot sounds.
- **Weapons:** Siege's shotgun falloff on the M590A1, slugs and a rifle crosshair on the TCSG12, attachment trade-offs, the F2 trial, and clicking a loadout weapon opens its attachments.
- **Defuser:** a hard case with a keyboard, screen and aerial, planted by hand over 7 seconds. The carrier wears a pack.

**[PR 52](https://github.com/markdanogara-gif/r6-roblox/pull/52) and [PR 53](https://github.com/markdanogara-gif/r6-roblox/pull/53), faults found in Studio and fixed**
- Match bots had sunk into the floor to the waist since the body shape changed on 25 December. They stand, climb stairs and plant again.
- Players could walk through a broken window. Now you have to vault it.
- Blood was too faint to see.
- Planting stopped by itself after about half a second, because the prompt ended up above the screen. The full 7 seconds now runs and wins the round.

**Seen working in Studio:** the loadout click, smoke, crouch walk, wall hits, breach charges on both sides of a reinforced wall (the wood strips, the steel stays), crouched reinforcing, drone scanning and stairs, the red X, a close body shot killing with the M590A1, F2 self-damage, rappelling with the run and window swing, a frag opening the second floor, vaulting a broken window, blood and planting. It ran at 60 FPS with no script errors.

**Estimates, because no Siege figures are published:** rope running and window swing speeds, shotgun cone angles, the size of the attachment trade-offs, hatch size, beam spacing and the timing inside the planting animation.

**Lessons that will save time**
- A Roblox character needs a solid part low enough to find the floor, or it can settle inside it. The offline tests don't show this.
- A hold prompt that leaves the screen ends its own hold, so place it after the camera has moved.
- In a playtest, Studio's Server tab can move bodies by typing a Position, and raising the player's MaxHealth and Health stops bots ending the test.

### Publish the beta with Custom Games (26 December, pull requests 54 and 55, open)

**Goal:** get a private beta out so Mark can play with friends, before finishing the game and advertising it.

**Built in [PR 54](https://github.com/markdanogara-gif/r6-roblox/pull/54)**
- **Umbra in the game**, with everything the mechanics need.
- **Matches:** before each round there's a loadout screen with a vote for the bomb site or a choice of spawn. Friendly fire is on, except in the preparation phase. Dead players spectate in first person, and Tab shows the scoreboard.
- **Custom Games:** each lobby gets its own private server. Friends join by Roblox invite or code. The host can shuffle, kick, pass on the host role, change 14 settings and start the match.
- **Ranked:** solo players and squads share one queue. You can rejoin if you drop out. Leaving counts as a loss. No bots.
- **Career:** saved on Roblox.
- **Clear House** opens a server of your own if somebody else is around.
- Pings only reach your own team. The health bar and gun sway no longer change with frame rate.

**[PR 55](https://github.com/markdanogara-gif/r6-roblox/pull/55)** took Umbra out of the live Rojo sync, because it froze Studio's plugin.

**Tested:** 152 checks on rules, ranks and career and 63 on pretend servers passed outside Studio. In Studio the menu, lobby, team swap, Umbra on both sides against bots, round scoring, rappelling and Clear House all worked at 60 FPS.

**About 120 FPS, which Mark asked about:** each player sets Maximum Frame Rate in Roblox's own settings, and a game can't set it for them. Whether this game reaches 120 hasn't been measured.

## 7. Current controls (all rebindable except WASD)

| Key | Action | Key | Action |
|---|---|---|---|
| Left / right click | Fire, or hold to set up a gadget / aim | C / Ctrl | Crouch / prone |
| R / B / I | Reload / fire mode / inspect | W + tap Shift | Sprint |
| 1, 2 or wheel | Primary / secondary gun | Hold Alt | Slow walk |
| 3 | Placed gadget out, or detonate | Q / E | Lean |
| 4 | Detonate | Space | Vault, or hold at an outside wall to rappel |
| Hold F | Reinforce, barricade, pick things up, plant or disable the defuser, start a match | V | Melee |
| Hold X | Frag or other thrown gadget (frags cook while held) | Z | Ping |
| Middle click | Flashbang, or your second gadget | 5 / 6 | Cameras and drones / throw a drone |
| L | Side and loadout menu | T | Show or hide target markers |
| M | Free cursor | P | Settings |
| Hold Tab | Scoreboard in a match | | |

- **On a rope:** W and S climb, A and D go sideways, Shift with A or D runs along the wall, C turns you upside down until you press it again. Upside down, W goes up the screen, which is down the wall.
- **On a drone:** WASD drives, hold Shift boosts, Space hops, hold X for about a second to scan.
- **On the camera screen:** Q and E change view. X scans, and Z pings.

**The old standalone Umbra file has its own simple test controls.** In the game, Umbra uses the controls above. In the old file: Shift sprints, T jumps to the next room (about 50 stops), and M frees the cursor. Jumping is off. The minimap, floor and room name are at the top left, and the FPS is at the bottom left. The textures take about 25 seconds to appear after pressing Play.

## 8. Settings worth knowing

| What | Where | Now |
|---|---|---|
| Soot darkness and spread | `D.SOOT` in `Destruction.lua` | Front 0.8, Back 0.4, Reach 0.95 |
| Rubble amount and time | `D.RUBBLE` in `Destruction.lua` | 16 shards, 9 boards, 20 s |
| Breach hole size | `D.Blast(pos, 3.6, ...)` in `MechanicsServer.server.lua` | 3.6 studs |
| Impact and hard breach hole size | `Hole` in `Gd.INFO`, `Guns/Gadgets.lua` | 2.9 radius, and 2.05 (half the square's width) |
| Lean tilt | `VIEW_ROLL`, `GUN_ROLL` in `FPControls.client.lua` | 7 degrees, and 11 more for the gun |
| Game name on the menu | `NAME` in `MainMenu.client.lua` | SIEGEBLOX |
| Punch hole size | `MELEE_HOLE` in `Destruction.lua` | 0.16 |
| Barricade strength | `D.BARRICADE` in `Destruction.lua` | 12 slats, 3 melee hits or about 20 bullets |
| Throw distance and fuse | `G.SPEED`, `G.FUSE` in `Grenade.lua` | 78, 3.5 s |
| Gun damage and recoil | `Guns/Config.lua` | Ridgeback 40, SMG 11 27, pistol 45. The six Siege guns are in section 6 |
| Walk, sprint, lean, FOV, sensitivity | P menu in the game | Walk 12, sprint 18 |
| Bullets to open a soft wall | `D.SOFT.BulletsPerHole` in `Destruction.lua` | 12 within 0.55 studs |
| Bullets to break glass | `D.GLASS` in `Destruction.lua` | 4 |
| Round times, scores, limits and bot count | `M.CFG` in `MatchRules.lua` | 20 s to pick a loadout, 45 s prep, 3 min action, 45 s defuser, 6 rounds then overtime |
| Custom game settings | `Modes.SETTINGS` in `Modes.lua` | 14 settings the host can change |
| F2 recoil trial | `Slam` under `F2` in `Guns/Config.lua` | The old numbers are written next to it, for undoing the trial |
| Shotgun spread and falloff | `M590A1` in `Guns/Config.lua` | 4.8 degrees from the hip, 2.9 aiming. Full damage to 5 m, 75% to 10 m, 45% from 13 m |
| How good the bots are | `M.BOT` in `MatchRules.lua` | 14 damage, 0.7 to 1.2 s reaction |
| Gadget timers, ranges and damage | `Gd.INFO` in `Guns/Gadgets.lua` | Smoke 12 s and 7.4 studs tall, EMP 9 s, drone 13 (20 with boost), drone jump every 1.5 s |
| Which guns, operators and gadgets can be picked | `Loadouts.lua` | 7 primaries, 2 secondaries, 7 attacker and 6 defender gadgets, 2 slots |
| Melee timings and poses | `Guns/Melee.lua` | Knife measured from Mark's clip. Wall hit is still a first version |
| Umbra: overall light, haze and colour | `LOOK` in `build_place.py` | Ambient 42, 42, 46. Exposure 0.1, contrast 0.14, saturation -0.1 |
| Umbra: lamps and furniture | `art.py`, and `aura.py` for the outside and deck | 619 lights in all |
| Umbra: wall, floor and wood textures | `surfaces.lua`, colours in `models/finishes.json` | Plain aged plaster, dark mahogany, dark boards |

## 9. Where files are

In the project files folder (`/mnt/project-files/`):
- `references/`: Mark's reference pictures
- `models/`: Blender models (frag, flashbang, SMG 11, breach charge, bomb), and pictures of the new operators in `operators-dec25/`
- `siege-pass/`: pictures from stage 1 (pull request 49). `siege-pass/tests/` is the newest set of tests that run the game's scripts without Studio
- `references/sights/`, `references/defuser/` and `references/dec26-planks-ref.png`: pictures behind the 26 December list
- `references/knife/`: Mark's knife clip and stills
- `siege-weapons/`: pictures of the six Siege guns
- `main-menu/`: the menu designs, and the scene for the sharp background in `render-sharp/`
- `testing-map-backups/`: copies of both desktop Testing map files from 25 December
- `audio/originals/`: Mark's recordings. The cut-up versions are in the repo's `audio/cues`
- `umbra-observatory/`: the map's layout, build scripts and place files. `build_game.py` makes the version in the game. The full file list is in the Umbra part of section 6
- `summit-station/`: floor plans, the gondola model and the old spec
- `references/gadgets/`: Mark's 11 gadget pictures, one file each
- `match-test/` and `tests-offline/`: older offline tests
- `wall-test/`: a picture of the new wall hole, the old wall scripts and offline test scripts

In the GitHub repo:
- `maps/Umbra.rbxm`: the finished Umbra model to import into the place
- `tools/tests/rules.luau` and `tools/tests/servers.luau`: checks on rounds, ranks, career, lobbies and queues
- `audio/cues` and `audio/weapons`: sounds still to import

The project's saved notes hold more technical detail on guns, HUD, sounds, Rojo and each map.

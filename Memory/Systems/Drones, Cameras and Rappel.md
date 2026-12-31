# Drones, Cameras and Rappel

Scripts: `CameraClient`, `GadgetServer`, `RappelClient`, `RappelServer`, `Guns/RopeKit.lua`.

**Drones** (attackers)
- Titch has two extra laser drones, counted and picked up separately. Standard drones cannot zap. Left click, controller X or RT fires on your own laser feed. Each drone recharges up to two shots at one per three seconds.
- Two standard drones a round. In Custom and Ranked prep, MatchServer deploys one near the building, ahead of each attacker's chosen spawn, through Gadgets.prepDrone. CameraClient opens the owner's feed, leaving one spare. Attackers can't leave the drone's view until Action (player attribute DroneLock, set by MatchServer). Until 5 s before Action (an estimate, `DEPLOY` in MatchServer) their bodies, and attacking bots', wait 120 studs under the map. With every drone lost they see static. 6 throws one, 5 opens the screen. Training stays manual.
- Speed 13, or 20 with Shift. Space hops, every 1.5 s. The only published Siege figure found was 3 s, but Mark asked for shorter.
- Hold X about a second to scan. It puts a red ping on every opponent in view for the whole side.
- Destroying your own or a teammate's drone costs 10, shown as "Team Gadget". It never counts as friendly fire.
- Shooting an enemy drone gives +10, the same as a camera (an estimate). The shooter's own screen says it hit; `Gadgets.shotDrone` checks the drone was on that line within the last 0.8 s. Other people's drones are played back smoothly, about 0.1 s late, by the attribute At (GadgetClient).
- Stairs act as ramps. No bobbing when parked, no FOV change when sprinting. A fast drone breaks glass.

**Cameras** (defenders)
- Umbra has an outdoor pole camera covering each approach, using the same feeds and damage handling as wall cameras.
- Wall cameras on 5, Q and E change view, X scans, Z pings.

**Rappel** (attackers)
- Only outside walls at least 8 studs tall. Hold Space at the wall, or at a roof edge.
- The rope is clipped to the belt and stays vertical, never diagonal.
- W and S climb, A and D go sideways, Shift runs along the wall.
- C turns you upside down until pressed again. Then W goes down the wall and S goes up. The view must stay upside down: an early version levelled out, and Mark called it failed.
- Upside down at the roof edge, there's an animated roll onto the roof.
- Space at a window swings you in feet first, through glass and any barricade.

**Estimates:** rope running, window swing and roof roll speeds.

Players once climbed plain walls because Roblox's own Climbing state was on, not because of the vault.

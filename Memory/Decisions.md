# Decisions

Newest first. Only choices that would be costly to undo or easy to repeat by mistake. If one replaces another, edit the old line.

| Date | Decision | Why |
|---|---|---|
| 27 Dec | Shared memory lives in `Memory/`. The handoff is archived | One 74 KB file cost too much to load |
| 27 Dec | Name is "SiegeBlox: Operation Eclipse", private and invite only | Mark's pick. Earlier they wanted a name with "r6" or "siege" so people find it, and had turned down names about the map |
| 27 Dec | Low furniture is 2.35 studs, just under a crouched eye | Mark wants headglitch cover |
| 27 Dec | Own eye height went back to 4.7. Others keep their bulk and are drawn slightly taller | Raising everyone only made doorways feel low |
| 27 Dec | Clear House is played in Umbra, and door nameplates are gone | Mark asked |
| 27 Dec | FPS work must not cost graphics. Mark runs the FPS tests | Mark's words |
| 26 Dec | Every Umbra room gets the telescope deck's look. Bombs stand against a wall or structure | Mark asked |
| 26 Dec | Smoke grenades silent, no zip or backpack sounds, no backpack on attackers | Mark never asked for them |
| 26 Dec | Mark's 16 gadget recordings are parked | They were slowing down the changes Mark wanted to test |
| 26 Dec | Launch with Ranked, Clear House and Custom Games only. Ranked is the only public queue | Short queues. Custom Games come first, for friends |
| 26 Dec | Umbra stays out of the live Rojo sync | Its 12,626 objects froze the plugin |
| 26 Dec | The F2's self-hurting recoil is a trial on that gun only | Mark's experiment. Undo steps are in `Guns/Config.lua` |
| 25 Dec | Siege is the default reference for every gameplay change | Mark's permanent rule |
| 25 Dec | Lean tilts the whole screen. Replaces "the screen stays level" | Mark's Siege clip |
| 25 Dec | Holes are irregular and splintered. Replaces "clean holes" | Mark asked |
| 25 Dec | Menu is the card layout (design D) with a still Umbra picture | Mark dropped the pared-back version |
| 25 Dec | Left click sets up gadgets, not F. No holograms, no folding hard breach or shield | Mark asked |
| 25 Dec | One Testing map file only | Mark dislikes several copies |
| 24 Dec | Umbra replaces Summit Station as the playable map | Mark found Summit "not exactly playable" |
| 24 Dec | Models are built by script at run time (EditableMesh) | Mark doesn't want to import models by hand |
| 24 Dec | Walls are cut as jagged outlines, not strips | Strips showed as columns |
| 21 Dec | Minimap is a ViewportFrame | A CanvasGroup drew lines all over the screen |
| 20 Dec | Frag cooking stays on | It was once turned off by misreading a request |
| 19 Dec | No jumping, anywhere | Mark's rule |

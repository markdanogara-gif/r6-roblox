# Performance

**Mark's goal:** at least 120 FPS with no loss of graphics. Mark runs the F7 test, so don't run it on their PC.

Local graphics slider changes background tree density and lamp shadows. Low disables lamp shadows, Medium limits them to 42 studs, High keeps authored lamp shadows. No live comparison of the new settings yet.

**Measured in Studio on the desktop, 27 December**
- Outside at the beach start: 121 FPS before pull request 66, 137 with other bodies frozen.
- Sea Cave: 75 to 85. With no shadows from the wall lamps, 129. That's the open problem indoors.
- The processor is the limit, not the graphics card. Redrawing shadows is the biggest item.

**What costs**
- Roblox redraws a lamp's shadows whenever any part moves in its range, even one with CastShadow off. So bodies moving near lamps cost, not the number of lamps.
- Showing shadows on fewer lamps, or turning wall lamps into spots, didn't help in the Sea Cave.
- Not tested: hiding your own gun and body.
- Code that loops over nearby parts costs far more in Umbra than in the test house.

**Done:** unseen people are posed 4 times a second while still (66). Lamps you can't see are off (62, `Guns/LampSight.lua`, `UmbraLamps.lua`).

> After any change to Umbra's walls, floors or lamps, rerun `tools/umbra/lamps.py`. Otherwise the Output shows a "LampSight" warning and all lamps stay on.

Pull request 66 came after these numbers and hasn't been measured.

**Tools:** stand still and press F7 for about a minute, then F9 for the `[cost]` lines. F8 prints `[even]` lines. An average FPS hides hitches and jitter.

**Limits**
- Each PC player sets Maximum Frame Rate in Roblox's own settings (60 by default, up to 240). A game can't set it. Consoles are reported locked at 60, unconfirmed by Roblox.
- "60 FPS" in older notes may just be that default cap.

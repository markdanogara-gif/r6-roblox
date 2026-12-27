# Barricades and Glass

Scripts: `Destruction.lua` (`D.BARRICADE`, `D.GLASS`), `GlassClient`, `Guns/GlassArt.lua`.

**Barricade**
- 2.2 s to build with 4 staples, 1.5 s to tear down with a crowbar, from the builder's side.
- 12 slats. 3 melee hits or about 20 bullets clear it.
- The X is painted on both sides. Yellow strips and bolts are only on the builder's side (`docs/references/hatch-cover-ref.jpg`).
- Only the wood that's left blocks you. There's no invisible blocker. Door barricades have a gap grenades roll through.

**Windows**
- Window barricades are the same size as door ones and hang down past the sill.
- The sill sits level with the bottom edge of the bottom buckle (`window-barricade-dec24-ref.jpg`).
- A crouched player should just see out of the bottom slit. A sill at 2.4 studs works, 2.75 hid the view.

**Glass**
- Cracks for 3 bullets and breaks on the 4th. One punch, a vault or an explosion breaks it at once, even through the middle of a barricade.
- It falls as shards, with sound.

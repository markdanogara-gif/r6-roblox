# Barricades and Glass

Scripts: `Destruction.lua` (`D.BARRICADE`, `D.GLASS`), `GlassClient`, `Guns/GlassArt.lua`.

**Barricade**
- Umbra marks exterior glass and doors with InteriorSide (+1 or -1 along local Z toward the room). MechanicsServer builds normal removable barricades synchronously during reset before Pick. All 26 windows and 18 exterior doors including 3 wide entries start covered. All 63 interior door slots start clear.
- Hold F or X for 0.32 s to start, then 2.2 s to build with 4 staples. Removal takes 1.5 s with a crowbar from the builder's side, defenders only.
- 12 slats. 3 melee hits or about 20 bullets clear it. The 2nd melee hit opens a hole you can vault through (Mark), leaving slats at the bottom and top. A swing through a hole already made still counts on that barricade (`D.BarricadeAcross`).
- Both faces have one painted X on narrow openings and two side by side at 7 studs or wider. Yellow strips and bolts are only on the builder's side (`docs/references/hatch-cover-ref.jpg`).
- Only the wood that's left blocks you. There's no invisible blocker. Door barricades leave at least 0.68 studs before slat overlap for drone and grenade clearance. Crag clears the full barricade with one hammer strike.

**Windows**
- Window barricades are the same size as door ones and hang down past the sill.
- The sill sits level with the bottom edge of the bottom buckle (`window-barricade-dec24-ref.jpg`).
- A crouched player should just see out of the bottom slit. A sill at 2.4 studs works, 2.75 hid the view.

**Glass**
- Cracks for 3 bullets and breaks on the 4th. One punch, a vault or an explosion breaks it at once, even through the middle of a barricade.
- It falls as shards, with sound.

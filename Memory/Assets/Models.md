# Models

Guns, operators, gloves, gadgets, the bomb and Umbra's furniture are original. Python makes them, they're stored as text in `Guns/Skins` or `*Mesh*.lua`, and each client builds them with EditableMesh. Nothing needs importing.

| What | Made by |
|---|---|
| Guns, hands, operators, knife, attachments, wall plate | `tools/models` |
| Bomb, defuser, breach charge, grenades | `tools/blender` |
| Arms | `tools/meshes/arms.py` |
| Defender SMGs and optics | Codex branch, see [[Operators]] |
| Umbra's props | `tools/umbra/models`, see [[Umbra Build]] |

- **A published game needs "Allow Mesh / Image APIs"** or simpler fallbacks show. See [[Publishing]].
- Blender runs away from the PC through the `bpy` package.
- Frag, flashbang and SMG 11 also have imported meshes in the place. The breach charge mesh (`models/breach-charge.fbx`) wasn't in the 24 December place, so its part-built version shows.
- Colours painted on Blender models look darker in Studio. Raising them to the power 0.8 matched.
- A textured mesh without a SurfaceAppearance looks like shiny plastic close up.
- Live EditableImages use up a limited memory budget.

**Real guns behind the Siege versions** (imfdb.org): AK-12 2012 prototype, FAMAS F1, M4A1 Block II with RIS II, Remington R4-C, Mossberg 590A1, Akdal MKA 1919 (TCSG12).

Mark joked the new attacker copied the other Siegeblox. Changing camo, helmet and colours is on offer.

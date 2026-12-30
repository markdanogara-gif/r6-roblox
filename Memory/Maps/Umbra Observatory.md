# Umbra Observatory

The beta's one map: a black stone observatory on a sea cliff under a red eclipse. Original, and Mark likes the concept, so keep it. To change it, see [[Umbra Build]].

The three attacker approaches have 14-stud high breakwaters, longer returns, offset concrete wings, planted cover and pole cameras 19.2 studs above local ground. MapLook loads UmbraLandscape on the client. It replaces the fallback sky panels, bare pines and ball crowns with a gradient dome, layered ridges, wooded banks and varying fir meshes in 96 uneven stands. Keep the original collision trunks. The enclosed range is at X 600, with respawning targets at 5, 10, 15 and 30 metres. Geometry lives in build_game.py, deployment and targets in TestGround.

**Layout:** basement, ground and top floors in the main building. A tower joins by a sky bridge (top), a drain tunnel (basement) and the courtyard. In the middle is a round hall with a giant brass telescope, a curved stair and an open ring.

| Floor | Bomb sites (A / B) | Other rooms |
|---|---|---|
| Top | Director's Office / Chart Room, Control Room / Signal Room | Hidden Study, Long Gallery, Dormitory, Washroom, Relay Closet, landings, Sky Bridge, Tower Top, Telescope Deck, balcony, terrace, roof decks |
| Ground | Optics Lab / Mirror Workshop | Lobby, Porter, Archive, Map Closet, Cloakroom, Dining Hall, Kitchen, Pantry, Boot Room, North Gallery, halls, Dark Room, Tool Cage, Loading Bay, Transit Tower, Rotunda |
| Basement | Boiler Room / Cistern | Tunnels, Coal Chute, Filter Room, Battery Vault, Sea Cave, Long Drain, Tower Cellar, Pendulum Pit |

Attackers start at Cliff Road, Old Jetty or Pine Ridge, 9 to 15 seconds' sprint from a site.

**What Mark wants**
- 2 or 3 floors that don't overlay each other. Rooms with lots of corners and stubs to hold angles from.
- Not cramped: wide halls, rooms and stairs, some cover, no rooms full of boxes.
- Dark and gritty with soft light, but never dark enough to be a disadvantage. Old Siege lighting, not modern.
- Realistic and furnished, with rooms that blend together. Every room follows the telescope deck's look.
- Low furniture works as headglitch cover: you see just over it from a crouch, and an opponent sees only your head. It stops at about 2.2 to 2.35 studs (`COVER` in `tools/umbra/art.py`), under the crouched eyes at 2.65 and above 2.1, where a crouched body starts to show. If the crouch height changes, change `COVER` too. Shelves, lockers and racks stay full height.
- No nameplates over doors, stains, floor litter, hanging lights, pale lighting or striped wallpaper.

**References:** `docs/references/umbra-look-dec24-ref.jpg`, `old-siege-lighting-dec24-ref.jpg`, concept pictures in `tools/umbra/pictures`.

**Checked in Studio:** the outside, the deck, the lobby, the Director's Office and part of the basement. 20 extra breakable inside walls were our choice, and Mark hasn't commented.

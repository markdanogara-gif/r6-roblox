# Audio

All cues go through `src/shared/Sfx.lua`: one cue per game event, loaded at the start. Guns use `Guns/GunSound.lua`.

**Rules**
- Never replace sounds Mark provided unless they ask. Trim, never speed up.
- Gadgets don't borrow grenade sounds. Bullets hitting walls use only the fifth splinter sound.
- Smoke grenades are muted. No zip or backpack sounds.

**Where**
- `audio/cues`: Mark's recordings cut into stages (`cues.json` has the cut points). `audio/originals` has the two barricade ones. The other originals are in the Claude project's files.
- `audio/weapons`: made gun, reload, knife, drone and defuser samples. Not imported yet, so stand-ins from Roblox's library play.
- `tools/cut_audio_cues.py`, `make_weapon_audio.py`, `measure_audio.py`.

**Parked:** Mark's 16 gadget recordings are uploaded to their Roblox account but not used. `docs/paused/recordings-wiring.patch` has the ids and code. It was made before smoke was muted, so it may not apply cleanly. Leave it until Mark asks.

**Importing:** Mark must certify the rights to each upload. Then find the ids yourself in Studio's Toolbox or Asset Manager (short searches work best). Studio's file box takes about 260 characters.

**Traps**
- Server-made Sounds load late, which made early clanks late and out of order. Use cues.
- Claude's placeholder clanks were once mistaken for Mark's recordings. Label placeholders clearly.
- Mark thinks their barricade recordings are poor and may redo them. The first 1.3 s of the build one is footsteps, cut out.
- One flashbang bounce never showed up in the uploads. The other two cover it.

SfxClient adjusts other players’ positional Running sounds at 10 Hz. Estimated 18–54 studs by speed, with attenuation and EQ through solid cover. No pathfinding through openings.

TeamChat uses AudioDeviceInput allowlists by HUDTeam or practice TestSide, client output and Roblox mic toggle. Keep EnableDefaultVoice off and UseAudioApi enabled. Live isolation unverified.

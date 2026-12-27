# Instructions for AI agents (ChatGPT, Codex, Claude)

A Siege-style first-person breach-and-defend game for Roblox, made by Mark. The scripts here sync into Roblox Studio with Rojo. The beta, "Siegeblox Beta", is private.

**Before your first change, read sections 0 to 5 of `docs/handoff.md`.** They hold the current state, the open work, the full game rules and the setup. Section 6 is history: look things up in it when needed. Section 0 is the newest and wins over everything else, then sections 2 to 5. It was written on 26 December 2026 for Claude, so check anything that may have changed.

## Where things are

| Path | What |
| --- | --- |
| `src/server`, `src/client`, `src/shared` | The game's scripts |
| `default.project.json` | Which scripts Rojo syncs. A new script needs an entry here |
| `maps/Umbra.rbxm` | The finished map, imported into the place by hand |
| `tools/umbra` | The Python that builds the map, plus concept pictures. Needs `shapely` and `numpy`. `python tools/umbra/build_game.py out.rbxmx` |
| `src/shared/Guns/UmbraLamps.lua` | Which of Umbra's lamps can be seen from where. Made by `tools/umbra/lamps.py`: run that again after any change to Umbra's walls, floors or lamps |
| `tools/models`, `tools/meshes`, `tools/blender` | Scripts that make the guns, characters and gadgets |
| `tools/tests` | Checks that run without Studio: `lune run tools/tests/rules.luau` and `lune run tools/tests/servers.luau` |
| `docs/references` | Mark's reference pictures. Look here before building anything visual |
| `docs/handoff.md` | State, rules, setup and history |

The handoff names `/mnt/project-files/...` paths. That folder belongs to the Claude project and can't be reached from here. Its references are in `docs/references` as JPGs (names are the same, `.png` became `.jpg`) and the Umbra build files are in `tools/umbra`. Mark's knife clip, the older offline tests and some preview pictures were not copied.

## Rules that are easy to break

- Rainbow Six Siege is the default reference for every gameplay change unless Mark says otherwise. Look up the real behaviour, timings and sizes first, and say which numbers are estimates. 1 metre is 3.25 studs.
- All models, sounds, textures and names must be original. Never copy Ubisoft's files or another Roblox game's.
- Players never jump. Space vaults.
- Only defenders barricade and reinforce. Only attackers rappel and use drones.
- Never replace sounds Mark provided unless they ask.
- Keep existing mechanics working, and make only the change that was asked for.
- Edit scripts in this repo, never in Studio: Rojo overwrites Studio's copy.
- Maps, parts and models live only in the place file, so changes to those are made in Studio and saved there.
- Keep one Testing map file. Never save another copy.

## Working with Mark

- Work on a branch and open a pull request. Ask before merging, and before publishing to Roblox.
- Only say something works if it was seen working. Otherwise say what was tested and how.
- Never ask Mark for asset ids or to import models by hand if a tool can do it.
- Do as much as possible away from Studio, then do the Studio checks in one short session.
- Keep replies short and plain.

## Two assistants, one project

Claude works on this repo too. Only one assistant should change scripts or use Studio at a time. Pull `main` before starting, and check for open pull requests. When you finish a piece of work, update sections 0, 2 and 3 of `docs/handoff.md` in the same pull request, so the other one can pick it up.

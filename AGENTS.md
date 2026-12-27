# Instructions for Claude and Codex

A Siege-style first-person breach-and-defend game for Roblox, made by Mark. Scripts here sync into Studio with Rojo. `CLAUDE.md` imports this file, so both assistants follow the same rules.

## Shared memory

Project knowledge lives in `Memory/`, an Obsidian vault both assistants read and write. It replaces the old handoff.

**Reading: as little as the task needs**
- Simple question: answer directly, without opening memory or exploring the repo.
- Project work: read `Memory/Index.md`, then only the notes for that task. Read `Memory/Systems/Game Rules.md` before changing gameplay.
- Continuing or choosing work: also `Memory/Current State.md` and `Memory/Tasks.md`.
- Search with `rg` before opening files, and read the part you need. Don't reread unchanged files.
- Never load the whole vault, `Memory/Archive/` or `Memory/Session Logs/` on your own. Search them only when a note isn't enough.
- Keep command output short. Skip tool calls and web research the task doesn't need. Gameplay changes do need Siege research.

**Writing: without being asked, after meaningful work**
- In the same branch, update only the notes that changed, plus `Tasks.md`, and `Current State.md` or `Decisions.md` (with the reason) if they're affected.
- Replace outdated facts, don't add a diary. Leave enough for the other assistant to continue without your chat.
- Nothing for simple questions or small talk. More in `Memory/Workflows/Memory Upkeep.md`.

## Rules that are easy to break

- Rainbow Six Siege is the default reference for every gameplay change unless Mark says otherwise. Look up the real behaviour, timings and sizes first, and say which numbers are estimates. 1 metre is 3.25 studs.
- All models, sounds, textures and names must be original. Never copy Ubisoft's files or another Roblox game's.
- Players never jump. Space vaults.
- Only defenders barricade and reinforce. Only attackers rappel and use drones.
- Never replace sounds Mark provided unless they ask.
- Keep existing mechanics working, and make only the change that was asked for.
- Edit scripts in this repo, never in Studio: Rojo overwrites Studio's copy. A new script needs an entry in `default.project.json`.
- Maps, parts and models live only in the place file, so change and save those in Studio. Umbra is the exception: it's built by `tools/umbra` and imported from `maps/Umbra.rbxm`.
- Keep one Testing map file. Never save another copy.

## Working with Mark

- Work on a branch and open a pull request. Ask before each merge, and before publishing to Roblox.
- Only say something works if it was seen working. Otherwise say what was tested and how.
- Never ask Mark for asset ids, or to import models by hand if a tool can do it.
- Do as much as possible away from Studio, then do the Studio checks in one short session.
- Keep replies short and plain, unless they ask for detail.
- Only one assistant changes scripts or uses Studio at a time. Fetch first, and check for open pull requests and the other assistant's branches.

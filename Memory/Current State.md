# Current State

Checked 27 December 2026 against GitHub, the code and the notes. Replace lines here, don't add a diary.

**Goal:** the best Siege-style game on Roblox. First person, breach and defend, destructible walls, original art, maps and models.

| Part | State |
|---|---|
| Release | "SiegeBlox: Operation Eclipse", private and invite only, version 6, published 27 Dec at 13:41 with everything on `main`. See [[Publishing]] |
| `main` | Pull requests 1 to 68 merged |
| Modes | Ranked, Clear House, Custom Games and Career. Tried only alone or with bots, never with a second real player. See [[Modes and Ranked]] |
| Mechanics | Mark's 26 Dec lists are built and merged, including downed and revive |
| Umbra Observatory | The beta's one map. Clear House is played in it too (`Modes.HOME`) |
| Test House | Same place file, still in Custom Games |
| Summit Station | Parked |

**Unmerged: `codex/umbra-operators`.** Ten operators, three defender SMGs, new optics and a reworked F2, built by Codex. It has no pull request. See [[Operators]]. Don't redo it, and don't merge it without Mark's yes.

**The desktop clone was on that Codex branch** on 27 Dec, with four local merges of `main` that GitHub doesn't have. Rojo serves whichever branch is checked out, so Studio, and whatever was in it at the last publish, can include the operators. Switching the clone to `main` would take them out of Studio. Don't switch it or push from it without asking Mark. See [[Git and Rojo]].

Next work: [[Tasks]].

Controller support is on `codex/controller-binds` against main. The local `codex/controller-studio` branch combines it with the existing operator and Umbra changes for Rojo. See [[Controls]].

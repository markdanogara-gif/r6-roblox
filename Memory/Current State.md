# Current State

Checked 27 December 2026 against GitHub, the code and the notes. Replace lines here, don't add a diary.

**Goal:** the best Siege-style game on Roblox. First person, breach and defend, destructible walls, original art, maps and models.

| Part | State |
|---|---|
| Release | SiegeBlox: Operation Eclipse published Dec 30 at 2:53 PM (blood removed and downed players protected) from local codex/controller-studio including Umbra. Console enabled. Still private pending audience disclosures. See [[Publishing]] |
| `main` | Pull requests 1 to 68 merged |
| Modes | Ranked, Clear House, Custom Games and Career. Custom and Ranked attackers start on drones. Career has a separate Custom friends leaderboard. Tried only alone or with bots, never with a second real player. See [[Modes and Ranked]] |
| Mechanics | Mark's 26 Dec lists are built and merged, including downed and revive |
| Umbra Observatory | The beta's one map. Clear House and its optional shooting range use Umbra (`Modes.HOME`) |
| Map startup | Cloud draft opens on Umbra under the eclipse. Test House removed. Keep the updated MechanicsServer with this place. PR branch `codex/umbra-start` excludes operators. Local `codex/umbra-start-studio` includes the existing operator work for Rojo. |
| Summit Station | Parked |

**Unmerged: `codex/umbra-operators`.** Ten operators, three defender SMGs, new optics and a reworked F2, built by Codex. It has no pull request. See [[Operators]]. Don't redo it, and don't merge it without Mark's yes.

**The desktop clone was on that Codex branch** on 27 Dec, with four local merges of `main` that GitHub doesn't have. Rojo serves whichever branch is checked out, so Studio, and whatever was in it at the last publish, can include the operators. Switching the clone to `main` would take them out of Studio. Don't switch it or push from it without asking Mark. See [[Git and Rojo]].

Next work: [[Tasks]].

Controller support is on `codex/controller-binds` against main. The local `codex/controller-studio` branch includes 18 operators, a client-side Umbra mountain and forest panorama, automatic exterior barricades, breakable decor, book and paper effects, equip-first abilities, rechargeable laser drones, a lower-right ability meter and team chat. Edit synced via Rojo. Draft save pending while Play runs. See [[Controls]].

Umbra approach update and exterior doorway/window metadata imported into Studio Edit. Patch P90 loaded as MeshParts and graphics bloom changed in a client test. See [[Tasks]] for checks still needed.

# Modes and Ranked

Mark's rules from 26 December. Scripts: `Modes.lua`, `Ranks.lua`, `LobbyServer`, `RankedServer`, `Matchmaker.lua`, `Career.lua`, `Travel.lua`, `LobbyPage.lua`, `CareerPage.lua`.

**Launch modes:** Ranked, Clear House and Custom Games only. Ranked is the only public matchmaking. Custom Games come first, because the beta is for friends. Team Deathmatch may come later.

**Custom Games**
- Up to ten people, spectators included, each lobby on its own private server. Friends join by Roblox invite or a six-character code.
- The host can shuffle, kick, pass on the role, change 14 settings (`Modes.SETTINGS`) and start by hand.
- With bots Off and an empty team, rounds end at once.

**Ranked**
- Sides swap after three rounds, up to six normal rounds, overtime ends 5–3 or 5–4.
- Five placements from a hidden Copper V: +200 RP for a win, −100 for a loss. Then +50 and −30. A division is 100 RP.
- Solo players and squads share one queue. Rejoining works, and leaving counts as a loss. No bots.

**Career:** only Ranked counts. Season K/D, games, wins and losses, all-time kills and deaths, the five most-played operators per side, and the last 10 matches. All saved (DataStore).

**Clear House:** a drill apart from live matches, like Siege's. In Umbra you start outside and clear 22 targets: first floor, second floor, then basement. They don't shoot. Walls are rebuilt between runs. It opens a server of your own if someone else is around.

Lobbies between servers, queues and invites can't run in Studio. See [[Testing]].

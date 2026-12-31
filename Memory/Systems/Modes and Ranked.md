# Modes and Ranked

Mark's rules from 26 December. Scripts: `Modes.lua`, `Ranks.lua`, `LobbyServer`, `RankedServer`, `Matchmaker.lua`, `Career.lua`, `Travel.lua`, `LobbyPage.lua`, `CareerPage.lua`.

**Launch modes:** Ranked, Clear House, Shooting Range and Custom Games. Shooting Range shares the House server type with a range flag. Ranked is the only public matchmaking. Custom Games come first, because the beta is for friends. Team Deathmatch may come later.

**Custom Games**
- Up to ten people, spectators included, each lobby on its own private server. Friends join by Roblox invite or a six-character code.
- The host can shuffle, kick, pass on the role, change 14 settings (`Modes.SETTINGS`) and start by hand.
- With bots Off and an empty team, rounds end at once.

**Ranked**
- Sides swap after three rounds, up to six normal rounds, overtime ends 5–3 or 5–4.
- Five placements from a hidden Copper V: +200 RP for a win, −100 for a loss. Then +50 and −30. A division is 100 RP.
- Solo players and squads share one queue. Rejoining works, and leaving counts as a loss. No bots.

**Career:** Ranked keeps season K/D, games, wins and losses, all-time kills and deaths, the five most-played operators per side, and the last 10 matches in Career1.

**Global Leaderboard** (Career page): the top 100 of the season by RP then wins, ten a page, from the ordered store RankedBoard<season>. Only players through placements are on it. Career.record writes it, and joining a public server adds a rank from before it existed. Wins, losses, kills and deaths are read from each player's own Career1 record.

**Custom Leaderboard:** separate all-time CustomCareer1 totals starting with this feature. LobbyServer counts players who spawned and are still present at match completion. Draws count as played, stopped matches and spectators are excluded. Includes bot matches. Career shows you and current Roblox friends with results, sorted by wins, win rate then K/D. Server filters by friend list, caches for 30 seconds and groups totals into 16 buckets for beta. Revisit bucket size before scaling up.

**Clear House:** a drill apart from live matches, like Siege's. In Umbra you start outside and clear 22 targets: first floor, second floor, then basement. They don't shoot. Walls are rebuilt between runs. It opens a server of your own if someone else is around.

Lobbies between servers, queues and invites can't run in Studio. See [[Testing]].

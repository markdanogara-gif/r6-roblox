# Testing

Do as much as possible without Studio, then one short Studio check.

**In the repo** (needs [lune](https://github.com/lune-org/lune) 0.10.4)
- `lune run tools/tests/rules.luau`: rounds, ranks, career, matchmaking
- `lune run tools/tests/servers.luau`: lobbies and queues on pretend servers
- `tools/umbra/check_v4.py`, `check_place.py`: the map

**Only in the Claude project's files:** `siege-pass/tests/` is a mock engine that loads every script and presses the keys (`all.luau` with guns, move, gad or end, plus rope, menu, def and match). Its paths need changing first. Two failures are the test's own: the gadget card when no side is picked, and "F still held". `tests-offline/` and `match-test/` are older and use copies of the scripts.

**What offline tests can't show:** looks, feel, sound, frame rate, bodies sinking into floors, prompts ending when they leave the screen, and replication order.

**Quick Studio setups**
- Planting: Custom Game, Test House, "Fill teams to 2", raised health, typed Position.
- A downed teammate: Custom Game on the orange team with "Fill teams to 5", then shoot a bot while crouched.
- Bots Off with an empty team ends rounds at once.

**Reporting**
- Say what was seen working, and say what was only tested offline or not at all.
- Check the Output for script errors. Two asset warnings are known, see [[Tasks]].

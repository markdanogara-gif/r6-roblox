# Memory Upkeep

The short protocol is in `AGENTS.md`. This is the detail.

**After meaningful work,** in the same pull request:
1. Correct the system, map or asset note that changed. Replace old facts, don't stack new ones under them.
2. Update [[Tasks]]: remove what's done, add new bugs and untested parts.
3. Update [[Current State]] if a branch, release or main feature changed.
4. Add a row to [[Decisions]] for a real choice, with its reason.

Write so the other assistant can carry on without your conversation: branch, what works, what was only tested offline, what's next.

**Don't record** simple questions, chatter, step-by-step work, code the repo already shows, passwords or private matters.

**Keep it small**
- `Index.md` under 300 words. Other notes under about 700 words. Split a note that outgrows that, and link it from the index.
- One home per fact. Link to it from elsewhere.
- Give dates to anything that can go stale. Mark estimates and unconfirmed things.
- Names must be unique across the vault, so `[[links]]` work.

If a change makes a rule in `AGENTS.md` wrong, fix it there too. `CLAUDE.md` only points to `AGENTS.md`.

**Session logs** are optional: only for unfinished work too detailed for [[Tasks]]. Name them `YYYY-MM-DD topic.md`, 200 words at most, and delete or archive them once the work is merged.

**Conflicts:** Mark's newest words win, then the code, then these notes, then the archive. If a note is wrong, fix it.

# Git and Rojo

**Git**
1. Fetch, then check for open pull requests and other assistants' branches.
2. Work on a branch and open a pull request. Merge only with Mark's yes for that pull request.
3. Only one assistant changes scripts or uses Studio at a time.

**Into Studio**
1. Pull origin in GitHub Desktop. Check which branch the clone is on first: Rojo serves that branch.
2. Run `start-rojo.bat` and leave it open.
3. Open the game's place, then Plugins > Rojo > Connect, port 34872.
4. Open a changed script in Studio to see that it really arrived. A running playtest keeps old code until it's restarted.

- Rojo manages only what `default.project.json` lists. New scripts need an entry. Maps and parts are never touched.
- Edit scripts in the repo, never in Studio.
- The version is pinned to Rojo 7.5.1 (`rokit.toml`). `rojo.exe` sits in the repo folder, untracked.

**When Studio keeps old code**
- Rojo can miss a pulled file and still say connected, even after a reconnect. `http://localhost:34872/show-instances` on the PC shows what it serves.
- Fix: save `default.project.json` again with the same content, or pull a commit that touches it, then Disconnect and Connect.
- New scripts and their entries arriving in one pull can be missed the same way.
- A pull during a playtest can fail with "C stack overflow". Stop the playtest, then reconnect.
- Files changed in the clone by hand show as local changes and block a later pull.

# HUD and Menus

TestMenu's order in a match is Locations, Operators, Loadout, then the loading screen. In Clear House and the Shooting Range it is Operators, Locations, Loadout, Deploy, with an Attackers / Defenders switch (1, 2) above the emblems instead of a side screen. Picking a place from Loadout stays on Loadout. Hover or controller focus previews an operator without committing.

**Loading screen** (`Lineup`, 31 December): shown when you're ready, for both teams. Five full-body operators with emblem, name, live status (Ready, Managing Loadout, Choosing Spawn, from the `PickPage` attribute) and username, over smoke. The smoke picture is `LineupPicture`, made by `tools/menu/lineup.py`. Everybody still choosing is made ready with 5 s left. RecruitFigure.Banner is still MatchClient's spectator card. TestGround shares validated picks with teammates via MatchPick. Spectator cards follow the target and show name and health.

MatchClient shows a five-row scoreboard per side only in Custom and Ranked (Tab or hold Ping). Your side is blue, opponents red. MatchState carries BoardMode, RoundSides and RoundWinners. MatchPoints totals existing score awards. MatchAssists counts other teammates who damaged the victim. MainMenu keeps the Roblox player list off, including Clear House.

**HUD** (`GameHUD`, `HUDServer`, `Minimap`)
- Monochrome, own art, laid out like Siege. References: `docs/references/hud-*`.
- Designed at 1920x1080 and scaled by screen height.
- Data comes from attributes in `ReplicatedStorage.HUD.MatchState`, written by `MatchServer`. `GunClient` owns the crosshair, `GameHUD` the ammo. Lower right shows the ability row (own icon and number from `AbilityIcons`, charge bar only for Crag: Mark) above the two weapon slots with the utility and attacker drone rows to the left. Negative gadget awards show red at the crosshair and in the delayed breakdown. CameraClient keeps ability errors and laser feed hints.
- With no match on, only the operator card and an infinity timer show at the top.
- The far-left number is the team's shared reinforcements. That's our reading of the reference, never confirmed.
- The minimap is a ViewportFrame. Don't go back to a CanvasGroup.
- Kill feed and score use the humanoid attributes `LastHitBy`, `LastHitGun` and `LastHitHead`.

- **Names over heads** (`NameTags`): your own team's players only, through walls, never an enemy's or a bot's. HUDServer turns Roblox's own names and health bars off for everybody, so don't rely on them.

**Main menu** (`MainMenu`, design D)
- First thing you see. Top bar, squad boxes, centred tabs, three cards, a gamemode picker and a big Play button, over a still picture of Umbra.
- MainMenu focuses Play at startup with a connected pad even if PreferredInput still reports mouse. Mouse movement clears focus and the first pad input restores it. LB/RB use the visible tab order. LB/RB only turn the pages (Shop wraps to Play). Settings is the cogwheel in the top right corner, reached with the stick or D-pad to the right of the tabs, and B returns to the page it opened over. Custom belongs to Play. Shop and Locker are empty.
- In Studio, MainMenu also samples Gamepad1 stick and button states until the first Gamepad1 InputBegan. Published clients use events only.
- MainMenu, LobbyPage and Settings use local controller focus and mouse hover effects. Roblox's native thumbstick navigation drew a circle even with a transparent selection image. Register main menu controls with hover and activate. See [[Controls]] for Settings sliders.
- **Volumes** (Settings > Audio): Master Volume, Menu Music, Menu SFX, 0 to 100, saved with the other settings (`Binds.Volumes` has ranges and defaults). Master is `Sfx.Master`, the sound group around everything; a new sound outside it ignores the slider.
- **Menu sounds and music** (`MenuAudio`): `tools/make_menu_audio.py` composes them into `audio/menu/`. Their ids are in `S.FILE_IDS`; after changing a file, import it again and replace its id. The theme only plays while the main menu is up. New menus must be listed in `MenuAudio` for the mouse, and call `_G.MenuSfx` for the pad.
- `NAME` is DEFUSE OR DIE. It shrinks to fit before the first tab.
- The background is 2560 x 1440 picture tiles made by `tools/menu/background.py`, cards by `cards.py`. The first version was a small stretched picture, and Mark rejected it.
- All designs: https://claude.ai/artifact/4UBvKHgmpVCz3FLFCb6Mx2

**Operator and loadout menu** (`TestMenu`): Switch operator is on 7, with its button on the HUD, only in Clear House and the Shooting Range. It opens the operator page. L no longer does anything there. The loadout page has primary, secondary, ability and gadget rows with their stats. Clicking a gun opens its own page: attachments, weapon skin, attachment skin, charm and the gun's figures. Siege's "show team loadout" and "pick up the defuser" buttons were left out. Shooting Range opens directly above Locker on Play or through Change gamemode. Weapons only show attachment categories with multiple choices.
TestMenu shares mouse actions with local controller focus. D-pad or left stick moves the orange outline, A selects, B backs out, LB/RB change pages. Select the arrows to cycle equipment or the weapon itself for attachments. Rows retain focus across redraws.

**Not checked:** returning to the menu after a finished match, and a second player pressing Play.

Under remote control the pointer sticks mid-screen on menus. That's probably only remote control.

General saves Graphics 1–3 (Low, Medium, High). MapLook reduces decorative shadows below High and disables bloom on Low. Default camera bullet kills give +10 once, excluding Defense.

GameHUD shows each HUD.Score award in white above-right of the crosshair. Events within 0.2 s add together. After 1 s the right side shows the gold main award and white bonus lines. Isolated Studio tests confirmed the total, breakdown, fade and one +10 camera event for two bullet hits.

Main menu: the last operator used stands on the right with their gun and nameplate (`_G.MenuOperator` in TestMenu, drawn by MainMenu). Match end: `Match` event "MVP" -> card in MatchClient. Pings carry a word from `Binds.PingWords`, checked by MechanicsServer. Settings > General also has Crosshair colour (`Binds.Crosshairs`, attribute `Crosshair`). The menu operator was seen in Studio; the MVP card, crosshair colours and ping words only offline.

**31 Dec, details closer to Siege (offline tests only unless noted)**
- Clear House opens LOCATIONS, then OPERATORS, then LOADOUT. 7 once you're in goes straight to operators.
- Settings > Interface: reticle colour, shape, size and opacity, laser colour and size, crosshair, team, enemy, ping and objective colours, dark flash, ringing, shake, hiding minimap, kill feed and score. The list is `Interface.lua`; attributes are `UI_<Key>`, checked by MechanicsServer.
- `MatchExtras` (client and server): screen shake, red arc towards whoever hit you, message wheel (H), defuser drop (8), ban page, outside warning, fall damage.
- Bans: phase `Ban` before `Pick`, `MatchState.Banned` and `NewBans`, `Loadouts.Banned(id)`. Always on in ranked, off by default in custom games. A banned favourite falls back to Recruit.
- Attackers can press 7 during preparation (until 7 s are left) to change operator while their drone is out. `TestGround` refits the hidden body.
- `Sfx.Route` finds a doorway or hole between you and a sound and plays it from there. GunSound and footsteps use it.

# HUD and Menus

**HUD** (`GameHUD`, `HUDServer`, `Minimap`)
- Monochrome, own art, laid out like Siege. References: `docs/references/hud-*`.
- Designed at 1920x1080 and scaled by screen height.
- Data comes from attributes in `ReplicatedStorage.HUD.MatchState`, written by `MatchServer`. `GunClient` owns the crosshair, `GameHUD` the ammo.
- With no match on, only the operator card and an infinity timer show at the top.
- The far-left number is the team's shared reinforcements. That's our reading of the reference, never confirmed.
- The minimap is a ViewportFrame. Don't go back to a CanvasGroup.
- Kill feed and score use the humanoid attributes `LastHitBy`, `LastHitGun` and `LastHitHead`.

**Main menu** (`MainMenu`, design D)
- First thing you see. Top bar, squad boxes, centred tabs, three cards, a gamemode picker and a big Play button, over a still picture of Umbra.
- Tabs are Operators, Locker, Shop, Career and Settings. It's Locker, not Loadout. Shop and Locker are empty.
- `NAME` still reads SIEGEBLOX. See [[Tasks]].
- The background is 2560 x 1440 picture tiles made by `tools/menu/background.py`, cards by `cards.py`. The first version was a small stretched picture, and Mark rejected it.
- All designs: https://claude.ai/artifact/4UBvKHgmpVCz3FLFCb6Mx2

**Side and loadout menu** (`TestMenu`): side, operator, loadout, deploy. L reopens it. Clicking a weapon opens its attachments.

**Not checked:** returning to the menu after a finished match, and a second player pressing Play.

Under remote control the pointer sticks mid-screen on menus. That's probably only remote control.

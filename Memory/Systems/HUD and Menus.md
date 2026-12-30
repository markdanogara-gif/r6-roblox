# HUD and Menus

TestMenu advances location list, map marker, number key and match attacker spawn picks to Operators. Mouse hover or controller focus previews stats, ability, weapon options and gadgets without committing. Confirming opens Loadout and preserves the current primary when reselecting the same operator.

RecruitFigure.Banner supplies the ready lineup in TestMenu and the left-side spectator card in MatchClient. Operator variants share each side's rig with different camera angles and colours. TestGround shares validated picks with teammates via MatchPick. Spectator cards follow the target and show name and health.

MatchClient shows a five-row scoreboard per side only in Custom and Ranked (Tab or hold Ping). Your side is blue, opponents red. MatchState carries BoardMode, RoundSides and RoundWinners. MatchPoints totals existing score awards. MatchAssists counts other teammates who damaged the victim. MainMenu keeps the Roblox player list off, including Clear House.

**HUD** (`GameHUD`, `HUDServer`, `Minimap`)
- Monochrome, own art, laid out like Siege. References: `docs/references/hud-*`.
- Designed at 1920x1080 and scaled by screen height.
- Data comes from attributes in `ReplicatedStorage.HUD.MatchState`, written by `MatchServer`. `GunClient` owns the crosshair, `GameHUD` the ammo. Lower right shows the ability charge bar above the two weapon slots with the utility and attacker drone rows to the left. Negative gadget awards show red at the crosshair and in the delayed breakdown. CameraClient keeps ability errors and laser feed hints.
- With no match on, only the operator card and an infinity timer show at the top.
- The far-left number is the team's shared reinforcements. That's our reading of the reference, never confirmed.
- The minimap is a ViewportFrame. Don't go back to a CanvasGroup.
- Kill feed and score use the humanoid attributes `LastHitBy`, `LastHitGun` and `LastHitHead`.

**Main menu** (`MainMenu`, design D)
- First thing you see. Top bar, squad boxes, centred tabs, three cards, a gamemode picker and a big Play button, over a still picture of Umbra.
- MainMenu focuses Play at startup with a connected pad even if PreferredInput still reports mouse. Mouse movement clears focus and the first pad input restores it. LB/RB use the visible tab order. RB from Shop or LB from Play opens Settings over the current page. B returns to that page. Custom belongs to Play. Shop and Locker are empty.
- In Studio, MainMenu also samples Gamepad1 stick and button states until the first Gamepad1 InputBegan. Published clients use events only.
- MainMenu, LobbyPage and Settings use local controller focus and mouse hover effects. Roblox's native thumbstick navigation drew a circle even with a transparent selection image. Register main menu controls with hover and activate. See [[Controls]] for Settings sliders.
- `NAME` still reads SIEGEBLOX. See [[Tasks]].
- The background is 2560 x 1440 picture tiles made by `tools/menu/background.py`, cards by `cards.py`. The first version was a small stretched picture, and Mark rejected it.
- All designs: https://claude.ai/artifact/4UBvKHgmpVCz3FLFCb6Mx2

**Side and loadout menu** (`TestMenu`): Clear House has side, Locations (four defender sites or three attacker starts), operator, loadout, deploy. L reopens it. Shooting Range opens directly above Locker on Play or through Change gamemode. The side selection toggle also skips Locations. Weapons only show attachment categories with multiple choices.
TestMenu shares mouse actions with local controller focus. D-pad or left stick moves the orange outline, A selects, B backs out, LB/RB change pages. Select the arrows to cycle equipment or the weapon itself for attachments. Rows retain focus across redraws.

**Not checked:** returning to the menu after a finished match, and a second player pressing Play.

Under remote control the pointer sticks mid-screen on menus. That's probably only remote control.

General saves Graphics 1–3 (Low, Medium, High). MapLook reduces decorative shadows below High and disables bloom on Low. Default camera bullet kills give +10 once, excluding Defense.

GameHUD shows each HUD.Score award in white above-right of the crosshair. Events within 0.2 s add together. After 1 s the right side shows the gold main award and white bonus lines. Isolated Studio tests confirmed the total, breakdown, fade and one +10 camera event for two bullet hits.

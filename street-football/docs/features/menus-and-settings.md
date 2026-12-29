# Menus, settings, translations

Last change: 2026-12-29, the court chosen last is kept on the phone (branch `claude/corrections-pack`). Before that: 2026-12-28, the row "Kanderé's model" in Settings (branch `claude/detailed-player`). Before that: 2026-12-28, pitch size row in Settings (branch `claude/bigger-pitch`). Before that: 2026-12-28, one My Team page for the crew and the formation (branch `claude/my-team-screen`). Before that: 2026-12-26, app icon and loading picture (branch `claude/project-thread-80ye0n`). Before that: 2026-12-25, all menus rebuilt, "blue night court" (branch `claude/project-thread-fy6w51`). Before that: 2026-12-22, Shadows switch in Settings (branch `claude/project-thread-pg22pv`). Before that: 2026-11-14, camera view row in Settings (branch `feature/broadcast-camera`, commit `a66b096`)

## What it does now
- **The court chosen last (2026-12-29)** is written in the settings (`Settings.court`, `MatchSetup.choose_court`) and is the one marked when the game is opened again; a court that is not unlocked (any more) falls back to the first one. The opponent, the difficulty and the length are still only kept until the game is closed.
- App icon: a street player, the ball and a graffiti 5. The same picture shows while the game loads (before, it was Godot's logo). On Android 13 and later with "themed icons" on, a one-color 5 with a ball.
- Start scene: opening screen (`scenes/menus/opening.tscn`): the name of the game, two men on the court at night, TAP TO START. A tap anywhere opens the home page.
- Home: crew badge and rating, coins, gear (settings), my crew's best man, three doors: QUICK MATCH (white), MY CREW, SHOP.
- Quick match in 3 steps: crews (two panels face to face, arrows, tap a player for his statistics), formation (the My Team page below, with NEXT), court and rules (4 court pictures, locked ones with their price; difficulty; 3/4/5 minutes), then PLAY.
- My Team (MY CREW on the home page, and step 2 of a quick match): one page. The five stand on the court seen from the side, with number, name and rating; the other players are cards on the right (two side by side, scrolls); the 5 formations at the bottom.
  - The round button at the bottom right turns each man into his card at the same place, and back. Nothing else on the page changes. The page always opens on the standing men.
  - Drag and drop: a move, or 0.19 s without moving, picks a player up. His whole body (or his card) follows the finger, his feet just above it; his place stays marked; above him his name and what he is worth at the place under him; the one under him fades and is lit. Dropped, the two change places; dropped elsewhere, or if the finger is lost (a call), he goes back. Also from and to the right.
  - Touching two players changes their places too. One touch shows, in place of the formations, his name, STATISTICS and his next level.
  - Red: a man out of his position, with what he is worth there; at the top, the crew's strength and, in red, its strength at these places.
  - Free places on the right open the shop, whose arrow then comes back here.
  - A street crew in a quick match: nobody on the right, places only looked at (SlotAssigner chooses them, as in the match).
- Player statistics: full page, big picture, identity, attributes in groups with the group's average. For a signed player: SWAP and level buttons.
- Shop: two pages, Players and Courts. A tap on a player opens his statistics.
- Results: YOU WIN / DRAW / YOU LOSE, score with badges, goals, six comparison bars, coins earned, REMATCH and MAIN MENU. The man on the left is your best scorer.
- Settings has a "Commentary" switch (`Settings.commentary_on`, on by default, 2026-12-26).
- Settings has a "Shadows" switch (`Settings.shadows_on`, on by default): off = only the soft disc under each player, faster.
- Settings, saved in `user://settings.cfg`: pitch size (first row, over the whole width; `pitch-size.md`), My players' models (second row, over the whole width: Real model / Light model for the user's three men, `Settings.real_bodies`, from the next match; `player-body-and-animation.md`), language (English / Français), show FPS, touch button size (small / normal / large), Sound on/off, Music on/off, camera view (Close / Normal / Wide).
- Android back button: quits on the opening screen and the home page, goes back on other screens, pauses or resumes in the match.
- Look: dark glass pills on the court at night; white = the main action, blue = selected, light blue = numbers, yellow = coins only. No orange (user decision).
- All visible text is translated (English and French) from `locale/strings.csv`.

## Where it lives
- App icon: `tools/app_icon/make_icon.py` makes every size from the user's picture: `icon.png`, `assets/art/app_icon/` (named in `export_presets.cfg`, `launcher_icons/`; kept out of the game data), `assets/art/ui/boot_logo.png` (`boot_splash/image` in `project.godot`).
- Code: `scripts/ui/menu_screen.gd` (MenuScreen): base class (`build_frame`, `add_footer_button`, `go_back`).
- Code: `scripts/ui/ui_build.gd` (UiBuild): helpers that build layouts in code.
- Code: one file per screen in `scripts/ui/` and a minimal .tscn in `scenes/menus/`. Pieces: `player_tile.gd`, `picture_tile.gd`, `team_card.gd`, `player_card.gd` (statistics page), `formation_chip.gd`, `crew_badge.gd`, `coins_pill.gd`, `stat_bar.gd`, `hero_view.gd`, `screen_background.gd`.
- Code, My Team: `team_screen.gd` (TeamScreen: the page; `squad.gd` and `formation_select.gd` only say which of the two it is), `crew_board.gd` (the court with everybody on it), `board_touch.gd` (what the finger does), `carried_player.gd` (the player in the hand), `crew_man.gd` and `crew_men.gd` (the five and how they are drawn), `mini_card.gd`, `card_flights.gd`, `bench_panel.gd`, `plate_places.gd` (finds a place for each name plate so that none covers a face), `pitch_camera.gd` (from the court to the picture), `pitch_backdrop.gd`, `crew_strength.gd`, `person_bar.gd`.
- Numbers: `data/config/busts.json`: where the head is in each bust picture, so that all the faces have the same size on the small cards. Made by `tests/menu_pictures.gd` with `job=heads`: run it again after new busts.
- Code: `player_pictures.gd` (which picture for which player, who stands on the home page), `ui_draw.gd` (rounded pictures and color fades without clipping).
- Pictures: `assets/art/ui/`, made by `tests/menu_pictures.gd` (how to run it: top of the file). Their `.import` files are saved in git with lossy compression, to keep the APK small.
- Code: `scripts/core/screens.gd` (Screens autoload): `go(screen_id)`; `scripts/core/ui_theme.gd` (UiTheme): builds the theme, merges it into `ThemeDB.get_default_theme()`, `color`, `font_size`; `scripts/core/settings.gd` (Settings): `set_language`, `set_show_fps`, `set_controls_size`, `set_sound_on`, `set_music_on`, `set_camera_view`, `save`, FPS overlay.
- Numbers: `data/config/ui.json` -> `screens` (scene paths), `colors`, `font_sizes`, `button_min_height` 104, `corner_radius`, `screen_margin_x/y`, `match_minutes` [3, 4, 5], `controls_scales`, `formation_view` (camera of the formation page; also used to take the picture `night_pitch.webp`).
- Numbers: `data/config/camera.json` -> `presets`, `default_preset` (Settings row default).
- Translations: `locale/strings.csv` (columns `keys,en,fr`).
- Tests: `tests/ui_flow_test.gd`: navigation of every screen, choices stored, results, player card, settings (language, FPS, button size, sound, music, camera chips), every translation key has English and French. Look: `tests/screenshot_tour.gd`.

## History (newest first)
- 2026-12-29: `Settings.court`. Why: see `snow-court.md`. Branch `claude/corrections-pack`.
- 2026-12-28: "Kanderé's model" row in Settings: his full model or the lighter one, because the user wants to play with both and the full one costs more to draw. Six rows fit: 14 apart, 10 over and under the choices (`ROW_GAP`, `ROW_MARGIN`). Branch `claude/detailed-player`.
- 2026-12-28: "Pitch size" row in Settings: 42 × 25, 50 × 28, 58 × 30 m. Its own row, because the three sizes are too wide for half a 16:9 screen; the rows are 16 apart instead of 28, so that five fit. Branch `claude/bigger-pitch`.
- 2026-12-28: My Crew and Formation are one page, My Team. Why: the user wanted it like the squad page of eFootball (the five on the court, the others on the right), only the idea of the layout is taken. He corrected the design twice before the code: one layout only, the standing men, and the button changes only men to cards; then drag and drop with the whole body. Phone test pending. Branch `claude/my-team-screen`.
- 2026-12-26: new app icon and loading picture. Why: the user wanted a great logo; of 3 drawn icons none was kept, he made a graffiti picture with Nano Banana ("it should be real") and chose the close version, B. Seen on the phone: not yet. Branch `claude/project-thread-80ye0n`.
- 2026-12-26: REPLACEMENTS in the pause menu (see `match-flow.md`). Branch `claude/project-thread-vrxx3y`.
- 2026-12-25: all menus rebuilt, new opening screen. Why: the user wanted a better entry and better pages; he refused orange and chose "Blue night court" from pictures, then approved every page. Phone test pending. Branch `claude/project-thread-fy6w51`.
- 2026-12-22: Shadows switch for slow phones; Sound and Music on one row so BACK stays on screen. Branch `claude/project-thread-pg22pv`.
- 2026-11-14: New Camera row in Settings (Close / Normal / Wide), saved with the other settings; the menu flow test presses the camera chips. Branch `feature/broadcast-camera`, commit `a66b096`.
- 2026-11-14: Phase 7: coins on the main menu and results, SHOP screen, MY CREW screen with swaps and upgrades, locked courts greyed with their price. Branch `feature/progression`, commits `f78448c`, `7946e17`.
- 2026-11-14: Phase 6: Sound and Music rows in Settings (saved); UI click sound. Branch `feature/polish`, commits `cff05f4`, `16fa679`.
- 2026-11-14: Theme applied everywhere, main menu tag. Why: CI screenshots showed tiny default buttons on the match HUD and pause menu (see "Do not undo"). Branch `feature/menus`, commit `70b5967`.
- 2026-11-14: Phase 5: all menu screens, results, player card, settings, pause menu, theme, about 90 new texts in English and French, CI screenshots. Branch `feature/menus`, commit `88497f3`.
- 2026-11-14: Menu pieces tied to earlier commits (team and crew display, PRESS and shoulder charge texts) in the touched `scripts/ui` files. Branches `feature/five-v-five` (`02cd4ce`, `6874e1f`, `6055f1d`, `1d96a5e`), `feature/player-stats` (`d4786b9`).
- 2026-11-14: Renamed the touch classes (`VirtualJoystick` -> `FloatingStick`) and `draw()` -> `render()`. Branch `main`, commits `bbb81c6`, `2e45e3b`.
- 2026-11-14: Phase 2: simple start screen with two Play buttons and a language button. Branch `main`, commit `19add2a`.
- 2026-11-14: Phase 1: boot test screen with tap counter, EN/FR switch, FPS counter, device info; `locale/strings.csv`. Branch `main`, commit `3193378`.

## Do not undo
- My Team: one layout. The button changes the men into cards at the same places and nothing else (user, 2026-12-27: "the same layout, the same everything").
- My Team: a drag carries the whole body, not only a name or a shadow (user, 2026-12-27).
- `CrewBoard.show_crew` frees the old cards after the new ones are made: the other way round every picture was read again and a change took 50 ms instead of 3.
- The app icon is a real-looking player, not a drawing (user, 2026-12-26). It is a close view because the full picture is too small on a phone.
- No orange in the menus and on the match buttons (user, 2026-12-25).
- The menus use pictures, not 3D scenes. Reason: light on the phone, and the same look everywhere.
- `formation_view` and `night_pitch.webp` go together: after a change to that camera, run `tests/menu_pictures.gd -- job=court court=cage_concrete` again, or the men do not stand on the lines.
- One-line texts use `UiBuild.fit`: French words are longer and 16:9 screens are narrower.
- Menu layouts are built in code (UiBuild) on top of a minimal .tscn per screen; colors and sizes are in `ui.json`. Reason: small files, every number tunable, shared theme and helpers.
- The theme is merged into ThemeDB's default theme. Reason: nodes under a CanvasLayer or a plain Node did not inherit it (seen on CI screenshots: tiny default buttons on the HUD and pause menu).
- A helper named `draw()` clashed with the CanvasItem `draw` signal and was renamed `render()`. Check the Godot class list before naming.
- All visible text is translated (`locale/strings.csv`, English and French); never hard-code text. The test checks every key has both languages.
- Settings are saved in `user://settings.cfg`: language, FPS counter, sound, music, button size, camera view (added 2026-11-14).
- Lesson: a Python edit once duplicated a block of `match_setup.gd` because its markers were in the wrong order. Check marker order before slicing a file.
- At the start of the CI import Godot logs "Cannot open file strings.en.translation" once (translations are generated during that import). Harmless.

## How to check after a change
- After a change to the bodies, the kits or the courts: make the pictures again (`tests/menu_pictures.gd`).
- CI: `tests/team_screen_test.gd` ("TEAM SCREEN TESTS DONE: 0 failure"): a finger on My Team, places kept. Pictures and film: `tests/team_screen_film.gd`.
- CI: `tests/ui_flow_test.gd` passes ("UI TESTS DONE: 0 failure"); no script errors.
- Screenshots: decode with `.github/scripts/decode_screenshots.py` and check every screen, in English and French, for text that does not fit.
- Phone test: back button on each screen, settings kept after restarting the app.

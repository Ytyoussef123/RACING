# Method: menus, buttons, scoreboard, lines on the ground, camera

Feature files: `../features/menus-and-settings.md`, `touch-controls-and-hud.md`, `camera.md`,
`shooting.md`, `passing-and-receiving.md`.

## Steps

1. **Pictures first.** Make 2 or 3 designs on a real image of our match or menu. The user chooses. No code before.
2. Build it: menus with `UiBuild` (`scripts/ui/`), all colors and sizes in `data/config/ui.json`, all
   texts in `locale/strings.csv` (English and French).
3. Look at **every** page, in English at 2400x1080 and in French at 1920x1080 (longer words, smaller screen).
4. If a body, a face or a kit changed, make the menu pictures again (`tests/menu_pictures.tscn`).
5. A line or circle on the ground is **look only**: it shows what the game will do and never changes it.
   Code: `pass_preview.gd`, `pass_line.gd`, `selection_ring.gd`.
6. Show the new screen beside the old one, page by page.

## Choices already made by the user

- App icon: real-looking player, ball and graffiti 5, seen close (2026-12-26). Show an icon at phone size too, not only large.
- No orange. "Blue night court". Only SHOOT / TACKLE / CLEAR is filled, in blue.
- Dark capsule scoreboard, top left, like TV.
- Camera: the same side view in every setting, only the size changes. Never from above.
- Power bar above the name of the player. A tap keeps the automatic power, a hold chooses it.
- Green circle in a sprint, green line for the shot, arrow for his direction.

## Problems we had, and what fixed them

| What was seen | Cause | Fix |
|---|---|---|
| Buttons and score card "a little bit cheap" | Flat shapes, big text | Dark glass, small pictograms, a compact group; chosen from pictures |
| The buttons do not react in time | Small touch zone, long swing, early taps forgotten | `button_hit_scale` 1.45, swing 0.12 s, an early tap waits; measured by `tests/button_delay_lab.tscn` |
| Wide camera not usable | Seen from above | Same angle, further away |
| The number of FPS over a button; BACK out of the screen | Not looked at on the real size | Step 3 |
| The build failed only on GitHub (0.9.15) | Fonts `preload`ed in `ui_theme.gd` before the first import | `load` them. Test from a fresh copy after touching an autoload |
| Our edges hidden by the camera hole of the phone | | The top corners move inward |
| Night trial (2026-12-26): players in black lost on the dark court | Dark clothes, dark ground | More lamp light on the ground, not lighter clothes (they turned grey: his own clothes must not change) |
| Night trial: lamps, rain and signs all piled up in the middle of the court | Nodes added while the match is paused, drawn before the tree placed them | Wait 3 pictures of the tree (`process_frame`) before drawing |
| Night: signs and light cones missing, only the halos seen | A shader that writes `POSITION` in one branch must write it for every point | Always write `POSITION` |

| Settings (2026-12-28): a ninth row went out of the screen, and three sizes in meters squeezed their title to one letter a line on 16:9 | Half a page is too narrow for long choices | A row of its own over the whole width, less space between rows. Look at 1920x1080 in French |
| My Team (2026-12-27): two different layouts, "not like you do in the left image" | The button changed the view of the court too | One layout; the button changes only what he asked for. Check it by comparing the pixels of the two pictures |
| My Team: "the feeling should be like a drag and drop, I should move all the body" | The first design swapped with two touches | The whole body follows the finger, above it so that the thumb hides nothing; test it with a real finger's path (`tests/team_screen_test.gd`) |
| A change of places took 50 ms | Old pictures freed before the new ones were made: all read from the disk again | Make the new ones first, then free the old ones |

## Check before showing

- [ ] Every page seen in both languages and both sizes: nothing cut, nothing on top of something else.
- [ ] Going back works on the new page (`go_back`).
- [ ] Texts readable at arm's length, buttons reachable with the thumbs.
- [ ] No orange, no real brand.
- [ ] `ui_flow_test`, `pass_line_test`: 0 failure; screenshot tour looked at.

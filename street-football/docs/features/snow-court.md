# Mountain snow court ("Mountain Snow", "Neige en montagne")

Last change: 2026-12-29, the court he chose is kept when the phone closes the game (branch `claude/corrections-pack`). Before that: 2026-12-28, trees, houses and flakes follow the pitch size (branch `claude/bigger-pitch`). Before that: 2026-12-28, first version (branch `claude/snow-mountain`)

## What it does now
- **The snow stays (2026-12-29):** two whole matches filmed picture by picture (a goal and its celebration, fouls, the lighter steps of a slow phone): the snow never leaves during a match, and no code changes the court of a running match. What could bring him back to another court is between two matches: the choice was only in memory, so when Android closed the game in the background the next match began on the Concrete Cage. Now it is kept (`Settings.court`, see `menus-and-settings.md`). `tests/court_kept_test.tscn` looks at the ground, the light and the falling snow in every picture of a match.
- A sixth court on the court page, after City Night, free for everybody (also in older saves). Same size and same play as the Concrete Cage; only the look changes. The other courts are unchanged.
- Trodden snow with old footsteps, blue lines and blue goal areas, a low winter sun with the real shadows of the players and the painted long shadows of the trees, wooden boards with snow on top, snow caught in the fence, two wooden houses, a forest of firs, falling snow.
- It follows the size of the court (looked at on 50 x 28 m too): trees and houses stand at a distance behind the far wall, the picture of the footsteps is stretched.
- The players leave their own steps in the snow (the last 420), a tackle throws up snow instead of dust.
- On a slow phone it gets lighter by itself: fewer flakes and steps under 48 pictures a second for 4 s, then no steps under 36. The step is kept until the game is closed. Shadows off in Settings switches the real shadows off, as on the day courts.

## Where it lives
- Court: `data/courts/snow_peak.json` (`"look": "snow"`); free: `progression.json` -> `free_courts`.
- Numbers: `data/config/snow.json`.
- Code (`scripts/gameplay/`): `snow_match.gd` (SnowMatch: light, lighter steps), `snow_court.gd` (materials of ground, boards, fence), `snow_scene.gd` (snow on walls and goals, houses, forest), `snow_ridge.gd` (rounded snow, one mesh), `snow_air.gd` (flakes, steps). Made by `match.gd`.
- Shaders: `assets/shaders/snow_*.gdshader`. Pictures: `snow_court.png` (the whole pitch), `snow_field.png` (repeats), `fir.png`, `chalet.png`, `planks.png` (`tools/generate_snow.py`, needs numpy and pillow only).
- Test: `tests/snow_test.tscn` (`SNOW TESTS DONE`, CI step). Tool: `tests/night_lab.tscn -- court=snow_peak`.

## Cost
- Same instant (seed 2, picture 600, code of 0.9.19) on the computer, no graphics card: snow 314 draw calls, 239,824 triangles, about 890 ms a picture; rain 326 draw calls, 182,196 triangles, 855 to 1,147 ms. About the same: the scene is drawn once (the rain draws it twice, for its reflections) but the sun has real shadows. **Not measured on a phone yet.**

## History (newest first)
- 2026-12-29: the choice of the court is kept on the phone. Why: the user: "a certains moments, le neige il disparait. Et je rentre dans un terrain normal en nuit". That the phone had closed the game is our conclusion, not seen on his phone. Branch `claude/corrections-pack`.
- 2026-12-28: firs, houses and the forest spread along a longer pitch, as thick as before, and there are more flakes (`CourtData.growth`). At 42 x 25 nothing changes. Branch `claude/bigger-pitch`.
- 2026-12-28: in the game. Why: the user asked for "another pitch with snow, stylish", wanted to see it first, and chose "Neige en montagne" from pictures (against "Neige en ville", the street by night). After his choice the snow was made a little darker, with more blue shade, because white shirts were lost on the sunny snow. The name, the place in the list and "free" are our choices. Branch `claude/snow-mountain`.

## Do not undo
- `fresh` in `snow.json` no lighter: white shirts and the ball are lost on it. Much darker (`#a29ca2`) looks like sand.
- `snow_court.png` and `snow_field.png` are imported in high quality with mipmaps: the usual compression draws a weave on the snow. A phone reads that format in its graphics chip; a computer without one takes more than 10 times longer. To film here, set `compress/mode=0` in both `.import` files of a copy and import again.
- The fence and its posts throw no shadow: long straight shadows look like lines of the pitch.
- `SnowAir` has its own random numbers and nothing here writes to the play: `snow_test` compares a match with the day court.

## How to check after a change
- `snow_test`, then `night_lab` with `court=snow_peak`, also with a crew in white.
- After a change to the look: `tests/menu_pictures.tscn -- job=court court=snow_peak`.

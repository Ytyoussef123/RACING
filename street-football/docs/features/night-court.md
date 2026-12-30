# Rainy night court ("City Night")

Last change: 2026-12-30, the ground mirrors the lightest copy of the user's men, not his full models (branch `claude/lighter-from-afar`, joined to `claude/next-version` on the user's yes, [speed.md](speed.md)). Before that: 2026-12-30, the clothes under the lamps look like cloth, not like wet plastic (branch `claude/natural-clothes`, [player-clothes.md](player-clothes.md)). Before that: 2026-12-28, lamps, signs, light and rain follow the pitch size (branch `claude/bigger-pitch`). Before that: 2026-12-26, first version (branch `claude/project-thread-htee3s`)

## What it does now
- A fifth court on the court page, free for everybody (also in older saves): the cage by night, in the rain. Same size and same play as the Concrete Cage; only the look changes. The day court is unchanged and stays the default.
- Wet ground with reflections (houses, windows, lamps, signs, players, ball), lit windows, small lamps with their light on the bricks, four neon signs (drawings only, no words, no brands), rain, rings where drops hit, a splash instead of dust on tackles.
- No sun shadow: each player has four faint shadows, away from the nearest lamps.
- On a slow phone it gets lighter by itself: smaller reflections and fewer drops under 48 pictures a second for 4 s, then no reflections under 36. The step is kept until the game is closed. Shadows off in Settings starts at the second step.

## Where it lives
- Court: `data/courts/city_night.json` (`"look": "night"`); free: `progression.json` -> `free_courts`, `SaveGame.court_unlocked()`.
- Numbers: `data/config/night.json` (lamps, colors, signs, rain, steps).
- Code (`scripts/gameplay/`): `night_match.gd` (NightMatch: light of the players, camera under the ground, steps), `night_court.gd` (materials of the ground and walls, picture of the light), `night_street.gd` (lamps, signs, glows), `night_rain.gd` (rain, rings, shadows). Made by `match.gd` (`_night`).
- Shaders: `assets/shaders/night_*.gdshader`. Pictures: `puddles.png`, `signs.png` (`tools/generate_textures.py night`).
- Tests: `tests/night_test.tscn` (`NIGHT TESTS DONE`, CI step). Tool: `tests/night_lab.tscn`, one instant of a match on any court.

## Why it is light
- The ground is the biggest part of the picture. By day every point of it computes the sun, its shadow and the sky; here the light of the lamps is one small picture made at the start, and the reflections are a picture 0.4 times the screen in each direction.
- All the glows are one draw call, the rain one, the rings one, the shadows one. No full-screen effect: the film colors come from the colors of the lights.
- Same instant (seed 2, picture 600, on the computer): day 309 draw calls and 196,876 triangles, night 325 and 156,860. **Not measured on a phone yet.**

## History (newest first)
- 2026-12-30: his three full models were drawn a second time for the wet ground: 1,347,000 triangles a picture, 167,000 now (`LighterCopy.leave`, layer `MIRROR_ONLY`). Branch `claude/lighter-from-afar`.
- 2026-12-30: clothes of cloth. The user's phone pictures of a goal by night showed grey, shining shirts; all our films had been made by day. Branch `claude/natural-clothes`.
- 2026-12-28: `lamp_places`, `signs`, `rain_box` and the numbers of drops are those of a 42 x 25 court and are multiplied by `CourtData.growth`: at a bigger pitch size the lamps stood inside the pitch. At 42 x 25 nothing changes. Branch `claude/bigger-pitch`.
- 2026-12-26: first version. Why: the user showed 6 pictures of a racing game in the rain, asked for pictures first, and chose "B: City lights" (against "A: Blue night"). The court, its name and the lighter steps are our choices. Branch `claude/project-thread-htee3s`.

## Do not undo
- The clothes of the players in black are not made lighter (`cloth_fill` 0.15 here, 0.9 by day): they turn grey. More light on the ground instead.
- The two lamps on the players have no shadow: a surface with a point of light shines all over. Nothing on the clothes sends light back like a mirror.
- `NightRain` has its own random numbers and nothing here writes to the play: `night_test` compares a match by day and by night.
- After a replacement `NightMatch.show_players()` must be called, or the new man is not in the reflections.

## How to check after a change
- `night_test`, then `night_lab` with `court=city_night` and `court=cage_concrete`, same seed and frame; also `step=1` and `step=2`.
- After a change to the look: `tests/menu_pictures.tscn -- job=court court=city_night`.

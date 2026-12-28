# Pitch size

Last change: 2026-12-28, first version (branch `claude/bigger-pitch`)

## What it does now
- First row of Settings, "Pitch size" / "Taille du terrain": 42 × 25 m, 50 × 28 m or 58 × 30 m. Saved on the phone (`settings.cfg`, `match/pitch_size`), used from the next match. 50 × 28 until the player picks one.
- Every court follows it: Concrete Cage, City Night, Mountain Snow and Rooftop Cage have exactly these sizes. The two courts that were a little smaller stay a little smaller, in the same proportion, to the nearest meter: Open Lot 40 × 23, 48 × 26, 55 × 28; Beach Court 38 × 23, 45 × 26, 52 × 28.
- Goals (3 x 2 m), goal areas and the center circle keep their size. The players keep the same size on the screen: the camera follows the ball as before.
- Around the pitch: walls, fence, houses, lamps, signs, firs and wooden houses move with it. Rain and snow have more drops and flakes, so that they look the same.
- The shop shows the size a court has at the size picked. My Team keeps its picture (a 42 x 25 court): a place of a formation is a part of the court, so the men stand on its lines at the three sizes.

## Where it lives
- Numbers: `data/config/match.json` -> `pitch_sizes`, `pitch_sizes_from` (the size the court files are written at), `default_pitch_size`. A new size is one more entry there.
- Code: `CourtData.load_court(court_id, pitch_size)`: without a size, the one of the file (tests with fixed places use that). `CourtData.growth`: how many times longer and wider than in the file, used by `NightStreet`, `NightCourt`, `NightRain`, `SnowScene`, `SnowAir`. `Settings.pitch_size`, `settings_screen.gd`. Used by `match.gd` and `shop.gd`.
- Tests: `tests/pitch_size_test.tscn` (`PITCH SIZE TESTS DONE`, CI step). Tools, not in CI: `tests/pitch_lab.tscn` (whole matches: goals, room, tiredness, what is quick), `tests/pitch_film.tscn` (the same action at several sizes and speeds), `court=54x30` for any size, `try=player.sprint_speed:7.2` for any number (`tests/config_try.gd`).

## What each size changes
24 matches of 3 minutes each, normal difficulty, `BalanceBot` in the person's place, on a computer. The speeds of 2026-12-28 (see `player-movement.md`); between brackets the speeds before.

| | 42 x 25 | 50 x 28 | 58 x 30 |
|---|---|---|---|
| goals in a match, both sides | 4.0 (5.5) | 2.8 (3.8) | 3.3 (3.2) |
| shots | 11.0 (11.9) | 8.1 (8.3) | 7.4 (8.5) |
| from one goal line to the other with the ball | 6.7 s (6.0) | 7.9 s (7.1) | 9.1 s (8.2) |
| nearest man to a point of the midfield | 6.7 m (6.7) | 8.1 m (8.0) | 9.2 m (9.3) |
| time with less than 40 % energy | 54 % (46) | 63 % (55) | 66 % (62) |

- The difference in goals between 50 and 58 is within luck. Tiredness and goals were not retuned: the user was told and decides.
- A bigger pitch does not give more time on the ball: an opponent is within 1.5 m of the man who gets it after about 0.3 s at every size.
- Nothing more to draw (about 145 draw calls and 191,000 to 197,000 triangles at every size), no more script time. **Not measured on a phone.**

## History (newest first)
- 2026-12-28: first version. Why: the user wanted the pitch bigger, asked about 58 x 30, saw 42 x 25, 50 x 28 and 58 x 30 side by side on film, and answered: "Give me the 3 pitchs size as paramètres and speed is ok". The start on 50 x 28 is our choice, told to him. Branch `claude/bigger-pitch`.

## Do not undo
- The three sizes are the user's choice: do not remove one.
- A thing placed around a court is multiplied by `CourtData.growth`: lamps with places in meters stood inside the bigger pitch.
- My Team's picture is taken at the size of the court's file (`tests/menu_pictures.gd` sets it), or the men do not stand on the lines.

## How to check after a change
- `tests/pitch_size_test.tscn`. Look at City Night and Mountain Snow at the three sizes: the middle, both ends, a corner.

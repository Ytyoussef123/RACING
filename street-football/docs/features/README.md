# Feature files

One file per feature. Each one says what the feature does **now**, where it lives (code, numbers,
tests), every change made to it (newest first, with the date, the reason and the branch), what must
not be undone, and how to check it after a change.

**Before changing a feature:** read its file here first (current state, history, "Do not undo").
**After changing it:** add a line at the top of its History, update "What it does now", "Last change"
and, if needed, "Do not undo". A change that touches several features is written in each of them.

`JOURNAL.md` stays the dated log of the whole project; these files are the same history sorted by
feature, so the last change to one feature is found in one place.

| Feature | File |
|---|---|
| Ball physics, courts, walls, goals | [ball-physics.md](ball-physics.md) |
| Pitch size (three sizes in Settings) | [pitch-size.md](pitch-size.md) |
| Rainy night court ("City Night") | [night-court.md](night-court.md) |
| Snow court ("Mountain Snow") | [snow-court.md](snow-court.md) |
| Player movement, speed, stamina, collisions | [player-movement.md](player-movement.md) |
| Dribbling (touches, turns, ball at the feet, steals) | [dribbling.md](dribbling.md) |
| Passing, through passes, receiving | [passing-and-receiving.md](passing-and-receiving.md) |
| Tactics: through pass between defenders, "Tactiques" page | [tactics.md](tactics.md) |
| Animation series: links between movements, "Séries" page | [motion-series.md](motion-series.md) |
| Crosses: standing and on the run, from videos | [crossing.md](crossing.md) |
| Shooting | [shooting.md](shooting.md) |
| Defending: press, match-up, tackle, shoulder charge | [defending.md](defending.md) |
| Fouls, falls, free kicks, injuries | [fouls.md](fouls.md) |
| Skill moves | [skill-moves.md](skill-moves.md) |
| AI (team brain, ball carrier, support, keeper, difficulty) | [ai.md](ai.md) |
| Team movement (jobs off the ball, support, runs in behind, give-and-go, cover, marking, spacing) | [team-movement.md](team-movement.md) |
| Player stats, ratings, positions, players and crews | [player-stats.md](player-stats.md) |
| Match flow: kick-off, goals, restarts, clock, results, formations | [match-flow.md](match-flow.md) |
| Goal replay (each goal shown again after its celebration) | [goal-replay.md](goal-replay.md) |
| Player body and animation | [player-body-and-animation.md](player-body-and-animation.md) |
| Player clothes (cloth, folds, hanging, trims) | [player-clothes.md](player-clothes.md) |
| MotionForge pipeline (one GLB of movements from the user's animation app, naming contract) | [motionforge-pipeline.md](motionforge-pipeline.md) |
| Camera | [camera.md](camera.md) |
| Touch controls and match HUD | [touch-controls-and-hud.md](touch-controls-and-hud.md) |
| Menus, settings, translations | [menus-and-settings.md](menus-and-settings.md) |
| Progression and save (coins, shop, upgrades, unlocks) | [progression-and-save.md](progression-and-save.md) |
| Audio and visual effects | [audio-and-effects.md](audio-and-effects.md) |
| Speed of the game (pictures per second, what a picture costs) | [speed.md](speed.md) |
| Tests and CI (screenshots, motion study, balance, APK) | [testing-and-ci.md](testing-and-ci.md) |
| Which file does what (the player, his body, the match), the map of the bones | [code-map.md](code-map.md) |
| Test room: marks over each movement, why it changes, every movement measured | [test-room.md](test-room.md) |

How to do the work, step by step (new player, movement, celebration, APK...): [../method/README.md](../method/README.md).
Android export and signing: [../android-export.md](../android-export.md). Early design choices:
[../design-decisions.md](../design-decisions.md). Player and crew data format: [../player-data.md](../player-data.md).

## Template

```markdown
# <Feature>

Last change: YYYY-MM-DD, <what> (branch `feature/...`, commit `abc1234`)

## What it does now
- Short bullets: the behavior as it is today.

## Where it lives
- Code: `path/file.gd` (ClassName): what it does, main functions.
- Numbers: `data/config/<file>.json` -> keys.
- Tests: `tests/<file>.gd`: which checks.

## History (newest first)
- YYYY-MM-DD: what changed. Why (user feedback, bug, balance). Branch `feature/...`, commits `abc1234`.

## Do not undo
- Decisions and lessons that must stay (and why), e.g. a bug that came back once.

## How to check after a change
- The tests, screenshots or log lines to look at.
```

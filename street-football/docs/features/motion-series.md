# Animation series (links between movements, and the "Séries" page)

Last change: 2026-12-25, movements join without a jump (branch `claude/project-thread-uxabsz`). Before that: 2026-12-25, the links corrected in five steps (branch `claude/project-thread-uxabsz`). Before that: 2026-12-24, the cross has its own movements (`crossing.md`). Before that: created (branch `claude/project-thread-uxabsz`).

## What it does now
- **3D page, part "Séries"** (between "Mouvements" and "Tactiques"): three series played by the real game code. Players only get orders (run there, pass now).
  - `series_cross`: pass, control, run, cross, control.
  - `series_turn`: pass, control, turn, through pass, control, shot, goal.
  - `series_roulette`: run, roulette, long pass, control.
- A step tapped plays its link in a loop (0.7 s before, 0.8 s after); "Avant / Nouveau" keeps the same link.
- The cross plays `centre_course` (see `crossing.md`).
- **Links (look only):**
  - `PoseCarry`: a new movement or touch starts from the pose the body is in; the gap fades (`carry_*`), sooner when the foot has to meet the ball. A foot standing on the ground stays there. Since 2026-12-25 the feet join in the world (a foot that must stand elsewhere steps there, `carry_step_lift`), a recorded movement counts fully from its first picture (it used to come in by itself in 3 pictures, after the gap was measured: arms and legs jumped), a change of gait joins too (`carry_gait_seconds`), and a foot whose goal changes inside a movement never goes faster than `carry_jump_speed`. In two filmed matches: jumps of a hand or foot 29.8 -> 8.4 a minute per player, time with a sliding foot 1.67 -> 0.84 %.
  - `ModelDriver._steady`: while a pass comes, the body does not show hesitations under `steady_degrees`.
  - A touch that comes just after a control or a kick has the foot (`reach_touch_again`); so does the touch at the end of a roulette.

- **Links (in the game itself, 2026-12-25):** softer starts and stops (`player-movement.md`); a lone receiver paces to arrive with the ball (`passing-and-receiving.md`); the body opens as soon as a kick waits and turns back slowly after it (`KickStance`, `stance_*`); the last steps shorten when the ball is near (`BallHandling.steps_in`, `kick_swing_slow*`); the roulette (`skill-moves.md`).

## Where it lives
- Code: `scripts/gameplay/pose_carry.gd`, `model_body.gd`, `model_driver.gd`, `player_animator.gd` (`joins`), `limb_placer.gd` (`legs`), `reception.gd` (`expecting`). Numbers: `data/config/animation.json` (`carry_*`, `steady_*`, `reach_touch_again`).
- Recording: `tests/series_lab.tscn`, `series_lab_cases.gd` (`SERIES`; a series is replayed until all its `steps` happen in order). Page: `tools/motion_lab/series.js`, `pack_series.py`, `index.html`.

## How to use
    godot --headless --path . res://tests/series_lab.tscn -- out=/tmp/now.json [only=series_cross] [seed=1]
    python3 tools/motion_lab/pack_series.py <page folder with bodies.json> now=/tmp/now.json [old=/tmp/before.json]
The LINK lines give the worst turn of a bone in one picture around each step.

## Do not undo
- `ReceiveAssist.meeting_point` hesitates between two points of the ball's way, which made the body tremble. Computing it at 60 per second cured that, but over 6 matches passes went from 344 of 460 to 337 of 469 and through passes from 50 of 55 to 37 of 45: the cure is in the look only.
- `kick_swing_slow` only works with the ball within `kick_swing_slow_room`: slowing earlier left the ball out of reach on the cross.
- Series cases order players without waiting after a control: a wait makes them freeze, and it is the test that does it, not the game.

## Known faults
- End of the roulette: the first touch is about 19 cm from the foot. Its spin still brakes hard (20 m/s2).
- A very sharp turn to a through ball still moves both feet fast in one picture.

## How to check after a change
- `tests/feet_test.tscn` (planted feet), then the series on the page, slowly.

## History (newest first)
- 2026-12-25: the links corrected: arriving on the move, body turned before and after a kick, control into the run, roulette with a wind-up, softer starts and stops. Why: the user approved a five-step plan to make the links between movements smooth.
- 2026-12-24: the cross of `series_cross` is the new movement on the run. Why: the user's video.
- 2026-12-24: created. Why: the user wants to judge how the movements chain.

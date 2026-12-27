# Crosses (movements)

Last change: 2026-12-27, a second cross, for both wings (branch `claude/wing-cross`).

## What it does now
- **Two crosses.** From a wing toward the other side: `cross_wing`, the movement of the user's three videos (one player seen from behind, the side and the front). Everywhere else the crosses below, unchanged.
- The rule is `WingCross.plays` and three numbers of `animation.json`: `cross_wing_sides` (["left", "right"]; take one out to give that wing the usual cross back, [] for never), `cross_wing_min_degrees` 20 and `cross_wing_max_degrees` 125 (how far beside his run the ball goes). The place is the one of `CrossKick.is_cross`. The computer's players follow it too.
- The foot on the outside of the court curls it: the left one on the left wing, the right one on the right wing, whatever his stronger foot (look only; the videos show the right foot, the game mirrors them).
- Same flight as the usual cross (checked in `lofted_pass_test`). The ball leaves 0.17 to 0.42 s after the button, 0.33 s standing (usual cross: 0.13 s): his last step comes first. At a sprint he does not wait for the ball before that step (`RunOn.still_far`): it slows for his foot.
- Crosses have the arms, swing and lean of `KickShape` since 2026-12-26 (`shooting.md`).
- A lofted pass from the wing toward the middle, near the opponents' goal, plays a cross instead of the long pass: `cross_stand` under `cross_stand_speed` 2 m/s, else `cross_run`.
- Look only: where the ball goes, its speed and the 0.3 s of swing are those of the lofted pass (`passing-and-receiving.md`), and the action stays "pass_long" (standing foot, hips, foot on the ball).
- On the run his legs run again after the kick (`kick_run_through`, `kick_run_out`), as for a pass.

## Where it lives
- `scripts/gameplay/wing_cross.gd` (WingCross: when it plays, which stride it starts in, the standing foot, the ball's roll, the landing); called by `kick_swing.gd`, `kick_stance.gd`, `model_body.gd`, `model_driver.gd`. Numbers `wing_*` (`_wing` explains them). Clip `centre_aile_video`, put in by `captured_moves.py`.
- `scripts/gameplay/cross_kick.gd` (CrossKick: is it a cross, which one), `player.gd` `animate_kick`, `player_animator.gd` (`clip`, `use_clip`).
- Numbers: `data/config/animation.json` (`cross_*`), `data/config/body.json` (`model_clips` `cross_stand`, `cross_run`).
- Clips `centre_arret`, `centre_course` in `assets/art/players/motions/motions.glb`, from `tools/players/video/*.json` (joints only) by `video_moves.py`.

## How a video becomes a movement
    ffmpeg -i video.mp4 -vf "hflip,scale=1280:-2" -an flip.mp4        (hflip only when he kicks with the left foot)
    python tools/players/track_video.py pose_landmarker_heavy.task flip.mp4 tools/players/video/<name>.json 0 5
    (one line in TAKES of video_moves.py: the clock, and "kicker_ahead" when the tracker takes one leg for the other)
    python -I tools/players/build_motions.py --add <name>
`--add` refuses a name that is already in the file: take the file of the last commit first.

## Known limits
- `cross_wing`: the three videos are three takes, so where they differ (the landing) the front view decides. After the landing he runs on in the game, the man of the videos stops. DeepMotion free plan: not for a game that is sold.
- The videos are seen from the side only: what goes to his left or right (leg across the body, turn of the hips) is guessed. A front view of the same take would give it ("face" in `TAKES`).

## How to check after a change
- `tests/cross_film.tscn`: films it from the four sides and the match camera, `old=1` the usual cross; numbers with `dump=` and `tools/motion_lab/smooth.py`, on several strides (`press=`).
- Motion lab cases `cross_stand` and `cross_run`; series `series_cross`; `tests/lofted_pass_test.tscn`, `tests/feet_test.tscn`.

## History (newest first)
- 2026-12-27: every cross from a wing is struck with the outside leg (`CrossKick.wing_foot`, `cross_foot_min_x`, `_min_z`, `_min_inward`), the usual crosses too. Why: the user saw the right leg cross from the left wing.
- 2026-12-27: `cross_wing` from the right wing too. Why: the user liked it and said yes to both wings.
- 2026-12-27: `cross_wing` added, left wing. Why: the user sent a cross from the wing filmed from three sides and wants it beside the one the game had, human, joined to the run.
- 2026-12-24: created. Why: the user wants one movement standing and one running, and sent a video of each.

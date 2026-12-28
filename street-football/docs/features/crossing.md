# Crosses (movements)

Last change: 2026-12-28, the user's small chips, from the wings and straight on (branch `claude/chipped-crosses`). Before that: 2026-12-27, a second cross, for both wings (branch `claude/wing-cross`).

## What it does now
- **Small chips on the run (2026-12-28, `scripts/gameplay/chip_pass.gd`, ChipPass), look only, from the user's four Mixamo files "Chip" to "Chip 3".** Two movements, each with both legs: `chip_wing` (clip `pique_aile`: across him, the small cross from a wing) and `chip_ahead` (clip `pique_devant`: straight on, over the defender). It is a stab: the foot digs under the ball, comes down flat in front of him at once, carries him, and he runs on.
  - Nothing new to press: a lofted pass (PASS or THROUGH, finger slid up) with a **short bar**. It plays when the ball comes down at most `chip_distance_most` 15 m away (40 % of the bar, 0.24 s of holding) and he runs at 2.2 m/s or more. Within 20 degrees of his run: `chip_ahead`; up to 110 degrees beside it: `chip_wing`. Longer bar, standing or walking, behind him: the movements below, unchanged. The computer's players follow the same rule.
  - Leg: `chip_wing` uses the one that sends the ball across him (right leg, ball to his left), so on a wing it is always the outside one, as for every cross; with another leg asked for, the usual cross plays. `chip_ahead` uses the leg his stride brings (`chip_good_leg_waits`), on a wing the outside one.
  - Where the ball lands, its height and its precision are those of the lofted pass (checked in `chip_pass_test`: same flight within a centimeter). The ball leaves 10 to 18 pictures (0.17 to 0.3 s) after the finger straight on, 12 to 20 (0.2 to 0.33 s) from the wing, by the stride (usual lofted pass: 8, `cross_wing`: 10 to 26; at a sprint, just after he pushed the ball, both wait for it: 21 then, 28 with the chip). In the files the run-up takes 0.4 to 0.5 s.
  - His body against the files, from the step before the ball until he runs again (degrees to the front at most, game / file): hips to neck 7 / 7 straight on and 17 / 24 from the wing, chest to neck 23 / 27 and 36 / 44, standing foot to neck at the ball 11 / 10 and 16 / 16. Hands within 10 cm straight on.
  - Joined to the run by `HardShot` like the jogging shot, with a few numbers of its own (`_chip` in `animation.json`).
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
- Chips: the user's man slows from 4 to 2.2 m/s after the ball; in the game he runs on, so his hips stay up to 0.6 m behind for a moment and catch up within 0.85 s (`hard_travel`). The chip of the wing is played with the body turned further than in the file when the ball goes further across (the file: 40 degrees); at 90 degrees and more his calves touch for one or two pictures as he lands (3 to 6 cm between their middles).
- `cross_wing`: the three videos are three takes, so where they differ (the landing) the front view decides. After the landing he runs on in the game, the man of the videos stops. DeepMotion free plan: not for a game that is sold.
- The videos are seen from the side only: what goes to his left or right (leg across the body, turn of the hips) is guessed. A front view of the same take would give it ("face" in `TAKES`).

## How to check after a change
- Chips: `tests/chip_pass_test.tscn`; films with `tests/kick_film.tscn` (`only=chip_ahead,chip_right,chip_left`, also `_jog`, `_sprint`, `_wide`, `_far`; `press=` for another stride), his own files beside them with `tests/file_film.tscn` (contact 30.6 for Chip, 24.6 for Chip 3).
- `tests/cross_film.tscn`: films it from the four sides and the match camera, `old=1` the usual cross; numbers with `dump=` and `tools/motion_lab/smooth.py`, on several strides (`press=`).
- Motion lab cases `cross_stand` and `cross_run`; series `series_cross`; `tests/lofted_pass_test.tscn`, `tests/feet_test.tscn`.

## History (newest first)
- 2026-12-28: `chip_wing` and `chip_ahead` added. Why: the user made four movements in Mixamo on his detailed player and asked for "the chips from the wings" and "un petit centre en avant", kept beside the crosses the game had.
- 2026-12-27: every cross from a wing is struck with the outside leg (`CrossKick.wing_foot`, `cross_foot_min_x`, `_min_z`, `_min_inward`), the usual crosses too. Why: the user saw the right leg cross from the left wing.
- 2026-12-27: `cross_wing` from the right wing too. Why: the user liked it and said yes to both wings.
- 2026-12-27: `cross_wing` added, left wing. Why: the user sent a cross from the wing filmed from three sides and wants it beside the one the game had, human, joined to the run.
- 2026-12-24: created. Why: the user wants one movement standing and one running, and sent a video of each.

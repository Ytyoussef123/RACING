# Crosses (movements)

Last change: 2026-12-24, created (branch `claude/project-thread-uxabsz`).

## What it does now
- Crosses have the arms, swing and lean of `KickShape` since 2026-12-26 (`shooting.md`).
- A lofted pass from the wing toward the middle, near the opponents' goal, plays a cross instead of the long pass: `cross_stand` under `cross_stand_speed` 2 m/s, else `cross_run`.
- Look only: where the ball goes, its speed and the 0.3 s of swing are those of the lofted pass (`passing-and-receiving.md`), and the action stays "pass_long" (standing foot, hips, foot on the ball).
- On the run his legs run again after the kick (`kick_run_through`, `kick_run_out`), as for a pass.

## Where it lives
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
- The videos are seen from the side only: what goes to his left or right (leg across the body, turn of the hips) is guessed. A front view of the same take would give it ("face" in `TAKES`).

## How to check after a change
- Motion lab cases `cross_stand` and `cross_run`; series `series_cross`; `tests/lofted_pass_test.tscn`, `tests/feet_test.tscn`.

## History (newest first)
- 2026-12-24: created. Why: the user wants one movement standing and one running, and sent a video of each.

# Speed of the game (pictures per second)

Last change: 2026-12-28, the bodies' movements cost less (branch `claude/faster-game`)

## What it does now
- What holds a match back on a phone is the work of the scripts, first of all the movements of the ten bodies, not the detail
  of the men: the user saw 32, 36 and 41 pictures a second with his detailed player, and the same with the lighter one.
- Every saving below gives **the same picture**: the same match is played on both versions, every bone of every player at every
  picture is written, and not one number differs (`tests/speed_lab` with `dump=`, `tools/speed/same.py`).

## Where it lives
- Tools (not in CI): `tests/speed_lab.tscn` (what a step and a picture cost), `tools/speed/profile.py` (function by function),
  `tools/speed/same.py` (two versions, number for number).
- `scripts/gameplay/body_crew.gd` (BodyCrew): the bodies of a picture on several cores.
- Numbers: `data/config/performance.json`.
- `scripts/core/frame_rate.gd` (FrameRate): on a phone that shows less than 54, movements are read every other picture.

## History (newest first)
- 2026-12-28: APK exported with `--export-release`: the engine without its checks for developers, same key, same file name (workflow). Branch `claude/faster-game`.
- 2026-12-28: the match overlay drawn once into pictures (`scripts/ui/drawn_once.gd`): 14 drawing orders a picture instead of 220 to 235; same pixels (tool `tests/overlay_look`). Branch `claude/faster-game`.
- 2026-12-28: the bodies of a picture on several cores (`scripts/gameplay/body_crew.gd`, `body_helpers` in performance.json, suite `tests/body_crew_test`). Branch `claude/faster-game`.
- 2026-12-28: `ClipBlender.blend` and `share_spine` without tables built at every call. Branch `claude/faster-game`.
- 2026-12-28: the way of the ball worked out once a step for all who look (`scripts/physics/ball_forecast.gd`); no look at the posts and the net between the goals (`CourtBounds.resolve`). Branch `claude/faster-game`.
- 2026-12-28: the hidden coded body no longer moved under the 3D one. Branch `claude/faster-game`.
- 2026-12-28: the numbers of `data/config` read once for each body instead of 900 times a picture (`tools/speed/numbers_once.py`, 22 scripts). Branch `claude/faster-game`.
- 2026-12-28: tools to measure a picture and to prove that two versions give the same one. Why: 35 pictures a second on his phone with 0.9.20, the same with the lighter body. Branch `claude/faster-game`.

## Do not undo
- The APK is exported with `--export-release`: with `--export-debug` every script line costs 10 to 20 % more.
- What is on the screen during a match and changes rarely goes through `DrawnOnce`: every line, disc and letter drawn directly is an order for the phone at every picture.
- A body, while it is worked out, writes only what is his: no static table filled on the way (fill it in `BodyCrew._fill_tables`), no other man changed. If two depend on each other in a picture, `BodyCrew.takes(..., in_turn)`. `body_helpers` 0 puts everything back on one core.
- In the scripts of the bodies, `_n("key", x)` in a method is turned into a member by `tools/speed/numbers_once.py`. After a merge that brings new ones: run it again on the scripts that carry its mark.

## How to check after a change
- `tests/speed_lab` with `dump=` on both versions, then `tools/speed/same.py`: "different 0" when nothing should be seen.
- Compare times only between runs made one after the other on a quiet computer; go by the "even" numbers.

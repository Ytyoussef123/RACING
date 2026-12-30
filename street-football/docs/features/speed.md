# Speed of the game (pictures per second)

Last change: 2026-12-30, the passes of an expert, about the same speed (branch `claude/playmaker-passes`). Before that: 2026-12-29, joined with the warm-up and the get-ups (branch `claude/next-version`). Before that: 2026-12-28, the bodies on several cores, the match overlay drawn once, the release engine (branch `claude/faster-game`)

## What it does now
- What holds a match back on a phone is the work of the scripts, first of all the movements of the ten bodies, not the detail
  of the men: the user saw 32, 36 and 41 pictures a second with his detailed player, and the same with the lighter one.
- Every saving below gives **the same picture**: the same match is played on both versions, every bone of every player at every
  picture is written, and not one number differs (`tests/speed_lab` with `dump=`, `tools/speed/same.py`).

- Measures on the same computer, one after the other, a match with the person's buttons on the screen ("even" milliseconds of
  `tests/speed_lab`, drawing on a graphics driver that does nothing: only what it costs the processor):

| | bodies and the rest of a picture | one step of the game | drawing | together | drawing orders |
|---|---|---|---|---|---|
| 0.9.18 (53 to 61 on his phone) | 3.4 | 1.45 | 4.6 | 9.5 | 296 |
| 0.9.20 with the calmer play (about 35 on his phone) | 7.2 | 1.95 | 4.6 | 13.8 | 287 |
| this branch, engine as before | 3.2 | 1.4 | 3.2 | 7.9 | 71 |
| this branch, release engine | 3.0 | 1.15 | 3.3 | 7.5 | 71 |

- With the warm-up and the get-ups in too (2026-12-29, the same measures again on one computer, one after the other, 20 s of match):

| | bodies and the rest of a picture | one step of the game | drawing | together | drawing orders |
|---|---|---|---|---|---|
| d84e6c1, before the three | 7.3 | 2.1 | 3.2 | 12.6 | 296 |
| the three together, engine as before | 3.2 | 1.5 | 1.9 | 6.6 | 73 |
| the three together, release engine | 3.3 | 1.3 | 2.0 | 6.6 | 73 |
| during the warm-up, without the savings | 7.3 | 1.15 | | | |
| during the warm-up, with them | 3.7 | 0.7 | | | |

- His phone takes about 1.85 times as long as that computer: this fits both what he read with 0.9.18 and with 0.9.20 (there a
  picture often holds two steps of the game). It gives 14 to 15 ms for a picture now, under the 16.7 ms of 60 a second. An
  estimate: how his phone shares the bodies between its cores, and what its graphics chip takes, only the phone can tell.
- Under 54 a second the movements are read every other picture (FrameRate): over it, they are read at every picture again.

## Where it lives
- Tools (not in CI): `tests/speed_lab.tscn` (what a step and a picture cost), `tools/speed/profile.py` (function by function),
  `tools/speed/same.py` (two versions, number for number).
- `scripts/gameplay/body_crew.gd` (BodyCrew): the bodies of a picture on several cores.
- Numbers: `data/config/performance.json`.
- `scripts/core/frame_rate.gd` (FrameRate): on a phone that shows less than 54, movements are read every other picture.

## History (newest first)
- 2026-12-30: the playmaker's passes measured with `speed_lab`, 20 pairs of matches of 40 s: scripts 5.88 ms before, 5.97 now (+1.6 %, give or take 1.8: nothing that can be told apart). The search for a way between the opponents looks them up once (`ThroughLane.foes_of`): a quarter of its cost, same ways. Branch `claude/playmaker-passes`.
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
- While the bodies are worked out, `x == null` or `x != null` on something that is null for a long time (the ball in a warm-up, the man he passes to) is not safe on several cores: the engine works that question out again each time, in a place they all share. Ask `is_instance_valid(x)`.
- A body, while it is worked out, writes only what is his: no static table filled on the way (fill it in `BodyCrew._fill_tables`), no other man changed. If two depend on each other in a picture, `BodyCrew.takes(..., in_turn)`. `body_helpers` 0 puts everything back on one core.
- In the scripts of the bodies, `_n("key", x)` in a method is turned into a member by `tools/speed/numbers_once.py`. After a merge that brings new ones: run it again on the scripts that carry its mark.

## How to check after a change
- `tests/speed_lab` plays from the warm-up on with `warm=1` (its pictures are counted apart), `tap=2` starts the match 2 s into it, `falls=0.7` brings somebody down that often, in every way.
- `tests/speed_lab` with `dump=` on both versions, then `tools/speed/same.py`: "different 0" when nothing should be seen.
- Compare times only between runs made one after the other on a quiet computer; go by the "even" numbers.

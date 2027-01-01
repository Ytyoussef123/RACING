# Speed of the game (pictures per second)

Last change: 2026-12-30, what the goal replay costs (branch `claude/goal-replay`, in 0.9.24 on the user's word of 1 Jan 2027, [goal-replay.md](goal-replay.md)). Before that: 2026-12-30, the user's full models are lighter from afar and in the wet ground (branch `claude/lighter-from-afar`, joined to `claude/next-version` on the user's yes). Before that: 2026-12-30, the passes of an expert, about the same speed (branch `claude/playmaker-passes`). Before that: 2026-12-29, joined with the warm-up and the get-ups (branch `claude/next-version`). Before that: 2026-12-28, the bodies on several cores, the match overlay drawn once, the release engine (branch `claude/faster-game`)

## What it does now
- **The user's three men are lighter from afar (`LighterCopy`, 2026-12-30).** The user, Dec 30, on a call: with "Real model" on
  he falls from 60 to about 40. What a picture of a match asks the graphics chip for (2400 x 1080, `tests/real_lab`):

| triangles in a picture, match camera | Light model | Real model before | Real model now |
|---|---|---|---|
| day (`cage_concrete`) | 181,000 | 772,000 | 194,000 |
| night in the rain (`city_night`) | 135,000 | 1,347,000 | 167,000 |

  - By night it was twice as much again: the wet ground is a second picture of everything, seen from under it, and his full
    models were drawn in it too. Points moved by the bones at each picture: 487,000 before (his three men and the light bodies
    that threw their shadows), 41,000 now, 45,000 with the Light model.
  - Time to draw the same instant on a computer without a graphics chip: day 1,715 ms before, 1,079 now (Light model 1,272); night
    1,871 before, 879 now (Light model 1,038). The shapes alone (a picture of 240 x 108): 199 and 64 by day, 301 and 61 by night.
  - From near nothing is taken out, so a celebration gains little: by day 807,000 triangles, 793,000 now; by night 1,374,000, 783,000
    now, and the same picture in 7.6 s before, 6.9 now (Light model 4.0 to 4.7). With the fine copy from near too it would take
    4.2, and it can hardly be told apart there (`close_film` `copy=1`, `time=2`): not done, he was promised every detail from near
    and refused a lighter player on Dec 28. To offer if his FPS still fall in celebrations. (This computer is not steady: 5.1
    to 7.3 s for the same picture; only times taken one after the other compare.)
  - **Not measured on his phone.** That the triangles were the cause is concluded from these numbers and from what he reads (60 with
    the Light model, about 40 with the Real one), after the scripts had been made faster (0.9.21).
- Before 0.9.21 what held a match back on his phone was the work of the scripts, first of all the movements of the ten bodies, not the
  detail of the men: he saw 32, 36 and 41 pictures a second with his detailed player, and the same with the lighter one.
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
- `tests/replay_lab.tscn` (not in CI): what the goal replay costs while they play, celebrate and while it is shown.
- Tools (not in CI): `tests/speed_lab.tscn` (what a step and a picture cost), `tools/speed/profile.py` (function by function),
  `tools/speed/same.py` (two versions, number for number).
- `scripts/gameplay/body_crew.gd` (BodyCrew): the bodies of a picture on several cores.
- `scripts/gameplay/lighter_copy.gd` (LighterCopy): which copy of a full model is worn, chosen before each picture from how many
  pixels a meter of him has on the screen; `body.json` `lighter_copies`. Made by `tools/players/lighter_copies.mjs`. Test:
  `tests/lighter_copy_test`. To look: `tests/copies_look` (full, copy, and full with the camera a quarter of a pixel aside).
- Numbers: `data/config/performance.json`.
- `scripts/core/frame_rate.gd` (FrameRate): on a phone that shows less than 54, movements are read every other picture.

## History (newest first)
- 2026-12-30: the user's full models wear lighter copies of themselves from afar, throw the shadow of the lightest one, and are mirrored as the lightest one. Why: on his phone 60 pictures a second with the Light model, about 40 with the Real one. Branch `claude/lighter-from-afar`.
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
- `man_N_far.glb` and `man_N_mid.glb` are made from `man_N_real.glb`: change the full model and they must be made again
  (`lighter_copies.mjs`, 3 seconds), or he changes shape a few meters away. `lighter_copy_test` fails until then.
- `LighterCopy._last`: by day the lightest copy stays on a layer the cameras see, or the engine leaves its shadow out (he had no
  shadow from near); by night it is the only one of his bodies on the mirror's layer.
- Nothing is taken out of his men from near without the user's word: he refused a lighter version of his player (Dec 28).
- The APK is exported with `--export-release`: with `--export-debug` every script line costs 10 to 20 % more.
- What is on the screen during a match and changes rarely goes through `DrawnOnce`: every line, disc and letter drawn directly is an order for the phone at every picture.
- While the bodies are worked out, `x == null` or `x != null` on something that is null for a long time (the ball in a warm-up, the man he passes to) is not safe on several cores: the engine works that question out again each time, in a place they all share. Ask `is_instance_valid(x)`.
- A body, while it is worked out, writes only what is his: no static table filled on the way (fill it in `BodyCrew._fill_tables`), no other man changed. If two depend on each other in a picture, `BodyCrew.takes(..., in_turn)`. `body_helpers` 0 puts everything back on one core.
- A body never reads the bones of another man while the bodies are worked out (2027-01-01): in a duel one leans on the other, and what he read depended on which core was first (hips that jumped). `ModelBody.keep_trunk` keeps the hips and the neck of the picture before, `Player.body_toward` answers with those.
- In the scripts of the bodies, `_n("key", x)` in a method is turned into a member by `tools/speed/numbers_once.py`. After a merge that brings new ones: run it again on the scripts that carry its mark.

## How to check after a change
- `tests/speed_lab` plays from the warm-up on with `warm=1` (its pictures are counted apart), `tap=2` starts the match 2 s into it, `falls=0.7` brings somebody down that often, in every way.
- `tests/speed_lab` with `dump=` on both versions, then `tools/speed/same.py`: "different 0" when nothing should be seen.
- Compare times only between runs made one after the other on a quiet computer; go by the "even" numbers.

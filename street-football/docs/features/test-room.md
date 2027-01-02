# Test room

Last change: 2027-01-02, the situations of the passes (`PassCases`) (stage 6 of the plan, branch `claude/stage-6-passes`, joined to `claude/next-version` on the user's "Okay, merge all the tree to be in the next version" of 2 Jan 2027, no APK). Before that: 2027-01-02, the situations of the ball at his feet (`BallCases`); the ball is drawn where it was (stage 5 of the plan, branch `claude/stage-5-ball`, joined to `claude/next-version` on the user's "Okay, merge all the tree to be in the next version" of 2 Jan 2027, no APK). Before that: 2027-01-01, curves, circles, running across, tired men and turning away in the sweep, `MOST` lower (stage 4, branch `claude/stage-4-moves`). Before that: 2027-01-01, the balance point of a man who moves (`tips`) and the situations of the sweep open in the room (action 23, branch `claude/stage-3-order`, joined to `claude/next-version` on the user's "Yes, put them in" of 1 Jan 2027, no APK). Before that: 2027-01-01, created: stage 2 of the action plan, actions 14 to 19 (branch `claude/stage-2-tools`).

## What it does now
- **One room for every movement (action 18).** `tests/test_room.tscn`: one situation is played by the real game code and kept (`RoomTape`, on `GoalTape`), then any picture of it can be looked at, forward and back, at 1, 1/2, 1/4 or 1/8 of the speed, from six sides, on any man, with either good foot. Lists on the left, keys in the file. Slow speed exists here only, never in a match. Not in the APK (`tests/`).
- **Marks over the picture (`RoomMarks`), each on or off:**
  - `bones` (14): his joints and bones, left blue, right pink.
  - `feet` (14): a plate under each sole on the ground: green it stands, red it slides (more than 0.25 m/s), white it lands or leaves.
  - `pace` (15): on the ground his speed (blue) and what was asked (yellow); his balance point, white over his feet, pink when it is more than 12 cm outside them. When he starts, turns or stops, also the point his weight presses on with what pulls it: green over his feet, red beside them (a real man would fall).
  - `ball` (16): where the ball went (white), where it goes if nobody touches it (light blue), where it hits something, which way it bends.
  - `why` (17): what he does, what he did before, how long, and why it changed.
- **The balance point** is `BodyWeight` (`scripts/gameplay/body_weight.gd`, `data/config/body_weight.json`: the share of each part of the body, de Leva 1996). `BodyWeight.balance` adds what pulls it (`RoomTape.PULL`: the bend of its way over 0.27 s). Nothing in the game leans by it yet: stage 4.
- **Why a movement changes (`MoveWatch`, `MoveReasons`):** the reason is looked for in what the game knew at that moment (what was asked, the ball, who touched him). A change for which nothing of this is true has none, and that is a fault. Added 2027-01-02, as other matches met them: a teammate or the fence in his way, he brakes to turn, he runs up to a ball that rolls away from him. Still without a reason: a man who walks and stands for a moment though he is asked 1.6 m/s, nobody near (seeds 3 to 6, seen on stage 4).
- **Every movement, pace, direction, foot and man (action 19):** `tests/sweep.tscn` plays 464 situations (410 until stage 6, 383 until stage 5, 334 until stage 4) (`SweepCases`) and lists what is not good enough with one limit for each thing (`PoseFaults.LIMITS`). `check=1` is a test: no kind of fault may come more often than today (`MOST`).

## Where it lives
- `tests/test_room.gd` (the room, on `move_film.gd`), `tests/room/`: `room_tape`, `room_marks`, `room_ink` (lines and arrows), `room_panel` (the lists), `room_list` (every situation, and every recording of `body.json` alone: `only_<name>`), `sole_marks`, `move_watch`, `move_reasons`, `pose_faults`, `sweep_cases`.
- Tests: `tests/room_test.tscn`, `tests/move_why_test.tscn`, `tests/sweep.tscn -- check=1`.

## How to use
    godot --path . res://tests/test_room.tscn                                                    the window
    xvfb-run ... res://tests/test_room.tscn -- case=turn marks=all out=/tmp/f views=right,front   pictures
    for k in 1 2 3 4; do godot --headless --path . res://tests/sweep.tscn -- out=/tmp/s_$k.json men=man_0 feet=right part=$k/4 & done
    python3 -I tools/motion_lab/sweep.py /tmp/s_?.json [before=/tmp/old_1.json,...] [kind=slides] [worst=10]

## What it found (man_0, right foot, of 100 situations: before stage 1, after it, after stage 4)
| Fault | Limit | Before | Stage 1 | Stage 4 |
|---|---|---|---|---|
| a standing foot slides | 5 cm | 78 | 25 | 9 |
| a foot jumps | 8 m/s in one picture | 59 | 26 | 19 |
| a hand jumps | 6 m/s | 26 | 5 | 4 |
| his head jumps | 2 m/s | 24 | 17 | 14 |
| his hips jump | 1.5 m/s | 69 | 71 | 38 |
| a sole goes into the ground | 3 cm | 75 | 2 | 2 |
| his trunk leans to the front | 28 degrees | 9 | 4 | 2 |
| no foot on the ground | 0.34 s | 1 | 10 (4 with `OneFootDown`) | 4 |
| his balance point beside his feet (action 23) | 25 cm for 0.15 s | not measured | 74 | 74 |

- **Hips:** two gaits were mixed by time instead of by their way (`GaitSet.mix`), put right in stage 4. What is left is in passes, shots and tricks at a run: stages 5 to 7.
- **No foot on the ground:** since stage 1 a foot that would slide is carried 4 cm over the ground (`FootSkims`): in braking turns with the ball both were, for up to 0.65 s. Since `OneFootDown` he plants one.
- **Balance, not better after stage 4:** the game starts and turns him faster than a man can, and his back stays upright. Worst when he is stopped hard: a pass at a sprint (1.5 to 3 m beside his feet), starts (0.9 m), turns (0.5 to 0.7 m). The game brakes him harder than a man can: a lean alone does not put it right (actions 26, 27, 33).
- **Twitches:** 47 a minute in a match, all ten men together, he does something else for less than 0.12 s: a run inside a turn, a turn on the spot inside a walk. Actions 20 and 21: one table, with a least time.

## Do not undo
- The marks say nothing about the two pictures in which a foot lands and the two in which it leaves: it is on its way then. Counted, every step was red.
- A foot rolls over its heel, its ball or its tip: the one that goes least says whether it slides.
- `MOST` comes down when something is made better, in the same commit. It never goes up without the user knowing why.

## Known limits
- The room says how he moves, not whether it is beautiful: films on the match camera stay the last word.
- While somebody dribbles, the line of the ball knows how his ball slows down, not when his foot brakes it.

## History (newest first)
- 2027-01-02: `tests/room/pass_cases.gd`, 54 situations of passes (outside of the foot, hard, with a man on him, the same one again, long, first time), in the room and in the sweep: 464 now.
- 2027-01-02: `tests/room/ball_cases.gd`, 27 situations of the ball at his feet, in the room and in the sweep. The room showed the ball where the game had ended (`Ball._process` wrote over the tape): put right. Sweep beside stage 4: a foot that jumps 19 to 20, hips 38 to 38, head 14 to 16, slides 9 to 9.5, no foot on the ground 4.4 to 5.4, balance 75 to 75 of 100. What got worse is in kicks out of a sprint (the last step comes at another moment since the first touch is longer): for the stage of the passes and the shots.
- 2027-01-01: created. Why: the action plan (stage 2): see the truth of each movement in one place, and measure all of them in the same way.

# Goal replay

Last change: 2026-12-30, first version (branch `claude/goal-replay`, from eaed2d5). **Not in `claude/next-version`: it waits for the user's yes to the film.**

## What it does now
- After the celebration of a goal, when they let go of each other, the picture goes dark for 0.2 s and the goal is shown again, at the speed it was played, seen from low down near the goal. Then the kick-off. It takes the place of the 1.5 s in which they run back to their places.
- **Which goals:** every goal that is celebrated, of both sides. Not an own goal (it has no celebration), nor a goal so soon after a kick-off that less than 1.6 s of play is on the tape.
- **From when to when:** from 0.5 s before the pass that made the goal, never less than 3.2 s nor more than about 5 s before the ball is over the line; without a pass there, 3.6 s before. It ends 1.1 s after the goal: 4.3 to 6.2 s in all (32 goals of 32 matches).
- **How long he waits:** 13.4 s from the goal to the kick-off on average, 12.4 to 15.3 in those 32 goals (9 to 10.5 before). **A tap anywhere goes straight to the kick-off**, during the celebration and during the replay (the same `SkipTap`).
- **What he sees:** the same bodies in the same poses as when it was played, REPLAY at the top, the score card, "Tap to skip". No circle, no name, no buttons. The sounds of the ball are heard again (kicks, posts, net, saves), not the horn. The clock and the match stand still; the pause menu stops the replay too.
- **The camera** stands still like a man with a camera on his shoulder (1.15 m high), turns and zooms. 40 places are judged while they celebrate, one a picture: 5 distances from the goal line, 4 from the middle of the goal, both sides. The best one is where nobody stands in front of the ball or the scorer, nobody's back fills the picture, the mouth of the goal is seen, the scorer not from behind. The far side costs 1: left and right change places there, and nothing is built behind the near side. As the whole goal is known, its way is smooth and never late.
- **Where it looks:** at the ball and the scorer until he shoots, then at the ball, and 0.45 s after the goal back to the scorer, unless he is so far from the goal that half of him would be at the edge of the picture: then it stays on the goal and the keeper (`man_share*`, `back_to_him`).

## What it costs
Measured with `tests/replay_lab` on a computer without a graphics chip. His phone takes about 1.85 times as long for the scripts ([speed.md](speed.md), an estimate): **not measured on his phone.**

| milliseconds of scripts for a picture ("even") | a picture | GoalReplay's own share |
|---|---|---|
| play, without the replay | 3.1 | |
| play, written down at every picture | 3.2 | 0.06 |
| the celebration (the camera looks for its place) | 3.7 | 0.1, once 1.8 |
| the replay | 0.5 | |

| triangles in a picture, 2400 x 1080, Real model | day | night in the rain |
|---|---|---|
| play | 215,000 | 195,000 |
| the celebration | 819,000 | 802,000 |
| the replay | 410,000 | 396,000 |

- So the replay should run faster than the celebration before it, whose FPS he knows: nothing is worked out but the joints read from the tape, and the men are farther away (`LighterCopy`).
- Memory: 2.3 MB, taken once when the match begins, the same for any length of match.

## Where it lives
- `scripts/gameplay/goal_replay.gd` (GoalReplay, a node of the match): when it writes, which part is shown, the dark between, the sounds, the end. `Match._play_again()`, `_celebrate()`, `_kick_off()`; `CelebrationShow.rest()`.
- `scripts/gameplay/goal_tape.gd` (GoalTape): the last 7 s as they were drawn: for each man his place, his turn, the place of his hips and the turns of his 22 joints; the ball. The bones that only carry the skin are worked out again (`ModelBody._bend_skin`), the clothes too. `ModelBody.write_pose()`, `show_pose()`, `Player.show_again()`, `Ball.show_again()`.
- `scripts/gameplay/replay_camera.gd` (ReplayCamera): `plan()`, `judge()`, `follow()`.
- `scripts/ui/replay_badge.gd` (ReplayBadge): REPLAY, drawn once. `locale/strings.csv` `MSG_REPLAY`.
- Numbers: `data/config/replay.json` (`on` 0: no replay at all), `data/config/ui.json` `replay_*`.
- Test: `tests/replay_test.gd`. Tools: `tests/replay_film.tscn` (the film as the phone shows it, `skip=` and `party=` for a tap), `tests/replay_lab.tscn` (what it costs).

## History (newest first)
- 2026-12-30: first version. Why: the user, 22:17: "Now I have the idea of the replay after the but ? What do you Think ?", then, asked whether the shot should be in slow motion: "For me, we can have the normal speed." Three kinds of places were filmed first: behind the net (thrown away: the net hides everything), beside the post (he does not see the ball in the net), a few meters inside the pitch (taken). Branch `claude/goal-replay`.

## Do not undo
- Normal speed, no slow motion (user decision, 2026-12-30; also true for every movement).
- What is shown is what was drawn, never the match played a second time: a second match would not be the same one.
- The tape is cut whenever somebody is put in another place (kick-off, free kick, restart, replacement): two pictures before and after it do not go together.
- A man nobody sees has his body worked out at one picture of three: he is written only at those, with his own times. Written at every picture he would go on by jerks when the replay looks at him from another side.
- GoalReplay runs after everything that is drawn while it writes (`process_priority` 90), and before everything while it shows (-10): the reflections of the wet ground, the shades and the steps in the snow follow it.
- Matches played by the tests have no replay unless `MatchSetup.test_replay`.

## Faults seen
- The opponents' keeper seen from near: his shorts show through the back of his shirt when he bends (known since the new clothes, `player-body-and-animation.md` "Faults seen"). The replay often stands near him: to correct before it goes to the phone, if the user wants.
- In a crowd no place sees everything: somebody may pass in front of the ball for a moment.

## How to check after a change
- `godot --headless --fixed-fps 60 --path . res://tests/replay_test.tscn --quit-after 12000`: 0 failure (another match when its own has no goal any more: `-- seeds=5`).
- A film of several goals: by day, by night, on the snow, at both ends, whole and with a tap.
- On the phone: the FPS during the replay beside those of the celebration; the tap; whether 13 s from the goal to the kick-off is too long.

# Which file does what (the player)

Last change: 2027-01-02, PassWays (stage 6 of the plan, branch `claude/stage-6-passes`, joined to `claude/next-version` on the user's "Okay, merge all the tree to be in the next version" of 2 Jan 2027, no APK). Before that: 2027-01-02, the files of the ball at his feet (stage 5 of the plan, branch `claude/stage-5-ball`, joined to `claude/next-version` on the user's "Okay, merge all the tree to be in the next version" of 2 Jan 2027, no APK). Before that: 2027-01-01, the files of going without the ball (stage 4, branch `claude/stage-4-moves`). Before that: 2027-01-01, big files cut into small ones, one table for the ways he moves, one for what he does, one map of the bones (actions 20 to 25 of the plan, stage 3, branch `claude/stage-3-order`, joined to `claude/next-version` on the user's "Yes, put them in" of 1 Jan 2027, no APK). The game looks and plays the same.

## What it does now
No script of the game is longer than about 300 lines: `scripts_test` fails above 310. A big class keeps its name and its public functions; its parts are classes of their own, held in a member of it. A function of a part takes the one that holds it as its first argument (`b: ModelBody`), except the parts of `Player`, which know him (`_p`).

### The player (`scripts/gameplay/`)
| File | What is in it |
| --- | --- |
| `player_state.gd` (PlayerState) | all that is known about him at a moment (the variables of `Player`, which extends it) |
| `player.gd` (Player) | the node: his parts, resets, what others ask of him (`animate`, `watch`, `lead`) |
| `player_steps.gd` (`steps`) | one step of the game: down, led, sliding, in a trick, or where his intent says |
| `player_acts.gd` (`acts`) | which kick, with which foot, how long his last step takes |
| `player_look.gd` (`look`) | what the game tells his body at each picture; where his hands and shoulders are |
| `player_body.gd` (`wears`) | who he is, his body, his kit |
| `player_falls.gd` (`falls`) | slides and falls |

### His body, one layer after the other
`PlayerAnimator` (what he does now) -> `ModelDriver` (how the situation changes it) -> `ModelBody.apply` (the skeleton).

| Layer | File | What it does |
| --- | --- | --- |
| 1. the legs that move | `layer_legs.gd`, `stride.gd` | his stride: the recorded cycles by speed and direction (`data/config/moves.json`, `going.gd`) |
| 2. the legs that act | `layer_acts.gd` | the recording of what he does (`data/config/acts.json`, `act_table.gd`: what may stop it) |
| 3. the upper body | `layer_arms.gd` | the arms that protect, balance or cheer; back and shoulders |
| 4. the ball | `limb_placer.gd`, `leg_placer.gd`, `leg_fold.gd`, `foot_on_ball.gd`, `hand_placer.gd`, `trunk_placer.gd` | feet, hands and head go where the ball and the ground are |
| 5. the corrections | `layer_corrections.gd` | what no body does is taken out, in a fixed order (joins, back, knees, feet held, legs apart, ground, joints, one foot down, ball, weight, soles, toes, hands, arms, wrists) |
| 6. the last pose | `ModelBody._bend_skin` | the bones that carry only the skin |

- **Going without the ball:** `going.gd` (which way of going), `passage_choice.gd` and `passage.gd` (recorded first steps and stops, by the meter), `gait_set.gd` (the recorded ways at each speed: ahead, to the side, backward, each man his own, tired), `body_lean.gd` (how he leans), `turn_back.gd` (the hard turn).
- `body_build.gd` makes a body; `body_clips.gd` has its recordings; `body_places.gd` says where a hand, a shoulder, the trunk is; `pose_mix.gd` and `coded_pose.gd` the pose made by numbers under the recorded one.
- `PlayerAnimator`: `body_travel.gd` (lean, way), `act_clock.gd` (the act goes on and ends), `touch_acts.gd` (touches, sole), `coded_pose.gd`.
- `ModelDriver`: `ball_reach.gd`, `ball_hold.gd`, `body_lean.gd`, `body_way.gd`, `act_weight.gd`.
- `PoseCarry`: `pose_join.gd`, `foot_join.gd`. `KickStance`: `stance_turn.gd`, `stance_carry.gd`, `stance_spot.gd`. `JointLimits`: `arm_limits.gd`. `ClipBlender`: `clip_tracks.gd`.

### The ball, the match
- A pass on the run: `pass_step.gd` (which leg, which moment), `step_ahead.gd` (where the ball and he will be).
- `BallHandling`: `asked_kick.gd` (what the joystick and the buttons ask), `queued_kick.gd` (the kick that waits), `ball_taking.gd`.
- **How a pass is played:** `pass_ways.gd` (outside of the foot, laces, the foot away from a man, which of two swings), asked by `kick_swing.gd` when the movement begins.
- **The ball at his feet:** `touch_choice.gd` (which foot, which part of the shoe), `touch_aim.gd` (which way the touch will push), `dribble_stop.gd` (stopping, the sole that rests, going again), `ball_round.gd` (turning on the spot), `foot_taps.gd`, `toe_poke.gd`, `ball_shield.gd` (the ball protected).
- `Dribbling`: `dribble_arrival.gd` (a fast ball), `dribble_touch.gd` (one touch), `dribble_curve.gd`, `dribble_stop.gd`, `dribble_feet.gd` (which foot; who can take the ball off him). `ChestTouch`: `chest_drop.gd`.
- `match.gd` (MatchScene): `match_referee.gd` (goal, foul, out, end, result), `match_sights.gd` (dust, shake), `match_pause.gd`, `match_teams.gd`.
- `GoalCelebration`: `celebration_walk.gd`, `celebration_places.gd`; `CelebrationGroup`: `group_parts.gd`, `group_ways.gd`. `TeamPlays`: `play_starts.gd`. `CrewBoard`: `crew_slides.gd`. `SaveGame`: `save_reader.gd`.

### One map of the bones
`data/config/bones.json` says which bone is which for every skeleton that is known: ours (Mixamo's names), 100STYLE, Rokoko, CMU. `BoneNames` (`bone_names.gd`) reads it for the game (bodies and recordings), `tools/players/bone_map.py` for the tools. A skeleton with other names: add it there, nowhere else.
- The names are not all: two skeletons do not rest in the same pose, so a recording goes through a tool (`mocap.py`, `style_moves.py`) that copies how each bone is turned in the world.
- Checked with a recorded person's walk, jog and side steps (100STYLE) on the seven bodies: the foot on the ground goes 0.01, 0.09 and 0.08 m/s.

### Where a man would lose his balance
`BodyWeight` (`body_weight.gd`, `data/config/body_weight.json`) says where his weight is, and `BodyWeight.balance` the point on the ground it presses on with what pulls it: a start, a turn, a stop. Over his feet he keeps his balance. The test room draws it (green, or red beside his feet), the sweep counts it (`tips`: more than 25 cm beside his feet for 0.15 s).
- Measured today: 74 of 100 movements. Most of all when he is stopped hard for a pass at a sprint (1.5 to 3 m), in starts (0.9 m) and in turns (0.5 to 0.7 m). **Only measured: nothing in the game leans by it.** After the recorded starts, stops and turns of stage 4 it is still 74: the game speeds him up and turns him faster than a man can, and his back stays upright (the user's wish).

## Do not undo
- `layer_corrections.gd`: the order of the corrections. Each one starts from what the one before left.
- A part is declared as a member of the class that holds it, never made again in a picture (memory, speed).
- The same match must stay the same after a cut: `tests/same_match.tscn` in both versions prints the same lines, to the last digit.

## How to check after a change
`tests/scripts_test.tscn`, `tests/acts_test.tscn`, `tests/bones_test.tscn`, then `tests/same_match.tscn` in the version before and after.

## History (newest first)
- 2027-01-02: the files of stage 5.
- 2027-01-01: `passage.gd`, `passage_choice.gd`, `gait_set.gd` (stage 4 of the plan). Branch `claude/stage-4-moves`.
- 2027-01-01: actions 20 to 25 of the plan "a professional 5v5 game", on the user's "Yes, go on" of 16:29. 18 scripts were over 300 lines, the longest had 1,036. Branch `claude/stage-3-order`.

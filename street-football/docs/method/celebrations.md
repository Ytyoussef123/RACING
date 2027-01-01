# Method: goal celebrations

Feature files: `../features/match-flow.md`, `../features/player-body-and-animation.md`.
A celebration is not one animation. It is a small scene: the scorer, his teammates, the others, the
camera and the return to the kick-off. Most of our problems were around the movement, not in it.

## The scene the user wants

1. He understands the goal (0.25 s), then runs 7 to 8 m with open arms.
2. His celebration: arms up, leap, or a slide on the knees of about 1.5 m. Then he **stops**.
3. The camera is down beside him, close. Teammates run to him and **hold him**: the hug, or three men side by side (2026-12-28). The others clap or raise their arms, each differently.
4. The opponents stay away and walk back.
5. Arms come down, he gets up, they run back together.
6. Kick-off: everybody stands normally. Goal to kick-off: 9 to 10.5 s until 0.9.23, and a tap skips it. (Since 0.9.24, in place of 5, the goal is shown again, then the kick-off, 12.4 to 15.3 s in all, [goal-replay.md](../features/goal-replay.md).)

Royal and proud: straight body, calm heads.

## Steps

1. Get the movement: see [movements.md](movements.md). Today: `joie_poings`
   (posed in `tools/players/human_moves.py`: two steps, both fists up, pulled down, one more punch, arms open; the feet are
   keyed on the court with `went`), `joie_bras` (when he lands after the leap), `joie_saut`, `joie_genoux`
   (recorded football pack).
2. `data/config/body.json`, `model_clips`: a new action whose name **begins with `celebrate`**. `clock`
   says which moment of the recording is played when; `turn_degrees` turns a recording that faces another way.
3. `data/config/animation.json`: add it to `celebrations`, give its `<name>_seconds`, and add it to
   `plant_free_actions` if his feet leave the ground or slide.
4. `data/config/celebration.json`, `ways`: how far he runs, his speed during the movement (`speeds`,
   **measured on the recording**), `hold`, `ends_turned`, and what comes after (`then`: get up, land).
5. The scene itself is `scripts/gameplay/goal_celebration.gd`. It leads everybody; the computer's players don't.
6. Film it. First without a screen, to find the seed and the frame of the goal, then the video:

       godot --headless --fixed-fps 60 --path . res://tests/celebration_film.tscn -- out=/tmp/x.json seeds=2 way=<name>
       python3 tools/motion_lab/celebrations.py <page folder> before=<a.json> after=<b.json>

   For the video as the phone shows it: `tests/celebration_video.tscn` (its first lines give the command).
7. Film **until after the kick-off**, and every celebration, not only the new one.
8. Show before / after videos, before on top. The page: [celebrations](https://claude.ai/artifact/7nTyfWM9rWm1GfXiAV6TM4).

## A movement for two or three men

1. Pose it in `tools/players/together_poses.py`: every man in the **same frame**. The scorer is at 0 and looks
   along +z at the first teammate; the camera is on the +x side. Say who touches whom, where and when (`holds`).
2. `python3 tools/players/together.py`, then `godot --headless --path . --import`: writes `together.glb` and `together.json`.
3. Name it in `celebration.json` `groups` and, for a celebration, `together` and `together_after`.
4. Look at it from all sides, without playing a match:

       xvfb-run -a -s "-screen 0 640x480x24" godot --path . --rendering-driver opengl3 --resolution 640x480 \
         res://tests/close_film.tscn -- out=/tmp/f way=celebrate views=game,front,left,right,back from=60 to=400 every=6

5. How deep a body goes into another one: the same tool with `dump=/tmp/d.json` (no screen), then
   `python3 tools/motion_lab/inside.py /tmp/d.json`. Up to 5 to 7 cm is cloth. More: look at that picture.
6. Try other scorers (`who=`), the opponents (`team=1`), other starts (`spot=`, `order=`) and a wall nearby:
   widths, sides and arrival times change with each.

## Problems we had, and what fixed them

| What was seen | Cause | Fix |
|---|---|---|
| He slides at once, and for 10 m | The computer still moved him under the animation | `GoalCelebration` leads him, with the speeds of the recording |
| Opponents stand in the middle of the party | They kept their match jobs | They keep `others_room` 5 m away |
| "The players keep the position of the celebration" after the kick-off | Nothing ended the movement, up to 5 s long | `Player.reset_to` clears the pose at **every** restart |
| "The players swung their heads" | After the leap the body was turned 90° by the recording, the head still looked the old way: 121° between them | `Player.face_now` turns him first; the head is slower and limited while he watches somebody |
| Four players frozen in the same pose | One coded pose for all the teammates | A different reaction for each (`mates_cheers`) |
| Head thrown back 50° | The recording, plus the new straight posture | Limit in `posture.gd` |
| The wall can hide his legs | He stops too near it, on the camera side | `wall_room_camera` 4.5 m |
| On a big pitch the teammates arrive when it is over | They run slower and come from farther | He waits up to 0.8 s for two of them (`mates_wait_*`). Making them start sooner pushed him along on his knees |
| Hands go through the chest when they let go | Each arm goes home by the shortest way | The arms are withdrawn beside the body, and all let go in the same second (`_go_out`) |
| An elbow turns over in one picture | The elbow has two solutions on a straight line | It keeps the side it has, and turns no faster than `hands_elbow_rate` |
| A teammate jumps 1 m to his place | He was put at his place when he was still far | `CelebrationRun`: a curve that ends there at the right time, at a speed a man has. Too far: he does not hold |
| A teammate stands still for one picture as they take him in, then lurches | His movement began at rest, or his run ended one picture early | He joins with the speed he has (`drift`), and his last strides are paced to that moment (`group_pace_*`) |
| A man is late, turns away, then comes back | The group decided to wait only after he had been told he was late | `_last_moment`: one rule for who can still come |
| Legs crossed under the third man, unseen behind the others | His two feet were exchanged in the poses | `together.py` prints `LEGS CROSSED`; look at each man alone too (`close_film` `look=1..3`) |
| He leans back as he steps away | The game kept his feet in place (`FootPlanter`) and they came late | `plant_free_parts`: his feet go as posed in those seconds; slow steps go up first (seventh number of a step) |
| Two hands on the same spot of his back, one inside the other | Both teammates were given `blade_left` | Each hand has its own place; an arm round a back ends on the side (`flank_*`), where a wrist can lie flat |
| A teammate runs round in circles beside the scorer | He came too early and kept running to where the hug will be | He waits a few steps away (`group_waits`) |
| They hug through a wall, or nobody comes | The scorer stopped beside the wall | The side away from the wall is taken, and he stops 1.6 m from it (`way_wall`) |
| A head fills the picture | An opponent or the keeper walked past the camera | They walk clear of its place, and the keepers cost points when it is chosen |
| An old seed no longer scores the same goal | Any change of the gameplay changes the match | Look for a new seed for "after"; compare the scene, not the goal |

## The goal shown again

1. Find goals: `tests/replay_film.tscn` without a screen, with the `--resolution` of the film, one run a seed: it prints who scores, the frame of the goal and from where the replay is seen (`cost`: 0 nobody in the way, above 1 a crowd).
2. Look at one picture of twenty of each replay, small, several goals on one sheet. Then the film.
3. A new place for the camera: `view=5x8`, then `places_out`, `places_beside` in `replay.json`.

| What was seen | Cause | Fix |
|---|---|---|
| From behind the goal nothing is seen (2026-12-30) | Our net is drawn with thick white strings | No place behind the goal |
| The ball is in the net and he does not see it | The camera was beside the post, the wall hid the goal | The mouth of the goal must be seen (`edge_cost`) |
| Empty sky and a bare wall behind them | Seen from the far side: nothing is built behind the near one | The far side costs 1 (`far_side_cost`) |
| A back fills the picture for a moment | Only the average of the replay was judged | The worst moment counts by itself (`big_man`) |
| The replay ends on an empty goal | After the shot it only looked at the ball | 0.45 s after the goal it comes back to the scorer (`back_to_him`), unless he is too far away to fit |
| By night the ground mirrored another picture for one picture after a tap, and the ball was not there yet (2026-12-30) | The film, not the game: the tool drew with `force_draw()` before the end of the step, so everything placed in that step was one picture late | `tests/replay_film.gd` lets the engine draw (`frame_post_draw`) |
| The ball is out of the picture in the first second | It was between the ball and the scorer, too far apart for any lens | It goes with the ball then (`_keep_the_ball`) |

## Check before showing

- [ ] Run, movement, stop, reactions, return, kick-off: the six moments, for each celebration.
- [ ] Heads in line with the bodies in every image, for the scorer **and** the teammates.
- [ ] At the kick-off, nobody has an arm up or a bent body.
- [ ] No two teammates do the same thing at the same time.
- [ ] No opponent inside the group. Nobody inside a wall or inside another player.
- [ ] Filmed with the user's own men.
- [ ] Hug and line: every hand lies on a body, none in the air or inside; the feet do not slide; no legs crossed; hips and hands without a jump when somebody joins (speeds from `dump=`).
- [ ] The tap to skip, during the run, during the hug and at the end.
- [ ] `celebration_test`: 0 failure (it checks distances, heads and poses, not beauty). It films nothing: `-- only=celebrate_knees` runs one celebration.

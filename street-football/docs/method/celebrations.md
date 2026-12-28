# Method: goal celebrations

Feature files: `../features/match-flow.md`, `../features/player-body-and-animation.md`.
A celebration is not one animation. It is a small scene: the scorer, his teammates, the others, the
camera and the return to the kick-off. Most of our problems were around the movement, not in it.

## The scene the user wants

1. He understands the goal (0.25 s), then runs 7 to 8 m with open arms.
2. His celebration: arms up, leap, or a slide on the knees of about 1.5 m. Then he **stops**.
3. Teammates run to him, each with a **different** reaction: a hand on his shoulder, arms up, clapping.
4. The opponents stay away and walk back.
5. Arms come down, he gets up, they run back together.
6. Kick-off: everybody stands normally. Goal to kick-off: 6.4 to 6.8 s.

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
| An old seed no longer scores the same goal | Any change of the gameplay changes the match | Look for a new seed for "after"; compare the scene, not the goal |

## Check before showing

- [ ] Run, movement, stop, reactions, return, kick-off: the six moments, for each celebration.
- [ ] Heads in line with the bodies in every image, for the scorer **and** the teammates.
- [ ] At the kick-off, nobody has an arm up or a bent body.
- [ ] No two teammates do the same thing at the same time.
- [ ] No opponent inside the group. Nobody inside a wall or inside another player.
- [ ] Filmed with the user's own men.
- [ ] `celebration_test`: 0 failure (it checks distances, heads and poses, not beauty).

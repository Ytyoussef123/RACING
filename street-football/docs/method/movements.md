# Method: movements and animations

Feature files: `../features/player-body-and-animation.md`, `motion-lab.md`, `motion-series.md`,
`passing-and-receiving.md`, `crossing.md`, `motionforge-pipeline.md`.

## Which way to make it

We tried five ways. From the best to the worst:

1. **A video made with Google Flow, then DeepMotion** (file BVH). The way we use now: long pass, cross on the run, control, cross from the wing.
2. **A recorded player** from a free collection (the football pack given by the user, CMU). Very good
   when the movement exists there: pass, shots, tackle, celebrations. Look there first: it is ready and free to sell.
   Same rank: **a movement chosen in Mixamo on our own man** (`football/player-fbx/striker_player.fbx`, given to the user; jogging shot, 2026-12-28). Same bones as the game: nothing to guess, real speed, seen from every side.
3. **MotionForge** (the user's app), one GLB with all the movements: some turns.
4. **Following a video image by image on this computer** (`track_video.py`): guesses the depth, only a help.
5. **Posing by hand** from pictures. The user: better, but not realistic. Last choice.

## Steps

### 1. Choose and prepare

1. **One movement at a time.** Say which one, and in which situations the game plays it.
2. Record "before" (keep the file, it can't be made again after the change):

       godot --headless --path . res://tests/motion_lab.tscn --quit-after 20 -- out=/tmp/before.json only=<case> [star=<player id>]

### 2. The video (the user's part)

3. Give a prompt for Google Flow with all of this in it:
   - 5 seconds, one continuous action, **already running in the first image**, one kick, and he
     **keeps running to the end**. No standing before, no stop after.
   - "Real-time normal speed, no slow motion, no cuts."
   - One fictional anonymous amateur who does not resemble any real person, plain fitted clothes, no
     logo. Avoid "football player" and "athletic": Flow took him for a celebrity and refused.
   - Exact side view, camera fixed at waist height. Don't write "tripod": one can appear in the image.
   - Whole body and **both feet always visible**, bright even light.
   - For the front view, ask to change only the camera of the same video.
4. Check the video **before** DeepMotion: two normal legs, feet always in the image, right foot, no
   stop, no cut. If not, make another video.
5. DeepMotion: one player per video, export **BVH**.

### 3. Into our game

6. `tools/players/captured_moves.py`, table `TAKES`: a name, the foot that kicks (`kick`) or the
   moment he touches the ball (`touch`), `contact` 0.45, `length`, and **`slowed`**. Our three files
   were about **2.5 times too slow**. Measure: on a long pass the foot goes 12 to 16 m/s, and the
   knee goes from bent to straight in 0.10 to 0.15 s.

       python3 tools/players/captured_moves.py <file.bvh> <name>

   The clip goes into `assets/art/players/motions/motions.glb`. The BVH stays out of the repository.
7. Show it beside the movement of today, before it goes in the game:

       python3 tools/motion_lab/pack.py <page folder> before=/tmp/before.json
       python3 tools/motion_lab/bvh_case.py <page folder> <file.bvh> [case of CASES]

   DeepMotion gives no ball: we add it. The page is the artifact
   [Mouvements des joueurs](https://claude.ai/artifact/TiKFyEwGPXzQiKe4LidL4K). Read the live version
   again before publishing, and keep its other parts (Séries, Tactiques). It opens at normal speed.
8. After the user's yes: `data/config/body.json`, `model_clips`: change **only `anim`** of the action,
   and set `start` to the contact (0.45). Keep the old clip in the file, to be able to go back.

### 4. In the match

9. Look at the movement **before** and **after** it: does he slow down, freeze, or turn twice?
   (`tests/series_lab.tscn`, `LINK` lines: the largest jump of a limb.)
10. Film a real match and read it with `tools/motion_lab/audit.py`.
11. Test the neighbour movements too (sprint, U-turn, first touch): a change often breaks another one.

## Problems we had, and what fixed them

| What was seen | Cause | Fix |
|---|---|---|
| The hips jump at each step, at speeds between two recordings (2027-01-01) | Two strides of different lengths were mixed by time: the foot on the ground goes at neither speed | Give each its share of the way, not of the time (`GaitSet.mix`) |
| The feet slide in a recorded start or stop (2027-01-01) | The recording was played by the clock, the game speeds up and brakes twice as hard as a man | Play it by the meters he goes (`Passage`); let him brake a little less hard (`stop_braking`) |
| A foot passes over the ground instead of landing, at the second step of a start (2027-01-01) | The code that joins two movements took the landing for a jump and softened it away | A foot that has just come down is never a jump (`PoseCarry`, `stands`). Draw the height of each sole at each picture, not only of the ankle |
| After cutting a big file in parts the game was 12 in 100 slower (2027-01-01) | A value of another object costs several times one of its own, thousands of times in a picture | Read it once at the top of the function; lists instead of tables of names; measure before and after on an idle computer (`speed_lab`) |
| The same version differs from itself (2027-01-01) | Too many games at once on the computer: two threads meet in another order | At most three games at a time when two versions are compared picture by picture |
| He passes, then turns his back on the ball and runs off while it is still on its way (2026-12-29) | No movement was at fault: his next job began a quarter of a second after the kick. A film of the kick alone does not show it | Look at the second after a movement too, in whole matches (`watch_pass_lab`), and let the next job wait until what he watches is over (`PassWatch`) |
| He sets off the other way and his legs run backward, then forward, for some pictures (2026-12-29) | His run began before his body had come round | He comes round first with small steps and gathers pace as his body points there (`PassWatch.come_round`) |
| The ball goes through his front knee as it falls from his chest (2026-12-28, chest control) | In the recording he goes down on his legs: his knee is 25 cm in front of him, where the ball falls | Measure the ball against his skin at every picture (`chest_film`, `skin=1`), and let it leave a little slower and farther in front |
| A movement made standing, played on the run: his back leans 15 degrees more to the front than in the file (2026-12-28) | Only his legs were given to the stride, but the hips of a run lean forward and carry the back | The hips lean as in the clip, the thighs keep their way in the world (`ClipBlender.blend`, `upright`) |
| Two versions differ by 2 mm although nothing changed (2026-12-28) | `chest_film` dumps move a little from run to run | Compare the version before with itself first |
| A skill move asked in a sprint did nothing (2026-12-26, side dodge on SPRINT) | Between two sprint touches the ball rolls ahead and nobody holds it (`possession.holder` null about half the time) | A move asked by a button waits (`kick_buffer_seconds`) and plays when the ball is at his foot. Film a move in a sprint, not only from a standstill: `tests/skill_film.tscn` |
| "Only the big defender has the new reception" (2026-12-26) | `receive_front` played only below 2.5 m/s and within 50 degrees | Every speed, 80 degrees, `receive_front_run_weight` on the run. Check which clip each receiver plays: `tests/fix_film.tscn -- case=receive` prints them |
| "It should be exactly the same" as his video (2026-12-27, volley) | DeepMotion's leg swing lagged the video by about 0.08 s around the kick | Compare stills of the video and `tests/clip_film.tscn` frame by frame (foot height, contact, follow-through); re-time the BVH (football/volley/tools/retime.py) before `captured_moves.py` |
| "Why you have kept the movement of DeepMotion as a slow motion?" | The video is about 2.5 times slower than life | `slowed` in `TAKES`; check the speed of the foot |
| All movements look slow on the page | The page opened at half speed | It opens at normal speed |
| Useless gestures before and after the kick | The video began standing and ended with a stop | Already running, keeps running, 5 s |
| Flow refuses: celebrity | "Football player", "athletic" | "Anonymous amateur who does not resemble any real person" |
| Feet slide | The body moves faster than the steps | `FootPlanter`; the clip stays on the spot, the game moves the body. `feet_test`: average 0.3 m/s at most |
| The kick has no strength although the leg swings (2026-12-27, long ball, volley) | The foot is placed at the ball before the contact and waits there (its speed picture by picture: 18, 18, 2, 3 m/s), or the standing foot is still in the air at the ball | Print the speed of the foot around the contact and the height of the standing ankle. The foot's goal comes from behind the ball at `reach_strike_speeds` and afterwards the movement goes on by itself; the standing foot aims where his leg reaches `down_before` seconds earlier (`stance_steps`) |
| A pass or kick is smooth and still does not look human (2026-12-27, the pass) | The recording is another movement: a hard kick at a dead ball, chest thrown back | Do not smooth over it. Print the angles at the contact (chest, pelvis, both knees, arms) beside what a person does, and rebuild those moments in `tools/players/human_moves.py` |
| No time to swing the leg: the ball leaves 0.12 s after the finger | The movement starts when the finger lifts | Use the time the button is held: `PassReady` (standing only) |
| He hops to put his standing foot beside the ball | The stride is at the wrong moment | Let him play it in his stride (`KickStance.in_stride`) |
| The leg stops at the ball, the pass looks weak | The foot was held at the ball | The foot lets go at once and finishes its swing |
| Stiff legs, he brakes when PASS is held on the run | The body waited in the wind-up pose | A held button never brakes or freezes him: `run_on.gd`, `model_windup_weight` 0 |
| After a new run, the leg no longer goes back before a shot | `hard_enter` still belongs to the old run, or the join (`carry_seconds`) lasts longer than the back swing | Measure `hard_enter` on the new run; `carry_shot_seconds` |
| A captured kick has no link with the run | The clip starts at a fixed moment, whatever the stride | Let the stride choose the moment and how long the swing lasts, land into the running cycle (`HardShot`, `hard_enter`); measure with `tools/motion_lab/smooth.py` on several strides (`press=`) |
| Good from the camera of the video, wrong from the other sides | One view says nothing about depth | Look from the right, left, front and back before showing it (`kick_film -- view=right/left/front/back/game`); prefer a movement recorded from every side and take the idea from the video |
| The leg freezes, then jumps at the ball | PoseCarry takes a fast leg for a jump | The movement needs an entry in `kick_shapes`, even with zeros |
| The foot stops at the ball | It is held where the ball was | `foot_follows`: what the foot was away from its movement fades, the movement goes on |
| The legs cross after the ball | The recorded man swings across his body | `out` and `out_other` in `kick_shapes` (degrees each leg stays on its own side); measure the ankles from the front |
| The foot has already passed the ball at the contact | The clip's contact is a few hundredths late | Print toe and ball one frame before the contact; move `start` earlier, and `hard_enter` by the same |
| The legs cross at the ball | The man of the video leans to one side, the ball of the game is in front | Less side lean (`soft` in `captured_moves.py`), hips over the standing foot (`hard_aside`), standing foot set beside the ball |
| The pass leaves late after the button | A long swing before the contact | At most 0.12 s for a person's kick (`kick_swing_button_max`); an early tap waits for the ball. Measure with `tests/button_delay_lab.tscn` |
| Short, broken strides, the knee snaps straight (2026-12-27) | The foot was planted in the middle of its swing, when it passes low | It lands only once it goes slowly over the ground (`plant_land_speed`). Look at the foot's speed in the world, not only its height |
| A jolt at each join although the pose is joined (2026-12-27) | The join began from a stop: a leg at 12 m/s was halted in one picture | Keep the speed (`Glide`). Measure with `tools/motion_lab/joints.py` |
| The kicking leg flies over the head, or swings far beyond (2026-12-27) | The gap to the old pose was added to a swing that goes back and forward again before the join is over | Go between the two poses (`PoseCarry._leaves`), do not add the gap |
| The foot stops at the ball, then goes on (2026-12-27) | The foot was held at the place of the ball after the contact | `foot_follows`: it keeps only what was missing at the contact |
| The foot goes through the hip on its way to the ball (2026-12-27) | A straight line from behind him to the ball | `LimbSolver.swing` |
| The limbs jump between two movements | Each clip began from its own pose | `PoseCarry` starts each one from the pose he is in |
| He turns twice when he receives | He faced the ball, then his way | One turn, toward the meeting point (`reception.gd`) |
| He is folded in two when he turns back | Pose made by hand | A recorded turn |
| He starts and stops like a robot | Too much acceleration | Softer values in `player.json` |
| The U-turn became late after a change of the sprint | The ball went further ahead | He brakes at once. Test the neighbours (step 11) |
| The ball leaves before the foot is there (2026-12-26) | It depends on the stride: one film looks right, the next one misses by 0.7 m. The foot's speed limit held it back | `carry_kick_change`; check 6 strides with `tests/kick_film.tscn -- press=62` to `86` |
| Kicks look small (2026-12-26) | A button kick enters the recording 0.12 s before the ball, after the backswing | `KickShape` adds it without making the button slower |
| Two different kicks look the same | One gesture for both | One clip per situation; compare them side by side |
| The kicker in the video is left-footed | | Mirror it, our clips kick with the right foot (`mirror` in `TAKES`) |
| DeepMotion file from a video whose camera follows him: he floats, slides, the leg never goes through the ball (2026-12-27) | It takes the camera as still and guesses the depth | Look at the BVH **from the side**, not only from the camera. Then solve it again: tools and steps in the project folder `football/hard-shot/tools/` (camera from the background, joints from `track_video.py`'s model, feet planted), film with `tests/video_film.tscn` |
| A real video is not slowed down | Only the Flow videos are | Measure the foot first (12 to 17 m/s in a hard kick = real speed, `slowed` 1) |
| DeepMotion files of the same movement from several sides (2026-12-27): each one has other wrong hands, arms and head | One camera guesses the depth | Do not pick one: read the joints in every video (MediaPipe), line them up on the ball, solve one body seen by all the cameras, start from the front file. Tools: project folder `football/wing-cross/tools/` |
| Three videos of "the same" movement do not fit | They are three takes | Line them up at the strike and at the steps (a small stretch of time); where they differ, let one of them decide |
| A leg flies back for two pictures when a movement starts | A jump that was still fading was counted twice | Fixed in `PoseCarry`; look for it with `smooth.py` on 8 strides, one film does not show it |
| Good from the side of the video, bad in the game | Checked from one side | Film from the four sides and the match camera (`tests/cross_film.tscn`), at a run, a sprint and standing, before showing it |
| Movements vanish from `motions.glb` | `build_motions.py` without `--add` writes the file again **without the DeepMotion clips** | Use `--add <name>`; after a full build, run `captured_moves.py` again for the three of them |
| "... is already in motions.glb" | The tools never replace a clip | Take the `motions.glb` that does not have it |

| The user's movement has a body that lives, ours is stiff (2026-12-28, jogging shot) | Our layers hold the body back: half of the recorded lean, lower hands, chest near the hips, lean of the run added | `own_lean`, `own_arms`, `own_waist` in `body.json`. Compare chest, arms and hips with the file at the back swing, the ball and the top of the leg, in degrees |
| "The back is inclined to the front" (2026-12-28, jogging shot) although chest and arms match the file within 1 degree | The angles of the bones say nothing about the line of the whole body. In the game he runs on over the standing foot faster than the man of the recording: the leg, then everything above it, tips forward | Measure lines from the side, not only bones: standing foot to hips, hips to neck, foot to neck, against the file. Keep the hips where the file has them over the standing foot (`hard_travel`), let that foot go when the file does (`hard_jump`). Compare at the same moment of real time too: a landing played faster shows its rounded back sooner; open the chest there (`kick_shapes` `fold`, negative) |
| A Mixamo file on our man (FBX) | | `captured_moves.py <file.fbx> <name>` reads it (`pip bpy`). `slowed` 1.0; `hit`: the picture where the foot is lowest and fastest. The mirrored file adds nothing: the game mirrors |
| His landing is too long for a match, but cutting it snaps the knee | The movement was left too soon | Keep all of it, play it a little faster after the top of the leg (`hard_after`: seconds in the game, seconds in the movement), with a smooth change of speed |
| The foot meets the ball one picture late or early, by the stride | The last step does not last a whole number of pictures | `hard_on_step` |
| The standing foot goes through the ball while it comes down | The hips go aside only at the contact | `hard_aside_from`, `hard_aside_by`: aside before that foot is down |
| "Before and now" differ by 30 cm although nothing was changed | The standing pose is drawn from a number that changes with the code | `kick_film` always starts from the same pose; then unchanged movements give 0.00 mm |
| A leg is thrown from in front of him to behind him in 4 pictures (2026-12-28, chips) | At some strides the kicking leg is in front when the button is let go, and the clip starts with it behind | Give those strides a whole step (`hard_lead` by phase of the stride: 0.17 s in the good ones, 0.3 s in the others), or let him use the other leg. Sweep 12 strides (`press=`), not one |
| The standing foot lands, then slides 10 to 30 cm (2026-12-28, chips) | Its place was taken from where the ball rolls now, and he slows down after a sprint: the place moved while the foot was going there | Work out the ball and his body at the strike once, with the braking the game will give both (`HardShot.ball_then`, `chip_slows_most`); let the foot leave sooner (`hard_stand_from`) |
| His calves touch before and after the ball when he sends it further to the side than in the file (2026-12-28, chips) | The standing foot was placed from the ball: turned further, it stood in the way of the kicking leg; and his hips ran straight on beside the foot that had landed across | Place that foot from his body, turned with it (`chip_stand_turns`); hips over the foot he lands on (`ChipPass.over_foot`); measure the distance between the two shins at every picture |
| At a sprint the foot comes down on top of the ball (2026-12-28, chips) | He has caught up with the ball and it cannot be pushed ahead in time | The body waits that much behind, for the look only (`ChipPass.short`) |
| Toes inside the ball although "the foot is on the ball" (2026-12-28, chips) | The ankle was measured, not the toes | Measure the toe bone along the way of the ball: 0.11 to 0.14 m behind its middle |
| A movement on the ground (slide) lies too low, then a knee goes into the ground when he gets up (2026-12-28) | The hips go down for a foot that cannot reach its place | `LimbPlacer.drops` false for the whole movement |
| He slides well alone, badly beside a man: his foot goes back for a ball that has passed, his legs go into the other's | Checked alone only | Film and measure it on a man from the side, in front, behind and beside, at 4 strides each (`tests/slide_film`, bones of both men in the dump), and with the movement before on the same tackle |
| Lying, he stands upright in 0.1 s | Another action begins (a pass, a ball that comes) while he is still down: seen only in a real match | Look at real matches too (`tests/slide_match_film`), not only at the staged ones. What he does from the ground is played from the ground (`SlideTackle.lies`) |
| He spins on his knee | The game turns him while he gets up | Hold the way he is shown until he stands on his feet, then turn |
| His file lasts longer than the rule gives him | | Do not change the rule. Play the recording a little faster, more while he gets up, and say how much. Measure with the old movement on the same tackle: same way, same picture for the ball |
| Two branches both add a clip to `motions.glb` and cannot be joined | It is one binary file | A big new movement gets its own GLB (`captured_moves.py <fbx> <name> <new.glb>`) |
| His file and the game on film do not match although the numbers do | The player of the FBX goes on while a picture is drawn | `tests/file_film.gd`: moved by `seek` only |
| Several files of the same movement in other directions (2026-12-28, side passes) | One clip for each would jump from one to the next | Line them up at the strike, measure where the ball and the standing foot are in each: when these places are close, mix the two neighbours for every way in between |
| His legs run on while his chest finishes the movement, and he bows to the front | The spine turns with the hips under it | Keep the chest's own turn and the line hips to neck (`ModelBody._turn_back`) |
| On the go he tips to the front although hips to neck is right (user, twice: "the back... inclined to the front") | The game carries him on while his foot stands; measured from the hips it did not show | Measure from the **standing foot** to the neck, the upper back and the neck, beside his file, from the step before the ball until he runs again. Keep his body over that foot and let it catch up in the air; where it cannot be done, play the old movement |
| A turn on the spot looks like a spinning top (2026-12-29, user: "so quick", "not natural") | One constant turning speed from the first picture to the last, and the way he goes changes before his body | Let the turn gather speed and die out, let him set off only as he comes round, shoulders before hips before feet, and a foot on the ball for each kind of turn |
| The sole "on the ball" is inside it, seen only from very near (2026-12-29) | The ankle was put at a height that forgets how thick the foot is, and the toes hang | Lay the foot flat first, then put the toe joint one sole above the top of the ball (`foot_rolls`). Look at each contact with `near=2.4 aim=0.3` |
| A foot, hand or thigh goes into the ball | The reach aimed at the middle of the ball | Aim at its skin (`LimbPlacer._ankle_at_ball`), then `BallApart`, `BallRoom`; measure on the skins with `tests/ball_skin_lab` |
| Both feet in the air too long before a touch or in a turn | The movement began before the ball was there, or the stride did not know when it would come | `Dribbling.next_touch` for the stride, `cut_before_touch` for the cut |
| A foot jumps 20 cm in one picture as the legs pass each other | The side it goes round was a sign that flips at once | Ease the signed distance, not its size (`LegsApart`) |
| Now and then the standing foot stands 20 cm beside its place, one film is right, the next is not | `FootHold` caught it on its way (low and slow enough) | Hold it only once its join is over (`PoseCarry.away`). Measure many cases in a row, on the three men: one case alone did not show it |
| Hands go into the ground when he pushes himself up (2026-12-28, getting up), and the numbers of the wrists are good | In the recording the hand goes on in line with the forearm: the wrist is on the ground, the hand is 10 cm under it | Measure the skin of the hand, not the wrist (the points of the mesh that hang from the bone). Open the hand onto the ground, raise the wrist for it, hold it (`HandsDown`) |
| Joining two movements on the ground, a knee flips to the other side in one picture, and the whole body jumps up 20 cm | The knee cannot go through the ground: the way out changes side. Or the foot is wrung against its knee: `JointLimits` turns the whole leg | Choose the side where it ends (`reach(last=)`), smooth the way the knee points, let the foot go with its shin before the knee bends |
| A recorded get-up turns and travels; the game knows only the player's place and way | | Record it from the way he faces at the end, turn the player when he falls, move him along the way of the hips (`GetUp`) |
| A person's kick has no time for the backswing | 8 pictures between the finger and the ball | Wait in the pose just before the whip while the button is held, start there, join fast |

| A standing leg turns around itself by 40 degrees and back (2026-12-28, warm-up, CMU recordings) | A leg recorded quite straight does not say which way its knee points, and the marker data let the knee of a planted leg turn far inward | `knees_bend` and `knees_ahead` in `warm_ups.py`: a few degrees of bend at least, the knee within 16 degrees of where its foot points, only while he stands on it. Look for it with the `snap` of `joints.py` |
| On the spot, a foot stays on the ground too long and then jumps to its place (2026-12-28, warm-up) | `FootPlanter` lets a standing foot go when it is high or far; on the spot the recorded foot passes low and slowly | `leaves`: it goes as soon as the recording moves it (`warm_foot_*`), but not in the first 0.3 s, while the movement is being joined |
| He stands on a stretched leg and his hips go up and down by 1 cm several times a second (2026-12-28, warm-up; hard to see, found by comparing each picture of the film with the next) | `LimbPlacer` lowers the hips for a leg that is too long, then lets them come up as if nothing was missing, and again | `hips_even`: they come up only by what the legs have to spare. On for the warm-up only, all other movements stay as they are |
| An arm that was up falls at 8 m/s at the end of a movement (2026-12-28, warm-up) | The movement ended in the last 8 % (`out` 0.92) with the arm still high | An earlier `out` (0.68), and a longer way in (`<action>_join_seconds`). Print the speed of hands and feet at the start, in the middle and at the end: the ends must not be faster than the middle |
| Hands on his hips, then a run at once: the hand goes behind his back and through him in 2 pictures (2026-12-28) | The shortest way from there to the arms of a run crosses the body | `HandsApart.wide` for half a second. Film every movement cut in the middle, not only until its end |
| A movement is good and nobody sees it (2026-12-28, warm-up) | From the match camera a man is 45 pixels high | Film it from the match camera first; bring the camera nearer when the moment is about the men |

| An arm goes up by itself in the film, and every number without pictures is right (2027-01-01) | A film made on a computer without a graphics card is a slow phone: the movements are read at every other picture (`FrameRate.full_motion`), and a part that smooths took what was shown for what was asked | Look at the film of each thing that smooths, and measure with `slow=1` (`move_film`) too. `move_film` films as a fast phone unless asked |
| The audit of a match says he jerks all the time, and nobody sees it (2027-01-01) | The men out of the picture are worked out at one picture of three | Switch that off in the film of the match (`match_film` does) and measure a plain run first: what it says there is the noise |
| A foot is pulled along the ground although each part of the chain holds it (2027-01-01) | Every part moves it a little, and the last one wins | Print the place of each foot after every part and look for the one that moves it. What remains is taken out at the very end, once (`FootWeight`, `FootSkims`) |
| The ball slides to his foot by itself just before he plays it (2027-01-01, a pass at a sprint) | The game brought the ball to the place the movement needs | Bring the man to the ball: run the next steps of the game in thought, ball and man (`StepAhead`), and set the movement on the place where they will be. Look again at each step. `tests/pass_step_lab.tscn` says in how many passes something else than the ground moved it |
| In a whole match his hips jump as the ball leaves, in the lab they do not (2027-01-02, same work) | He and the ball are drawn up to one step behind where the game has them (`Glide`, `part`), the places run ahead were where the game will have them: 9 cm too far at a sprint. The lab draws without that delay | A place that the look uses goes through what is drawn: `PlayerActs.show_meeting`. Measure in matches too, not only in the lab: `tests/side_pass_play_test.tscn` |
| His hips jump 10 cm in the one picture where his foot meets the ball (2027-01-01, same work) | The man moves before the ball in a step of the game: in that picture the ball is one step further than he is | Take the ball after n steps and the man after n - 1 |
| A recording of a person stands bent forward beside our men (2027-01-01, 100STYLE) | The person walks with the trunk 7 to 20 degrees forward | Take off the trunk as he stands still in the same recordings, and let him lean at most 5 degrees (`style_moves.py`, `LEANS`) |
| His feet slide although they stand in the recording | The legs of our men are not as long as his | Solve the legs for each man's own bones so that the ball of the foot is where the person's was (`feet_there`) |
| A recorded man walks 5 cm over the ground, or his straight leg does not reach it (2027-01-01) | The ground was taken at the lowest place of the recorded toe (pushing off it goes lower than where it stood), and his hips at the person's height although his own ankle is lower | The ground is where the toe is while the foot **stands still**; the hips are as high over the **ankles** as the person's (`Style.floor`, `lower`). Measure the slower foot, not every foot near the ground: the other one passes 2 cm over it |
| He floats a few centimeters over the ground in a hard turn (2027-01-01) | A repair of one thing (feet that scrape are lifted) took away another (the ground under him), and no measure looked at it | Run the whole list of movements and **all** its measures before and after each repair (`tests/sweep`), not only the measure of what was repaired. What carries him is a question of its own: `OneFootDown` |
| A part that smooths is switched off for a movement (a fall) and the body jumps at that picture (2027-01-01) | What it held back came all at once | Never `reset()` it in the middle of a life: let what it holds go away in 0.15 s (`weight_away`, `arm_away`) |
| A foot slides or the ball leaves without him in a trick posed on the spot (2027-01-01) | The body was posed standing still, the game moved him by other numbers | One plan for both (`data/config/tricks.json`): the tool builds the body on the ground he really crosses, each foot is given its place **on the court**, and the foot that plays is put exactly on the ball only in the moments it touches it (`meets`). Say also when a foot swings round the ball (`swings`), or it is taken for a foot that stands |
| The hips jump back in one picture just after a pass (2026-12-30), only in real matches | His body was placed over the standing foot by the speed he has **now**; he brakes at once after the pass, and the place jumped | Keep the speed of the strike until that foot leaves (`SidePassGround.pace`). Look at the joints until 0.5 s after the ball, with him braking, turning and going on |
| Foot to neck and hips to neck are right, and from near he still stoops (2026-12-30, passes on the run) | Those two lines do not see a round upper back, a bowed head and a deep knee | Measure also Spine2 to Neck, Neck to Head and the standing knee, beside the run he comes from; open the chest (`Posture.opens`), hips a little higher. Look at the close-up beside the old one, not alone |
| His own pass is played standing and jogging, and at a run the old one comes back, leaning | One leg and one moment were tried; the standing foot was in the wrong half of its stride | Try both legs and a few moments, take the soonest one that leaves the standing foot beside the ball (`PassStep`): 125 of 130 instead of 44 of 100 |
| The foot goes through the ball on its way over it (2026-12-30, back-heel) | The pose is right at the ball and nobody looked before it | Measure ankle, toes and shin to the ball from 0.3 s before to 0.2 s after, **both feet**: the one that will stand may be the one that has just touched the ball |
| The ball goes to another man than the line showed (2026-12-30, back-heel), seen only on the film of a match | The man was chosen again as the finger lifted, and another one was a little better by then | Keep the one shown unless another is much better (`heel_keeps`) |
| Pictures of "before" and "after" are two pictures apart | The first try, which looks for the moment of the ball, began in another pose than the second | Play it again until the ball leaves at the same picture (`kick_film`) |
| Beside a good football game he looks stiff although speeds, steps and ball are the same (2027-01-01, two eFootball videos) | His body stays tall with the arms down in every turn | Measure how high his head goes up and down along the same path, not only his speed. Sink on the knees, hips over to the new side, arms open, only while he changes his way (`BallStance`) |
| He leans out of the turn instead of into it, for some pictures (2027-01-01) | The lean was kept from his own left and right, and his body had come round meanwhile | Keep it as a direction in the world, and read his left and right from it at each picture |
| The whole man slips sideways in one picture as he plays a ball first time (2027-01-01) | There are 0.1 s until the ball, and his body was put in its place beside it in that time | Measure the hips beside him, picture by picture. Let the hips come on through the contact, the knees sink and the leg reach (`KickStance.soon`) |
| A defender turns round like a door (2027-01-01) | One even spin of the whole body, both feet together | The turn gathers quickly and dies slowly, he sets off as he comes round, and the feet step under him (`SpotTurn`, `alone_*`) |
| His hips swing 15 cm in two pictures when his foot goes to the ball (2027-01-01) | The lean was taken back with the weight of the foot, which goes from 0 to 1 in 0.1 s | Take it back slowly (`reach_rate`), and let no lean change faster than `lean_fastest` degrees a second |

**Before the game is sold:** the DeepMotion clips (`pass_long`, `cross_run`, `cross_wing`, `receive_front`) come
from the free plan, not for commercial use. Make them again with a paid plan, or go back to the older clips.

## Check before showing

- `tests/sweep.tscn` on the version before and on the new one, then `tools/motion_lab/sweep.py new before=old`: no kind of fault comes more often. When one comes less often, its number in `MOST` goes down with it.
- [ ] Normal speed, measured (foot, knee), not guessed.
- [ ] The ball leaves **when the foot touches it**.
- [ ] No stop, no jump, no second turn: seen image by image, at the links too.
- [ ] Feet don't slide, body upright, arms open in the kick.
- [ ] Seen on the user's own men, not only on a plain body.
- [ ] Seen in a real match at the distance of the camera, not only close.
- [ ] The button answers as fast as before.
- [ ] `feet_test`, `kick_power_test`, `lofted_pass_test`, `shot_types_test`, `dribble_test`,
      `physics_smoke_test`, `match_sim_test`: 0 failure.
- [ ] Before / after ready, at normal speed first.

## The ball at his feet: what we learned (2027-01-02, stage 5)

1. **Measure the picture of the contact, not the one after it**, and the ball as it is drawn (a little larger than in the physics). Hours of "the foot misses" were a wrong measure.
2. **Know the way of the push before the foot sets off.** Foot and part of the shoe follow from it. Guessed wrong, nothing after it can be right. Look again when he steers elsewhere.
3. **A price for each foot and each part, the cheapest plays it.** Rules one by one ("nearer foot", "inside when he turns") contradict each other; prices can be tuned one at a time, and the same situation gives the same touch.
4. **Three layers may hold the same foot** (the join of two movements, the foot on the ball, the foot that stands). When it changes its work, say who has it now, in that same picture. A foot with two masters jumps.
5. **Run both men ahead in thought before he does something special** (toe poke). The first version poked whenever a man was near and lost more balls than without it; now it pokes only when he would lose it, and only where he keeps it.
6. **A wait that is right in one case blocks another:** "the ball rolls out for half a second" was right for a stop, and made him run past his ball when he went on at once. Try every new timer with the stick pushed again at once.
7. **A layer that moves a foot must tell the layers before it.** `OneFootDown` put a foot on the ground, but `FootHold` and `KneeEase` still believed it was where they had left it: the next picture it flew back at 31 m/s. Now the later layer says so (`FootHold.forget`, `KneeEase.drawn`, `FootWeight.begins`), and the next movement begins from where the foot is drawn.
8. **The foot that has just touched the ball is not free to kick it.** A chip asked just after a touch at a sprint sent that same foot back and forth again (18 m/s). He takes the other leg when the first is still on the ball (`PlayerActs.stride_leg`, `chip_leg_back`).
9. **Time something that repeats over a whole round of it.** At a sprint a round of touches is 46 steps long; timed from half of them, the average answer to the stick was luck. `dribble_test` now tries two whole rounds.

## Passes: what we learned (2027-01-02, stage 6)

1. **Look at the recording alone before shaping it.** Foot on the ball switched off (`reach_foot_near`, `reach_foot_far` near 0), print where the foot goes: two long balls passed 40 cm beside the ball. No shape repairs that; another recording does.
2. **A ball that comes is met where it will be at the contact**, and how far it is counts from where he will be then. Asked for where it is now, the leg does nothing and leaps in the last two pictures.
3. **The foot away from a man is only right when he does not stand on it.** With 0.12 s left he cannot change legs: it became a hop.
4. **In a pass in his stride the other foot still has to stand.** Not beside the ball (too far), but where his stride has it, or lands.
5. **A test that plays one moment of the stride says little.** Ten moments, three steps apart, and count.
6. **A foot that stays down ties the other one to it.** It stood 1.2 m behind the ball and the leg that kicks missed by 33 cm. Before it may stay, ask whether the other leg still reaches the ball from there.
7. **Softer for a soft pass must not touch the ordinary one.** The first numbers made his leg go up 37 cm instead of 75 after every normal pass: compare with the recording at the speed of the usual pass first.
8. **The foot that turned out looks at the ball with its heel in the other leg.** A laces kick needs the toes where the ball goes; shins 2 to 5 cm apart became 7 to 9.

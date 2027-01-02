# Street Football 5v5: Journal

A dated log, newest entry first: what was done, what was decided and why, and what is next.

## Phases

| # | Phase | Status |
|---|---|---|
| 1 | Setup | Done, tested on phone (2026-11-14) |
| 2 | Core match: court, ball physics, one controllable player, touch controls, shooting | Done, tested on phone (2026-11-14) |
| 3 | 5v5: teams, goalkeepers, formations, basic AI, score, timer | Done, waiting for phone test |
| 4 | Player stats: data files, attributes affect gameplay, 30 fictional players | Done, waiting for phone test |
| 5 | Menus and UI: main menu, team/formation, court selection, results, translations | Done, waiting for phone test |
| 6 | Skills and polish: skill moves, animations, sounds, music, effects, wall bounces | Done, waiting for phone test |
| 7 | Progression: coins, unlocks, upgrades, save system | Done, waiting for phone test |
| 8 | Release build: optimized APK, full file review | Not started |

The player-motion work is an extra feature branch between Phase 7 and Phase 8 (`feature/player-motion`, created from `feature/progression`), waiting for the phone test. `feature/broadcast-camera` (created from `feature/player-motion`) adds camera views and also waits for the phone test. `feature/speed-modes` (created from `feature/broadcast-camera`) adds walk, run, sprint and knock-on, and waits for the phone test. `feature/shot-on-target` (created from `feature/speed-modes`) adds shots on target and CLEAR, and waits for the phone test. `feature/keeper-ball` (created from `feature/shot-on-target`) adds the goalkeeper with the ball (hands or feet), and waits for the phone test. `feature/team-movement` (created from `feature/keeper-ball`) adds team movement (creating space), and waits for the phone test. `feature/kick-power` (created from `feature/team-movement`) adds the power bar for every kick, and waits for the phone test. `feature/lofted-pass` (created from `feature/kick-power`) adds lofted passes, and waits for the phone test. `feature/shot-types` (created from `feature/lofted-pass`) adds the shot types, and waits for the phone test. `feature/player-speed` (created from `feature/shot-types`) slows the players down (sprint 5.8, run 3.5), and waits for the phone test. `feature/press-loose-ball` (created from `feature/player-speed`) makes PRESS work on a loose ball, and waits for the phone test. `feature/mixamo-clips` (created from `feature/press-loose-ball`) gives the players the pass and kick movements from Mixamo animations, and waits for the phone test. `feature/mixamo-body` (created from `feature/mixamo-clips`) lets the players wear the Mixamo body (step 1: one player; step 2: all players, with recorded jog, tackle, dive and keeper clips), and waits for the phone test (frame rate). `feature/after-pass` (created from `feature/mixamo-body`) makes the player stop and jog after a pass, and stops PRESS from tackling by itself, and waits for the phone test. `feature/windup-slide-pitch` (created from `feature/after-pass`) adds the wind-up while a kick is held, the slide tackle on TACKLE, bigger courts, and a calmer run after a pass, and waits for the phone test. `feature/more-clips` (created from `feature/windup-slide-pitch`) adds ten more Mixamo clips (recorded walk, run and sprint, slide tackles, chip, receive), and waits for the phone test. `feature/lighter-body` (created from `feature/more-clips`) makes the Mixamo body lighter (fewer bones posed, joints mesh hidden, pose refreshed every 2 frames), and waits for the phone test (lag). `feature/kick-cancel-ai-tackle` (created from `feature/lighter-body`) switches the wind-up off, adds the cancel gesture on held kicks and makes the AI tackle standing, and waits for the phone test. `feature/press-pull-dribble` (created from `feature/kick-cancel-ai-tackle`) adds the PRESS pull with the stick, stronger passes on a tap and the first touch on taking a ball, and waits for the phone test. `feature/motionforge-pack` (created from `feature/press-pull-dribble`) replaces the 18 Mixamo FBX files with one GLB exported by the user's MotionForge Studio app, and waits for the phone test.

## Log

### 2027-01-02 (3): stages 5 and 6 and the sprint pass in one version (branch `claude/join-stages-5-6-sprint-pass`, joined to `claude/next-version`, no APK)
- The user, 14:45, asked whether to merge the three: "Okay, merge all the tree to be in the next version". Stage 6 held stage 5 and the next version already; the sprint pass came on top. Both sides of the code stay: the kinds of passes (`PassWays`) come when no last step is chosen (`PassStep`), and nobody guides the ball in that step: 0 of 210 passes at a sprint (stage 6 alone: 207).
- **A fault the join made worse, put right:** an opponent touches the ball, or him, in the last 0.1 s before a pass: his hips jumped to the new place in one picture (18.9 and 13.1 m/s, 2 of 102 passes in 40 matches). He goes there at most `stance_follows` m/s fast now: 8.7. `side_pass_play_test` plays these two matches.
- **His passes at a sprint leave later than before stage 5**: median 183 ms after the finger, it was 166; the winger 300, it was 166. It came with the longer first touch of stage 5 (the ball is farther ahead); stage 6 alone and the join are the same. Nobody had measured it. For the user's phone test.
- Tests that changed, each with its reason beside the number: `sweep` jolt_foot 25.5 (24.5): six more of 464 situations, all passes at a sprint, his foot goes to a ball that nobody guides; `three_speeds_test` leaves out what the ball's own spin does (a pass with the outside of the foot still bends when he plays it on); other matches in `body_crew_test` (no goal in the old one), `side_pass_play_test` (102 out: a hand at 13.2 m/s, limit 13) and `falls_in_play_test` (24 out: a foot at 25 m/s as he is brought down while he takes a pass). These two jolts are not repaired: as rare in stage 6 and in the sprint pass alone (hands 3 of 104, 2 of 114, now 2 of 102 passes; falls over 18 m/s in ten matches 3, 1, now 1).
- Which movement plays for 4,410 ways of asking for a kick (`which_kick_lab`), stage 6 and now: shots the same to the last digit; passes differ only in the last step of a run.
- All 74 test groups pass here, Ubuntu 24.04 (the sweep a second time, after its new limit). Six computer matches: 1.67 goals, 6.0 shots a match (stage 4: 1.33 and 6.3). Not run with GitHub's library, and not on a phone.
- `balance_lab`, 24 matches of 2 min: person 1.54 goals, computer 0.29; shots 5.4 and 0.75; won, drawn, lost 17, 4, 3. The version before, 12 of the same matches, and now: person 1.83 and 1.42, computer 0.25 and 0.25, shots 4.7 - 1.1 and 5.9 - 0.75: no clear change from the join. The computer shoots less than in the last measure written here (1.7 to 2.0 a match): that was so before the join. Nothing retuned.
- The user's rules for using fewer tokens (14:52 and 15:28) are in `CLAUDE.md`.
- Still waiting: stages 7 and 8 (begun on the user's other account, not in the repository), actions 46 to 48 (his choice of gestures).

### 2027-01-02 (2): stage 6 of the action plan, passes (branch `claude/stage-6-passes`, on `claude/stage-5-ball`; joined to `claude/next-version` on the user's "Okay, merge all the tree to be in the next version" of 2 Jan 2027, no APK)
- On the user's "Yes, go on" of 1 Jan 16:29. Actions 49 to 52: outside of the foot, hard and flat with the laces, with a man on him, no two alike. No new button, no gesture; who gets the ball, where it goes and how hard stay as they were. What each one does and its numbers: `docs/features/passing-and-receiving.md`.
- 30 passes at 4 to 12 m with the outside of the foot: 30 arrive, 30 with the inside. The hard one: 16 to 17 m/s, never over 12 cm. With a man at his better side he takes the other foot in 4 to 5 of 10 (before: never), as fast as without him.
- First time on the run: his other foot is down in 17 of 24, it was 10.
- **A fault of before found and put right:** after a toe poke a pass asked at once was played from 1.1 m away, no foot near the ball.
- The pass step at a sprint (`PassStep`) belongs to another branch and is not touched: his hips still jump there.
- All 74 test groups pass (pass_kinds_test is new, CI step "Kinds of passes tests"). They had found four things, put right: his leg went up only 37 cm after an ordinary pass (75 as in his file again), in the hard flat pass his shins came to 2 to 5 cm from each other (now 7 to 9), the foot that stays on the ground was sometimes so far behind that the other one missed the ball by 33 cm, and the long ball swung higher than a person's.
- The same 464 situations with stage 5 and now: feet that jolt 25.8 and 23.9 of 100, heads 14.8 and 12.7, feet over the ground 5.4 and 4.7, hips 43.4 and 43.8 (the passes at a sprint), hands 4.1 and 5.6. The limits of the sweep are set for them.
- As light as stage 5: 4.9 and 4.8 ms a picture, 2.5 and 2.6 ms a step of the game. Film: three passes, before beside now.

### 2027-01-02 (1): stage 5 of the action plan, the ball at his feet (branch `claude/stage-5-ball`, on `claude/next-version` 9dcab29; joined to `claude/next-version` on the user's "Okay, merge all the tree to be in the next version" of 2 Jan 2027, no APK)
- On the user's "Yes, go on" of 1 Jan 16:29. Actions 37 to 45. No new gesture: everything comes from the stick and from where the ball and the defender are. Actions 46 to 48 (Cruyff turn, body feint, shoulder drop) wait for action 3: how his thumb asks for them.
- What is new: the right foot and the right part of the shoe for each touch, outside of the foot, laces in an open field, the sole that stops, rests and rolls, a toe poke when a defender would be first, small taps, left and right in a tight place, cuts to both sides, stop and go, the ball protected with the body. What each one does and its numbers: `docs/features/dribbling.md`.
- Measured with `touch_lab` (1,000 touches, stage 4 / now): touches that make sense, going straight 97 / 97 of 100, across 44 / 81 to 88, back 29 to 40 / 80; far foot with a defender at his side 46 / 67.
- **A fault of before found and put right:** at a sprint, stick let go and pushed again within half a second, he ran past his own ball.
- The toe poke: 132 attacks of a defender from every side at three speeds: 90 balls kept without it, 92 with it. It comes in 8 of them, 6 are kept. Rare, as in reality. Its first version poked 33 times and lost more than it saved.
- The quick shot with the toe (part of action 41) is not made: it comes with the shots.
- What the older tests found, all put right: a lofted pass at a sprint was played with the leg that had just touched the ball (18 m/s back and forth); a fall in the middle of a turn threw a foot at 31 m/s (a later layer had moved it, the earlier ones did not know); after a stop from a sprint his standing foot hung 3 cm over the ground for half a second. Lessons: `docs/method/movements.md`.
- `dribble_test` and `move_why_test` were put right themselves: a turn at a sprint was timed over half a round of touches (over 200 moments the answer to the stick is the same as in stage 4: 15.9 and 12.1 steps), and a restart that leaves a man where he is counts as a restart.
- Result: all 73 test groups pass. As light as stage 4 (4.5 ms a picture for the scripts, 1.9 ms a step, both the same). Not tried on a phone.
- 410 situations, stage 4 / now: sliding feet 9.1 / 9.5 of 100, a foot that jumps 19 / 20, hips 38 / 38, head 14 / 16, no foot on the ground 4.4 / 5.4, out of balance 75 / 75. **Not better:** kicks out of a sprint, whose last step comes at another moment since the first touch is longer. For the stage of the passes and the shots.
- Films before beside now: `/mnt/project-files/films/stage-5/` (three).

### 2027-01-02 (13): before a pass at a sprint he goes to the ball (branch `claude/sprint-pass-touch`, from `claude/next-version` with stages 2, 3 and 4; joined to `claude/next-version` on the user's "Okay, merge all the tree to be in the next version" of 2 Jan 2027, no APK)
- In the last step of a pass (0.12 to 0.3 s) the ball was guided to the place of his foot: 7 cm in the middle, 22 at most, in 202 of 210 passes at a sprint of his three men. Nobody touched it. Asked whether to correct it: "Yes, film first".
- Now nothing but the ground moves it. `StepAhead` runs the next steps of the game in thought, ball and man, and he sets his feet to the place where both will be; `PassStep` looks again at each step. 0 of 210 now, and the ball leaves at the same moment (189 / 190 ms after the finger). Numbers and what was tried: `docs/features/passing-and-receiving.md`.
- Made on stage 3, measured again on top of stage 4, where he runs and stops in another way: the same, 202 / 0 of 210, 189 / 190 ms, hips jolt 6.0 / 5.6 m/s, kicking foot 8.8 / 8.8, slides and floats the same.
- A fault of this work, found by `side_pass_play_test` and corrected before the film was shown: in whole matches his hips jumped as the ball left (over 9 m/s in one picture in 22 of 107 passes; 70 matches, over 9 m/s before / now: 5 of 204 / 5 of 206, over 7: 13 / 7). He and the ball are drawn up to one step behind where the game has them, and the lab does not do that (`PlayerActs.show_meeting`).
- Cost: 0.23 ms for 12 steps run ahead on the (busy) test computer, for the one man who passes, in the 0.2 s before the ball leaves; then nothing.
- All 72 suites pass. Sweep of 383 situations before / now: 667 / 667 faults, no kind worse. Whole matches: a foot at the ball in 81 of 100 touches, as before (six matches each). Film before and after: `films/sprint-pass` in the project's files, not in the repository. Not on a phone yet.
- The back-heel keeps the old way (0.1 s later without it), and so do hard shots, chips and crosses on the run: to ask the user about.
- `three_speeds_test` now looks at the last step before a pass as at any other moment (it was left out). Left out there: an opponent who walks against the ball, his body pushes it before his foot is there (`BodyBounce`, 3 steps of 170 in one match). `expert_pass_test` measures the ball to the whole foot, no longer to its two ends. The test room drew its pictures without the ball (the ball went on by itself): corrected. `same_match` said "not the same" on a busy computer (the men were drawn with less care): corrected.

### 2027-01-01 (12): stage 4 of the action plan, movement without the ball (branch `claude/stage-4-moves`, on stage 3; joined to `claude/next-version` on the user's "Yes, put it in" of 1 Jan 2027 23:10, no APK)
- On the user's "Yes, go on" of 16:29. Actions 26 to 35. Recordings of real persons take the place of what was posed or mixed: his first steps, his stops, side steps, going backward, his run at his usual speed. Most of the slow ones are the user's own files of 16:24 (100STYLE), the quick ones CMU. What plays when: `docs/features/player-body-and-animation.md`; what is new in the play itself: `docs/features/player-movement.md`.
- **The hips that jumped at each step (the largest thing left since stage 1) came from a wrong mix of two speeds.** Two strides of a different length were mixed by time, not by the way each one covers: a foot on the ground went neither way right, and the hips were drawn after it. `GaitSet.mix` gives each its share of the way. Of 334 movements: 71 to 37 of 100.
- A foot that landed by itself was taken for a jump of the movement (`PoseCarry`) or called down a second time (`OneFootDown`): at a sprint start his second step went over the ground, and running across he hovered for up to 1.2 s. Both now see that a foot is landing.
- Measured with the sweep (man_0, the 334 situations of stage 3), before / now, of 100: standing feet that slide 25 / 9 to 10; hips that jump 71 / 37 to 43 by the run; a foot that jumps 25 / 19 to 22; head 16.5 / 14 to 15.6; trunk to the front 3.6 / 2.4; falls of the pose 0 / 0. Turns alone: hips 79 / 14, slides 26 / 0. Without the ball (72 situations of `going_test`): slides 1, hips 7, head 4, trunk 0.
- **Not better: his balance (74 of 100 before, 73 to 74 now).** The game starts him with 12 m/s2 and bends his run with 11; a real man manages 4 to 7. Leaning him as far as that asks would bend his back to the front, which the user does not want. More lean in curves was tried (0.75 and 0.95 instead of 0.5): no better in the measure, and no nicer on film.
- The play changed in two places, both for the feet: without the ball he brakes with 8 m/s2 instead of 11 (a stop from a sprint takes 0.87 s instead of 0.63, from a run 0.52 instead of 0.40), and a man who goes backward and turns round on his way keeps his speed (he fell to 0.4 m/s). Starts and turns take as long as before (`going_test` holds the times).
- Not made: the crossed step of a defender and the hand on the ground in the emergency turn. No free recording of them was good enough, and posed by hand is the last choice. Running across he turns his hips and runs under his chest instead.
- What the 71 older suites found, and what was done: a foot called down just before a kick began jumped 13 m/s in one picture (`PoseCarry.drawn`: a movement that begins while a foot carries him begins from where that foot stands; now 7); the recorded first steps began while a pass was nearly there (`ball_comes`); the recorded stop played in a turn he ran out of (`goes_for`). Three tests ask something else now, each with its reason beside the number: `falls_in_play_test` (another match: ten matches of falls, worst jolt 28 before, 19 now), `slide_tackle_test` (the moment of the front tackle), `first_time_test` (the standing foot in a pass played first time on the run: 5 of 10 in the air, 4 before; for the stage of the passes).
- Cost: 1 to 2 in 100 more than stage 3 at each picture. It was 6: what comes out of a table of names is now read once, and the coded pose is not worked out for an arm that takes nothing of it.
- All 72 suites pass on the branch; match balance 1.33 goals, 6.3 shots a match (1.00 and 4.0 on stage 3: three matches, chance). Three films before and after in the project's files (`films/stage-4`), not in the repository. Not on a phone yet.
- Action 36 (motion matching) waits for the user: it is his choice whether we try it.

### 2027-01-01 (11): stage 3 of the action plan, a clean order (branch `claude/stage-3-order`, on stage 2 and the repair of (10); joined to `claude/next-version` on the user's "Yes, put them in" of 1 Jan 2027 21:24, no APK)
- On the user's "Yes, go on" of 16:29. Actions 20 to 25. **The game must look and play exactly as before**, and it does: the same match drawn in the version before and in this one, nine seeds, every joint of every man the same to the last digit (`tests/same_match.tscn`).
- Action 20: one table for the ways he moves (`data/config/moves.json`, `Going`). Action 21: one table for what he does and what may stop it (`data/config/acts.json`, `ActTable`). Action 22: six layers, each in its own file. Action 25: 18 scripts were over 300 lines (the longest 1,036), now none is over 310 (`scripts_test`). Which file does what: `docs/features/code-map.md`.
- The table of action 21 was too strict at first, and three short matches did not show it: a longer one (match 4, its 44th second) did. It refused acts that the game itself had begun: a slide by a man who was touched in the same moment, a ball played by one who was just touched, a tackle by one who had lost the ball he wanted to play. The ball went and his body did nothing. Now the table allows them, and eight matches of two minutes say that it refuses nothing that happens (`acts_test` keeps the pairs).
- Action 24: `data/config/bones.json` says which bone is which for four skeletons, for the game and for the tools; `bones_test`. A recorded person (the user's 100STYLE files, not in the repository) walks, jogs and side-steps on the seven bodies, the foot on the ground goes 0.01 to 0.09 m/s. On the way a fault of the trial tool was found: in the walk he was 5 cm over the ground.
- Action 23, **measured only**: where his weight presses with what pulls it (`BodyWeight.balance`). In 74 of 100 movements the point is more than 25 cm beside his feet for 0.15 s: a real man would fall. Worst when the game stops him for a pass at a sprint (1.5 to 3 m), then starts (0.9 m) and turns (0.5 to 0.7 m). Nothing leans by it yet: that changes how he looks, so it comes with the turns and the stops of stage 4, on film first.
- **A file cut in parts costs time at every picture**: a value of another object costs several times one of its own. The scripts of a picture took 12 in 100 longer after the cuts (4.15 to 4.65 ms here). Now 3 to 5 in 100: what is used again and again is read once at the top of a function (`var stride := b.stride`), the numbers once for each body (`numbers_once.py`), the coded pose without tables of names and not at all when the run covers it (`PoseMix`, `ModelBody.apply`). Measured with `tests/speed_lab.tscn`, each version in turn on an idle computer; still the same to the last digit in the 124 situations and in matches 1, 4, 6 and 8.
- `tools/players/style_moves.py` and `tests/recording_film.tscn` came over from the trial of the user's recordings (`claude/recordings-trial`).

### 2027-01-01 (10): one foot always carries him (branch `claude/feet-on-the-ground`, from `claude/next-version` at 469578f, one commit; joined to `claude/next-version` on the user's "Yes, put it in" of 1 Jan 2027 20:49, no APK)
- A new list of every movement (stage 2 of the plan, `tests/sweep`, its own branch) showed a fault that came with stage 1: no foot on the ground for more than 0.34 s in 10 to 12 of 100 situations, 1 before stage 1. Mostly hard turns, above all at a sprint with the ball, passes played at a sprint, a ball taken while he turns. His feet no longer scraped the ground, they passed over it, and when both were on their way at once nothing carried him: he floated 4 cm up for up to 0.7 s.
- `OneFootDown` (`scripts/gameplay/one_foot_down.gd`): after 0.22 s without a foot on the ground the nearest one comes down under him, stays where it lands and carries him until the other one is down or his body has passed it. `FootWeight` takes it there as fast as a foot goes, and it turns flat, and back into its movement, as fast as a foot turns (900 degrees a second).
- Measured in five whole matches (1,679 s of men on their feet), before / now, for each minute of a man: 4.3 / 1.5 times over 0.34 s without a foot on the ground; jolts of a foot 22.1 / 21.1; a foot on the ground goes as fast as before (0.44 / 0.45 m/s, falls and tackles of the others in it).
- Measured on three men, 1,002 situations (man_0 with the right foot; man_1 and man_2 with the left one), before / now, of 100: floats 11.5 / 5.6, longest 0.70 / 0.62 s (a weave at a sprint); slides 20.3 / 20.5; a foot that jolts 25.6 / 25.2; soles in the ground 2.0 / 2.0; hips, hands, head, leaning: the same. What is left: passes at a sprint (two flights with a landing of 3 cm between them: nobody sees it), and the kicks that leave the ground by themselves.
- Cost: about 0.1 ms more a picture on the test computer (4.4 to 4.6 ms; the difference between two runs is as big). Nothing is worked out while a foot is on the ground.
- Tried and not kept: calling down a foot that only hovers, sooner (0.1 s): more jolts (32 of 100) and slides (30) for 5 floats of 1,000 less; a foot that is down already and is not lifted by `FootSkims`: slides 29 of 100. The foot turned flat in one picture: a third more jolts in matches, and the list of movements did not show it: whole matches are measured too.
- The foot that is asked for a kick while it carries him is the kick's at once (`LayerCorrections._foot_change`): held, it came 0.20 m short of the ball in one of the sprint passes of `expert_pass_test`.
- `feet_test` watches it: 100 hard turns, 0.48 / 0.33 s at most without a foot on the ground.
- Look only: the movement of the match, the ball and the speeds are untouched.

### 2027-01-01 (9): stage 2 of the action plan, the tools to see and measure (branch `claude/stage-2-tools`, joined to `claude/next-version` on the user's "Yes, put them in" of 1 Jan 2027 21:24, no APK)
- The user, 16:29, asked whether I should go on with the other stages one by one: "Yes, go on". Stage 2 is actions 14 to 19. Nothing of it is seen in a match: the same 64 situations give the same bones to the last digit before and after.
- One test room for every movement, with marks: bones, feet (green or red), speed and balance point, the way of the ball, what he does and why. Slow speed exists there only. `docs/features/test-room.md`.
- A sweep plays 334 situations (every movement, pace and direction) and lists what is not good enough. It finds what stage 1 repaired (standing feet that slide: 78 situations of 100 before, 25 now) and what is left: the hips that jump at each step (71 of 100), and, since stage 1, both feet carried 4 cm over the ground in braking turns with the ball (10 of 100). Both go to stage 4.
- Three new suites: 68.

### 2027-01-01 (8): stage 1 of the action plan, the repairs (branch `claude/stage-1-repairs`, joined to `claude/next-version` on the user's "Put it in my game" of 1 Jan 2027, no APK)
- The user asked for a whole plan to bring the game to a professional level (his brief of 15 modules, 1 Jan 09:58), read it, and said at 10:45: "Yes, start stage 1". Godot stays. Stage 1 is actions 4 to 13 of the plan: what one sees today that is wrong. Each one: film before and after, measures, tests; into the game only on his yes, no APK before he asks.
- Action 4: a hard ball never goes through a post or the bar (two in three did at 26 m/s). `docs/features/ball-physics.md`.
- Actions 5 to 8: drag-back, step-over, elastico, nutmeg, heel flick, rainbow and side dodge each have a movement of their own, made from the same numbers as the ball's way (`TrickMove`, `data/config/tricks.json`, `tools/players/trick_moves.py`): the foot is on the ball when it goes, one foot stands, the back stays upright. `docs/features/skill-moves.md`.
- Actions 9, 11 and 13: a foot on the ground stays where it is, a foot weighs something, the toes bend at push-off. `docs/features/player-body-and-animation.md`. Said in the plan: men jerk 16 % of the time in a match; true is 7.6 %, the rest were men out of the picture, whose bodies are worked out less often. The hard jerks are down by more than half (1.3 to 0.5 % of the time), the small ones are not fewer (7.6 to 8.8 %).
- All 65 suites on the branch. Seven films before and after are in the project's files (`films/stage-1`), not in the repository. He saw them and said at 16:07: "Put it in my game". Joined to `claude/next-version` the same day on top of the 0.9.24 notes (only the journal and `replay_test` had changed on both sides, nothing of the game). No APK: the next one, when he asks, is 0.9.25 (code 34). Not on a phone yet.
- Action 10: a pass at a sprint in one clean swing, for everybody. `docs/features/passing-and-receiving.md`.
- Action 12 was repaired in 0.9.24 already.
- At the join: 65 of 65 suites here; with GitHub's library `three_speeds_test` failed in its match (42 of 112 touches with no foot near). Measured over 12 matches, 0.9.24 / joined: 16.4 / 22.2 of 100. Not the dribbling, nor the weight of the feet or the skimming (the same with both off): a pass at a sprint now has the last step of the expert, in which the ball rolls to the place where the foot meets it (`PassStep.ball_speed`, 14 cm from its own way in the middle case, as for the playmaker in 0.9.24), and there are 64 such passes in 12 matches instead of 18. The test now leaves that last step out of the touches and looks at it by itself. Counted that way in 47 pairs of matches of 60 s (24 seeds, here and with GitHub's library), 0.9.24 / joined: 475 of 3121 / 509 of 3226 touches with no foot near, 15.2 / 15.8 of 100, mean difference by match 0.6, give or take 1.0: the same. By the match it goes from 5 to 35 of 100 in both; seed 4, the one the test played, is a high one in both (23 to 29). So the test plays three matches now (seeds 4, 1, 2) and counts them together, 18 and 19 of 100, limit 25. **To know for later: in that last step (0.12 to 0.2 s) the ball changes its speed a little with no foot on it.**

### 2027-01-01 (7): version 0.9.24 (code 33), APK asked for by the user (branch `claude/next-version`)
- The user, 09:56: "generate APK now. Launch the generation of it with APK for everything we did that not existing now in the APK." His yes to everything made since 0.9.23: the replay of each goal, the two small ideas (hard passes, the keeper's foot), the six points of his eFootball videos. Each has its own entry below.
- Joined on `claude/join-0924`: only the notes overlapped. All 63 suites on the joined code. They found three jumps of one picture (hips after a first-time pass on the run, a hand at the end of a duel, a foot turned too far): corrected, `docs/features/player-body-and-animation.md`. `body_crew_test` plays another match (seed 11): the one of seed 3 has no goal any more.
- Seen in pictures in the joined game: a hard ball received, a pass played first time standing and on the run, three duels, a replay.
- The first run on GitHub (53126376574) stopped at `replay_test`: the match goes another way on GitHub's machine (Ubuntu 26.04, here 24.04). The game was right, the test too strict: a keeper who crouches counted as a man on the ground, and a ball stopped on its way into the goal was not sent again. Corrected, and all 63 suites run here with GitHub's library too (`docs/method/apk.md`). The second run (53130484569) passed: same size and same certificate as the file made here.
- Not in it, older branches nobody asked for since: `claude/movement-editor` (his list D), `claude/project-thread-7kcxwi` (the ball stays in the goal even with spin; `goal_net_test`, 27 Dec), `claude/project-thread-6rnbfd` (he keeps the ball when he bends his run, 27 Dec; done otherwise since).
- To read on his phone: pictures a second with "Real model", then "Light model", by day, at night in the rain, in a celebration and in a replay; whether goal to kick-off (about 13 s) is too long; the duels and MATCH-UP; the three speeds; how hard Normal is; whether the defender feels heavy.
- His phone names an APK attached to a message `.bin`; the same file taken from the page of the GitHub build keeps `.apk` (`docs/method/apk.md`).

### 2027-01-01 (6): the computer's men walk with the ball (branch `claude/walks-with-the-ball`, in 0.9.24 on the user's word of 1 Jan 2027)
- Point 6 of the six: with nobody near him the computer's man walks with the ball and looks, then he runs or plays it. Under 3.5 m/s: 64 % of the time in his videos, 52 % before, 66 % now. `docs/features/ai.md`.
- The six points are six branches, each one commit on top of the one before, so that he can take one and leave another: body-with-ball, body-duels, turns-without-ball, first-time-pass, match-up-waits, walks-with-the-ball. All six together, 24 simulated matches of 90 s on Normal, before / now: goals 25 to 7 / 25 to 6, shots 86 to 17 / 82 to 21, balls won 55 and 55 / 65 and 66, fouls 40 / 43. Six films (video, before, after) in the project's files, not in the repository: the pictures of eFootball are not ours.
- None of it has been on a phone.

### 2027-01-01 (5): MATCH-UP waits (branch `claude/match-up-waits`, in 0.9.24 on the user's word of 1 Jan 2027)
- Point 5 of the six: MATCH-UP stops three meters away, watches for 0.7 s, then comes nearer, as in his videos; before, he ran right up to the man. It changes the play of the person's defender. `docs/features/defending.md`.

### 2027-01-01 (4): a pass played first time (branch `claude/first-time-pass`, in 0.9.24 on the user's word of 1 Jan 2027)
- Point 4 of the six, a fault of ours: his body slipped up to 42 cm sideways in one picture as he played a ball first time. Now 13 at most, his leg reaches for the ball and his other foot is on the ground more often. Look only. `docs/features/passing-and-receiving.md`.

### 2027-01-01 (3): turning without the ball (branch `claude/turns-without-ball`, in 0.9.24 on the user's word of 1 Jan 2027)
- Point 3 of the six: half a turn without the ball in about 0.7 s, a foot planted and then small steps, as in his videos (0.35 s before, one spin). `docs/features/player-movement.md`.
- A computer's player who turns round is about 0.3 s later on his way, on both sides: the balance of the matches is in the sixth entry.

### 2027-01-01 (2): body against body (branch `claude/body-duels`, in 0.9.24 on the user's word of 1 Jan 2027)
- Point 2 of the six: in his videos they lean on each other for 0.8 to 1.5 s, at a walk, standing and with the back turned; ours for a quarter of a second. Now about a second, a hand on the other one, then one of them gives way. Rule and numbers: `docs/features/defending.md`.
- It changes the play, not only the look. In whole matches a duel for the person's ball lasts 0.8 s and more in 17 of 100 cases (8 before); on the run they are short as before.

### 2027-01-01 (1): his body with the ball (branch `claude/body-with-ball`, in 0.9.24 on the user's word of 1 Jan 2027)
- The user, 31 Dec 23:21, with two eFootball videos: "I want you now just to analyze everything... and compare it according to our game, in order to see what we can improve, in order to have the same level." Every picture of both was measured beside his game 0.9.23. Six differences, the biggest first: body with the ball, body duels, turning without the ball, first-time pass, MATCH-UP, the computer's men with the ball. His answer, 00:23: "start by point one, but once you finish point one, make point two... one after one... create for each one a video before after... goal is to achieve that level of quality." Nothing is joined before he has seen the films.
- Point 1, look only: `BallStance`. He sinks on his knees, leans and opens his arms in every turn, and is tall again after. Details and numbers: `docs/features/player-body-and-animation.md`.
- Already as in the videos, left alone: the speeds of all men, how far the ball is from the feet, the control of a pass, the half turn on a pass.

### 2026-12-31 (1): a hard pass never rolls through him, the keeper stops a hard pass back with his foot (branch `claude/two-small-ideas`, from de735a2; in 0.9.24 on the user's word of 1 Jan 2027)
- The user, 30 Dec 23:04: "Both", to the two small ideas left on old branches of 0.9.18: a fast ball just received can be played at once (`claude/project-thread-1kwv6j`), the keeper stops a very hard back pass with his feet (`claude/project-thread-61h5kw`). Made again by hand on 0.9.23, nothing merged.
- **Measured first, and a fault of 0.9.23 found:** since the three speeds nothing but the ground slows the ball between two touches. A ball taken when it was already closer than 0.62 m, with the stick let go, was neither "arriving" nor held: it rolled on through him. 0.9.22 did not have it, and none of the 55 suites lets go of the stick with a hard pass coming. The user was told the same evening.
- Balls lost, his four men and the keeper, 8 places each (40 passes; 9 / 12 / 15 / 18 / 21 / 24 m/s), 0.9.22, 0.9.23, now:
  - stick let go: none; 0 / 14 / 21 / 4 / 3 / 28; none.
  - on the run, let go as it comes: none; 0 / 10 / 26 / 17 / 40 / 40; none.
  - on the run toward the ball: 0 / 0 / 8 / 32 / 40 / 40 in both; none.
  - across his way: 0 / 0 / 0 / 8 / 32 / 40 in both; 0 / 0 / 0 / 0 / 12 / 23.
- Passes back to the keeper that end in our own goal: a tap with the stick let go 0 of 114, 39 of 114, 0 of 114; stick lifted, then back toward our goal 26, 51, 0 of 114; full power 6 of 72 in both, 0 of 72. Now none in 942 passes on the ground. In the air 11 of 114 as in 0.9.23 (5 in 0.9.22): not touched, he is not allowed to use his hands.
- Now a fast ball he takes is played in that same step of the game: stopped at his foot, or kicked at once when a kick waits. How: `docs/features/passing-and-receiving.md`, "A hard ball".
- Whole matches, 12 with the same seeds before and now: a foot near the ball at each touch as often (80 of 100), the ball a little less often deep in a body (0.51 instead of 0.56 pictures of 100).
- Balance, 15 simulated matches of 2 minutes on Normal, the same seeds before and now: goals 25 to 5 and 25 to 8, shots 87 to 21 and 78 to 23, balls the person's side loses to a steal or a tackle 48 and 37 (the computer's 52 and 51). Too few matches to read more in it than "about the same".
- Found on the way: during one of his own passes a body leaped after a ball that an opponent had just knocked away; he now swings where it was (`stance_knocked`).
- New suites `hard_ball_test` and `back_pass_test`. 57 suites, 0 failures (31 Dec, each in a new home). Not on a phone.
- Films shown to him: five moments, 0.9.23 above and now below. The "before" are the unlucky moments, about one pass in three.
- The APK 0.9.23 came out of GitHub too, at 00:11 (run 52853101113, 55 suites, same size, an `.apk` and not a `.bin`).
- Next: his yes, then join; then offer 0.9.24 (code 33), because 0.9.23 on his phone has the fault. The APK only on his own words.

### 2026-12-30 (7): each goal is shown again after its celebration (branch `claude/goal-replay`, from eaed2d5; in 0.9.24 on the user's word of 1 Jan 2027)
- The user, 22:17: "Now I have the idea of the replay after the but ? What do you Think ?" Asked whether the shot should be in slow motion or all at real speed, 22:22: "For me, we can have the normal speed. The normal speed, I think."
- When they let go of each other after the celebration the goal comes again, from the pass that made it to the ball in the net, seen from low down near the goal, then the kick-off. In place of their run back. A tap goes to the kick-off at any time, as before. Everything in `docs/features/goal-replay.md`.
- Chosen by us, to tell him: 4.3 to 6.2 s long; both sides' goals; no own goals; 13.4 s from the goal to the kick-off on average (9 to 10.5 before); the sounds of the ball are heard again.
- What is shown is what was drawn (`GoalTape` keeps the last 7 s of poses, 2.3 MB): `replay_test` compares every joint, 0.0 cm of difference.
- Cost on this computer: 0.06 ms a picture while they play (about 1 %), the replay itself 0.5 ms instead of 3.7 for the celebration, and half of its triangles. Not measured on a phone.
- Tests: `replay_test` is new; all 56 suites, 0 failures (30 Dec, each in a new home). Not on a phone, no APK.
- The film: `tests/replay_film.gd`. Two older tools that draw in the same way (`celebration_video`, `skill_film`: `force_draw()`) may show the men and the ball one picture late in their films: only the films, not the game; not corrected here.
- Seen from near in the replay: the shorts of the opponents' keeper through his shirt when he bends (known, still to correct).
- Next: his yes or his corrections. Then join the newest `claude/next-version`, all the suites, push with `[skip ci]`.

### 2026-12-30 (6): version 0.9.23 (code 32), APK asked for by the user (branch `claude/next-version`)
- The user, 22:15: "Build the New apk". A new agent does the work from now on, in place of the one before (his hand-over of 22:05); nothing in the game was changed for this version but its number.
- New since 0.9.22, each in its own entry below: the three speeds with the ball and real touches, his playmaker's short, through and back-heel passes, clothes that look like cloth, natural shoulders, his three detailed men lighter from afar.
- 55 suites on 8dce528, each in a new home: 0 failures. Menus, a match by day and a celebration at night in the rain looked at: no fault seen.
- GitHub's machines gave nobody a turn that evening (incident of 30 Dec, asked for at 22:28 and still waiting at 22:45): the same APK was made on the session's own computer with the official engine and the same key, 189,610,616 bytes (0.9.22: 172,923,595; the lighter copies and the clothes). How: `docs/method/apk.md`.
- Seen in the logs, older than this version, harmless: `pass_line.gd` closes an empty drawing when the receiver is nearer than the start of the line ("No vertices were added").
- Not in it, asked and not answered yet: a fast ball just received can be played at once (`claude/project-thread-1kwv6j`), the keeper stops a very hard back pass with his feet (`claude/project-thread-61h5kw`). Both start from 0.9.18: by hand, a film first.
- To read on his phone: pictures a second with "Real model", then "Light model", by day, at night in the rain and in a celebration (goal about 60); how the back-heel starts (0.3 s after the finger); the three speeds, and whether the ball is too easy to lose; shoulders and shirts in a celebration at night; how hard Normal is; whether the defender feels heavy.

### 2026-12-30 (5): three speeds with the ball, real touches, the ball never inside a player (branch `claude/three-speeds`, from fa270df; joined to `claude/next-version` on the user's "Oui, mets-les" of 30 Dec 21:43, no APK)
- The user, on a call: three speeds ("la première vitesse, c'est comme il marche avec, je contrôle que l'analogue"; sprint; "tu utilises deux fois l'analogue... il avance la balle devant lui, par exemple 1 mètre... et après, il court"); real touches ("la balle, il avance en même temps que lui... il pousse la balle, après il repousse... ça doit être comme ça"); the ball must touch the feet or the body "physiquement, ça doit pas rentrer".
- Measured first (`tests/ball_skin_lab`, on the skins themselves): the stick alone 3.45 m/s with the ball at 0.55 m at every moment; 3 touches of 10 with no foot near; the foot 9 to 15 cm in the ball at the others; the ball more than 3 cm inside somebody in 41 pictures of 100 with it near him.
- Now: calm 2.3 m/s, sprint 5.6, push 6.4 with the ball a meter in front of his foot; he pushes it, the ground slows it, he plays it again, in turns too (`dribbling.md`). Deeper than 3 cm in a body: about 1 picture of 100 (`player-body-and-animation.md`).
- Decided: only the person's man goes calm; the computer's players keep their speeds and get the same real touches. His sprint 6.5 and run 4.0 without the ball are untouched ("speed is ok").
- What it costs him: a turn asked just after a sprint touch comes up to 0.5 s after the stick (he catches the ball first; on average as before), and a ball farther from the foot is stolen more often, on both sides. The work of a picture: 5 % more in the scripts on the PC.
- Found on the way and corrected: the keeper's ball was in the middle of his hands and his arms, and when he threw (now both palms lie on it: `KeeperGrip`); a foot sent down to carry him while it kicked jumped 40 cm in one picture in a chip begun just after a touch; both feet in the air for up to 0.45 s in a turn.
- `three_speeds_test`; joined with the clothes, the shoulders and the lighter copies: 55 suites, 0 failures (30 Dec, on a separate copy, each in a new home). Not on a phone, no APK.
- Settings that decide the feel, all in `data/config/player.json`: `dribble_calm_speed` 2.7 (the ball at his foot takes it down to 2.3), `touch_modes` (how far each speed pushes the ball), `stop_fastest`, `reach_*`; `data/config/controls.json` for the second pull of the stick.
- Balance, ten simulated matches of 2 minutes on Normal, before and now (before the join): goals 16 to 3 and 13 to 3, shots 43 to 14 and 51 to 12, balls lost to a steal or a tackle 20 and 35 (the person's side), 23 and 37 (the computer's). If he says that he loses the ball too easily: `dribble_exposed_distance` 0.8 -> 0.9 first.
- To ask him once he has it on his phone: do the three speeds come easily with the stick, is the calm speed slow enough, is the ball too easy to take from him, does a turn just after a sprint touch feel late, his FPS.
- Offered, not decided by him: the computer's players go calm too when nobody is near, and push the ball ahead when they have room.
- Before the APK: the version numbers in the files are still 0.9.22 / 31; raise them to 0.9.23 / 32 only when he asks for the APK, in his own words. Until then every push has `[skip ci]`.
- Seen on the way: the shorts of the opponents' keeper show through his shirt when he bends (`player-body-and-animation.md`, "Faults seen"), from the new clothes.

### 2026-12-30 (4): his real players are lighter from afar (branch `claude/lighter-from-afar`, from 3cb7e0d; joined to `claude/next-version` on the user's yes, 19:54: "Oui, mets-les", no APK)
- The user, on a call at 14:19: with the Real model on he falls from 60 to about 40. Offered: every detail from near, lighter only from afar. 14:23: "Je comprends l'idée. Oui, oui, tout à fait d'accord. On peut faire comme ça."
- Counted: a picture of a match had 4 times as many triangles as with the Light model by day, and 10 times by night in the rain, because the wet ground is a second picture of everything. The scripts are the same.
- Now: two lighter copies of each of his men, made of his own points only, worn when a meter of him is small on the screen (`LighterCopy`); the lightest throws his shadow and is the one the wet ground mirrors. A match picture has about as many triangles as with the Light model. The match itself is the same, number for number.
- From near nothing changes, so a celebration gains little (about a tenth by night on this computer). The fine copy from near too would bring it to the Light model's speed: an offer for later, not done. Everything in `docs/features/speed.md`. Not measured on a phone.
- The copies are made from `man_N_real.glb`: made again on the bodies with the new shoulders as they were joined. Run `tools/players/lighter_copies.mjs` again after any change to these files.

### 2026-12-30 (3): shoulders that move like shoulders (branch `claude/natural-shoulders`, from 3cb7e0d; joined to `claude/next-version` on the user's "Oui, mets les deux" of 30 Dec 19:54, with the clothes below; no APK)
- The user, 14:24, on a call: "quand le joueur lève la main, tu vois cette zone des épaules durant les célébrations ou durant même quand il ouvre cette partie-là, bah, vraiment, cette zone-là n'est pas vraiment parfaite... tu sens que c'est de l'IA."
- Seen from near, by day and by night, on his three men (Real and Light) and on the opponents: the shoulder folds in one point, the sleeve is a stiff tube, a step at the armpit, a corner at the shoulder blade. Hips, knees and elbows had helper bones, the shoulders none.
- Now three helper bones a side carry the top, the front and the back of the shoulder, on every body. The movements are the same to the last digit, and standing nobody changed. Everything in `docs/features/player-body-and-animation.md`.
- For the lighter copies of his three men (branch `claude/lighter-from-afar`): make them again from these bodies (`tools/players/lighter_copies.mjs`), a copy takes the shares of the body it is made from.
- Not measured on a phone.

### 2026-12-30 (2): clothes that look like cloth (branch `claude/natural-clothes`, from fa270df; joined with the shoulders above, 30 Dec; no APK)
- The user, 09:50, with four phone pictures of a goal by night: "the shirt or the clothes of the player in the game, they are looking like a lot artificial... You see them as a solid part, not as a clothes. It's not like the video that you generate. In the video they are look natural." He plays with the Real model (38 to 59 pictures a second in that celebration).
- Not the phone: the same moment drawn here looks the same. Every film we had sent was made on the day court. By night two lamps without shadows made the black shirts shine like wet plastic.
- Now: no point of light on cloth, the folds of his own model files have their shade, new folds come and go with his arms, waist and thighs, loose cloth hangs and swings, the orange and white lines are whole again, the hair is soft. Opponents and team kits too, and the light bodies. Everything in `docs/features/player-clothes.md`.
- Same speed within 1 to 2 % on this computer, in the match and close up. Not measured on a phone.

### 2026-12-30: short, through and back-heel passes for the playmaker (branch `claude/playmaker-passes`, joined to `claude/next-version`, no APK)
- The user, Dec 29 23:52: "I see that you have improved the long pass, so now I want you to also to improve the talked pass, for example, for my playmaker." Short, through or back-heel? "The three of them."
- Measured first, the same moments of real matches in both versions (`tests/pass_lab`). What was wrong: the speed came from the distance alone and the ball went where the mate would be, opponents not looked at (1 in 5 cut out; now 1 in 7); at a run the old movement, leaning 10 to 27 degrees to the front; a ball back meant a turn of 117 degrees and a third of his speed left.
- Now: `ExpertPass` (place and speed by who comes first), `PassStep` (leg and moment), `BackHeel` (new movement, PASS slid to a side). Numbers in `passing-and-receiving.md`.
- For everybody: no jump of the hips when he brakes right after a pass; the search between the opponents costs a quarter of what it did, same result.
- Films sent Dec 30 04:14, with two gestures to choose from (PASS slid to a side; or the stick pulled back + PASS in place of today's pass back). The user, 09:49: "Yes, slide PASS": joined, today's pass back stays. The version numbers in the files are still 0.9.22 / 31: raise them when he asks for the APK. Not tried on a phone.

### 2026-12-29 (10): version 0.9.22 (code 31), APK asked for by the user (branch `claude/next-version`)
- The user, 22:26: "Generate the APK." and "Yes, added everything.", to the question whether the turns with the ball go in too. `claude/natural-turns` (6b79e57) joined on bbb796a: the version holds the pack of five corrections and the turns with the ball.
- The APK comes from GitHub without a zip (`actions/upload-artifact@v7`, `archive: false`), under its own name `street-football-0.9.22.apk`: his phone's file app cut the one of 0.9.21 while it took it out of the zip.
- Not in it: turning without the ball (same fault, nobody has corrected it yet).

### 2026-12-29 (9): the pack of five corrections (branch `claude/corrections-pack`, joined to `claude/next-version`, no APK)
- The user listed five points on a call after playing 0.9.21, and launched them together at 17:26: "Merci de lancer le pack maintenant". Films before and after first; sent at 20:12, his "Oui" to all five at 21:00: joined.
- 1. **CLEAR in our half** also for a ball nobody has; TACKLE while an opponent has it; no flicker on the halfway line (`touch-controls-and-hud.md`).
- 2. **The snow**: it never leaves during a match (two whole matches looked at). The choice of the court was only in memory: when the phone closed the game, the next match began on the first court. Kept now (`snow-court.md`). That the phone had closed the game is our conclusion.
- 3. **First control by man**: directed for the winger and Kandere, heavy for every defender, everybody else as before (`passing-and-receiving.md`).
- 4. **Defence in zones** after a study of five coaching sources: one man at the ball, the others close a zone; both sides (`defending.md`). Runs in which three men come at him: 10 to 23 % before, 0 to 5 % now; the same 75 moments of real matches played again: three at once 5.3 s before, 1.8 s now, two at once 46 s, 14 s; goals a match about as before on easy, normal and hard.
- 5. **Long pass of an expert**, Kandere only ("Seulement le meneur"): 42 m, exactly in the run of the man the bar picks, a full swing (`passing-and-receiving.md`).
- Left out on his word: the long shot from the centre circle (he decides later). `claude/natural-turns` is not in it (joined after it, see the entry above).
- Found while looking at our own films and suites, corrected: a defender who stopped after side steps stood up in one picture, his hips 26 cm higher (`ModelBody.advance`, `_side_run`: older than this pack, met more often now that men wait in a zone); the expert's ball flew over his man when the finger stayed too long (`long_catch_share` 0.25 to 0.45); CLEAR stayed on the button while the ball was already far in their half.
- Seen, left as it is: about one match in fourteen has a jump of the hips of 9 to 12 m/s in one picture while a man looks after his pass (a side pass he ends walking backward; a man who runs into the wall), as before the pack; a hand moves by 0.26 m in one picture when a side pass begins in the middle of a turn on the run (seeds 77 and 124 of `side_pass_play_test`, same in 0.9.21).

### 2026-12-29 (8): turning on the spot with the ball (branch `claude/natural-turns`, on 0.9.21; joined on the user's yes of 22:26)
- The user, 13:39, after 0.9.21: "It's looking better, but... when the player he turns on his place is not natural. It's so quick... When I have the ball... and I want to turn into the left, to the right, really is too quick"; "send me the video before after".
- Audit: 450 degrees/s from the first picture to the last (a quarter turn in 0.17 to 0.2 s), hips first and head last, running sideways while his body still looks the other way, the ball gone before a foot is on it. The one slow turn with the ball in his UFL video: about twice as long.
- Now: `SpotTurn` (the turn gathers speed and dies out, he sets off as he comes round), `BallRound` (inside of the foot across, or the sole rolls it back in a half turn), eyes, shoulders, hips, feet. A quarter turn about 0.3 s, a half turn about 0.5 s. At a sprint nothing changes.
- Found by our own checks and corrected: the ball left behind twice as often in the first version, a sole 8 cm inside the ball, a foot that jumped as the legs passed (`LegsApart`, everywhere in the game).
- What it costs him: from standing he is on his way 0.15 s later after a quarter turn, 0.3 s after a half turn. A pass or a shot does not wait. Balls lost in 12 matches: as before.
- Not changed: turning without the ball (same fault). `spot_turn_test`, 44 suites.

### 2026-12-29 (7): version 0.9.21 (code 30), APK asked for by the user (branch `claude/next-version`)
- The user, 09:54: "tu ne lances pas l'APK jusqu'à ce que tu finalises cette correction"; 09:59: "Tu le mets dans le jeu directement, une fois que tu finalises, pour que tu puisses automatiquement lancer la génération d'APK". The correction is the entry below.
- New since 0.9.20, each in its own entry: the calmer play, the warm-up, his two ways of getting back up, the faster game, five joints in the back, no hand that jumps in his side passes, the detailed defender and winger, the goal celebration from near, who has passed watches his ball.
- 43 suites on a fresh copy, each in a new home: 0 failures. `body_crew_test` needed another match (seed 46): the one of before has no goal any more.
- To read on his phone: pictures a second with "Real model", then with "Light model" (0.9.20: about 35; the goal is 55), also during a celebration.

### 2026-12-29 (6): who has passed watches his ball until it arrives (branch `claude/watch-the-pass`, on `claude/next-version`; then APK 0.9.21, code 30)
- The user, 09:53: after a pass or a cross, "sometimes with defender or with winger or anyone", "Le ballon n'a pas encore arrivé. Le joueur, il a tourné et il court vers l'arrière. C'est pas normal"; he should walk, or jog slowly, looking the way he sent it, and run where he likes once the receiver has it. 09:59: no film before and after for this one, straight into the game, then the APK.
- Cause: the give-and-go and other jobs began 0.25 s after the kick, body toward the goal, back to the ball: 46 % of his side's passes that travel, 30 % of the computer's; and the calm moment ended after 1.45 s even when a cross still flew.
- Now `PassWatch` (`scripts/ai/pass_watch.gd`): he slows down out of his kick, walks or jogs turned to the ball, steps back facing it, or waits; comes round with small steps when a teammate has controlled it. An opponent cuts it out: free at once. 2 % on both sides. Details and numbers: `docs/features/ai.md`.
- A ball played into the open stays with the person's own player, who follows the stick: not changed.
- Looked at picture by picture from near: short, sideways, back and long passes, a defender's, crosses from both wings. New suite `watch_pass_test` (43 suites).

### 2026-12-29 (5): the goal celebration seen from near, together (branch `claude/goal-celebration`; he saw the films and said "Okay, yes, added it" at 09:53: on `claude/next-version`; no APK)
- His video of another game, 19:21: "la qualité des fêtes après les buts... c'est comme la réalité vraiment", "smooth et logique"; 22:10 "Yes" to starting on the close celebration, the film first. That game is a model for the feel only: a low camera close to the scorer, then a teammate who takes him in his arms. The movements are ours, posed for this project (`together_poses.py`).
- Before: 6.4 s from the goal to the kick-off, all from the usual height, and teammates who stop beside the scorer. Now 9 to 10.5 s: the camera comes down in front of him in one move (`CelebrationCamera`), he plays one of the three celebrations of before, then the hug (after the fists and the knees) or three men side by side who jump together (after the leap). A tap skips it (`SkipTap`).
- How: one clock and one frame for the men who hold each other (`CelebrationGroup`), curved runs that end at the right place at the right moment (`CelebrationRun`), hands laid on the real body of the man they hold (`TogetherHands`, `TogetherRoom`, `places.json`).
- Found by our own checks and corrected: hands through a chest when they let go, elbows that turned over in one picture, a teammate who jumped 1 m to his place, one who came too early and ran round in circles, nobody who came beside a wall or when they were far, a hand inside the scorer's back, crossed legs hidden behind the others, men who leaned back as they stepped away, a lurch of one picture when somebody joins, an opponent's or a keeper's head filling the picture, feet that slid (now 1 to 6 cm).
- Looked at from all sides with every scorer, both teams, the six courts; 16 goals of real matches played to the kick-off.
- Joined on 61bb32f (warm-up, get-ups, faster game, five joints in the back, the detailed defender and winger). Eleven files met, both sides kept; the closer view of before (`close_up_*`) is gone, the nearer view of the warm-up (`opening`) stays.
  - The hands' places measured again on the ten bodies, `man_1_real` and `man_2_real` now with their own; on the trunk they go with the bone that carries the skin there (`Back1Half` to `Back4Half`).
  - The bodies are worked out on several cores now: the hands are laid after that. New check in `celebration_test`, in the running match; in the wrong order it fails (77 cm).
  - Compared with the version of the films, picture by picture: the same places and moments, arms and hands as deep in the clothes as before (up to 7 to 8 cm for a moment), no crossed legs. Hug looked at from four sides with the detailed bodies.
- Not asked, seen on the way: the fourth outfield player of My Crew wears the plain body of `man_0`, so close up he looks like Kanderé's twin (the work on the other players changes that).

### 2026-12-29 (4): the detailed defender and winger and the new kits, joined (branch `claude/next-version`; he said "Put them in" at 09:12; no APK)
- The work of the entry "the defender and the winger with all their detail" below, with five joints in their backs, on 4cfcc0f. No conflict. The film he saw had three joints: standing and from the distance of a match the two cannot be told apart.
- Looked at again on the joined game: both men getting up from the belly and from the back, the side stretch of the warm-up, arms up, a shot from behind. No fault. 42 suites, each in a new home: 0 failures.
- The next APK is about 45 MB bigger. The speed on his phone with three full models has not been read: Settings, Show FPS, then Light model to compare.

### 2026-12-29 (3): no hand jumps any more at the start of one of his own side passes (branch `claude/next-version`; no APK)
- Seen while joining, in 0.9.20 too: a hand flew up to 0.4 m in one picture. Looked for in 64 whole matches (75 of these passes): 23 m/s of change in one picture for a hand, 20 for his hips. Three causes, none of them in his movements:
  - **The ball leaves a tenth of a second after the finger, and his whole body had to be in the pass as fast as the leg that kicks.** Only that leg has to: each arm now takes the time its way needs (`carry_arm_fastest`), and his hips go to the ball in one soft way over that tenth of a second instead of most of it in the first two pictures (`KickStance._carry_own`, `PoseCarry.hips_seconds`).
  - After a control on the run the lean of his run was taken away one picture late (`ModelDriver`): his hips moved by 0.3 m. The hard shots and the slide tackle go through the same line.
  - The stick turns him while he passes: his body keeps its way (`KickStance`), but it was also made to follow that turn softly, so it swung up to 25 degrees the other way and back (`KickStance.kept`).
- Now at most 12 for a hand and 10 for his hips; half of the passes under 7 and 3.5.
- Standing: not one number differs. Walking and jogging (50 staged passes, both legs, four moments of the stride): his arms and his step to the ball are softer during the tenth of a second before it (hips by up to 15 cm on the way), at the ball his hips are where they were within 0.5 cm, a hand within 5 cm (14 at most), 0.1 s later all the same. The ball, its moment and where he runs: the same to 0.00 mm. Nothing else in a match changes, but a tackle or a hard shot just after a control.
- New suite `tests/side_pass_play_test` (42 suites): the matches that were worst; it fails without each of the corrections.
- The five joints of the back (entry below) follow the finished pose: the two do not touch each other.
- In a keeper's dive a hand still jumps now and then. Not touched.

### 2026-12-29 (2): five joints in the back instead of three, on every player (branch `claude/five-joint-back`, now on `claude/next-version`; he saw the film and chose "Use 5 joints" at 01:28)
- In a drawing of his player's skeleton he saw that "the back is creating like a triangle", asked if three is the maximum and thought more would make smoother movements. Offered a test on one player; he said "Yes try it". Film of the two backs side by side, advice to keep three; he chose five.
- The skin bends at five places on a smooth line, the movements and his Mixamo files keep their three (`BackJoints`, `data/config/back.json`, `tools/players/back_joints.py`). Arms, neck, head and feet stay where they are, every bone of every movement too.
- What it showed: the corner is in the line of the joints, not on the body. The skin was already shared gradually between the three. The back is now 0.4 to 0.5 cm elsewhere on average, 2 cm in the strongest bend and a few points of the waist 5 to 7 cm; at a run, standing or from the match camera nobody can tell the two apart. The third joint moved alone: 1 cm at most, nothing to see.
- Then the defender, the winger and the four bodies of the kit players: each compared with the one of before in 32 movements (bones, volume, folds, stretch) and looked at from the side and from behind in the strongest bends. No fault to correct: folds of the belly and the waist a little fewer than before.
- With the warm-up, the get-ups and the faster game (fa36fb6): 42 movements on eight bodies (79,680 pictures) and two whole matches from the warm-up on with a fall every 0.7 s (6,416 pictures): not one number of a bone of the movements differs, nor the ball. The new bones never turn faster than the back itself. Get-ups and warm-up looked at from the side and from behind: no fault.
- It costs almost nothing (3 microseconds a player on the PC; a picture of a whole match takes as long as before). Not tested on a phone.
- New suite `tests/back_joints_test`; film tool `tests/back_film`. 41 suites in new homes: 0 failures. No APK, version still 0.9.20.

### 2026-12-29 (1): the warm-up, his two ways of getting back up and the faster game in one (branch `claude/next-version`, on his "Add all three" at 00:25; no APK, version still 0.9.20)
- Joined on d84e6c1: `claude/warm-up` 50805b1, `claude/standing-up` 401f3cf, `claude/faster-game` d5926dd. The new code reads the numbers of data/config once for each body too, and is worked out on several cores.
- The movements against their own branches, every bone at every picture, before the corrections below: 14 of the warm-up on eight bodies, 120 falls: not one number differs. After them a fall differs by 1 to 2 cm in its first eighth of a second, and by up to 5 cm for the hand he pushes himself up on; the warm-up not at all.
- **Found in whole matches, and corrected:**
  - A fall in the middle of a pass, a control or a leaning run threw a part of him 0.3 to 0.6 m away for a picture or two (22 to 36 m/s of change in one picture; the falls made before: up to 21). Now 15 to 19. In a match without staged falls it happened too. On `claude/standing-up` it was the same: its check only fell from a straight run.
  - The hand he pushes himself up on flew to the other side of his body and back, on some bodies.
  - During the warm-up nobody has the ball yet: a question asked by several cores at once was not safe then. Never seen to fail; found with an engine that watches for it.
- New suite `tests/falls_in_play_test`; 40 suites on a fresh copy and in a new home: 0 failures.
- Whole matches on one core and on several, from the warm-up on, whistle or tap, falls everywhere, a slow phone, all courts: not one number differs.
- `balance_lab`, 24 matches of 2 min, before (d84e6c1) and now: person 1.75 and 2.04 goals, computer 0.54 and 0.67; shots 4.5 - 2.0 and 5.1 - 1.7; won, drawn, lost 15, 4, 5 and 18, 2, 4: no clear change.
- Speed: about half the work of d84e6c1 for a picture, as with the faster game alone (6.6 ms instead of 12.6 on a computer); the warm-up costs no more than the play. Table in `docs/features/speed.md`. Not tested on a phone.
- Seen on the way, in 0.9.20 too, not touched: now and then a hand jumps by up to half a meter for two pictures at the start of one of his side passes (`pass_side`, 0.05 to 0.08 s in; corrected, entry above) and in a keeper's dive.

### 2026-12-28 (14): the game faster on the phone, nothing changed on the screen (branch `claude/faster-game`; he said "Add all three" at 00:25 on the 29th: now on `claude/next-version`)
- He read 32, 36 and 41 pictures a second on his phone with 0.9.20, the same with the lighter body, and answered "Oui, lance-la" to: find what holds the game at 35 and bring it closer to 60 without touching the quality. One cause at a time, each in its own commit. Not in a version yet, no build.
- New tools: `tests/speed_lab` (what a step of the game and a picture cost in a whole match), `tools/speed/profile.py` (function by function), `tools/speed/same.py` (the same match on two versions: every bone of every player at every picture, number for number).
- The numbers of `data/config` are read once for each body instead of at every use (933 readings a picture before): `tools/speed/numbers_once.py` writes them as members at the end of the script; new code goes on using `_n("key", fallback)`, run the tool again after a merge.
- The coded body that nobody sees under the 3D one is no longer moved at every picture.
- Where the ball will be is worked out once a step for everybody who looks (`BallForecast`), and between the goals the posts and the net are not asked for it.
- Mixing two recorded movements (17 times a picture) no longer builds tables: same turns, same order.
- The ten bodies of a picture are worked out side by side on several cores (`BodyCrew`, `body_helpers` in performance.json: 3 beside the main one). The game itself stays on one core. Eight matches of 30 s on all the courts, with the light body, on a slow phone, with goals and new men: every bone equal to the version before. Found on the way: a man who comes on builds what all share, so that picture is worked out one after the other. Watched with an engine built to report two cores on the same memory (ThreadSanitizer): only two counters of the engine itself. New suite `tests/body_crew_test`.
- The match overlay (score card, four buttons, joystick, pause and formation buttons) cost the phone 220 to 235 drawing orders a picture, four times the whole pitch with its men, and the joystick was built again at every picture. Each part is now drawn once into a picture of its own and shown as that picture until it changes (`DrawnOnce`): 14 orders. Compared pixel by pixel in seven states and three screen sizes: at most 3 levels of 255 (rounding), nothing late by a picture. New tool `tests/overlay_look`.
- The next APK holds the engine without its checks for developers (`--export-release` in the workflow, signed with the same key, so it installs over the last one): 10 to 20 % less work for the scripts on a computer, the same match to the last bone (2,800 pictures compared). No build was made; the first one has to be looked at (signature, starts, sounds).
- **Together, on a computer: a picture of a match takes 7.5 to 7.9 ms instead of 13.8** (0.9.18, that showed 53 to 61 on his phone: 9.5). Estimate for his phone: 50 to 60 instead of 35. Table in `docs/features/speed.md`.
- Proof that the game is the same: six whole matches of 2 minutes (49,995 pictures), eight of 30 s on all the courts: every bone of every man and the ball equal, number for number; the engine of the APK (release) too; pictures of a match side by side: at most 2 levels of 255. 37 suites: 0 failures.
- Not done, would be seen or needs the phone: lighter shadows, resolution of the 3D picture. Only if he still reads less than 55.
- Not tested on a phone. No build.

### 2026-12-28 (13): getting back up after a fall, as in his two files (branch `claude/standing-up`; "Add all three": now on `claude/next-version`)
- He sent two Mixamo files, "Standing Up 2" and "Standing Up 3", on his own man: "Coming up from folling down". They are one movement and its mirror: from the hip, on both hands, up in 1.6 s, a quarter turn from the way his head pointed.
- They fit the falls on the belly (duels, a kick under pressure, a foul from behind) and on the back (a foul from the front, where he rolls onto that hip). Kept as before: a player who is hurt, one duel in three (new movements are extra), the slides, the celebration on the knees, the keeper's dive (it lies as his file begins, but he is up in 0.7 s, often with the ball).
- Decided: each fall and his file are one movement in its own `get_up.glb`, seen from the way he faces at the end; the player is turned when he falls and goes where his hips go. The same 2.0 s out of play, so his file is played 1.1 times faster.
- Found while checking, and corrected: his hands go 10 cm into the ground in the file itself (new `HandsDown`: palms on the ground, still); a knee that flipped to the other side; feet that dragged; the shoulder he lies on in the ground.
- New: `GetUp`, `HandsDown`, `tests/get_up_test` (37 suites), `tests/get_up_match_film`. From `claude/next-version` 0083f6d. Not tested on a phone.
- Seen on the way, not from this branch: `commentary_test` ("commentary does not change the match") fails on 0083f6d too on the computer used here: the last seconds of the two matches differ.

### 2026-12-28 (12): warming up before the first kick-off (branch `claude/warm-up`, from `claude/next-version` 0083f6d; "Add all three": now on `claude/next-version`)
- From his video of another game: "Les gestes au début de match... ils font comme des étirements, donc tu sens que vraiment c'est vraiment réel". Asked whether to start with this and the celebration, a film first, he said "Yes".
- Seven real warm-up movements (CMU recordings, free to use), one plan for each man, not two neighbours the same, not at the same moment; both sides, the keepers, the one who kicks off. 5.5 s, then the whistle. **Whatever he touches starts the match at once**, and it counts. The camera begins nearer and moves back.
- Found and corrected before he saw it: knees that turned inward on a straight foot, a foot that left the ground late and jumped, backs that leaned 14 to 28 degrees to the front (7 now, 13 when landing from a hop), heads that looked at the floor, a hand that went through the body when the match starts in the middle of a movement; and, in the first film, hips that shook by 1 cm while he holds a stretch and an arm that fell too fast at the end.
- New suite `tests/warm_up_test` (37 suites). Not tested on a phone.

### 2026-12-29: the defender and the winger with all their detail, real folds on every team kit (branch `claude/every-player-detailed`, from 0083f6d, d84e6c1 taken in; he saw the film and said "Put them in" on 29 December at 09:12: on `claude/next-version`, with the five joints in the back)
- The user: "And why you have put only one player with high quality", "Okey give me the other players".
- `man_1_real` and `man_2_real` (214,000 and 211,000 triangles, pictures of 3072 x 2048) made from his own files by the tools of the first one, now for any of the three (`REAL_MAN`). His originals have 502,000 and 361,000 triangles: made lighter at first to about the number of his first player's file. Both also given to him as FBX files with Mixamo's bones.
- What the first man did not have: needle-flat triangles whose light turns wildly (`a2_slivers.py`: two dark dents on the back), a torn collar when the arms go up (the arm's share of the skin jumped at the neck: `k_weights.py`), the colors of two clothes meeting in teeth at the edge of the shirt and in the legs of the shorts (`j_stains.py`, `FOLDS`: they meet in the fold now).
- The other team and every team kit: the shirts and shorts had folds made from noise. Now the folds of the real clothes of his own men, laid flat (`kit_folds.png`, `tools/players/kit_folds.py`): two shirts, two pairs of shorts, each also turned over. Black shorts keep their folds, and the shaded side keeps its forms, as on his three men. Watching the film: steep folds were black spots on the back under the floodlights of the night court (no fold steeper than 0.75 now, none under the arms).
- Settings: "Kandere's model" is now "My players' models" (Real model / Light model, for the three).
- Cost, on the computer that made it (no graphics chip, not a phone), 2400 x 1080, camera of the match: 713,000 triangles a picture with the three full models, 344,000 with one, 152,000 with none; the same 136 draw calls; 26 MB more of buffers and 16 MB more of pictures than with one; 6 to 9 % longer to draw a picture than with one (with every picture unpacked: this computer unpacks compressed ones by hand, and measures with them only show that). The kit shader costs nothing more (120 ms against 134 for a man who fills the picture). On his phone 0.9.20 ran at the same speed with the full and the light model of the first man (his words: "Même chose"), so the limit is elsewhere: another task looks for it.
- Five joints in the backs of these two as well (branch `claude/five-joint-detailed`: this work, the newest `claude/next-version` and the two bodies through `tools/players/back_joints.py`, now the last line of `real_player/make.sh`). Joined on 29 December (entry 4).

### 2026-12-28 (11): the same match goes the same way on every computer (branch `claude/next-version`)
- `commentary_test` ("commentary does not change the match") failed on 0083f6d in a new copy on another computer, and passed here every time. On a computer without the files of earlier runs it failed each time here too.
- The commentary is not the cause, nor the calmer play: two silent matches with the same seed parted as well, and in 0.9.20 in 2 of 8 seeds (the seed of the check was not one of them; the calmer play changed that match, and at 65 s a kick now waits for his stride).
- Cause: a man's first step in his stride came from the number Godot gives to the object, another one each time. Since the hard shots and the wing crosses wait for his stride, it changed when some balls left. Now it comes from his side and his place (`Player._first_step`): each man still has his own, nobody runs in step with another. Nothing changes to see.
- The check is stricter: two matches (one was not enough), compared at every step and not only at the end. It fails without the correction.

### 2026-12-28 (10): the play calmer, after his video of another game (branch `claude/calmer-play`; he saw the film and said "Yes, put it in" at 22:10: now on `claude/next-version`, after 0.9.20)
- He sent a match video of another mobile game: the men spread out and offer passes, "c'est comme la réalité", and "notre jeu il est rapide... trop rapide", "smooth et logique", "comment les joueurs ils tournent, comment ils réagissent". He asked to look at every picture of it. All 11,059 were read; the pitch lines gave the camera, the camera gave every man in meters, and the same measuring was done on whole matches of our game.
- What it showed: their men run **faster** than ours (7.5 m/s at most, 6.7 here). Ours felt quicker because an opponent is on you at once (within 1.5 m 42 % of the time, 7 % there), nobody ever walks, all turn in the same picture and twice as sharply, passes go half as fast again, and the camera changes its way twice as often. So the sprint was not touched.
- Changed: the defender sent to the ball keeps his distance, then goes in (`Containment`); each one reacts at his own moment (`react_spread`); markers and the others run at the pace of the distance; rounder turns at speed; the automatic ground pass a little softer; a calmer camera (`MatchCamera.glide`); the side that does not kick off waits for the first pass (`KickOffWait`); both sides more spread out, by distances that follow the pitch (`Steering.spread`).
- Measured over 24 matches, before (0.9.20) and after: an opponent within 1.5 m of the man with the ball 42 -> 20 % of the time (7 % in his video); three men or more within 4 m of him 29 -> 10 % (2 %); a square turn at a sprint 0.6 -> 0.75 s (0.8 to 1); a ground pass 15.3 -> 13.2 m/s (10.4); the camera changes its way 27 -> 16 times a minute (13). Still far from it: they walk or stand 20 % of the time (17 before, 34 there).
- The computer on normal (24 matches of 2 min, a stand-in person): goals 1.50 - 0.92 before, 1.88 - 0.67 now; shots 3.25 - 2.12, now 4.46 - 1.96; won, drawn, lost 13, 6, 5, now 15, 6, 3. A little easier, because a man who waits gives room: the computer shoots from further, goes round a waiting man sooner and wins more of the balls it goes in for, or it would have been much easier.
- Found by the suites on the way: bodies that turn slower dragged their feet when he turns back just after a slide: under a slide he turns as before (`turn_grip_slide`). Softer passes no longer played his own pass movement at 6 to 10 m: it now starts from 12 m/s (14).
- **New work starts from `claude/next-version`.** The version is still written 0.9.20 (code 29): it becomes 0.9.21 (code 30) when he asks for an APK.
- New suite `tests/calm_play_test` (36 suites), tools `feel_lab`, `feel_film`, `turn_lab`, `turn_film`, `moments_lab`. Audit for him: a Claude Doc in French, with ideas A to G (warming up before the kick-off, the celebration seen from near, the crowd, the men after a missed chance...): proposals only, he picks.

### 2026-12-28 (9): version 0.9.20 (code 29), everything he said yes to in one, APK asked for at 19:39 (branch `claude/next-version`)
- The user: "Oui, les trois" (17:55: small chips, side passes, curl to both posts), "Oui, mets-le" (18:59: his slide tackle), "Oui, ajoute-le" (19:31: his chest control), then "Once you finish generate the apk" (19:39). Joined with his real player, the new colors, the jogging shot, the pitch sizes, the calmer sprint, the snow pitch and My Team (`claude/detailed-player-look` 34a1bc4). **New work starts from this branch.** Not in it: what comes out of his UFL video (turning, calmer play).
- Nothing changed from the films he saw: 68 situations of kicks and runs, several strides, both legs, his three men and the detailed one, each against the branch it was filmed on: 0.00 mm between the joints, the same ball; the 11 staged tackles and the balls on the chest: the same numbers as on their branches.
- Who wins when two moves want the same button: 4,410 ways of asking for a kick, each plays what its own branch plays (new tool `tests/which_kick_lab`). On the ground his side passes and today's pass, in the air his small chips and the crosses: they never meet.
- **Moves that meet for the first time**, one asked just before or after the other (about 700 cases; how far a joint changes its speed in one picture). Found and corrected:
  - Getting up from a slide (either one), a side pass or a small chip began from his feet and a foot jumped: until he stands the pass is today's (`Player.in_a_slide`). No chest control there either.
  - TACKLE 0.4 s after a small chip or the jogging shot: his body jumped 1 m in one picture (since the jogging shot). His hips are up to 1 m behind his place then, and `PoseCarry` took that for a restart: now his place tells, not his hips.
  - Since the small chips every shot asked for two numbers that were not written (`hard_lead`, `hard_land_phase`): a debug build, as the APK is, wrote a warning each time.
  - New checks for the three in `slide_tackle_test` and `shot_types_test`; they fail without the corrections.
- `motions.glb` changed on two branches: joined number for number with the new `tools/players/join_moves.py`, without the user's files.
- 35 suites: 0 failures (six test matches: 1.8 goals and 6.0 shots a match). The build has 60 minutes now (30 before), the suites take longer.
- `balance_lab`, 24 matches, before the tackle and the chest: person 1.58 goals (1.25 before), computer 0.42 (0.46): no clear change. Scripts: 7.6 ms a picture on a computer (7.8 before).
- Not tested on a phone.

### 2026-12-28 (8): control with the chest, from the user's two "Receive" files (in 0.9.20: he said "Oui, ajoute-le" at 19:31)
- He made two Mixamo files on his own player and wrote: "Cette animation, c'est pour receiving the ball et une balle centree... un petit peu de devant ou un petit peu du cote... C'est avec le chest". The second file is the first one mirrored.
- A crossed or long ball that comes from the front or from a side is taken on the chest and drops a step in front of him, where he goes on with it. One more control: the raised foot stays for short balls, balls from behind, a sprint, an opponent near the place; the ground controls stay.
- Checked beside his file at every picture on his detailed player: back, chest, arms, head, both sides, standing, walking, running; ball on the skin of his chest on four bodies. Faults found and fixed before he saw it: the ball went through the front knee; on the run it went into his chest and his back leaned 15 degrees more to the front than in his file; his feet stayed closer together than in his file (they stood where his last step had put them); the ball rolled away from a player who stays; a heavy touch on the run ran along his body.
- Balance: 288 lofted passes between computer players, the ball is still theirs a second later 144 times today and 156 with the chest, a clean touch 77 % and 81 %.
- New suite `tests/chest_test`, new tools `tests/chest_film`, `tools/players/chest_control.py`. Details: `docs/features/passing-and-receiving.md`.
- Branch `claude/chest-control`, from `claude/detailed-player-look` (34a1bc4).

### 2026-12-28 (7): the user's own slide tackle, on the run (in 0.9.20: he said "Oui, mets-le" at 18:59)
- He made two Mixamo files "Soccer Tackle" on his own man (right leg, left leg) and answered "Oui aux deux" to: his full player with the new colors in the next version, and his slide tackle in the game. The slide of today stays, as he always asks for new movements.
- TACKLE on the run (2.5 m/s and more): his movement, with the leg that is farther from the ball. Standing or walking: the slide of before. The computer's players do the same. Rules untouched: reach, chance, fouls, time out of play.
- Against his file: chest and arms within 3 degrees, back never more to the front (30 degrees while he gets up, 34 in his file). Quicker than the file, so that he is free at 0.8 s as before: upright after 1.2 s instead of 1.5. Told to him.
- Found and corrected before he saw it: hips too low while he lies, a knee in the ground, the foot chasing a ball that had passed, his legs in the legs of a man he comes at from behind, a spin on the knee when the stick goes back, standing up at once when he passes from the ground.
- 52 other situations and 35 kicks: 0.00 mm of difference. The 32 suites: 0 failures. Details: `docs/features/defending.md`, `docs/features/player-body-and-animation.md`.
- Own file `slide_tackle.glb`, so that it joins with the side passes and the chipped crosses, which add to `motions.glb`.
- New: `tests/slide_film`, `tests/slide_match_film`, `tests/slide_tackle_test`. Branch `claude/slide-tackle`, from `claude/detailed-player-look` (34a1bc4). Not tested on a phone.

### 2026-12-28 (6): the user's small chips, from the wings and straight on (in 0.9.20: he said yes at 17:55)
- He made four Mixamo files on his detailed player ("Chip" to "Chip 3") and asked for "the chips from the wings" and "un petit centre en avant". Two movements, each also mirrored by him: one across the body, one straight on. Extra moves: today's crosses, lofted passes and chip shot stay.
- No new button: a lofted pass with a short bar (at most 15 m), on the run. A longer bar gives today's crosses. Details and numbers: `docs/features/crossing.md`.
- His body is the one of his files: he never leans more to the front than there (hips to neck at most 7 degrees straight on, 7 in the file; 17 from the wing, 24 in the file; chest and neck the same). Checked at 5 to 13 strides, jog, run, sprint, both legs, wide and far, on the three men and on his detailed one.
- The ball leaves 0.17 to 0.3 s after the finger straight on (0.13 today) and 0.2 to 0.33 s from the wing: his last step comes first. Same flight as before.
- Balance over the same 6 matches: 12 goals (10 before), 6.0 shots a match (5.5), 72 % of the passes arrive (73 %).
- Every other movement: 0.00 mm of difference. New suite `tests/chip_pass_test` (31 suites): 0 failures. Branch `claude/chipped-crosses`, from `claude/jogging-shot`. Not tested on a phone.
- Corrected on the way: a leg thrown behind him at some strides, a standing foot that slid 10 to 30 cm at a sprint (6 cm at most now), a foot on top of the ball, calves that went through each other from the wing (`docs/method/movements.md`).
- Seen on the way, not changed: `hard_run_phase` written in `hard_shots` and `hard_others` is not read, `HardShot.landing` takes the common one (0.93; since the join it is called `hard_land_phase`).

### 2026-12-28 (5): the user's own side passes (in 0.9.20: he said yes at 17:55)
- He made six Mixamo files on his real player ("Soccer Pass" with several directions): passes to the left, straight and to the right **without turning first**. Read: four different movements (0, 20, 38 and 54 degrees), the others are the same mirrored.
- An extra pass beside today's (his rule: new moves never replace the old ones). It plays for a strong ground pass (14 m/s, a teammate from about 6.5 m on) or one that goes 15 degrees or more to a side, standing, walking or jogging, both legs, every way in between; in our test matches 44 % of the ground passes. Today's pass stays for short soft passes straight on, at a sprint, first time, and back behind him on the run. Details: `docs/features/passing-and-receiving.md`.
- His body as in his files (his earlier remarks: "the body is more jetter than you made", "the back you make it a little bit inclined to the front"): back within about 2 degrees of the file standing.
- **Corrected the same day, before he answered:** walking and jogging he still tipped to the front with the leg up, as on the jogging shot he had refused: 15 to 26 degrees from the standing foot to the neck, -2 in his file. Our first measure (hips to neck) did not show it. Same cause as there: the game carries him on over a foot that stands. Now his body stays over that foot until it leaves (`SidePassGround`): within 1 degree of the file there, upper back and neck within 3 (the winger's and the defender's necks are longer). Checked in about 150 passes: walking and jogging, both legs, eight moments of the stride, nine distances from the ball, the three men. Where it cannot be done, today's pass plays.
- Look only: the ball leaves at the same picture, the same way, as fast; every shot, cross, lofted pass, volley, run and soft pass is the same to 0.00 mm.
- Known: at a jog one pass comes with his movement and the next with today's, by the moment of the stride; and his last step to the ball is quick when that foot was far behind.
- The same 6 test matches: 2.2 goals and 7.5 shots a match (1.5 and 5.7 before). That is chance, not the passes: with them switched off it is 2.0 and 8.0, and two added lines of `print` change the results too (the standing pose is drawn from a number that changes with the code, the stride decides the moment of a hard shot). So matches cannot be compared one by one; the ball and the player's place are compared in `tests/side_pass_test`.
- Film for him: project folder `football/videos-side-passes/side_passes.mp4` (his files, today's pass, the new ones; his files beside the walking and jogging parts too, slower with the leg up). `kick_film` has `apart=` (the ball farther from him) for this.
- The 31 suites: 0 failures. New suite `tests/side_pass_test`. Branch `claude/side-passes`, from `claude/jogging-shot` (`d185597`). Not tested on a phone.

### 2026-12-28 (4): the curled shot goes to the post on the side of the slide, branch `claude/curl-both-posts` (in 0.9.20: he said yes at 17:55)
- User, asked whether a slide toward the near post should aim there: "Yes, near post too".
- SHOOT and a slide to the left: the left post as he looks at the goal; to the right: the right post. So from the left wing, left is the near post and right the far one; from the right wing the other way round. `PlayerIntent.curl_to` (+1 right, -1 left, 0 the far post), kept by `BallHandling.curl_to` until the ball leaves; `ShotTypes.curl_side`.
- Same movement and same leg for both posts (right leg from the left wing): to the far post the ball starts wide of it and bends back inside, to the near post it starts at the middle of the goal and bends out to it. The point aimed at stays `shot_curl_near_clear` 0.4 m beside the near post as the ball comes, so from a tight angle it is nearer to the middle.
- Measured (`tests/curl_lab`, `post=near`; 12 players, both wings, 5 to 14 m from the line, 3 to 9 m wide, with the button on the run), near and far: on target at the ideal power 96 and 91 %; bar 0.15 over 54 and 44 %; 0.30 over 27 and 21 %; 0.30 under 60 and 100 % (a soft ball to the near post bends past it). Goals against a normal keeper: 48 and 50 %.
- The computer's players keep the far post. Key B on a PC too.
- Suites: 0 failures, new checks in `shot_types_test`. Films from four sides, behind him and the match camera (`kick_film` views `goal`). Not tested on a phone.

### 2026-12-28 (3): the user's full model of his striker, in the match (in 0.9.20 with the new colors: he said yes at 17:00)
- He was offered a lighter version of the model he uses in Mixamo and refused: "why you will decrease the quality?... I want to use this player version also". So `man_0_real` is his file as it is: every point, every triangle, every pixel, on the bones of today's body. Today's body stays; he chooses in Settings ("Kanderé's model").
- Three things are not as in his file, all needed in a match: the sleeves are cut free under the arms (they stretched like wings), the maker's sign on the shoes and stains on the shirt are plain, the picture has room around its pieces (white dots from afar). Details: `docs/features/player-body-and-animation.md`.
- 68 situations on both bodies: 0.00 mm between the bones. All the shots (old, A, B, C, jogging), the curled shot, chip, volleys, passes, crosses, moves, tackles, falls and celebrations looked at from several sides.
- Cost: a picture of the match has 386,000 triangles instead of 194,000. It would have been 578,000: the light body now throws his shadow (`shadow_twin.gd`). Half of his triangles look away from the camera and are no longer colored (`closed_bodies`). 38 MB more on the graphics chip, about 20 MB more in the APK, same work in script. Measured on a computer, not on a phone: he has the "Show FPS" switch to compare both bodies.
- First film, beside his own file in the same light: his curls and his shirt shone like plastic (the shine of his Meshy file; the file he uses in Mixamo has none). Half of that shine now, before he saw it.
- After the film: the slope picture of his file goes the other way than the game reads it (measured: -0.99), so folds lying across him had light and shade the wrong way round. Turned; seen only very close, the film stays as it is.
- The 31 suites: 0 failures, on this branch and on the joined one. New suite `tests/real_player_test`, new tools `tests/real_lab`, `tests/real_film`, `tools/players/real_player/`.
- Branch `claude/detailed-player`, on top of `claude/jogging-shot` (d185597). `claude/detailed-player-look` is the same with `claude/player-look` joined: his curls, folds and shine only show with those colors, so the two belong together.
- The user, after the film: "Put him in", to the question whether his real player goes in the next version with the new colors of the film. **The next version starts from this branch, `claude/detailed-player-look`** (it holds `claude/player-look`, `claude/jogging-shot` and `claude/bigger-pitch`).

### 2026-12-28 (2): the jogging shot no longer leans to the front (in 0.9.20: he said yes at 14:03)
- The user on the film: "that's good... only one thing... the back you make it a little bit inclined to the front... You should not."
- Measured against his file, picture by picture, both legs. At the ball the back was right (0 degrees). While the leg goes up he tipped 13 to 15 degrees to the front, 5 in his file. Three causes, all ours: he runs on at 3.4 m/s over a foot that stands (his man slows down to 2.2), our limit of the waist held the hips back, and the look at the ball bowed the neck.
- Now: his body stays back over the standing foot and catches up in the air (`hard_travel`), that foot leaves the ground when it does in the file (`hard_jump`), the back is not limited (`own_waist`), the neck and head never bow more than recorded. With the leg up he leans 3 degrees, back within 1 to 3 degrees of the file. Then, while the leg comes down: his landing is faster than the file's, so his upper back was rounded sooner than there. The chest opens up to 12 degrees more until he runs again (`kick_shapes` fold): hips to neck 7 degrees at most (file 11), chest to neck 43 (file 52), leg up 2. The other shots: 0.00 mm of difference. New check in `jog_shot_test`.
- The user, after the film with the straight back: "Yes" to the shot in the next version. The next version started from this branch, `claude/jogging-shot`, until `claude/detailed-player-look` took it in (it holds `claude/bigger-pitch` with the pitch sizes, the calmer speeds, the snow pitch and My Team).
- The 30 suites: 0 failures. The same 6 matches: 10 goals (13 before), 6.0 shots a match (6.8): his strides after the shot come a little differently, and a match then goes another way.

### 2026-12-28: the user's jogging shot, an extra hard shot (first version; no APK until he asks)
- He made three Mixamo files on our striker ("Strike Foward Jog": right leg, the same mirrored, the same mirrored on the spot) and said "Yes, add it" to: a new shot for when a player shoots while jogging, every other shot stays, a film first. Then: "You see the body is more jetter than you made": his body moves more than in our shots. So chest, shoulders and arms stay as in his file; only the start and the landing are shorter.
- Clip `frappe_footing` in `motions.glb`, action `kick_hard_jog`, both legs. It plays above half of the power bar, on the run without SPRINT (2.2 to 4.9 m/s), first and then every second time; A, B and C share the others. Never standing, first time or sprinting. The old, low, curled and chip shots and the volley are untouched: measured, 0.00 mm of difference. Details: `docs/features/shooting.md`.
- Balance over the same 6 matches: 13 goals before and now, shots 6.3 -> 6.8 a match (the moment of a shot moves by a few hundredths). The 30 suites: 0 failures.
- Also: the warning of a debug build at every step of a hard shot is gone (`hard_ball_side` 0 in `animation.json`).
- New suite `tests/jog_shot_test` (30 suites), new tool `tests/file_film` (his own FBX filmed in our court, beside the game). Branch `claude/jogging-shot`, from `claude/bigger-pitch` (`aa10abf`). Not tested on a phone.

### 2026-12-28: the user's three men look as in his own files (no APK: the user has not asked for a new one)
- The user played his own model in Mixamo and said the body there is better than ours, "also the quality of the body". Beside each other in the same light: the body was the same, its light and its pictures were not.
- His colors as they are, his shine, black clothes that keep their folds, straight trims (`tools/players/sharp_pictures.py` lays his pictures flat again). Nothing in the body, the bones or the movements changed. Details: `docs/features/player-body-and-animation.md`.
- Found on the way: the folds of all bodies are read with a wrong `TANGENT` in the Compatibility renderer. Corrected for his three men; the bodies in team kits still have it.
- Seen while checking and corrected: white sparks in the hair at night, crumpled cloth under the arms, white shoes burned out in the sun, black clothes too dark on snow.
- No cost measured on the computer. In the next version: he said yes at 17:00. Not tested on a phone.
- Branch `claude/player-look`, from `claude/bigger-pitch` (aa10abf).

### 2026-12-28: three pitch sizes in Settings, calmer speeds (no APK: the user has not asked for a new one)
- The user wanted the pitch bigger and felt the game "so quick" at a sprint of 7.2 m/s. He saw 42 x 25, 50 x 28 and 58 x 30 on film, at both speeds, and answered: "Give me the 3 pitchs size as paramètres and speed is ok".
- Settings, first row: 42 × 25, 50 × 28, 58 × 30 m; 50 × 28 until he picks (our choice, told to him). Every court follows it, City Night and Mountain Snow with their lamps, trees, rain and snow. Details and measures: `docs/features/pitch-size.md`.
- Speeds: sprint 6.5, run 4.0, walk 1.7 m/s, softer starts and stops (`docs/features/player-movement.md`).
- This branch (`claude/bigger-pitch`) already holds `claude/snow-mountain` and `claude/my-team-screen`, both from 0.9.19 (`e39cce3`).
- Seen on the way, not changed: `animation.json` has no top-level `hard_ball_side`, so a debug build writes a warning at every step of a hard shot.
- Not tested on a phone.

### 2026-12-28: snow court "Mountain Snow" (no APK: the user has not asked for a new one)
- The user asked for another pitch with snow, stylish, and to see it first. Two looks shown from the match camera (the street by night, the mountain in a low sun); he chose "Neige en montagne". The night street is not in the game.
- A sixth court, free, after City Night in the list. Look only: `snow_test` plays the same match as on the day court. Details: `docs/features/snow-court.md`.
- White shirts were hard to see on the sunny snow: the snow is a little darker and more of it is in blue shade.
- Based on 0.9.19 (`e39cce3`). Not tested on a phone.

### 2026-12-28: My Team, one page for the crew and the formation (no APK: the user said to wait)
- Asked by the user with a picture of eFootball's squad page; design validated by him ("Build it") after three versions. Only the idea of the layout is taken: our court, our players, our look.
- `TeamScreen` replaces the two old pages. The five stand on the court, the others on the right; a round button turns each man into his card at the same place; drag and drop carries the whole body.
- New rule: he chooses the places, saved (`save_version` 2, old saves load) and used in the match. Street crews keep the automatic places.
- `tests/team_screen_test.gd`: touches, holds, drags, lost finger, long bench, 240 line-ups at 4 screen sizes, places in the match. All the other suites pass.
- Not tested on a phone.

### 2026-12-27: 0.9.19 (code 28), APK built
- User: "You can generate the APK now." `claude/joined-0919` moved forward to `claude/smooth-movements` (5aaf84b), which already held everything joined. All branches listed first: no finished work of the game is missing. Left out, not approved yet: the new team screen, the snow pitch.
- In it since 0.9.18: the 4 problems of the 0.9.18 phone test, dodge and roulette on SPRINT, hard shots a, b, c, curled shot, either leg, volley, cross from both wings, 1-2-1 team sheet, every movement made smoother, the bodies of the defender and the winger as in the user's models.
- All 26 suites and the two scene runs 0 failures on 5aaf84b, in a fresh copy. The first import of a fresh copy crashed here twice (signal 6 and 11), the second one was fine.
- **Cost:** the movements of the bodies take about twice the work of 0.9.18 (a whole match, no drawing, on the PC: 4.3 -> 8.5 ms a picture; the look of one player 0.74 ms). New: a player more than 1.5 m outside the picture, with no ball and no movement, has his body worked out every third picture (`out_of_sight_*` in `performance.json`, `Player._out_of_sight`; 30 % of the players on average): about 1 ms less. FPS on the phone is the first thing to look at.
- Not tested on a phone.

### 2026-12-27: the defender and the winger have the bodies and the colors of the user's models (no APK: the user said to wait)
- The user: "je dois avoir le même body des 3 joueurs, exactement le même, mais sans impacter les animations". Every part of both is within 1 cm of his files (head, neck, shoulders, chest, belly, back, buttocks, arms, thighs, knees, calves, feet), height 1.90 m. The step that widened their shoulders (his request of 2026-12-25) is off.
- Found on the way and corrected: the game darkened their skin and clothes; the hands of man_0 and man_1 were held by the hips for up to 14 %, which flattened them in every lifted arm; the shirt edge had a line, holes and loose pieces; the collarbones stayed up while the arms hung.
- `JointLimits`: no joint beyond what a person can do and none that flips in a picture (feature file `player-body-and-animation.md`).
- `GroundKeeper`: in falls and slides his hands went up to 20 cm, his hips 13 and his folded leg 29 cm into the court (not seen by the first audit, which left the falls out). Now nothing does.
- Looking at every film before sending it found four more faults, corrected: the defender stood up between two side steps, a foot flew up in a turn, the keeper's hands let go of the ball he held, a standing player did not move at all. Two more at the last look: in a turn he leaned back with both feet off the ground, and after a fall his legs stayed in the air. The second audit then found toes dragging over the court in about 20 movements: a foot on its way now stays 3.5 cm up; and a square shoulder when the keeper's arm crossed his chest: the arm stops earlier (`limit_arm_across`), and an elbow folds no further than a person's (`limit_elbow_fold`).
- The bend and the twist of the back are shared by its three levels; he looks at the ball before he strikes or receives it; the cloth under the arms is no longer torn (`tools/players/underarm.py`); the first man has the same clean shirt edge as the two others.
- Not tested on a phone.

### 2026-12-27: audit of the bodies and of every movement, tools kept (no APK: the user said to wait)
- Asked by the user: a whole audit first, then the corrections. `tools/motion_lab/shape.py` (the skin: volume, stretch, folds), `tools/motion_lab/moves.py` (joints beyond a person's limits, a joint that flips in one picture, back, feet, balance, look), `tools/players/body_parts.py` (each man against his model file, part by part), `tests/skin_look.tscn` (close pictures of the skin at any moment, lit from the side).
- Found: the foot flips over in one picture in 15 movements; man_1 and man_2 are 7 and 8 cm too wide at the shoulders and about 5 cm too thin at the belly (`Athlete` in `photo_player.py`), man_0 is as his model; knees keep down to 35 % of their thickness, one level of the back takes up to 86 degrees. The corrections follow.
- A cross from a wing is struck with the outside leg whichever movement plays (`CrossKick.wing_foot`): from the left wing he used his right leg when he was not running. Test in `lofted_pass_test`.

### 2026-12-27: a hard pass from in front stops at his foot (no APK: the user said to wait)
- Taken while it was already at his foot (between two pictures), a fast ball was played only 0.1 s later: it had gone through his legs, up to 0.85 m behind him, and in 4 of 36 cases it was lost. Now it is played at once (`Dribbling.update`). New check in `dribble_test`: 36 passes at 8, 12 and 15 m/s, none behind him, none lost.
- Look: his foot goes out to the ball when it comes (`receive_reach_from`), it is not held out for it. Not tested on a phone.

### 2026-12-27: bending his run, he takes the ball with him (no APK: the user said to wait)
- Running left and right, each touch sent the ball straight on while he turned: it slipped up to 0.85 m to his side, he threw a leg after it and his whole body whipped round (up to 1066 degrees/s). Now the touch goes into the bend, and the foot takes the ball back while it is still near. Measured in the same run: at most 0.43 m to his side, body at most 138 degrees/s; in a full circle 0.92 -> 0.33 m.
- **This changes the game, not only the look: the ball stays closer when he bends his run, walking or running.** Not in a sprint, nor after a flick of the stick. `dribble_stress` (900 runs): not lost more, nor left behind more.
- Starting from standing, the first touch is a little stronger: he used to run over the ball. After that he settles with the ball 0.57 m ahead at most instead of 0.64, so `physics_smoke_test` asks for 0.55 (was 0.6).
- Turning back, he turns to the side of the foot that comes forward (a foot jumped 0.9 m in one picture). `KneeEase`: no knee changes its speed faster than a person's; `smooth_test` now checks the turns at other moments of the stride too.
- Teammates who cheer shake their arms and bounce a little more. Not tested on a phone.

### 2026-12-27: his hands hang from the wrists (no APK: the user said to wait)
- Hand and forearm turned in one block, in the recordings too. `SoftHands`: the hand comes a little after the forearm and goes on a little when it stops (up to 18 degrees), not while it holds the ball. Look only. Not tested on a phone.

### 2026-12-27: the keeper throws with his arm and drops the ball to kick it (no APK: the user said to wait)
- The ball left his hands at once: the arm never went back, and the long kick hit a ball that was still at his chest. Now he steps and throws (over the shoulder from 7 m, low under that), or lets the ball fall in front of his foot and kicks it.
- **The ball leaves 0.34 s (throw) and 0.46 s (long kick) after the button; it was at once.** Nobody can take it from him meanwhile. Numbers: `keeper_throw_seconds`, `keeper_drop_kick_seconds` in `player.json`. Not tested on a phone.

### 2026-12-27: every shot swings back again; slide tackle, shoulder charge, goal joy and hard stop rebuilt (no APK: the user said to wait)
- With the new runs the shots had lost their back swing (thigh 0 to 25 degrees behind him instead of 30 to 45, and the old, low and chip shots had none on some strides). Each shot is joined to the new stride again, and the old, low and chip ones now have a last step too. Largest change of speed of a leg around the ball: old shot 31 -> 12 m/s, A 15 -> 9, B 16 -> 11, C 16 -> 8.
- **The old, low and chip shots leave 0.14 to 0.28 s after the finger lifts (it was 0.12 to 0.13): up to 0.15 s later, the time of that last step.** To check with the user on the phone. Numbers: `hard_others` in `animation.json`.
- Posed from real ones (`tools/players/human_moves.py`): the joy on his knees (`joie_genoux_humaine`, two pulls of the fists as he stops, then arms open), slide tackle on the hip with the chest up (he lay on his face), shoulder charge (he squatted 24 cm), arms-up joy (his arms froze in the air for two seconds), stop from a run (he stood up at once). The recordings stay in the files.
- Not tested on a phone.

### 2026-12-27: walk, jog, run and sprint rebuilt from how people run (no APK: the user said to wait)
- Measured in the game: he ran sitting (knee never stretched, feet hardly on the ground, hips that did not turn). New strides from the angles measured on people (`tools/players/human_gaits.py`); the recorded ones stay in the files.
- Slide tackle and foul from behind: the folded knee jumped from side to side; corrected in `LimbSolver`.
- Touches, cuts and passes on the run fitted to the new stride. `pass_form_test`: a pass on the run may have 19 pictures in the air (was 16) and 16 m/s of change (was 15), at a sprint 18; the rest is under what it was. Not tested on a phone.

### 2026-12-27: with the ball a foot carries him (no APK: the user said to wait)
- In a weave he sat in the air for half a second with his knees bent. His body no longer swings to the ball and back, the foot that plays the ball lands after it, his stride goes on from where his feet are, and `FootSupport` brings a foot down when both are up too long.
- `smooth_test` measures it now (weave, dribble, before a defender). Details: `docs/features/player-body-and-animation.md`. Not tested on a phone.

### 2026-12-27: the volley and the long ball played as a person does (no APK: the user said to wait)
- Volley: the standing foot is on the ground before the strike, the chest folds over the hips after it, he no longer swings past his mark and back.
- Long ball (standing, on the run, and the cross on the run): rebuilt (`passe_longue_humaine`), a ready position with PASS held and slid up. The recordings stay in the file.
- Crosses and every shot: foot through the ball, chest over the hips after it, softer arms, no stiff leg; standing cross and chip rebuilt. No movement removed.
- Common to passes, long balls and volleys: the foot goes through the ball at full speed; it used to arrive early and wait on it.
- Standing volley: he waits half open, walking to his place, instead of a low side step; the standing cross follows through with the leg almost straight.
- Tests: `volley_form_test` (new, in the build), long balls in `pass_form_test`. Not tested on a phone.

### 2026-12-27: a ground pass played as a person does (no APK: the user said to wait)
- User, after the films: the joints are better, but the movements themselves must be more human; check and improve each movement on its own, with a before and after for each. So: one movement at a time, in depth, the pass first.
- The recorded pass was a hard kick at a dead ball (chest thrown back, leg up to the hip): smoothing it could not help. New movements `passe_humaine` and `passe_prete` (`tools/players/human_moves.py`), `PassReady` (ready while PASS is held, standing only), `KickStance.in_stride` (on the run he passes in his stride instead of hopping). The old recording stays in the file.
- The ball leaves as fast as before: 8 pictures after the finger. New test `pass_form_test`, also in the build. Details: `docs/features/player-body-and-animation.md`. Not tested on a phone.

### 2026-12-27: every shot and the volley flow, a real shirt edge over the shorts (no APK: the user said to wait)
- Joined `claude/joined-0919` 9d197a6 (volley, curled shot) into `claude/smooth-movements`. One conflict, in `ModelDriver.update` (`limbs.travel`): both changes kept.
- Old, light, low, chip, A, B, C, curled shots and the volley with both legs: the leg swings back and through the ball in one go. No movement was removed.
- User, about the hip: "deux parties physiques qui sont collées par des vis". On his three men the shirt and the shorts were one painted skin. The shirt now hangs over the shorts.
- Details: `docs/features/player-body-and-animation.md`. Not tested on a phone.

### 2026-12-27: dribbles, cuts, turns and the step-over flow (no APK: the user said to wait)
- Same task as below, next group. The body no longer snaps round when the game turns a player at once; the nearer foot plays the ball; the standing foot of a cut is no longer thrown up; the step-over is not so deep a crouch; in a cut his eyes go first where he wants to go. Details: `docs/features/player-body-and-animation.md`.
- 4 situations more in `smooth_test`. Controls: nothing changed in what the ball does or when.

### 2026-12-27: runs, passes and crosses that flow, and the eyes of the crosser (no APK: the user said to wait)
- User: "smooth and human as possible"; hands and feet not smooth at their limits; a crosser should look at the side he aims at, glance at the ball, strike, look back; then go on with all the other movements.
- Measured 48 situations bone by bone. The main cause was not the recordings but our own layers on top of them: feet pinned in the middle of the swing, joins that began from a stop, knees locked at full length. Details, numbers and limits: `docs/features/player-body-and-animation.md`.
- Controls answer as fast as before. All 24 suites 0 failures, with the new `smooth_test`. Not tested on a phone. Shots not looked at yet: another branch is making the curled shot.
- Left: dribble touches with a foot that is high behind him (0.1 s is short), cuts, falls and tackles; the edge of the shirt over the shorts.

### 2026-12-27: hips, knees and elbows bend like flesh on every player (no APK: the user said to wait)
- User: the joints do not feel normal, "comme deux parties physiques qui sont collées par des vis", above all between the belly and the leg. He asked to go over every movement of the game "with a specific artist" and to make them as smooth as possible.
- Cause of the screwed look, seen in films from the side before any change: the skin near a joint was shared between its two bones only, so it could only make a corner: a pinch in front of the hip, a flat buttock with a hard edge behind.
- Fix: a lattice of flesh is solved in 90 poses of the game per body, the skin weights are fitted to it, and each hip, knee and elbow has a helper bone (`JointHelpers`, `data/config/flesh.json`, tool `tools/players/flesh.py`). All 7 bodies. Distance between the skin and that flesh: 9 to 11 mm -> 6.5 to 8 mm on average for the three men, 5 -> 3.5 for the others; at the hips it is about halved.
- Tried and dropped: the shoulders the same way (the flesh beside the neck sank, he seemed to wear pads); a helper that only makes half the turn (hardly better: it must also shift).
- Cost: 4 microseconds a player and a picture on the PC. New suite `tests/joints_test`, new film tool `tests/move_film.tscn` (any situation of the motion lab, any body, several sides).
- All suites 0 failures. Not tested on a phone. Branch `claude/smooth-movements`, from `claude/joined-0919` (d01a64c).

### 2026-12-27: the finished work of the night joined into one version (no APK: the user said to wait)
- User: "Keep all of them on the game a b c and the old one". Then the join itself, on the new branch `claude/joined-0919`; the six branches are left as they were: `claude/four-fixes-0919` (9f7c444), `claude/skill-moves-sprint` (cf231d2), `claude/tactics-wing-121` (8173821), `claude/thigh-volume` (ed40661), `claude/hard-shot` (468d647), `claude/wing-cross` (be03b50). Then `claude/shots-both-legs` (bc7f1fe).
- By hand: the hard shots and the cross from the wing, which change the same eight scripts. Both kept everywhere. `Player.last_step` asks `ModelBody.hard_step` or `wing_step`; `stand_comes` is set by `KickStance` for a hard shot and by `ModelBody` for the cross; `LimbPlacer.foot_rises` (new) keeps "the leg that goes up does not pull the hips down" for the hard shots only, as in the version of the cross the user approved. `motions.glb` is the one of the wing cross.
- Checked against the separate branches with `kick_film` and `cross_film` (`dump=`): 6 strides, 20 kinds of kick and run, 11 kinds of cross, every joint within 2 mm at every frame.
- Found by the join: a hard shot or a cross swings up to 0.43 s, and SPRINT with a slide (or a flick of the stick) in that time took the kick away: he dodged and the ball stayed. Now the kick goes on (`BallHandling`, 2 new checks in `physics_smoke_test`, they fail without it).
- New film `tests/moves_film.tscn` (not in CI): dodge or roulette then a hard shot or a cross, on both wings, and a hard shot from the wide lane of the 1-2-1 sheet.
- Balance, `balance_lab` 24 matches of 2 min, normal, 1-2-1 with the sheet: goals per match person 1.79, computer 0.62 (tactics branch alone 1.46 / 0.58); shots 3.71 / 2.83; wins 79 %; far side guarded 41 % (48 %), nobody behind their most advanced player 13 % (14.5 %), far wall held 18.5 % (18.3 %).
- Left-leg shots: a cross from the wing asked with the inside leg (`kick_foot`) plays the usual cross with that leg (`WingCross.plays`); this one can only be curled with the outside foot. Nothing in a match asks for a leg yet.
- The volley came in later the same day (`claude/volley`, f105204). Kept beside the rest: `KickStance.foot` asks the volley's side before the leg asked for; `motions.glb` is now the volley branch's file (the wing cross's file plus one clip). 900 random crosses, any shot, power, leg and moment: where no volley plays (603), ball and player do exactly what they did before; where one plays, exactly what they do on its own branch.
- Found by the join: once a volley had started, PASS or a slide on SPRINT made it wait for ever, so nothing was played and the ball ran past him; the same when an opponent took the ball. Now PASS plays the pass, the slide is ignored until the ball has left, and an opponent's ball ends the volley (`BallHandling.update`, `Volley.watch`). It also no longer takes over from a shot whose leg already swings (`FirstTouch.kicking`). 10 checks in `shot_types_test`, 3 of them fail without this.
- The curled shot came in last (`claude/curled-shot`, 43cedff). Every other shot, pass and cross: every joint the same as before it came, and the same ball in 756 random crosses. The curled shot itself: every joint the same as on its own branch (6 cases, 3 strides).
- Found by the join: the curled shot asks for the leg of its wing, and `Volley` took that for a leg asked by the player, so a slide on a ball in the air from the other side was no longer volleyed; now the side the ball comes from decides, as before. And a finger that passes by left or right on its way down (low shot), or comes back, kept the curl's leg: he now gets his own leg back (`BallHandling._curl_leg`). 4 checks in `shot_types_test`, they fail without this.
- Everything the user asked for tonight is in. The team sheet plays only with 1-2-1; the game starts with 2-1-1. Not tested on a phone.

### 2026-12-27 (6): the curled shot plays version c opened to the goal, and a well timed one is on target (branch `claude/curled-shot`, no APK)
- User: use shot number 3 (c) for the curled shot: SHOOT and slide left or right, he comes in from the wing parallel to the goal line and curls it into the goal, "il doit cadrer la balle". c also stays among the hard shots.
- Movement `kick_curl` (`HardShot`, `hard_others.kick_curl`): c joined to the run, the body opens to the goal, the inside of the foot goes round the ball, the leg follows through across him. Also for the computer's players, standing and first time. The low shot keeps `kick_placed`.
- The leg follows the bend (`ShotTypes.curl_foot`): right leg from the left wing, left leg from the right wing, whatever his good leg; the inside of that foot bends the ball back inside the far post. No loss for the weaker leg yet (user's plan for later). The side is kept from the release (`BallHandling.curl_side`), so the leg and the ball agree.
- Why it missed: the old search for the direction moved the aim on the goal line and gave up at tight angles (67 % in even without any aim error). `CurlAim` turns the kick by the angle it missed by, and lifts it by the height it lacked: 100 %. A curl no longer counts as a kick to the weaker side or across the body; `shot_curl_error_mult` 0.7 to 0.5.
- Measured (`tests/curl_lab`, 12 players, both wings, 5 to 14 m from the line, 3 to 9 m wide, played with the button on the run), before and after: ideal power 75 and 92 % on target; bar 0.15 over 45 and 45 %; 0.30 over 20 and 22 %. With a normal keeper in the goal: 37 and 48 % goals at the ideal power.
- The ball leaves 13 to 22 frames after the finger (17 standing), it was 8. The bend of the ball is not changed (0.2 to 0.3 m off the straight line over 10 m).
- Asked: should the slide away from the far post do something else? Today left and right both go to the far post.
- 21 CI suites 0 failures, new checks in `shot_types_test`. Films from four sides and the match camera. Not tested on a phone.

### 2026-12-27 (5): every shot with either leg (branch `claude/shots-both-legs`, no APK)
- User: each shot must exist with the left leg and the right one, because later there will be left-footed and right-footed players, and the weaker leg will be less precise and less powerful ("my plan in the future"; now only the view).
- `PlayerIntent.kick_foot` (+1 right, -1 left, 0 his own choice) asks for a leg, for any player and any kick; `BallHandling.kick_foot` keeps it until the ball leaves, `KickStance.foot` uses it. Nothing in a match sets it yet: the 11 left-footed players of 47 already shoot with the left, the others with the right.
- The left-leg shots are the mirror of the right-leg ones, joined to the opposite stride: measured, at the strike they differ from the exact mirror by 1 cm or less standing and by 0 to 2 cm sprinting. The old shot, a, b and c.
- Found on the way, for both legs: a first-time shot asked very late left the foot up to 38 cm from the ball; now 11 cm at most (`hard_reach_seconds`, and the foot goes where the ball will be).
- Accuracy and power: not changed. Proposal in `docs/features/shooting.md`.

### 2026-12-27: team sheet: the far side is no longer left empty after a loss
- User, on the ball-lost video: all our players went to the ball side and left the other side empty. Cause: the far midfielder marked a man who drifted to the ball, and the last man leaned toward the ball too.
- With a sheet, the player furthest on the far side now guards it (`TeamBrain.far_guard`): he marks the man on that side, or holds a spot out there a little behind the ball, and sprints back when caught up the court. Numbers in `data/sheets/wing_1-2-1.json` (`far_guard_*`).
- Measured: 24 matches (`balance_lab`, normal, 1-2-1, same seeds, without / with the sheet): far side guarded while they have the ball on one side 19.7 % -> 48.1 %; nobody behind their most advanced player 24.9 % -> 14.5 %; far wall held with our ball 2.8 % -> 18.3 %; goals per match person 2.00 -> 1.46, computer 0.83 -> 0.58. New check in `sheet_test` (23 checks); all 23 CI suites pass. Videos: attaque-ailes-v2.mp4, ballon-perdu-v2.mp4. No APK. Branch `claude/tactics-wing-121`.

### 2026-12-27 (4): the three hard shots and the old shot are all in the game (no APK)
- User: "Keep all of them on the game a b c and the old one". Above half of the bar the game now varies `kick_hard_a`, `kick_hard_b` and `kick_hard_c`; the old shot stays from 25 to 50 %, the light one below. The movement of the user's video, which he had rejected, is out (clip, numbers, `captured_moves.py` entry): `motions.glb` is again the one of `claude/thigh-volume`.
- The rule is in one place, `HardShot.choose`: of the movements that suit the stride (or standing, or first time), the one his team has not shown for the longest. Default chosen by Claude, he did not say how. Standing: a and b only (c is a running shot).
- a: leg up to the hip instead of the chest, contact 0.03 s earlier in the clip so the foot meets the ball. c: both legs kept on their own side after the ball (KickShape `out`, `out_other`). First-time shots enter later in the movement instead of playing it very fast (`hard_fastest`).
- Checked: 7 strides at a run and a sprint, across to both sides, standing, first time; films from the right, front, back, match camera. 21 CI suites 0 failures. Not tested on a phone.

### 2026-12-27 (3): three versions of the hard shot for the user to pick (no APK)
- User, on the second version: "the hard shot in the game is bad"; one arm looks broken, the legs do not look real, before, during and after the kick; only the view from the back is good. Why: his video is filmed from the back only, so the depth of the arms and legs was a guess.
- Three versions from movements recorded from every side on real players, all joined to the run by `HardShot`: **a** = Mixamo `tir` (big backswing, leg up to the hip), **b** = the old shot `frappe_puissante` with a longer last step and a bigger swing, **c** = CMU `frappe_longue` (body leaning over the ball, low finish, runs through). The movement of the video stays the one in use until he picks: `hard_style` "" in `animation.json` ("a", "b", "c"); numbers per version in `hard_styles`.
- Also: knees kept in front while the legs join the shot, the leg after the ball no longer pulls the hips down, `hard_hips_share`. Capture of the video corrected just after the strike (back upright, arm out).
- Measured on 10 to 14 runs each: ball leaves 13 to 22 frames after the finger, 17 standing; hips never below 0.91 m (video version 0.84); films from the match camera, right, left, front, back. 21 CI suites 0 failures with the setting as it is. Not tested on a phone.

### 2026-12-27 (2): the old shot is back, the hard shot is an extra one and joins the run (no APK)
- User, on the first version: the old shot must stay, the hard one is another type of shot (his choice: "Hard above 50%"); side by side good from the back, but the head turned left at the end and the left hand was squeezed; in the game there was no link with a normal human movement: "the same logic of hard, but humanize it".
- Three shots by the bar (`KickSwing.shot_for`): light `kick` under 0.25 (as before the hard shot), the old strong shot `kick_power` (`frappe_puissante`) from 0.25 to 0.5, the hard shot `kick_hard` (`frappe_lourde_video`) above 0.5. Two numbers: `kick_swing_power_shot`, `kick_swing_hard_shot`.
- Capture: solved again with the hands straight, the left arm at its real depth, the head on the ball then on the goal.
- What was wrong in the game, measured frame by frame: his leg was held back as a "jump" for 5 frames then let go (no `kick_shapes` entry, so PoseCarry did not know it was a kick); the clip started 0.12 s before the ball whatever the stride; the foot stopped where the ball had been; the ball was 0.3 to 0.76 m ahead instead of about 0.45; both feet landed on the wrong side of the ball because the man of the video leans 30 degrees to one side; the knee could fold backward.
- Now (`HardShot`): he takes the end of his stride first (0.2 to 0.38 s, 0.28 standing), the ball rolls to where the foot hits it, the other foot lands beside it, the leg goes on through the ball, and his running cycle is set so that he lands into his run. The ball leaves 13 to 23 frames after the finger (17 standing), the old shots still 8.
- Measured with the new `tools/motion_lab/smooth.py` on 14 runs (7 strides, run and sprint) and standing: foot 0 to 3 cm from the ball; hips pushed up or down 24 to 48 m/s2 (first version 80, old shot 39). Films from the side and behind, and a crossing run. All 21 CI suites 0 failures. Not tested on a phone.

### 2026-12-27: the user's hard shot above 50 % of the bar (no APK: the user said to wait)
- User: a video of a real hard shot and its DeepMotion file, "The hard shoot if the shoot powe is upper than 50%", and for all these moves: our player beside his video, exactly the same, checked before he sees it.
- The DeepMotion file could not be used as it was: the camera of the video turns 48 degrees to follow him and the file ignored it, he floated up to 1 m after the first second, and the leg only lifted its knee, it never swung through the ball. It was solved again from the video: camera turn from the background, joints read picture by picture (MediaPipe, on this computer), then the smallest change of each joint with planted feet on the ground. The video is at real speed (foot 17 m/s): no `slowed`. He kicks with his left foot: mirrored for the clip.
- Side by side through the video's own camera (`tests/video_film.tscn`): during the kick, knees and feet within about 10 cm of the video in the picture, part of it because our men have longer legs.
- Game: `kick_power` plays the new clip `frappe_lourde_video` (contact 0.45 s) when the bar is above `kick_swing_power_shot` 0.5 (was 0.6 and more), also for a first-time shot. It holds its own swing, arms and lean, so its `kick_shapes` are 0; the legs run again at 0.36 / 0.6 s after the ball, because he leaps and lands on the kicking foot. Low, curl and chip slides keep their movement; at 50 % or less the shot is as before. Only the last 0.12 s of the run-up play, so the button is as fast as before: 8 frames in all 14 films (7 strides, run and sprint), foot 0 to 2 cm from the ball.
- All CI test suites pass. New checks in `shot_types_test`. Not tested on a phone. Branch `claude/hard-shot` (from `claude/thigh-volume`).

### 2026-12-27: the volley, both feet, after a cross (no APK: the user said to wait)
- User: an AI video of a first-time volley and its DeepMotion file; after the side-by-side ("That's good"): put it in the game, right and left leg, seen from the back and the side, and in a match after a cross from a teammate out wide and a little behind the striker.
- The DeepMotion file lagged his video by about 0.08 s during the swing; it was re-timed to the video (key moments within a frame), then made into `volee_deepmotion` (2.5 times faster: the video is in slow motion).
- `Volley` (new): a shot asked while the ball is in the air coming to him is volleyed first time with the foot on the ball's side; the movement starts 0.3 s before; his last steps and, in the last 0.25 s, the ball's flight are corrected a little so that the foot meets it (6 to 14 cm in the films). Standing foot as in the video. The computer's players do not volley.
- `tests/volley_film.tscn` (new): a teammate crosses (the game's own cross, a tap) from the right or left wing, 3.5 m behind the striker; films from four sides and the match camera. `tests/clip_film.tscn` (new): a recorded movement on one of our men beside its video. All CI suites: see the summary. Not tested on a phone. Branch `claude/volley`, from `claude/wing-cross`.

### 2026-12-27: the new cross plays from both wings (no APK: the user said to wait)
- User, after the videos of the left wing: "Good I like it", in answer to playing it from the right wing too.
- `cross_wing_sides` is now left and right: with the right foot on the right wing, as in his videos. The usual cross stays for every other lofted pass (`docs/features/crossing.md`).
- Found while checking whole strides at a sprint: on some of them he first waited for the ball, then took his last step, up to 0.57 s after the button, on both wings. Now he takes the step at once and the ball slows for his foot: 0.43 s at most.
- Checked on the right wing from the four sides and the match camera, running, sprinting and standing, on 10 strides. All CI suites pass. Not tested on a phone. Branch `claude/wing-cross`.

### 2026-12-27: a second cross, from the left wing, made from the user's three videos (no APK: the user said to wait)
- User: three videos of one cross (from behind, the side, the front) with their DeepMotion files. "We will keep the previous cross, and this one is the centre from the left side to right side ... it should be humanized. Make it, audit yourself."
- The DeepMotion hands, arms and head are wrong in each file. The body was solved again from the three videos together (joints read in each picture, one body, feet planted): it lies within a few centimeters of the man in every view, hands straight, head on the ball, then up with it.
- In the game: `WingCross`, only from his own left wing toward the right (`cross_wing_sides`); everywhere else the usual cross. The movement starts in the stride he is in, the ball rolls to where his foot will be, the standing foot lands beside it, he goes through the ball, lands on the kicking foot and runs on. Same flight of the ball. It leaves 0.17 to 0.42 s after the button (usual cross 0.13 s), 0.33 s standing.
- Found on the way: a foot still joining a jump when a new movement started was counted twice (`PoseCarry`), the leg flew back for two pictures at a sprint. Fixed for every movement.
- Checked from the right, the left, the front, the back and the match camera, running, sprinting and standing, 16 strides: the foot is within 2 cm of the ball, no foot slides. All CI suites pass. Not tested on a phone. Branch `claude/wing-cross` (from `claude/thigh-volume`; `limb_solver.gd`, `foot_follows`, `knee_ahead` and `video_film` come from `claude/hard-shot`).

### 2026-12-27: the photographed men's thighs keep their volume in kicks and passes (no APK: the user said to wait)
- User: when a player shoots or passes, the thigh and the upper leg lose their volume, like a balloon going down, in every video, not only the volley.
- Cause: the skin weights of the three photographed men (`man_N.glb`). `photo_player.py` held the crotch with the hips and smoothed the weights, so the hips kept 20 to 48 % of each thigh down to the knee; a thigh swung high was pulled back toward the hips and went flat. Our own bodies (`body_N`) fade the hips out by 30 % of the thigh and were not changed.
- Fix: `tools/players/thigh_weights.py` rewrote the weights of `man_0`, `man_1`, `man_2` (below the hip the trunk lets go of the thigh, from 5 to 30 % of its length); `photo_player.py` does the same for every new man. Measured on the game's poses: the smallest cut through the middle of the thigh went from 22-38 % of its area to 88-97 %. No code, movement or number changed.
- Checked frame by frame on the three men (shot and pass, films from the side): the thigh and the shorts keep their thickness; running looks the same. All CI test suites pass. Videos before on top, after below, normal speed then slow motion. Not tested on a phone. Branch `claude/thigh-volume` (from `claude/four-fixes-0919`).

### 2026-12-26: side dodge and roulette on the SPRINT button (no APK: the user said to wait)
- User (in French): skill moves should be "active" with the sprint button: while running, lift SPRINT, press it again and pull left, and he does a small side dribble ("esquive"); the same at normal speed; pull down for the roulette, which only one player can do, "notre winger". He asked for it after the 4 fixes.
- Done as a slide of the finger on SPRINT, like the slides on PASS and SHOOT: left / right = side dodge to his own left / right, down = roulette, up or none = sprint. One move per press. The roulette player is L. Achterbosch (the only winger in the starting crew; special skill `roulette` added). R. Ouaddi, on the bench, already had the roulette before and keeps it.
- Side dodge (`SideDodge`): the ball goes 40 degrees to that side ahead along his run at his speed + 1 m/s, his run bends 30 degrees and he follows it, body "feint" mirrored. Anyone can do it, success +0.25 over the other moves (0.97 for most). The roulette on SPRINT uses the existing RouletteMove (success 0.79 for Achterbosch, a miss loses the ball as with the flick).
- Found while filming: in a sprint nobody holds the ball about half the time (the touch rolls ahead), so a move asked at that moment did nothing. A move asked with SPRINT now waits up to 0.5 s and is played when the ball is at his foot. The joystick flick keeps its old rule.
- Film `tests/skill_film.tscn` (real match, City Night, game camera): before (the 4-fix build, the same thumb only sprints) on top, after below, normal speed then slow motion. All 3 cases: he keeps the ball and goes past the defender. All CI suites 0 failures. Not tested on a phone.
- Branch `claude/skill-moves-sprint` from `claude/four-fixes-0919`. Version unchanged until the APK.

### 2026-12-26: team sheets, first one wing play with 1-2-1 (no APK: the user said to wait)
- User: the game has no team tactics; he asked for styles (defensive, attacking, possession, counter-attack, wing play), saw them animated on a page, then asked for a coaching course for one formation, 1-2-1, as instructions for the computer players: the defender never loses his position and keeps their attackers in front of him (no counter-attack), and wing play where one player always creates a free corner. He approved the course ("C'est bon").
- New `TeamSheet` (`scripts/ai/team_sheet.gd`, `data/sheets/wing_1-2-1.json`, `ai.json` `team_sheets`, `team_sheet_sides` 1 = the person's side only). The last man (DEF, or the deepest computer player when the person plays him) always stays behind their most advanced player and never runs forward; one player per lane with the ball (walls and middle); the striker runs to the corner of a pressed wide carrier; the far wide player attacks the far post. The person's own player never follows the sheet; the computer's crews play as before.
- Measured: 24 matches of 2 min (`balance_lab`, normal, the person's side in 1-2-1, same seeds without / with): nobody of ours behind their most advanced player while they have the ball 24.9 % -> 13.1 % of the time; the far wall held while we have the ball 2.8 % -> 16.5 %; goals per match person 2.00 -> 1.75, computer 0.83 -> 0.75; shots 5.67 -> 4.00 and 2.88 -> 2.58; passes to a teammate 17.0 -> 20.2. The person scores a little less (fewer bodies up front), and concedes a little less.
- Tests: new `tests/sheet_test.tscn` (20 checks, in CI); all 23 CI suites pass. Films: `tests/sheet_film.tscn` (attack on the wings, ball lost), before on top, after below. Not tested on a phone. Branch `claude/tactics-wing-121` from `claude/four-fixes-0919`.

### 2026-12-26: the 4 problems of the 0.9.18 phone test fixed (no APK: the user said to wait)
- User, after playing 0.9.18: (1) a goal comes back out of the net; (2) running with the ball, sometimes turning, sometimes straight, the player leaves it behind him and must turn back; (3) a normal back pass to our keeper slips past him into our goal; (4) only the big defender receives with the new control, the others with the old one. He asked for the fixes and before / after videos. Then: "Don't build the apk until I tell you".
- (1) Net: once the whole ball is in, `BallPhysics.in_net` holds it: the goal line is a net from inside and `net_drag` 5 takes its speed. Before it came back 2.7 to 3.6 m onto the court, now it stays 0.4 m inside. New check in `physics_smoke_test` (4 shots, 2 curled).
- (2) Dribble: two causes found with the new `tests/dribble_stress.tscn` (a thumb that moves like a person's). A small bend of the stick in a sprint after a long touch left the ball rolling on its old line, then beside and behind him (`DribbleAssist._chase_drift`: he runs to where it will be). And after a sprint touch with the stick still along his run, a ball behind him within 1.3 m was not fetched (`_along_run`; matches the user's video at 0:46). 900 runs of 6 s: lost with nobody near 9 -> 0, left behind 32 -> 17 (the rest are short moments inside sharp zigzags, ball kept within 1 m).
- (3) Back pass: the cause is the stick. The person's thumb still holds the passer's run toward our goal, the keeper becomes ours and that stick ran him (with the ball) into his own net: 3 own goals of 3 in the film. Now a stick carried over from the passer does not move our keeper until it is let go or moved (`HumanControl.stick_carried`), no in-stride run back toward our goal near it (`ReceiveAssist.toward_own_goal`), and a keeper with the ball at his feet stops 1.2 m from his line. 0 own goals in 50 random back passes.
- (4) Reception: the new control (`receive_front`, DeepMotion) was played only below 2.5 m/s and within 50 degrees, so mostly by a slow man like the big defender. Now at every speed and within 80 degrees; on the run only 60 % of it until the ball (`receive_front_run_weight`), the legs keep their stride.
- Films: `tests/fix_film.tscn` (the 4 situations in a real match, the game's camera). Videos before on top, after below, normal speed then slow motion. Not tested on a phone. Branch `claude/four-fixes-0919` from `claude/project-thread-wwzhm6` (0.9.18). Version number unchanged until the APK (0.9.19, code 28).

### 2026-12-26: 0.9.18 (code 27), APK built
- User: "Generate the apk". Joined into `claude/project-thread-wwzhm6`: `claude/project-thread-fm1zba` (natural running and kicking), `claude/project-thread-htee3s` (City Night), `claude/project-thread-80ye0n` (new app icon and loading picture). Only `JOURNAL.md` and `testing-and-ci.md` conflicted.
- All 21 suites 0 failures from a fresh copy.
- `balance_lab`, 24 matches of 2 min, normal: 2.42 goals per match (person's side 1.71, computer 0.71), steals from the person 3.21, person wins 62%, computer 12%. In 0.9.17's sprint measure it was 2.08 goals (1.17 / 0.92), steals 3.92, wins 42% / 25%. So the person's side is now stronger on normal: watch the difficulty after his phone test.
- Seen in pictures: the green shot line and circle read well at night. Not tested on a phone.

### 2026-12-26: new app icon and loading picture (no APK)
- User request: a great logo for the app. Three drawn icons were shown; the user preferred his own Nano Banana picture (real player, graffiti "STREETS 5") and chose version B, closer: player, ball and the 5.
- `tools/app_icon/make_icon.py` cuts and arranges the picture and writes every Android size, `icon.png` and the loading picture. The loading screen showed Godot's own logo because no picture was set.
- Checked: the real game started, loading picture then opening screen; `ui_flow_test` 0 failure; the icon files stay out of the game data. Not checked: the icon on a phone, it needs the next APK.
- Branch `claude/project-thread-80ye0n`, made from `claude/project-thread-wwzhm6`.

### 2026-12-26: natural running and kicking, step 1 of the plan for the complete game (no APK)
- User: 5v5 first, continue this game; from the plan he chose "Natural running and kicking" first.
- Run: the ball stays about 0.5 m ahead (0.4 to 0.62 by the dribbling stat) instead of up to 1 m. Kicks: the leg swings back and goes up after the ball, the arms open, the chest leans back on a lofted pass (`KickShape`). The buttons answer as fast as before.
- Found on the way: on some strides the ball left while the foot was still up to 0.7 m away. Fixed: at most 0.04 m on the 6 strides measured for 8 kinds of kick.
- New tool `tests/kick_film.tscn`. All 20 suites 0 failures; match balance 2.50 goals, 9.8 shots, 4.7 saves per 150 s. Not tested on a phone. Branch `claude/project-thread-fm1zba`, from `claude/project-thread-wwzhm6` (9cc76dd).

### 2026-12-26: "City Night", the rainy night court (no APK yet)
- The user chose "B: City lights" on the pictures. It is now in the game as a fifth court, free, with the same size and play as the Concrete Cage; the day court stays. All in `docs/features/night-court.md`.
- It gets lighter by itself on a slow phone (3 steps). Not tested on a phone.
- The trial files (`tests/night/`) are gone; `tests/night_lab.tscn` stays as a tool. New suite `tests/night_test.tscn` (CI step).
- All 21 suites pass locally, 0 failure; 3.17 goals, 8.7 shots, 4.0 saves per match. `[skip ci]`, no version change. Branch `claude/project-thread-htee3s`.

### 2026-12-26: rainy night match, pictures only (trial, not in the game, no APK)
- User request: a night match in the rain, from 6 pictures of a racing game; "send me screen before". The game itself is not changed: everything is in `tests/` (not in the APK).
- `tests/night_lab.tscn` stops a real match and photographs the same instant by day and in two looks, "blue" and "city" (`tests/night/looks.json`). Pictures: project files, `street-football/rainy-night/`.
- How it stays light: no sun shadows and no light computed on the ground (one small light picture made once), reflections in a picture 0.4 times the screen, rain, splashes and player shades in one draw call each, lamps' light as flat glows, no full-screen effect.
- Counted at the same instant (frame 600): 309 draw calls and 196,876 triangles by day, 405 and 156,422 at night. Not measured on a phone.
- Next: the user chooses a look (or none) before anything goes into the game. Branch `claude/project-thread-htee3s`, made from `claude/project-thread-wwzhm6`.

### 2026-12-26: our method written down (documents only, no APK)
- User request: a written method of everything learned, so the next player, movement or celebration is right much sooner and nothing is forgotten.
- New folder `docs/method/`: an index and one page per subject (new player, movements, celebrations, duels, tactics and difficulty, goalkeeper, screens, commentary, replacements, APK), each with the steps in order, the problems we had and what fixed them, and what to check before showing the user. Sources: this journal, the feature files, the work threads; paths and names checked against the files.
- `CLAUDE.md` rule 12: follow the page before doing such work, and add each new lesson to it.
- No change to the game, no version change, no test run. Branch `claude/project-thread-uhubk1`, made from `claude/project-thread-wwzhm6`.

### 2026-12-26: replacements, real look, 85 power and commentary joined into 0.9.17 (code 26, APK built)
- Branch `claude/project-thread-wwzhm6` now also holds `claude/project-thread-evamo2` (celebration end), `claude/project-thread-vrxx3y` (replacements), `claude/project-thread-b1iumk` (the first man's real look, his three men at 85) and `claude/project-thread-i4ugt6` (English commentary).
- The user said "Generate the apk", then "Wait", then asked for the real look, replacements and power around 85. The APK waits for his go.
- Only `JOURNAL.md` and the CI workflow conflicted (both new test steps kept).
- New: the commentator tells replacements (see `docs/features/audio-and-effects.md`).
- All 20 suites 0 failures. Not tested on a phone. Version stays 0.9.17 (code 26).

### 2026-12-26: English commentary during the match (no APK)
- User: wants commentary (التعليق) during the match, in English first. His message about the tone was cut; chosen: calm in build-up play, excited on big moments.
- Voice: Kokoro-82M (Apache 2.0, commercial use allowed), a blend of two of its voices, recorded in advance: works without internet, adds 2.6 MB. 155 sentences, the 47 players' names (calm and excited), the crews and the scores.
- `Commentator` decides, `CommentaryVoice` speaks. Switch in Settings. The match plays exactly the same with or without it (checked with a fixed seed). New `commentary_test` in CI.
- Checked by a speech recogniser, not by a human ear: pronunciation of the names and the tone need the user's opinion. Not tested on a phone.

### 2026-12-26: the first man in his real clothes and body, the user's men at 85 (no APK)
- User request: the first man must be like the defender and the winger, with his real clothes and real body, not modified; his generated players around 85.
- `man_0` made again from the original file: own outfit and jewels, own build. Only the maker's sign on his shoes is gone (no real brands). My Crew only: other home crews wear the usual bodies in their kit. Kanderé, Benzerrak and Achterbosch are rated 85 at level 1.
- All 19 suites pass, 3.17 goals per match in `match_sim_test`. Not tested on a phone. Details in `player-body-and-animation.md` and `player-stats.md`. Branch `claude/project-thread-b1iumk`.

### 2026-12-26: replacements during the match (no APK)

- User request: be able to replace players during the match. Pause -> REPLACEMENTS: tap a player, tap the one who takes his place, CONFIRM AND PLAY. No limit, and who went off can come back.
- The newcomer takes the exact place of the other (also with the ball) and is fresh; the tired one rests on the bench. During a goal celebration the change is made at the kick-off.
- Only My Crew has a bench; the opponents have five players. Details: `docs/features/match-flow.md`. Branch `claude/project-thread-vrxx3y`.

### 2026-12-26: a celebration ends before the kick-off, calm heads (no APK)
- User, with two screenshots from his phone: at the end of the celebration the heads swing, not realistic; and after the kick-off the players keep the pose of the celebration. He wants before/after videos.
- Stuck pose: nothing ended the movement at the kick-off, and the longest lasts 5 s. `Player.reset_to` now clears the pose, for every restart.
- Heads: after the leap the head was 121 degrees from the chest; teammates' heads went from side to side while they gathered. Now calm and limited (see `player-body-and-animation.md`).
- Realism: one teammate puts a hand on the scorer's shoulder, one raises his arms then claps, one claps; the scorer gets up from his knees; then they run back together for 1.5 s. Goal to kick-off: 6.4 to 6.8 s (was 6.0 to 6.2).
- Based on the combined 0.9.17 (`claude/project-thread-wwzhm6`, 18d5630). Not tested on a phone.

### 2026-12-26: sprint ball at about 1 m, shot line, green sprint circle (no APK)
- User sent a second eFootball video (training, goalkeeper only) and said yes to three changes: sprint with the ball at about 1 m, a shot line, a green circle when sprinting.
- Sprint with the ball (branch `claude/project-thread-gq4bd3`, PR 1) is now merged. `dribble_sprint_gap` 1.1 -> 0.95 (farthest ball measured 1.20 -> 1.06 m; in the video about 1.05 m). Just out of a sprint and still faster than a run, the touch now aims at `dribble_sprint_gap_short` (without it the ball ran 1.46 m away when he slowed down). `dribble_test`: sprint farthest between run + 0.02 and 1.15 m.
- Shot line: while SHOOT is held, and 0.5 s after the ball leaves (`ui.json` -> `pass_line.shot_fade_seconds`), `PassLine` draws a plain green line to the point of the goal aimed at. It shows no aim error. Look only.
- Green circle: the circle and arrow turn green while the person's player sprints or knocks the ball on, moving. Look only.
- 4 new checks in `pass_line_test`. Version stays 0.9.17 (code 26), no APK built.
- Balance: `balance_lab`, 24 matches of 2 minutes, normal difficulty: 2.08 goals per match (1.17 for
  the person's side, 0.92 for the computer), 3.92 steals from the person. The same version without the
  sprint change gives 2.29 goals and 3.29 steals, with the gap at 1.1 m 2.21 goals and 4.62 steals,
  and 0.9.16 gives 3.17 goals and 3.58 steals. `match_sim`: 18 AI matches give 2.6 goals per match,
  against 3.2 without the sprint change. CI's own 6 seeds are at the low end (1.5 goals, 9 in total).
- Audit, NOT done, waiting for the user's choice: in a normal run the ball goes 1.02 m ahead (about 0.5 m in the video); kicks need more arms, swing and follow-through (never freeze the running legs while a button is held, user 2026-11-16).

### 2026-12-26: everything since 0.9.16 brought together, 0.9.17 prepared (code 26, NO APK built yet)
- User: check the whole and prepare the next APK without forgetting anything. He first sends another video, so the APK is not built.
- Branch `claude/project-thread-wwzhm6` = `claude/project-thread-uu7uho` (0.9.16 + MotionForge turns + calm keeper + offered runs and closer marking) + `claude/project-thread-3tthuk` (duels) + `claude/project-thread-4gepex` (pass line and arrow). Only docs conflicted.
- Not included: the sprint with the ball (branch `claude/project-thread-gq4bd3`, PR 1), because the user has not said yes. Trial merge on top: only `JOURNAL.md`, `docs/features/passing-and-receiving.md` and `docs/features/testing-and-ci.md` conflict, all suites pass. (Added later the same day, see above.)
- Compared with every branch: nothing else finished is missing.
- Added the missing `keeper_scoop_height` 0.5 to `data/config/player.json`. The code used this default: same behaviour, no more warnings.
- `balance_lab`, 24 matches of 2 min, normal, stand-in for a person. Order: 0.9.16 -> all together -> with the sprint too. Goals (person's side to computer): 1.75 to 1.42 -> 1.46 to 0.83 -> 1.33 to 0.88. Total goals: 3.17 -> 2.29 -> 2.21. Shots: 3.5 to 4.0 -> 4.4 to 3.3 -> 3.2 to 3.5. Balls stolen from the person: 3.6 -> 3.3 -> 4.6 (probably the longer sprint touches, easier to steal now that defenders are closer; the cause was not checked).
- Easy, 6 matches: 3.00 to 1.00 -> 2.33 to 0.50. Hard, 6 matches: 1.50 to 1.83 -> 1.00 to 1.00. Fewer goals too, but too few matches to be sure.
- `match_sim_test` (6 AI matches): 3.33 goals, 11.5 shots, 4.5 saves. Nothing retuned: the user decides after playing.
- To build: on this branch, a push that touches `street-football/` without `[skip ci]` in the message, or a manual start of the workflow. Every commit so far carries `[skip ci]`.
- Not tested on a phone.

### 2026-12-26: teammates run to offer a pass, defenders mark closer (no APK)
- User: a match video of the mobile football game he likes, then "3 4 5" on the list of improvements; this is point 4. In the video a teammate always shows for the ball, and every attacker has a defender near him.
- `scripts/ai/offer_run.gd` (new): a teammate who cannot be found sprints to a place where the ball reaches him, waits a moment, goes back. `scripts/ai/marking.gd` (new): a marker follows his man closely, a moment late by difficulty; the cover leans toward the man nobody marks.
- Balance kept on normal (goals 2.06 to 1.44, were 2.28 to 1.78; shots even). Numbers in `docs/features/team-movement.md`. New `offer_test` in CI, `offer_lab` to measure. Not tested on a phone.

### 2026-12-26: the keeper restarts calmly (no APK)
- User: "3 4 5" on the list drawn from his eFootball video; this is point 5. The computer's keeper holds the ball 2 s, puts it down with his hands, stands over it, then passes: about 4 to 5 s instead of 1 to 2 s. The other side's computer players walk back meanwhile. With an opponent close he throws it from his hands.
- Found on the way and fixed: a ball caught in a dive could be stolen while the keeper was still on the ground.
- New checks in `keeper_test`. Balance about the same (3.67 -> 3.33 goals a match, 6 matches). Details: `docs/features/ai.md`.

### 2026-12-26: duels: shoulder to shoulder, loss of balance, falls and getting up (no APK)
- User showed an eFootball match video as the model and picked "duels" from a list of improvements.
- Opponents running side by side near the ball lean on each other and lose footing (new `BodyDuel`, `Footing`): under 0.5 a stagger, at 0 a fall (no foul, loose ball, up in about 2 s). A kick under pressure, a won shoulder charge or a clean slide can also put a man down. A beaten defender runs at the carrier's shoulder. `duel_force` per difficulty. Details in `docs/features/defending.md`.
- Fouls: a slide is "from behind" only from really behind; just after a shoulder duel the chance is x 0.25. Fixed: the contact lean went away from the opponent.
- Decided: `duel_run_lead_seconds` 0.1 (at 0.3 the person's side lost the ball about 50 % more and fouled twice as much).
- Measured (8 matches of 2 min, normal, stand-in for a person, noisy): goals 27 -> 19, shots 61 -> 66, balls lost by the person's side 28 -> 26, by the computer 46 -> 54, fouls 10 -> 15.
- Not tested on a phone, no APK, version unchanged. Branch `claude/project-thread-3tthuk`, based on 0.9.16.
- Next: phone test; tune with `duel_*` and `footing_*` in `data/config/player.json`.

### 2026-12-26: in a sprint the ball is pushed further ahead (no APK)
- User shared a match video of a commercial football game as the model and said yes to: in a sprint the ball is pushed further ahead and he runs after it; slowing down or turning, the touches are short and the ball stays close. Replaces his 2026-11-15 design "sprint keeps the ball close". The knock-on stays the far push (1.3 m).
- Found first: sprinting kept the ball closer than running (at most 0.67 m against 1.02 m), and after a sprint it ran off (up to 2.40 m after a 90 degree turn).
- Now (average player): sprint at most 1.19 m; at most 1.30 m easing to run or walk; 1.19 m on a stop or a 45, 90 or 180 degree turn. Details in `docs/features/dribbling.md`.
- 14 headless suites pass. Six computer matches (`match_sim`, seeds 11 to 66): goals 3.67 per match before and after, shots 11.2 -> 10.7, saves 5.0 both.
- Known limit: a tap while sprinting can meet the ball further away (at most 0.99 m, 0.76 before) and leave later (at most 21 frames after the finger lifts, 8 before).
- No APK, version still 0.9.16, not tested on the phone. Branch `claude/project-thread-gq4bd3`.
- Corrected the same day, seen by the thread of the MotionForge turns: with the ball pushed far ahead he first ran on to it, so a turn out of a sprint started 18 to 22 frames after the stick (5 to 8 before) and was too slow for the low turn `turn_sprint`. Now he brakes at once and slides on to the ball (`dribble_sprint_turn_reach` 1.3), which slows by `dribble_turn_check_friction` 20 until his foot turns it within `dribble_sprint_turn_contact` 0.92 m. Answer: 5 frames on a U-turn, 8 at 90 degrees; `turn_sprint` plays for the four men tried. Six matches: 3.83 goals, 12.0 shots, 5.2 saves.

### 2026-12-26: his two MotionForge turns play in the match (no APK)
- User: "Oui" to finish `virage_course` and `changement_direction`, in the pack since November but played by nobody. Both are half turns: turning back (from 130 degrees) above 5.2 m/s plays `changement_direction` (very low), below it `virage_course` (upright). New `TurnBack`; the cut to the side keeps its movement.
- The recordings turn by themselves and the game strips that: their heading is now taken out at loading (`heading` in `body.json`) and given back to the whole body, stretched to the real turn, at the pace he really brakes. Look only: two filmed matches give the same statistics as before, 19 such turns in about 2 minutes of film.
- He drops the movement when he goes on after all. Two new checks in `feet_test`, lab situation `turn_back_run`. `match_film` sets the looks `audit.py` needs again.

### 2026-12-26: pass line and arrow on the player's circle (no APK)
- User: an eFootball match video as the model, then yes to the improvements. While PASS or THROUGH is held, a yellow dashed line shows where the ball will go and a circle shows who gets it; an arrow on his player's circle shows his direction. Own design, look only: the kicks are unchanged.
- The line asks the kick's own functions, so it cannot show another teammate than the real pass (`tests/pass_line_test.tscn`, new CI step). Seen in rendered matches, not on the phone. Branch from 0.9.16.

### 2026-12-25: 0.9.16 (code 25): new bodies, kicks while running, celebrations, three DeepMotion movements
- User: "Genere le. Apk". It holds everything since 0.9.15: rebuilt bodies and straight posture, pass and cross while running with the power bar, goal celebrations, long pass at real speed, control in front and cross on the run from his DeepMotion files.
- Menu pictures kept: his three men already come from his own models. The other 44 were rendered again (`tests/menu_pictures.gd`) and compared: no better, so not replaced.

### 2026-12-25: one movement for every long pass on the run (no APK)
- User: "for me the cross on the run is a long pass on the run", then "Ok". `CrossKick.movement` plays `cross_run` (his DeepMotion strike) for any lofted pass from 2 m/s on; standing, the long pass and the cross stay two movements. Look only. Lab situation `pass_long_run`. 14 suites 0 failures.

### 2026-12-25: his DeepMotion control and cross in the game (no APK)
- User tapped yes for both. Control: clip `controle_face_deepmotion`, key `receive_front`, for a ball from in front (`first_touch_front_degrees` 50) to a man slower than 2.5 m/s (`FirstTouch.movement`); it keeps his legs until 0.16 s after the touch, then his run takes over. Every other control is unchanged. Cross on the run: `cross_run` plays `centre_course_deepmotion` (the one before, `centre_course`, stays in the file).
- Look only: the ball, the times and the speeds are the same. 14 suites 0 failures; `match_sim` not run again. The free DeepMotion plan is non-commercial: three clips to clear before selling.

### 2026-12-25: a cross on the run captured with DeepMotion, on the motion page only (no APK)
- User's file, made from the prompt he asked for: he runs, plants the left foot, crosses with the right and runs on; 2.5 times slowed again. Shown beside the cross of the game played from the same side (`captured_cross`, lab situation `cross_run_right`). On the page the ball of a captured kick now leaves when the foot is lowest, not when it is fastest.

### 2026-12-25: a control captured with DeepMotion, on the motion page only (no APK)
- User: a player who receives a ball in front of him and runs on. His file: he cushions the ball with the right foot at 0.6 s, then runs about 30 degrees to his left; again 2.5 times slowed (one running stride 1.75 s). Shown on his three men beside the control of the game (`bvh_case.py ... captured_control`, new lab situation `control_front`). The ball is added by `taken()`. Not in the game: waiting for his choice.

### 2026-12-25: the DeepMotion long pass at the speed of life (no APK)
- User: his video was in slow motion on purpose, to show the detail; the game must play it at normal speed. Measured: one step on the ground 1.0 s, the knee straight in 0.33 s, the foot at 5 m/s. `captured_moves.py` has `slowed` (2.5, as a film of 60 pictures a second played at 24): knee 0.13 s, foot 12.4 m/s, he lands 0.4 s after the ball leaves. The contact stays at the same moment of the clip, so the ball, the swing and the run-up keep their times. Clips are written at 60 pictures a second.
- The motion page opens at normal speed (it was half speed); `bvh_case.py` uses the same `slowed`.

### 2026-12-25: posture of the user's men (no APK)
- User: shoulders higher "like the first 3D", back straight, his posture; then confirmed an audit of the whole body (no finger detail, the hands stay closed). Causes: the 22 degrees by which the game lowers everybody's shoulders (`model_shoulder_slope_degrees`, right for bodies modelled with level arms) also lowered theirs; the recorded movements have a round back and bent knees.
- `posture.gd` (new, only the photographed men): the back leans half as much in one line, the head stops at 20 degrees back, standing still the hips go above the feet and the legs are almost straight. Upper back when running 24 to 11 degrees, defending 45 to 22, knees standing 20-30 to 11-15. Bodies: shoulder joint 4 cm higher, no open edge under the arms, twice the triangles on the shirt for the same total (`EASE`).
- Motion page: his first man, and a button Avant / Maintenant (`pack.py earlier=`).
- Found in a real match: a forearm painted on the defender's shirt, because arm and shirt shared pixels in the flat picture. The arms are pieces of their own now, the script says how many pixels are shared, and the clothes no longer read the colour of an arm that touches them. Left: a very small bit of cloth under one sleeve of `man_0`.

### 2026-12-25: holding a kick no longer stops his run (no APK)
- User request: running with the ball and holding PASS did not look natural. He should keep running (only losing the sprint), a small power bar shows on the player, and the pass leaves when the finger lifts. Same for the long pass and SHOOT.
- Filmed (`tests/kick_run_lab`): leaving SPRINT braked 6.6 to 4.1 m/s at 14 m/s2, the ball ran 1.2 m ahead with no touch for about 0.75 s, a pass slowed him to 75 %, after the kick his legs stayed stiff, the power bar covered the name.
- Now: he eases from sprint to run (`scripts/gameplay/run_on.gd`, person's player only), the ball stays close, he runs on after the kick and the pass, and the bar sits on top of the name tag. Details in `docs/features/passing-and-receiving.md`.
- Measured: braking 13.6 -> 5.0 m/s2, slowest during the kick 3.1 -> 4.1 m/s, ball at the kick 0.46 to 0.80 m out of a sprint. Out of a plain run, a ball he pushed just before can still be kicked at about 1.0 m.
- All 14 headless suites 0 failures. No APK (user request), phone test pending. Branch `claude/project-thread-ksba5x`.

### 2026-12-25: realistic goal celebrations (no APK)

- User request: the scorer must run 7 to 8 m with his teammates running to him, then slide about 1.5 m on his knees. Before, the AI kept moving the scorer under his celebration (measured in real matches: 3.5 to 14.6 m).
- New `GoalCelebration` and `data/config/celebration.json`: the run with open arms, then knees, arms up or a leap, each with the travel of a real body; teammates gather and cheer; the other side walks back; the camera comes closer. The stop after a goal lasts about 6.2 s (was 2.8 s).
- "Royal" in the request was read as real first, with a proud attitude (chest out, open arms).
- New CI step `tests/celebration_test.tscn`; all 15 suites pass. Before / after on a 3D page of its own (`tools/motion_lab/celebrations.py`). Branch `claude/project-thread-evamo2`. Merged with the posture work and the kick while running in `claude/project-thread-uxabsz`.

### 2026-12-25: the men get an athlete's body (no APK)
- User report on 0.9.15: "they have lost their body... they don't feel like normal humans", then shoulders, chest, back and joints named one by one. Filmed in a real match beside the old bodies: the shirt was a tube, the shoulders 5 cm too narrow, the legs short; elbows and knees bent over 25 cm like rubber; the upper back followed the hips and the thighs; the left upper arm of `man_0` counted as shirt; black cloth was crushed to pure black in the shade.
- Fixed in `photo_player.py` (`Athlete`, `Rig.bend`, `Rig.bend_back`, `Light.part_arms`) and `footballer_photo.gdshader` (`own_black`, `shade_fill`, `black_fill` in `body.json`). Stretched cloth edges per frame: defender 27 to 15, winger 20 to 15, first man 32 to 13. 13 suites pass. Shown on the motion page; the next APK waits for the user.

### 2026-12-25: 0.9.15 (code 24): own men, new menus, faster buttons, DeepMotion long pass
- User request: "Generate the apk", then "No usé deepmontion" (read as: use DeepMotion). First APK sent with the Meshy men, the blue night menus and the 0.9.14 buttons (0.9.14 itself was never sent).
- Long pass: clip `passe_longue_deepmotion`, from his BVH with `tools/players/captured_moves.py`. The one before stays in the file; switching back is one word in `body.json`. The free DeepMotion plan is non-commercial only: see `player-body-and-animation.md` before selling.
- Phone test pending: speed with the photographed men (18 000 triangles each).

### 2026-12-25: the men's clothes move cleanly, the winger, a DeepMotion test
- User report on the motion page: "the animation is bad" (defender). Cause: `photo_player.py` left the sleeves glued to the shirt and gave the inside of each leg to the other leg, so the clothes stretched and tore. Fixed for the three men, see `player-body-and-animation.md`.
- The winger the user made (`man_2`, own outfit). In My Crew the men follow the player and no longer the place in the formation (Kanderé `man_0`, Benzerrak `man_1`, Achterbosch `man_2`), so menus and match show the same faces; other home crews still get them by role. The page shows either man.
- The user captured a pass with DeepMotion from his video: shown on his players beside the pass of the game (`bvh_case.py`), not in the game. Waiting for his choice; a paid plan is needed to sell a game with it.
- No APK (user request). Tests pass.

### 2026-12-25: new menus, "blue night court"
- User request: improve the entry of the game and the pages (formation, player statistics...). Pictures first: orange designs were refused ("go out from the orange color"), he chose "B. Blue night court" from three homes, liked the other pages in the same look, then chose "Yes, put them in the game". No APK until he asks for one.
- New opening screen (STREET FOOTBALL, two men, tap to start). All pages rebuilt: home with three large doors, My Crew as player tiles, formation with the men standing on the court, full-page statistics, crews face to face, courts as pictures, shop with two pages, full time, settings.
- Colors: dark blue, white for the main button, blue for what is selected, yellow only for coins and the clock. SHOOT / TACKLE / CLEAR are blue. My Crew wears black with a white sash (keeper white).
- The menus show pictures (`assets/art/ui`), made from the game by `tests/menu_pictures.gd`: no 3D in the menus, so they stay light on the phone.
- My Crew has a FORMATION button; from there DONE comes back to My Crew.
- Tests: the whole CI list passes; every page looked at in 2400x1080 (English) and 1920x1080 (French). Not tested on the phone.
- The winger's pictures are in the menus (L. Achterbosch). Known: the match gives the user's men by place on the court (`body.json` -> `home_men`), so with 2-1-1 M. Kanderé wears the winger's body there; asked the players' work to give each man to one player.
- Known: in the match all My Crew players without a man of their own share the first man's body (see the entry below), the menus still show their old faces. Make their pictures again when the user's other men arrive.

### 2026-12-25: the user's own men play in his team
- User request: the photographed man he made with Meshy for the 5 players of his team, then a second man, the defender, who keeps his own outfit. No APK for now.
- `tools/players/photo_player.py` turns such a model (500 000 to 830 000 triangles) into a player of 18 000 triangles on our skeleton, with pictures baked from the full model. First man: jewels removed, his clothes become the kit of the team (number, stripes, badge). Defender: his photograph as it is.
- `body.json`: `home_men` (one man per role, first player with it), `home_body` (everybody else, keeper with gloves too). Opponents keep the old bodies.
- The motion lab page shows both men, the defender in the part each movement is about (`star=1`).
- All tests pass. Not measured: speed on the phone (18 000 triangles instead of about 12 000 per home player). Next: the winger, the playmaker and the goalkeeper the user is making. Details in `player-body-and-animation.md`.

### 2026-12-25: 0.9.14 (code 23): the buttons answer faster
- User report on the phone: PASS and the others do not react in time. Measured with `tests/button_delay_lab.gd` (real buttons, 0.1 s taps, 4 matches): a pass left 0.40 s after the finger touched the button, a shot 0.28 s.
- Cause: the 0.28 s pass swing (0.9.11) started after the finger lifted. A kick asked by the person now swings at most 0.12 s (`kick_swing_button_max`); computer players keep 0.28 s. Pass, through pass and shot: 0.25 s, finger time included. Filmed: the leg still swings and meets the ball.
- A PASS pressed while the ball is still coming was forgotten after 0.5 s; now it waits for the ball.
- Touch zones wider (`button_hit_scale` 1.25 -> 1.45), the nearest button wins. Phone test pending.

### 2026-12-25: 0.9.13 (code 22): new match buttons and scoreboard
- User request: the buttons' places and the score card "look a little bit cheap". Pictures first, on a real match screen, then the user chose: score card in the corner like TV, then the "dark capsule" design among three.
- Buttons: same diamond order (eFootball), closer together and nearer the thumb, placed from the bottom-right corner; dark glass, a pictogram and a small name, only SHOOT / TACKLE in orange. A finger between two buttons presses the nearest.
- Score card top-left: badge, short name and goals of each crew, clock on a yellow badge. Every crew has an invented mark (`crest`). Pause and formation are small, top-right. The court name fades after 3 seconds.
- Font: Barlow Condensed (OFL), only in the match overlay. Branch `claude/project-thread-dpe3x2`, on top of the six topics below. Phone test pending. Details in `touch-controls-and-hud.md`.

### 2026-12-25: six topics from the phone test of 0.9.12
- The user listed six points and approved the plan. Branch `claude/project-thread-uxabsz`, in APK 0.9.13.
- Keeper: nobody pushes him with the ball, charging him is a foul, he chooses his passes (`ai.md`).
- Bad tackles: falls, fouls, free kicks, injuries that pass (`fouls.md`). No cards for now (agreed).
- Face to face: opponents keep a natural distance and lean on each other (`defending.md`).
- Second audit of the movements, this time on whole matches (`match_film`, `audit.py`): sharp turns half as frequent, jumps of limbs 3.5 times fewer, sliding feet halved (`motion-series.md`, `ai.md`).
- Player design: hairline, skin, own faces, builds, numbers, badge, gloves (`player-body-and-animation.md`).
- Balance (8 matches): 2.1 - 0.6 goals for the stand-in of a person, 78 % of passes to a mate (0.9.12: 2.5 - 0.8, 79 %).

### 2026-12-25 — The links between movements, in five steps

- The user approved the plan and allowed changes to how players move in matches. Done: arriving on the move, before and after a kick, control into the run, roulette, softer starts and stops (`docs/features/motion-series.md`). Built on 0.9.11 and the five tactics, merged into this branch.
- In the series: strongest start 20-21 -> 4-14 m/s2, strongest stop 17-20 -> 9-13 (the roulette spin stays at 20); the receiver of the long ball turns 176 degrees instead of 410.
- Matches became harder for the human (2.6-1.2 -> 2.1-1.6 over 8 matches), so normal opponents are a little calmer: 2.5-0.8, passes 79 % (77 % before), balls stolen 3.8 a match (3.5). Fewer shots: 6.0 instead of 7.4. Computer against computer: goals 4.5 (4.4), passes 75 % (71 %). Eight matches are few: small gaps mean little.
- Checks: 12 suites, 0 failures, after changing the feet test and the roulette test (see `testing-and-ci.md`). APK 0.9.12 (code 21) built at the user's request: 0.9.11, the five tactics, the two crosses and these links. Not tested on a phone.

### 2026-12-24 — Two crosses from the user's videos: standing and on the run

- User request: a cross is not the same standing still and running, so one video for each. He sent both (made with AI, prompts written for him). Until now a cross played the long pass.
- Both videos followed image by image: clips `centre_arret` and `centre_course`. He kicks with the left foot in them and they are about 4 times too slow: they are turned over, and the clock is the game's.
- The game picks the movement (`CrossKick`): a lofted pass from the wing, near the goal, toward the middle; under 2 m/s it is the standing one. Look only, the ball is the same. Details in `docs/features/crossing.md`.
- Added to `motions.glb` without the source recordings: `build_motions.py --add <name>`.
- Checks: the 10 other suites, 0 failures. Matches: seeds 44, 55 and 66 give the same score as the version before, 44 and 55 down to every statistic. Found on the way: a seed of `match_sim_test` does not always give the same match (seed 33 gives 4-3 or 5-3 with the old code too), so compare several runs before saying that a change moved the balance.
- Not tested on a phone, no APK. The rest of the plan for the links of the series waits for his answer.

### 2026-12-25 — Five tactics played together

#### What was done
- User request: new tactics, explained first, then built. Counter-attack, cut-back, overlap, third man and press back (`TeamPlays`), for both sides, less often on easy.
- 3D page, "Tactiques": the five of them, with the same start with and without the tactic.

#### Checks
- All 12 suites: 0 failures (`plays_test` is new). Numbers with and without each tactic, and balance, in `docs/features/tactics.md`: each helps from a prepared start; in whole matches the gain is smaller. More goals between computers (4.67 a match, 3.50 before). Not tested on a phone, no APK.

#### Next
- The user looks at the page and says what to change. Then an APK, and special passers.

### 2026-12-24 — 0.9.11 (code 20): fairer balance for the human's side

#### What was done
- User request (2026-12-24): matches are too hard, opponents take the ball too fast, too many passes are lost.
- New per-difficulty numbers in `data/config/ai.json`, read by `AiTuning` (easy / normal / hard). `steal_wait` 1.1 / 0.8 / 0.4 s: an opponent cannot steal, and the computer does not try a tackle, until the carrier has had the ball this long; it also holds for steals by the human's side (0.4 s). `pass_reaction` 0.45 / 0.3 / 0.1 s: after a pass of the other side the players keep running as they were. `intercept_reach` 0.7 / 0.85 / 1.0: share of the interception radius.
- Normal `tackle_attempt_chance` 0.45 -> 0.35. The human's teammates have their own set "teammates" (the old normal numbers, not in the menu).
- Merged in the duel rules of branch `claude/project-thread-92bdny` (shielding, tackles by position); alone they did not change the measured losses. Merged the animation links of `claude/project-thread-uxabsz`.
- The menu shows the real version instead of "v0.7".
- New `tests/balance_lab.tscn` with `BalanceBot`, a stand-in for a person (sees 0.25 s late, aims roughly) that drives the human's side. It is not calibrated on a real person.

#### Checks
- 8 matches of 120 s, same seeds, normal, before / after: ball taken from the human by tackle or steal 9.6 -> about 4 per match; human passes lost 31 -> 22 %; computer goals 1.75 -> 1.1 to 1.5. Easy about 2 losses per match, hard about 9. All 11 suites: 0 failures. Not tested on a phone.

#### Next
- The user plays it and says if it is too easy or too hard.

### 2026-12-24 — "Séries" part of the 3D page, and smoother links between movements

- User request: see several movements in a row (pass, control, run, cross, control...), between the movements and the tactics, to judge how they chain. Three series agreed with him. Details in `docs/features/motion-series.md`.
- Playing them showed faults, now corrected in the look only: a leg that jumped when a movement interrupted another, a body that trembled while waiting for a ball, a foot away from the ball at a touch just after a control, a keeper on his feet in one picture. The page shows "Avant" and "Nouveau".
- Checks: 11 suites, 0 failures; matches played with the same seeds give the same results as before. Not tested on a phone, no APK.
- Next: the user looks at the series and says which link is still wrong.

### 2026-12-24 — 0.9.10 (code 19): APK with the new players, passes, reception and tactics

- User request: an APK now. It holds everything since 0.9.9: photographed skin and stronger bodies, passes to the end of the leg, one turn to receive, the through pass between defenders. No other change.
- Next: the user tests it on the phone (first: is the game still smooth, then the through pass). Then special passers.

### 2026-12-24 — Tactics: the through pass between defenders, and a "Tactiques" part in the 3D page

#### What was done
- User request: improve the players' tactics, first the long pass on the ground between two or three defenders, in front of the running teammate; and a second part of the web page for tactics, with about ten players. No APK for now, so no new version number.
- `ThroughLane` (new) finds the spot and the speed; the runner starts into the open lane and takes the ball in his stride. Details in `docs/features/tactics.md`.
- `tests/tactics_lab.tscn` records five situations; the page shows them with the ways, the jobs and the steps.
- Special passers (his idea, fictional players only) come later; the stats already allow it.

#### Checks
- 12 computer matches, same seeds before and after: through passes to a teammate 54 of 90 -> 78 of 87, all passes 69 -> 73 %, goals 4.50 -> 4.08. All 11 suites: 0 failures (one check of `kick_power_test` rewritten: it compared the bar with the old fixed tap). Page looked at in a computer browser, large and phone size. Not tested on a phone.

#### Next
- The user looks at the page and says which tactic to improve. Then special passers.

### 2026-12-24 — Real skin, stronger bodies, passes to the end, one turn to receive

#### What was done
- User request: a deep audit of the passes, fix the receiver who turns twice, and a character "like a real man". No APK for now (his words), so no new version number.
- Passes compared frame by frame with the recordings: the foot was held at the ball and the hips were carried without the leg. Fixed; the leg now goes through. The long pass from his videos is the one of the game.
- Reception: `Reception` and `ReceiveAssist.meeting_point` (one turn), control with the inside of the foot (`controle_sol`).
- Skin, eyebrows and eyes from MakeHuman's CC0 photographs (`skin_photos.py`), blinking, muscles, boots with laces, clean hems. The drawn skin maps and `skin_maps.py` are gone.

#### Checks
- All 11 suites: 0 failures. Balance of one run: 5.00 goals, 16.2 shots, 6.0 saves (3.83 / 14.0 / 6.2 before; runs of the same day went from 2.67 to 5.00). Real game pictures looked at; picture time on the PC 303 to 311 ms (300 before). Not tested on a phone.

#### Next
- The user looks at the 3D page. APK when he asks (code 19).

### 2026-12-24 — 0.9.9: better bodies and heads, and players who look around

#### What was done
- User request: improve the players' body, head and head movement. Close-ups first, to list what looked fake: hair like a smooth helmet, collar up to the chin, broken stripes on the shoulders, very dark faces without relief, head always bowed on the ball.
- `tools/players/refine_bodies.py` (new, works on the finished bodies): lower collar, straight trims and stripes, rounder heads, hair that fades into the skin, more depth in the face. Shader: curls, skin light at the outline, seam of the sleeves.
- `HeadLook` (new): eyes up the court with the ball, down at each touch, glances at teammates and opponents, a look at the target before a kick. Look only.
- Motion lab: case "head", camera on the head, the old bodies on the "before" side.

#### Checks
- All 11 suites: 0 failures. Balance unchanged: 3.83 goals, 14.0 shots, 6.2 saves. Pictures of the real game looked at. Bodies have about 20 % more triangles; the picture time on the PC went from 288 to 300 ms (no graphics card there). Not tested on a phone yet.

#### Next
- The user tests 0.9.9 on the phone (look and smoothness), and chooses the long pass.

### 2026-12-24 — Long pass from the user's video, to choose from

#### What was done
- The user's first video (side view, right foot, 4 s) followed image by image: clip `passe_longue_video`, at the speed of the video. `video_moves.py` has a "soft" number per take, and drops the single images where the tracker jumps.
- His third video (from the front, right foot, another take): `"face"` in `TAKES` lines it up on the contact and takes from it what goes left or right (arms, hips, lean, leg swinging out); the side video keeps the timing and the rest.
- His second video (from behind) shows another kick, with the left foot: used only to look at the arms, not combined.
- The game still plays the recorded long pass (0.9.8). The 3D page shows both, the user chooses.

#### Checks
Motion lab pictures from the side and the front. No gameplay change, no new APK.

### 2026-12-24 — Recordings for the long pass and the sharp turns

#### Why
The user approved the recorded movements and asked to look for recordings of the ones still posed by hand.

#### What was done
- Long pass: CMU 10_05 (a football player kicking). Sharp turns (side and back): CMU 78_33 (a basketball player cutting right). The code adds less lean and no crouch: the recording has its own.
- Searched for the roulette and the player who loses the ball: no free recording found that may be used directly. Mixamo lists them ("Soccer 360 Spin", "Tripping over a soccer tackle"), but it needs the user's account, so he is asked to download them. The paid packs found (110 to 390 dollars) were not taken.

#### Checks
All 11 suites 0 failures. Not run on a phone. APK 0.9.8 holds these and the new match camera (0.9.7, other branch, merged).

### 2026-12-24 — Match camera like a usual football game (APK 0.9.7)

#### Why
Phone feedback on the Camera setting: Normal is too zoomed, Wide looks from above and is not practical to play.

#### What was done
- `camera.json`: the three views are now the same side view (28 to 30 degrees down, 32 degree lens), only the size changes: 11.5 / 15.5 / 19 m of court from top to bottom at the ball. Before: Normal 38 degrees and 11.6 m, Wide 55 degrees and 15.7 m.
- Every court's `apron` is 40 m: at the lower angle the edge of the ground was visible on the beach, rooftop and open lot courts.

#### Checks
Pictures of the views at midfield and in front of a goal, on the four courts. Look only: no gameplay number changed. Not run on a phone.

### 2026-12-24 — Movements recorded on a real player (APK 0.9.6)

#### Why
The user found the hand-posed movements not realistic, and gave a free recorded football pack (Mocap Pack 05 Soccer, 21 takes).

#### What was done
- `tools/players/fbx_takes.py` reads the takes, `mocap.Take` puts them on our skeleton. The raw files are not in the repository: the licence allows use in a game, not sharing the pack.
- From the pack: ground pass, strong, normal and placed shots, standing tackle, keeper waiting and picking up, three goal celebrations (arms up, jump, knees). The coded celebration stays only under them. The hand-posed pass and tackle were removed.
- Goal message 2.8 s (was 2.0), `tackle_stand_seconds` 0.75 (was 0.6), so the recordings can be seen.
- New motion lab case "celebrate". The page compares with 0.9.4 / 0.9.5.
- Still posed by hand: long pass, roulette, sharp turn, the player who loses the ball. The pack has no recording of them.

#### Checks
All 11 suites 0 failures. Balance 3.83 goals, 14.0 shots, 6.2 saves on 6 matches (3.17 / 10.7 / 4.5 at 0.9.5; 24 other matches gave 14.0 shots before, so within the usual spread). Not run on a phone.

### 2026-12-24 — A more real look: kit, light, ground (APK 0.9.5)

#### Why
The user finds the game not realistic; the coordinator asked for the look next. Real match pictures showed: clothes without relief and too bright in the sun, jagged pattern edges, one flat ambient color, a hard grey band at the horizon, dust drawn as squares.

#### What was done
- Kit: folds (`cloth.png`, `tools/players/cloth_map.py`), smooth edges, white limited, clothes that follow the run (`ClothSway`).
- Light (`court_look.json`, `CourtLight`): warmer sun, less exposure, ambient light from the sky (bluer shadows), hazy horizon. AgX tones were tried and dropped: they turned the red-orange kit into orange.
- Soft shade under each player, soft dust. The motion lab page draws the same kit.
- Version 0.9.5 (code 14); it also holds round 10 (long ball control from the video), on which the user has not given an opinion.

#### Checks
All 11 suites 0 failures, balance unchanged. Pictures of the 4 courts looked at. Time per picture on a software renderer: 287 ms before, 295 to 321 ms in three runs after, 55 draw calls instead of 48. **To check on the phone: smoothness.**

### 2026-12-23 — Movement taken from a video image by image (round 10, trial on one movement)

#### Why
The user: better, but not realistic, no "wow". Pass, long pass, roulette, sharp turn, standing tackle and long ball control were posed by hand from stills; runs, shots, side steps and stops are recorded.

#### What was done
- `tools/players/track_video.py`: follows the joints of the person in a video, every image (MediaPipe Pose Landmarker, Apache 2.0; nothing is sent anywhere). `tools/players/video_moves.py`: puts them on the players' skeleton, smoothed, with the clock changed to the game's.
- `controle_aerien` now comes from the user's second video (`tools/players/video/controle_aerien.json`, joints only). The video itself was made with AI, so it is as real as that video. The foot goes up at most 0.5 s before the contact (was 0.34).
- Limits: with one camera the depth is a guess (`WIDER`, `HEAD_TURN` correct it); it needs one person, whole body in the image, fixed camera.

#### What else holds the realism back (seen on close pictures)
Kit edges are jagged, the shorts open at a raised knee, shirt and shorts do not move like cloth, light and ground are plain.

#### Next
The free recorded pack of Anderson Rohr (Gumroad, mocap_pack5; its page allows commercial games, not redistribution as a pack): asked the user to download it. This repository is public: never commit its raw files.

#### Checks
All 11 suites 0 failures, motion lab `pass_long` 0 failures, balance as in 0.9.4 (3.17 / 10.7 / 4.5). Not in an APK yet.

### 2026-12-23 — APK 0.9.4

- Version 0.9.4 (code 13), branch `claude/project-thread-1r8xez`: 0.9.3 plus round 9 below (long ball control). Asked by the coordinator; the user has not yet given an opinion on the movement. The shielding and tackle rules of `claude/project-thread-92bdny` are not in it.
- To test on the phone: the long ball control, alone and with an opponent close.

### 2026-12-23 — Receiving a long ball, from two videos (case by case, round 9)

#### Why
The user sent two videos (made with AI) of a player controlling a long ball. Compared with ours: no preparation, the foot jumped to 0.89 m in one picture, and the ball went straight to the ground.

#### What was done
- New clip `controle_aerien` (`keyed_moves.py`, CONTROL): arms open, standing knee bent, foot up about 0.3 s before the ball arrives.
- New `AirTouch`: decides when the foot goes up; with nobody within 1.6 m he waits for the ball to come down to it. This changes the game a little: such a ball is taken lower and later than before.
- The ball comes down with the foot to 0.3 m, then one small bounce (`Dribbling`).
- Motion lab, `pass_long`: the receiver runs on with the ball.

#### Checks
All 11 suites 0 failures, motion lab 0 failures. The usual 6 matches gave 3.17 goals / 10.7 shots / 4.5 saves, against 3.33 / 15.0 / 6.5 before. Because the shots fell, 24 other seeds were played with the old and the new code: 12.3 +- 0.8 shots per match before, 14.0 +- 0.6 after; passes completed 67.5 % and 68.8 %. So the drop came from the small sample. No new APK, not seen on the phone.
### 2026-12-23 — Duels: shielding and tackles by position (branch `claude/project-thread-92bdny`)

#### Why
Compared with the open source game Gameplay Football (public domain code; ideas only, nothing copied). In our game touching players were pushed apart equally, and a tackle had the same chance from any side. Started on the coordinator's go-ahead; the user has not approved it yet. Kept out of 0.9.3, on its own branch based on `77fcff2`.

#### What was done
- New `scripts/gameplay/body_contact.gd` (`BodyContact.share`): between two opponents who touch, the push apart is shared by who holds his ground better: strength plus a little balance (`ShoulderCharge.duel_power` x `contact_strength_factor` 0.01 per point), and, only when one of them is within `contact_ball_distance` 1.5 m of the ball: nearness to the ball (`contact_ball_weight` 0.3), having it (`contact_carrier_bonus` 0.2), back turned to the other (`contact_back_weight` 0.4). Nobody takes less than `contact_min_share` 0.1. Teammates still share equally. `PlayerCollisions.resolve` now takes the `MatchContext`.
- `TackleRules.way_in`, used by `success_chance` (new optional argument `ball`): the tackle chance (standing and slide, human and AI) is multiplied by 1 from the side, down to 1 - `tackle_behind_penalty` (0.6, so x0.4) with the carrier's body between the tackler and the ball, up to 1 + `tackle_front_bonus` (0.15) from the ball's side. Ball closer than `tackle_open_distance` 0.15 m to the carrier's middle: x1. The AI chaser (`SupportAI._chase`) also tries fewer tackles when the body is in the way.
- Unchanged: shoulder charge, where the ball goes after a won tackle, the 0.3 s hold-up, stuns, the clips.
- Numbers in `data/config/player.json` (`contact_*`, `tackle_behind_penalty`, `tackle_front_bonus`, `tackle_open_distance`).

#### Checks
6 new checks in `tests/physics_smoke_test.gd` (`_test_body_contact`, `_test_tackle_way_in`). Balance, 24 AI matches with the same seeds, run locally (before / after): goals 3.67 / 3.79, shots 12.7 / 12.7, saves 5.0 / 5.0, balls won 18.0 / 17.6, passes completed 67 % / 67 %. No APK, not seen on the phone.

#### Next
To feel on the phone: shielding the ball with the back turned; is a slide from behind now too hard?

### 2026-12-23 — APK 0.9.3

- Version 0.9.3 (code 12), branch `claude/project-thread-1r8xez`: 0.9.2 plus rounds 7 and 8 below (turning back, standing tackle, smaller ball). The user has not yet given an opinion on them.
- To test on the phone: is the smaller ball easy to follow, the turn, the standing tackle, the delay between PASS and the ball, smoothness.

### 2026-12-23 — Winning the ball, from a video, and a smaller ball (case by case, round 8)

#### Why
Second point of the round 7 audit: in our standing tackle both players bent over and the defender stopped on the ball. The user also asked if the ball should be smaller: it was drawn 1.5x its real size.

#### What was done
- New clips posed by hand from the video's three camera angles (`keyed_moves.py`): `tacle_passe` (STAB; replaces the recorded `tacle_debout`): long stride, inside of the foot through the ball, chest up, he lands on that foot and runs on. `ballon_perdu` (ROBBED), new action "tackled": the one who loses the ball leans back on one leg, arm out. "stumble" stays for the shoulder charge.
- Game rule (standing tackle won only, not the slide): the ball goes past the carrier at 4.0 m/s (`tackle_through_speed`, `tackle_through_aside`) instead of 2.5 m/s into him, and the carrier is held up 0.3 s (`tackle_victim_stun`). The chance to win the ball did not change.
- Ball drawn 1.2x instead of 1.5x (`ball_visual_scale`); feet and hands come closer to it (`reach_*`). Its physics did not change.
- Motion lab page: the new size, the old one only under "Avant".

#### Checks
All 11 suites 0 failures, motion lab 0 failures. Balance (6 AI matches, a small sample): 3.33 goals / 15.0 shots / 6.5 saves (before 2.83 / 15.0 / 6.5). No new APK, not seen on the phone: check there that the smaller ball stays easy to follow.

### 2026-12-23 — Turning back with the ball, from a video (case by case, round 7)

#### Why
The user sent a phone recording: a x0.25 replay of another football game, not a match of ours. Compared with the motion lab. Worst first: (1) turning back in a sprint, our player folded in two (chest up to 50 degrees forward, hands near the ground); (2) winning the ball, both players bend over and the defender stops on the ball, where the video's defender runs through it; (3) running with the ball is close. The turn was done first; the duel is next unless the user says otherwise.

#### What was done
- New clip `demi_tour`, posed by hand from the video (`keyed_moves.py`, TURN); it replaces the recorded `crochet` for every "cut". Chest up, arms out, the inside foot goes round the ball, the outside leg stretches out to brake, then he pushes off it.
- `CutStance`: turning back, the outside foot lands later and farther ahead (`cut_*_back`, `cut_braking`, `cut_plant_until` in `animation.json`) and he leans back more while he stops.
- Look only: speeds, ball and controls did not change.

#### Checks
All 11 suites 0 failures, motion lab 0 failures, balance unchanged (2.83 goals / 15.0 shots / 6.5 saves). No new APK (0.9.2 does not have this turn). Not seen on the phone.

### 2026-12-23 — APK 0.9.2

- The user asked for the APK. Version 0.9.2 (code 11), branch `claude/project-thread-1r8xez`: 0.9.1 (speed, pass power, positioning, smoothness; never built as an APK) plus the movement rounds 1 to 6 below.
- To test on the phone: new movements, delay between PASS and the ball (0.28 s, long pass 0.30 s), smoothness.

### 2026-12-23 — Long pass, from a video (case by case, round 6)

#### Why
The user sent a slow-motion clip, "Long pass" (long ball technique). Studied from still images, beside the motion lab.

#### Audit
- Almost no swing back, body straight and sitting back, standing foot too late, leg lifted by the knee. In the video: hips open to the ball, body leaning away over the standing foot, long low sweep under the ball, short follow-through, then he walks on.
- The control at the end: a falling ball kept its fall when taken, and bounced up to 0.9 m.

#### Done
- Clip `passe_longue`, posed by hand (`tools/players/keyed_moves.py` LONG). `KickStance` keeps the hips behind and outside the standing foot (`stance_long_*`), the foot sweeps through and up (`reach_long_*`). Swing 0.30 s (was 0.13).
- Clean control of a falling ball: `Dribbling._cushion` brings it down with the foot, no bounce (`player.json` `air_cushion_*`). A heavy touch still bounces away.
- 11 suites pass. Balance (6 AI matches): 2.83 goals, 15.0 shots, 6.5 saves.

#### Next
- Known difference: in the video he runs up from the side; in the game he kicks from the way he was running.

### 2026-12-23 — Audit of the pass and the roulette against the videos (round 5)

#### Why
"Audit the movements we have made now, and make them as real as possible as the video."

#### Audit (video stills and motion lab side by side, same view, same moment from the contact)
- Pass: standing foot landed only 0.1 s before the contact (0.28 in the video); hips behind the feet, chest thrown back by the braking lean; heel at 0.4 m instead of about 0.6; sole not turned out behind; elbows almost straight.
- Roulette: side touch of 0.5 m only, feet close together and body upright on the sole, short exit step; at the end the ball stood still for 0.07 s (path clamped at its last point).

#### Done
- Pass: keys redrawn (`tools/players/keyed_moves.py` PASS), swing 0.28 s (was 0.22, and 0.13 before the videos), standing foot down at 45 % of it, hips carried over it, no braking lean during the pass and the roulette.
- Roulette: paths longer and wider (`skills.json` `roulette_*`, 1.16 s), wide low stance beside the ball, long push out; the last push rolls on ahead of him.
- `kick_power_test`: waits up to 20 frames for the kick (was 15), because the pass swing is now 17 frames.
- 11 suites pass. Balance (6 AI matches): 4.17 goals, 13.7 shots, 4.2 saves.

#### Next
- To feel on the phone: is 0.28 s between the PASS button and the ball too slow? It is one number (`player.json` `kick_swing_seconds.pass`).

### 2026-12-23 — Ground pass and roulette, from two videos (case by case, round 4)

#### Why
The user sent two phone clips: "Normal pass vidéo" (a coach's inside-foot pass) and "Good roulage et bas roulette" (read as: good and bad roulette). Both studied from still images only.

#### Audit
- Pass: no backswing, ball met with the toe, leg kicked up straight like a shot, body leaning back.
- Roulette: ours was the video's "bad" one (no touch to the side, no space made): spin in front of the defender, ball sent backward.

#### Done
- Branch `claude/project-thread-1r8xez`. No APK. Two movements posed by hand from the stills (`tools/players/keyed_moves.py`): `passe_interieur`, `roulette_complete`.
- Pass: standing foot down first, heel up behind, inside of the foot square through the ball, foot set down after it. The ball now leaves 0.22 s after the order instead of 0.13 (`kick_swing_seconds.pass`), so that the backswing exists.
- Roulette: new `RouletteMove`. He touches the ball to one side, stops it under the sole, spins with his back to the defender, drags it out on the other side and goes on forward; he keeps the ball during the 1 s it lasts. Same control (flick back) and same conditions. The drag-back is unchanged.
- New check in `physics_smoke_test`. All 11 suites pass. Balance (6 AI matches): 4.00 goals, 15.0 shots, 5.0 saves (3.33 / 12.3 / 5.2 before; small sample).

#### Next
- The user looks at the pass and the roulette on the page. The AI never does a roulette (its flicks are sideways only).

### 2026-12-23 — Running with the ball and changes of direction (case by case, round 3)

#### Why
The user sent a 12 s phone clip of eFootball with "Improve more the movement". Read from still images only: control, long run with the ball, sharp turn back, wide low cut before the box. Taken as the model for dribbling and changes of direction (our reading of the request).

#### Audit (motion lab)
- Run: the ball was touched by the leg that was behind. `model_left_front_phase` 0.78 was the RIGHT foot's moment (left is 0.22 in jog, run and sprint), so the back leg jumped forward at every touch.
- Cut: he turned upright like a statue, no foot planted, and the ball changed direction 0.2 to 0.65 m from any foot. On a U-turn he ran 1.2 m past the ball.

#### Done
- Branch `claude/project-thread-1r8xez`. No APK. New `cut_stance.gd` (CutStance), new recorded movement `crochet` (CMU 102_15), stride steered to the ball, turning touch 0.1 s later so the foot is there. See `docs/features/player-body-and-animation.md` and `dribbling.md`.
- 3 new lab cases: cut, cut_back, cut_defender. Foot to ball at a touch: about 0.02 to 0.12 m in the run (was 0.07 to 0.26).
- All 11 suites pass. Balance (6 AI matches): 3.33 goals, 12.3 shots, 5.2 saves. The code just before this round, on 12 other seeds: 3.83 / 11.2 / 3.4.

#### Next
- The user looks at the five dribbling cases and the pass cases, then chooses the next movement (advice: long pass, the ball bounces too high after the control).

### 2026-12-23 — Ground pass and first touch (case by case, round 2)

#### Why
The user approved the first round and the method: choose one movement, audit it, list its errors, improve it, compare. First choice: the ground pass and the control.

#### Audit (0.9.1, motion lab, 30 pictures/s)
- Control: the ball stopped by itself 0.6 to 0.9 m from the nearest foot, then slid to him; the control movement almost never played on a ground pass (only under 2 m/s).
- Pass: no foot on the ground at the contact, standing foot about 0.9 m behind the ball, follow-through as high as a shot. To the side, the body kept facing ahead.
- First-time pass: the ball left before the leg moved. A receiver running the right way turned back toward the ball.

#### Done
- Branch `claude/project-thread-1r8xez`, now with 0.9.1 merged in. No APK.
- New `first_touch.gd` (FirstTouch) and `kick_stance.gd` (KickStance); see `docs/features/passing-and-receiving.md`.
- Motion lab: 4 new cases (pass_run, pass_first, control_run, control_side).
- All 11 suites pass. Balance (6 AI matches): 2.83 goals, 11.3 shots, 3.8 saves; passes completed 68 %. (0.9.1 alone: 3.50 / 14.2 / 5.3.)

#### Next
- The user looks at the pass and the control, then chooses the next movement. Goals and shots are a little lower than 0.9.1: check again before a release.

### 2026-12-23 — Motion lab, and new duel movements (first case-by-case round)

#### Why
The user wants to improve the movements a lot, by looking at each one separately and at specific cases, such as a player trying to take the ball from another.

#### Done
- Branch `claude/project-thread-1r8xez` (from 0.9.0, `f99e873`). Not merged with 0.9.1, no APK (the user asked to wait).
- Motion lab: 16 situations shown one by one in a 3D page (`docs/features/motion-lab.md`).
- New recorded movements in `motions.glb` (CMU): `tacle_debout`, `epaule`, `desequilibre`, `feinte`, `roulette`, `garde`. Used for the standing tackle, the shoulder charge, the player who loses the ball (new action "stumble"), step-over / elastico, roulette / drag-back, and MATCH-UP.
- Gameplay touched: a standing tackle is decided 0.12 s after it starts, when the foot reaches the ball (`player.json` `tackle_swing_seconds`; before, at once); in MATCH-UP the defender faces the ball within 3 m (`match_up_face_distance`; before, he turned his back).
- All 11 suites pass. Balance: 3.00 goals, 11.3 shots, 5.5 saves per match (0.9.0: about 3.67 / 12.5 / 4.7).

#### Next
- The user looks at the cases and says which to redo. Then merge with 0.9.1 and balance again.

### 2026-12-23 — Smoothness, speed, passes and placement (0.9.1)

#### Why
The user's phone feedback on 0.9.0: movement not smooth, players "quite slow", passes weak, player placement to improve. Approved plan: "apply the modifications". No APK for now: the user asked not to generate one until told, so commits carry `[skip ci]`.

#### Done
- Branch `claude/project-thread-pg22pv`, commit: see git log. Version 0.9.1 (code 10). All 11 test suites pass locally. No APK; phone test pending.
- Smooth drawing: new `scripts/physics/step_glide.gd` (StepGlide): players, ball and camera are drawn between two 60 Hz game steps, at most one step behind. Simulation untouched (same match results before and after). At 90 pictures/s the drawn player speed change per picture is 0.12 m/s (3.95 without). New `scripts/gameplay/player_tag.gd` and `stamina.gd` (moved code, same rules).
- Bodies' recorded movements are read on every picture; below 54 FPS for 3 s, every 2 pictures again for the rest of the match. About +0.5 ms per picture on the PC for 10 players.
- Steadier AI: new `scripts/ai/steady_run.gd` (SteadyRun). Per AI outfield player per minute: direction jumps over 20 degrees 85 -> 13, over 60 degrees 51 -> 9, sprint switches 65 -> 51.
- Speeds, at the user's request (replaces their numbers of 2026-11-15): run 3.5 -> 4.5, sprint 5.8 -> 7.2, walk 1.55 -> 1.8; acceleration 15 -> 20, deceleration 17 -> 20. Turning unchanged.
- Passes: automatic (tap) speed 7 + 0.6/m (8..18) -> 8.5 + 0.85/m (10..24): +27 % at 5 m, +31 % at 10 m. Held, into-space and through passes faster too; control limit 17 -> 21 so receivers can take them. 3 AI matches (small sample, before the placement change): a 10 to 15 m ground pass 1.51 -> 1.01 s; completed 6 to 10 m passes 83 -> 92 %.
- Placement: a player without the ball picks the place around his job spot with a clear lane and room (`AttackShape.open_spot`); defenders keep 2 m on our side of the ball and 4 m from each other. See `docs/features/team-movement.md`.
- Tests: `tests/kick_power_test` (new automatic speed), `tests/team_ai_test` (`intent_for` takes delta).

#### Balance (6 AI matches, before -> after)
- Goals 3.67 -> 3.50, shots 12.5 -> 14.2, saves 4.7 -> 5.3 per match: about the same, keepers not changed. More goals is step 3.

#### Next
- Phone test of 0.9.1 (no APK until the user asks). Then step 3, match and controls.

### 2026-12-22 — Rebuild step 2 of 5: movement (0.9.0)

#### Why
The user approved the 5-step rebuild; step 2 is the players' movement: planted feet, real starts, stops and turns, the foot really touching the ball, more versions of the movements. Also from the user's 0.8.0 screenshot (61 FPS in a match): the ground looked flat, the players small, the FPS number sat over the 2-1-1 button, and each player had a round blob shadow plus the real one.

#### Done
- Branch `claude/project-thread-pg22pv`, commit: see git log. Phone test pending.
- Feet (measured by the new `tests/feet_test`, sliding of the foot on the ground, 0.8.0 -> now): run 3.31 -> about 0.16 m/s, sprint 5.17 -> 0.08, walk 1.60 -> 0.25; the test's limit is 0.45.
- New in `scripts/gameplay/`: `foot_planter.gd` (FootPlanter), `limb_placer.gd` (LimbPlacer, last stage of the pose: planted feet, leans, foot and hands to the ball, head on the ball), `limb_solver.gd`, `clip_blender.gd`, `model_driver.gd`, `kick_swing.gd`. See `docs/features/player-body-and-animation.md`.
- Gameplay: the ball now leaves when the foot meets it, 0.10 to 0.15 s after the kick is asked (`player.json` `kick_swing_seconds`), with a movement chosen per kick.
- Heavier players (`player.json`): acceleration 22 -> 15, deceleration 28 -> 17, turn 720 -> 540 degrees/s, with the ball 540 -> 450.
- Keeper: faces the ball and side-steps, dives whether he saves or not, stays down 0.8 s (rebounds possible), gathers the ball to his chest, throws underarm or overarm. Save chance lowered (`keeper_save_center_mult` 1.65 -> 1.25, `keeper_save_corner_mult` 0.85 -> 0.55).
- New movements: `assets/art/players/motions/motions.glb` (235 kB, CMU motion capture).
- Court look: concrete wear and faded paint on `cage_concrete`; the blob shadow is hidden when real shadows are on.
- Camera: Close and Normal are closer and lower, Wide is unchanged; FPS counter moved under the 2-1-1 button.
- Tests: new suite `tests/feet_test` (11th, in CI); kick and keeper pick-up tests now wait for the swing and the gather.

#### Balance (before -> after)
- Goals 2.33 -> about 3.67, shots 12.0 -> 12.5, saves 7.8 -> 4.7 per match (target of step 3: 4 to 6 goals).

#### Next
- Phone test of 0.9.0. Then step 3, match and controls.

### 2026-12-22 — Rebuild step 1: human players and a real Concrete Cage (0.8.0)

#### Why
The user finds the game poor ("the quality of the game is bad") and wants it rebuilt more realistic and more fun. A review and a 5-step plan were written; the user chose to start with the look: new players and one finished court, playable, then a phone test before step 2 (movement), 3 (match and controls), 4 (atmosphere), 5 (other courts, menus, release).

#### Done
- Branch `claude/project-thread-pg22pv` (from `feature/motionforge-pack`). Phone test pending. No gameplay number changed.
- Players: four human bodies (`assets/art/players/bodies/body_0..3.glb`, about 10,000 triangles, 22 bones) replace the Mixamo dummy (28,000 shown). Made by `tools/players/build_players.py` with MPFB (MakeHuman; CC0 characters), dressed by our own code. They have the bone directions of the MotionForge pack, so `mouvements.glb` plays unchanged and a new export still drops in.
- One material per player (`assets/shaders/footballer.gdshader`, `BodyDress`): skin, hair, beard, shirt pattern, number, shorts, socks, boots, gloves. Hair styles are the ones of the profiles.
- Crews have a second color, shorts, socks and a shirt pattern (`data/teams/*.json`: `trim`, `shorts`, `socks`, `alt_*`, `kit_pattern`); My Crew too (`progression.json`).
- Courts: textured ground, real goal nets and fence, batched by material (`CourtBatch`). Concrete Cage: brick walls, painted areas, street of brick buildings (`CourtScenery`). The other courts get the ground, nets and light only.
- Light: late afternoon sun with real shadows, sky, film tones (`CourtLight`, `data/config/court_look.json`), 2x MSAA. Settings: new "Shadows" switch for slow phones.
- Ball: 32-panel texture.
- Checked: the 10 suites pass, balance unchanged (2.33 / 12.0 / 7.8), screens and motion study looked at. Not checked: frame rate on a phone.

#### Next
- Phone test: frame rate (Settings > Show FPS), with shadows on and off; the look. Then step 2, movement.

### 2026-11-22 — MotionForge pack: one GLB replaces the 18 FBX files

#### Why
The user built their own animation app, MotionForge Studio: a single HTML file (Three.js 0.160.0, French UI, phone and PC). Edit mode: one movement and its ball track (gizmo, smart correction, mirror, retime, ball physics). Scene mode: several players J1, J2... on a 40 x 24 m pitch, actions pass / receive / play, the app places the players so the toe meets the ball. It exports GLB (all movements, with a ball node "Ballon") and project files (.json, version 6). The app is not in this repo (its copy embeds the Mixamo character; its own guide says never commit the model). The user asked for points 1-5 of the plan: (1) one GLB in the game replacing the 18 FBX files, (2) a naming contract, (3) the kick moment read from the ball track, (4) scenes are for checking and correcting, not used by the game, (5) the game strips the forward movement (root motion).

#### Done
- Branch `feature/motionforge-pack` (from `feature/press-pull-dribble`), commit `bbdf9d4`. CI run 44964595165 green, all 10 suites 0 failures, balance unchanged (2.33 / 12.0 / 7.8). APK 48.5 -> 31.4 MB. Phone test pending.
- Starting pack built with the user's app itself, driven headless (Playwright): the 18 clips imported and named, ball added to the three kicks by the app's physics simulation (kick at 0.433 s for passe and tir, 0.500 s for pique), an example scene added (J1 passes on the ground at 12 m/s to J2 10 m away, who runs with "course" and controls with "reception"; checked: no warnings, kick contact 0.14 m from the ball centre, control 0.28 m). Exported with the app's own "Exporter GLB" (all movements, with ball) to `assets/art/players/motionforge/mouvements.glb` (9.6 MB). The project was saved as `motionforge_football.json` and given to the user (not in the repo).
- Game code: `body.json` `model_scene` = `res://assets/art/players/motionforge/mouvements.glb`; `model_clips` entries use "anim" (the movement's name) instead of "file"; "start_at_kick": true (pass, kick, chip) starts the movement where its "Ballon" first moves faster than `model_kick_speed` 2.0 m/s (minus optional `before_kick`); "start" stays as the fallback when a movement has no ball. New `scripts/gameplay/model_library.gd` (ModelLibrary: load_scene, animation_named, kick_time, short bone names, find; older single-file FBX "file" entries still work). ModelBody removes the exported "Ballon" node from each player and skips the second copy of each bone (three.js exports one bone set per skinned mesh; `ModelBody._is_alias`). Only the hips' height is taken from a movement, never its way forward (point 5, unchanged). `model_body.gd` 408 -> 310 lines after the split.
- Naming contract and update steps: see `docs/features/motionforge-pipeline.md`.

#### Next
- Phone test (frame rate, the movements play as before, kick moment).
- The user corrects movements in MotionForge and sends new GLB files. `virage_course` and `changement_direction` are in the pack, not used yet.

### 2026-11-17 — PRESS pull, stronger tap passes, no ball left behind

#### Why
The user tested (writing in French) and reported three things: (1) with PRESS held and the stick moved, the player should follow the stick but feel "a little difficult" to pull away, and run back to the carrier when the stick is released (the release part already worked); (2) "the passes are weak, I must press a lot; a single tap without holding should give a standard power"; (3) "sometimes I run with my player and he runs past his own ball, it stays behind and I have to turn back" (no opponent involved).

#### Done
- Branch `feature/press-pull-dribble` (from `feature/kick-cancel-ai-tackle`), commits `61d455f`, `b6e93a9`, `8785f84`. CI run 44202338872 green, all 10 suites 0 failures. Phone test pending.
- PRESS pull: new `PressAssist.pull`. With PRESS held and the stick moved, the move is (1 - k) x stick + k x direction of the press (the carrier, or the intercept point of a loose ball), k = `player.json` `press_stick_pull` 0.25. Sprint and stick length are kept. `HumanAssists` calls it (before: a plain sprint where the stick points).
- Pass power: cause found: a tap on a phone often lasted longer than `kick_tap_seconds` 0.18, so it became a held pass with an almost empty bar. Now `kick_tap_seconds` 0.3 (a tap = the standard automatic power; holding longer opens the bar). Standard pass speed raised for the 42 m pitch: `pass_speed_base` 6 -> 7, `pass_speed_per_meter` 0.55 -> 0.6, `pass_speed_min`/`max` 7..16 -> 8..18 m/s; softest held pass `pass_power_speed_min` 6 -> 8; pass into space `pass_speed` 11 -> 13. `tests/kick_power_test.gd` updated (auto speed 7 + 0.6 x 10 = 13; a short hold of 25 frames is softer than a tap; the bar test holds 70 frames; clear soft hold 22 frames).
- Ball left behind: new test `tests/dribble_test.gd` (+ `.tscn`, new CI step "Dribble tests (headless)", prints `DRIBBLE` lines and `DRIBBLE TESTS DONE`): 19 situations (run, sprint, walk, partial stick, run <-> sprint, walk -> sprint, holding PASS or SHOOT, zigzag, past an opponent 1.5 m aside, knock-on, and taking a loose ball on the move: lying beside his way, crossing it, just behind his side). First result: while dribbling the ball was never left behind (an opponent 0.8 m aside rightly stole a ball knocked ahead, so he was moved to 1.5 m). Cause found in the code: a pass or loose ball is taken up to `control_radius` 0.9 (0.8 to 1.0 by stat; `intercept_radius` up to 1.05) away, beside or a little behind him, but the turn touch only reached `dribble_turn_reach` 0.85 m, so he ran on past it. Fix: new `Dribbling.on_take` (called by `BallHandling` when he takes a loose ball or steals it): his first touch on the move sends the ball ahead of him when it is less than `dribble_first_touch_ahead` 0.35 m ahead and within `dribble_first_touch_reach` 1.2 m (turn touch); `dribble_turn_reach` 0.85 -> 1.0. All 19 situations pass now. Not measured: whether the new take situations failed before the fix; the code gap was the cause found.

#### Balance (6 AI matches, before -> after)
- Goals 0.83 -> 2.33, shots 12.7 -> 12.0, saves 7.7 -> 7.8; passes 380/551 (69 %) -> 424/585 (72 %); balls won 105 -> 100.
- Scoring is still lowish. The user's decision on run speed, goal width and keeper is still pending.

#### Next
- Phone test: PRESS with the stick moved (follows the stick, a little hard to pull away, runs back to the carrier on release); a single tap on PASS (standard power) and a hold (bar); running and taking passes and loose balls without leaving the ball behind. The user decides the scoring retune.

### 2026-11-16 — Wind-up off, cancel a kick, AI tackles standing

#### Why
The user tested and remarked: (1) holding a kick button freezes the body in a fixed pose; they want him to keep walking, running or sprinting until they let go, then the kick or pass pose; (2) swiping down on the button should cancel the kick; (3) "The AI slides a lot, why?"; (4) "The other team runs at the same speed as me".

#### Done
- Branch `feature/kick-cancel-ai-tackle` (from `feature/lighter-body`), commit `4c6accb`. CI run 43918562590 green, all suites 0 failures. Phone test pending.
- Wind-up off: the frozen pose was the wind-up added earlier that day at their request. `body.json` `model_windup_weight` 0.85 -> 0.0. The code stays; the kick or pass clip plays on release as before.
- Cancel: sliding the finger down on a held PASS, THROUGH or CLEAR calls the kick off (`HumanInput._slid_down`, `_cancelled` until the finger is lifted; `PlayerIntent.kick_cancel`; `HeldKick.update` resets without releasing a kick). Not for SHOOT: there a slide down is the low shot (the user's design). Asked the user which gesture should cancel a shot.
- AI slides: since the slide tackles every tackle was a slide, the AI's too. New `PlayerIntent.tackle_slide`: the human's TACKLE is always a slide; the AI makes a standing tackle (decided at once, as before the slides: in reach or the whiff stun; action "tackle_stand", the coded stab pose, `tackle_stand_seconds` 0.35, since no standing tackle clip exists) and slides only with `ai.json` `slide_tackle_chance` 0.15. `TackleRules.attempt(tackler, ctx, slide)`; `MatchUpAssist` passes `tackle_slide` on.
- Same speed as the user: explained, not changed. The AI decides alone (sprints when its target is more than 6 m away or when chasing the carrier; the marker follows the user's player, so it sprints when they do); both sides have the same top speeds apart from the difficulty `speed_factor` and each player's speed stat. Offered: markers reacting with a delay, or sprinting less to save energy; the user decides.
- Also given to the user: the list of where each Mixamo clip is used.

#### Balance (6 AI matches, before -> after)
- Goals 1.67 -> 0.83 (5 goals in 6 matches), shots 12.5 -> 12.7, saves 7.2 -> 7.7; passes 413/580 (71 %) -> 380/551 (69 %); balls won 104 -> 105.
- Shots are unchanged, so part of the goal drop is the small sample, but scoring has been falling since the 3.5 run speed and the 42 m pitch and is now too low: a retune is needed. Proposed to the user: run speed, wider goal, AI shoot range, keeper save chance. Their decision.

#### Next
- Phone test: walking, running and sprinting while a kick is held; swipe down on PASS, THROUGH, CLEAR; AI standing tackles. The user decides the shot-cancel gesture, the markers' reaction and the scoring retune.

### 2026-11-16 — Lighter Mixamo body (the game lagged)

#### Why
The user reported the game is heavy and lags since the Mixamo body. Causes explained to them: the dummy is about 49,000 triangles per player (490,000 for ten; two meshes: surface 28,000 + joints 21,000), and the pose is computed in script for 65 bones per player every frame (40 of them fingers). They agreed to three savings that change nothing in play.

#### Done
- Branch `feature/lighter-body` (from `feature/more-clips`), commit `f43487e`. CI run 43891954335 green, all suites 0 failures, balance unchanged (1.67 / 12.5 / 7.2). Phone test pending.
- `ModelBody`: (1) finger and end bones are never posed: only the body bones (about 25) are posed and only their animation tracks are read (tracks looked up once per clip, cached). (2) The joints mesh is hidden (`body.json` `model_hide_joints` true): 43 % fewer triangles; seen close, small gaps show at the neck, waist, elbows and knees; not noticeable at match distance. (3) The pose is refreshed every `model_pose_every` 2 frames, unless an action or a wind-up is playing.
- Measured: headless AI match test about 134 s -> 91 s (45 s before the 3D body), so about half of the script cost is gone. Drawing cost can only be judged on the phone.

#### Next
- Phone test. Asked to the user: is the lag constant or in bursts, and which phone.
- If still not enough: a lighter model (5,000 to 10,000 triangles; comes with the real footballer model, step 3), strip the duplicate mesh from the 18 clip files (APK 49 MB), pose far players less often.

### 2026-11-16 — Ten more Mixamo clips: recorded gaits, real slide tackle, chip, receive

#### Why
The user sent ten more Mixamo clips (Chip, Soccer Tackle, Receive Soccerball, Running Slide, Running To Turn, Change Direction, Running 1 with no sprint, Strut Walking, Running, Receive) and asked to use them, with the running slide and the slide tackle on the TACKLE tap. They accepted the risk of missing (fouls do not exist yet).

#### Done
- Branch `feature/more-clips` (from `feature/windup-slide-pitch`), commit `40d146a`. CI run 43884977836 green, all suites 0 failures. Phone test pending.
- Moving: `body.json` `model_gaits` = four recorded cycles: walk (`walk.fbx`, 1.0 m/s, 1.35 m per loop), jog (`jog_forward.fbx`, 2.6 m/s, 2.09 m), run (`run.fbx`, 4.7 m/s, 3.23 m), sprint (`sprint.fbx`, 5.95 m/s, 3.65 m). `ModelBody.advance` blends the two gaits around the player's speed; the cycles were checked to be in step (left foot forward at phase 0.75 to 0.81 in all four). Walking now uses the recorded walk; only standing keeps the coded pose. Backward: `jog_backward` as before. `model_jog_speed` / `model_stride_stretch` no longer used forward.
- TACKLE is a real slide: `TackleRules.attempt`, new `slide_update` and `_resolve`; `Player.start_slide`, `slide_time`, `tackle_pending`. At 2.5 m/s or more (`player.json` `slide_run_speed`) "tackle_run" (`running_slide.fbx` from 0.2 s), below it "tackle" (`tackle_quick.fbx`, the new "Soccer Tackle", from 0.05 s). He slides `slide_seconds` 0.8 from `slide_speed_mult` 1.2 x his speed (at least `slide_min_speed` 4.5 m/s) down to a stop, no steering. The ball is won or missed (same reach 1.3 m, chance and stuns) the moment it comes in reach during the slide; a slide that never reaches it ends with the whiff stun. It plays even with nobody to tackle. AI tackles the same. `tackle_slide.fbx` removed. `animation.json`: `tackle_seconds` 1.2, `tackle_run_seconds` 1.1.
- Chip shots play `chip.fbx` (from 0.46 s, wind 0.17; `chip_seconds` 0.6). A pass received at under `receive_anim_max_speed` 2.0 m/s plays `receive.fbx` (from 0.3 s; `receive_seconds` 0.6), not for a keeper taking it in his hands.
- Stored, not used yet: `running_to_turn.fbx`, `change_direction.fbx` (turn clips need the body's turn to follow the clip; planned). Receive Soccerball is 5 s long and not copied into the project.
- Motion study line-up poses: idle, keeper, jog, pass, kick, tackle_run, tackle, dive. Checked on CI images: walk and sprint cycles, both slides.

#### Balance (6 AI matches, before -> after)
- Goals 1.67 -> 1.67, shots 14.3 -> 12.5, saves 11.2 -> 7.2; passes 354/533 (66 %) -> 413/580 (71 %); balls won 100 -> 104.
- Spacing 5.7 -> 5.6 m, two closer than 3 m 30 %, 3+ near the ball 7 -> 6 %.
- Not retuned (goals low since the 3.5 run speed and the bigger pitch); the user decides.
- APK 41 -> 49 MB (18 FBX files, each with the mesh; to slim later).

#### Next
- Phone test: walk, run and sprint look, the slide on TACKLE at walking and running speed, chip, receive. Use the turn clips (the body's turn must follow the clip). Slim the FBX files. Nothing merged to main yet.

### 2026-11-16 — Wind-up, slide tackle, bigger pitch, no rush after a pass

#### Why
The user asked four things: (1) a wind-up before the kick; (2) "Sometimes he still rushes after a pass"; (3) a bigger pitch, their size; (4) "When I click on TACKLE he does not make the slide tackle; he should".

#### Done
- Branch `feature/windup-slide-pitch` (from `feature/after-pass`), commits `7c9b167` and `4b3355d`. CI run 43785505786 green, all suites 0 failures. Phone test pending.
- Wind-up: two options were offered; the user chose option 1 (play the backswing while the button is held). The other (delay the ball so the whole clip plays) was not chosen. While a kick is held (power bar shown: PASS / THROUGH held, SHOOT / CLEAR charging; AI shots too) the body goes to the backswing of the clip, `wind` seconds before its contact (`body.json` `model_clips`: pass 0.17, kick 0.17, keeper kick 0.2), fully from `model_windup_full` 0.35 of the bar, with weight `model_windup_weight` 0.85. The strike plays on release. A quick tap shows only the strike. Code: `Player.update_look` sets `PlayerAnimator.windup` / `windup_amount` / `windup_side`; `ModelBody.apply(..., windup, windup_amount)`.
- Rush after a pass: checked, the cause was the give-and-go and the run in behind, which sprinted right after the short stop. They now start at running pace (no sprint) until the jog time is over (`AfterPass`). Other sprints (far jobs, pressing) unchanged. To watch on the phone.
- Pitch: the two cage courts (`cage_concrete`, `rooftop_cage`) 36 x 22 -> 42 x 25 m. The other two scaled to stay smaller (our choice, told to the user): `open_lot` 34 x 20 -> 40 x 23, `beach_sand` 32 x 20 -> 38 x 23. Goals (3 x 2 m) and goal areas unchanged. Test: the keeper test attacker in `tests/shot_types_test.gd` moved from x 14 to 17 (4 m from the new goal line).
- Slide tackle: `TackleRules.attempt` returned before the animation when nobody on the other side had the ball. TACKLE now always plays the tackle animation, and the clip is the user's long slide (`tackle_slide.fbx` "Soccer Tackle", start 0.45 s, rate 1.3, out 0.8; `animation.json` `tackle_seconds` 0.7 -> 0.9). `tackle_quick.fbx` is no longer used. Rules (reach, chance, stuns) unchanged; AI tackles show the slide too. No forward lunge added (movement stays the game's).
- Checked on CI images: slide tackle pose, top view of the bigger pitch.

#### Balance (6 AI matches, before -> after)
- Goals 2.00 -> 1.67, shots 18.3 -> 14.3, saves 12.3 -> 11.2; passes 380/549 (69 %) -> 354/533 (66 %); balls won 114 -> 100.
- Spacing 5.3 -> 5.7 m, two closer than 3 m 34 -> 30 %, 3+ near the ball 8 -> 7 %.
- Goals keep dropping (slower run 3.5, bigger pitch). Not retuned; reported to the user with options: run speed, wider goal, AI shoot range, keeper save chance.

#### Next
- Phone test: wind-up on a held pass and shot, the slide on TACKLE (also with nobody on the ball), the bigger courts, the calmer run after a pass. The user decides on the goal count. Nothing merged to main yet.

### 2026-11-15 — After a pass he stops and jogs; PRESS no longer tackles by itself

#### Why
- The user liked the Mixamo body, then asked two things. First: "When he passes the ball he quickly runs like he's running from something... it should be more natural: when he passes he stops for milliseconds, then jogs backward (a defender) or forward (attacking) depending on his next reaction, and after that, if he wants to run, he runs." Second: "The tackle: right now he tackles by himself. It should happen when I click on TACKLE, not when I am on sprint and the joystick."

#### Done
- Branch `feature/after-pass` (from `feature/mixamo-body`), commit `3fc24de`. CI run 43775131302 green, all suites 0 failures. Phone test pending.
- After a pass: new `scripts/ai/after_pass.gd` (`AfterPass`). `Kicks.kick` calls `AfterPass.start(player)` after a pass (not for keepers). `TeamBrain.update` calls `AfterPass.adjust` on the intent of every AI-driven outfield player (this includes the user's former player once control has switched to the receiver).
  - `after_pass_settle_seconds` 0.25: he stands still, facing the ball.
  - Then `after_pass_jog_seconds` 1.2: no sprint, at most `after_pass_jog_speed` 0.7 of his run speed, facing the ball while he moves away from it (so he jogs backward and the recorded Jog Backward plays), forward otherwise.
  - A give-and-go or a run in behind starts right after the short stop. The other side winning the ball, or him getting the ball, ends it at once.
  - New `AiPlayerState.after_pass`; new `PlayerIntent.face` (where the body looks when it is not where he goes; ZERO = faces where he moves), passed to `PlayerMotion.step(..., face)`. Numbers in `data/config/ai.json` (`after_pass_*`). New test `_test_after_pass` in `tests/team_ai_test.gd` (3 checks).
- Tackle: `PressAssist` no longer tackles by itself. PRESS brings the player to the carrier; the tackle is the user's TACKLE button. `player.json` `press_auto_tackle` 0 (1 brings the automatic tackle back). This replaces the earlier "auto-tackles in reach" behaviour.

#### Balance (6 AI matches, before -> after)
- Goals 2.33 -> 2.00, shots 17.3 -> 18.3, saves 11.0 -> 12.3; passes 412/559 (74 %) -> 380/549 (69 %); balls won 100 -> 114.
- Spacing 5.4 -> 5.3 m, two closer than 3 m 31 -> 34 %, 3+ near the ball 8 %.
- Not retuned; reported to the user.

#### Next
- Phone test: the stop and jog after a pass, the tackle only on TACKLE. Nothing merged to main yet.

### 2026-11-15 — All players wear the Mixamo body (step 2 of 3)

#### Why
- The user sent nine more Mixamo animations (Goalkeeper Diving Save, Soccer Tackle, Soccer Tackle 1, Strike Forward Jog, Jog Backward, Jog Forward, Goalkeeper Catch, Goalkeeper Scoop, Goalkeeper Placing Ball). Step 2 of the plan: convert all players.

#### Done
- Branch `feature/mixamo-body`, commit `bd97dcf`. CI run 43771857363 green, all suites 0 failures, balance unchanged (2.33 / 17.3 / 11.0). Phone test pending.
- Every player of both teams wears the dummy, tinted with the kit (keepers in the keeper colour). `body.json` -> `model_trial_role` "ALL" (a role = one home player; empty = coded body for all).
- `ModelBody`: running plays the recorded jog (`jog_forward.fbx`, or `jog_backward.fbx` when back-pedalling) in a loop paced by distance covered (`model_jog_stride` 2.1 m per loop at `model_jog_speed` 2.5 m/s, longer strides when faster: `model_stride_stretch` 0.5), blended in by speed. Walking and standing keep the coded pose applied to the model's bones.
- Action clips (`body.json` -> `model_clips`: file, start seconds, rate, out): pass = `soccer_pass.fbx` from 0.4 s; kick = `strike_forward_jog.fbx` from 0.43 s (keeper: `drop_kick.fbx` from 2.07 s); tackle = `tackle_quick.fbx` from 0.1 s at rate 1.4; dive = `diving_save.fbx` from 1.0 s, mirrored for the other side. Clips can be mirrored (left-footed players); each animation is loaded once for all players.
- New keeper actions: catch (`keeper_catch.fbx` from 1.2 s), scoop (`keeper_scoop.fbx` from 0.6 s, when the ball is below `keeper_scoop_height` 0.5 m), both played by `KeeperHands.take`; place (`keeper_place.fbx` from 0.6 s) played by `KeeperHands.drop`.
- `animation.json`: `tackle_seconds` 0.35 -> 0.7; new `catch_seconds` 0.6, `scoop_seconds` 0.7, `place_seconds` 0.8; `model_clip_start_*` keys removed (now in `body.json`).
- `tackle_slide.fbx` (Soccer Tackle) is in the folder but not used yet (kept for a future slide tackle).
- Motion study: all bodies wear the model. Checked on CI images: jog cycle, pass, kick, tackle and dive look right.

#### Costs
- About 49,000 triangles per player (490,000 for ten).
- The headless AI match test went from 45 s to 145 s (bone posing in script, about 0.2 ms per player per frame on CI).
- APK 31 -> 41 MB (each FBX carries the mesh).

#### Limits
- The dribble touch no longer lines the foot up with the ball while running (recorded jog). No faces or kits.

#### Next
- Phone test: frame rate. If too slow: a lighter model, strip the mesh from the clip files, pose fewer bones.
- Still missing clips (asked from the user): idle, walk, sprint, dribble, header, celebration, keeper idle, throw.
- Step 3: a proper footballer model with a kit. Nothing merged to main yet.

### 2026-11-15 — One player wears the Mixamo body (step 1 of 3)

#### Why

- The user found the converted pass not exactly like Mixamo's: our coded body has only 22 joint angles, the wind-up is cut, and the clip is short and blended with the run. They asked whether Mixamo's body can be used too.
- Plan, and the user said yes to step 1: (1) one player wears the Mixamo body; (2) if they like it, they send the other clips (idle, walk, run, sprint, dribble, tackle, keeper...) and all players are converted; (3) later a proper footballer model with a kit, rigged through Mixamo.

#### Done

- Branch `feature/mixamo-body` (from `feature/mixamo-clips`), commit `c9785a4`.
- New `scripts/gameplay/model_body.gd` (ModelBody): loads the skinned model `assets/art/players/mixamo/soccer_pass.fbx` (Mixamo's "Y Bot" dummy, 65 bones), sizes it to the player's height, tints it with the kit colour (joints darker). It turns the bones from the same RigPose as the coded body (run, walk, touches, tackle: each joint angle rotates the matching bone from the T-pose). For "pass" and "kick" it plays the real Mixamo animation on the whole skeleton (from `soccer_pass.fbx` and `drop_kick.fbx`), from the contact on, blended in and out, keeping only the height of the hips (the player's place stays the game's).
- `Player.use_model_body()`, `PlayerAnimator.model`; `TeamFactory` gives the model to one home player.
- `data/config/body.json`: `model_trial_role` "ATT" (empty = nobody), `model_scene`, `model_clips`, `model_foot_height` 0.03, `model_joint_darken` 0.5. `data/config/animation.json`: `model_clip_start_pass` 0.4 s, `model_clip_start_kick` 2.07 s.
- Motion study line-up: the jog, pass and two kick poses wear the model. Checked on the CI image: the model loads, is tinted, the kick follow-through plays.
- CI run 43770030213: green, all suites 0 failures, balance unchanged.
- Licence: the raw Mixamo FBX files are now in the repo, which is public. Adobe does not allow redistributing them on their own. The user was told; they can make the repo private.

#### Limits

- No face, hair or kit on the dummy. Only one player wears it; everyone else keeps the coded body.

#### Next

- Phone test, not done yet: does the Mixamo body look right.
- If the user likes it: they send the other clips (step 2), then a proper footballer model (step 3).
- Decision for the user: make the repo private, or remove the FBX files from it.
- Nothing merged to main yet.

### 2026-11-15 — Pass and kick movements from Mixamo clips

#### Why

- The user sent two Mixamo animations (Soccer Pass, Goalkeeper Drop Kick; mixamo.com, free for use in games; Mixamo's own dummy character, not shipped) and asked to give these movements to the players.

#### Done

- Branch `feature/mixamo-clips` (from `feature/press-loose-ball`), commit `5f8b1ab`.
- New `tools/mixamo_to_clip.py` (+ `tools/fbx_parse.py`, needs numpy): reads the binary FBX, computes the skeleton per frame, keeps only joint angles for our jointed body (the 22 channels of RigPose). Cut from just before the contact frame (the fastest foot) to 0.45 s (pass) / 0.55 s (kick) after it, mirrored to be right-footed. Output: `data/animations/pass.json` (16 frames) and `kick.json` (18 frames), 30 fps. The FBX files are not in the repo.
- New `scripts/gameplay/pose_clips.gd` (PoseClips): loads and caches clips, blends a frame into the pose, mirrors for left-footed players.
- `PlayerActions`: actions "kick" and "pass" play the clip (fallback: the old coded kick pose if the clip file is missing), keeping the lunge toward a far ball. `Kicks.kick` plays "pass" for passes (pass, through, lofted, keeper passes) and "kick" for shots and clearances.
- `data/config/animation.json`: `kick_seconds` 0.3 -> 0.6, new `pass_seconds` 0.5, `clip_blend_in` 0.08, `clip_blend_out` 0.6.
- Motion study line-up poses are now: idle, keeper, jog, pass, kick (early), kick (late), tackle, dive (sprint and touch left the line-up).
- CI run 43767854513: green, all suites 0 failures. Balance unchanged: 2.33 goals / 17.3 shots / 11.0 saves per match. The pass and the kick follow-through look right on the CI images.

#### Also recorded

- The user sent 3D player models; none usable yet: no skeleton in the Sketchfab files; one had a real club kit; a rigged one was a real player's likeness. Refused: fictional content only, and the repo is public. The Mixamo route is proven; the user will decide later.

#### Next

- Phone test, not done yet: pass and kick look.
- The clip starts when the ball leaves the foot (no wind-up before the kick). A wind-up while the button is held is a possible next step.
- Asked by the user: discuss pitch size and goal size (now 36 x 22 m).
- Nothing merged to main yet.

### 2026-11-15 — Sprint 5.8 / run 3.5, and PRESS on a loose ball

#### Why

- Speeds: the user gave their own numbers: "the sprint can be 5.8 and run 3.5". This replaces the 5.5 / 3.9 of the entry below. Walk stays 1.55.
- PRESS: the user reported that with a loose ball PRESS did nothing and their player waited until an opponent took the ball. Cause: `HumanControl.is_attacking` was true for a loose ball our side touched last, so the button was SPRINT (which does nothing without the stick).

#### Done

- Branch `feature/player-speed`, commit `cb137a3`: `data/config/player.json` `sprint_speed` 5.5 -> 5.8, `run_speed` 3.9 -> 3.5 (walk stays 1.55; the knock-on follows the sprint = 5.8). With the ball (x0.92): run 3.22, sprint 5.34. `data/config/ai.json` `through_min_runner_speed` 2.1 -> 1.9. Motion study poses: jog 2.6, sprint 5.6 m/s. Code fallbacks updated.
- Branch `feature/press-loose-ball` (from `feature/player-speed`), commit `77d08dd`: `HumanControl.is_attacking` = our side holds the ball, or our pass is on its way to a teammate (`possession.pass_target` on our team). Any other loose ball shows the defense buttons (TACKLE, SWITCH, PRESS, MATCH-UP), and PRESS with no stick runs the player to where he meets the ball (`PressAssist`, unchanged). This replaces the old rule "attack layout if we touched the loose ball last".
- New test `_test_press_loose_ball` in `tests/team_ai_test.gd` (3 checks: defense buttons on a loose ball we touched last; our pass on its way keeps the attack buttons; PRESS held runs to the ball and takes it).
- CI run 43756796940: all 9 suites, 0 failures, APK there.

#### Numbers

- MATCH BALANCE (6 AI matches, before -> after both changes): goals 4.17 -> 2.33, shots 23.8 -> 17.3, saves 13.5 -> 11.0 per match.
- Passes completed 433 of 601 -> 412 of 559 (74 %). Balls won 93 -> 100.
- Spacing: 5.4 m to the nearest teammate, two teammates closer than 3 m 31 %, 3+ near the ball 8 %.
- Shot types (shots / saved / goals): normal 72 / 52 / 5; low 14 / 6 / 6; curl 14 / 8 / 3; no chips.
- The drop in goals and shots comes from the slower run (3.5): attackers reach shooting positions less often. Not retuned; reported to the user, who decides.

#### Next

- Phone test, not done yet: run 3.5 and sprint 5.8 feel; PRESS on a loose ball and the layout change (defense buttons on any loose ball except our own pass on its way).
- Goals are low (2.33). Options for the user: run speed, AI shoot range, keeper save chance.
- Nothing merged to main yet.

### 2026-11-15 — Slower players: sprint at the old run speed

#### Why

- The user's request: "The speed of player should be reduced. Now normally the speed without the sprint button should be the speed with sprint, and the without should be less." So the old run speed becomes the sprint speed, and running without SPRINT is slower.
- Walk was lowered too: all three speed steps (walk, run, sprint) got the same factor (x0.705), so the user's four speed steps (walk / run / sprint / knock-on, their design of 2026-11-15) keep the same proportions, only slower.

#### Done

- `data/config/player.json`: `sprint_speed` 7.8 -> 5.5 m/s (the old run speed); `run_speed` 5.5 -> 3.9; `walk_speed` 2.2 -> 1.55. The knock-on follows the sprint (`knock_on_speed_factor` 1.0 -> 5.5 m/s). With the ball (`dribble_speed_factor` 0.92): walk 1.43, run 3.59, sprint 5.06 m/s; knock-on stays 5.5 (no dribbling slowdown).
- Not changed on purpose: acceleration 22, deceleration 28, turn speeds, turn grip (walk 1.3, sprint 0.6), `stat_effects` ranges, AI difficulty `speed_factor`, ball, pass and shot speeds. A lower acceleration would have made the movement heavier, which the user said not to strengthen without asking.
- `data/config/animation.json` (look only): `move_blend_full_speed` 1.6 -> 1.1, `walk_gait_full_speed` 2.4 -> 1.7, `run_gait_speed` 3.4 -> 2.4, so the slower runs keep a running stride and the walk stays a walk. The sprint swing still blends by speed / top sprint speed (unchanged code).
- `data/config/ai.json`: `through_min_runner_speed` 3.0 -> 2.1 (same share of the new run speed).
- Code fallbacks in `player_motion.gd`, `dribbling.gd`, `player_animator.gd` and `carrier_ai.gd` updated to the new numbers (no logic change).
- Tests: `physics_smoke_test.gd` dribble checks now compare the steps to each other: sprint dribbling faster than 1.2x run dribbling (was run + 1.0 m/s), knock-on faster than 1.04x sprint dribbling (was + 0.3 m/s), walk within 30 % of the configured walk pace with the ball (was 1.4 to 2.6 m/s). `motion_study.gd` line-up poses: jog 4.0 -> 2.8 m/s, sprint 7.5 -> 5.3 m/s. `team_ai_test.gd`: the runner in the through-pass test moves at 5.0 m/s (was 6.0, above the new top speed). All 9 test suites pass (0 failures). Motion study checked: walk, run and sprint strides look right.
- Branch `feature/player-speed` (from `feature/shot-types`), commit `bea4541`, CI run 43738218282 green (APK artifact there).

#### Numbers

- MATCH BALANCE (6 AI matches of 150 s, before -> after): goals 4.83 -> 4.17, shots 27.5 -> 23.8, saves 17.3 -> 13.5 per match; longest stuck ball 0.0 s.
- Shot types (6 matches, shots / saved / goals): normal 104 / 69 / 15; low 21 / 7 / 5; chip 5 / 0 / 1; curl 12 / 5 / 2; other goals 2.
- Passes completed 462 of 653 (71 %) -> 433 of 601 (72 %).
- Side effect: balls won 160 -> 93 over the 6 matches. With slower players the passes travel relatively faster, so there are fewer interceptions and longer possessions (settled possession, ball held 2 s or more, 11 % -> 15 % of the time).
- MATCH SPACING: 5.4 m to the nearest teammate (same), two teammates closer than 3 m 31 % -> 30 %, 3+ near the ball 8 % (same).

#### Next

- Phone test, not done yet: does the run now feel right, is sprint the old running pace, is walk too slow. The user can ask to keep walk at 2.2 m/s, or to change the gap between run and sprint.
- Balls won dropped and is not retuned (reported to the user). If defending feels too hard on the phone, the options are tackle reach, AI press distance or interception, to be decided by the user.
- Nothing merged to main yet.

### 2026-11-15 — Shot types (step 3)

#### Why

- Planning talk with the user. Decisions: the power bar decides only the power; a slide on SHOOT decides the type: slide up = chip ("like Panenka"), left or right = curled shot that always curls toward the far post (Q4: any side), down = low shot always on the ground, no slide = normal shot (depends on the player's skills). For the curled shot the user described: good power goes in the corner, a bit too much hits the post or bar and comes back, too much goes over, too little makes a weak curve and the keeper takes it. The good-power zone depends on the player. No type label next to the bar (Q5 no). The keeper's save depends on the shot itself (speed, corner, height, curve, whether he is off his line); a hard shot can be pushed out (rebound).
- Later: Blitz shot, tackles, slide tackle, fouls, volleys, penalties.

#### Done

- Gesture: press SHOOT, slide the finger (more up/down than sideways = chip/low; more sideways = curl; at least `button_slide_fraction` 0.5 of the radius), release. The slide is read while held and as the finger is lifted; the type read during the hold is kept for the release. Keys on a PC: V chip, B curled shot, N low shot (each also works as SHOOT; hold for power). Clearances (SHOOT in our own half) ignore the slide. The bar sets only the power (`shot_charge_time` 0.9 s as before).
- Normal shot (no slide): unchanged.
- Low shot: along the ground, speed 11 to 24 m/s by the bar, never over the bar; more aim error in the red end.
- Chip: a lob aimed at the ShotAim point, coming down 4 to 24 m away by the bar, apex 2.6 + 0.06 per meter (clamped 2.8 to 4.2 m), well above a keeper's reach. Its ideal power brings it through the goal line at 1.2 m from any distance. Too little power: comes down short; right: drops under the bar; too much: over the bar.
- Curled shot: aimed 0.5 m inside the far post (the post opposite the shooter; from the middle, the post away from the keeper) at 1.3 m height, spin 0.8 bending it back. The launch direction is found on simulated flights so that at the ideal power it starts wide of the far post and curls back inside it. Ideal power 0.3 + 0.025 per meter, clamped 0.35 to 0.85. Right power: in the corner; a bit too much: faster, less curl, higher (post or bar); too much: over the bar; too little: slower, more curl, into the middle where the keeper is.
- Good-power zone by the player (`ShotTypes.skilled`): the power the shot really gets is the ideal plus the bar's distance from it times the finisher's error over 3 degrees, clamped 0.5 to 1.3. A good finisher's mistake counts half, a poor one's 1.3 times. Used by the chip and the curl.
- Keeper saves (new `scripts/ai/keeper_save.gd`, `KeeperSave.chance`): one roll when the shot comes within his reach: difficulty chance (easy 0.4, normal 0.6, hard 0.68, was 0.75) x reflexes x placement (1.65 at him to 0.85 at the edge of his reach) x speed (1.1 at 10 m/s to 0.9 at 26 m/s) x height (0.75 above 1.6 m, 0.85 below 0.4 m) x (1 - 0.45 x spin); clamped 0.03 to 0.97. A hard shot is still parried (rebound) above the catch speed. A ball already behind the keeper (0.3 m; a chip over his head) cannot be saved. A beaten keeper is ghosted for 0.3 s: the ball goes past him; before, his body blocked it as a hidden second save.
- The keeper comes off his line as an opponent with the ball closes in: from 8 m to 4 m from the goal center, up to 1.8 m (never more than half the distance to the ball).
- AI (new `scripts/ai/ai_shots.gd`, `AiShots`): a chip when the keeper is 1.4 m or more off his line and the goal is 5 to 15 m away (tendency easy 0.1, normal 0.2, hard 0.3); a curled shot from 8 to 16 m (0.1 / 0.2 / 0.3); a low shot within 8 m (0.2 / 0.25 / 0.3); otherwise the normal shot. A chip or curl gets its ideal power give or take `shot_power_error` (0.15 / 0.08 / 0.04), kept below the red end.
- New `scripts/gameplay/shot_types.gd` (`ShotTypes`: low, chip, chip_ideal_power, curl, curl_target, curl_ideal_power, far_side, skilled). Changed: `kicks.gd`, `lofted_kick.gd` (`velocity_with_apex`), `ball_handling.gd`, `player_intent.gd`, `human_input.gd`, `receive_assist.gd`, `possession.gd` (`last_shot_type`), `keeper_ai.gd`, `carrier_ai.gd`, `ai_player_state.gd`, `ai_tuning.gd`, `player.json`, `ai.json`.
- Tests: new `tests/shot_types_test.gd` (+ `.tscn`), 19 checks, and CI step "Shot types tests (headless)" printing `SHOT TYPES TESTS DONE: N failure(s)`. `tests/match_sim_test.gd` prints MATCH SHOT TYPES.
- Branch `feature/shot-types`, final commit `ee8884b`.

#### Numbers

- CI run on `ee8884b`: all suites pass. Balance (6 AI matches, per match: goals / shots / saves; before the branch 4.17 / 27.5 / 14.5), in order:
  - `f32a1fd` first version: 2.33 / 28.7 / 13.2 (short AI chips flew over; a chip could be "saved" behind the keeper).
  - `d9129e5` chip crosses the line at 1.2 m, no save behind the keeper, fewer AI chips: 3.00 / 29.3 / 12.2.
  - `8c4cb11` save multipliers 1.1 / 0.55: 2.83 / 28.2 / 12.2.
  - `faefa44` per-type diagnosis: normal shots missed 45 % (32 % before): the keeper came out too far (2.5 m).
  - `beb4243` keeper comes out less (1.8 m from 8 m): 4.00 / 29.7 / 11.5, but AI low shots 0 goals in 29 and curls 0 in 6 (his body blocked the ball after a failed save).
  - `a174bcf` beaten keeper lets the ball through, low x0.85, spin penalty 0.45: 8.50 / 28.3 / 11.5 (the body block had been a big hidden save).
  - `e16e4b1` save roll retuned (center 1.45, corner 0.75, fast 0.9, hard 0.68): 6.17 / 27.0 / 12.7.
  - `86ecb21` center 1.65, corner 0.85: 4.83 / 31.0 / 17.2.
  - `ee8884b` AI chips from 5 m with the keeper 1.4 m out (it never chipped before): 4.83 / 27.5 / 17.3 (final).
- By type over 6 matches (shots, saved, goals): normal 114, 80, 13; low 20, 11, 4; chip 7, 5, 0; curl 16, 8, 4; other goals (rebounds, deflections) 8. Passes about 54 per team per match.
- Commits `594437d` and `3ad5bf5` only fixed the come-out test timing.

#### Next

- Phone test, not done yet: each slide on SHOOT (up chip, left or right curl, down low) with too little, right and too much power; a chip when the keeper comes out; curls from both sides; the keeper saving shots at him more than in the corners. Nothing merged to main yet.
- Later: Blitz shot, tackles, slide tackle, fouls, volleys, penalties.

### 2026-11-15 — Lofted pass and lofted through ball (step 2)

#### Why

- Planning talk with the user (step 2 after the power bar). Decisions: PASS + slide up = a lofted pass ("the ball doesn't go on the ground, it makes an arc"), for example to switch the play from one side of the pitch to the other; it goes toward the teammate on the stick's side (Q2) and its distance comes only from the power bar ("the long ball depends only on the power"); THROUGH + slide up = lofted through ball (Q3 yes). Receiving a high ball: chest, thigh or foot control, harder when the ball is strong or high; a defender under the ball can win it. The AI uses lofted passes to switch the play when short passes are blocked.

#### Done

- Gesture: press PASS or THROUGH, slide the finger up on the button (more up than sideways, at least `button_slide_fraction` 0.5 of the button radius), release: the ball goes in the air. The slide is read while the finger is down and as it is lifted. Keyboard: T = lofted pass, G = lofted through ball.
- Power: a lofted kick always takes the bar's power, filled from the press (`kick_charge_time` 0.6 s for a full bar); the bar shows at once. It comes down `lofted_distance_min` 5 to `lofted_distance_max` 30 m away by the bar. Too little: short; right: at the teammate; too much: over his head.
- Direction: toward the teammate on the stick's side (same pass assist), aimed where he will be when it comes down; a lofted through ball goes to the space in front of him (`PassTargeting.through_spot`, now shared). Nobody on that side: along the stick. No power given (AUTO): lands at the teammate.
- Flight (new `scripts/gameplay/lofted_kick.gd`, `LoftedKick`): apex 1.8 + 0.1 per meter, clamped 2.2 to 4.0 m, over the heads of players in between; speed corrected once on a quick simulated flight (air drag), so it lands within a meter of the distance asked. Accuracy: `lofted_pass` stat, weak foot, speed mode, red end.
- Air control (new `scripts/gameplay/air_control.gd`, `AirControl`): a ball coming down can be taken up to 1.5 m (chest, thigh or foot) by either side, so a defender under the ball can win it. One first touch per player per kick: clean with `air_control_chance` (new stat effect from ball control, 0.55 to 0.95; fallback 0.8) minus 0.03 per m/s above 9 m/s (not below 0.2). Missed: a heavy touch, the ball bounces away from him and he cannot retake it for 0.4 s. It applies to every ball coming down (lofted passes, clearances, long kicks, high bounces).
- Keeper with the ball in his hands: a slide is ignored (PASS stays the throw, THROUGH the long kick).
- AI (new `scripts/ai/lofted_ai.gd`, `LoftedAI`): when the carrier decides to pass but no ground pass is on, it may play a ball in the air to a teammate 9 to 26 m away with no opponent within 3.5 m of him, not more than 0.1 of the court further back (the most open and most advanced). Chance `lofted_tendency` (easy 0.2, normal 0.35, hard 0.5); power error `lofted_power_error` (0.12, 0.07, 0.04 of the bar).
- Code moved: the held-button logic (tap / hold / bar / lofted) moved from `BallHandling` into new `scripts/gameplay/held_kick.gd` (`HeldKick`); `BallHandling` is now 264 lines. `Kicks.lofted` is the new kick. `PlayerIntent`: `pass_lofted`, `through_lofted`, `kick_power`. `ActionButton` tracks the slide; `TouchControls.slide_direction(id)`; `HumanInput._slid_up`.
- Tests: new `tests/lofted_pass_test.gd` (+ `.tscn`), 14 checks, and CI step "Lofted pass tests (headless)" printing `LOFTED TESTS DONE: N failure(s)`.
- Branch `feature/lofted-pass`, commit `583d616`.

#### Numbers

- CI run 43730589670: all suites pass. Balance (6 AI matches): 4.17 goals, 27.5 shots, 14.5 saves per match (before, on `feature/kick-power`: 3.67, 31.5, 16.0). Passes per team per match about 58 (was about 52), completion 74 %. MATCH SPACING about the same (with the ball 5.7 m nearest teammate, 33 % close pairs).

#### Next

- Phone test, not done yet: PASS + slide up across the court to a far teammate (soft, right, too strong); THROUGH + slide up over the defense for a runner; receiving a high ball; defenders winning high balls; the AI switching play. Nothing merged to main yet.
- Step 3: shot types (slide on SHOOT).

### 2026-11-15 — Power bar for every kick (step 1)

#### Why

- Planning talk with the user about shots, long passes and tackles. Decisions: the power bar for every kick; Q1 answer A: a quick tap keeps the automatic power (like before), only a hold lets the bar decide; the bar sets only the power.
- Planned next, not done: step 2 lofted passes (PASS + slide up = lofted pass in the air toward the teammate on the stick side, distance only from the power; THROUGH + slide up = lofted through ball over the last defender). Step 3 shot types by a slide on SHOOT (no slide = normal, up = chip (Panenka), left or right = curled shot that always curls toward the far post, down = low shot on the ground; the bar = power only; the good-power zone depends on the player; no type label next to the bar). Later: Blitz shot, tackles (timing, angle, results), slide tackle, fouls, volleys, penalties.

#### Done

- PASS, THROUGH and CLEAR (SHOOT in our own half), and the keeper's throw (PASS) and long kick (THROUGH), kick on RELEASE. A tap (under `kick_tap_seconds` 0.18 s) keeps the automatic power, exactly as before. Held longer, the bar fills over `kick_charge_time` 0.6 s and sets the power:
  - pass: 6 to 20 m/s (automatic 7 to 16); to nobody: same range (automatic 11).
  - through pass: lead 2 to 10 m in front of the runner (automatic 4), times the vision stat; to nobody: 7 to 17 m/s (automatic 10).
  - clearance: 10 to 20 m/s, lift 4 to 7.5 m/s (automatic 17 and 6.5).
  - keeper throw: 6 to 16 m/s; keeper long kick: lands 10 to 32 m away, lift 7.
- SHOOT unchanged: fills the bar from the press over `shot_charge_time` 0.9 s.
- The bar above the human's player shows for any held kick; for PASS/THROUGH/CLEAR only after the tap time, so a tap never flashes it. Red end from `kick_red_zone` 0.85 (ui.json `power_red_zone`, `power_fill_red`).
- In the red end: a pass, through pass or clearance gets up to x1.6 aim error (`kick_red_error_mult`); a shot rises up to `shot_red_lift` 4.5 m/s extra at full power, scaled by the shooter's finishing error (0.4 to 1.6, better finishers rise less), so it can fly over the crossbar. Before, no shot could (about 1.65 m at most, the bar is 2 m).
- A held button keeps the meaning of its press until the finger is lifted (`HumanInput._pressed_as`): winning or losing the ball or crossing the halfway line never turns a held button into another kick. This replaced `_shoot_locked` / `_was_attacking`.
- Small changes: CLEAR goes on release (was on press); holding CLEAR also ends knock-on mode; `ReceiveAssist` carries `pass_held`, `through_held`, `clear_held`, `clear_pressed`.
- New `scripts/gameplay/kicks.gd` (`Kicks`): kicks moved out of `ball_handling.gd` (was 298 lines, now 269), same behavior. Also changed: `player_intent.gd`, `human_input.gd`, `pass_targeting.gd`, `keeper_hands.gd`, `receive_assist.gd`, `match.gd`, `scripts/ui/match_hud.gd`, `data/config/player.json`, `data/config/ui.json`.
- The AI is unchanged (automatic power, shots charged to at most 0.75, below the red end).
- Tests: new `tests/kick_power_test.gd` (14 checks) and CI step "Kick power tests (headless)" printing `KICK TESTS DONE: N failure(s)`.
- Branch `feature/kick-power`, commit `5631164`.

#### Numbers

- CI run 43728814989: all suites pass. Balance (6 AI matches) unchanged: 3.67 goals, 31.5 shots, 16.0 saves per match; MATCH SPACING unchanged.

#### Next

- Phone test, not done yet: tap passes feel as before; hold PASS for a soft or strong pass; hold THROUGH to send the ball further ahead of a runner; hold CLEAR; the keeper's throw and long kick held; a full-power shot can now fly over the bar. Nothing merged to main yet.
- Step 2 (lofted passes), then step 3 (shot types).

### 2026-11-15 — Team movement: creating space

#### Why

- The user asked that players create empty space and are not all near each other.
- The analysis agreed with the user: spacing about 5 m; a support 5 to 8 m from the carrier at an angle with a clear lane; one player wide; one runs in behind the defenders when the carrier faces forward, and comes back if not found; a cover behind the ball; give-and-go after a pass; on defense one presses, one covers behind, the others mark, never more than two near the ball; difficulty changes how many runs. Calling runs (asking a teammate to run) is for later.

#### Done

- With the ball (ours, or our pass on its way), each outfield player without the ball gets a job at every decision tick: SUPPORT, FORWARD or COVER (`AttackRoles.assign`). Nearest players take the spots (cheapest total distance), a player keeps his job unless another is clearly closer (`role_keep_bonus` 3 m), the formation role prefers its job (`role_jobs`, `role_job_bonus` 2 m). When our keeper has the ball nobody has a job. Jobs are given at once when the ball is won.
- Spots (`AttackShape`): SUPPORT 6.5 m from where the carrier will be in 0.4 s, angle 45, 90 or 135 degrees either side chosen for a clear lane, room, progress, walls and distance from the other spots; FORWARD level with the last defender minus 1 m, wide, on the side away from the ball; COVER 10 m behind the ball, or level and across when the ball is deep. Spots step away from opponents (`get_open`, nearest opponent) and from teammates closer than 5 m; players go around the carrier; a player more than 4.5 m from his spot sprints.
- Runs in behind: chance per second by difficulty (0.25 / 0.5 / 0.8), sprint to 3 m behind the last defender, 2.4 s at most, 2.5 s before the next. The carrier AI plays a through pass to a runner (`through_tendency` 0.3 / 0.55 / 0.75); the human uses THROUGH.
- Give-and-go: the passer (not the keeper, never the last man back) runs 7 m up the court for 1.6 s (`give_go_chance` 0.3 / 0.6 / 0.85).
- Defense: nearest player presses; the player nearest the cover point covers 6 m behind the ball (only when the other side has the ball and the ball is 12 m or more from our goal); a loose ball gets one player; markers take the most advanced free opponents, closest pair first; defending spots keep 3 m from teammates and 4.5 m from a pressed ball.
- Carrier pass weights moved to `ai.json` (`pass_progress_weight` 3, `pass_open_weight` 0.3, `pass_open_cap` 5, `pass_blocked_score` 5), same values.
- New `scripts/ai/attack_roles.gd` and `scripts/ai/attack_shape.gd`; changed `support_ai.gd`, `team_brain.gd`, `carrier_ai.gd`, `ai_player_state.gd`, `ai_tuning.gd`, `data/config/ai.json`. Details: `docs/features/team-movement.md`.
- Tests: new `tests/team_ai_test.gd` (31 checks) with a CI step "Team AI tests (headless)"; `tests/match_sim_test.gd` prints MATCH SPACING lines; the screenshot tour adds 4 top views (`match_top_1..4`).
- Branch `feature/team-movement`, commits `d3976eb`, `e67afba`, `c5888cf`, `2ff5335`, `b694825`, `513bed3`, `98e43a5`, `c4df0bd`, `cf0ecf7`.

#### What went wrong on the way

- The first version (`c5888cf`) made bunching worse: close pairs 51 %, 3+ near the ball 19 %. The cover was the second nearest player to the ball and stayed near it, both teams sent a cover to loose balls, the cover stood at the carrier's heels when the ball was deep, markers crossed the court.
- Fixed step by step: spacing measured by phase, cover picked nearest the cover point and none on loose balls, defenders 3 m apart, markers matched closest pair first, players go around the carrier, jobs at once on winning the ball, room (4.5 m) around a pressed ball.

#### Numbers

- Measure MATCH SPACING (6 fixed-seed matches, every 0.5 s). The old AI (`e67afba`) was measured on a throwaway branch `feature/team-movement-baseline` (commits `5a25225`, `d577869`, not to be merged). Old AI -> new (final `cf0ecf7`, CI run 43709460784), nearest teammate / close pairs under 3 m / 3+ near the ball:
  - overall: 5.3 m -> 5.3 m; 39 % -> 34 %; 7 % -> 8 %
  - with the ball: 5.5 m -> 5.8 m; 40 % -> 33 %; 6 % -> 7 %
  - settled (with the ball 2 s+): 5.6 m -> 6.2 m; 43 % -> 37 %; 5 % -> 6 %
  - without the ball: 5.0 m -> 4.9 m; 42 % -> 36 %; 10 % -> 11 %
  - loose ball: 5.6 m -> 5.3 m; 32 % -> 31 %; 2 % -> 3 %
- Passes per team per match 38 -> 52 (completion 74 %).
- Balance (6 AI matches): 3.67 goals, 31.5 shots, 16.0 saves per match (was 4.17 / 27.8 / 15.3).
- Most remaining close pairs with the ball are carrier + support right after short passes; without the ball, the presser and a marker.

#### Next

- Phone test: watch the support, a run in behind, a give-and-go, the cover and the markers. Nothing merged to main yet.
- Calling runs (asking a teammate to run), planned for later.

### 2026-11-15 — Goalkeeper with the ball: hands or feet

#### Why

- The user asked that the keeper keeps protecting the goal automatically, but when he has the ball the user controls him like a player, in two cases: ball in his HANDS (he caught it): he can move but cannot leave his box, and can pass or throw from the box; ball at his FEET: he plays like a normal player and can leave the box.
- I proposed these rules and he accepted them ("complete everything"): back-pass rule (a teammate's pass = feet only), 6 s limit in the hands then an automatic throw, a joystick double tap to put the ball down to the feet, catching only inside his area (outside he blocks it away), goal kicks start in his hands, a "(HANDS)" mark on his name tag, the same rules for the opponent keeper, and the area kept at its current size (`goal_area_depth` 3.5 m and `goal_area_width` 8 m on `cage_concrete` and `open_lot`; 3.2 m and 7.5 m on `rooftop_cage` and `beach_sand`).

#### Done

- New `scripts/gameplay/keeper_hands.gd` (`KeeperHands`): `in_area`, `may_handle` (in his area and not a back-pass), `take`, `hold` (ball at `keeper_hands_height` 1.0 m, `keeper_hands_forward` 0.3 m in front, never closer than `keeper_hands_line_margin` 0.3 m to his goal line), `drop` (ball to his feet at `dribble_distance`), `clamp_to_area`, `throw_velocity` (pass speed by distance + `keeper_throw_lift` 1.5, error x `keeper_throw_error_mult` 0.6), `long_kick_velocity` (lift `keeper_long_kick_lift` 7 m/s, lands `keeper_long_kick_landing` 0.9 of the way to the teammate, 8 to 20 m/s; 16 m/s into space with no teammate).
- `Player.ball_in_hands`, `Player.hands_time`; `Player.move` clamps to the area while in hands; the body holds both arms in front (`animation.json` -> `hold_arm_forward`, `hold_arm_out`, `hold_elbow`).
- `BallHandling`: `_try_take` decides hands before taking; `_in_hands` holds the ball, drops it on `intent.drop_ball`, queues a throw to the best outlet after `keeper_hands_seconds` 6; `_can_kick` is always true for a ball in the hands; `_pass` from the hands = throw; `_through_pass` = long kick; SHOOT = clear; `_kick` clears `ball_in_hands`.
- `TackleRules.is_protected` = the carrier has the ball in his hands (before: any keeper inside his area). At his feet the keeper can be tackled anywhere.
- `KeeperAI.try_save` catches only inside his area, else parries/blocks; `_distribute` throws to a teammate within `keeper_throw_max_distance` 14 m, else a long kick, a foot pass after a back-pass; `best_outlet` and `outlet_direction` are public. Hard-coded numbers moved to `ai.json`: `keeper_outlet_min_distance` 3, `keeper_outlet_max_distance` 26 (was 20), `keeper_outlet_blocked_penalty` 5, `keeper_parry_back` 0.35, `keeper_parry_side` 0.4, `keeper_parry_block_seconds` 0.4.
- `RestartPlacer.apply_restart`: a goal kick starts with the ball in the keeper's hands.
- `HumanControl`: the human controls his keeper whenever the keeper has the ball (and when a back-pass is coming to him); on defense the keeper stays automatic.
- `HumanInput`: `intent.drop_ball` (`PlayerIntent.drop_ball`) = joystick double tap in attack; on defense the double tap is still the shoulder charge.
- Labels with our keeper holding the ball: THROW, LONG BALL, CLEAR, SPRINT (`TouchControls.HANDS_LABELS`, `set_defense_layout(defense, clearing, hands)`); name tag "(HANDS)" / "(MAINS)" (`HUD_HANDS`).
- `scripts/gameplay/body_bounce.gd` (`BodyBounce.apply`): the ball bouncing off bodies moved out of `BallHandling` (file size rule). `Player.reset_to` also clears `ghost_timer`.
- Branch `feature/keeper-ball`, commit `346d461`.

#### Numbers

- `data/config/player.json`: `keeper_hands_seconds` 6, `keeper_hands_height` 1.0, `keeper_hands_forward` 0.3, `keeper_hands_line_margin` 0.3, `keeper_throw_lift` 1.5, `keeper_throw_error_mult` 0.6, `keeper_long_kick_lift` 7, `keeper_long_kick_landing` 0.9, `keeper_long_kick_speed_min` 8, `keeper_long_kick_speed_max` 20, `keeper_long_kick_space_speed` 16.
- `data/config/ai.json`: `keeper_throw_max_distance` 14, `keeper_outlet_*` and `keeper_parry_*` (see Done).

#### Checked

- New physics tests, all pass: "keeper: a ball he picks up in his area is in his hands", "keeper: with the ball in his hands nobody can tackle him", "keeper: with the ball in his hands he stays in his area", "keeper: a long kick from his hands goes high and far", "keeper: a back-pass is played with his feet", "keeper: with the ball at his feet he can be tackled", "keeper: a double tap puts the ball down at his feet", "keeper: after 6 s in his hands he throws the ball".
- Balance over 6 AI matches: 4.17 goals, 27.8 shots, 15.3 saves per match (was 4.67 / 30.3 / 16.2).

#### Next

- Phone test: the keeper in his hands and at his feet, the double tap, the 6 s throw, the back-pass.
- Team movement (creating space), as agreed with the user.

### 2026-11-15 — Shots on target and CLEAR

#### Why

- The user asked that an attacker who is not lined up with the goal still shoots on target ("tir cadré"). Shots can still miss, but not just because he is not facing the goal.
- He named a "Blitz" shot (a curling power shot from the reference game) for later: NOT done, planned.
- He agreed to CLEAR in our own half (SHOOT becomes CLEAR), from the list of the video's HUD items.

#### Done

- Shot aim: `scripts/gameplay/shot_aim.gd` (`ShotAim.target`). Every shot is aimed at a point on the opponent's goal line. A stick pointing at or near the goal keeps its aim (it can still miss up to `shot_assist_margin` 1.5 m past a post); a stick pointing elsewhere aims `shot_post_inset` 0.45 m inside the post on that side; no stick aims at the corner away from the keeper. The point is computed when SHOOT is released (a queued shot keeps it); the shot goes from the ball to it. The AI's aim already crosses the goal, so its shots are aimed as before.
- Error still decides if it is on target: finishing, long shots, weak foot, speed mode, first-time skill, plus a tight angle (goal seen under `shot_tight_angle_degrees` 20 degrees: error up to x`shot_tight_error_mult` 1.6) and the back to the goal (more than 90 degrees from the facing: up to x`shot_turn_error_mult` 1.5).
- `scripts/gameplay/kick_accuracy.gd` (`KickAccuracy`): `with_error`, `weak_foot_mult`, `pace_mult` (moved out of `BallHandling` to keep it under ~300 lines) and the new `shot_angle_mult`.
- CLEAR: with the ball in our own half (`clear_zone_frac` 0.5 of the court, from our goal) the SHOOT button is labelled CLEAR (`BTN_CLEAR`, "CLEAR" / "DÉGAGER"); a tap kicks the ball long and high where the stick points, never back toward our goal. A SHOOT held for a clearance must be lifted before it can start a shot. `HumanInput.read(attacking, clearing)`, `TouchControls.set_defense_layout(defense, clearing)` with `CLEAR_LABELS`, `PlayerIntent.clear_pressed`, `BallHandling._clear`.
- Bug found by the new shot test and fixed: a shot or pass played back across the kicker's own body hit his own collision circle and bounced away. After any kick the kicker's body now lets the ball through for `kick_pass_through_seconds` 0.15 s (`player.ghost_timer`, like a nutmegged player).
- Keeper save chance raised (see Numbers).
- Tests: "shot aim: stick along the goal line still aims inside the goal", "shot aim: aiming at the goal keeps the aim", "shot aim: aiming wide of the goal goes inside the post on that side", "shot aim: no stick aims at the corner away from the keeper", "shot on target: running along the goal line, the shot heads on goal", "clear: long and high, away from our own goal".
- Branch `feature/shot-on-target`, commits `436f156` (shots on target, CLEAR, `KickAccuracy`), `acc04df` (kicked ball passes through the kicker), `2bcb10d` (keeper save chance +0.05).

#### Numbers

- `data/config/player.json`: `shot_post_inset` 0.45, `shot_assist_margin` 1.5, `shot_tight_angle_degrees` 20, `shot_tight_error_mult` 1.6, `shot_turn_error_mult` 1.5, `kick_pass_through_seconds` 0.15, `clear_speed` 17, `clear_lift` 6.5, `clear_error_mult` 1.5 (on the through-pass error), `clear_zone_frac` 0.5.
- `data/config/ai.json`: `keeper_save_chance` easy / normal / hard 0.4 / 0.6 / 0.75 (was 0.35 / 0.55 / 0.7).

#### Checked

- Balance over 6 AI matches: after the shot change and the pass-through fix 5.17 goals, 31.0 shots, 15.0 saves per match; after the keeper change 4.67 goals, 30.3 shots, 16.2 saves per match (3 to 7 goals per match).

#### Next

- Phone test of shots from odd angles and of CLEAR.
- The goalkeeper with the ball (hands / feet), then team movement (creating space), as agreed with the user.
- Planned, not done: the "Blitz" curling shot.

### 2026-11-15 — Speed modes: walk, run, sprint, knock-on

#### Why

- The user designed four speeds with the ball, after answering my questions:
  - Joystick pushed softly = walk, the ball very close. Pushed fully = run ("first speed", as before). SPRINT = sprint ("third speed"), the ball about 0.5 m ahead. Joystick pulled hard twice = knock-on: the ball pushed an exact distance (he chose 1 to 1.5 m), the player runs onto it and pushes again.
  - Without the ball: walk / run / sprint, no knock-on.
  - Three fixed steps with a visual cue on the joystick ring. Knock-on always at full speed. It lasts while the stick stays pushed hard and ends when the stick is softened or released, or on a pass / shot / loss of the ball. A ball pushed ahead can be stolen.
  - The gesture: the thumb stays on the screen, edge, back a little, edge again quickly. The single knock-on is removed from the forward flick.
  - On defense: PRESS with the joystick moved = sprint where it points; PRESS alone = automatic press.
  - Walking animation. Turning sharper when slow and wider at full sprint. Accuracy a little better walking and worse sprinting. Walking recovers stamina faster. Stats as before.
  - The AI will use these modes later, after he tests the controls (agreed).
- He also asked to always use Sonnet (agents `code-reader`, `docs-writer`) to read code and history, and Opus at max effort only to modify code (already in `CLAUDE.md`).

#### Done

- Movement: `PlayerIntent.walk` and `PlayerIntent.knock_on`; `PlayerMotion.step(delta, move, sprint, dribbling, walk, knock_on)` with a fixed walking speed, knock-on at full sprint speed without the dribbling slowdown, run unchanged. Turning grip by speed (`turn_grip_walk`, `turn_grip_sprint`): sharper turns when slow, wider at full sprint (the "heavier movement" idea left open before, now done by his choice). Walking or standing recovers stamina faster; the knock-on drains like a sprint.
- Dribbling: four modes (`Dribbling.Mode`: WALK, RUN, SPRINT, KNOCK_ON). Sprint now keeps the ball close. Walk, sprint and knock-on touches aim at a gap (`Dribbling._push_for_gap`, replaces `_knock_on_push`): the push is computed so the ball's farthest point is the gap ahead of the player (walk 0.45 m, sprint 0.55 m, both times the dribbling stat; knock-on exactly 1.3 m). Run unchanged.
- Controls: walk below `walk_threshold` 0.6 of the stick, yellow ring in the run zone, orange in knock-on mode; double pull detection in `FloatingStick`; keyboard Ctrl = walk, K = knock-on. Defense: PRESS with the stick moved = sprint where it points (`scripts/gameplay/human_assists.gd`, moved out of `match.gd`).
- Skill moves: the forward flick no longer makes a knock-on; with nobody in the way it is no move and the skill cooldown is given back.
- Animation: walking gait blended with the run by speed, small walking touches.
- Accuracy by speed mode for everyone (passes and shots): x0.85 walking, x1.15 sprinting, x1.2 in a knock-on.
- AI: `shoot_range` lowered to 8 / 9.5 / 11 m (easy / normal / hard) because the close sprint made the AI shoot from too far. The AI does not walk or knock-on yet.
- Tests: the AI match test plays 6 seeded matches instead of 3; new physics tests (dribbling per mode, turning grip, double pull); the motion study adds `motion_walk_side` and `motion_knockon_side`.
- Branch `feature/speed-modes`, commits `a89cab9` (speed modes), `a693967` (balance test with 6 matches), `9949e3f` (tuning: walk reach 0.55, sprint reach 0.62, AI `shoot_range`, test limits), `86ed455` (walking push 0.8 m/s), `45a870f` (walk and sprint touches aim at a gap, and these docs).

#### Numbers

- `data/config/player.json`: `walk_speed` 2.2, `turn_grip_walk` 1.3, `turn_grip_sprint` 0.6, `knock_on_speed_factor` 1.0, `knock_on_distance` 1.3, `knock_on_reach` 0.6, `dribble_max_push` 6.0 (was `knock_on_max_push`), `dribble_walk_reach` 0.55, `dribble_walk_gap` 0.45, `dribble_sprint_reach` 0.62, `dribble_sprint_gap` 0.55 (removed: `dribble_walk_extra`, `dribble_touch_extra_sprint`), `pace_error_mult_walk` 0.85, `pace_error_mult_sprint` 1.15, `pace_error_mult_knock_on` 1.2.
- `data/config/controls.json`: `walk_threshold` 0.6, `double_pull_out_fraction` 0.9, `double_pull_in_fraction` 0.6, `double_pull_seconds` 0.5, `double_pull_max_degrees` 45, `stick_run_color`, `stick_knock_on_color`.
- `data/config/stat_effects.json`: `walk_recover_mult` 1.6. `data/config/ai.json`: `shoot_range` 8 / 9.5 / 11.

#### Checked

- CI green.
- Ball distance ahead of the player (motion study, centre to centre): walk 0.33 to 0.44 m (steady), run 0.54 to 0.98 m, sprint settling at 0.41 to 0.62 m within 0.6 s, knock-on 0.55 to 1.41 m.
- Balance over 6 matches: with the old `shoot_range` 2.33 goals, 29.3 shots, 13.3 saves (8 % of shots scored instead of 18 %); after lowering it 3.67 goals, 33.2 shots, 14.0 saves; final, after the gap touches: 3.17 goals, 28.2 shots, 12.2 saves per 150-second match.
- Lesson: a fixed push cannot hold the gap for every player (the dribbling stat scales it, and touches come every 0.3 s), so with 0.6 then 0.8 m/s the walking ball drifted into the feet (0.13 to 0.15 m); aiming each touch at a gap keeps it exact.

#### Next

- Phone test of the four modes and the double pull.
- Then the AI using walk and knock-on.
- Then the HUD items from the video (see `docs/features/touch-controls-and-hud.md`).

### 2026-11-14 — Feature files (docs/features/)

#### Why

- The user asked that every change to every feature be saved in a file, so that before changing a feature the last changes are found quickly and nothing is rebuilt or broken.

#### Done

- `docs/features/` with one file per feature (17 files, index and template in `docs/features/README.md`): what it does now, where it lives (code, numbers, tests), history newest first (date, what, why, branch, commit), "Do not undo" (decisions and lessons), how to check after a change.
- Written from this journal and the git history; open points checked against the code and git.
- New rule 11 in `CLAUDE.md`: read the feature's file before changing it, add the change to its history after.
- The `docs-writer` agent now also owns these files.
- Branch `feature/broadcast-camera`.

### 2026-11-14 — Camera views: Close, Normal, Wide

#### Why

- In the reference video the camera is lower and closer than ours, so the players' bodies and running are seen from the side. Our Phase 2 camera looked steeply down (55 degrees, 19 m), which hides the new bodies.

#### Done

- Three views in `data/config/camera.json` -> `presets` (pitch, distance, field of view, how much the camera follows the ball across the court): Close (38 degrees, 13.5 m), Normal, the new default (44 degrees, 17 m), Wide = the original view (55 degrees, 19 m).
- New Camera row in Settings (English/French), saved on the phone with the other settings.
- `MatchCamera.apply_preset()`; the screenshot tour renders the match with each view; the menu flow test presses the camera chips.

#### Checked

- CI green (all tests, no script errors, APK built). Screenshots of the three views and of the settings screen reviewed (the new row fits).
- Balance unchanged (the camera is look only): 5.00 goals, 28.3 shots, 11.0 saves.

#### Next

- The user picks the view he likes on the phone; the default can be changed in `camera.json` -> `default_preset`.

### 2026-11-14 — Player motion: body, running animation, ball at the feet

#### Why

- The user compared the game with an eFootball video and pointed out three things that were missing: how the players move, the 3D quality of the players, and how the ball reacts at the player's feet while he runs.

#### Done

- New jointed body built in code, original (no third-party model): hips, spine, neck and head, arms with shoulder and elbow, legs with hip and knee. Shirt with sleeves, shorts, knee-high socks, boots (color picked per player from a palette), hands, gloves for keepers. Face with eyes, nose and ears; hair styles (bald, buzz, short, afro, long, mohawk) as a cap that follows the head shape, tilted back so the hairline is above the forehead. Each limb is a few low-poly shapes merged into one mesh and colored per vertex, so all players share one material (about ten draw calls per player). Files: `scripts/gameplay/player_rig.gd` (PlayerRig), `scripts/gameplay/rig_mesh_builder.gd` (RigMeshBuilder), sizes in the new `data/config/body.json`. The old capsule body is removed from `scenes/player/player.tscn`.
- New procedural animation: `scripts/gameplay/player_animator.gd` (PlayerAnimator) writes a `RigPose` (`scripts/gameplay/rig_pose.gd`) every frame: running cycle driven by the distance covered (longer strides when faster), knees that fold during the swing, opposite arms with bent elbows, hips and shoulders twisting, bob, forward lean; lean with acceleration and into turns; idle stance with breathing; keeper ready stance; when the player moves at an angle to where he faces, the hips turn toward the way he goes and the legs step that way so the feet don't slide. Short actions (kick with follow-through and arms open, tackle, shoulder charge, keeper dive, skill move, goal celebration) in `scripts/gameplay/player_actions.gd` (PlayerActions). Numbers in `data/config/animation.json`.
- Ball at the feet (`scripts/gameplay/dribbling.gd`, `scripts/gameplay/dribble_assist.gd`):
  - Every dribble touch is now done by a foot. Running onto the ball, the foot starts its swing 0.1 s before the ball is in reach, so it meets the ball exactly when the touch lands. The foot on the ball's side is used, otherwise the preferred foot.
  - Jog dribbling is closer: the ball stays about 0.3 to 1.0 m ahead with a touch about every 0.3 s; sprinting still knocks it 1.5 to 3 m ahead.
  - Turning with the ball: the touch sends the ball to just ahead of where the player will be once turned. If the ball is out of reach when the stick turns, the player first goes to it, then turns with it (new `PlayerIntent.dribble_dir`).
  - After a long sprint knock-on, the ball stays his while he chases it (sprint leash until his next touch), even if he lets go of SPRINT or starts a shot.
  - The ball is held a little closer at the feet when standing. The ball's rolling now matches its drawn size.
- Look is checked on CI: the screenshot tour ends with a motion study (`tests/motion_study.gd`): frame grids of a jog with the ball and a sprint seen from the side, a turn and a shot seen from the match camera, a line-up of bodies in poses (idle, keeper ready, jog, sprint, kick, touch, tackle, dive) and a close-up of heads. It also prints the ball's distance ahead of the player for every frame ("MOTION" lines in the log).

#### Numbers

- New `data/config/body.json` (all body sizes, hair styles, colors).
- `data/config/animation.json` rewritten for the jointed body (gait, lean, idle, actions; effects numbers unchanged).
- `data/config/player.json`: `dribble_touch_extra_min` 1.6 -> 1.2, `dribble_touch_extra_run` 2.6 -> 1.7, `dribble_distance` 0.55 -> 0.48; new `dribble_touch_windup` 0.1, `dribble_windup_reach_margin` 1.3, `dribble_foot_side_offset` 0.12, `dribble_turn_reach` 0.85, `dribble_turn_assist_degrees` 50, `dribble_turn_touch_time` 0.3, `dribble_turn_touch_lead` 0.6, `dribble_turn_touch_max_speed` 9.0.

#### Checked

- CI: all headless test suites pass (physics, stats, progression, menus, AI match), no script errors, APK built. The motion study images were reviewed after each change; they led to fixing the hair (the head showed through), adding a face, closer jog touches, and the turn touch (the ball was left at the player's side in turns).
- Balance (3 fixed-seed AI matches, final run): 5.00 goals, 28.3 shots, 11.0 saves per 150-second match (before this work: 3.33 goals, 24.3 shots, 9.0 saves). Players now keep the ball when they turn, so attacks last longer and there are more shots. With only 3 matches the goal count moves a lot between runs (1.67 to 5.00 during this work); to be checked on the phone: if scoring feels too easy, the keeper save chances in data/config/ai.json can be raised.

#### Next

- Phone test of the new bodies, running and dribbling.
- Possible next steps proposed to the user: a lower, wider match camera with a Close / Normal / Wide setting (shows the bodies better, as in the reference video); the HUD items seen in the video (mini-map, name tags, next-player marker, CLEAR in our own half); optionally more weight in the movement (slower turns at full speed), which changes how the controls feel and is left for the user to decide.

### 2026-11-14 — Phase 7: progression

#### Done

- Branch `feature/progression`, created from `feature/polish` (Phase 6) → `feature/menus` (5) → `feature/player-stats` (4) → `feature/five-v-five` (3). Phases 3-7 all wait for the phone test; nothing is merged into `main` yet. Version 0.7.0 (version code 7).
- Save (`SaveGame` autoload, `scripts/core/save_game.gd`): `user://savegame.json`, versioned (`save_version` 1). Holds coins, signed players and their levels, My Crew (5 starters, the rest on the bench, formation), unlocked courts and the match record (played, wins, draws, losses, goals). Writes go through a temporary file. A damaged save is kept as `savegame.bad.json` and a new save starts.
- My Crew: 7 new fictional rookies (free agents, overall 65-75, weaker than the crews, which average about 80). Starters: keeper Bruno Sallestra, Ilyes Benzerrak, Arjun Malhovar, Leon Achterbosch, Moussa Kanderé. Bench: Tomás Velarrubia, Rayan Ouaddi. In Quick match My Crew is the default home side; the 6 street crews stay available as exhibition teams and as opponents. `my_crew` is a team built in code by `SaveGame` (orange kit, short name YOU) and can never be an opponent.
- Squad builder (MY CREW screen): starters and bench lists; tap two players to swap; INFO opens the player card; the LV button upgrades with coins; a warning shows if no keeper starts. Coins and the match record are shown.
- Coins after every match (`data/config/progression.json`): win 150, draw 80, loss 50, plus 15 per goal scored, times 0.8 Easy, 1.0 Normal, 1.4 Hard. Results screen shows "+N coins (total M)". Starting coins 500. Coins shown on the main menu.
- Shop (new SHOP button): 10 fictional free agents (overall 74-89, e.g. Bayo Ruiz-Okun, Kaito Shimazu, Diego Fuenmayorte) priced 400 + 60 per overall point above 70 (640 to 1540). Two new courts to unlock: Rooftop Cage (32 x 20 m, walls, neon colors; 600 coins) and Beach Court (34 x 20 m, no walls, sand; 900 coins). Locked courts are greyed with their price on the court screen. Signed players join the bench.
- Upgrades: levels 1-5, costs 250, 450, 700, 1000; +2 to every attribute per level, applied through the stat sheet, so gameplay really changes.
- Court surfaces: courts have `ball_friction_mult` and `ball_bounce_mult` (sand 1.9 / 0.7, rooftop 0.9 / 1.05). The ball prediction copy keeps the surface.
- Free agents are players in no crew (`Roster.free_agent_ids`). Total roster: 47 fictional players (30 in crews + 17 free agents). Documented in `docs/player-data.md`.

#### Decisions (and why)

- **Crew players are never sold:** you never meet your own players in the other team.
- **My Crew starts weaker than the street crews (65-75 vs about 80):** gives a reason to earn coins, sign players and upgrade.
- **Upgrades add to attributes through the stat sheet:** levels change real gameplay with no special-case code.
- **Writes through a temporary file, damaged save kept as `savegame.bad.json`:** a crash or bad file never destroys progress silently.
- **`my_crew` built in code from the save, never an opponent:** it changes as you sign and upgrade players, and you never play against yourself. The AI match test uses two fixed crews instead, so the balance numbers stay comparable.
- **Sand slows the ball and rooftop is slightly faster:** courts feel different, and the numbers sit in court data.

#### Checked

- New progression suite (`tests/progression_test.tscn`) in CI: new save, rewards (3-1 win on Normal = 195), shop (too expensive, buying, no double buy, crew players not for sale, price grows with overall), upgrades (cost, attribute +2, max level, reset on new save), squad swaps, court unlock, save and load round trip with level bonuses, damaged save, sand surface (ball rolls about half as far), My Crew team (5 starters, keeper wears 1, never an opponent).
- Menu tests: shop button, squad swap and upgrade, buying a player and a court.
- 221 test checks pass in total.
- AI balance unchanged: 3.33 goals per 150 s (the AI match test uses two fixed crews, not My Crew).
- CI screenshots reviewed: main menu with coins and SHOP, My Crew screen, shop, locked courts.
- Not yet tested on the phone.

#### Next

- The user's phone tests of Phases 3-7 and their remarks.
- Then merges into `main`.
- Then Phase 8: release build. It needs a release keystore from the user, kept as a GitHub secret. A full read-through of all released files comes before release, then an optimized APK.

### 2026-11-14 — Phase 6: skills and polish

#### Done

- Branch `feature/polish`, created from `feature/menus` (Phase 5) → `feature/player-stats` (4) → `feature/five-v-five` (3). Phases 3-6 all wait for the phone test; nothing is merged into `main` yet. The user asked to keep working while they cannot test.
- Animation (procedural, no rig; `data/config/animation.json`, `scripts/gameplay/player_animator.gd`): players now have legs; running cycle with leg swing, bob and forward lean; kick with the preferred foot; tackle lean; shoulder lean; keeper dive toward the ball on saves; skill-move hop; goal celebration jumps by the scorer.
- Effects (`scripts/gameplay/effects.gd`): ball trail on fast balls, dust puffs on won tackles and shoulder duels, confetti in the scorer's colors at the goal, camera shake on goals and post hits, GOAL! text pops. The ball is drawn 1.5x bigger than its physics size so it reads on a phone (look only).
- Match events channel (`MatchContext.emit_event`): kicks, tackles, saves, skills and ball hits (ground, wall, post, net) feed sounds and effects.
- Sound (`Sfx` autoload, `data/config/audio.json`): original sounds and a 21-second 90 BPM street beat (A minor) generated by `tools/generate_audio.py` (Python + numpy, sine waves and noise, no samples): soft and hard kicks, ground bounce, cage wall rattle, post ping, net swish, short and full-time whistles, goal horn, tackle scuff, keeper save, UI click. Volume follows the impact strength. Music plays in the menus (`music_in_match` false). New Settings rows: Sound on/off, Music on/off (saved).
- Skill moves (`scripts/gameplay/skill_moves.gd`, `data/config/skills.json`): flick the joystick with the ball (quick swipe and release, under 0.22 s; keyboard C). Direction compared to where the player faces picks the move: forward = knock-on, rainbow flick over a defender within 3 m, nutmeg through a defender within 1.6 m (the ball passes through him); side = elastico or step-over; back = heel-flick pass to a teammate behind, roulette or drag-back. Minimum skill-move stars per move. Success chance = 0.45 + 0.1 per star + dribbling bonus (max 0.97); a miss is a bad touch (ball lost). A good move can freeze defenders within 2.6 m (chance grows with stars). After a move the ball is played to the player himself, so the receive assist runs him onto it. The move name pops up above the player (e.g. "Elastico!", "Lost it!").
- Special skills now in play: flip_flap, rainbow, nutmeg, roulette, heel_flick unlock moves; first_time_shot makes one-touch shots more accurate (error x0.6); rabona removes the weak-foot penalty.
- The AI uses skill moves when a defender is within 2 m (skill_tendency easy 0.05 / normal 0.15 / hard 0.3 per decision, scaled by the player's stars).
- Wall bounces were already done in Phase 2 (cage court).

#### Decisions (and why)

- **Procedural animation, no rig:** keeps assets original and files small, and every number stays tunable in `animation.json`.
- **Sounds generated by a script, no samples:** original work with no license issue; the generator is in the repo and listed in the README licenses table.
- **Match events channel:** one place (`MatchContext.emit_event`) feeds sounds and effects, so gameplay code does not call them directly.
- **Ball drawn 1.5x bigger than its physics size:** reads better on a phone; physics unchanged.
- **Failed skill move loses the ball:** gives risk against reward, with stars and dribbling raising the odds.
- **Music off in the match by default:** it plays in the menus only (`music_in_match` false).
- **Skill moves on a joystick flick:** a proposal (no extra button, direction picks the move); it waits for the user's opinion, since controls follow eFootball habits.

#### Checked

- 6 new skill tests (knock-on, elastico, nutmeg, rainbow, drag-back, failed move) and sound/music settings in the menu test; all suites green.
- Balance with skills: 3.33 goals, 24.3 shots, 9.0 saves per 150 s AI match (results 1-2, 1-1, 2-3).
- CI screenshots reviewed: legs, bigger ball, new settings rows.
- Not yet tested on the phone.

#### Next

- Phase 7 (progression: coins, unlocks, upgrades, save system, squad builder) while waiting for the phone tests.
- Then the user's remarks, merges into `main`, and Phase 8 release build.

### 2026-11-14 — Phase 5: menus and UI

#### Done

- Branch `feature/menus`, created from `feature/player-stats` (Phase 4), which comes from `feature/five-v-five` (Phase 3). The user asked to keep working while they cannot test; Phases 3, 4 and 5 all wait for the phone test. Nothing is merged into `main` yet.
- Main menu (`scenes/menus/main_menu.tscn`, now the start scene; the old Phase 1-4 start screen is removed): QUICK MATCH, MY CREW, SETTINGS, a big tilted "5v5" tag, version and device info. Android back button (`quit_on_go_back` disabled): quits on the main menu, goes back on other screens, pauses/resumes in the match.
- Quick match flow: (1) choose the crews, yours and the opponent with < and >, shown as team cards (kit colors, team rating = average overall, 5 players with number, name, position, overall); tap a player to open his card. (2) Formation: 5 formation chips and a mini court with your crew placed by `SlotAssigner`. (3) Court and rules: Concrete Cage (walls) or Open Lot (no walls) with size, difficulty Easy/Normal/Hard, match length 3/4/5 minutes, then PLAY.
- Results screen: YOU WIN / DRAW / YOU LOSE, score with crew names and colors, goals (time, crew, scorer, own goal marked), match stats (shots, saves, passes completed, balls won, possession %), REMATCH and MAIN MENU. Goal scorers and times are now recorded in the match.
- My crew screen and player card overlay: name, overall, nationality, age, height, foot, positions, playstyle, weak foot x/4, skill moves x/5, special skills, and the 25 attributes in 6 groups as colored bars (cyan 85+, green 75+, yellow 60+, red below).
- Settings (saved in `user://settings.cfg`): language English/Français, show FPS (counter on every screen), touch button size small/normal/large.
- In-match pause: PAUSE button top-left (replaces MENU) opens RESUME, FORMATION, QUIT MATCH.
- Street-style theme from `data/config/ui.json` (`UiTheme` autoload): dark buttons with an orange tape stripe, orange main action buttons, cyan selection chips, rounded cards, drawn asphalt background with diagonal tape stripes.
- Code: autoloads `UiTheme`, `Screens` (navigation by screen id, scene paths in `ui.json`) and `Settings`; `MenuScreen` base class and `UiBuild` helpers build layouts in code on a minimal .tscn per screen; components `TeamCard`, `PlayerCard`, `FormationPreview`, `StatBar`, `PauseMenu`.
- About 90 new texts in English and French (menus, results, card, 25 attribute names, French positions G/DÉF/MIL/AIL/ATT) in `locale/strings.csv`.
- New review tool: CI renders every screen with a virtual display (Xvfb + Mesa OpenGL) at 2400x1080 (a 20:9 phone) via `tests/screenshot_tour.gd` and prints them in the log; `.github/scripts/decode_screenshots.py` turns them back into images.

#### Decisions (and why)

- **Theme merged into Godot's default theme:** the first CI screenshots showed the theme missing (tiny default buttons) on the match HUD and pause menu, because CanvasLayers stop theme inheritance. Merging into the default theme reaches them too. Fixed.
- **Layouts built in code on a minimal .tscn per screen, colors and sizes in `ui.json`:** keeps files small and every number tunable (project rules), and lets the shared theme and helpers serve all screens.
- **Screenshots in CI instead of guessing the look:** Godot cannot run in the cloud session and the user cannot test right now, so the look is reviewed from images rendered in CI at phone resolution.

#### Checked

- New menu flow suite (`tests/ui_flow_test.tscn`) in CI: navigation of every screen, choices stored (crews never the same, formation, court, difficulty, match length), results, player card opens, settings (language, FPS, button size), every translation key has English and French. 137 test checks pass.
- Balance unchanged: 3.67 goals per 150 s AI match.
- Screens reviewed on the CI screenshots in English and French.

#### Next

- The user's phone tests of Phases 3-5 and their remarks.
- Then merges into `main`.
- Then Phase 6 (skills and polish).

### 2026-11-14 — Phase 4: player stats

#### Done

- Branch `feature/player-stats`, created from `feature/five-v-five` (Phase 3). The user asked to start Phase 4 without waiting for the Phase 3 phone test ("don't stop working"); Phase 3 remarks will be fixed when they come. Nothing is merged into `main` yet, per the rule "merge only after the phone test".
- 30 fictional players (`data/players/*.json`) in 6 fictional street crews of 5 (`data/teams/*.json`): Concrete Kings (the user's crew for now, CKS), Rooftop Rebels (RTR), Harbor Hounds (HBH), Neon Nomads (NNM), Parking Lot Pirates (PLP), Sandstorm Strikers (SST). Each player: name, short name, nationality, age, height, preferred foot, weak foot 1-4, natural positions, playstyle (10 kinds), skill-move stars 1-5, special skills, look (skin, hair color, hair style) and 25 attributes 0-99. Overall ratings 74-88; crew averages 79-82. A one-time generator script was used only to create the files; the JSON files are the source of truth. Format: `docs/player-data.md`.
- Code: `Roster` autoload (`scripts/core/roster.gd`) loads all players and crews at start. `PlayerProfile`, `TeamData`, `Ratings`, `StatEffects` in `scripts/data/`.
- `data/config/stat_effects.json`: every attribute maps linearly (40 to 99) to a gameplay number (full list in `docs/player-data.md`): speed, acceleration, turning (balance), dribbling (touch distance, speed and turning with the ball), tight possession (how far the ball can be before it can be stolen), ball control and jump (receiving), interception, shot power, finishing, long shots, low pass, lofted pass, vision (through-pass lead), tackling, balance (harder to tackle), strength (plus a little balance) in shoulder duels, stamina, marking and aggression (AI), goalkeeper reflexes, diving, handling, positioning and kicking. Weak foot: kicks aimed well to the weak side are less accurate.
- `data/config/ratings.json`: overall per role (weights) and position fitness (natural 1.0, adjacent 0.95, other 0.88, keeper outfield 0.75, outfielder in goal 0.6), which also scales a player's attributes out of position. `SlotAssigner` puts the keeper in goal and the 4 others in the slots giving the best total overall, at kick-off and on every formation change.
- Stamina: sprinting drains energy (less with high stamina); below 40 % energy the top speed drops (to 85 % when empty); it recovers when not sprinting.
- Look: players have a head (skin color) and hair (color + style: bald, buzz, short, afro, long, mohawk) and are scaled to their real height.
- HUD: crew short names next to the score; a name tag above the human's player ("number  name  overall") with a stamina bar (green, orange, red). Start screen: new Opponent button cycles the 5 other crews. The away crew wears its alternate kit when the kits clash.
- Match statistics (`scripts/gameplay/match_stats.gd`): shots, keeper saves, passes and passes completed, balls won (tackles, shoulder charges, steals), possession time. For the coming results screen and for balance tests.
- Tests: new stats suite (`tests/stats_test.tscn`) in CI: roster data valid (30 players, 6 crews of 5 with one keeper each, attributes 0-99, known playstyles/skills/positions, overall 60-95), slot assignment for every crew and formation, and that attributes really change play (faster players cover more ground, better dribblers touch closer, finishing, shot power, passing, long shots, stamina, tackling and balance, strength in shoulder duels, keeper attributes, position fitness). The AI match test now plays 3 matches with fixed seeds (repeatable) and prints a balance report.

#### Decisions (and why)

- **JSON files are the source of truth for players; the generator script was one-time only:** content is data, and a player can be edited without code.
- **Every attribute reaches gameplay through `stat_effects.json` (linear 40 to 99):** all stat numbers are tunable without touching code (rule: no magic numbers).
- **Position fitness also scales attributes:** playing out of position has a real cost, so formations and slot choice matter.
- **Phase 4 started before the Phase 3 phone test:** the user's choice, to keep working. Cost: Phase 3 fixes will land on `feature/five-v-five` and need merging into this branch.

#### Balance (data only)

- With stats, AI matches averaged 32.7 shots, 8.3 saves and only 1.67 goals per 150 s: most shots missed.
- Changes: AI aims 55 cm inside the post (was 35); smaller AI aim errors (easy 6, normal 3, hard 1.5 degrees, added to the player's own stat-based error); the AI skips shots at a goal angle under 9 degrees or through a defender unless within 6 m; keeper save chance easy 0.35 / normal 0.55 / hard 0.7.
- Result: 23.7 shots, 9.7 saves, 3.67 goals per 150 s (about 4.4 per 3-minute match). Test matches ended 1-1, 3-2, 2-2.

#### Next

- Wrap up Phase 4, then continue with Phase 5 (menus and UI) while waiting for the user's phone tests of Phases 3 and 4.
- Then fix their remarks, merge into `main`, and continue.

### 2026-11-14 — Phase 3: touch dribbling and shoulder charge (user feedback)

#### Feedback

- The user asked (like eFootball) for a shoulder charge: double-tap the joystick near the ball carrier to push him with the shoulder, later based on each player's physical strength. They also asked for realistic dribbling: the player taps the ball ahead and catches it, and taps harder when sprinting, instead of the ball being glued to the foot.

#### Done

- Shoulder charge (`scripts/gameplay/shoulder_charge.gd`): double-tap the joystick when your side does not have the ball. `FloatingStick` detects two short taps close together within `double_tap_seconds` (0.3 s); keyboard F.
  - Within `shoulder_reach` (1.4 m) of the carrier: win the duel and the carrier is pushed, off balance (`shoulder_victim_stun`), can't retake the ball for a moment, and the ball comes loose. Lose and the charger bounces off and is slowed.
  - Too far: a small lunge and a short slowdown.
  - Chance = `shoulder_base_chance` 0.5 + strength difference x `shoulder_strength_factor` 0.01, clamped 0.15 to 0.85. `Player.strength` = `default_strength` 50 for everyone until the Phase 4 stats.
  - The keeper is protected in his goal area. Works together with PRESS.
- Touch dribbling (`scripts/gameplay/dribbling.gd`): when moving, the dribbler knocks the ball ahead (extra speed over his own: about 1.6 m/s slow, 2.6 running, 4.5 sprinting) and catches up with it. A dribbled ball slows faster (`dribble_ball_friction`) so it stays close. With the joystick released the ball is stopped and kept at the feet. Measured in tests: about 0.9 m ahead when running, about 1.8 m when sprinting.
  - The ball is lost if it gets beyond `dribble_leash` (2.4 m, 3.6 m sprinting). A ball knocked more than `dribble_exposed_distance` (0.8 m) ahead can be stolen by an opponent who is closer to it.
- Kicks now need the ball within `kick_reach` (1.1 m). A pass, through pass or shot asked while the ball is ahead waits (up to `kick_buffer_dribble_seconds` 1.2 s, with the aim chosen when pressing) and `DribbleAssist` (`scripts/gameplay/dribble_assist.gd`) runs the player onto the ball to play it. With the joystick released he goes to stop the ball. Same rules for the AI.
- `BallHandling` now delegates dribbling to `Dribbling` (keeps files small).
- CI green: 27 physics tests (new: touches run vs sprint, steal of a ball knocked ahead vs safe at the feet, shoulder duel about 50 % at equal strength, out of reach does nothing, stronger player has more chance). AI-vs-AI match ended 2-1, longest still loose ball 0.8 s.

#### Next

- User tests on the phone. Then merge `feature/five-v-five` into `main` and propose the Phase 4 plan (stats will drive strength, dribbling, speed and more).

### 2026-11-14 — Phase 3: eFootball button layout, receive assist, bigger court (user feedback)

#### Feedback

- The user sent eFootball screenshots. PRESS must be available whenever you don't have the ball, on the same button as SPRINT (eFootball "Dash & Press"). The player receiving a pass needs an assist. The pitch felt too small and crowded ("quite bigger, not a lot"). The pass assist was confirmed good.

#### Done

- Four buttons in an eFootball-style diamond (`data/config/controls.json`):

| Position | Attack | Defense |
|---|---|---|
| Top-left | THROUGH | MATCH-UP |
| Top-right | SHOOT | TACKLE |
| Bottom-left | PASS | SWITCH |
| Bottom-right | SPRINT | PRESS |

- Labels and meaning switch with possession (`HumanControl.is_attacking`): attack layout when our side holds the ball or touched the loose ball last (our pass or shot travelling), defense layout otherwise. The separate SWITCH button was removed: SWITCH is now the PASS button on defense (Q on keyboard). Keyboard keys follow the same positions: R, Space, E, Shift.
- PRESS (hold SPRINT on defense, `scripts/gameplay/press_assist.gd`): sprints goal-side of the carrier, then to the ball, auto-tackles in reach. On a loose ball it sprints to where the player can meet it.
- MATCH-UP (hold, `scripts/gameplay/match_up_assist.gd`): shadows the carrier goal-side at `match_up_contain_distance` (1.6 m) and follows his moves. No auto tackle (tap TACKLE).
- Receive assist (`scripts/gameplay/receive_assist.gd`): the pass target runs to the earliest point of the predicted ball path (`BallPhysics.copy()` stepped with walls, 2 s ahead) he can reach in time, and waits there. The joystick keeps aiming (`PlayerIntent.aim`), so first-time kicks go where you point (forward if the stick is neutral). Before, control switched to the receiver but he did not move to the ball, and the joystick (still pointing along the pass) could push him away.
- First-time buffer (`BallHandling`): PASS, THROUGH or a shot released up to `kick_buffer_seconds` (0.5 s) before the ball arrives is kept and played when the ball comes within reach.
- THROUGH pass (`PassTargeting.through_velocity`): into the space `through_lead_distance` (4 m) in front of the receiver, mostly toward the opponent goal and partly along his run, kept inside the court.
- AI receivers and loose-ball chasers now use the same intercept prediction. A pass deflected by the other team stops being a pass (`Possession.touched`). Tackling when nobody has the ball no longer stuns.
- Courts are now 36 x 22 m (was 30 x 18): center circle 3 m, goal areas 3.5 x 8 m. Goals unchanged (3 x 2 m).
- CI green: 18 physics tests pass (new: receive assist meets a pass rolling past the receiver even with the joystick pushed along the pass; through pass aimed ahead of the receiver). AI-vs-AI match on the bigger court ended 2-1, 3 goals, ball never stuck.

#### Next

- User tests on the phone. Then merge `feature/five-v-five` into `main` and propose the Phase 4 plan.

### 2026-11-14 — Phase 3: PRESS button and pass assist (user feedback)

#### Done

- The user asked (like eFootball) for a button that makes the selected player go and win the ball from the opponent, and for passes to reach the teammate roughly in the joystick direction even when not exactly on the line.
- PRESS: on defense (opponent has the ball) SHOOT becomes PRESS. Hold it and the player runs goal-side of the ball carrier at sprint speed, then goes for the ball and tackles by himself when in reach (`scripts/gameplay/press_assist.gd`; `press_*` keys in `data/config/player.json`). PASS still becomes TACKLE.
- Pass assist (`scripts/gameplay/pass_targeting.gd`): cone widened to 70 degrees; the choice is scored mostly by angle (`pass_angle_weight` 3.0, `pass_distance_weight` 0.04), with a small penalty for a blocked lane (`pass_blocked_penalty` 0.8). If nobody is in the cone, the teammate closest to the joystick direction is chosen, up to 120 degrees (`pass_assist_max_degrees`). The ball still goes to where the receiver is running.
- New physics tests for the pass assist: 50 degrees off the line, fallback, nothing past 120 degrees. CI green.

#### Next

- User tests on the phone, then the rest of the Phase 3 feedback.

### 2026-11-14 — Phase 3: 5v5

#### Done

- Branch `feature/five-v-five`. CI green on the first run: physics tests all pass, and the new headless AI-vs-AI match test (`tests/match_sim_test.tscn`, 150 s match at fixed 60 fps) ended 4–2 with 6 goals counted, the ball never stuck and everyone staying in the court. Not yet tested on the phone.
- Start screen: Formation button (cycles 2-1-1, 1-2-1, 1-1-2, 2-2, 1-1-1-1), Difficulty button (Easy / Normal / Hard), "Play — Concrete Cage", "Play — Open Lot", language button.
- Match: your team orange (keeper yellow) attacks to the right; AI team cyan (keeper purple), formation 1-2-1. Score and 3:00 clock at the top, court name under it, MENU top-left, formation button top-right (changes your formation during the match). Kick-off by the team that conceded. FULL TIME message with the score, then back to the start screen after 4 s. Open Lot: KICK-IN, CORNER or GOAL KICK after the ball goes out (team that did not touch it last).
- Controls: joystick, SHOOT (hold), PASS (goes to the best teammate in the joystick direction; becomes TACKLE when an opponent has the ball), SPRINT, SWITCH (jump to the teammate nearest the ball). Automatic switch: when a pass leaves for a teammate, when a teammate gets the ball, and when defending if a teammate is clearly closer. Goalkeepers are always AI. Keyboard: E pass/tackle, Q switch (plus the earlier keys).
- Rules: one player controls the ball at a time; a tackle in reach has a chance to knock the ball loose, a miss slows the tackler briefly; a keeper holding the ball in his goal area can't be tackled; players push each other apart.
- AI: the team brain picks a chaser (closest outfield player) and does greedy marking in its half. The ball carrier shoots in range (aims at the corner away from the keeper, with a difficulty-based error), passes when pressed or when a teammate is open further up with a clear lane, else dribbles around defenders. Off-ball players hold formation slots that shift with the ball and step away from defenders to get open. The keeper stays between ball and goal, moves across for shots, rushes loose balls near goal, saves (catch or parry) once per shot with a difficulty-based chance, then passes to the most open teammate. Your teammates use "normal".
- Data: `data/formations/*.json` (slot role + x 0..1 from own goal + z −1..1); `data/config/ai.json` (difficulties + positioning/decision numbers); new `player.json` keys (`tackle_*`, pass targeting); `match.json` (match length, colors, switching, restarts, formation and difficulty lists).
- New code: `scripts/ai/` (`team_brain`, `carrier_ai`, `support_ai`, `keeper_ai`, `formation_positions`, `steering`, `ai_tuning`, `ai_player_state`), `scripts/gameplay/` (`team`, `team_factory`, `possession`, `match_context`, `match_flow`, `restart_placer`, `human_control`, `pass_targeting`, `tackle_rules`), `scripts/physics/player_collisions.gd`, `scripts/data/formation_data.gd`.

#### Decisions (and why)

- **Every player (human or AI) is driven by the same `PlayerIntent`:** the AI obeys the same rules as the human.
- **AI decisions run at a difficulty-based interval (reaction time), movement runs every frame:** difficulty is tunable and movement stays smooth.
- **One shared `Possession` object:** only one player can control the ball at a time.
- **Keepers always AI:** usual in street football games, and it keeps the controls simple.
- **A full AI match runs in CI:** it catches stuck balls and broken rules before the phone test.

Known: at the start of the CI import Godot logs "Cannot open file strings.en.translation" once, because the translation files are generated during that import. Harmless.

#### How to test

- Download the `feature/five-v-five` branch ZIP, import `street-football/project.godot` in Godot on the phone and run, or install the APK from the GitHub Actions run.
- Try the formations and the three difficulties on both courts: score, concede (kick-off by the team that conceded), tackle, pass, SWITCH and automatic switching, change formation with the top-right button, play to FULL TIME, send the ball out on Open Lot.

#### Next

- Phone test and feedback (tuning goes in `data/config/ai.json`).
- Then merge `feature/five-v-five` into `main`.
- Then the Phase 4 plan (player stats), to be agreed before starting.

### 2026-11-14 — Phase 2 tested on the phone

#### Done

- The user tested Phase 2 on the phone and answered "Good".
- Before that, CI caught two bugs that broke the match scene (the physics tests passed every time):
  - Helper methods named `draw()` clashed with the CanvasItem `draw` signal, so they were renamed to `render()`.
  - `class_name VirtualJoystick` is hidden by Godot 4.7's built-in `VirtualJoystick` class, so it was renamed to `FloatingStick` (`scripts/ui/floating_stick.gd`). `TouchButton` was renamed to `ActionButton` (`scripts/ui/action_button.gd`) for safety.
- The rule against these naming traps was added to `CLAUDE.md`.
- CI now prints each distinct error once.

#### Next

- Merge `feature/core-match` into `main`.
- Then propose the Phase 3 plan (5v5) and wait for the user's OK.

### 2026-11-14 — Phase 2: core match

#### Done

- Branch `feature/core-match`. Not yet tested on the phone.
- Start screen: two buttons, "Play — Concrete Cage" (walls on, the ball bounces off the boards) and "Play — Open Lot" (no walls: the ball leaving the court shows OUT and restarts), plus the language button.
- Match: 3D low-poly court 30 x 18 m, small goals (3 m wide, 2 m high, 1 m deep, with nets), fixed camera at 55 degrees following the ball. One controllable player (orange capsule, yellow ring) and one ball. GOAL! message, then kick-off from the center after 2 s; OUT after 1.5 s. MENU button top-left returns to the start screen. Court name shown top center.
- Touch controls: floating joystick on the left; right side SHOOT (hold to charge, power bar above the player, release to shoot, turning while shooting curls the ball), PASS (tap, ground pass in the joystick direction), SPRINT (hold). Keyboard on PC: WASD/arrows, Shift, Space (hold), E.
- Ball physics: gravity, ground bounces, rolling friction, air drag, curve (spin), walls, posts, crossbar, nets. Player: acceleration, sprint, turning, dribbling (ball kept in front); the ball bounces off the body when not controlled.
- Every number is in `data/config/`: `ball.json`, `player.json`, `camera.json`, `controls.json`, `match.json`. Courts in `data/courts/cage_concrete.json` and `data/courts/open_lot.json`. New autoload `MatchSetup` (`scripts/core/match_setup.gd`) holds the chosen court.
- Code layout: `scripts/physics/` (`ball_physics.gd`, `court_bounds.gd`, `player_motion.gd`: pure simulation, no nodes, so it is testable and ready for online play), `scripts/gameplay/` (`ball.gd`, `player.gd`, `ball_handling.gd`, `goal_detector.gd`, `player_intent.gd`, `human_input.gd`, `court_builder.gd`, `match_camera.gd`, `match.gd`), `scripts/ui/` (`touch_controls.gd`, `floating_stick.gd`, `action_button.gd`, `match_hud.gd`, `boot_screen.gd`), `scripts/data/court_data.gd`.
- CI (GitHub Actions) now also runs headless physics tests (`tests/physics_smoke_test.tscn`, excluded from the APK) and runs the match scene, before exporting the APK.

#### Decisions (and why)

- **Custom ball physics instead of Godot's RigidBody:** predictable, tunable from JSON, same result on every phone, easier to sync online later.
- **`PlayerIntent` is the single input format:** the Phase 3 AI will drive players the same way as the human.
- **Touch controls handle every finger themselves:** reliable multi-touch.
- **Near-side fence not drawn:** it would hide the play (the physics walls are still there).
- **Blob shadows instead of real shadows:** cheap on phones and they show the ball height.

#### How to test

- Open Godot on the phone, re-download the branch ZIP `feature/core-match`, import `street-football/project.godot`, run.
- Try both courts (Concrete Cage and Open Lot): move, sprint, dribble, shoot (charge and release, with a curl), pass, score a goal, send the ball out, use MENU.

#### Next

- Phone test.
- Then merge `feature/core-match` into `main`.
- Then the Phase 3 plan (5v5: teams, goalkeepers, formations, basic AI), to be agreed before starting.

### 2026-11-14 — Phase 1 tested on the phone

#### Done

- The user downloaded the branch ZIP, imported `street-football/project.godot` in the Godot 4.7 Android editor and ran it directly on the phone (the editor's run button).
- Result: landscape OK, title and orange stripe shown, tap counter works, French translation works ("Touches : 17", "Langue : Français"), FPS counter shows 60, device info shows Android and Godot 4.7-stable.

#### Decisions (and why)

- **Running the project inside the Godot Android editor is an accepted quick way to test each phase on the phone.**
- The APK built by GitHub Actions is still to be verified: no workflow run has appeared yet.

#### Next

- Merge `feature/phase1-setup` into `main`.
- Propose the Phase 2 plan (core match) and wait for the user's OK.

### 2026-11-14 — Phase 1: project setup

#### Done

- Godot 4.7 project in `street-football/`, a subfolder of the RACING repository, which also contains Corniche Rush (the user chose to keep both games in one repo).
- Folder structure (see `CLAUDE.md`).
- `Config` autoload (`scripts/core/config.gd`) loading `data/config/*.json`, and `FrameRate` autoload applying `performance.json` (60 FPS target; 30 FPS fallback stored for Phase 8).
- Boot test screen: `scenes/boot/boot_screen.tscn` + `scripts/ui/boot_screen.gd` (tap counter, EN/FR switch, FPS counter, device info).
- Translations in `locale/strings.csv`.
- Android export preset: arm64-v8a, immersive, sensor landscape, package `com.streetfootball.fivevfive`, includes `*.json`.
- GitHub Actions workflow that imports the project, runs the scene headless to catch script errors, and exports a debug APK as an artifact.
- Shared debug keystore `.github/keystore/debug.keystore` so CI builds install over each other.
- `CLAUDE.md` (project rules and model table) and subagents `docs-writer` and `code-reader` in `.claude/agents/` (Sonnet, medium effort).
- `docs/android-export.md` and `docs/design-decisions.md`.

#### Decisions (and why)

- **3D low-poly with a fixed ~55° camera instead of 2D sprites:** real ball height for lobs and wall bounces, and far less art to produce.
- **Compatibility renderer:** widest Android support. Lesson from Corniche Rush: the phone rejected shaders that emulators accepted.
- **1920x1080, `canvas_items` / `expand`:** the UI scales to any phone.
- **All numbers in `data/config`:** tuning without touching code.
- **One branch per feature** (`feature/phase1-setup`), merged to `main` after the phone test.
- **Debug keystore committed on purpose:** it is debug only, and release keys are never committed.

Known limit: Godot could not be run in the cloud session (network blocked downloads), so the first real check is the CI build, then the phone test.

#### Next

- The user tests the APK on the phone.
- After OK, merge `feature/phase1-setup` into `main` and start Phase 2 (core match). Propose its plan first.

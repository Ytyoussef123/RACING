# Tactics (through pass between defenders, and the "Tactiques" page)

Last change: 2026-12-25, five tactics played together (`TeamPlays`, branch `claude/project-thread-uu7uho`). Before that: 2026-12-24, created (branch `claude/project-thread-uu7uho`).

## What it does now
- **Tactics played together** (`TeamPlays`, one per `TeamBrain`): for a few seconds some teammates get a part instead of their usual job. The human's player never gets one; with the ball he sees the runs and chooses the pass. A play ends when the ball is lost, passed on or the time is over; when the pass reached its runner, the next play may follow at once.
  - COUNTER: ball won in our part, at most 3 defenders behind the ball, nobody on the winner: the two highest teammates sprint up, one on each side.
  - CUT_BACK: carrier deep on a side: one in front of the goal, one at the edge; the computer's carrier goes to the end first.
  - OVERLAP: carrier facing a defender on a side: a teammate runs past him along the wall; the computer's carrier waits.
  - THIRD_MAN: a pass goes up to a teammate: another one already runs; the receiver waits for him.
  - Press back (`press_left`, 3 s): ball lost up the court: two go at the carrier, one of them from our goal's side, the others tight on the ball's side of their man.
  - How often: `play_chance` and `press_back_chance` per difficulty. Numbers: `ai.json` (`play_*`, `counter_*`, `cut_back_*`, `overlap_*`, `third_man_*`, `press_back_*`).
- **Through pass on the ground** (`ThroughLane`): a tap on THROUGH, and the computer's players, look for a spot in front of the runner that the ball reaches when he does, before any opponent. Several spots are tried (`through_lane_leads` x `through_lane_sides`); each gives a ball speed; every opponent's arrival is compared with the ball's all along its way. A spot is refused when an opponent is there first or the ball comes too fast (`through_lane_arrive_speed`).
- A held THROUGH keeps the power bar's meaning: the bar chooses how far ahead.
- The computer's carrier plays it only with a margin (`through_lane_min_margin`); if the way closes while his leg swings he plays a plain pass. A teammate who sees an open lane starts his run more often (`ai.json` `run_open_lane_mult`).
- The runner meets the ball in his stride and goes on toward the goal (`ReceiveAssist.run_onto`, only after a through pass: `Possession.last_through`).
- Quality by player is ready but no special player is made yet: `through_error_degrees` (accuracy) and `through_lead_mult` (vision) come from the stats.
- **3D page, part "Tactiques"**: ten situations with all ten players, the ways drawn on the ground (yellow ball, red shot, blue runs), each player's job, the steps of the action. Seven are shown before / new.

## Where it lives
- Code: `scripts/ai/team_plays.gd` (parts, spots, `wanted`, `way`, `waits`), `support_ai.gd` (`_double`); `scripts/gameplay/through_lane.gd`, `kicks.gd` (`through_ball`), `receive_assist.gd` (`run_onto`), `scripts/ai/` `carrier_ai.gd` (`_through_lane`), `attack_roles.gd` (`_maybe_run`), `support_ai.gd`; `ball_physics.gd` (`speed_to_roll`, `speed_after`).
- Numbers: `data/config/player.json` `through_lane_*`, `receive_run_on_distance`; `ai.json` `run_open_lane_mult`.
- Recording: `tests/tactics_lab.tscn`, `tactics_lab_cases.gd` (who stands where; both team brains play). Page: `tools/motion_lab/index.html`, `tactics.js`, `pack_tactics.py`.

## How to use
    godot --headless --path . res://tests/tactics_lab.tscn -- only=through_middle seed=74 any=1 out=/tmp/a.json
    godot --headless --path . res://tests/tactics_lab.tscn -- only=through_middle study=60
    python3 tools/motion_lab/pack_tactics.py <page folder with bodies.json> now=/tmp/a.json,... [old=/tmp/b.json,...]
Seeds on the page: through_middle 74, through_side 41, one_two 155, switch_play 11, defend_block 42, counter 24, pull_back 156, overlap 172, third_man 182, press_back 5. For the last five "before" is the same seed with `noplay=1`.
    godot --headless --path . res://tests/tactics_lab.tscn -- only=overlap study=200 [noplay=1] [detail]

## History (newest first)
- 2026-12-25: `TeamPlays`. Why: the user liked the through pass and asked for new tactics, explained first. Same prepared starts with and without (`study`), within 5 s: counter 120 shots of 187 instead of 34; cut-back 100 goals of 200 instead of 49; overlap 66 shots of 200 instead of 53; third man 18 shots of 64 instead of 7; press back: ball won back 148 times of 200 instead of 112. In whole matches the effect is smaller and noisy (`MATCH PLAYS` lines; the counter was the clearest, about twice as many shots). Balance: 12 computer matches 4.67 goals, 15.2 shots (3.50 / 13.2 before); `balance_lab`, 18 matches on normal: human side 3.67 goals (2.83), computer 1.67 (1.28), shots 8.7 to 4.3 (7.1 to 4.0). Not tested on a phone.
- 2026-12-24: created. Why: the user asked for the long pass on the ground between two or three defenders, arriving in front of the running teammate, and a second part of the page for tactics. 12 computer matches with the same seeds: through passes to a teammate 54 of 90 -> 78 of 87; all passes 69 -> 73 %; goals 4.50 -> 4.08, shots 14.25 -> 13.3, saves 5.4 -> 5.0. Not tested on a phone.

## Do not undo
- Press back needs two at the ball. With one presser and the second on the easy pass, fewer balls were won back than without it (102 against 112 of 200).
- The counter does not start with an opponent on the ball winner (`counter_room`): he needs help near him.
- `press_back_chance` stays low on easy and normal: the user found the game too hard before 0.9.11.
- On the page the cut-back is `pull_back`: `cut_back` is already a movement there.
- The runner aims at the meeting point, not past it: aiming 1.5 m further made him miss the ball, which went out.
- The computer passes to the runner it chose (`PlayerIntent.through_to`), not to the one nearest the aim.
- The page is one artifact for movements and tactics (user request); `tactics.json` uses the bodies of `bodies.json`.
- The recordings show real play chosen among several starts, not a script. Keep them out of the project folder.

## How to check after a change
- `tests/plays_test.tscn` (in CI): `PLAYS TESTS DONE: 0 failure(s)`; `match_sim_test`: `MATCH PLAYS` lines (add `play=0.5` to compare played and not played).
- `tests/match_sim_test.tscn -- seeds=11,22,...`: the `MATCH THROUGH` line, against the version before with the same seeds (six matches at least: one match says little).
- `tests/kick_power_test.tscn`: "a tap plays the ball on the ground between two defenders".
- If `mouvements.glb` "failed loading" appears, delete `.godot/imported/mouvements*` and import again.

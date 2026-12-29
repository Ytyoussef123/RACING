# Tactics (through pass between defenders, and the "Tactiques" page)

Last change: 2026-12-29, defence in zones (branch `claude/corrections-pack`). Before that: 2026-12-27, the far-side guard of the team sheet (branch `claude/tactics-wing-121`). Before that: 2026-12-26, team sheets: wing play with 1-2-1 (`TeamSheet`, branch `claude/tactics-wing-121`). Before that: 2026-12-25, five tactics played together (`TeamPlays`, branch `claude/project-thread-uu7uho`). Before that: 2026-12-24, created (branch `claude/project-thread-uu7uho`).

## What it does now
- **Defence in zones (2026-12-29, both sides, `scripts/ai/zone_defence.gd` ZoneDefence, `zone_run.gd` ZoneRun):** while an outfield player of the other side has the ball, ONE man goes to him and the others close a zone. The shape is the one of the coaching books (first man presses, second covers, the others balance): COVER behind the presser on the way to the goal, GOAL the last man in front of it, FAR the side away from the ball; with the ball in the middle GOAL, LEFT and RIGHT. Details in `defending.md`.
  - The study (2026-12-29): the English FA (the nearest presses, three cover, three balance, the roles change as the ball moves), coachingamericansoccer.com ("defensive switch": the first defender is beaten, the second takes the ball carrier, the first runs back to the free place), 5-a-side.com (the nearest closes down, one man stays behind, force him wide), a French district's rules for coaches (face him, cover, stand between ball and goal, do not dive in), FIFA's futsal block (diamond, one presses).
- **Team sheets (2026-12-26)** (`TeamSheet`, `scripts/ai/team_sheet.gd`; `data/sheets/<id>.json`; chosen by formation in `ai.json` `team_sheets`, for the sides in `team_sheet_sides`: 1 = the person's side only). A sheet is a style plus a formation: the instructions every computer player of that side follows (the user's coaching course, approved on 2026-12-26). The person's own player never follows it. First sheet: `wing_1-2-1` (wing play with 1-2-1):
  - **The last man** (`TeamBrain.anchor`): the formation's DEF, or the deepest computer player when the person plays the DEF or the DEF is `anchor_takeover` 3 m further up than him. He always covers: with the ball `anchor_depth` 10 m behind it, never closer than `anchor_gap` 2 m to their most advanced player; without it, 2 m goal-side of their most advanced player. He never runs to offer a pass, never goes on a give-and-go, never gets a part in a tactic, never doubles a press back, and presses only within `anchor_press_distance` 11 m of our goal.
  - **One player per lane** with the ball (`AttackRoles._sheet_jobs`): the walls are WIDE (`wide_width` 0.93 of the half width, `wide_ahead` 2 m in front of the ball), the middle is FORWARD; the carrier (and the person's player up with the ball) hold their lane. A wide player does not run to offer a pass: he holds his wall.
  - **Corner run (faux attaquant)**: a wide carrier pressed (`corner_pressed` 3 m): the striker runs to that corner for `corner_seconds` 2.5.
  - **Far post**: the ball deep in a corner (past `far_post_frac` 0.72): the far wide player goes to the far post.
  - **Far-side guard** (2026-12-27, `TeamBrain.far_guard`, `TeamSheet.far_guard`): without the ball, with the ball on one side, the player furthest on the other side (not the chaser, the last man or the second presser) guards that side: he marks the opponent on the far side (past `far_guard_man_z` 0.2 of the half width), or holds `far_guard_z` 0.45 of the half width out on that side, `far_guard_behind` 2 m nearer our goal than the ball and at least `far_guard_above_anchor` 2 m in front of the last man; more than `far_guard_recover` 1.5 m up the court from his spot he sprints back.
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
- 2026-12-29: ZoneDefence. Why: the user, playing 0.9.21: "quand j'ai la balle, il m'attaque trois joueurs. En meme temps", "un joueur, il me suit, mais l'autre, il court, mais pas vers moi, il revient pour fermer une zone ou devant le goal", and he asked to study tactics first. Branch `claude/corrections-pack`.
- 2026-12-27: far-side guard. Why: the user, watching ballon-perdu.mp4: "all the players have gone to the ball side and they keep this area empty" (the marker followed his man to the ball, the zone player drifted, the last man leaned to the ball). 24 matches (`balance_lab`, normal, 1-2-1, same seeds, without / with the sheet): far side guarded while they have the ball on one side 19.7 % -> 48.1 %; nobody behind their most advanced player 24.9 % -> 14.5 %; far wall held with our ball 2.8 % -> 18.3 %; goals per match person 2.00 -> 1.46, computer 0.83 -> 0.58. New video ballon-perdu-v2.mp4. branch `claude/tactics-wing-121`.
- 2026-12-26: team sheets, first one wing play with 1-2-1. Why: the user approved the 1-2-1 coaching course (the defender always stays behind, wing play, a free corner) and asked for it in the game. 24 matches of 2 min (`balance_lab`, normal, the person's side in 1-2-1, same seeds without / with): nobody of ours behind their most advanced player while they have the ball 24.9 % -> 13.1 % of the time; the far wall held while we have the ball 2.8 % -> 16.5 %; goals per match person 2.00 -> 1.75, computer 0.83 -> 0.75; shots 5.67 -> 4.00 and 2.88 -> 2.58; passes to a teammate 17.0 -> 20.2. Films: `tests/sheet_film.tscn`. Not tested on a phone; no APK (the user said to wait). branch `claude/tactics-wing-121`.
- 2026-12-25: `TeamPlays`. Why: the user liked the through pass and asked for new tactics, explained first. Same prepared starts with and without (`study`), within 5 s: counter 120 shots of 187 instead of 34; cut-back 100 goals of 200 instead of 49; overlap 66 shots of 200 instead of 53; third man 18 shots of 64 instead of 7; press back: ball won back 148 times of 200 instead of 112. In whole matches the effect is smaller and noisy (`MATCH PLAYS` lines; the counter was the clearest, about twice as many shots). Balance: 12 computer matches 4.67 goals, 15.2 shots (3.50 / 13.2 before); `balance_lab`, 18 matches on normal: human side 3.67 goals (2.83), computer 1.67 (1.28), shots 8.7 to 4.3 (7.1 to 4.0). Not tested on a phone.
- 2026-12-24: created. Why: the user asked for the long pass on the ground between two or three defenders, arriving in front of the running teammate, and a second part of the page for tactics. 12 computer matches with the same seeds: through passes to a teammate 54 of 90 -> 78 of 87; all passes 69 -> 73 %; goals 4.50 -> 4.08, shots 14.25 -> 13.3, saves 5.4 -> 5.0. Not tested on a phone.

## Do not undo
- With a sheet, the far-side player does not follow a man to the ball side: the user saw the whole team on the ball side and the far side empty after a loss (2026-12-27).
- A sheet's wide player never runs to offer a pass: with it, the offer runs pulled him off his wall and backward (far wall held only 7.5 % instead of 16.5 %).
- The last man of a sheet is not always the DEF: when the person plays the DEF, or he is caught up the court, the deepest computer player takes the job (user's rule: there is always one behind).
- Press back needs two at the ball. With one presser and the second on the easy pass, fewer balls were won back than without it (102 against 112 of 200).
- The counter does not start with an opponent on the ball winner (`counter_room`): he needs help near him.
- `press_back_chance` stays low on easy and normal: the user found the game too hard before 0.9.11.
- On the page the cut-back is `pull_back`: `cut_back` is already a movement there.
- The runner aims at the meeting point, not past it: aiming 1.5 m further made him miss the ball, which went out.
- The computer passes to the runner it chose (`PlayerIntent.through_to`), not to the one nearest the aim.
- The page is one artifact for movements and tactics (user request); `tactics.json` uses the bodies of `bodies.json`.
- The recordings show real play chosen among several starts, not a script. Keep them out of the project folder.

## How to check after a change
- `tests/sheet_test.tscn` (in CI): `SHEET TESTS DONE: 0 failure`. `balance_lab -- formation=1-2-1 sheet=0` then `sheet=1`, same seeds: the `shape exposed` / `shape their ball` and `shape far wall held` / `shape our ball` keys.
- `tests/plays_test.tscn` (in CI): `PLAYS TESTS DONE: 0 failure(s)`; `match_sim_test`: `MATCH PLAYS` lines (add `play=0.5` to compare played and not played).
- `tests/match_sim_test.tscn -- seeds=11,22,...`: the `MATCH THROUGH` line, against the version before with the same seeds (six matches at least: one match says little).
- `tests/kick_power_test.tscn`: "a tap plays the ball on the ground between two defenders".
- If `mouvements.glb` "failed loading" appears, delete `.godot/imported/mouvements*` and import again.

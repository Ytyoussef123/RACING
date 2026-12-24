# Tactics (through pass between defenders, and the "Tactiques" page)

Last change: 2026-12-24, created (branch `claude/project-thread-uu7uho`).

## What it does now
- **Through pass on the ground** (`ThroughLane`): a tap on THROUGH, and the computer's players, look for a spot in front of the runner that the ball reaches when he does, before any opponent. Several spots are tried (`through_lane_leads` x `through_lane_sides`); each gives a ball speed; every opponent's arrival is compared with the ball's all along its way. A spot is refused when an opponent is there first or the ball comes too fast (`through_lane_arrive_speed`).
- A held THROUGH keeps the power bar's meaning: the bar chooses how far ahead.
- The computer's carrier plays it only with a margin (`through_lane_min_margin`); if the way closes while his leg swings he plays a plain pass. A teammate who sees an open lane starts his run more often (`ai.json` `run_open_lane_mult`).
- The runner meets the ball in his stride and goes on toward the goal (`ReceiveAssist.run_onto`, only after a through pass: `Possession.last_through`).
- Quality by player is ready but no special player is made yet: `through_error_degrees` (accuracy) and `through_lead_mult` (vision) come from the stats.
- **3D page, part "Tactiques"**: five situations with all ten players, the ways drawn on the ground (yellow ball, red shot, blue runs), each player's job, the steps of the action. Two are shown before / new.

## Where it lives
- Code: `scripts/gameplay/through_lane.gd`, `kicks.gd` (`through_ball`), `receive_assist.gd` (`run_onto`), `scripts/ai/` `carrier_ai.gd` (`_through_lane`), `attack_roles.gd` (`_maybe_run`), `support_ai.gd`; `ball_physics.gd` (`speed_to_roll`, `speed_after`).
- Numbers: `data/config/player.json` `through_lane_*`, `receive_run_on_distance`; `ai.json` `run_open_lane_mult`.
- Recording: `tests/tactics_lab.tscn`, `tactics_lab_cases.gd` (who stands where; both team brains play). Page: `tools/motion_lab/index.html`, `tactics.js`, `pack_tactics.py`.

## How to use
    godot --headless --path . res://tests/tactics_lab.tscn -- only=through_middle seed=74 any=1 out=/tmp/a.json
    godot --headless --path . res://tests/tactics_lab.tscn -- only=through_middle study=60
    python3 tools/motion_lab/pack_tactics.py <page folder with bodies.json> now=/tmp/a.json,... [old=/tmp/b.json,...]
Seeds on the page: through_middle 74, through_side 41, one_two 155, switch_play 11, defend_block 42.

## History (newest first)
- 2026-12-24: created. Why: the user asked for the long pass on the ground between two or three defenders, arriving in front of the running teammate, and a second part of the page for tactics. 12 computer matches with the same seeds: through passes to a teammate 54 of 90 -> 78 of 87; all passes 69 -> 73 %; goals 4.50 -> 4.08, shots 14.25 -> 13.3, saves 5.4 -> 5.0. Not tested on a phone.

## Do not undo
- The runner aims at the meeting point, not past it: aiming 1.5 m further made him miss the ball, which went out.
- The computer passes to the runner it chose (`PlayerIntent.through_to`), not to the one nearest the aim.
- The page is one artifact for movements and tactics (user request); `tactics.json` uses the bodies of `bodies.json`.
- The recordings show real play chosen among several starts, not a script. Keep them out of the project folder.

## How to check after a change
- `tests/match_sim_test.tscn -- seeds=11,22,...`: the `MATCH THROUGH` line, against the version before with the same seeds (six matches at least: one match says little).
- `tests/kick_power_test.tscn`: "a tap plays the ball on the ground between two defenders".
- If `mouvements.glb` "failed loading" appears, delete `.godot/imported/mouvements*` and import again.

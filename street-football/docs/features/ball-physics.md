# Ball physics

Last change: 2026-12-27, the ball stays in the goal (branch `claude/project-thread-7kcxwi`). Before that: 2026-12-22, new look of the courts and ball (no physics change) (branch `claude/project-thread-pg22pv`). Before that: 2026-11-14, ball rolling matches its drawn size, kick-related code in `ball_handling.gd` adapted (branch `feature/player-motion`, commit `1983d1f`)

## What it does now
- Look of the courts (since 0.8.0): `CourtBuilder` + `CourtBatch` (one mesh per material), `CourtMaterials`, `CourtLight`, `CourtScenery`; numbers in `court_look.json`; per court: `wall_texture`, `scenery`, colors `area`, `fence`. Collisions (`CourtBounds`) are unchanged.
- Custom simulation, no Godot RigidBody: gravity, ground bounces, rolling friction, air drag, curve (spin), walls, posts, crossbar, nets. Same result on every phone.
- Pure simulation in `scripts/physics/` (no nodes), so it is testable headless and ready for online sync.
- Ball physics radius is 0.11 m. The ball is drawn 1.2x bigger (1.5x until 2026-12-23, the user found it too big) (`ball_visual_scale`) so it reads on a phone. Physics did not change with the scale. Its rolling animation turns at the speed of the drawn size (since 2026-11-14).
- Cage courts (Concrete Cage, Rooftop Cage) have walls: the ball bounces off the boards. Open Lot and Beach Court have no walls: the ball leaving the court gives OUT and a restart.
- Goals are 3 m wide, 2 m high, 1 m deep with nets; the ball bounces off posts and crossbar.
- **In the goal (2026-12-27):** `ball.in_goal` is set when the ball goes over the line between the posts and under the bar (found on its way between two steps), and stays until it is back in front of the line. While it is set the net holds it on all sides: it leaves 5% of the speed into it (`net_restitution`) and slows the ball sliding along it (`net_grip`). Once the whole ball is over the line it can no longer leave: its speed toward the pitch is never more than what stops by itself 0.2 m behind the line (`goal_hold_brake`, `goal_hold_margin`). A ball that touches the net from outside stops against it.
- Courts: Concrete Cage and Rooftop Cage 42 x 25 m, Open Lot 40 x 23, Beach Court 38 x 23 (since 2026-11-16; goals unchanged). Surfaces per court: Beach Court (sand) slows the ball (friction x1.9, bounce x0.7), Rooftop Cage is a little faster and bouncier (friction x0.9, bounce x1.05). The prediction copy of the ball keeps the surface.
- A prediction copy (`BallPhysics.copy()`) is stepped by the receive assist and the AI.

## Where it lives
- Code: `scripts/physics/ball_physics.gd` (BallPhysics): `step`, `kick`, `place`, `apply_surface`, `copy`, `report_hit`, `is_on_ground`, `horizontal_speed`; `_resolve_ground`, `_apply_rolling`, `_apply_curve`.
- Code: `scripts/physics/court_bounds.gd` (CourtBounds): `resolve` (walls, posts, crossbar, net, OUT event).
- Code: `scripts/gameplay/ball.gd` (Ball): the node, `simulate`, visual scale, rolling rotation, shadow. `scripts/gameplay/goal_detector.gd` (GoalDetector): `check`. `scripts/gameplay/court_builder.gd`: builds the 3D court. `scripts/data/court_data.gd` (CourtData): loads a court (`ball_friction_mult`, `ball_bounce_mult`). `scripts/gameplay/match.gd` applies the surface (`apply_surface`).
- Numbers: `data/config/ball.json` -> `radius` 0.11, `gravity` 9.81, `air_drag` 0.12, `rolling_friction` 1.6, `rolling_drag` 0.25, `stop_speed` 0.05, `ground_restitution` 0.55, `ground_bounce_friction` 0.92, `min_bounce_speed` 0.6, `wall_restitution` 0.7, `post_restitution` 0.6, `net_restitution` 0.05, `net_grip` 0.5, `goal_hold_brake` 1.2, `goal_hold_margin` 0.2, `curve_accel` 9.0, `curve_ground_factor` 0.25, `spin_decay` 0.8, `max_spin` 1.0.
- Numbers: `data/config/animation.json` -> `ball_visual_scale` 1.2.
- Courts: `data/courts/*.json` (`cage_concrete`, `open_lot`, `rooftop_cage`, `beach_sand`): size, `walls`, `wall_height`, `ball_friction_mult`, `ball_bounce_mult`.
- Tests: `tests/physics_smoke_test.gd`: "rolling ball stops", "ball bounces lower and settles", "side wall bounces the ball", "goal detected at +x", "ball stays in the net", "post bounces the ball back", "shot over the bar is no goal", "open court reports OUT". Sand surface check in `tests/progression_test.tscn` (ball rolls about half as far).

## History (newest first)
- 2026-12-27: the ball stays in the goal. Before, 68% of the goals tried came back out: the net sent back 15% of the speed, and a ball faster than about 7 m/s sideways was beyond the side net after one step, so it was put back on the court. Why: user's phone test of 0.9.18. Branch `claude/project-thread-7kcxwi`.
- 2026-12-22: textured courts, real shadows and light, finished Concrete Cage with a street around it, 32-panel ball. No physics change. Branch `claude/project-thread-pg22pv`.
- 2026-11-16: courts enlarged again, the user's size: cage courts 36 x 22 -> 42 x 25 m, `open_lot` 34 x 20 -> 40 x 23, `beach_sand` 32 x 20 -> 38 x 23; goals (3 x 2 m) and goal areas unchanged. Ball physics unchanged. Branch `feature/windup-slide-pitch`, commits `7c9b167`, `4b3355d`.
- 2026-11-14: the ball's rolling now matches its drawn size (it turned at the physics size before). Part of the player-motion work. Branch `feature/player-motion`, commit `1983d1f`.
- 2026-11-14: court surfaces: `ball_friction_mult` and `ball_bounce_mult` (sand 1.9 / 0.7, rooftop 0.9 / 1.05) for the two new courts, so courts feel different. Branch `feature/progression`, commit `f78448c`.
- 2026-11-14: ball drawn 1.2x bigger (1.5x until 2026-12-23, the user found it too big) than its physics size to read on a phone (look only). Ball hits (ground, wall, post, net) feed the match events channel for sounds and effects. Branch `feature/polish`, commits `cff05f4`, `16fa679`.
- 2026-11-14: courts enlarged from 30 x 18 m to 36 x 22 m (center circle 3 m, goal areas 3.5 x 8 m, goals unchanged) after the user said the pitch felt too small and crowded. Branch `feature/five-v-five`, commit `6055f1d`.
- 2026-11-14: Phase 2: custom ball physics with walls, posts, crossbar, nets, curve; courts Concrete Cage (walls) and Open Lot. Chosen over RigidBody for predictable, JSON-tunable, identical-everywhere behavior. Branch `feature/core-match` (merged into `main`), commit `19add2a`.
- 2026-11-14: Phase 1 setup: `Config` autoload that loads `data/config/*.json`. Branch `feature/phase1-setup` (`main`), commit `3193378`.

## Do not undo
- Whether the ball is in the goal is remembered (`in_goal`), never judged from its place alone: in one step a fast ball is already beyond the net.
- Custom physics, not RigidBody: predictable, tunable from JSON, same on every phone, ready for online sync.
- The ball is drawn 1.2x bigger (1.5x until 2026-12-23, the user found it too big) than its physics size (`ball_visual_scale`) so it reads on a phone. The rolling animation uses the drawn size. Do not change the physics radius to fix the look.
- Keep `scripts/physics/` free of nodes (pure simulation).
- Surface numbers stay in court data (sand slower, rooftop bouncier); the prediction copy must keep the surface.
- Near-side fence is not drawn (it would hide the play); the physics walls are still there.
- Rename trap: never give a class the name of a Godot built-in (see `CLAUDE.md`).

## How to check after a change
- `tests/goal_net_test.tscn` (about 700 goals on each court; none may come out). To see it: `tests/goal_net_film.tscn`.
- CI: `tests/physics_smoke_test.tscn` (checks listed above) and `tests/progression_test.tscn` (sand surface).
- `MATCH BALANCE` line of `tests/match_sim_test.gd` (goals, shots, saves; the ball must never stay stuck: "longest stuck ball").
- Screenshot tour and motion study images (ball size and shadow).
- Phone test: both cage and open courts, wall bounces, goals, OUT.

# Method: the ball, the net and the walls

Feature file: `../features/ball-physics.md`. Written on 2026-12-27.

## Steps

1. Count the fault first, with hundreds of shots without a screen (`tests/goal_net_test.gd` is the model):
   it says how often it happens and which shots do it.
2. Correct in `scripts/physics/` (no nodes there), numbers in `data/config/ball.json`.
3. Run the same shots on the old and the new version.
4. Film the same shots in both (`tests/goal_net_film.tscn`; its first lines give the command).

## Problems we had, and what fixed them

| What was seen | Cause | Fix |
|---|---|---|
| "After a goal the ball enters the net and bounces back out" (2026-12-27) | The net sent back 15% of the speed | It leaves 5%, and a ball wholly over the line stops before it |
| The same, on shots from the side | In one step (1/60 s) a fast ball moves up to 0.5 m: it was beyond the net, so no longer "in the goal", and was put back on the court | Remember that it went in (`in_goal`); look at its way between two steps, not only at its place |

## Check before showing

- [ ] `goal_net_test` and `physics_smoke_test`: 0 failure.
- [ ] Goals per match (`MATCH BALANCE`) before and after.
- [ ] Every court: sand and rooftop have another friction and bounce.

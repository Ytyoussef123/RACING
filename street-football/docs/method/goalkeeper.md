# Method: the goalkeeper

Feature file: `../features/ai.md` (keeper parts). A keeper fault costs a goal, so each one gets its
own test, played many times.

## Steps

1. Write the fault as a scene that can be repeated: where the ball, the opponent and the keeper are.
2. Put it in `tests/keeper_test.gd` and count over 12 to 36 tries **before** the fix. One try proves nothing.
3. Fix it: `scripts/ai/keeper_restart.gd` (holds, puts down, looks, plays), `keeper_outlet.gd` (to whom),
   `scripts/gameplay/keeper_hands.gd`. Numbers: `keeper_*` in `data/config/`.
4. Count again, then check the goals per match: a stronger keeper lowers them.
5. Show a video of the whole restart.

## Problems we had, and what fixed them

| What was seen | Cause | Fix |
|---|---|---|
| Pushed into his goal with the ball | The bodies pushed him like any player | Nobody pushes him when he holds the ball: 0 goals in the test |
| Gives the ball to the opponent in front of him | He looked only at his teammates | `KeeperOutlet`: only a teammate who gets there first, else he waits, steps aside or kicks long: 12 of 12 to at most 1 of 12 |
| Plays too fast after a save | 1 to 2 s, never put the ball down | Holds 2 s, puts it down when nobody is near, passes: 4 to 5 s |
| Clears a pass although nobody is near | He lost patience too soon | `keeper_patience_feet_seconds` 3.0 |
| The ball is stolen while he is on the ground | A caught ball could be stolen | `Dribbling.can_steal` refuses it |
| A normal pass to him goes past his feet into the net, no pressure (2026-12-27) | The person takes him over with the stick still held toward the goal: he ran in with the ball. Tests with the stick let go never showed it | `BackPass`: the old direction is ignored; 343 of 834 to 0 (`tests/back_pass_lab.tscn`) |

## Check before showing

- [ ] Alone, pressed from the front, pressed from the side, after a dive: all four.
- [ ] A pass back to him with the stick let go, held 0.4 s, and never let go (`back_pass_test`).
- [ ] His pass goes to a teammate; the restart takes 4 to 5 s.
- [ ] Saves and goals per match close to before.
- [ ] `keeper_test`, `match_sim_test`: 0 failure.

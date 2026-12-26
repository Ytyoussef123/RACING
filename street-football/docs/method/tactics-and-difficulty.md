# Method: tactics, the computer's players and the difficulty

Feature files: `../features/tactics.md`, `team-movement.md`, `ai.md`, `passing-and-receiving.md`.

## Steps: a new tactic

1. Explain the idea first, with its logic: who runs, where, why the defenders are in trouble. The
   user chooses before any code.
2. Prepare the situation in `tests/tactics_lab_cases.gd`: who stands where.
3. Build it in `scripts/ai/` (`team_plays.gd` gives each one a part for some seconds). The person's
   own player never gets a part.
4. Compare **the same starts** with and without it, 150 to 200 times:

       godot --headless --path . res://tests/tactics_lab.tscn -- only=<case> study=200 [noplay=1]

5. Then whole matches (`match_sim_test`, `balance_lab`): a tactic that wins alone can change little,
   or harm the balance.
6. Show it on the page, part "Tactiques": the ways drawn on the ground, before / new.

## Steps: the difficulty

1. Make the complaint a measure: "too hard" was balls taken from the person, passes lost and goals received.
2. Measure with `BalanceBot`, a robot that plays the person's side with human delays:

       godot --headless --fixed-fps 60 --path . res://tests/balance_lab.tscn -- seeds=1,2,3 difficulty=normal seconds=120

3. **At least 18 to 24 matches**, the same seeds before and after. Six matches gave 1.5 goals where 18 gave 2.6.
4. Change `data/config/ai.json`, one value per difficulty. Then check easy, normal **and** hard.
5. The robot is not the user. The phone has the last word, and a change of the number of goals is the user's choice.

## Problems we had, and what fixed them

| What was seen | Cause | Fix |
|---|---|---|
| Too hard: the ball is taken too fast, passes are lost | No human delay for the computer | `steal_wait`, `pass_reaction`, fewer tackle attempts: balls taken 10 to 4 per match, passes lost 31 to 22 % |
| Through passes cut or too long | The pass aimed at the runner, not at the meeting point | `ThroughLane` compares the arrival of the ball with every opponent's: 54 of 90 to 78 of 87 reach a teammate |
| The runner misses the ball, it goes out | He aimed 1.5 m further than the meeting point | He runs to the meeting point itself |
| Pressing after a loss works less than nothing | One man at the ball, one on the pass | Two at the ball: 148 balls won back of 200, against 112 |
| Teammates hide behind the opponents, nobody to pass to | They kept their place | They come to offer a pass (`offer_run.gd`), marking is looser (`mark_late`) |
| Goals fall little by little (3.2 to about 2.2 per match) | Several small changes, each one fine alone | Measure after **joining** the branches, tell the user, retune only with a yes |

## Check before showing

- [ ] Same starts, with and without: the number is clearly better.
- [ ] Goals, shots, balls lost and passes in whole matches, on the same seeds.
- [ ] The person's player is never moved by a tactic.
- [ ] Easy is easy: `press_back_chance` and `play_chance` stay low there.
- [ ] `plays_test`, `offer_test`, `team_ai_test`, `match_sim_test`: 0 failure.

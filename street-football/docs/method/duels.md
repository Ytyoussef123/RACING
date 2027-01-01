# Method: duels, tackles and fouls

Feature files: `../features/defending.md`, `../features/fouls.md`.

## Steps

1. Look at the reference image by image and write the **story** of the duel: they run side by side, lean on each
   other, lose their balance, one falls, gets up. Agree on the story before the code.
2. Measure "before": `tests/duel_lab.tscn` (duels, staggers, falls) and `tests/balance_lab.tscn`
   (balls lost, goals), at least 18 to 24 matches.
3. The rule goes in `scripts/gameplay/body_duel.gd` and `footing.gd`; the numbers in
   `data/config/player.json` (`duel_*`), the force of the computer in `ai.json` (`duel_force`, one per difficulty).
4. The movement comes after the rule: `stumble`, `fall_light`, `brace_*`, `duel_lean_degrees`.
5. Measure again with the same seeds. Change **one number at a time**.
6. Show a video of the duel, and the numbers in one sentence.

## Problems we had, and what fixed them

| What was seen | Cause | Fix |
|---|---|---|
| At a walk they touch for a quarter of a second and the ball is gone (2027-01-01) | The duel asked for two men running the same way, and a steal or a tackle came first | `HoldOff`: they lean, nobody steals, the first to lose his footing gives way. Stage it in front, at the side and at his back, and count how long they touch |
| From the match camera the duel looks right, from near his arm comes out of the other one's back and the chests are one in the other (2027-01-01) | He leaned 20 degrees over his feet whatever room there was; the elbow kept its side, toward the other man | Measure trunk to trunk and elbow to trunk in every picture, and look from near, from two sides, before the film. The lean gets only the room there is, the elbow goes down and back |
| In a staged duel the opponent stands still or walks away (2027-01-01) | The kick-off rule was still waiting (`ctx.kick_off_by`) | Set it to null in the scene |
| He leans away from the opponent | A sign error | Look at the direction in a picture, both sides |
| The person loses the ball 50 % more, twice the fouls | The chaser ran too far ahead (`duel_run_lead_seconds` 0.3) | 0.1. Don't raise it |
| The opponents take the ball too fast | An opponent could steal at once | `steal_wait` per difficulty |
| Too many slides | | Standing tackle most of the time, `slide_tackle_chance` 0.25 in `ai.json` |
| A slide counted "from behind" when running beside | The rule looked only at the way they ran | He must really be behind |
| The tackler stops on the ball | | He plays the ball past the man and runs on |

## Check before showing

- [ ] They lean **toward** each other, bodies don't enter each other, no shaking.
- [ ] The strong player holds longer. A normal player can still win.
- [ ] About two falls in a match, not ten. He is up again in about 2 s.
- [ ] Balls lost, fouls and goals of the person: close to before, on the same seeds.
- [ ] When his player is on the ground, the person gets another one.
- [ ] `duel_test`, `fouls_test`, `match_sim_test`: 0 failure.

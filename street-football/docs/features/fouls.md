# Fouls and injuries

Last change: 2026-12-25, created (branch `claude/project-thread-uxabsz`).

## What it does now
- A sliding tackle that reaches the man and not the ball may be a foul: `foul_slide_chance` 0.3 from the front or side, `foul_slide_behind_chance` 0.8 from behind. A standing tackle on his leg: `foul_stand_chance` 0.12, +0.5 from behind. Charging the keeper who holds the ball in his area is always a foul.
- The player who is hit falls (recorded falls, forward or backward), stays down, gets up. With luck `injury_chance` 0.3 (+0.15 from behind) he is hurt: longer on the ground, then limps and runs slower (`injury_move_factor` 0.85) for `injury_seconds` 25. He never leaves the match. No cards.
- Play stops, a message says FOUL, the free kick is taken where it happened. The result screen counts the fouls.
- Players on the ground are not passed to, marked for a pass or chosen by the keeper.
- Measured (8 matches of 2 minutes, `balance_lab`): 1.2 fouls by the stand-in for a person, 0.4 by the computer.

## Where it lives
- `scripts/gameplay/fouls.gd` (`Fouls`), called by `tackle_rules.gd` and `shoulder_charge.gd`; `Player.fall()`, `is_down()`, `injury_left`; `restart_placer.gd`; `match.gd` (`_check_play`).
- Numbers: `player.json` `foul_*`, `injury_*`, `free_kick_*`; `animation.json` `fall_*`, `limp_*`; `match.json` `foul_message_seconds`, `foul_hurt_message_seconds`; `ai.json` `slide_tackle_chance`.
- Movements: `tools/players/build_motions.py` (`chute_avant`, `chute_arriere`). Test: `tests/fouls_test.tscn`.

## Possible next steps
- Yellow and red cards, penalties for a foul in the area (today: a free kick where it happened).

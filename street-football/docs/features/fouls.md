# Fouls and injuries

Last change: 2026-12-28, a player brought down gets up as in the user's two files (branch `claude/standing-up`). Before that: 2026-12-26, "from behind" made stricter, fewer fouls just after a shoulder duel (branch `claude/project-thread-3tthuk`). Before that: 2026-12-25, created (branch `claude/project-thread-uxabsz`).

## What it does now
- A sliding tackle that reaches the man and not the ball may be a foul: `foul_slide_chance` 0.3 from the front or side, `foul_slide_behind_chance` 0.8 from behind. A standing tackle on his leg: `foul_stand_chance` 0.12, +0.5 from behind. Charging the keeper who holds the ball in his area is always a foul.
- A slide counts as from behind only when the tackler really is behind (before 2026-12-26, running the same way was enough).
- A slide just after a shoulder duel: foul chance x `foul_duel_mult` 0.25.
- A fall in a shoulder duel is not a foul (see `defending.md`).
- The player who is hit falls (recorded falls, forward or backward), stays down, gets up as in the user's own files (since 2026-12-28, `GetUp`, see `defending.md`; hurt: over a knee as before). With luck `injury_chance` 0.3 (+0.15 from behind) he is hurt: longer on the ground, then limps and runs slower (`injury_move_factor` 0.85) for `injury_seconds` 25. He never leaves the match. No cards.
- Play stops, a message says FOUL, the free kick is taken where it happened. The result screen counts the fouls.
- Players on the ground are not passed to, marked for a pass or chosen by the keeper.
- Measured (8 matches of 2 minutes, `balance_lab`, 2026-12-25): 1.2 fouls by the stand-in for a person, 0.4 by the computer. With the duels (2026-12-26, normal, 8 matches, noisy): 10 -> 15 fouls in all.

## Where it lives
- `scripts/gameplay/fouls.gd` (`Fouls`), called by `tackle_rules.gd` and `shoulder_charge.gd`; `Player.fall()`, `is_down()`, `injury_left`; `restart_placer.gd`; `match.gd` (`_check_play`).
- Numbers: `player.json` `foul_*`, `injury_*`, `free_kick_*`; `animation.json` `fall_*`, `limp_*`; `match.json` `foul_message_seconds`, `foul_hurt_message_seconds`; `ai.json` `slide_tackle_chance`.
- Movements: `tools/players/build_motions.py` (`chute_avant`, `chute_arriere`). Test: `tests/fouls_test.tscn`.

## History (newest first)
- 2026-12-26: a slide is "from behind" only when the tackler is behind; `foul_duel_mult` 0.25 for a slide just after a shoulder duel. Part of the duels work (`defending.md`). Not tested on a phone, no APK. Branch `claude/project-thread-3tthuk`.
- 2026-12-28: getting up as in the user's files (see `defending.md`). Branch `claude/standing-up`.
- 2026-12-25: created: fouls, falls, injuries, free kick. Branch `claude/project-thread-uxabsz`.

## Possible next steps
- Yellow and red cards, penalties for a foul in the area (today: a free kick where it happened).

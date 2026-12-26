# Method: the replacements

Feature file: `../features/match-flow.md`.

## Steps

1. The screen (pause, REPLACEMENTS) follows [screens.md](screens.md). Who is on the bench:
   `scripts/gameplay/match_bench.gd`. The change itself: `Player.become()`.
2. The newcomer takes **everything of the place** (position, role, ball) and brings **everything of
   himself** (name, number, body, stats, energy).
3. His body follows the same rule as at the kick-off (`BodyDress.crew_man`), so he keeps his look.
4. Anything new that belongs to a player (a stat, a look, a sound) must also pass through `Player.become()`.

## Situations that need care

| Situation | What we do |
|---|---|
| Change during a goal celebration | It waits for the kick-off |
| No keeper left | A warning on the screen |
| The one who goes off has the ball | The newcomer has it |
| Several changes at once | Nobody appears twice |
| A tired player | He rests on the bench and can come back |
| The opponent | Only My Crew has a bench: no button in other matches |

## Check before showing

- [ ] Right face, body, name, number and power, for each player of the bench.
- [ ] Two players never have the same number, and there is one body only at the place.
- [ ] The commentator tells who comes on.
- [ ] `replacements_test`, `commentary_test`, `ui_flow_test`: 0 failure.

# Our method

How we make things in this game, step by step, so that the next one is right much sooner. Written on
2026-12-26 from everything done and corrected until version 0.9.17.

Each page has the same three parts: **Steps** (in order), **Problems we had, and what fixed them**,
**Check before showing**. The feature files (`../features/`) say what the game does now and why;
these pages say **how to do the work**. Read both before you start.

| You want to... | Page |
|---|---|
| Add a new player (from a Meshy model) | [new-player.md](new-player.md) |
| Add or change a movement or an animation | [movements.md](movements.md) |
| Add or change a goal celebration | [celebrations.md](celebrations.md) |
| Change duels, tackles or fouls | [duels.md](duels.md) |
| Change tactics, the computer's players or the difficulty | [tactics-and-difficulty.md](tactics-and-difficulty.md) |
| Change the goalkeeper | [goalkeeper.md](goalkeeper.md) |
| Change a menu, a button, the scoreboard, the lines on the ground or the camera | [screens.md](screens.md) |
| Change the commentary | [commentary.md](commentary.md) |
| Change the replacements | [replacements.md](replacements.md) |
| Join the work of several branches and make the APK | [apk.md](apk.md) |

## The way of working, for every subject

1. **Say what you understood** in simple words. When the user says "tell me what you have understood"
   or "don't start", change nothing until the yes.
2. **Read** the page here and the feature file ("Do not undo").
3. **Record "before"** with the same tool, the same seed and the same camera that will make "after".
   Without it nobody can see whether it is better.
4. **Look image by image** and list the faults, the worst first. Correct one subject at a time.
5. **Check in a real match**, not only in the 3D page: the light, the speed and the other players
   change everything.
6. **Show before / after** (picture or video), say what is not tested on a phone, and let the user
   choose. For a menu or a button: pictures of 2 or 3 designs first, code after the choice.
7. **Write it down:** `JOURNAL.md`, the feature file, and here if we learned something.
8. **No APK until the user asks for one** (see [apk.md](apk.md)).

## Add what we learn

When the user corrects something, or a fix took more than one try:

- Add a line to the "Problems" table of the page: what was seen, the cause, the fix. Use the user's
  words for what was seen: next time, that is how it will be described again.
- If a check would have caught it before the user did, add it to "Check before showing".
- If a step was wrong or missing, correct the step. Don't leave the old one beside it.
- A new subject gets a new page and a line in the table above.
- Date the line. Never write a lesson that we did not live: no general advice.

## What the user likes (true for every subject)

- Players: upright, proud, stylish street players, each with **his own** clothes and body.
  "Don't modify it."
- Movements: normal real speed, never slow motion, one natural gesture without a stop. The player
  answers the thumb at once.
- Colors: no orange. Blue night court. Dark capsule scoreboard, top left, like on TV.
- Real football distances and the feel of eFootball. The videos of other games are a **model for the
  feel**: never take their files, players, names or pictures.
- Fingers and other tiny details don't matter; the silhouette, the posture and the face do.
- Reference video: first check **what** it shows. Twice it was another game, not ours.
- The user often dictates: a strange word is usually a near one ("aircraft" = APK, "paths" = passes,
  "pass lent" = long pass). Say how you read it.

## Tools used everywhere

Run from `street-football/`. After adding a script with a `class_name`, a picture or a sound, import first.
Let the import finish (about 80 s on 4 cores after the bodies have changed, no time limit on it): cut short, it says nothing and then `clothes_test`, `shoulders_test` and `back_joints_test` fail for missing pictures and bones (2026-12-30).

    godot --headless --path . --import
    godot --headless --path . res://tests/<suite>.tscn --quit-after 3000

A suite has passed only when it prints its line `... DONE: 0 failure` and no `SCRIPT ERROR`. No suite judges beauty: that is
done with pictures. Rendered pictures need `xvfb-run -a` and `--rendering-driver opengl3`.

| To see | Tool |
|---|---|
| Any movement, on any man, from any side, picture by picture, with marks (bones, feet, balance, the ball's way, why) | `tests/test_room.tscn` (`../features/test-room.md`) |
| Every movement at every pace and in every direction: what is not good enough, before and after | `tests/sweep.tscn`, `tools/motion_lab/sweep.py` |
| One movement alone, before / new | `tests/motion_lab.tscn`, `tools/motion_lab/pack.py` |
| How movements follow each other | `tests/series_lab.tscn` (its `LINK` lines), `tools/motion_lab/pack_series.py` |
| Everybody in a real match, faults found by itself | `tests/match_film.tscn`, `tools/motion_lab/audit.py` |
| Bodies and faces in the light of a court | `tests/look_lab.tscn` |
| The user's men beside his own files, in the light of a court | `tests/player_look.tscn` |
| A goal celebration | `tests/celebration_film.tscn`, `tests/celebration_video.tscn`; from all sides and very near: `tests/close_film.tscn`, `tools/motion_lab/inside.py` |
| Difficulty, goals, steals | `tests/balance_lab.tscn` |
| A tactic | `tests/tactics_lab.tscn` (`study=200`) |
| Every screen of the game | `tests/screenshot_tour.tscn` |

The first lines of each test file and tool say how to use it. Keep recordings and films out of the
project folder: a `.json` left there goes into the APK.

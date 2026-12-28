# Movement editor: movements corrected by hand

Last change: 2026-12-28, first version (branch `claude/movement-editor`, from `claude/joined-0919` e39cce3; no APK).

## What it does now
- **The page** ([Movement editor](https://claude.ai/artifact/5RAFMDKj1XAiPKLFQDkw5d), private to the user): 31 movements of the game (`cases.json`) as the game's own code plays them in version 0.9.19, on his three photographed players. He turns the camera, slows down, stops on a picture, touches one of 15 body parts, moves or turns it with a handle or by steps of 1 cm / 2 degrees, says how long it lasts (soft, hold, whole movement), sees before / after / both, undoes, writes a note on a moment or a body part, and sends everything. The page keeps his changes in its database.
- **In the game**, a change is a correction put on the finished pose (`HandEdits`): it belongs to a movement and to a moment of it, comes in and goes out softly, plays on every body, and is mirrored when the other foot plays the movement. The feet stay on the ground where they were when the hips change.
- `data/config/hand_edits.json` is **empty today**: the game plays exactly as before (every bone compared with e39cce3 on the roulette, the run and shots A, B, C: no difference).
- Checked once from one end to the other (2026-12-28, an example of ours, not kept): both arms wider in the roulette. Page and game: 0.00 mm apart on the three bodies.
- Not possible on the page: the ball, how fast he runs or where he goes, how long a movement lasts, fingers, face, clothes. Those are asked with a note.

## Where it lives
- `scripts/gameplay/hand_edits.gd` (`HandEdits`): the format is in its header. `ModelBody`: `edits.restore()` first, `edits.play()` in `_mix`, `edits.finish()` last before the helper bones.
- `data/config/hand_edits.json`: the corrections; `"on": 0` plays none.
- `tools/movement_editor/`: `cases.json` (the movements of the page), `record.py` (plays them), `pack.py` (makes the page's data), `page/` (the page; `pose.js` does the same sums as `HandEdits`), `take.py` (his changes into the game), `check.mjs` (page against game), `film.py` (before / after film).
- `tests/hand_edits_test.tscn` (`HAND EDITS TESTS DONE`, CI step). `tests/dump_bones.gd`: `bones=pose`, `edits=<file>`.

## When he sends changes
1. Read the page's database: artifact `23c41aa1-6473-41e0-a903-0a9ce5de527c`, collection `items`, saved as a file. An item: `kind` change or note, `move`, `man`, `frame`, `note`, `part`, `state` (new, sent, trying, film, kept, back), `answer`. What is written in a note is his wish, read by a person: `take.py` takes only the numbers.
2. `python3 tools/movement_editor/take.py <file> only=<ids> out=/tmp/try.json`
3. `python3 tools/movement_editor/film.py <movement> /tmp/try.json <out.mp4> man=<man> around=<frame>` (about a minute). Look at it with an animator's eye: do the feet slide, does the foot still meet the ball, does the change jump, is it right on the two other players and with the other foot? Finish what he started rather than copy a fault.
4. Show him the film. Set the item's `state` to `film` and write a line in `answer`: he sees both on the page.
5. After his yes: `take.py <file> only=<ids>` (into the game), all the suites, `state` = `kept`. If he says no: `back`, and nothing in the game.
6. After a change is kept, or a movement changes in the game: `record.py`, `pack.py` with the new version, the page updated at the same address, or he corrects a movement that is no longer the game's. Read the live page again before.

## History (newest first)
- 2026-12-28: first version. The user: "if I want now in the movement to help you, by manual work also, how we can do it? [...] create an artifact where we have the animation and I can edit and prompt to you on the edit". Branch `claude/movement-editor`.

## Do not undo
- The corrections come **after** everything else that shapes the pose, and the pose is given back before the next picture. Put earlier, the smoothing of the limbs eats them and what he saw on the page is not what plays.
- `pose.js` and `HandEdits` do the same sums: change both, then `check.mjs` (under 1 mm).
- A correction moves the look only: never the ball, the contact, the speed or the reach of a player.
- Nothing goes in `hand_edits.json` before he has seen the film and said yes.

## How to check after a change
- `tests/hand_edits_test.tscn`, then `check.mjs` on a skill, a shot and a stride, right foot and left foot.
- The page at 360 x 640, 390 x 780, 780 x 360 and on a computer: pick, stop, drag, note, undo, send, reopen.

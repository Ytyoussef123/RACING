# Method: the commentary

Feature file: `../features/audio-and-effects.md`.

## Steps

1. Write the sentences in `data/commentary/en.json`: short, several for each event, calm in build-up
   play, excited on big moments. Only invented names.
2. Record them with `tools/commentary/record.py` (its first lines say what to install). The voice is
   Kokoro (free licence, commercial use allowed), a mix of two voices: it is nobody's voice. **Never imitate a real commentator.**
3. A new player or crew: record the name too, calm **and** excited. `commentary_test` fails if one is missing.
4. When to speak: `scripts/gameplay/commentator.gd`. How, and what may cut what: `commentary_voice.gd`.
5. Make a video **with the sound** (`tests/commentary_film.tscn`) and give it to the user.
6. Another language: a new file in `data/commentary/`, a voice in `VOICES` of `record.py`, `language`
   in `data/config/commentary.json`.

## Problems we had, and what fixed them

| What was seen | Cause | Fix |
|---|---|---|
| Claude can't hear the voice | | A speech recogniser checks the words; the user judges the tone and the names |
| The voice is too calm for a goal | Kokoro speaks calmly | Pitch raised and widened after the recording |
| He would talk over a goal, or all the time | No order between the sentences | Priorities: a goal cuts a remark, never the opposite; he speaks 25 to 80 % of the time |

## Check before showing

- [ ] Every name and every sentence recorded, the APK only a little bigger (2.6 MB today).
- [ ] A goal is told before the kick-off, the result before the results page.
- [ ] The match is exactly the same with and without the voice (same seed).
- [ ] The switch in Settings works.
- [ ] `commentary_test`: 0 failure. Tell the user clearly: "I can't hear it, please listen."

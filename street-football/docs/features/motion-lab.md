# Motion lab

Last change: 2026-12-25, cases for fouls, face to face and side by side; the page draws the new looks (branch `claude/project-thread-uxabsz`). Before that: 2026-12-24, second part "Tactiques" (branch `claude/project-thread-uu7uho`). Before that: 2026-12-23, 4 pass and control cases added. Before that: created (branch `claude/project-thread-1r8xez`).

- 2026-12-24: cases "cross_stand" and "cross_run" (`crossing.md`).
- 2026-12-24: case "control_turn"; the page draws the photographed skin (`uOld`: the drawn skin of 0.9.9 on the "before" side, `old=` its bodies).
- 2026-12-24: case "head", camera "Tête", and `old=<folder>` in `pack.py`: the bodies and skins of the version before, shown on the "before" side (the shader copy has `uOld`).
- 2026-12-24: the page draws the kit like the game (same folds and edges; `cloth.png` packed by `pack.py`). The clothes do not move there.

## What it does now

- 2026-12-25: the goal celebrations are filmed in a real match (`tests/celebration_film.tscn`, `way=` one of `celebrations`) and packed by `tools/motion_lab/celebrations.py` into a page of their own (`window.only` hides the other parts).

- 2026-12-25: `star=DEF` or `star=WING` lets the user's man of that role play the part each situation is about (`MotionLabCases.about`); the page draws the photographed men (`man_N`, shader `PHOTO`, a short copy of `footballer_photo.gdshader`). `bodies.json` must keep the old bodies as long as `series.json` and `tactics.json` use them. `pack.py ... before=<DEF.json> wing=<WING.json>` writes both; the page chooses with "Défenseur / Ailier". The camera goes back when two players are far apart.
- 2026-12-25: `tools/motion_lab/bvh_case.py <page> <file.bvh>` (after `pack.py`) puts a movement captured by DeepMotion on the star, beside the long pass of the game (case `captured`, only listed when it is packed). It adds the ball and the way forward, which a capture made with a following camera does not have. The user's test came from the free plan (non-commercial only); he then chose it for the game (`player-body-and-animation.md`).
- 2026-12-25: `bvh_case.py` has a table `CASES` (one per captured video: the situation of the game beside it, how many times the video is slowed, and for a control the moments of the ball). It fills the recordings of the three men.
- 2026-12-25: cases `foul_behind`, `foul_front`, `face_to_face`, `side_by_side`; the shader copy has the badge, the face shapes, the build and the short hair of `footballer.gdshader`.
- Shows each movement alone: 24 situations played by the real game code with only the players they need (dribble, turn, pass and control, long pass, three shots, save, feint, roulette, standing tackle won / missed, slide, shoulder duel won / lost, MATCH-UP), in a 3D page: slow motion, frame by frame, free camera, before / new.
- The user looks at a case, says what is wrong, and that case is improved.

- Three tabs: "Mouvements" (this file), "Séries" (`motion-series.md`: `series.js`, `series.json`) and "Tactiques" (`tactics.md`: `tactics.js`, `tactics.json`).

## Where it lives
- `tests/motion_lab.tscn` + `motion_lab.gd` (plays and records bones and ball, 30 per second), `tests/motion_lab_cases.gd` (`MotionLabCases.ALL`: who, where, how long, what each player wants; `want` = the event it must end with, seeds are tried until it does). Not in the APK.
- `tools/motion_lab/pack.py` (packs recordings, bodies and textures), `tools/motion_lab/index.html` (the page; a new case also needs its line in `GROUPS`).

## How to use
    godot --headless --path . res://tests/motion_lab.tscn --quit-after 20 -- out=/tmp/before.json
    (change the movements, record again to /tmp/after.json)
    python3 tools/motion_lab/pack.py /tmp/page before=/tmp/before.json after=/tmp/after.json [old=<folder of the bodies before>]

## Do not undo
- Keep the recordings and the packed page out of the project folder (`*.json` goes into the APK). The page holds finished poses only, never the Mixamo source files.

## History
- 2026-12-24: tab "Séries". Why: user request. See `motion-series.md`.
- 2026-12-24: tab "Tactiques". Why: user request. See `tactics.md`.
- 2026-12-23: created. Why: the user asked to see the animations one by one, and cases such as a player trying to take the ball from another, before going on case by case.

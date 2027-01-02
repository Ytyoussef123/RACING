# Street Football 5v5

Street / neighborhood football for your phone: **5v5 (1 goalkeeper + 4 outfield players)**, quick **3–5 minute matches** on small "hood" courts: concrete, cages, walls, rooftops, beach and parking lots. It is about skills and style, and about building your own squad of fictional players. It is not a FIFA/eFootball copy.

- **Formations (flexible):** 2-1-1, 1-2-1, 1-1-2, 2-2, 1-1-1-1.
- **Positions:** GK, DEF, MID, WING, ATT.

## Status

**Version 0.9.24 (code 33), prepared 2027-01-01:** APK asked for by the user the same day (the one before is 0.9.23). Not tested on a phone. New: each goal is shown again after its celebration, a hard pass stays at his feet and can be played at once, the keeper stops a hard pass back with his foot, and six things learned from the user's eFootball videos: his body low over the ball with open arms, body against body for about a second, a slower turn without the ball, a first-time pass without a slip to the side, MATCH-UP that waits three meters away, and a computer that walks more with the ball. 0.9.23 brought: three speeds with the ball (the stick alone: calm; SPRINT; two pulls of the stick: he pushes the ball about a meter ahead and runs behind it) with real touches and the ball almost never inside a player, short, through and back-heel passes for his playmaker, clothes that look like cloth, shoulders that move like shoulders, and his three detailed men lighter from afar. 0.9.22 brought: slower, more natural turns on the spot with the ball, CLEAR in his half also for a ball nobody has, his pitch kept when the phone closes the game, a directed first control for his winger and his first player and a heavier one for defenders, a defence in zones (one man at the ball, the others close the space), and the long pass of an expert for his playmaker. 0.9.21 brought: whoever has passed walks or jogs turned to his ball until it has arrived, the goal celebration seen from near, the calmer play, the warm-up before the kick-off, his two ways of getting back up, five joints in the back, the defender and the winger with all the detail of his files, and 45 % less work a picture for the phone. 0.9.20 brought the movements he made himself (small chipped crosses, side passes, slide tackle on the run, control with the chest, shot at a jog), the curled shot to both posts, his full model of the striker, the colors of his models, three pitch sizes and a calmer sprint, the snow pitch and the My Team page. 0.9.19 fixed the 4 problems of the 0.9.18 phone test and added the skill moves on SPRINT, the hard shots, the curled shot, the volley, the new cross, the 1-2-1 team sheet, every movement made smoother and the bodies of the defender and the winger as in the user's models. 0.9.18 added natural running and kicking, the City Night court and the new app icon. 0.9.17 brought replacements during the match and English commentary. Earlier rebuild steps: 0.8.0 brought the human players and the finished Concrete Cage court, 0.9.0 the new movement. See the top entry of [JOURNAL.md](JOURNAL.md).

**Phase 7 (progression) is built** (version 0.7.0, version code 7; branch `feature/progression`, created from `feature/polish`, Phase 6, which comes from `feature/menus`, Phase 5, then `feature/player-stats`, Phase 4, then `feature/five-v-five`, Phase 3). Phases 3 to 7 are waiting for the phone test; nothing is merged into `main` yet. Phase 2 (core match) is done and tested on the phone. The match is a 3D low-poly court (36 x 22 m, small goals), 5v5 with AI opponents, a score and a 3:00 clock. An extra branch, `feature/player-motion` (created from `feature/progression`), adds jointed player bodies with a running animation and foot-synced dribbling; it is waiting for the phone test. See [JOURNAL.md](JOURNAL.md) for the phases and the log.

## Players and crews

- 47 fictional players (`data/players/*.json`): 30 in 6 fictional street crews of 5 (`data/teams/*.json`) and 17 free agents (players in no crew: your 7 rookies and the 10 shop players). Crews: Concrete Kings, Rooftop Rebels, Harbor Hounds, Neon Nomads, Parking Lot Pirates, Sandstorm Strikers.
- Each player has a name, nationality, age, height, preferred foot, weak foot, positions, playstyle, skill-move stars, special skills, a look and 25 attributes (0-99).
- The attributes drive gameplay: speed, dribbling, passing, shooting, tackling, strength, stamina, goalkeeper skills and more. Players are placed in the formation slots where their overall rating is best.
- To add or edit players and crews (field names, attribute effects, ratings), see [docs/player-data.md](docs/player-data.md). No code change is needed.

## How to play

Opening screen (`scenes/menus/opening.tscn`, the start scene): tap to start. Then the home page (`scenes/menus/main_menu.tscn`): QUICK MATCH, MY CREW, SHOP, and the gear for SETTINGS. Your coins are shown on it.

- **Quick match**, in 3 steps:
  1. Choose the crews: yours (My Crew by default; the 6 street crews are also available as exhibition teams) and the opponent (a street crew), changed with < and >. Team cards show kit colors, team rating and the 5 players; tap a player to open his card. The away crew wears its alternate kit when the kits clash.
  2. Formation: 2-1-1, 1-2-1, 1-1-2, 2-2 or 1-1-1-1, with your crew standing on the court.
  3. Court and rules: Concrete Cage (walls, the ball bounces off the boards), Open Lot (no walls; after the ball goes out: KICK-IN, CORNER or GOAL KICK for the team that did not touch it last), or the unlocked Rooftop Cage and Beach Court (locked courts are greyed with their price), difficulty Easy / Normal / Hard, match length 3 / 4 / 5 minutes, then PLAY.
- **My crew:** your own squad (see Progression below). The player card shows name, overall, nationality, age, height, foot, positions, playstyle, weak foot, skill moves, special skills and all 25 attributes as bars, in groups with their average.
- **Settings** (saved on the phone): language English / Français, show FPS, touch button size (small / normal / large), Sound on/off, Music on/off, camera view Close / Normal / Wide (Normal by default), Kanderé's model: Real model (the user's full file, 209 000 triangles) or Light model. Music plays in the menus, not in the match by default.
- **Results** after the final whistle: YOU WIN / DRAW / YOU LOSE, score, goals (time, crew, scorer, own goals marked) and match stats (shots, saves, passes completed, balls won, possession). REMATCH or MAIN MENU.
- **Android back button:** quits on the opening screen and the home page, goes back on other screens, pauses or resumes in a match.

Match:

- Crew short names are shown next to the score. A name tag above your player shows "number  name  overall" with a stamina bar (green, orange, red). Sprinting drains stamina; when it is low, top speed drops.

- Your crew is black with a white sash (keeper white) and attacks to the right. The AI team is cyan (keeper purple, formation 1-2-1).
- Top-left: score card with the badge, short name and goals of each crew, and the clock. Top-right: your formation (tap to change it) and the round pause button, which opens the pause menu: RESUME, FORMATION (changes your formation) or QUIT MATCH.
- The team that conceded kicks off. At FULL TIME the results screen opens.
- Rules: one player controls the ball at a time. A tackle in reach has a chance to knock the ball loose; a miss slows the tackler briefly. A keeper holding the ball in his hands can't be tackled. Players push each other apart.
- Your keeper protects the goal by himself. When he has the ball you control him. In his HANDS (name tag shows "(HANDS)") he cannot leave his area: THROW (PASS) to a teammate, LONG BALL (THROUGH), or CLEAR (SHOOT); after 6 seconds he throws by himself. Double tap the joystick to put the ball down at his feet; then he plays like a normal player and can leave the area (and be tackled). He catches only inside his area, and a teammate's pass back to him must be played with his feet (back-pass rule). The opponent keeper follows the same rules; goal kicks start with the ball in the keeper's hands.

Touch (phone):

- **Move:** floating joystick on the left part of the screen (it appears under your thumb).
Four buttons in a diamond (eFootball style). Labels and meaning switch with possession: the attack layout shows when your side holds the ball or touched the loose ball last (your pass or shot is travelling), the defense layout otherwise.

| Position | Attack | Defense | Key |
|---|---|---|---|
| Top-left | THROUGH | MATCH-UP | R |
| Top-right | SHOOT | TACKLE | Space |
| Bottom-left | PASS | SWITCH | E (SWITCH: Q) |
| Bottom-right | SPRINT | PRESS | Shift |

- **SHOOT:** hold to charge (a power bar appears above the player), release to shoot. Turning while shooting curls the ball. A shot always aims at the goal: the stick picks the side (pointing left or right of the goal aims at that post), and with no stick it aims at the corner away from the keeper. Shots can still miss (finishing, distance, weak foot, speed, tight angle, back to the goal). In your own half SHOOT becomes CLEAR: a long, high kick where the stick points, never back toward your own goal.
- **PASS:** goes to the teammate closest to the joystick direction (it does not need to be exactly on the line).
- **THROUGH:** a pass into the space 4 m in front of the receiver, mostly toward the opponent goal and partly along his run, kept inside the court.
- **Walk, run, sprint:** push the joystick softly to walk (with the ball it stays very close), fully to run, and hold SPRINT to sprint (the ball stays close, about 0.5 m ahead). The joystick ring turns yellow in the run zone.
- **Knock-on (with the ball):** pull the joystick hard twice (thumb stays on the screen: edge, back a little, edge again quickly). The ball is pushed 1.3 m ahead and you run onto it and push again, at full speed, until you soften or release the joystick (or pass, shoot or lose the ball). The ring turns orange. A ball pushed ahead can be stolen.
- **SPRINT:** hold.
- **PRESS** (hold SPRINT on defense): with the joystick moved, the player sprints where it points. PRESS alone is the automatic press: he sprints goal-side of the ball carrier, then to the ball, and tackles by himself when in reach. On a loose ball he sprints to where he can meet it.
- **MATCH-UP** (hold): the player shadows the ball carrier goal-side at 1.6 m and follows his moves. No automatic tackle: tap TACKLE.
- **TACKLE:** tap when an opponent is in reach.
- **SWITCH:** jump to the teammate nearest the ball. Switching is also automatic when a pass leaves for a teammate, when a teammate gets the ball, and when defending if a teammate is clearly closer.
- **Receive assist:** the player a pass is aimed at runs to the earliest point of the ball's path he can reach and waits there. The joystick keeps aiming, so a first-time kick goes where you point (forward if the stick is neutral).
- **First-time kicks:** PASS, THROUGH or a shot pressed up to 0.5 s before the ball arrives is kept and played when the ball comes within reach.
- **Shoulder charge:** when your side does not have the ball, double-tap the joystick (F on keyboard) near the ball carrier to push him with the shoulder. Within 1.4 m you win or lose the duel (about 50 % at equal strength); too far, you only lunge and are slowed briefly.
- **Touch dribbling:** the player taps the ball ahead and catches it: very close walking (about 0.33 to 0.44 m), 0.54 to 0.98 m running, close again sprinting (settling at about 0.41 to 0.62 m), and exactly 1.3 m in a knock-on. A ball knocked far ahead can be stolen, and is lost if it gets too far. Release the joystick to stop the ball at the feet. A pass or shot asked while the ball is ahead waits until the player reaches the ball.
- **Skill moves:** with the ball, flick the joystick (quick swipe and release, under 0.22 s; C on keyboard). The direction compared to where the player faces picks the move:
  - Forward: rainbow flick over a defender within 3 m, nutmeg through a defender within 1.6 m, otherwise no move (the knock-on is now the joystick double pull).
  - Side: elastico or step-over.
  - Back: heel-flick pass to a teammate behind, roulette or drag-back.
  - Each move needs a minimum of skill-move stars. Success chance = 0.45 + 0.1 per star + a dribbling bonus (max 0.97); a miss is a bad touch and the ball is lost. A good move can freeze defenders within 2.6 m. The move name pops up above the player.
  - Special skills: flip_flap, rainbow, nutmeg, roulette and heel_flick unlock their moves; first_time_shot makes one-touch shots more accurate; rabona removes the weak-foot penalty.
  - Numbers: `data/config/skills.json`; code: `scripts/gameplay/skill_moves.gd`.
- Goalkeepers are always AI. The AI also uses skill moves when a defender is within 2 m.

Keyboard (PC):

- WASD or arrows: move
- R: through pass / match-up
- Space: shoot (hold to charge) / tackle
- E: pass / switch
- Shift: sprint / press
- Q: switch player (any time)
- F: shoulder charge
- C: skill move
- Ctrl: walk
- K: knock-on

## Progression

- **My Crew:** your own squad, in the MY CREW screen. It starts with 7 new fictional rookies (overall 65-75, weaker than the street crews, which average about 80): 5 starters (with the keeper) and 2 on the bench. Tap two players to swap them; INFO opens the player card; the LV button upgrades a player with coins. A warning shows if no keeper starts. Coins and your match record are shown.
- **Coins:** earned after every match: win 150, draw 80, loss 50, plus 15 per goal scored, times 0.8 on Easy, 1.0 on Normal, 1.4 on Hard (`data/config/progression.json`). The results screen shows "+N coins (total M)". You start with 500.
- **Shop (SHOP):** 10 free agents (overall 74-89) priced 400 + 60 per overall point above 70 (640 to 1540); signed players join the bench. Two courts to unlock: Rooftop Cage (32 x 20 m, walls, neon; 600 coins) and Beach Court (34 x 20 m, no walls, sand: the ball rolls slower and bounces less; 900 coins).
- **Upgrades:** levels 1 to 5, costing 250, 450, 700 and 1000 coins; each level adds 2 to every attribute, so it really changes play.
- **Save on the phone:** `user://savegame.json` (coins, signed players and levels, My Crew, formation, unlocked courts, match record). It is written through a temporary file; a damaged save is kept as `savegame.bad.json` and a new save starts. Settings are in `user://settings.cfg`.
- Street crews are never sold, so you never meet your own players in the other team.

## Tech

- Godot 4.7.2, GDScript
- Compatibility renderer (OpenGL ES 3)
- Android first, landscape
- Languages: English and French

## Open in Godot

Godot Project Manager → **Import** → select `street-football/project.godot`.

## Build and install the APK

Full step-by-step guide: [docs/android-export.md](docs/android-export.md).

- **Way A, GitHub Actions artifact (recommended, nothing needed on your PC):** every push that changes `street-football/` builds an APK. Open the repository's **Actions** tab, open the latest run of "Street Football - Android debug APK", download `street-football-<version>.apk` (no zip since 0.9.22) and install it on your phone (allow "Install unknown apps" the first time).
- The CI also renders every screen at 2400x1080 (virtual display) and prints the screenshots in the log; `.github/scripts/decode_screenshots.py` turns them back into images.
- **Way B, export from Godot:** install Godot 4.7.2, export templates, JDK 17 and the Android SDK, set them in Editor Settings, then *Project → Export…* with the **Android** preset and install the APK on your phone.

## Folder structure

```
scenes/    .tscn files (boot, match, menus, court, player, ball, ui)
scripts/   core (autoloads), gameplay, physics, ai, data, ui
data/      config, players, courts, formations (JSON)
locale/    strings.csv (en, fr)
assets/    art, audio, fonts (free/original only)
tools/     helper scripts, e.g. generate_audio.py (Python + numpy) that generates assets/audio/*.wav
tests/     run by CI, excluded from the APK: physics_smoke_test, stats_test, progression_test, ui_flow_test, match_sim_test, replacements_test, commentary_test and the other feature tests (headless) and screenshot_tour (rendered screenshots)
docs/      design notes, Android export guide
```

More detail and the project rules are in [CLAUDE.md](CLAUDE.md).

## Asset licenses

| Asset | Source | License |
|---|---|---|
| `icon.png`, `assets/art/app_icon/*.png`, `assets/art/ui/boot_logo.png` (app icon and loading screen) | A picture the user generated with Nano Banana (`tools/app_icon/picture.jpg`; the man is not a real person), arranged by `tools/app_icon/make_icon.py` | Given by the user for this game |
| `assets/fonts/BarlowCondensed-*.ttf` (match overlay) | The Barlow Project Authors, github.com/jpt/barlow (Google Fonts) | SIL Open Font License 1.1 (`BarlowCondensed-OFL.txt`) |
| Crew badges and button pictograms | Drawn in code (`crew_crest.gd`, `hud_icons.gd`), original | Same as the project (original work) |
| Default Godot font | Godot Engine | MIT (Godot Engine is MIT-licensed) |
| `assets/audio/*.wav` | Generated by `tools/generate_audio.py` (original, no samples) | Same as the project (original work) |
| `assets/audio/commentary/en/*.ogg` (match commentary) | Original sentences (`data/commentary/en.json`) said by a computer voice, Kokoro-82M by hexgrad (huggingface.co/hexgrad/Kokoro-82M; a blend of its voices bm_george and am_fenrir), recorded by `tools/commentary/record.py`. Nobody's voice is imitated. The model is not in the repo | Apache 2.0 for the model, which its author offers for commercial use; the sentences are original |
| Player bodies (shapes, faces, hair) | Generated in code from simple shapes (`scripts/gameplay/rig_mesh_builder.gd`, sizes in `data/config/body.json`); original work, no third-party models | Same as the project (original work) |
| `data/animations/pass.json`, `data/animations/kick.json` | Joint angles only, computed by `tools/mixamo_to_clip.py` from two Mixamo animations (Soccer Pass, Goalkeeper Drop Kick; mixamo.com). The FBX files and Mixamo's dummy character are not in the repo | Mixamo terms: free for use in games |
| `assets/art/ui/busts`, `figures`, `courts`, `night_*.webp`: pictures for the menus, taken in the game by `tests/menu_pictures.gd` | Made from the game's own bodies and courts (rows below) | Same as those files |
| `assets/art/ui/heroes/*.webp` and the bust and figure of the same players | Pictures of the men the user made with Meshy, taken by `tests/menu_pictures.gd` | Given by the user for this game |
| `assets/art/players/bodies/man_0_real.glb`, `man_0_real_photo.png`, `man_0_real_relief.png`: the full model of the striker, every point and pixel of the user's own file (Meshy), prepared by `tools/players/real_player/make.sh` | Given by the user for this game | Same as `man_0` |
| `assets/art/players/bodies/man_1_real.glb`, `man_2_real.glb` and their `_photo.png`, `_relief.png`: the full models of the defender and the winger, from the user's own files (Meshy), prepared by the same tools | Given by the user for this game | Same as `man_1`, `man_2` |
| `assets/art/players/bodies/kit_folds.png`: the folds of the team kits, taken from the clothes of the user's three men by `tools/players/kit_folds.py` | Made from the files above | Same as `man_0` |
| `assets/art/players/bodies/cloth_folds.png`: folds that come and go on the clothes | Drawn by `tools/players/cloth_folds.py` (original, made from noise) | Same as the project (original work) |
| `assets/art/ui/ball.webp`, `assets/art/ui/icons/*.svg` | Original work for this project (the ball is a picture of the game's ball) | Same as the project (original work) |
| `assets/art/players/bodies/body_*.glb`, the players' bodies, generated with MPFB 2 (MakeHuman, makehumancommunity.org), clothes, boots and hair made by `tools/players/` | MPFB / MakeHuman characters + original work | CC0 (MakeHuman output); the rest same as the project |
| `assets/art/players/bodies/head_*.png`, `skin_*.png`, `eye.png`: skin, eyebrows and eyes from MakeHuman's photographs (files of the npm package `ara3d-data`, folder `assets/textures`), prepared by `tools/players/skin_photos.py` | MakeHuman (Data Collection AB, Joel Palmius, Jonas Hauquier), makehumancommunity.org | CC0 1.0 |
| `assets/art/players/bodies/cloth.png`, `hair.png` | Drawn by `tools/players/cloth_map.py` and `refine_bodies.py` (original, made from noise) | Same as the project (original work) |
| `assets/art/courts/*.png`, `bodies/digits.png` | Drawn by `tools/generate_textures.py` (original, no photos) | Same as the project (original work) |
| `assets/art/players/motionforge/mouvements.glb`: Mixamo "Y Bot" character (no longer shown) and 18 Mixamo animations, exported by the user's MotionForge Studio app, played by all players (`scripts/gameplay/model_body.gd`) | Mixamo (Adobe), mixamo.com | Mixamo terms: free for use in games. It is still the Mixamo character, so the repo should stay private. The raw FBX files were removed but stay in the git history |
| In `assets/art/players/motions/motions.glb`: ground pass, strong, normal and placed shots, standing tackle, keeper ready and pick-up, three goal celebrations | Mocap Pack 05: Soccer, by Anderson Rohr (Gumroad), given by the user | "Can be used for free in both personal and commercial projects"; the pack may not be shared again, so its files are not in this repository |
| `assets/art/players/motions/motions.glb`: extra movements (standing, stop, side steps, long shot, keeper throws, shoulder charge, stumble, feint, roulette, guard), built by `tools/players/build_motions.py` and `mocap.py` | CMU Graphics Lab Motion Capture Database, mocap.cs.cmu.edu (BVH conversion by B. Hahne, github.com/una-dinosauria/cmu-mocap) | Free for any use, including in sold products; the data itself may not be resold. Credit: "The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217." |
| `assets/art/players/motions/motions.glb`: cross from the wing (`centre_aile_video`) | Movement only, solved from three videos given by the user, starting from their DeepMotion files (`tools/players/captured_moves.py`) | DeepMotion free plan: not for commercial use, to make again before selling, like the other DeepMotion clips |
| `assets/art/players/motions/slide_tackle.glb`: slide tackle on the run (`tacle_glisse`), read from a Mixamo file ("Soccer Tackle") the user made on his own man (`tools/players/captured_moves.py`); his FBX files are not in this repository | Mixamo (Adobe), mixamo.com, given by the user | Mixamo terms: free for use in games, the raw files may not be shared |
| `assets/art/players/motions/together.glb`: the hug and the line of three after a goal | Posed for this project by `tools/players/together.py` and `together_poses.py` (original work, no recording) | Same as the project (original work) |
| `assets/art/players/motions/tricks.glb`: the seven tricks with the ball | Made for this project by `tools/players/trick_moves.py` from `data/config/tricks.json` (original work, no recording) | Same as the project (original work) |
| `assets/art/players/motions/warm_up.glb`: seven warm-up movements before the kick-off (recordings 14_06, 49_02, 77_21, 114_10), built by `tools/players/warm_ups.py` | CMU Graphics Lab Motion Capture Database, mocap.cs.cmu.edu (BVH conversion by B. Hahne, github.com/una-dinosauria/cmu-mocap), credit as above | Free for any use, including in sold products; the data itself may not be resold |
| `assets/art/players/motions/chest_control.glb`: control with the chest | Movement only, from a Mixamo animation ("Receive") made by the user on his own player (`tools/players/chest_control.py`); his FBX files are not in this repository | Mixamo terms: free for use in games |
| `assets/art/players/motions/ground.glb`: first steps and stops (recordings 104_54, 104_56, 104_57, 127_05), built by `tools/players/ground_moves.py` | CMU Graphics Lab Motion Capture Database, mocap.cs.cmu.edu (BVH conversion by B. Hahne, github.com/una-dinosauria/cmu-mocap), credit as above | Free for any use, including in sold products; the data itself may not be resold |
| `assets/art/players/motions/ways.glb`: two runs (recordings 09_09, 09_11), built by `tools/players/loop_moves.py` | CMU Graphics Lab Motion Capture Database, mocap.cs.cmu.edu (BVH conversion by B. Hahne, github.com/una-dinosauria/cmu-mocap), credit as above | Free for any use, including in sold products; the data itself may not be resold |
| `assets/art/players/motions/ways.glb`: walking, side steps, going backward (the user's files Neutral_FW, SW, SR, BW, BR), built by `tools/players/loop_moves.py` | Credit: "The 100STYLE Dataset - Ian Mason", ianxmason.com/100style (Mason, Starke, Komura: Real-Time Style Modelling of Human Locomotion via Feature-Wise Transformations and Local Motion Phases, 2022) | CC BY 4.0: free, also in sold products, with this credit |
| `assets/art/players/motions/get_up.glb`: getting back up after a fall | Movement only, from two Mixamo animations ("Standing Up") made by the user on his own player, joined to the recorded falls of `motions.glb` (`tools/players/get_up.py`); his FBX files are not in this repository | Mixamo terms: free for use in games; the falls: CMU, as `motions.glb` |
| `assets/art/courts/puddles.png`, `signs.png` | Drawn by `tools/generate_textures.py` (`night`; original) | Same as the project (original work) |
| `assets/art/courts/snow_court.png`, `snow_field.png`, `fir.png`, `chalet.png`, `planks.png` | Drawn by `tools/generate_snow.py` (original, no photos) | Same as the project (original work) |
| `assets/art/courts/court_wear.png`, `paint_wear.png` | Drawn by `tools/generate_textures.py` (`court_wear`; original) | Same as the project (original work) |

All future assets must be free or original and listed in this table before they are committed.

## Content note

All players, teams and names are fictional. There are no real players, clubs, logos or licensed brands.

# Method: add a new player

From a picture to a player in the match. The three men done this way (Kanderé, Benzerrak,
Achterbosch) needed several rounds of corrections; the lessons are here.
Feature files: `../features/player-body-and-animation.md`, `../features/player-stats.md`.

**The rule above all others: the user's player is not modified.** His real face, body, clothes and
jewels stay. Only the sign of a real brand and stains are removed.

## Steps

### 1. Get a good model (the user's part)

1. Give this prompt for the picture, with the `<...>` filled in:

   > Photorealistic full-body studio photo of one fictional adult man, `<age>`, `<build>`, `<skin>`,
   > `<hair>`, `<beard, tattoos>`. Stylish street football look: `<shirt>`, `<shorts>`, knee-high
   > socks, street football shoes. Standing straight, facing the camera, feet shoulder-width apart,
   > confident calm face, mouth closed. A-pose: both arms straight and held away from the body, hands
   > about 20 cm from the hips on each side, clear empty space between arms and torso, fingers
   > slightly open. Whole body visible from hair to shoes, centered, eye-level camera, no perspective
   > distortion. Plain light grey background, soft even light, no hard shadows, sharp focus. No
   > jewellery, no watch, no hat, no logos, no text, no ball.

2. In Meshy, turn the picture into 3D. Press **Texture** first, then **Download** ("Télécharger"),
   format **GLB**, textures 2K or 4K. Don't reduce the polygons, don't add a skeleton or an animation.
   Not the green "Print" ("Imprimer") button: a print file is grey, without colors.
3. Check the licence of the plan used (Meshy, Tripo) before the game is sold.

### 2. Look at the model before any work

4. Open it: colors there? arms away from the body? two whole feet? If not, ask for another file now.
   Nothing later repairs a bad model.
5. Keep the original in the project files, `street-football/player-design/sources/`, never in the
   repository (Kanderé's file, `Midnight Confidence...glb`, is one level up). Make its pictures (front, side, back): they are the reference to the end.

### 3. Turn him into a player

6. In `tools/players/photo_player.py`, add his entry to `MEN` (his number N is his place in the list).
   Meters, soles at 0, facing +Z, his left at +X. Read the joints and the heights on slices of the
   model. Start from the entry of the man who looks most like him, with:
   - `own=True`: he keeps his clothes. Always, for the user's men.
   - `build=False`: he keeps his body exactly. Start with this one. Without it, `Athlete` gives him
     wider shoulders, a slimmer waist and longer legs: ask the user first.
   - `slit`: where the sleeves are cut free from the shirt. `sign`: the brand sign on the shoes.
7. Run it (about 40 s):

       python3 -m pip install --target /tmp/bpy bpy scipy numpy pillow
       PYTHONPATH=/tmp/bpy python3 -B tools/players/photo_player.py <man.glb> <N> [out folder]

   It writes `man_N.glb` (18 000 triangles), `man_N_photo.png` and `man_N_relief.png` in
   `assets/art/players/bodies/`.
   Then make his joints bend like flesh: the three steps in the header of `tools/players/flesh.py`
   (his poses with `tests/move_film.tscn`, then `settle` and `fit`; `measure` is not needed for a new man).
   After `fit`, in this order: `clean_weights.py` (hands not held by his hips), `underarm.py` (the cloth
   under his arms), `shirt_hem.py N` (the edge of his shirt over his shorts; a man in `STRIPS` has it
   painted on free rows of his picture and must be built again to change it), then
   `shirt_shorter.py <original.glb> N` (that edge back to the length and the outline of his model) and
   `true_edges.py <original.glb> N` (a clean end of the sleeves, the cords of the shorts).
   Last of all, `sharp_pictures.py <original.glb> N` (about 90 s; needs xatlas, trimesh, embreex): his
   pictures in big pieces, his folds and his shine from the model file. After it only
   `back_joints.py man_N.glb man_N.glb` (five joints in his back; it changes the bones' shares, nothing you see
   standing), and his name in `FIVE` of `tests/back_joints_test.gd`.
   Then `body_places.py` (no argument): where a teammate's hands lie on him after a goal
   (`data/config/places.json`); again whenever his shape or his bones change.
   Then his shoulders, the very last step on a body, light and full: `shoulders.py` (its header has the three lines). `settle` needs
   his poses with the arms everywhere (`tests/move_film.tscn` and the goal celebrations of `tests/close_film.tscn`, `dump=`), about
   3 minutes; `measure` writes his numbers in `data/config/shoulders.json`; `fit` each body, under a minute. Then `tests/shoulders_test`.
   When his body is made again: from the body without these bones, all of this once more.
   Then his clothes: `cloth_trims.py N` (if his file has thin lines on the cloth: add them to `LINES`, read on a chart of the
   cloth laid flat) and `cloth_look.py N` (what is cloth, its folds, how it hangs; it writes the full and the light body, so
   run it after `real_player/make.sh` when he has a full model). Both on the bodies and pictures as the steps before left them.
   Compare him with his model file: `tools/players/body_parts.py` (each part within 1 cm),
   `tests/player_look.tscn` with `models=<folder>` (file and game side by side in the light of a court) and
   `tests/body_compare.tscn` (same light, front, back, side).
8. Copy the `.png.import` files of another man for his pictures (compressed, mipmaps,
   `fix_alpha_border=false`), then import the project.

### 4. Put him in the team

9. `data/config/body.json`: add `"<player id>": ".../man_N.glb"` to `home_men` and `man_N` to
   `photo_own`. If he is too dark or too light in the match, give him his own `own_light` in `own_looks`.
   Always by **player id**, never by role.
10. A new person also needs `data/players/<id>.json` (format: `../player-data.md`), his place in
    `data/config/progression.json`, and his name said by the commentator ([commentary.md](commentary.md)).
    Update the counts in `tests/stats_test.gd` (47 players, 17 free agents today).
11. His power: the user wants his own men around **85** at level 1 (upgrades add 2 per level). Raise
    the attributes of his position, not all of them. He shows less when he plays out of position.
12. His menu pictures, from the original model:

        xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/menu_pictures.tscn -- job=model id=<id> file=<man.glb>

13. Add him to the body checks in `tests/progression_test.gd` and to the asset table of `README.md`.

### 5. Judge him, then show him

14. Make one picture with three columns: **original / before / now**, same angle, same size.
15. Watch him walk, run, sprint, turn, kick and raise his arms: motion lab (add him to
    `STAR_PLAYERS` and `STAR_NUMBERS` in `tests/motion_lab.gd`, then `star=<his id>`), then a
    real match filmed with `tests/match_film.tscn` and read by `tools/motion_lab/audit.py`.
16. Correct with the table below. Show him to the user only when the list of checks is complete.

## Problems we had, and what fixed them

| What was seen | Cause | Fix |
|---|---|---|
| The model is grey | Downloaded with the print button, or before "Texture" | Texture first, then Download, GLB |
| "Why the quality is so low?" | Colors missing, details cut away with the triangles | Bake the pictures from the full model (color and relief, 2048) before cutting to 18 000 triangles |
| "He is not like the defender and the winger... why you have modified?" | He was put in the team shirt, his jewels taken off, his body reshaped | `own=True`, `build=False`. Don't change his look without asking |
| "The animation is bad": clothes tear, a hole under the arm | Sleeves glued to the shirt, one leg pulled by the other | `slit` cuts the sleeves free; each arm and leg follows only its own bones |
| The tool says "an arm still holds to the shirt" | The cut failed on a rough surface | Try another `ease` for him (`limbs=.75` worked twice) |
| "They have lost their body" (0.9.15) | A tube of cloth, narrow shoulders, short legs, joints like rubber, and pure black cloth that hides the shape | `Athlete` (with the user's yes), elbows and knees that bend in one place (`Rig.bend`), black shown as dark grey (`own_black`, `cloth_fill`, `shade_fill`) |
| Low shoulders, round back, bent knees, head back | Slope of the shoulders meant for the old bodies; the recorded posture is round | `posture.gd` (`posture_*` in `animation.json`) and the photo men's own shoulder values in `body.json` |
| Arms up, the shoulder folds in one point and the sleeve is a stiff tube | The skin had the chest and the arm only to follow | Three helper bones a side (`shoulders.py`): soft flesh shows where the skin wants to go, the bones follow it |
| New bones, and the legs of another body fly up | `ClipBlender` keeps one list of bone numbers for all bodies | New bones last, under the hips |
| New bones move, but the wrong way | The skeleton rests with level arms, his file has them down | Start from the skin's own pose (`Skin.get_bind_pose`), not from the bones' rest |
| Creases on the shirt where the bones that hold it change | Four bones a point at most: the fifth was cut off, and what the chest lost went to the arm | Each family of bones keeps its share (`few` in `shoulder_shares.py`), and shares are evened in space, not along the skin |
| Bits of arm painted on the shirt | Two triangles share the same pixels | The line "pixels of two triangles" must be about 0 |
| Another player gets his body when the formation changes | Body given by role | Body given by player id (`home_men`) |
| His face in the menu is not his face in the match | Old menu pictures | Make the menu pictures again (step 12) |
| All the others look like the first man | `home_body` gives `man_0` to who has no man yet | Say it to the user; it ends when each one has his model |
| The game becomes slow | A body with 49 000 triangles (first Mixamo body) | 18 000 triangles at most, compressed pictures; one full model in a match, with the light body for its shadow (below) |
| "Why you will decrease the quality?" (2026-12-28) | He was offered a lighter version of his full model | Say yes first, then the figures. His full model plays beside the light one, he chooses in Settings |
| With the full model, the shirt stretches like wings when an arm goes up | In the file, sleeve and shirt are one skin up to the armpit | `real_player/e_find_cut.py`, `f_cut_sleeves.py`: the least cut along the crease, a wall of cloth on both sides |
| White dots along the seams of a full model, from the camera of the match | Its picture is thousands of small pieces side by side: the small copies the phone reads mix them | `real_player/l_pack.py`: the same pixels, 8 pixels of room around each piece, like colors together |
| Folds that lie across him lit from below, hollow where they stand out | The slope picture of his file has its green going down; the game (and glTF) reads it going up | `real_player/l_pack.py` measures how the two slopes fit together and turns the green if needed |
| Skin with stains, hair like a helmet (older bodies) | Skin and hair drawn by code | Real photographs, free of rights |
| "Like two parts held by screws", between belly and leg (2026-12-27) | The skin at a joint had only two bones: a corner | `flesh.py`: helper bones and weights fitted to flesh, all bodies |
| "The thigh loses its volume when he shoots or passes" (2026-12-27) | The hips held 20 to 48 % of each thigh down to the knee (crotch hold and smoothing in `Rig.weigh`) | `thigh_weights.release` at the end of `Rig.weigh`: below the hip the trunk lets go of the thigh. For a GLB made before: `python3 -B tools/players/thigh_weights.py <glb>` |
| "The body is better [in Mixamo] than you made... the quality of the body" (2026-12-28) | Same body, but his colors raised to a power, no shine at all (flat black hair and clothes), and pictures cut in thousands of tiny pieces that mix from afar | The colors of the file as they are, the shine of the file, `sharp_pictures.py` |
| Crumpled shirts, hard spots of light on the lips and under the nose, although the relief picture is right (2026-12-28) | The Compatibility renderer gives one `TANGENT` for a whole body with bones: slopes turned inside out | The shader takes the way of the picture from the triangle itself (`along` in `footballer_photo.gdshader`), the bake too. To check: `tests/player_look.tscn`, view `nape`, by night, beside his file |
| White sparks in black hair from the camera of the match, by night | Many curls in one pixel, each with its own point of light | `calm` in the shader: rougher from afar |
| A crumpled patch under the arm when he runs (2026-12-28) | Sleeve and shirt are one lump in the model file; with shine it shows | `covered` in `sharp_pictures.py`: plain cloth there |
| "You see them as a solid part, not as a clothes... In the video they are look natural" (2026-12-30) | Our films were all by day. By night two lamps without shadows shine on everything that has a point of light: black shirts like wet plastic | No point of light on cloth, folds with their own shade, cloth that hangs (`docs/features/player-clothes.md`). Always look by day **and** by night, arms up too |
| Orange or white lines broken, double, with holes, seen when he lifts his arms (2026-12-30) | The model was painted from pictures with his arms down: hands and thighs were in the way | `cloth_trims.py`: rubbed out and drawn again at the same place |
| The edge of the shirt torn into points when it swings (2026-12-30) | Shirt and shorts parted 2 to 6 cm over the true edge, in teeth | `shirt_edge` in `cloth_look.py` |
| A dead black patch with a ragged edge under the arm (2026-12-30) | In his file the sleeve touches the side of the shirt: that contact was read as a deep fold in full shade | `under_arm` in `cloth_look.py` |
| White or brown points under the arm, a flat pale plate behind the armpit (2026-12-30) | Spots of cloth marked as skin, thin triangles that read the pixel beside them; folds over 3 mm all cut at one height | `cloth_specks.py`; the soft top in `cloth_look.py` |
| Teeth of skin inside the shorts of a team kit when a thigh lifts, steps in the hem (2026-12-30) | The leg was cut 4 to 7 cm over the edge, the hem had steps of up to 1 cm | `higher_legs`, `even_hem` in `loose_kit.py` |

## His full model in the match

When the user wants his file as it is, with nothing taken out (Kanderé, 2026-12-28): `tools/players/real_player/make.sh`
(read its header), after steps 1 to 12, because the light body of the same man gives the weights and throws the shadow.

1. The file must stand on the same bones as `man_N`. With his own Mixamo skeleton: `football/player-fbx/make_real_model_with_skeleton.py`
   (project files). A file without bones: `football/player-fbx/make_original_fbx.py`, then `0_skeleton.py` (its header; the share of
   triangles to keep brings him to about 209,000, like the first one).
2. `REAL_MAN=N tools/players/real_player/make.sh`. His own places are in `men.py`: the heights of his armpits (`TOPS`), whether his
   shirt has a pattern (`PLAIN`), crumbs of color on plain cloth (`CRUMBS`), where two clothes meet (`FOLDS`). The first man has a
   maker's sign to take out: `j_pictures.py`; the others go through `j_stains.py`.
3. `.import` files: the pictures as `man_0_real_photo.png.import` (compressed, high quality), the body with `generate_lods=false`.
4. `body.json`: `photo_own`, `cloth_hem`, `real_men`, `shadow_bodies`, `closed_bodies`, his `own_looks` if `man_N` has one.
5. His lighter copies for the camera of a match: add him to the list at the end of `tools/players/lighter_copies.mjs` and run it (its header),
   `.import` files as `man_0_far.glb.import`, then `body.json` `lighter_copies`. **Last of all, and again after any change to
   `man_N_real.glb`**: `lighter_copy_test` says when it was forgotten. Look: `tests/copies_look.tscn`.
6. A file for Mixamo, if he wants one: `n_fbx.py` (T-pose, 23 bones, sleeves free).
7. Look, from close: the back in a low light (dents: `a2_slivers.py`), the collar with the arms up, the edge of the shirt and the
   legs of the shorts with a leg lifted (`tests/real_film.tscn`, `steps_side`, `near=4.4`), beside his file (`file=<his.fbx>`,
   with or without bones).
8. Check: `tests/real_player_test.tscn` (add his numbers to `FILES`), every movement beside the light body, `tests/real_lab.tscn`
   for the cost.

## Check before showing

- [ ] A shot and a pass filmed from the side (`tests/kick_film.tscn`, `view=side`): the thigh and the shorts keep their thickness when the leg swings high.
- [ ] Next to the original: same face, hair, body, clothes, jewels. No real brand, no stain.
- [ ] Tool: pixels of two triangles about 0, no "arm still holds", few holes left.
- [ ] Arms raised: no hole under the arm, the shirt doesn't follow the hand.
- [ ] Standing: straight back, shoulders level, knees not bent, chin level.
- [ ] Run, sprint, turn and kick seen in a **real match**, on a bright court and on a dark one.
- [ ] Dark clothes: the shape of the body is still visible, on snow too. White shoes keep their form in the sun.
- [ ] Close to him by night in the rain (`tests/close_film.tscn`, `court=city_night way=celebrate`), arms up: the clothes look like cloth, no hole, the lines whole.
- [ ] Beside his model file in the light of every court (`tests/player_look.tscn`): skin, hair, folds, trims.
- [ ] He keeps his body in all five formations, on the bench and after a replacement.
- [ ] Menu face = match face. Power and position are right.
- [ ] `progression_test`, `stats_test`, `feet_test`, `celebration_test`, `replacements_test`,
      `commentary_test`, `ui_flow_test`: 0 failure.
- [ ] Say to the user: not tested on a phone. Ask to look at Settings, "Show FPS": the speed with
      several of these men has not been measured on a phone yet.

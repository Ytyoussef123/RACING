# Player clothes

Last change: 2026-12-30, first version: cloth instead of plastic, for everybody (branch `claude/natural-clothes`, waits for the user's yes)

## What it does now
Look only: no movement, no bone, no point of the user's models is changed, and nothing is written to the play.
- **Light.** Cloth has no point of light like plastic. It is lit softly round its folds, its fibers catch a little light where it turns away, black clothes stay black by night and keep their folds, white clothes and white trims do not burn out in the sun. The hair of the user's men is soft too (no wet curls). One `light()` of our own for all bodies, the same on a phone and on a computer.
- **Folds of the shirt itself.** The user's three men: the height of every fold is read from the model file (`cloth_look.py`), the hollows are darker and the tops paler, in the light and away from it. Team kits: `kit_folds.png` as before.
- **Folds that come and go.** Long ones where the cloth is pulled (an arm that goes up, a twisted chest, a sprint), short ones where it is pressed together (a bent waist, the crease of a lifted thigh). They grow and fade with his bones, a little late like cloth (`ClothFolds`). From near, the threads are seen.
- **Under the arm.** What faces the sleeve while he stands in his file is no fold and not in the shade once the arm is up (`under_arm` in `cloth_look.py`): it was a dead black patch with a ragged edge. Spots of cloth that his file marks or paints as skin are cleaned, and the pixels beside triangles too thin to have their own (`cloth_specks.py`). Left: spurs of 2 mm on the defender's orange line under the arm, from such triangles.
- **Hanging.** Loose cloth hangs straight down from a body that leans and from a lifted thigh, and swings with `ClothSway` (wind, braking, turns). It goes away from the body freely and hardly into it. Which way is "off the body" comes from his hips and thighs, not from the normal: at a hem the normal turns inside, and the edge went into waves.
- **Team kits hang from the chest** instead of going in at the waist like a skin: up to 6 or 7 cm further out at the sides (`loose_kit.py`). Under the shorts their legs ended in teeth 4 to 7 cm over the edge, seen when a thigh lifts: that end is now 15 cm up (`higher_legs`). The hem over it had steps of up to 1 cm and is now one smooth line round each leg (`even_hem`).
- **Trims of the user's men.** In his model files the orange and white lines were broken, double or stopped halfway where a hand or a thigh had been in the way (the pictures were made with his arms down). `cloth_trims.py` draws the same lines again at the same places, smooth and whole. The cords and the loops of Kandere's shorts stay as in the file and move in one piece (region 10).

## Where it lives
- Shaders: `assets/shaders/cloth.gdshaderinc` (hanging, folds, light: for both), `footballer_photo.gdshader` (the user's men), `footballer.gdshader` (team kits).
- Code: `scripts/gameplay/cloth_folds.gd` (his bones -> folds, hanging, the way off the body), `cloth_sway.gd` (wind and springs), `body_dress.gd` (numbers and pictures to the shader), `night_match.gd` (less light from around by night).
- Numbers: `data/config/body.json` `cloth_*`, `hair_shine`, `own_black` (note `_cloth`); `data/config/night.json` `cloth_fill`; `snow.json` `own_black`.
- In each of the user's bodies: photo picture, alpha: cloth or not; relief picture, blue: height of the fold on cloth, how rough he is elsewhere; COLOR r: region / 15, g: how freely the cloth moves; UV2 on cloth: how far round (0 to 1, + 2 on the right limbs), meters down.
- Tools (`tools/players/`): `cloth_trims.py N` then `cloth_look.py N` (the user's men, full and light body), `cloth_folds.py` (`cloth_folds.png`, made from noise), `loose_kit.py` (`body_0` to `body_3`; once only, on the bodies before it).
- Tests: `tests/clothes_test.tscn` (`CLOTHES TESTS DONE`, CI step). To look: `tests/close_film.tscn` (`court=city_night way=celebrate`), and `time=20` in it: how long a picture takes to draw.

## Cost
- Scripts: 0.03 to 0.07 ms more a picture on the PC of about 3.5 to 4 ms (`tests/speed_lab`, two seeds).
- Drawing, close to him in a celebration by night (960 x 438, drawn without a graphics chip): 835 and 840 ms with the clothes, 826 and 831 before; opponents 623 and 624, before 613 and 624. Two more small pictures are read on cloth, but our own `light()` is cheaper than the one of the engine, and skin, hair and shoes skip the folds.
- Measure with `cloth_folds.png` unpacked (`compress/mode=0`, for the measure only): a computer without a graphics chip unpacks a compressed picture by hand at every point, and showed 60 % more, which a phone's chip does not pay. **Not measured on a phone.**

## History (newest first)
- 2026-12-30, branch `claude/natural-clothes`. The user, with phone pictures of a celebration by night: "the shirt or the clothes of the player in the game, they are looking like a lot artificial... You see them as a solid part, not as a clothes. It's not like the video that you generate. In the video they are look natural." Cause: not the phone. All our films were on the day court; by night two lamps without shadows shine on the clothes, and the shine of the Meshy file made black shirts grey and wet like plastic, the folds had no shade of their own, the shirt was held tight to the body, and with the arms up places were seen that his model file never showed.

## Do not undo
- Films and pictures for the user: always by day **and** by night, arms up too. This was not seen for days because every film was on the day court.
- No specular light on cloth, whatever the model file says (`rough` 0.95, no `SPECULAR`).
- The region of a point (shirt or shorts) follows the true edge of the shirt (`shirt_edge` in `cloth_look.py`: where the outside goes in): taken from the lighter body it was 2 to 6 cm too high with teeth, and the edge tore into points as soon as it moved.
- The seams of the pictures: when a tool changes his picture it must also color the empty pixels beside each piece (`wet`), or the lines get jagged edges.
- His back is painted mirrored on the team kits: `footballer.gdshader` turns it before asking where it is round him, or the side seams open when the shirt swings.
- Few numbers go from the points to the pixels on some phones (15 groups): `cloth_at` and `cloth_live` are full, add nothing without taking something out.

## How to check after a change
- `clothes_test`, `real_player_test`, `back_joints_test`, `celebration_test`, `night_test`, `snow_test`.
- `tests/close_film.tscn`: `way=celebrate`, pictures 120 (arms spread) and 175 (arms up), from the front, both sides and behind, `court=city_night` and `cage_concrete`, `real=1` and `real=0`, the three men, then `team=1` with `away=concrete_kings`, `rooftop_rebels`, `neon_nomads`. Look at the armpits, the edge of the shirt, the lines, the hem of the shorts.
- `tests/feel_film.tscn` on the six courts: from the match camera the clothes must not blink.

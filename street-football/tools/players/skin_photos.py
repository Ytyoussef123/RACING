"""The skin of the footballers from real photographs: MakeHuman's skins (CC0), made for the same body
and the same uv layout as ours. Called by refine_bodies.py. Writes, beside the bodies:

skin_light.png, skin_dark.png   arms, legs and hands (1024 x 1024, uv of the body)
head_0.png .. head_3.png        head and neck of each body, at full detail (HEAD, a part of that uv)
head_marks.png                  same place: R hair of the scalp, G beard, B eyebrows
eye.png                         one eye, seen from the front

The photographs are stored divided by their own tone (0.5: that tone), so the game can give them the
skin color of any player. What the clothes hide is left plain."""
import os

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates

# Of each body: its photograph. The first and the last also give the arms and legs.
HEADS = ["young_caucasian_male", "middleage_asian_male", "young_african_male", "middleage_african_male"]
BODIES = {"light": 0, "dark": 2}
BROWS, EYE = "eyebrows_eyebrow009.png", "eyes_darkbrown.png"
EYE_AT = (290, 710, 268)  # middle and radius of one eye in EYE (pixels)
FULL = 2048
# The head in the uv layout: from x, y, and its size (assets/shaders/footballer.gdshader: HEAD).
HEAD = (.63, .17, .37, .69)
HEAD_SIZE = (768, 1408)


def step(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def places(mesh, chosen, size):
    """The place on the body of every texel of the chosen triangles, and where there is one."""
    out, done = np.zeros((size, size, 3)), np.zeros((size, size), bool)
    for t in mesh["idx"][chosen[mesh["idx"]].all(1)]:
        uv, v = mesh["uv"][t] * size, mesh["pos"][t]
        a, b, c = uv
        den = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(den) < 1e-9:
            continue
        lo, hi = np.maximum(np.floor(uv.min(0)).astype(int), 0), np.minimum(np.ceil(uv.max(0)).astype(int), size - 1)
        gx, gy = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
        px, py = gx + .5 - a[0], gy + .5 - a[1]
        s, u = (px * (c[1] - a[1]) - py * (c[0] - a[0])) / den, (py * (b[0] - a[0]) - px * (b[1] - a[1])) / den
        ok = (s > -.02) & (u > -.02) & (s + u < 1.02)
        out[gy[ok], gx[ok]] = v[0] + s[ok, None] * (v[1] - v[0]) + u[ok, None] * (v[2] - v[0])
        done[gy[ok], gx[ok]] = True
    return out, done


def spread(values, done):
    """The empty texels take the nearest one that is filled: no seams at the edges."""
    near = distance_transform_edt(~done, return_distances=False, return_indices=True)
    return values[near[0], near[1]]


def photo(folder, name):
    return np.asarray(Image.open(os.path.join(folder, "skin_%s.jpg" % name)).convert("RGB").resize((FULL, FULL), Image.LANCZOS)) / 255.0


def save(target, name, values, size=None):
    im = Image.fromarray((np.clip(values, 0, 1) * 255 + .5).astype("u1"))
    (im.resize(size, Image.LANCZOS) if size else im).save(os.path.join(target, name))


def paint(meshes, heads, photos, target):
    """meshes: the four bodies; heads: for each, which corners are on the head."""
    x0, y0, wide, high = HEAD
    box = slice(round(y0 * FULL), round((y0 + high) * FULL)), slice(round(x0 * FULL), round((x0 + wide) * FULL))
    mesh, head = meshes[0], heads[0]
    region = np.round(mesh["col"][:, 0] * 15).astype(int)
    place, on_head = places(mesh, head, FULL)
    place, on_head = place[box], on_head[box]
    place = spread(place, on_head)
    eyes = mesh["pos"][region == 2]
    eye = eyes[eyes[:, 0] > 0].mean(0)
    x, y, z = np.abs(place[..., 0]), place[..., 1], place[..., 2]
    cheek = (z > eye[2] - .02) & on_head & (y < eye[1] - .02) & (y > eye[1] - .055) & (x > .02) & (x < .055)
    tones = []
    for number, name in enumerate(HEADS):
        full = photo(photos, name)
        tones.append(np.median(full[box][cheek], 0))
        save(target, "head_%d.png" % number, spread(full[box] / tones[-1] * .5, on_head), HEAD_SIZE)
    hidden = np.zeros((FULL, FULL), bool)
    for one, its_head in zip(meshes, heads):
        hidden |= places(one, (np.round(one["col"][:, 0] * 15) <= 1) & ~its_head, FULL)[1]
    for name, number in BODIES.items():
        save(target, "skin_%s.png" % name, spread(photo(photos, HEADS[number]) / tones[number] * .5, hidden), (1024, 1024))
    save(target, "head_marks.png", marks(x, y, z, eye, on_head, photos), HEAD_SIZE)
    cx, cy, r = EYE_AT
    Image.open(os.path.join(photos, EYE)).convert("RGB").crop((cx - r, cy - r, cx + r, cy + r)).resize((256, 256), Image.LANCZOS) \
        .save(os.path.join(target, "eye.png"))


# The hairline seen from the side: meters behind the eye, meters above it. Forehead, temple, down in front
# of the ear, over it, down again behind it, and the nape.
HAIRLINE = [(0, .062), (.028, .056), (.044, .036), (.056, .004), (.064, -.026), (.076, -.026), (.084, .014), (.112, .014),
            (.124, -.022), (.136, -.046), (.17, -.052)]


def short_hair(x, y, z, eye):
    """How much short hair is on the skin: cut close at the hairline, longer and longer above it (a fade)."""
    rng = np.random.default_rng(5)
    noise = lambda s: (lambda a: a / a.std())(gaussian_filter(rng.standard_normal(x.shape), s))
    behind, up = np.array(HAIRLINE).T
    back = eye[2] - z
    line = eye[1] + np.interp(back, behind, up) + .0016 * noise(9)
    over = y - line
    sides = step(.03, .06, back)
    fade = .012 + .062 * sides
    close = .38 * step(-.001, .007, over) + .62 * step(.004, 1, over / fade)
    grain = np.clip(.5 + .33 * noise(1.1), 0, 1)
    ear = (x > .0785) & (back > .055) & (back < .125) & (y < eye[1] + .02)
    return np.clip(close * 1.25 - (1 - close) * grain * .45, 0, 1) * ~ear


def cut_again(folder):
    """Draws the short hair of head_marks.png again, on the finished bodies (the photographs are not needed)."""
    import refine_bodies
    mesh = refine_bodies.read_glb(os.path.join(folder, "body_0.glb"))[1]["body"]
    region = np.round(mesh["col"][:, 0] * 15).astype(int)
    x0, y0, wide, high = HEAD
    box = slice(round(y0 * FULL), round((y0 + high) * FULL)), slice(round(x0 * FULL), round((x0 + wide) * FULL))
    place, on_head = places(mesh, (region == 0) & (mesh["col"][:, 1] > .5), FULL)
    place, on_head = spread(place[box], on_head[box]), on_head[box]
    eyes = mesh["pos"][region == 2]
    eye = eyes[eyes[:, 0] > 0].mean(0)
    hair = short_hair(np.abs(place[..., 0]), place[..., 1], place[..., 2], eye) * on_head
    path = os.path.join(folder, "head_marks.png")
    old = np.asarray(Image.open(path)).copy()
    old[..., 0] = np.asarray(Image.fromarray((hair * 255 + .5).astype("u1")).resize(HEAD_SIZE, Image.LANCZOS))
    Image.fromarray(old).save(path)


def marks(x, y, z, eye, on_head, photos):
    """Scalp, beard and eyebrows, in the color of his hair."""
    rng = np.random.default_rng(3)
    noise = lambda s: (lambda a: a / a.std())(gaussian_filter(rng.standard_normal(x.shape), s))
    # Eyebrows: the drawn hairs of the right one, laid over the eye.
    brows = np.asarray(Image.open(os.path.join(photos, BROWS)).convert("RGBA").split()[3]) / 255.0
    rows, cols = np.nonzero(brows[:256] > .1)
    top, left = rows.min(), cols.min()
    tall, long = np.ptp(rows), np.ptp(cols)
    from_nose = (x - (eye[0] - .020)) / .050
    up = (y - (eye[1] + .0128) - .05 * (x - eye[0])) / (.050 * tall / long)
    brow = map_coordinates(brows[:256], [top + (1 - up) * tall, left + from_nose * long], order=1, cval=0)
    brow *= (from_nose > 0) & (from_nose < 1) & (up > 0) & (up < 1) & (z > eye[2] - .05)
    scalp = short_hair(x, y, z, eye)
    # Beard: jaw, chin and upper lip, around the mouth.
    mouth = eye[1] - .071
    jaw = step(0, .03, mouth + .018 + .55 * np.clip(x - .035, 0, 1) - y) * step(eye[2] - .105, eye[2] - .06, z)
    lip_top = np.exp(-((y - mouth - .0165) / .006) ** 2) * (1 - step(.022, .03, x)) * step(-.05, -.02, z - eye[2])
    lips = np.exp(-(((x / .027) ** 2 + ((y - mouth) / .0105) ** 2) ** 2))
    beard = np.maximum(jaw, lip_top) * step(-.055, -.035, y - mouth) * (1 - lips) * np.clip(.62 + .3 * noise(1.1), 0, 1)
    return np.stack([scalp, beard, brow], -1) * on_head[..., None]


if __name__ == "__main__":
    # python skin_photos.py <assets/art/players/bodies>: only the short hair (cut_again).
    import sys
    cut_again(sys.argv[1])

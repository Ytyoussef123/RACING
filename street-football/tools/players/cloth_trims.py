"""Draws the trims on the user's men again, clean (his pictures only: not one point moves).

The files the user made were painted from pictures of a man whose arms hang down: where a hand or a thigh was in the way,
the orange and white lines break, are there twice, or stop halfway. In the game he lifts his arms and it shows. This tool
rubs out every line on the cloth, and draws the same ones again as smooth lines of one width, at their place.

  python3 -B tools/players/cloth_trims.py <N> [folder of the bodies] [out folder]      (N: 0 Kandere, 1 Benzerrak)
Before cloth_look.py, on the files as they were made or as cloth_look left them. Needs numpy, scipy, pillow.
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.interpolate import PchipInterpolator
from scipy.spatial import cKDTree

from cloth_look import (BACK, BODIES, CORDS, FRONT, SHORTS, SLEEVES, Man, around, cloth_points, loose_things, of_pixels, paint, places, regions,
                        shirt_edge, step, wet)

# Where the lines are: (round, height) points, in degrees round the trunk or the thigh (0 in front, 90 on his outside for a
# thigh and on his left for the trunk) and in centimeters above the ground. `wide`: half of a line (m).
LINES = {
    1: {
        "wide": .0056, "color": (250, 144, 100), "strong": lambda c: c[..., 0] - c[..., 2], "from": 22,
        "trunk": [
            [(-119.7, 135), (-116, 126.2), (-113.3, 116.3), (-110.6, 109.2), (-109.1, 102.6), (-109.7, 97.1), (-110.4, 92.2), (-110.4, 86)],
            [(-97.2, 125.6), (-92.5, 119.6), (-88.7, 115.8), (-86.6, 112.5), (-84.1, 107.6), (-81.9, 101.5), (-79.6, 94.9), (-77.5, 86)],
            [(-73.7, 133.7), (-71.1, 129.6), (-68.2, 124), (-66.7, 118), (-65, 112.5), (-63.5, 107), (-62.1, 101.5), (-61.4, 96), (-62.3, 92.2), (-63.1, 86)],
            [(74.8, 134.5), (71.6, 129), (67.8, 124), (64.8, 119.1), (62.7, 114.2), (61, 109.2), (60.3, 104.3), (60.3, 98.8), (61, 93.3), (62.5, 86)],
            [(97, 125.4), (92.8, 119.6), (88.3, 115.8), (84.5, 112.5), (82.2, 107), (80.9, 101.5), (79.8, 96), (78.8, 86)],
            [(119.4, 135), (118.2, 129.6), (116.1, 123.5), (114.8, 118), (113.5, 112.5), (112.4, 107), (111.6, 101.5), (110.7, 96), (110.1, 92.2), (110.1, 86)],
        ],
        "Left": [[(71.6, 93), (71.6, 82.5), (72.4, 77.5), (73.5, 73.5), (74.8, 70), (76.2, 67.5), (77.1, 64)]],
        "Right": [[(74.8, 93), (74.5, 82.5), (73.9, 78.5), (75, 74), (77.7, 70), (79.6, 67.5), (80.3, 64)]],
        # The band on the hem of the shorts: everything under this line is orange.
        "Left band": [(-180, 60.15), (-142, 59.75), (-104, 60.25), (-81.5, 60.5), (-57, 60), (-32, 59.6), (-9.5, 60), (19, 60.5), (56.8, 61.6),
                      (66.3, 63), (73, 64.6), (77.1, 65), (81.5, 64.6), (88.1, 63), (95.7, 61.6), (123, 60.75), (180, 60.15)],
        "Right band": [(-180, 60.15), (-142, 59.75), (-104, 60.1), (-76, 60.4), (-28, 59.75), (0, 60.1), (28, 60.9), (60.6, 62),
                       (68.2, 63.5), (74, 64.8), (80, 65.15), (85.3, 64.8), (92.8, 62.8), (98.5, 61.9), (123, 61.25), (152, 60.65), (180, 60.15)],
    },
    0: {
        "wide": .0062, "color": (236, 235, 234), "strong": lambda c: c.mean(-1), "from": 30,
        "Left": [
            [(103, 101), (99.5, 95), (95.7, 90), (92.5, 85), (89.1, 80.5), (86.8, 76), (85.8, 71.4)],
            [(112, 101), (108.4, 95), (105.2, 90), (102, 85), (98.9, 80), (96.6, 75), (94.7, 71)],
            [(-180, 65.9), (-142, 65.1), (-114, 65), (-85, 65.3), (-55, 66), (-28, 65.5), (-9.5, 65.5), (19, 65.9), (47.4, 66.9), (66.3, 68.5),
             (79.6, 70), (85.8, 71.4)],
            [(94.7, 71), (100.4, 69.75), (111.8, 68.25), (132.6, 67.4), (161, 66.5), (180, 65.9)],
        ],
        "Right": [
            [(87.5, 101), (86.8, 95), (86.2, 87.5), (84.9, 81), (83.4, 76), (81.9, 71.4)],
            [(100.5, 101), (99.5, 95), (97.6, 87.5), (95.1, 81), (92.8, 76), (90.6, 71)],
            [(-180, 66.5), (-151, 65.7), (-123, 65.5), (-94.7, 65.6), (-74, 66), (-58.7, 66.4), (-38, 66), (-13.3, 65.5), (9.5, 65.7), (38, 66.6),
             (58.7, 68.25), (74, 70.1), (81.9, 71.4)],
            [(90.6, 71), (100.4, 69.5), (111.8, 68), (132.6, 67.25), (161, 66.9), (180, 66.5)],
        ],
    },
}


def drawn(points, place, turn, round_, part):
    """The line through these points, on the outside of the cloth: a place every millimeter."""
    p = np.array(points, float)
    way = np.r_[0, np.cumsum(np.hypot(np.diff(p[:, 0]) * .0022, np.diff(p[:, 1]) * .01))]
    t = np.arange(0, way[-1], .001)
    a, y = PchipInterpolator(way, p[:, 0])(t), PchipInterpolator(way, p[:, 1])(t) * .01
    r = np.radians(round_)
    sign = -1 if part == "Right" else 1
    out = turn[:, 0] * sign * np.sin(r) + turn[:, 2] * np.cos(r) > .1
    far, who = cKDTree(np.c_[round_[out] * .0022, place[out, 1]]).query(np.c_[a * .0022, y], 40)
    # The lining and the seams are behind the cloth: of the pixels there, the ones furthest out are the cloth.
    turned = np.c_[sign * np.sin(np.radians(a)), np.cos(np.radians(a))]
    near = place[out][who]
    high = near[..., 0] * turned[:, :1] + near[..., 2] * turned[:, 1:] - 9 * (far > .004)
    best = np.argsort(-high, 1)[:, :5]
    line = np.median(np.take_along_axis(near, best[..., None], 1), 1)[far[:, 0] < .004]
    for _ in range(8):
        line[1:-1] = (line[:-2] + 2 * line[1:-1] + line[2:]) / 4
    return line


def draw(man, region, cloth):
    """His picture with the lines drawn again, and which pixels changed."""
    plan = LINES[man.n]
    on, share = man.on, man.share
    seen = (on >= 0) & (np.isin(region, (FRONT, BACK, SLEEVES, SHORTS, CORDS))[man.skin_faces[np.maximum(on, 0)]].any(-1))
    worn = of_pixels(on, share, man.skin_faces, cloth.astype(float))[seen] > .3
    place = of_pixels(on, share, man.faces, man.place)[seen]
    turn = of_pixels(on, share, man.faces, man.normal)[seen]
    turn /= np.maximum(1e-9, np.linalg.norm(turn, axis=1, keepdims=True))
    kind = region[man.skin_faces[on[seen]]]
    shorts = np.isin(kind, (SHORTS, CORDS)).sum(1) >= 2
    old = man.photo[seen].astype(float)
    round_ = places(man, place)
    whose = {"trunk": worn & ~shorts, "Left": worn & shorts & (place[:, 0] > 0), "Right": worn & shorts & (place[:, 0] <= 0)}
    # Rub out: whatever is as strong as a line, and a rim of 2.5 mm around it, gets the color of the cloth near it.
    strong = worn & (plan["strong"](old) > plan["from"])
    # His cords and loops stay as they are, and so does the edge of his collar.
    kept = loose_things(man, place) & shorts
    strong &= ~kept & (place[:, 1] < 1.38)
    rub = strong.copy()
    rub[worn] |= cKDTree(place[strong]).query(place[worn], distance_upper_bound=.0025, workers=-1)[0] < .0025
    rub &= ~kept
    new = old.copy()
    clean = np.nonzero(worn & ~rub & ~kept)[0][::5]
    _, who = cKDTree(place[clean]).query(place[rub], 40, workers=-1)
    new[rub] = np.median(old[clean][who], 1)
    # Draw them again.
    much = np.zeros(len(old))
    for part, here in whose.items():
        for points in plan.get(part, []):
            line = drawn(points, place[here], turn[here], round_[part][here], part)
            far = cKDTree(line).query(place[here], distance_upper_bound=.03, workers=-1)[0]
            much[here] = np.maximum(much[here], 1 - step(plan["wide"] - .0005, plan["wide"] + .0005, far))
        band = plan.get(part + " band")
        if band:
            top = PchipInterpolator(*np.array(band, float).T)(np.clip(round_[part][here], -180, 180)) * .01
            much[here] = np.maximum(much[here], step(-.0004, .0004, top - place[here, 1]))
    # Under the edge of the shirt, where it hangs over the shorts, there is no line.
    arm = sum(man.held[:, k] for k, x in enumerate(man.bones) if any(q in x for q in ("Arm", "Hand")))
    over = place[:, 1] - shirt_edge(man, cloth & (arm < .5))[0][around(man, place)[0]]
    much *= np.where(shorts, step(.004, .005, -over), step(-.0005, .0005, over))
    much[kept | ~worn | (kind == SLEEVES).any(1)] = 0
    new += (np.array(plan["color"], float) - new) * much[:, None]
    photo = man.photo.copy()
    photo[seen] = np.clip(np.round(new), 0, 255).astype(np.uint8)
    changed = np.zeros(on.shape, bool)
    changed[seen] = rub | (much > 0)
    return photo, changed


def clean_hands(man, photo):
    """The defender's palms: where his hands touched his black shorts, black stains were left on the skin."""
    hand = sum(man.held[:, k] for k, x in enumerate(man.bones) if "Hand" in x)
    seen = (man.on >= 0) & (of_pixels(man.on, man.share, man.skin_faces, hand) > .7)
    place = of_pixels(man.on, man.share, man.faces, man.place)[seen]
    old = photo[seen].astype(float)
    light = old.max(-1)
    some = np.arange(0, len(place), 7)
    tree = cKDTree(place[some])
    around_it = np.median(light[some][tree.query(place, 200, workers=-1)[1]], 1)
    stain = light < .42 * np.maximum(around_it, 90)
    near = cKDTree(place[stain]).query(place, distance_upper_bound=.003, workers=-1)[0] < .003
    fine = np.nonzero(~near)[0][::5]
    new = old.copy()
    new[near] = np.median(old[fine][cKDTree(place[fine]).query(place[near], 60, workers=-1)[1]], 1)
    out = photo.copy()
    out[seen] = np.round(new).astype(np.uint8)
    print("stains on his hands: %.2f %% of them" % (100 * near.mean()))
    return out


def written(man, photo, out, name):
    # The empty pixels beside a piece of the picture mix with it in the game: they get its new colors too.
    seen = man.on >= 0
    new = (photo != man.photo).any(-1)
    photo = np.where(ndimage.binary_dilation(new, iterations=8)[..., None], wet(photo, seen), photo)
    if man.photo_alpha is not None:
        photo = np.dstack([photo, np.round(man.photo_alpha * 255).astype(np.uint8)])
    Image.fromarray(photo).save(os.path.join(out, name + "_photo.png"))


if __name__ == "__main__":
    n = int(sys.argv[1])
    folder = sys.argv[2] if len(sys.argv) > 2 else BODIES
    out = sys.argv[3] if len(sys.argv) > 3 else folder
    men = {}
    for which in ("_real", ""):
        man = men[which] = Man(n, folder, which)
        man.on, man.share = paint(man.uv, man.faces, man.photo.shape[1], man.photo.shape[0])
    man, light = men["_real"], men[""]
    cloth = cloth_points(man)
    region = regions(man, cloth)
    # What is cloth, and which, the light body takes from the full one: the nearest point that looks the same way.
    near = cKDTree(np.c_[man.at, man.turned * .03]).query(np.c_[light.at, light.turned * .03])[1]
    for body, name, of in ((man, "man_%d_real" % n, slice(None)), (light, "man_%d" % n, near)):
        photo, changed = draw(body, region[of], cloth[of])
        print(name, "changed %.1f %% of his picture" % (100 * changed.mean()))
        if n == 1:
            photo = clean_hands(body, photo)
        written(body, photo, out, name)

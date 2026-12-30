"""Small spots on the clothes that are still marked as skin, or painted like skin (look only; used by cloth_look.py).

In his file the arm lies against the shirt, so a few spots of the shirt under the arm took the skin's mark or its color. They
shone as white and brown points once the arm went up. A spot is cloth when nearly all that lies around it, looking the same
way, is cloth.
"""
import numpy as np
from scipy.spatial import cKDTree

FRONT, BACK, SLEEVES = 3, 4, 5
ROUND, MANY = .018, 160


def around(place, turn, asked, pick):
    """The painted points next to the ones asked for, on the same side of the cloth."""
    near = cKDTree(np.c_[place, turn * .03][pick]).query(np.c_[place, turn * .03][asked], MANY, distance_upper_bound=ROUND, workers=-1)[1]
    there = near < len(pick)
    return np.where(there, pick[np.minimum(near, len(pick) - 1)], 0), there


def clean(place, turn, region, worn, high, color, line=None):
    """All by painted point of the picture. `line`: the color of the thin lines on the cloth, left alone. Changes worn, high, color."""
    shirt = np.isin(region, (FRONT, BACK, SLEEVES))
    pick = np.arange(0, len(place), 3)
    total = 0
    for _ in range(3):
        spots = np.nonzero(shirt & (worn < .5))[0]
        near, there = around(place, turn, spots, pick)
        cloth = there & (worn[near] > .5) & shirt[near]
        inside = cloth.sum(1) > .7 * np.maximum(there.sum(1), 12)
        spots, near, cloth = spots[inside], near[inside], cloth[inside]
        if not len(spots):
            break
        high[spots] = (high[near] * cloth).sum(1) / cloth.sum(1)
        color[spots] = color[near[np.arange(len(spots)), cloth.argmax(1)]]
        worn[spots] = 1
        total += len(spots)
    if line is not None:
        # Barbs on a line, thinner than the line is: little of it lies around them.
        c = color.astype(int)
        drawn = np.abs(c - line).sum(1) < 30
        all_of, spots = cKDTree(np.c_[place, turn * .03]), np.nonzero(shirt & drawn)[0]
        far, near = all_of.query(np.c_[place, turn * .03][spots], 96, distance_upper_bound=.004, workers=-1)
        there = near < len(place)
        near = np.minimum(near, len(place) - 1)
        barb = (drawn[near] & there).sum(1) < .3 * there.sum(1)
        dark = there[barb] & (c[near[barb]].sum(2) < 90)
        some = dark.any(1)
        color[spots[barb][some]] = color[near[barb][some][np.arange(some.sum()), dark[some].argmax(1)]]
        total += some.sum()
    # Painted like skin: warm and not dark, where the cloth around it is dark.
    c = color.astype(int)
    warm = shirt & (worn > .5) & (c[:, 0] - c[:, 2] > .25 * c[:, 0]) & (c.sum(1) > 90)
    if line is not None:
        drawn = np.abs(c - line).sum(1) < 30
        if drawn.any():
            warm &= cKDTree(place[drawn]).query(place, distance_upper_bound=.005)[0] > .005
    spots = np.nonzero(warm)[0]
    if len(spots):
        near, there = around(place, turn, spots, pick)
        dark = there & (worn[near] > .5) & (c[near].sum(2) < 90)
        inside = dark.sum(1) > .6 * np.maximum(there.sum(1), 12)
        color[spots[inside]] = color[near[inside][np.arange(inside.sum()), dark[inside].argmax(1)]]
        total += inside.sum()
    return total


def one_side(place, turn, region, full_place, full_turn, full_region):
    """The part of the clothes of each point: what most of the full body around it is, so no lone triangle of the sleeve stays on
    the shirt, and none of the arm. Skin becomes cloth only where nearly nothing but cloth looks the same way around it."""
    out = region.copy()
    asked = np.nonzero(region <= SLEEVES)[0]
    near = cKDTree(np.c_[full_place, full_turn * .03]).query(np.c_[place, turn * .03][asked], 40, workers=-1)[1]
    votes = np.stack([(full_region[near] == k).sum(1) for k in (FRONT, BACK, SLEEVES)], 1)
    some = np.where(region[asked] < FRONT, votes.sum(1) > 34, votes.sum(1) > 0)
    out[asked[some]] = np.array((FRONT, BACK, SLEEVES))[votes[some].argmax(1)]
    return out


def slivers(faces, uv, points, normals, region, painted, worn, high, color, line=None):
    """Triangles of the shirt so thin on the picture that no pixel is theirs: they read the pixel beside them, which can be his
    arm or an orange line, and stretch into a white or orange point when the arm goes up. That pixel becomes cloth.
    `painted`: place, normal and part of every painted pixel, and which these are. Returns the pixels it wrote, as a mask."""
    place, turn, part, seen = painted
    tall, wide = worn.shape
    wrote = np.zeros(worn.shape, bool)
    some = faces[np.isin(region[faces], (FRONT, BACK, SLEEVES)).all(1)]
    grid = np.array([(a, b, 6 - a - b) for a in range(7) for b in range(7 - a)]) / 6
    at = np.einsum("sk,fkc->fsc", grid, points[some]).reshape(-1, 3)
    way = np.einsum("sk,fkc->fsc", grid, normals[some]).reshape(-1, 3)
    way /= np.maximum(1e-9, np.linalg.norm(way, axis=1, keepdims=True))
    spot = np.einsum("sk,fkc->fsc", grid, uv[some]).reshape(-1, 2) * (wide, tall) - .5
    x, y = np.floor(spot).astype(int).T
    c, w, h = color[seen].astype(int), worn[seen], high[seen]
    good = np.nonzero(np.isin(part, (FRONT, BACK, SLEEVES)) & (w > .5))[0][::2]
    tree, all_of = cKDTree(np.c_[place, turn * .03][good]), cKDTree(np.c_[place, turn * .03][::3])
    drawn = cKDTree(place[np.abs(c - line).sum(1) < 30]) if line is not None else None
    for right, down in ((0, 0), (1, 0), (0, 1), (1, 1)):
        i, j = np.clip(y + down, 0, tall - 1), np.clip(x + right, 0, wide - 1)
        now = color[i, j].astype(int)
        warm = (now[:, 0] - now[:, 2] > .25 * now[:, 0]) & (now.sum(1) > 90)
        ask = np.nonzero((worn[i, j] < .5) | warm)[0]
        if not len(ask):
            continue
        near = all_of.query(np.c_[at, way * .03][ask], 24, workers=-1)[1]
        inside = (w[::3][near] > .5).mean(1) > .7
        who = good[tree.query(np.c_[at, way * .03][ask], 6, workers=-1)[1]]
        there = np.median(c[who], 1)
        only_color = worn[i, j][ask] >= .5
        if drawn is not None:
            # Not the line itself, nor its edge.
            inside &= ~only_color | ((drawn.query(at[ask])[0] > .0015) & ~(seen[i, j][ask] & (np.abs(now[ask] - line).sum(1) < 30)))
        inside &= ~only_color | (there.sum(1) < 90)
        k = ask[inside]
        worn[i[k], j[k]], high[i[k], j[k]] = 1, h[who[inside]].mean(1)
        color[i[k], j[k]] = there[inside]
        wrote[i[k], j[k]] = True
    return wrote

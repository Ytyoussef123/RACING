"""Team kits that hang on the body instead of being glued to it (look only): body_0..3.glb, the shirt, its sleeves and the shorts.

The shirt followed every hollow of the body under it. Cloth does not: it goes straight from one shoulder blade to the other, and
from the chest, the shoulder blades and the seat it falls down. Only points of the clothes move, outward; bones, their shares,
the pictures and the triangles stay.

  python3 -B tools/players/loose_kit.py <body.glb> <out.glb>     (once only, on a body whose kit is still tight; needs numpy, scipy)
  a third word, `legs`: only the legs under the shorts and the hem over them (`hem`: only the hem)
"""
import sys

import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates

from cloth_look import BACK, FRONT, SHORTS, SLEEVES, Glb, one_skin, step

ROUND, TALL = 96, 48


def tube(angle, level, far, low, high):
    """How far the cloth is from the middle: a table by angle and height, filled between the points."""
    a = np.linspace(-np.pi, np.pi, ROUND, endpoint=False)
    h = np.linspace(low, high, TALL)
    ga, gh = np.meshgrid(a, h)
    out, weight = np.zeros_like(ga), np.zeros_like(ga)
    wide_a, wide_h = .14, (high - low) / TALL * 1.3
    for k in range(len(angle)):
        da = (ga - angle[k] + np.pi) % (2 * np.pi) - np.pi
        w = np.exp(-(da / wide_a) ** 2 - ((gh - level[k]) / wide_h) ** 2) + 1e-12
        out += w * far[k]
        weight += w
    return out / weight, a, h


def hull(row, angle):
    """The outline of one height without its hollows: a string pulled round it."""
    p = np.stack([np.sin(angle), np.cos(angle)], 1) * row[:, None]
    order = np.lexsort((p[:, 1], p[:, 0]))

    def bends(u, v):
        return u[0] * v[1] - u[1] * v[0]

    def half(points):
        chain = []
        for q in points:
            while len(chain) > 1 and bends(chain[-1] - chain[-2], q - chain[-1]) <= 0:
                chain.pop()
            chain.append(q)
        return chain

    p = p[order]
    ring = np.array(half(p)[:-1] + half(p[::-1])[:-1])
    a, b = ring, np.roll(ring, -1, 0)
    d = np.stack([np.sin(angle), np.cos(angle)], 1)
    e = b - a
    # Where the ray of each angle leaves the ring.
    det = d[:, None, 0] * -e[None, :, 1] + d[:, None, 1] * e[None, :, 0]
    det = np.where(np.abs(det) < 1e-12, 1e-12, det)
    t = (a[None, :, 0] * -e[None, :, 1] + a[None, :, 1] * e[None, :, 0]) / det
    s = (d[:, None, 0] * a[None, :, 1] - d[:, None, 1] * a[None, :, 0]) / det
    return np.where((s >= -1e-6) & (s <= 1 + 1e-6) & (t > 0), t, 0).max(1)


def read(table, angle, level, low, high):
    x = (angle + np.pi) / 2 / np.pi * ROUND
    y = np.clip((level - low) / (high - low), 0, 1) * (TALL - 1)
    return map_coordinates(np.concatenate([table, table[:, :2]], 1), [y, x % ROUND], order=1, mode="nearest")


def hang(at, level, held, free, ease, falls, waves, seed):
    """How much further out each point goes. at: across and ahead from the middle; level: height, held (nothing moves) .. free (its
    edge); ease: room at the edge (m); falls: how far it comes back in under a wider place (m per m)."""
    angle, far = np.arctan2(at[:, 0], at[:, 1]), np.hypot(*at.T)
    low, high = min(held, free), max(held, free)
    table, a, h = tube(angle, level, far, low, high)
    loose = np.stack([hull(row, a) for row in table])
    order = range(TALL) if held < free else range(TALL - 1, -1, -1)
    before = None
    gap = abs(h[1] - h[0])
    for k in order:
        if before is not None:
            loose[k] = np.maximum(loose[k], loose[before] - falls * gap)
        before = k
    share = step(held, free, h) if held < free else step(0, 1, (held - h) / (held - free))
    rng = np.random.default_rng(seed)
    turn = sum(np.sin(n * a + rng.uniform(0, 6.28)) * rng.uniform(.5, 1) for n in (4, 6, 7, 9)) / 2
    loose = gaussian_filter(loose, (1.2, 1.2), mode=("nearest", "wrap"))
    more = np.maximum(0, loose - table) * np.minimum(1, share * 4)[:, None] + share[:, None] * (ease + waves * turn[None])
    return np.maximum(0, read(more, angle, level, low, high)), np.stack([np.sin(angle), np.cos(angle)], 1)


def higher_legs(glb):
    """Under the shorts his legs end in teeth, only 4 to 7 cm over the edge of the cloth, and that cut showed when he lifted a
    thigh. It goes up, out of sight, on one level."""
    place = glb.read("POSITION").astype(float)
    region = np.round(glb.read("COLOR_0")[:, 0] * 15).astype(int)
    faces = glb.read("indices").ravel().astype(int).reshape(-1, 3)
    one, first = one_skin(place)
    at, kind = place[first], np.zeros(len(first), int)
    kind[one] = region
    corners = one[faces]
    sides = np.sort(np.concatenate([corners[:, [0, 1]], corners[:, [1, 2]], corners[:, [2, 0]]]), 1)
    side, times = np.unique(sides, axis=0, return_counts=True)
    ends = np.unique(side[(times == 1) & (kind[side] <= 2).all(1)])
    edge = at[kind == SHORTS, 1].min()
    ends = ends[(at[ends, 1] > edge + .02) & (at[ends, 1] < edge + .16)]
    level = edge + .15
    new = at.copy()
    for sign in (1, -1):
        leg = ends[at[ends, 0] * sign > 0]
        middle = at[leg].mean(0)
        up = level - at[leg, 1]
        # A thigh is wider further up, and leans to the middle.
        new[leg, 0] = middle[0] + (at[leg, 0] - middle[0]) * (1 + 1.6 * up) - sign * .08 * up
        new[leg, 2] = middle[2] + (at[leg, 2] - middle[2]) * (1 + 1.6 * up)
        new[leg, 1] = level
        print("leg: %d points, up by %.1f to %.1f cm" % (len(leg), 100 * up.min(), 100 * up.max()))
    glb.write("POSITION", new[one])


def even_hem(glb):
    """The hem of the shorts is one smooth line round each leg: it had steps of up to 1 cm, seen as teeth when he lifts a thigh."""
    place, flat = glb.read("POSITION").astype(float), glb.read("TEXCOORD_0").astype(float)
    region = np.round(glb.read("COLOR_0")[:, 0] * 15).astype(int)
    one, first = one_skin(place)
    corners = one[glb.read("indices").ravel().astype(int).reshape(-1, 3)]
    names = [glb.doc["nodes"][k]["name"].split("_")[-1] for k in glb.doc["skins"][0]["joints"]]
    which, much = glb.read("JOINTS_0"), glb.read("WEIGHTS_0")
    left = sum(much[:, k] * np.array([names[j].startswith("Left") for j in which[:, k]]) for k in range(4))[first] > .5
    at, kind = place[first], np.zeros(len(first), int)
    kind[one] = region
    sides = np.sort(np.concatenate([corners[:, [0, 1]], corners[:, [1, 2]], corners[:, [2, 0]]]), 1)
    side, times = np.unique(sides, axis=0, return_counts=True)
    ends = np.unique(side[(times == 1) & (kind[side] == SHORTS).all(1)])
    ends = ends[at[ends, 1] < at[kind == SHORTS, 1].min() + .08]
    moved = np.zeros(len(first))
    waves = lambda a: np.stack([np.ones_like(a), np.sin(a), np.cos(a), np.sin(2 * a), np.cos(2 * a)], 1)
    for here in (left, ~left):
        hem = ends[here[ends]]
        middle = at[hem].mean(0)
        angle = lambda v: np.arctan2(at[v, 0] - middle[0], at[v, 2] - middle[2])
        smooth = np.linalg.lstsq(waves(angle(hem)), at[hem, 1], rcond=None)[0]
        off = waves(angle(hem)) @ smooth - at[hem, 1]
        print("hem: %d points, moved by %.1f cm at most" % (len(hem), 100 * np.abs(off).max()))
        # The cloth just over it goes along, less and less.
        near = np.nonzero((kind == SHORTS) & here)[0]
        order = np.argsort(angle(hem))
        low = np.interp(angle(near), angle(hem)[order], at[hem, 1][order], period=2 * np.pi)
        moved[near] = np.interp(angle(near), angle(hem)[order], off[order], period=2 * np.pi) * step(.06, 0, at[near, 1] - low)
        moved[hem] = off
    place[:, 1] += moved[one]
    flat[:, 1] -= moved[one] * (region == SHORTS)
    glb.write("POSITION", place)
    glb.write("TEXCOORD_0", flat)


def main(path, out, legs_only=""):
    glb = Glb(path)
    if legs_only != "hem":
        higher_legs(glb)
    even_hem(glb)
    if legs_only:
        glb.save(out)
        return
    place = glb.read("POSITION").astype(float)
    region = np.round(glb.read("COLOR_0")[:, 0] * 15).astype(int)
    faces = glb.read("indices").ravel().astype(int).reshape(-1, 3)
    new = place.copy()
    x, y, z = place.T
    shirt = np.isin(region, (FRONT, BACK))
    middle = np.median(z[shirt])
    top, end = 1.40, y[shirt].min()
    # Not the shoulders, and less and less toward the seams of the sleeves.
    more, way = hang(np.stack([x, z - middle], 1)[shirt], y[shirt], top, end, .016, .10, .005, 1)
    more *= step(.02, .12, top + .04 - y[shirt])
    new[shirt, 0] += more * way[:, 0]
    new[shirt, 2] += more * way[:, 1]
    print("shirt out by (cm): mean %.1f, most %.1f" % (100 * more.mean(), 100 * more.max()))
    for sign in (1, -1):
        some = (region == SLEEVES) & (x * sign > 0)
        far = x[some] * sign
        axis_y, axis_z = y[some].mean(), z[some].mean()
        at = np.stack([y[some] - axis_y, z[some] - axis_z], 1)
        long = np.maximum(1e-6, np.hypot(*at.T))
        room = .012 * step(far.min() + .03, far.max(), far)
        new[some, 1] += room * at[:, 0] / long
        new[some, 2] += room * at[:, 1] / long
        some = (region == SHORTS) & (x * sign > 0)
        leg = np.median(x[some & (y < y[some].min() + .12)])
        ahead = np.median(z[some])
        more, way = hang(np.stack([x - leg, z - ahead], 1)[some], y[some], .88, y[some].min(), .014, .06, .005, 2 + sign)
        # Between the legs there is no room.
        more *= step(.0, .06, np.abs(x[some])) * (1 - .6 * step(.3, 1, -way[:, 0] * sign))
        new[some, 0] += more * way[:, 0]
        new[some, 2] += more * way[:, 1]
        print("shorts out by (cm): mean %.1f, most %.1f" % (100 * more.mean(), 100 * more.max()))
    # The same point in two triangles goes the same way.
    one, first = one_skin(place)
    moved = np.zeros((len(first), 3))
    np.add.at(moved, one, new - place)
    moved /= np.bincount(one)[:, None]
    new = place + moved[one]
    # The way the skin looks, turned as much as the cloth turned.
    glb.write("POSITION", new)
    normal = glb.read("NORMAL").astype(float)

    def looks(p):
        n = np.zeros((len(first), 3))
        f = np.cross(p[faces[:, 1]] - p[faces[:, 0]], p[faces[:, 2]] - p[faces[:, 0]])
        for k in range(3):
            np.add.at(n, one[faces[:, k]], f)
        return (n / np.maximum(1e-12, np.linalg.norm(n, axis=1, keepdims=True)))[one]

    went = np.isin(region, (FRONT, BACK, SLEEVES, SHORTS))
    turned = normal + looks(new) - looks(place)
    turned /= np.maximum(1e-9, np.linalg.norm(turned, axis=1, keepdims=True))
    normal[went] = turned[went]
    glb.write("NORMAL", normal)
    a = glb.doc["accessors"][glb.part["attributes"]["POSITION"]]
    print("bounds", a.get("min"), a.get("max"), "now", new.min(0).round(3), new.max(0).round(3))
    glb.save(out)


if __name__ == "__main__":
    main(*sys.argv[1:4])

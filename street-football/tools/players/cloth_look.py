"""What is cloth on the user's men, and how it looks (look only: not one point or bone moves).

The files the user made know no difference between skin and cloth, and the shader needs it: cloth takes the light softly,
has folds, moves. This tool finds it on his pictures, by color and by what holds together:
  - the regions of the points (COLOR r), which were taken from the lighter body and had holes and teeth at the edges;
  - how freely the cloth moves at each point (COLOR g), and where it is on the cloth laid flat (UV2: laid());
  - photo picture, alpha: 1 cloth, 0 skin, hair, jewels, shoes;
  - relief picture, blue: on cloth the height of the folds (0 hollow .. 1 high), elsewhere how rough he is, as before.

  python3 -B tools/players/cloth_look.py <N> [folder of the bodies] [out folder]      (N: 0 Kandere, 1 Benzerrak, 2 Achterbosch)
Writes man_N_real.glb, man_N_real_photo.png, man_N_real_relief.png and the same three of the light man_N. Needs numpy, scipy,
pillow. May run twice on the same files.
"""
import json
import os
import struct
import sys

import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.sparse import coo_matrix, diags
from scipy.sparse.csgraph import connected_components
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree

import cloth_specks

HERE = os.path.dirname(os.path.abspath(__file__))
BODIES = os.path.join(HERE, "../../assets/art/players/bodies")
SKIN, HANDS, EYES, FRONT, BACK, SLEEVES, SHORTS, SOCKS, BOOTS, HAIR, CORDS = range(11)
# The white cords in front of Kandere's shorts and the loops at their slits: thin things that lie on the cloth and go with it
# (which thigh: degrees round it, 0 in front and 90 outside, and centimeters above the ground, from, to).
LOOSE_THINGS = {0: {"Left": [(-40, -18, 81, 110), (81, 97, 64.5, 70.2)], "Right": [(-40, -18, 81, 110), (77, 93, 64.5, 70.2)]}}
KINDS = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
# The height of the folds: a fold is what stands out of the cloth evened over this many meters, and this much (m) is a high one.
EVEN, HIGH = .035, .006


class Glb:
    """A body file whose numbers can be read, and written back in their place."""

    def __init__(self, path):
        raw = open(path, "rb").read()
        size = struct.unpack("<I", raw[12:16])[0]
        self.doc = json.loads(raw[20:20 + size])
        self.head, self.blob = raw[:28 + size], bytearray(raw[28 + size:])
        self.part = self.doc["meshes"][0]["primitives"][0]

    def _where(self, index):
        a = self.doc["accessors"][index]
        v = self.doc["bufferViews"][a["bufferView"]]
        kind, wide = np.dtype(KINDS[a["componentType"]]), WIDE[a["type"]]
        return a, kind, wide, v.get("byteOffset", 0) + a.get("byteOffset", 0), v.get("byteStride", 0) or kind.itemsize * wide

    def _cells(self, index):
        a, kind, wide, start, step = self._where(index)
        return np.arange(a["count"])[:, None] * step + np.arange(kind.itemsize * wide) + start, a, kind, wide

    def read(self, name):
        cells, a, kind, wide = self._cells(self.part["indices"] if name == "indices" else self.part["attributes"][name])
        x = np.frombuffer(bytes(self.blob), np.uint8)[cells].copy().view(kind).reshape(a["count"], wide)
        return x / np.iinfo(kind).max if a.get("normalized") and kind != np.float32 else x

    def write(self, name, x):
        cells, a, kind, wide = self._cells(self.part["attributes"][name])
        if a.get("normalized") and kind != np.float32:
            x = np.round(np.clip(x, 0, 1) * np.iinfo(kind).max)
        full = np.frombuffer(bytes(self.blob), np.uint8).copy()
        full[cells.ravel()] = np.ascontiguousarray(x.astype(kind)).view(np.uint8).ravel()
        self.blob = bytearray(full.tobytes())

    def save(self, path):
        open(path, "wb").write(self.head + bytes(self.blob))


def one_skin(place):
    """Points at the same place are one point of the skin: the number of each, and one of them for each."""
    _, first, one = np.unique(np.round(place, 5), axis=0, return_index=True, return_inverse=True)
    return one.ravel(), first


def neighbours(faces, count):
    e = np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]])
    a = coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(count,) * 2)
    return ((a + a.T) > 0).astype(float).tocsr()


def paint(uv, faces, wide, tall):
    """For every pixel of his picture: the triangle it is on (-1: none) and where on it."""
    on = np.full((tall, wide), -1, np.int32)
    share = np.zeros((tall, wide, 2), np.float32)
    q = uv[faces] * (wide, tall) - .5
    low = np.floor(q.min(1)).astype(int)
    size = np.ceil(q.max(1)).astype(int) - low + 1
    side = size.max(1)
    a, b, c = q[:, 0], q[:, 1], q[:, 2]
    area = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0])
    steps = [0, 4, 6, 8, 12, 16, 24, 32, 64, 128, 256, 512, 1024, 4096]
    for lo, hi in zip(steps, steps[1:]):
        some = np.nonzero((side > lo) & (side <= hi) & (np.abs(area) > 1e-9))[0]
        for part in np.array_split(some, max(1, len(some) * hi * hi // 20_000_000 + 1)):
            if not len(part):
                continue
            gx, gy = np.meshgrid(np.arange(hi), np.arange(hi))
            x = low[part, 0][:, None] + gx.ravel()
            y = low[part, 1][:, None] + gy.ravel()
            px, py = x - a[part, 0][:, None], y - a[part, 1][:, None]
            ab, ac, d = b[part] - a[part], c[part] - a[part], area[part][:, None]
            v = (px * ac[:, 1:2] - py * ac[:, 0:1]) / d
            w = (ab[:, 0:1] * py - ab[:, 1:2] * px) / d
            slack = 1e-4
            inside = (v >= -slack) & (w >= -slack) & (v + w <= 1 + slack) & (x >= 0) & (y >= 0) & (x < wide) & (y < tall)
            k, j = np.nonzero(inside)
            on[y[k, j], x[k, j]] = part[k]
            share[y[k, j], x[k, j]] = np.stack([v[k, j], w[k, j]], 1)
    return on, share


def of_pixels(on, share, faces, values):
    """The values of the points, on every pixel."""
    f = faces[np.maximum(on, 0)]
    v, w = share[..., 0], share[..., 1]
    if values.ndim > 1:
        v, w = v[..., None], w[..., None]
    return values[f[..., 0]] * (1 - v - w) + values[f[..., 1]] * v + values[f[..., 2]] * w


def skin_colored(c):
    """Colors 0..255 that are his skin: brown, neither grey nor as strong as a trim."""
    c = c.astype(float)
    top = c.max(-1)
    grey = (top - c.min(-1)) / np.maximum(top, 1)
    return (c[..., 0] > c[..., 2] * 1.28) & (c[..., 0] > c[..., 1] * 1.05) & (top > 14) & (grey < .56 + .2 * (top < 110))


class Man:
    def __init__(self, n, folder, which="_real"):
        self.n = n
        name = os.path.join(folder, "man_%d%s" % (n, which))
        self.glb = Glb(name + ".glb")
        photo = Image.open(name + "_photo.png")
        self.photo_alpha = np.asarray(photo)[..., 3] / 255 if photo.mode == "RGBA" else None
        self.photo = np.asarray(photo.convert("RGB"))
        self.relief = np.asarray(Image.open(name + "_relief.png").convert("RGB"))
        self.place = self.glb.read("POSITION").astype(float)
        self.normal = self.glb.read("NORMAL").astype(float)
        self.uv = self.glb.read("TEXCOORD_0").astype(float)
        self.faces = self.glb.read("indices").ravel().astype(int).reshape(-1, 3)
        self.color = self.glb.read("COLOR_0")
        self.one, self.first = one_skin(self.place)
        self.skin_faces = self.one[self.faces]
        self.near = neighbours(self.skin_faces, len(self.first))
        self.at = self.place[self.first]
        self.turned = np.zeros((len(self.first), 3))
        np.add.at(self.turned, self.one, self.normal)
        self.turned /= np.maximum(1e-9, np.linalg.norm(self.turned, axis=1, keepdims=True))
        q = self.at[self.skin_faces]
        area = np.linalg.norm(np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), axis=1) / 6
        self.area = np.bincount(self.skin_faces.ravel(), np.repeat(area, 3), len(self.first))
        doc = self.glb.doc
        nodes = [doc["nodes"][k] for k in doc["skins"][0]["joints"]]
        self.bones = [x["name"].split(":")[-1].replace("mixamorig", "").lstrip("_") for x in nodes]
        self.held = np.zeros((len(self.first), len(nodes)))
        who, much = self.glb.read("JOINTS_0")[self.first], self.glb.read("WEIGHTS_0")[self.first]
        for k in range(4):
            np.add.at(self.held, (np.arange(len(self.first)), who[:, k]), much[:, k])
        a = doc["accessors"][doc["skins"][0]["inverseBindMatrices"]]
        v = doc["bufferViews"][a["bufferView"]]
        bind = np.frombuffer(bytes(self.glb.blob), np.float32, a["count"] * 16, v.get("byteOffset", 0) + a.get("byteOffset", 0))
        rest = np.linalg.inv(bind.reshape(-1, 4, 4).transpose(0, 2, 1))
        self.joints = {x: rest[k][:3, 3] for k, x in enumerate(self.bones)}
        self.middle = self.joints["Spine1"][2]


def pieces(man, some):
    """Which points of `some` hold together: the number of each one's piece (-1: not in it), and how large each is (m2)."""
    n = len(some)
    keep = diags(some.astype(float))
    count, piece = connected_components(keep @ man.near @ keep, directed=False)
    return np.where(some, piece, -1), np.bincount(piece, man.area, count)


def save(man, out, name):
    man.glb.save(os.path.join(out, name + ".glb"))
    Image.fromarray(man.photo).save(os.path.join(out, name + "_photo.png"))
    Image.fromarray(man.relief).save(os.path.join(out, name + "_relief.png"))


Man.save = save


def cloth_points(man):
    """Per point of the skin: is it cloth. By the color of the pixels around it, then by what holds together."""
    on, share = man.on, man.share
    seen = on >= 0
    flesh = skin_colored(man.photo) & seen
    corner = man.skin_faces[on[seen]]
    v, w = share[seen].T
    count = len(man.first)
    total, brown = np.zeros(count), np.zeros(count)
    for k, s in enumerate((1 - v - w, v, w)):
        total += np.bincount(corner[:, k], s, count)
        brown += np.bincount(corner[:, k], s * flesh[seen], count)
    got = np.where(total < 1e-6, .5, brown / np.maximum(total, 1e-6))
    many = np.maximum(1, np.asarray(man.near.sum(1)).ravel())
    for _ in range(6):
        got = .5 * got + .5 * (man.near @ got) / many
    flesh = got > .5
    # A crumb of skin on the cloth is a dark trim, a crumb of cloth on the skin a jewel, a tattoo or his hair.
    piece, size = pieces(man, flesh)
    flesh &= size[piece] > .004
    piece, size = pieces(man, ~flesh)
    high = np.full(len(size), -9.)
    np.maximum.at(high, piece[~flesh], man.at[~flesh, 1])
    cloth = ~flesh & (size[piece] > .01) & (high[piece] < 1.66)
    # His shoes are not cloth.
    boots = np.round(man.color[man.first, 0] * 15) == BOOTS
    return cloth & ~boots


def places(man, place):
    """Degrees round the trunk (90: his left), round the left and the right thigh (90: outside), for places in the man."""
    out = {"trunk": np.degrees(np.arctan2(place[:, 0], place[:, 2] - man.middle))}
    for side, sign in (("Left", 1), ("Right", -1)):
        top, end = man.joints[side + "UpLeg"], man.joints[side + "Leg"]
        c = top + (end - top) * np.clip((place[:, 1] - top[1]) / (end[1] - top[1]), -.2, 1.2)[:, None]
        out[side] = np.degrees(np.arctan2((place[:, 0] - c[:, 0]) * sign, place[:, 2] - c[:, 2]))
    return out


def loose_things(man, place):
    """Which places are where his cords and loops are."""
    here = np.zeros(len(place), bool)
    round_ = places(man, place)
    for side, boxes in LOOSE_THINGS.get(man.n, {}).items():
        for a, b, low, high in boxes:
            here |= (round_[side] > a) & (round_[side] < b) & (place[:, 1] > low * .01) & (place[:, 1] < high * .01) & (
                (place[:, 0] > 0) == (side == "Left"))
    return here


TOP, TALL = 1.0, 150


def around(man, place):
    """The degree round his trunk (0..359) and how far from its middle."""
    x, z = place[:, 0], place[:, 2] - man.middle
    return (np.degrees(np.arctan2(x * .75, z)) + 180).astype(int) % 360, np.hypot(x, z)


def shirt_edge(man, some):
    """The height of the lower edge of his shirt at each degree round him: where the outside of the cloth goes in, from the
    shirt to the shorts. And how far out the cloth is at each degree, for every millimeter down from TOP."""
    worn = (man.on >= 0) & (of_pixels(man.on, man.share, man.skin_faces, some.astype(float)) > .5)
    place = of_pixels(man.on[worn], man.share[worn], man.faces, man.place)
    down = ((TOP - place[:, 1]) * 1000).astype(int)
    here = (down >= 0) & (down < TALL)
    round_, far = around(man, place[here])
    outer = np.zeros((TALL, 360))
    np.maximum.at(outer, (down[here], round_), far)
    outer = ndimage.grey_closing(np.hstack([outer, outer, outer]), (5, 3))
    goes_in = np.zeros_like(outer)
    goes_in[3:-3] = outer[:-6] - outer[6:]
    good = np.clip(ndimage.gaussian_filter(goes_in, (1, 2)), 0, .008) / .008
    good[-15:] = 0
    # The best way round, at most 1 mm up or down for a degree.
    best, came = good[:, 0].copy(), []
    for k in range(1, good.shape[1]):
        three = np.stack([np.r_[-9, best[:-1]] - .03, best, np.r_[best[1:], -9] - .03])
        came.append(three.argmax(0) - 1)
        best = three.max(0) + good[:, k]
    way = [int(best.argmax())]
    for c in came[::-1]:
        way.append(way[-1] + c[way[-1]])
    way = ndimage.gaussian_filter1d(np.array(way[::-1], float), 3)[360:720]
    return TOP - (way + .5) / 1000, outer[:, 360:720]


def regions(man, cloth):
    """The region of each point, clean: sleeves are what the arms carry, the shirt ends at its edge."""
    old = np.round(man.color[man.first, 0] * 15).astype(int)
    old[old == CORDS] = SHORTS
    arm = sum(man.held[:, k] for k, x in enumerate(man.bones) if any(q in x for q in ("Arm", "Hand")))
    kinds = np.stack([np.isin(old, (FRONT, BACK, SLEEVES)), old == SHORTS, old == SOCKS], 1).astype(float) * cloth[:, None]
    kinds[man.at[:, 1] > 1.05, 1:] = 0
    kinds[cloth & (man.at[:, 1] > 1.05), 0] = 1
    kinds[man.at[:, 1] < .55, :2] = 0
    kinds[cloth & (man.at[:, 1] < .55), 2] = 1
    # Skin that was called cloth gave no answer: the ones around say it.
    side = diags(cloth.astype(float)) @ man.near @ diags(cloth.astype(float))
    for _ in range(25):
        kinds += side @ kinds
        kinds /= np.maximum(1e-9, kinds.sum(1, keepdims=True))
    new = np.where(old == HANDS, HANDS, np.where(old == BOOTS, BOOTS, SKIN))
    # Shirt and shorts part at the edge of the shirt: outside, what is over it is shirt and what is under it shorts, and right
    # at it what stands out as far as the shirt. The lining behind the edge stays with the shorts, or it would hang out.
    trunk = cloth & (man.at[:, 1] > .55) & (arm < .5)
    round_, far = around(man, man.at)
    edge, outer = shirt_edge(man, cloth & (arm < .5))
    over = man.at[:, 1] - edge[round_]
    down = lambda y: np.clip(((TOP - y) * 1000).astype(int), 0, len(outer) - 1)
    outside = far > outer[down(man.at[:, 1]), round_] - .003
    shirt_far, shorts_far = outer[down(edge + .006), np.arange(360)], outer[down(edge - .009), np.arange(360)]
    lip = np.where((shirt_far - shorts_far > .0015)[round_], far > ((shirt_far + shorts_far) / 2)[round_], over > 0)
    above = np.where(np.abs(over) < .007, lip, over > 0) & (outside | (np.abs(over) < .007) | (over > .05))
    e = coo_matrix(diags(trunk.astype(float)) @ man.near @ diags(trunk.astype(float)))
    a, b = e.row, e.col
    way = man.at[b] - man.at[a]
    long = np.maximum(3e-4, np.linalg.norm(way, axis=1))
    hollow = np.maximum(0, -((man.turned[b] - man.turned[a]) * way).sum(1) / long)
    ease = np.exp(-9 * hollow) / long
    lap = coo_matrix((-ease, (a, b)), shape=(len(old),) * 2).tocsr()
    lap = diags(-np.asarray(lap.sum(1)).ravel()) + lap
    sure = trunk & (outside | (over < .012) | (over > .05))
    free = np.nonzero(trunk & ~sure)[0]
    known = np.nonzero(sure)[0]
    upper = above.astype(float)
    upper[free] = splu((lap[free][:, free] + 1e-6 * diags(np.ones(len(free)))).tocsc()).solve(-(lap[free][:, known] @ upper[known]))
    kinds[trunk, 0], kinds[trunk, 1] = upper[trunk], 1 - upper[trunk]
    shirt = np.where(man.at[:, 2] > man.middle, FRONT, BACK)
    new[cloth] = np.where(arm > .5, SLEEVES, np.stack([shirt, np.full(len(old), SHORTS), np.full(len(old), SOCKS)], 1)[
        np.arange(len(old)), kinds.argmax(1)])[cloth]
    if man.n in LOOSE_THINGS:
        tall, wide = man.photo.shape[:2]
        x, y = (np.clip(man.uv[man.first] * (wide, tall), 0, (wide - 1, tall - 1))).astype(int).T
        white = (new == SHORTS) & loose_things(man, man.at) & (man.photo[y, x].mean(-1) > 110)
        new[(new == SHORTS) & ((man.near @ white.astype(float)) > 0)] = CORDS
    return new


def step(low, high, x):
    t = np.clip((x - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def looseness(man, region):
    """How freely the cloth moves at each point: 0 where it is held (shoulders, waistband, collar), 1 at the free edge."""
    x, y, z = man.at.T
    loose = np.zeros(len(y))
    shirt = np.isin(region, (FRONT, BACK))
    end = np.quantile(y[shirt], .01)
    loose[shirt] = step(1.36, end + .02, y[shirt])
    sleeve = region == SLEEVES
    for side in ("Left", "Right"):
        here = sleeve & ((x > 0) == (side == "Left"))
        shoulder, elbow = man.joints[side + "Arm"], man.joints[side + "ForeArm"]
        way = (elbow - shoulder) / np.linalg.norm(elbow - shoulder)
        far = (man.at[here] - shoulder) @ way
        loose[here] = .55 * step(.06, np.quantile(far, .97), far)
    shorts = np.isin(region, (SHORTS, CORDS))
    end = np.quantile(y[shorts], .02)
    # Between the legs it is held.
    apart = step(.02, .10, np.abs(x[shorts]))
    loose[shorts] = .8 * step(.90, end + .02, y[shorts]) * (.35 + .65 * apart)
    # Evened, each piece of clothing by itself: the edge of the shirt goes, the shorts under it stay.
    own = np.select([np.isin(region, (FRONT, BACK, SLEEVES)), shorts], [1, 2], 0)
    e = coo_matrix(man.near)
    same = coo_matrix((np.ones(((own[e.row] == own[e.col])).sum()), (e.row[own[e.row] == own[e.col]], e.col[own[e.row] == own[e.col]])), shape=e.shape).tocsr()
    many = np.maximum(1, np.asarray(same.sum(1)).ravel())
    for _ in range(12):
        loose = np.where(own > 0, .5 * loose + .5 * (same @ loose) / many, 0)
    return loose


def laid(man, region):
    """Where each point is on its cloth laid flat: x how far round (0..1, 0.5 in front or outside), y meters along it (shirt and
    shorts: below the neck, as before)."""
    out = man.glb.read("TEXCOORD_1").astype(float)[man.first]
    x, y, z = (man.at - (0, 0, man.middle)).T
    trunk = np.isin(region, (FRONT, BACK))
    out[trunk, 0] = np.arctan2(x, z)[trunk] / 2 / np.pi + .5
    for side, sign in (("Left", 1), ("Right", -1)):
        for part, a, b in ((SLEEVES, "Arm", "ForeArm"), (SHORTS, "UpLeg", "Leg"), (SOCKS, "Leg", "Foot")):
            here = ((region == part) | ((part == SHORTS) & (region == CORDS))) & (x * sign > 0)
            top, end = man.joints[side + a], man.joints[side + b]
            way = (end - top) / np.linalg.norm(end - top)
            off = man.at[here] - top
            along = off @ way
            off = off - along[:, None] * way
            outside = np.cross([0, 0, 1.], way) * -sign
            outside *= np.sign(outside[0] * sign)
            ahead = np.cross(way, outside)
            ahead *= np.sign(ahead[2])
            out[here, 0] = np.arctan2(off @ ahead, off @ outside) / 2 / np.pi + .5 + (2 if side == "Right" else 0)
            if part == SLEEVES:
                out[here, 1] = along
    return out


def fold_heights(man, region):
    """Per point: how far (m) it stands out of its own cloth evened over EVEN meters."""
    out = np.zeros(len(region))
    group = np.select([np.isin(region, (FRONT, BACK)), region == SLEEVES, region == SHORTS, region == SOCKS], [1, 2, 3, 4], 0)
    for k in range(1, 5):
        faces = man.skin_faces[(group[man.skin_faces] == k).all(1)]
        used, f = np.unique(faces, return_inverse=True)
        f = f.reshape(-1, 3)
        p = man.at[used]
        q = p[f]
        mass = np.bincount(f.ravel(), np.repeat(np.linalg.norm(np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), axis=1) / 6, 3), len(p)) + 1e-9
        r, c, v = [], [], []
        for a in range(3):
            i, j = f[:, (a + 1) % 3], f[:, (a + 2) % 3]
            e, g = p[i] - p[f[:, a]], p[j] - p[f[:, a]]
            cot = np.clip((e * g).sum(1) / np.maximum(1e-12, np.linalg.norm(np.cross(e, g), axis=1)), .02, 20) / 2
            r += [i, j]
            c += [j, i]
            v += [cot, cot]
        b = coo_matrix((np.concatenate(v), (np.concatenate(r), np.concatenate(c))), shape=(len(p),) * 2).tocsr()
        flat = splu((diags(mass) + EVEN ** 2 / 4 * (diags(np.asarray(b.sum(1)).ravel()) - b)).tocsc())
        height = ((p - flat.solve(mass[:, None] * p)) * man.turned[used]).sum(1)
        # Round a limb everything stands out: only what differs from the cloth around it is a fold.
        height -= flat.solve(mass * flat.solve(mass * height))
        out[used] = height
    return out


def under_arm(man, region):
    """How much each point (0..1) is cloth that only shows when his arm goes up: side of the shirt and inside of the sleeve, face
    to face as he stands in his file. It is no fold, and it is not in the shade once the arm is away. Second: the same, reaching
    further, for the lump where sleeve and shirt are one in his file."""
    shirt, sleeve = np.isin(region, (FRONT, BACK)), region == SLEEVES
    hidden = np.zeros(len(region), bool)
    for here, there in ((shirt, sleeve), (sleeve, shirt)):
        far, who = cKDTree(man.at[there]).query(man.at[here], distance_upper_bound=.03)
        found = far < .03
        facing = np.zeros(len(far))
        facing[found] = (man.turned[here][found] * man.turned[there][who[found]]).sum(1)
        hidden[np.nonzero(here)[0][facing < -.3]] = True
    far = cKDTree(man.at[hidden]).query(man.at)[0]
    return tuple(np.where(shirt | sleeve, 1 - step(.004, wide, far), 0) for wide in (.03, .08))


def wet(picture, seen, pixels=8):
    """The colors of the pieces carried over their edges, so that the small copies of the picture mix no emptiness in."""
    far, (y, x) = ndimage.distance_transform_edt(~seen, return_indices=True)
    return np.where((far <= pixels)[..., None] if picture.ndim > 2 else far <= pixels, picture[y, x], picture)


def dress(man, region, loose, flat, fold, cloth, bare, of=None):
    """Writes it all in his file and his pictures. `bare`: under_arm(). `of`: the full body whose folds he gets, with its folds and cloth."""
    c = man.color.copy()
    c[:, 0] = region[man.one] / 15
    c[:, 1] = loose[man.one]
    c[:, 2] = np.maximum(c[:, 2], .7 * bare[man.one])
    c[:, 3] = np.clip(.5 + 2 * man.place[:, 2], 0, 1)
    man.glb.write("COLOR_0", c)
    man.glb.write("TEXCOORD_1", flat[man.one])
    seen = man.on >= 0
    if of is None:
        high, worn = (of_pixels(man.on, man.share, man.skin_faces, x) for x in (fold, cloth))
    else:
        full, fold, cloth = of
        # Every third pixel of the full body: closer together than its points.
        there = full.on >= 0
        pick = np.nonzero(there.ravel())[0][::3]
        at = lambda x: of_pixels(full.on, full.share, full.faces if len(x) == len(full.place) else full.skin_faces, x).reshape((-1,) + x.shape[1:])[pick]
        fold, cloth, from_place, from_turn = at(fold), at(cloth), at(full.place), at(full.normal)
        from_turn /= np.maximum(1e-9, np.linalg.norm(from_turn, axis=1, keepdims=True))
        place = of_pixels(man.on, man.share, man.faces, man.place)[seen]
        turn = of_pixels(man.on, man.share, man.faces, man.normal)[seen]
        turn /= np.maximum(1e-9, np.linalg.norm(turn, axis=1, keepdims=True))
        far, who = cKDTree(np.c_[from_place, from_turn * .015]).query(np.c_[place, turn * .015], 32, workers=-1)
        # Where the light body runs beside the full one, the nearest pixel jumps: there it takes the mean of more of them.
        soft = np.clip(1.5 * far[:, :1], .002, .008)
        much = np.exp(-(far ** 2 - far[:, :1] ** 2) / (2 * soft ** 2))
        much /= much.sum(1, keepdims=True)
        high, worn = (np.zeros(man.on.shape) for _ in range(2))
        high[seen], worn[seen] = ((x[who] * much).sum(1) for x in (fold, cloth))
    worn = step(.3, .7, worn)
    at = lambda x: of_pixels(man.on, man.share, man.faces, x)[seen]
    turn = at(man.normal)
    turn /= np.maximum(1e-9, np.linalg.norm(turn, axis=1, keepdims=True))
    is_cloth, tall, color = worn[seen], high[seen], man.photo[seen]
    print("spots cleaned (pixels):", cloth_specks.clean(at(man.place), turn, region[man.one][man.faces[man.on[seen], 0]], is_cloth, tall, color,
        (250, 144, 100) if man.n == 1 else None))
    man.photo = man.photo.copy()
    worn[seen], high[seen], man.photo[seen] = is_cloth, tall, color
    wrote = cloth_specks.slivers(man.faces, man.uv, man.place, man.normal, region[man.one], (at(man.place), turn,
        region[man.one][man.faces[man.on[seen], 0]], seen), worn, high, man.photo, (250, 144, 100) if man.n == 1 else None)
    print("pixels beside thin triangles:", wrote.sum())
    rough = man.relief[..., 2] / 255
    if man.photo_alpha is not None:
        # He was dressed before: under the cloth the picture holds folds, not how rough he is.
        rough = np.where(man.photo_alpha > .5, .7, rough)
    blue = np.where(worn > .5, high, rough)
    seen = seen | wrote
    blue[seen & (worn > .5)] = np.clip(blue, .02, 1)[seen & (worn > .5)]
    man.photo = np.dstack([man.photo, np.round(255 * wet(worn, seen)).astype(np.uint8)])
    man.relief = np.dstack([man.relief[..., :2], np.round(255 * wet(blue, seen)).astype(np.uint8)])


if __name__ == "__main__":
    n = int(sys.argv[1])
    folder = sys.argv[2] if len(sys.argv) > 2 else BODIES
    out = sys.argv[3] if len(sys.argv) > 3 else folder
    man = Man(n, folder)
    man.on, man.share = paint(man.uv, man.faces, man.photo.shape[1], man.photo.shape[0])
    cloth = cloth_points(man)
    region = regions(man, cloth)
    region = cloth_specks.one_side(man.at, man.turned, region, man.at, man.turned, region)
    loose = looseness(man, region)
    height = fold_heights(man, region)
    print(n, "regions", np.bincount(region, minlength=10), "changed %.1f %%" % (100 * (region != np.round(man.color[man.first, 0] * 15)).mean()),
          "folds (mm)", np.round(np.quantile(height[cloth], (.01, .1, .5, .9, .99)) * 1000, 1))
    bare, lump = under_arm(man, region)
    # Big folds go up less and less: cut at one height, they were flat pale plates.
    tall = np.abs(height) / HIGH * 2
    tall = np.where(tall < .6, tall, 1 - .4 * np.exp((.6 - tall) / 1.2))
    fold = np.where(region == CORDS, .5, .5 + np.sign(height) * tall / 2)
    fold += (.5 - fold) * lump
    dress(man, region, loose, laid(man, region), fold, cloth.astype(float), bare)
    man.save(out, "man_%d_real" % n)
    light = Man(n, folder, "")
    light.on, light.share = paint(light.uv, light.faces, light.photo.shape[1], light.photo.shape[0])
    near = cKDTree(np.c_[man.at, man.turned * .03]).query(np.c_[light.at, light.turned * .03], 4)
    much = 1 / (near[0] + 1e-3) ** 2
    much /= much.sum(1, keepdims=True)
    mix = lambda x: (x[near[1]] * much).sum(1)
    # The fine folds are painted on his picture from the full body, pixel by pixel.
    region = cloth_specks.one_side(light.at, light.turned, region[near[1][:, 0]], man.at, man.turned, region)
    dress(light, region, mix(loose), laid(light, region), None, None, mix(bare), (man, fold, cloth.astype(float)))
    light.save(out, "man_%d" % n)

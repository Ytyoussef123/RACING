"""Last touches on the bodies written by build_players.py, before they go in the game: a lower collar so
the neck shows, calmer cloth on the shoulders, straight hems, hair that fades into the skin, and a face
with more depth in the skin maps. Works on the finished files, so it does not need MPFB:

    python -I tools/players/refine_bodies.py <folder of build_players.py's files> <out folder>

(needs bpy for its ray tests, numpy, scipy, pillow). Run it on its own result and it does everything twice:
always start from the files of build_players.py."""
import json
import os
import struct
import sys

import numpy as np
import bpy  # noqa: F401 (brings mathutils)
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import glb_io  # noqa: E402

SKIN, HANDS, EYES, FRONT, BACK, SLEEVES, SHORTS, SOCKS, BOOTS, HAIR = range(10)
PARTS = {"skin": (SKIN, HANDS), "eyes": (EYES,), "shirt": (FRONT, BACK, SLEEVES), "shorts": (SHORTS,), "socks": (SOCKS,), "boots": (BOOTS,)}
# The trim mask is 0.72 at the edge of the trim and changes by this much per meter: a straight line for
# the shader, whatever the size of the triangles.
TRIM_AT, TRIM_SLOPE = .72, 4.0
TRIM_WIDE = {"shirt": .013, "shorts": .012, "socks": .014}
COLLAR_SHARE = .3  # what is left of the height of the collar above the root of the neck
# Meters over which the hair fades into the skin: at the forehead, at the sides and the nape.
FADE = {"hair_short": (.016, .055), "hair_mohawk": (.014, .014), "hair_afro": (.014, .02), "hair_long": (.014, .016)}


def read_glb(path):
    """Bones and meshes in the shape write_glb takes."""
    raw = open(path, "rb").read()
    size = struct.unpack("<I", raw[12:16])[0]
    doc, blob = json.loads(raw[20:20 + size]), raw[28 + size:]

    def get(i):
        acc = doc["accessors"][i]
        view = doc["bufferViews"][acc["bufferView"]]
        kind = {5126: "<f4", 5121: "u1", 5123: "<u2"}[acc["componentType"]]
        wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[acc["type"]]
        return np.frombuffer(blob, kind, acc["count"] * wide, view["byteOffset"]).reshape(-1, wide)

    nodes, skin = doc["nodes"], doc["skins"][0]
    inverse = get(skin["inverseBindMatrices"])
    parent = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}
    bones = [(nodes[i]["name"].replace("mixamorig_", ""), parent.get(i, -1), nodes[i]["rotation"], nodes[i]["translation"],
              np.linalg.inv(inverse[k].reshape(4, 4).T.astype(float))) for k, i in enumerate(skin["joints"])]
    meshes = {}
    for m in doc["meshes"]:
        p = m["primitives"][0]
        a = {k: get(v) for k, v in p["attributes"].items()}
        meshes[m["name"]] = dict(pos=a["POSITION"].astype(float), nrm=a["NORMAL"].astype(float), uv=a["TEXCOORD_0"].astype(float),
                                 col=a["COLOR_0"] / 255.0, joints=a["JOINTS_0"].astype(int), weights=a["WEIGHTS_0"].astype(float),
                                 idx=get(p["indices"]).reshape(-1, 3).astype(int))
    return bones, meshes


class Cloth:
    """One part of a mesh with its corners welded: `at` gives each corner its point."""

    def __init__(self, mesh, regions, bones):
        region = np.round(mesh["col"][:, 0] * 15).astype(int)
        self.mesh, self.corners = mesh, np.nonzero(np.isin(region, regions))[0]
        inside = np.zeros(len(region), bool)
        inside[self.corners] = True
        _, first, at = np.unique(np.round(mesh["pos"][self.corners], 5), axis=0, return_index=True, return_inverse=True)
        self.at = np.full(len(region), -1)
        self.at[self.corners] = at.ravel()
        self.first = self.corners[first]
        self.pos = mesh["pos"][self.first].copy()
        self.tri = self.at[mesh["idx"][inside[mesh["idx"]].all(1)]]
        self.weights = np.zeros((len(self.pos), bones))
        for k in range(4):
            np.add.at(self.weights, (np.arange(len(self.pos)), mesh["joints"][self.first, k]), mesh["weights"][self.first, k])
        edges = np.sort(np.concatenate([self.tri[:, [0, 1]], self.tri[:, [1, 2]], self.tri[:, [2, 0]]]), 1)
        self.edges, count = np.unique(edges, axis=0, return_counts=True)
        self.rim = self.edges[count == 1]
        self.border = np.zeros(len(self.pos), bool)
        self.border[self.rim] = True

    def around(self, values):
        """The mean of the neighbours."""
        total, count = np.zeros_like(values), np.zeros(len(values))
        for a, b in ((0, 1), (1, 0)):
            np.add.at(total, self.edges[:, a], values[self.edges[:, b]])
            np.add.at(count, self.edges[:, a], 1)
        return total / np.maximum(count, 1).reshape(-1, *[1] * (values.ndim - 1))

    def normals(self):
        n = np.zeros_like(self.pos)
        p = self.pos[self.tri]
        flat = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
        for k in range(3):
            np.add.at(n, self.tri[:, k], flat)
        return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)

    def from_rim(self, rim=None):
        """Meters from each point to the nearest border."""
        rim = self.rim if rim is None else rim
        a, b = self.pos[rim[:, 0]], self.pos[rim[:, 1]]
        t = np.clip((((self.pos[:, None] - a) * (b - a)).sum(-1)) / np.maximum(((b - a) ** 2).sum(-1), 1e-12), 0, 1)
        return np.linalg.norm(self.pos[:, None] - a - t[..., None] * (b - a), axis=-1).min(1)

    def store(self, trim=None):
        c, m = self.corners, self.mesh
        m["pos"][c], m["nrm"][c] = self.pos[self.at[c]], self.normals()[self.at[c]]
        w = self.weights[self.at[c]]
        top = np.argsort(-w, 1)[:, :4]
        kept = np.take_along_axis(w, top, 1)
        kept /= np.maximum(kept.sum(1, keepdims=True), 1e-9)
        top[kept < 1e-4] = 0
        m["joints"][c], m["weights"][c] = top, kept
        m["col"][c, 3] = .5 + 2 * m["pos"][c, 2]
        if trim is not None:
            m["col"][c, 1] = trim[self.at[c]]


def trim(distance, wide):
    return np.clip(TRIM_AT + (wide - distance) * TRIM_SLOPE, 0, 1)


def tailor(mesh, joint, bones):
    """Shirt, shorts and socks."""
    neck, shoulder, hip = joint["Neck"], joint["LeftArm"][0], joint["Hips"][1]
    skin = Cloth(mesh, PARTS["skin"], bones)
    tree = BVHTree.FromPolygons(skin.pos.tolist(), skin.tri.tolist())
    shirt = Cloth(mesh, PARTS["shirt"], bones)
    region = np.round(mesh["col"][shirt.first, 0] * 15).astype(int)
    # The bones that move each point change slowly from one point to the next: no spikes on the shoulders.
    for _ in range(6):
        shirt.weights = .5 * shirt.weights + .5 * shirt.around(shirt.weights)
    y, x = shirt.pos[:, 1], np.abs(shirt.pos[:, 0])
    high = np.clip((y - neck[1] + .16) / .08, 0, 1) * np.clip((shoulder + .09 - x) / .04, 0, 1)
    for _ in range(6):
        calm = shirt.around(shirt.pos)
        shirt.pos += (~shirt.border * high)[:, None] * .5 * (calm - shirt.pos)
    # The collar comes down to the root of the neck, and stays outside of the skin.
    collar = shirt.border & (y > neck[1] - .06) & (x < shoulder * .75)
    root = neck[1] - .012
    top = np.maximum(shirt.pos[:, 1] - root, 0)
    front = np.clip((shirt.pos[:, 2] - neck[2]) / .06, 0, 1)
    shirt.pos[:, 1] -= top * (1 - COLLAR_SHARE) + .016 * front * np.clip(top / .02, 0, 1)
    near = np.nonzero((shirt.pos[:, 1] > neck[1] - .07) & (x < shoulder))[0]
    for i in near:
        middle = np.array([0, shirt.pos[i, 1], neck[2]])
        way = shirt.pos[i] - middle
        far = np.linalg.norm(way)
        way = way / max(far, 1e-6)
        hit = tree.ray_cast(Vector(middle + way * .3), Vector(-way), .3)[0]
        if hit is not None:
            out = np.linalg.norm(np.array(hit) - middle) + (.004 if collar[i] else .006)
            shirt.pos[i] = middle + way * max(far, out)
    for _ in range(2):
        ring = np.zeros_like(shirt.pos)
        count = np.zeros(len(ring))
        for a, b in ((0, 1), (1, 0)):
            np.add.at(ring, shirt.rim[:, a], shirt.pos[shirt.rim[:, b]])
            np.add.at(count, shirt.rim[:, a], 1)
        shirt.pos[collar] = .5 * shirt.pos[collar] + .5 * ring[collar] / count[collar, None]
    hems = [shirt.from_rim(shirt.rim[collar[shirt.rim].all(1)])]
    low = shirt.border & (y < hip)
    hems.append(np.where(region == SLEEVES, 9, shirt.pos[:, 1] - np.median(shirt.pos[low, 1])))
    cuff = shirt.border & (x > shoulder + .05)
    hems.append(np.where(x > shoulder, np.median(np.abs(shirt.pos[cuff, 0])) - np.abs(shirt.pos[:, 0]), 9))
    shirt.store(trim(np.maximum(np.min(hems, 0), 0), TRIM_WIDE["shirt"]))
    # The patterns are printed straight: across from the middle, down from the neck.
    side = np.round(mesh["col"][:, 0] * 15).astype(int)
    for part in (FRONT, BACK):
        c = np.nonzero(side == part)[0]
        way = np.sign(np.corrcoef(mesh["pos"][c, 0], mesh["uv"][c, 0])[0, 1])
        mesh["uv"][c, 0] = .5 + way * mesh["pos"][c, 0]
        drop = np.median(mesh["uv"][c, 1] + mesh["pos"][c, 1])
        mesh["uv"][c, 1] = drop - mesh["pos"][c, 1]
    c = side == SLEEVES
    mesh["uv"][c] = np.stack([.5 + mesh["pos"][c, 0], drop - mesh["pos"][c, 1]], 1)

    shorts = Cloth(mesh, PARTS["shorts"], bones)
    for _ in range(3):
        shorts.weights = .5 * shorts.weights + .5 * shorts.around(shorts.weights)
    hem = shorts.border & (shorts.pos[:, 1] < hip - .1)
    shorts.store(trim(np.maximum(shorts.pos[:, 1] - np.median(shorts.pos[hem, 1]), 0), TRIM_WIDE["shorts"]))
    socks = Cloth(mesh, PARTS["socks"], bones)
    up = socks.rim[(socks.pos[socks.rim][:, :, 1] > joint["LeftLeg"][1] - .2).all(1)]
    socks.store(trim(socks.from_rim(up), TRIM_WIDE["socks"]))


def finer(mesh, chosen=None, longest=0):
    """Each triangle cut in four (or less at the limit of the `chosen` corners and where the edges are
    not over `longest` meters), the new points on the curve of the surface."""
    mesh = {k: v.copy() for k, v in mesh.items()}
    chosen = np.ones(len(mesh["pos"]), bool) if chosen is None else chosen
    middle, idx = {}, []

    def between(a, b):
        if not (chosen[a] and chosen[b]) or np.linalg.norm(mesh["pos"][a] - mesh["pos"][b]) < longest:
            return -1
        return middle.setdefault((min(a, b), max(a, b)), len(mesh["pos"]) + len(middle))

    for t in mesh["idx"]:
        cut = [between(t[k], t[(k + 1) % 3]) for k in range(3)]
        found = sum(c >= 0 for c in cut)
        # The corners turned so that the edge that is alone comes first.
        k = 0 if found in (0, 3) else [c >= 0 for c in cut].index(found == 1)
        (a, b, c), (ab, bc, ca) = np.roll(t, -k), np.roll(cut, -k)
        idx += {0: [[a, b, c]], 1: [[a, ab, c], [ab, b, c]], 2: [[a, b, bc], [a, bc, ca], [ca, bc, c]],
                3: [[a, ab, ca], [ab, b, bc], [ca, bc, c], [ab, bc, ca]]}[found]
    a, b = np.array(list(middle)).T
    pa, pb, na, nb = mesh["pos"][a], mesh["pos"][b], mesh["nrm"][a], mesh["nrm"][b]
    # A curved edge: how much each end's plane rises above the straight middle (PN triangles).
    lift = (((pb - pa) * na).sum(1, keepdims=True) * na - ((pb - pa) * nb).sum(1, keepdims=True) * nb) / 8
    out = {"pos": (pa + pb) / 2 - lift, "nrm": na + nb, "uv": (mesh["uv"][a] + mesh["uv"][b]) / 2, "col": (mesh["col"][a] + mesh["col"][b]) / 2,
           "joints": mesh["joints"][a], "weights": mesh["weights"][a]}
    out["nrm"] /= np.linalg.norm(out["nrm"], axis=1, keepdims=True)
    for k, v in out.items():
        mesh[k] = np.concatenate([mesh[k], v])
    mesh["idx"] = np.array(idx)
    return mesh


def barber(name, mesh, eye, bones, scalp):
    """A rounder head of hair that fades into the skin at its edge; COLOR.g: 1 skin .. 0 hair."""
    mesh = finer(mesh)
    part = Cloth(mesh, (HAIR,), bones)
    for _ in range(3):
        part.pos += (~part.border)[:, None] * .4 * (part.around(part.pos) - part.pos)
    p = part.pos
    far = part.from_rim(part.rim[(p[part.rim][:, :, 1] > eye[1] - .075).all(1)] if name == "hair_long" else None)
    side = np.clip((np.abs(p[:, 0]) - .045) / .02, 0, 1)
    back = np.clip((eye[2] - .10 - p[:, 2]) / .04, 0, 1)
    front, around = FADE[name]
    wide = front + (around - front) * np.maximum(side, back)
    # At its edge it lies on the skin: no step where the hair ends.
    thick = np.clip(far / wide, 0, 1)
    for i in np.nonzero(thick < 1)[0]:
        hit, way = scalp.find_nearest(Vector(p[i]))[:2]
        if hit is not None:
            on = np.array(hit) + np.array(way) * .0012
            p[i] = on + (p[i] - on) * thick[i] ** .7
    part.store(1 - thick)
    if name != "hair_long":
        # Laid flat around the crown, in meters: the curls keep their size everywhere.
        out = mesh["pos"] - np.array([0, eye[1] + .02, eye[2] - .09])
        flat = np.linalg.norm(out[:, [0, 2]], axis=1)
        mesh["uv"] = .5 + out[:, [0, 2]] / np.maximum(flat, 1e-6)[:, None] * (np.arctan2(flat, out[:, 1]) * .1)[:, None]
    return mesh


def tidy_skin(mesh, joint, bones):
    """No skin through the shirt: what the shirt hides goes away, the rim that is left goes under it."""
    neck, shoulder = joint["Neck"], joint["LeftArm"][0]
    shirt = Cloth(mesh, PARTS["shirt"], bones)
    p = shirt.pos
    rim = shirt.rim[((np.abs(p[:, 0]) < shoulder * .75) & (p[:, 1] > neck[1] - .09))[shirt.rim].all(1)]
    a = (p[rim[:, 0]] + p[rim[:, 1]]) / 2
    skin = Cloth(mesh, PARTS["skin"], bones)
    q = skin.pos
    trunk = (np.abs(q[:, 0]) < shoulder + .06) & (q[:, 1] > neck[1] - .4) & (q[:, 1] < neck[1] + .05)
    gap = q[:, None] - a
    near = np.linalg.norm(gap, axis=-1).argmin(1)
    far, below = np.linalg.norm(gap, axis=-1).min(1), q[:, 1] < a[near, 1] - .004
    hidden = np.zeros(len(mesh["pos"]), bool)
    hidden[skin.corners] = (trunk & below & (far > .03))[skin.at[skin.corners]]
    mesh["idx"] = mesh["idx"][~hidden[mesh["idx"]].all(1)]
    under = trunk & below
    skin.pos -= (under * np.clip(far / .03, 0, 1))[:, None] * .012 * skin.normals()
    skin.weights[under] = shirt.weights[np.linalg.norm(q[under][:, None] - p, axis=-1).argmin(1)]
    keep = mesh["nrm"].copy()
    skin.store()
    still = ~np.isin(np.arange(len(keep)), skin.corners[(trunk & below)[skin.at[skin.corners]]])
    mesh["nrm"][still] = keep[still]


def skin_places(mesh, size):
    """The place on the body of every texel of the skin maps."""
    region = np.round(mesh["col"][:, 0] * 15).astype(int)
    out, done = np.zeros((size, size, 3)), np.zeros((size, size), bool)
    for t in mesh["idx"][np.isin(region[mesh["idx"]], (SKIN, HANDS)).all(1)]:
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
    near = distance_transform_edt(~done, return_distances=False, return_indices=True)
    return out[near[0], near[1]], done


def face(mesh, source, target):
    """More depth in the face, fuller eyebrows, and hair that thins out toward the hairline."""
    detail = np.asarray(Image.open(os.path.join(source, "skin_detail.png")).convert("RGB")) / 255.0
    hair = np.asarray(Image.open(os.path.join(source, "skin_hair.png")).convert("RGB")) / 255.0
    size = len(detail)
    place, _ = skin_places(mesh, size)
    eyes = mesh["pos"][np.round(mesh["col"][:, 0] * 15) == EYES]
    eye = eyes[eyes[:, 0] > 0].mean(0)
    x, y, z = np.abs(place[..., 0]), place[..., 1], place[..., 2]
    rng = np.random.default_rng(3)
    noise = lambda s: (lambda a: a / a.std())(gaussian_filter(rng.standard_normal((size, size)), s))
    blob = lambda cx, cy, wx, wy: np.exp(-(((x - cx) / wx) ** 2 + ((y - cy) / wy) ** 2))
    step = lambda a, b, v: np.clip((v - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((v - a) / (b - a), 0, 1))
    front = step(-.05, -.02, z - eye[2])
    head = step(eye[1] - .13, eye[1] - .11, y) * step(.12, .09, x)
    lip = detail[..., 1]
    mouth = place[(lip > .8) & (z > eye[2] - .02) & (y > eye[1] - .12) & (y < eye[1] - .03)].mean(0)
    shade = detail[..., 0]
    shade = np.where(head > 0, shade.mean() + (shade - gaussian_filter(shade, 5)) * 1.3 + (gaussian_filter(shade, 5) - gaussian_filter(shade, 25)) * .25
                     + (gaussian_filter(shade, 25) - shade.mean()) * .6, shade)
    ex, ey, my = eye[0], eye[1], mouth[1]
    shade -= front * (.10 * blob(ex, ey + .010, .019, .006) + .07 * blob(ex, ey - .016, .017, .006)  # lids, under the eyes
                      + .09 * blob(ex - .016, ey + .004, .006, .010)  # beside the nose
                      + .10 * blob(.009, my + .024, .006, .004) + .07 * blob(0, my - .013, .018, .004)  # nostrils, under the lip
                      + .05 * blob(.030, my + .012, .006, .018) + .06 * blob(.052, my + .012, .012, .024)  # folds, hollow cheeks
                      + .16 * blob(0, my, .024, .0016))  # between the lips
    shade += front * (.06 * blob(0, ey - .012, .005, .026) + .05 * blob(.043, ey - .020, .014, .009) + .04 * blob(0, ey + .045, .03, .016)
                      + .04 * blob(0, my - .032, .012, .008))  # light on the nose, cheekbones, forehead, chin
    shade += head * .012 * noise(.7)
    warm = np.maximum(lip * front, .30 * front * (blob(.040, ey - .035, .018, .014) + .8 * blob(0, ey - .036, .010, .009)))
    warm = np.where(head > .5, np.maximum(warm, .35 * step(.066, .074, x) * step(ey - .05, ey - .03, y) * step(ey + .03, ey + .01, y)), lip)
    dx = x - ex
    arc = ey + .0205 + .0045 * np.cos(dx * 60) - .10 * np.clip(dx - .008, 0, 1)
    thick = np.maximum(.0066 - .09 * np.clip(dx, 0, .05), .0016)
    hairs = .72 + .28 * np.sin((dx * 1500 + (y - arc) * 1500 * np.sign(dx + .004)) + 2 * noise(2))
    brow = np.exp(-((y - arc) / thick) ** 2) * step(-.025, -.015, dx) * step(.033, .022, dx) * front * hairs
    # The hairline of outfit.py, thinner and thinner on the sides and the nape.
    back = step(.035, .135, eye[2] - z)
    side = step(.035, .065, x) * (1 - back)
    line = ey + .062 - .10 * back - .018 * side
    fade = .010 + .045 * np.maximum(side, back)
    grain = np.clip(.5 + .33 * noise(.9), 0, 1)
    dense = step(-.004, 1, (y - line) / fade)
    scalp = np.where(head > 0, np.clip(dense * 1.5 - (1 - dense) * grain * .5, 0, 1), hair[..., 0]) * step(ey - .06, ey - .045, y)
    beard = hair[..., 1] * (.55 + .45 * grain)
    save = lambda name, *c: Image.fromarray((np.clip(np.stack(c, -1), 0, 1) * 255).astype("u1")).save(os.path.join(target, name))
    save("skin_detail.png", shade, warm, brow)
    save("skin_hair.png", scalp, beard, beard * 0)


def curls(target, size=256):
    """hair.png, a tile of short curly hair: slope along x and y, height (as cloth.png)."""
    rng = np.random.default_rng(11)
    soft = lambda s: (lambda a: a / a.std())(gaussian_filter(rng.standard_normal((size, size)), s, mode="wrap"))
    bend = 9 * soft(9)
    high = np.sin(soft((2.2, 1.4)) * 2.2 + bend) + .8 * soft(1.6) + .5 * soft(4)
    high = (high - high.min()) / np.ptp(high)
    slope = lambda axis: np.clip(.5 + (np.roll(high, -1, axis) - np.roll(high, 1, axis)) * 1.3, 0, 1)
    Image.fromarray((np.stack([slope(1), slope(0), high], -1) * 255).astype("u1")).save(os.path.join(target, "hair.png"))


def main(source, target):
    for number in range(4):
        name = "body_%d.glb" % number
        bones, meshes = read_glb(os.path.join(source, name))
        joint = {b[0]: b[4][:3, 3] for b in bones}
        body = meshes["body"]
        if number == 0:
            face(body, source, target)
        tailor(body, joint, len(bones))
        tidy_skin(body, joint, len(bones))
        part = np.round(body["col"][:, 0] * 15).astype(int)
        body = meshes["body"] = finer(body, (part == SKIN) & (body["pos"][:, 1] > joint["Neck"][1] + .04), .0135)
        eyes = body["pos"][np.round(body["col"][:, 0] * 15) == EYES]
        eye = eyes[eyes[:, 0] > 0].mean(0)
        skin = Cloth(body, PARTS["skin"], len(bones))
        scalp = BVHTree.FromPolygons(skin.pos.tolist(), skin.tri.tolist())
        out = {k: m if k == "body" else barber(k, m, eye, len(bones), scalp) for k, m in meshes.items()}
        glb_io.write_glb(os.path.join(target, name), bones, out)
        print(name, {k: len(m["idx"]) for k, m in out.items()})
    curls(target)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])

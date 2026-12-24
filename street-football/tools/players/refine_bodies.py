"""Last touches on the bodies written by build_players.py, before they go in the game: a lower collar so
the neck shows, calmer cloth on the shoulders, straight hems, hair that fades into the skin, and a face
with more depth in the skin maps. Works on the finished files, so it does not need MPFB:

    python -I tools/players/refine_bodies.py <folder of build_players.py's files> <folder of the photographs> <out folder>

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
from scipy.ndimage import gaussian_filter

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import glb_io  # noqa: E402
import skin_photos  # noqa: E402

SKIN, HANDS, EYES, FRONT, BACK, SLEEVES, SHORTS, SOCKS, BOOTS, HAIR = range(10)
PARTS = {"skin": (SKIN, HANDS), "eyes": (EYES,), "shirt": (FRONT, BACK, SLEEVES), "shorts": (SHORTS,), "socks": (SOCKS,), "boots": (BOOTS,)}
# The trim mask is 0.72 at the edge of the trim and changes by this much per meter: a straight line for
# the shader, whatever the size of the triangles.
TRIM_AT, TRIM_SLOPE = .72, 4.0
TRIM_WIDE = {"shirt": .013, "shorts": .012, "socks": .014}
COLLAR_SHARE = .3  # what is left of the height of the collar above the root of the neck
LID_UP = .0018  # meters
LOOSE = .013  # meters between the limb and the end of the sleeve or shorts
TUCK = (.008, .022)  # meters: under the sleeves, under the shorts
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


# Muscles: the limb, from joint to joint; its middle and half length (share of the limb), how much wider
# there, and the side it is on (up/down for the arms held out, z: + front; None: all around).
MUSCLES = [("Arm", "ForeArm", .50, .30, .10, None), ("Arm", "ForeArm", .55, .24, .08, (0, .3, 1)),
           ("ForeArm", "Hand", .26, .26, .17, None),
           ("Leg", "Foot", .27, .22, .10, (0, 0, -1)), ("Leg", "Foot", .30, .24, .05, None),
           ("UpLeg", "Leg", .82, .14, .06, (0, 0, 1))]


def strengthen(mesh, joint, bones):
    """The arms and legs of a man who trains, and shoulders that fill the sleeves."""
    for name in ("skin", "shirt", "socks"):
        part = Cloth(mesh, PARTS[name], bones)
        before = part.pos.copy()
        for side in ("Left", "Right"):
            for top, end, middle, half, wider, way in MUSCLES:
                if (name == "socks") != (top == "Leg") and name != "skin" or name == "shirt" and top != "Arm":
                    continue
                a, b = joint[side + top], joint[side + end]
                along = b - a
                p = before
                t = ((p - a) @ along) / (along @ along)
                out = p - a - t[:, None] * along
                far = np.linalg.norm(out, axis=1)
                swell = np.clip(1 - ((t - middle) / half) ** 2, 0, 1) ** 1.5 * (far < .11) * (t > 0)
                if way is not None:
                    swell *= np.clip(out @ np.array(way, float) / np.maximum(far, 1e-6) / np.linalg.norm(way), 0, 1)
                part.pos += out * (swell * wider)[:, None]
        keep = mesh["nrm"].copy()
        moved = np.linalg.norm(part.pos - before, axis=1) > 1e-5
        trims = mesh["col"].copy()
        part.store()
        still = part.corners[~moved[part.at[part.corners]]]
        mesh["nrm"][still] = keep[still]
        mesh["col"][:, 1] = trims[:, 1]


def shoes(mesh):
    """Boots: uv across the foot from its middle (0.5 + 5 x meters) and up from the ground (10 x meters)."""
    boots = np.round(mesh["col"][:, 0] * 15) == BOOTS
    for side in (1, -1):
        one = np.nonzero(boots & (mesh["pos"][:, 0] * side > 0))[0]
        p = mesh["pos"][one]
        line = np.polyfit(p[:, 2], p[:, 0], 1)
        mesh["uv"][one] = np.stack([.5 + 5 * side * (p[:, 0] - np.polyval(line, p[:, 2])), 10 * p[:, 1]], 1)


def loose_hems(mesh, joint, bones):
    """The ends of the sleeves and of the shorts stand off the limb all around and move with it."""
    skin = Cloth(mesh, PARTS["skin"], bones)
    tree = BVHTree.FromPolygons(skin.pos.tolist(), skin.tri.tolist())
    for name, top, end, high in (("shirt", "Arm", "ForeArm", .10), ("shorts", "UpLeg", "Leg", .13)):
        part = Cloth(mesh, PARTS[name], bones)
        trims = mesh["col"][:, 1].copy()
        for side in ("Left", "Right"):
            a, b = joint[side + top], joint[side + end]
            way = (b - a) / np.linalg.norm(b - a)
            t = (part.pos - a) @ way
            out = part.pos - a - t[:, None] * way
            far = np.linalg.norm(out, axis=1)
            mine = (t > .02) & (far < .16) & (part.pos[:, 0] * a[0] > 0)
            last = np.median(t[mine & part.border])
            for i in np.nonzero(mine & (t > last - high))[0]:
                near = np.clip((t[i] - last + high) / (high * .6), 0, 1)
                if name == "shorts":  # Between the legs the cloth is shared.
                    near *= np.clip((abs(part.pos[i, 0]) - .035) / .035, 0, 1)
                on, u = a + way * t[i], out[i] / far[i]
                hit, _, _, reach = tree.ray_cast(Vector(on + u * .2), Vector(-u), .2)
                if hit is not None:
                    part.pos[i] = on + u * max(far[i], (.2 - reach + LOOSE) * near + far[i] * (1 - near))
                close = np.linalg.norm(skin.pos - part.pos[i], axis=1).argmin()
                part.weights[i] = near * skin.weights[close] + (1 - near) * part.weights[i]
        part.store()
        mesh["col"][:, 1] = trims


def tuck(mesh, joint, bones):
    """Skin under the sleeves and the shorts goes in a little: it does not come through when he bends."""
    skin, shirt, shorts = (Cloth(mesh, PARTS[k], bones) for k in ("skin", "shirt", "shorts"))
    p, shoulder, hip = skin.pos, joint["LeftArm"][0], joint["Hips"][1]
    cuff = np.abs(shirt.pos[shirt.border & (np.abs(shirt.pos[:, 0]) > shoulder + .05), 0]).min()
    hem = np.median(shorts.pos[shorts.border & (shorts.pos[:, 1] < hip - .1), 1])
    arm = np.clip((cuff - np.abs(p[:, 0])) / .03, 0, 1) * (np.abs(p[:, 0]) > shoulder - .02) * (p[:, 1] > hip + .2)
    leg = np.clip((p[:, 1] - hem + .01) / .02, 0, 1) * (p[:, 1] < hip) * (np.abs(p[:, 0]) < shoulder)
    keep = mesh["nrm"].copy()
    skin.pos = p - (np.maximum(arm * TUCK[0], leg * TUCK[1]))[:, None] * skin.normals()
    skin.store()
    mesh["nrm"][:] = keep
    # Higher on the thigh nobody sees it.
    gone = np.zeros(len(mesh["pos"]), bool)
    gone[skin.corners] = ((p[:, 1] > hem + .035) & (p[:, 1] < hip) & (np.abs(p[:, 0]) < shoulder))[skin.at[skin.corners]]
    mesh["idx"] = mesh["idx"][~gone[mesh["idx"]].all(1)]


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
    # Their top is level: the uneven edge of the cut goes.
    for side in (1, -1):
        rim = np.nonzero(socks.border & (socks.pos[:, 0] * side > 0) & (socks.pos[:, 1] > joint["LeftLeg"][1] - .2))[0]
        level = socks.pos[rim, 1].mean()
        for i in np.nonzero((socks.pos[:, 0] * side > 0) & (socks.pos[:, 1] > level - .05))[0]:
            near = rim[np.linalg.norm(socks.pos[rim][:, [0, 2]] - socks.pos[i, [0, 2]], axis=1).argmin()]
            if i != near:
                socks.pos[i, 1] += (level - socks.pos[near, 1]) * np.clip((socks.pos[i, 1] - level + .05) / .05, 0, 1)
        socks.pos[rim, 1] = level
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


def head_of(mesh):
    """The corners of the head and neck: their own island in the uv layout. COLOR.g tells the shader."""
    region = np.round(mesh["col"][:, 0] * 15).astype(int)
    group = np.arange(len(region))
    tri = mesh["idx"][(region[mesh["idx"]] == SKIN).all(1)]
    while True:
        low = group[tri].min(1)
        new = group.copy()
        for k in range(3):
            np.minimum.at(new, tri[:, k], low)
        if (new == group).all():
            break
        group = new
    top = np.argmax(np.where(region == SKIN, mesh["pos"][:, 1], -9))
    head = (group == group[top]) & (region == SKIN)
    mesh["col"][region == SKIN, 1] = head[region == SKIN]
    return head


def open_eyes(mesh):
    """The upper lids a little higher: he looks awake."""
    region = np.round(mesh["col"][:, 0] * 15).astype(int)
    eyes, skin = mesh["pos"][region == EYES], np.nonzero(region == SKIN)[0]
    for side in (1, -1):
        eye = eyes[eyes[:, 0] * side > 0].mean(0)
        away = mesh["pos"][skin] - eye
        near = np.exp(-(away[:, 0] / .013) ** 2 - ((away[:, 1] - .005) / .0045) ** 2) * (away[:, 2] > 0) * (away[:, 1] > .001)
        mesh["pos"][skin, 1] += LID_UP * near


def curls(target, size=256):
    """hair.png, a tile of short curly hair: slope along x and y, height (as cloth.png)."""
    rng = np.random.default_rng(11)
    soft = lambda s: (lambda a: a / a.std())(gaussian_filter(rng.standard_normal((size, size)), s, mode="wrap"))
    bend = 9 * soft(9)
    high = np.sin(soft((2.2, 1.4)) * 2.2 + bend) + .8 * soft(1.6) + .5 * soft(4)
    high = (high - high.min()) / np.ptp(high)
    slope = lambda axis: np.clip(.5 + (np.roll(high, -1, axis) - np.roll(high, 1, axis)) * 1.3, 0, 1)
    Image.fromarray((np.stack([slope(1), slope(0), high], -1) * 255).astype("u1")).save(os.path.join(target, "hair.png"))


def main(source, photos, target):
    read = [read_glb(os.path.join(source, "body_%d.glb" % number)) for number in range(4)]
    bodies = [meshes["body"] for _, meshes in read]
    skin_photos.paint(bodies, [head_of(b) for b in bodies], photos, target)
    for number, (bones, meshes) in enumerate(read):
        name = "body_%d.glb" % number
        joint = {b[0]: b[4][:3, 3] for b in bones}
        body = meshes["body"]
        open_eyes(body)
        strengthen(body, joint, len(bones))
        shoes(body)
        tailor(body, joint, len(bones))
        loose_hems(body, joint, len(bones))
        tidy_skin(body, joint, len(bones))
        tuck(body, joint, len(bones))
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
    main(*sys.argv[1:4])

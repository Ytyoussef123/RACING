"""Compares a man of the game with the model file he was made from, part by part (user request, 2026-12-27: exactly the same body).
  python3 -B tools/players/body_parts.py <original.glb> <man_N.glb> <N> [out.json]
Both stand in the pose of the original (the bind pose of the game's skin). A part is a cut across the body at the same
place between the same two joints: width and depth (cm), and how far the outlines are from each other (mm: mean, worst)."""
import json
import os
import re
import sys

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from flesh import Glb, short  # noqa: E402

## part: (from joint, to joint, share, how far from the line a point may be, cut level with the ground)
PARTS = {
    "tete": ("Head", "HeadTop_End", .5, .16, True), "cou": ("Neck", "Head", .45, .12, True),
    "epaules": ("Hips", "Neck", .90, .3, True), "epaules (haut)": ("Hips", "Neck", .96, .3, True), "poitrine": ("Hips", "Neck", .72, .3, True), "abdos": ("Hips", "Neck", .45, .3, True), "ventre": ("Hips", "Neck", .22, .3, True),
    "fesses": ("Hips", "Neck", -.10, .3, True),
    "biceps / triceps G": ("LeftArm", "LeftForeArm", .5, .13, False), "biceps / triceps D": ("RightArm", "RightForeArm", .5, .13, False),
    "coude G": ("LeftArm", "LeftForeArm", .97, .1, False), "avant-bras G": ("LeftForeArm", "LeftHand", .35, .1, False), "avant-bras D": ("RightForeArm", "RightHand", .35, .1, False), "poignet G": ("LeftForeArm", "LeftHand", .95, .08, False),
    "cuisse G": ("LeftUpLeg", "LeftLeg", .45, .16, True), "cuisse D": ("RightUpLeg", "RightLeg", .45, .16, True), "genou G": ("LeftUpLeg", "LeftLeg", 1.0, .13, True), "genou D": ("RightUpLeg", "RightLeg", 1.0, .13, True),
    "mollet G": ("LeftLeg", "LeftFoot", .3, .12, True), "mollet D": ("RightLeg", "RightFoot", .3, .12, True), "cheville G": ("LeftLeg", "LeftFoot", .9, .1, True), "pied G": ("LeftFoot", "LeftToeBase", .6, .22, True), "pied D": ("RightFoot", "RightToeBase", .6, .22, True)}

WINDOW = {"Arm": .085, "ForeArm": .085}
TRUNK = {"poitrine": .17, "abdos": .165, "ventre": .22}


def men():
    """MEN of photo_player.py, without Blender."""
    source = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "photo_player.py")).read()
    start = source.index("def mirrored")
    space = {"np": np, "xyz": lambda *a: np.array(a, float)}
    exec(source[start:source.index("\ndef say")], space)
    return space["MEN"]


def original(path, lift):
    g = Glb(path)
    part = g.doc["meshes"][0]["primitives"][0]
    return g.read(part["attributes"]["POSITION"]).astype(float) + [0, lift, 0], g.read(part["indices"]).reshape(-1, 3).astype(int)


def game(path):
    g = Glb(path)
    part = [m for m in g.doc["meshes"] if m["name"] == "body"][0]["primitives"][0]
    skin = g.doc["skins"][0]
    bind = np.linalg.inv(g.read(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float))
    return g.read(part["attributes"]["POSITION"]).astype(float), g.read(part["indices"]).reshape(-1, 3).astype(int), {short(g.doc["nodes"][n]["name"]): bind[i][:3, 3] for i, n in enumerate(skin["joints"])}


def cut(pos, tri, joints, part):
    """The points of the outline there, seen along the cut: (n, 2) in meters from the joint line; x: to his left, y: ahead."""
    a, b, share, far, level = PARTS[part]
    p, q = joints[a], joints[b]
    at = p + (q - p) * share
    n = np.array([0, 1., 0]) if level else (q - p) / np.linalg.norm(q - p)
    side = np.cross(n, [0, 0, 1.])
    side = side / np.linalg.norm(side) * (1 if side[0] >= 0 else -1)
    ahead = np.cross(side, n)
    ahead *= 1 if ahead[2] > 0 else -1
    d = (pos - at) @ n
    s = d[tri] > 0
    t = tri[(s.any(1)) & (~s.all(1))]
    ends, keys = [], []
    for i, j in ((0, 1), (1, 2), (2, 0)):
        u, v = np.minimum(t[:, i], t[:, j]), np.maximum(t[:, i], t[:, j])
        k = d[u] / np.where(d[u] - d[v] == 0, 1, d[u] - d[v])
        ends.append(np.where((d[u] > 0) != (d[v] > 0), 1, 0)[:, None] * np.concatenate([np.ones((len(t), 1)), pos[u] + (pos[v] - pos[u]) * k[:, None]], 1))
    ends = np.stack(ends, 1)
    here = ends[:, :, 0] > 0
    ok = here.sum(1) == 2
    seg = ends[ok][here[ok]].reshape(-1, 2, 4)[:, :, 1:]
    if not len(seg):
        return None
    points = seg.reshape(-1, 3)
    _, name = np.unique(np.round(points / 4e-4).astype(int), axis=0, return_inverse=True)
    name = name.ravel()
    m = name.max() + 1
    piece = connected_components(coo_matrix((np.ones(len(seg)), (name[::2], name[1::2])), shape=(m, m)), directed=False)[1][name]
    flat = np.stack([(points - at) @ side, (points - at) @ ahead], 1)
    # The piece around the joint line: the biggest of those whose middle is near.
    best = None
    for k in np.unique(piece):
        mine = flat[piece == k]
        # An arm is cut free from the shirt it touches: of the two, the one around the joint line, not the shirt.
        size = -np.linalg.norm(mine.mean(0)) if a.endswith(("Arm", "ForeArm")) else np.prod(np.ptp(mine, axis=0))
        inside = (mine.min(0) < .035).all() and (mine.max(0) > -.035).all()
        if inside and np.linalg.norm(mine, axis=1).min() < far and (best is None or size > best[0]):
            best = size, mine
    if best is None:
        return None
    # Points at even steps along the outline.
    # Where the arm touches the shirt the two are one piece in the original: only what is this part is kept.
    out = best[1]
    if a.endswith(("Arm", "ForeArm")):
        return out[np.linalg.norm(out, axis=1) < WINDOW[a.replace("Left", "").replace("Right", "")]]
    if a.endswith("UpLeg"):
        middle = -at[0] * side[0]
        return out[(out[:, 0] > middle + .006) if at[0] > 0 else (out[:, 0] < middle - .006)]
    if part in TRUNK:
        return out[abs(out[:, 0]) < TRUNK[part]]
    return out


def compare(first, second, number):
    man = men()[number]
    own = {k: np.array(v) for k, v in man["joints"].items()}
    op, ot = original(first, man["lift"])
    gp, gt, theirs = game(second)
    rows = {}
    for part in PARTS:
        a, b = cut(op, ot, own, part), cut(gp, gt, theirs, part)
        if a is None or b is None:
            rows[part] = None
            continue
        wa, wb = np.ptp(a, axis=0) * 100, np.ptp(b, axis=0) * 100
        away = np.concatenate([cKDTree(a).query(b)[0], cKDTree(b).query(a)[0]]) * 1000
        rows[part] = [round(float(x), 1) for x in (wa[0], wb[0], wa[1], wb[1], away.mean(), np.percentile(away, 98))]
    move = {k: np.round((theirs[k] - own[k]) * 100, 1).tolist() for k in own if k in theirs}
    return rows, move


def main():
    rows, move = compare(sys.argv[1], sys.argv[2], int(sys.argv[3]))
    print("%-20s %8s %8s %6s | %8s %8s %6s | %6s %6s" % ("part", "width", "game", "", "depth", "game", "", "mm", "worst"))
    for part, r in rows.items():
        print("%-20s" % part, "-" if r is None else "%8.1f %8.1f %+6.1f | %8.1f %8.1f %+6.1f | %6.1f %6.1f" % (r[0], r[1], r[1] - r[0], r[2], r[3], r[3] - r[2], r[4], r[5]))
    print("joints moved (cm):", {k: v for k, v in move.items() if max(map(abs, v)) > .2})
    if len(sys.argv) > 4:
        json.dump(dict(parts=rows, joints=move), open(sys.argv[4], "w"))


if __name__ == "__main__":
    main()

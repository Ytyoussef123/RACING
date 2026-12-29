"""How deep the men who hold each other go into each other (tests/close_film.gd, dump=<file.json>).

    python3 tools/motion_lab/inside.py <dump.json> [every=10] [from=0] [to=100000] [least=0.02]   (from street-football/)

Each body is put in its pose with its own skin. A point of one body is inside the other when it is behind the skin nearest to
it. Printed: picture, who in whom, which part in which part, how deep (cm; 9 points out of 10 are less deep) and how many points."""
import json
import os
import sys

import numpy as np
from scipy.spatial import cKDTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../players"))
from flesh import Glb, short  # noqa: E402

PARTS = {"head": ("Head", "HeadTop_End", "Neck"), "chest": ("Spine1", "Spine2", "Spine"), "hips": ("Hips",)}


def part_of(bone):
    for name, bones in PARTS.items():
        if bone in bones or name in ("head",) and bone.startswith("Neck"):
            return name
    side = "left " if bone.startswith("Left") else "right "
    rest = bone.replace("Left", "").replace("Right", "")
    if rest.startswith("Hand"):
        return side + "hand"
    if rest.startswith("ForeArm") or rest.startswith("Elbow") or rest.startswith("Wrist"):
        return side + "forearm"
    if rest.startswith("Arm"):
        return side + "arm"
    if rest.startswith("Shoulder"):
        return side + "shoulder"
    return side + "leg" if side.strip() in bone.lower() else "chest"


class Skin:
    def __init__(self, path, most=9000):
        g = Glb(path)
        d = g.doc
        skin = d["skins"][0]
        self.names = [short(d["nodes"][i]["name"]) for i in skin["joints"]]
        inv = g.read(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float)
        self.bind = np.linalg.inv(inv)
        v, n, j, w = [], [], [], []
        for mesh in d["meshes"]:
            for part in mesh["primitives"]:
                a = part["attributes"]
                v.append(g.read(a["POSITION"]).astype(float))
                n.append(g.read(a["NORMAL"]).astype(float))
                j.append(g.read(a["JOINTS_0"]).astype(int))
                x = g.read(a["WEIGHTS_0"]).astype(float)
                w.append(x / x.sum(1, keepdims=True))
        v, n, j, w = (np.concatenate(x) for x in (v, n, j, w))
        keep = np.unique(np.linspace(0, len(v) - 1, most * 3).astype(int))
        self.v, self.n, self.j, self.w = v[keep], n[keep], j[keep], w[keep]
        self.part = np.array([part_of(self.names[b]) for b in self.j[np.arange(len(keep)), self.w.argmax(1)]])
        one = np.concatenate([self.v, np.ones((len(self.v), 1))], 1)
        self.local = np.einsum("vkij,vj->vki", inv[self.j], one)[:, :, :3]
        self.way = np.einsum("vkij,vj->vki", inv[self.j][:, :, :3, :3], self.n)

    def pose(self, bones, row):
        row = np.array(row).reshape(-1, 7)
        order = [bones.index(n) for n in self.names]
        at, q = row[order, :3], row[order, 3:]
        x, y, z, w = q.T
        r = np.stack([1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w), 2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w),
                      2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)], 1).reshape(-1, 3, 3)
        i, k = self.names.index("LeftLeg"), self.names.index("LeftFoot")
        size = np.linalg.norm(at[i] - at[k]) / np.linalg.norm(self.bind[i][:3, 3] - self.bind[k][:3, 3])
        own = np.linalg.norm(self.bind[:, :3, 0], axis=1)
        p = at[self.j] + np.einsum("vkij,vkj->vki", r[self.j], self.local * (own * size)[self.j][:, :, None])
        n = np.einsum("vkij,vkj->vki", r[self.j], self.way)
        n = (n * self.w[:, :, None]).sum(1)
        return (p * self.w[:, :, None]).sum(1), n / np.maximum(1e-9, np.linalg.norm(n, axis=1, keepdims=True))


def main():
    given = dict(a.split("=") for a in sys.argv[2:])
    d = json.load(open(sys.argv[1], encoding="utf-8"))
    every, first, last, least = int(given.get("every", 10)), int(given.get("from", 0)), int(given.get("to", 100000)), float(given.get("least", .02))
    root = os.path.join(HERE, "../..")
    skins = {}
    cast = []
    for name, _, scene in d["cast"]:
        if scene not in skins:
            skins[scene] = Skin(os.path.join(root, scene.replace("res://", "")))
        cast.append((name.split("_")[0], skins[scene]))
    worst = {}
    for f in range(first, min(last, len(d["frames"])), every):
        posed = [s.pose(d["bones"][i], d["frames"][f][i]) for i, (_, s) in enumerate(cast)]
        trees = [cKDTree(p) for p, _ in posed]
        for a in range(len(cast)):
            for b in range(len(cast)):
                if a == b or np.linalg.norm(posed[a][0].mean(0) - posed[b][0].mean(0)) > 1.4:
                    continue
                far, near = trees[b].query(posed[a][0], distance_upper_bound=.14)
                hit = np.isfinite(far)
                idx = np.where(hit)[0]
                if not len(idx):
                    continue
                deep = -((posed[a][0][idx] - posed[b][0][near[idx]]) * posed[b][1][near[idx]]).sum(1)
                # Beside the skin is not behind it.
                inside = (deep > least) & (deep > far[idx] * .8)
                pa, pb = cast[a][1].part[idx], cast[b][1].part[near[idx]]
                for x in np.unique(pa[inside]):
                    for y in np.unique(pb[inside & (pa == x)]):
                        some = deep[inside & (pa == x) & (pb == y)]
                        if len(some) < 6:
                            continue
                        much = np.percentile(some, 90) * 100
                        key = (cast[a][0], x, cast[b][0], y)
                        if key not in worst or worst[key][0] < much:
                            worst[key] = (much, f, len(some))
    for key, (much, f, count) in sorted(worst.items(), key=lambda k: -k[1][0]):
        print("%5.1f cm  %4d points  picture %4d  %s's %s in %s's %s" % (much, count, f, *key))


if __name__ == "__main__":
    main()

"""Finds where a body loses its shape in the movements: python3 tools/motion_lab/shape.py <body.glb> <out.json> <dump.json> ...
Dumps: tests/move_film (dump=, body=), tests/kick_film and volley_film (dump=, bones=all, man=), all from that body.
The skin is posed as the graphics card does it, for every second picture, and compared with the skin at rest:
  volume   how much of its cross-section a slice of the trunk or of a limb keeps (1: as at rest);
  stretch  share of the skin of a region pulled to more than 1.6 times, or crushed under 0.45 of its size;
  spike    how much longer than at rest its longest edge gets (cm): a point held by the wrong bone;
  crease   share of the edges of a region folded by more than 75 degrees more than at rest.
Prints the worst of each region, and writes every case (region -> measure, value, picture)."""
import json
import os
import sys

for _v in ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS"):
    os.environ.setdefault(_v, "1")

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "players"))
from flesh import Glb, short  # noqa: E402
from joints import records  # noqa: E402

STEP = 2
TRUNK = {"belly": ("Hips", "Spine1", .45), "waist": ("Hips", "Spine2", .75), "chest": ("Spine1", "Neck", .5), "upper chest": ("Spine1", "Neck", .78)}
LIMBS = {"neck": ("Neck", "Head", .45)}
for _s in ("Left", "Right"):
    LIMBS.update({_s + " shoulder": (_s + "Arm", _s + "ForeArm", .1), _s + " upper arm": (_s + "Arm", _s + "ForeArm", .55), _s + " elbow": (_s + "Arm", _s + "ForeArm", .97),
                  _s + " forearm": (_s + "ForeArm", _s + "Hand", .5), _s + " wrist": (_s + "ForeArm", _s + "Hand", .97),
                  _s + " hip": (_s + "UpLeg", _s + "Leg", .12), _s + " thigh": (_s + "UpLeg", _s + "Leg", .5), _s + " knee": (_s + "UpLeg", _s + "Leg", .97),
                  _s + " shin": (_s + "Leg", _s + "Foot", .5), _s + " ankle": (_s + "Leg", _s + "Foot", .95)})


def matrices(q):
    x, y, z, w = np.moveaxis(q, -1, 0)
    return np.stack([np.stack([1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], -1), np.stack([2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], -1),
                     np.stack([2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)], -1)], -2)


class Body:
    def __init__(self, path):
        g = Glb(path)
        d = g.doc
        part = [m for m in d["meshes"] if m["name"] == "body"][0]["primitives"][0]
        a = part["attributes"]
        self.v = g.read(a["POSITION"]).astype(float)
        self.tri = g.read(part["indices"]).reshape(-1, 3).astype(int)
        skin = d["skins"][0]
        self.names = [short(d["nodes"][i]["name"]) for i in skin["joints"]]
        self.ib = g.read(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float)
        self.bind = np.linalg.inv(self.ib)
        self.j = g.read(a["JOINTS_0"]).astype(int)
        w = g.read(a["WEIGHTS_0"]).astype(float)
        self.w = w / w.sum(1, keepdims=True)
        self.at = {n: self.bind[i][:3, 3] for i, n in enumerate(self.names)}
        self._weld()
        self._regions()
        self._rest()

    def _weld(self):
        """The same point of the skin is written several times (seams of the picture)."""
        _, first, self.same = np.unique(np.round(self.v / 2e-4).astype(int), axis=0, return_index=True, return_inverse=True)
        self.same = self.same.ravel()
        self.one = first

    def _regions(self):
        main = np.array(self.names)[self.j[np.arange(len(self.v)), self.w.argmax(1)]]
        out = np.array([n.replace("Half", "") for n in main], dtype=object)
        name = {"Hips": "belly", "Spine": "belly", "Spine1": "waist", "Spine2": "chest", "Neck": "neck", "Head": "head", "HeadTop_End": "head"}
        for s in ("Left", "Right"):
            name.update({s + "Shoulder": s + " shoulder", s + "Arm": s + " upper arm", s + "ForeArm": s + " forearm", s + "Hand": s + " hand", s + "UpLeg": s + " thigh", s + "Leg": s + " shin", s + "Foot": s + " foot", s + "ToeBase": s + " foot"})
        out = np.array([name.get(n, n) for n in out], dtype=object)
        for s in ("Left", "Right"):
            for joint, r, label in (("Arm", .11, "shoulder"), ("ForeArm", .07, "elbow"), ("Hand", .05, "wrist"), ("UpLeg", .13, "hip"), ("Leg", .09, "knee"), ("Foot", .07, "ankle")):
                near = np.linalg.norm(self.v - self.at[s + joint], axis=1) < r
                mine = np.array([s in n or n in ("Hips", "Spine", "Spine1", "Spine2", "Neck") for n in main])
                out[near & mine] = s + " " + label
        self.region = out
        self.labels = sorted(set(out))
        self.tri_region = out[self.tri[:, 0]]

    def _rest(self):
        a, b, c = (self.v[self.tri[:, k]] for k in range(3))
        self.area = np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2
        x = (b - a) / np.maximum(1e-9, np.linalg.norm(b - a, axis=1))[:, None]
        n = np.cross(b - a, c - a)
        y = np.cross(n / np.maximum(1e-12, np.linalg.norm(n, axis=1))[:, None], x)
        m = np.stack([np.stack([((b - a) * x).sum(1), ((c - a) * x).sum(1)], -1), np.stack([((b - a) * y).sum(1), ((c - a) * y).sum(1)], -1)], -2)
        self.good = self.area > 2e-6
        self.inv = np.zeros_like(m)
        self.inv[self.good] = np.linalg.inv(m[self.good])
        t = self.same[self.tri]
        edges = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
        who = np.tile(np.arange(len(t)), 3)
        key = np.sort(edges, 1) @ np.array([1 << 20, 1])
        order = np.argsort(key, kind="stable")
        pair = np.nonzero(key[order][1:] == key[order][:-1])[0]
        self.pairs = np.stack([who[order][pair], who[order][pair + 1]], 1)
        self.pairs = self.pairs[self.good[self.pairs].all(1)]
        e = edges[order][pair][self.good[np.stack([who[order][pair], who[order][pair + 1]], 1)].all(1)]
        self.long = np.linalg.norm(self.v[self.one[e[:, 0]]] - self.v[self.one[e[:, 1]]], axis=1)
        self.fold = self._folds(self.v[None])[0]
        self.slices = {}
        for label, (up, low, share) in list(TRUNK.items()) + list(LIMBS.items()):
            p, q = self.at[up], self.at[low]
            way = (q - p) / np.linalg.norm(q - p)
            along = (self.v - p) @ way - share * np.linalg.norm(q - p)
            far = np.linalg.norm(np.cross(self.v - p, way), axis=1)
            limb = label not in TRUNK
            side = label.split()[0]
            mine = np.array([(side in n if side in ("Left", "Right") else "Arm" not in n and "Hand" not in n) for n in np.array(self.names)[self.j[np.arange(len(self.v)), self.w.argmax(1)]]])
            r = {"thigh": .16, "hip": .16, "knee": .12, "shin": .11, "ankle": .08, "shoulder": .11, "neck": .1}.get(label.split()[-1], .1) if limb else .3
            pick = np.unique(self.same[(abs(along) < .018) & (far < r) & mine])
            if len(pick) > 8:
                self.slices[label] = self.one[pick]
        self.full = {k: self._section(self.v[None], s)[0] for k, s in self.slices.items()}

    @staticmethod
    def _section(v, pick):
        p = v[:, pick] - v[:, pick].mean(1, keepdims=True)
        s = np.linalg.svd(p, compute_uv=False)
        return s[:, 0] * s[:, 1]

    def _folds(self, v):
        a, b, c = (v[:, self.tri[:, k]] for k in range(3))
        n = np.cross(b - a, c - a)
        n /= np.maximum(1e-12, np.linalg.norm(n, axis=2))[..., None]
        return np.degrees(np.arccos(np.clip((n[:, self.pairs[:, 0]] * n[:, self.pairs[:, 1]]).sum(2), -1, 1)))

    def pose(self, record):
        f = np.array(record["frames"], float).reshape(len(record["frames"]), -1, 7)[::STEP]
        b = {n: k for k, n in enumerate(record["bones"])}
        order = [b[n] for n in self.names if n in b]
        if len(order) < len(self.names):
            raise SystemExit("the dump lacks bones: %s" % [n for n in self.names if n not in b])
        p, r = f[:, order, :3], matrices(f[:, order, 3:])
        n = {x: i for i, x in enumerate(self.names)}
        size = np.median(np.linalg.norm(p[:, n["LeftLeg"]] - p[:, n["LeftUpLeg"]], axis=1)) / np.linalg.norm(self.at["LeftLeg"] - self.at["LeftUpLeg"])
        # Turn and place of the skin that goes with each bone; the bind may hold a scale of its own.
        ib = self.ib[:, :3, :3] / np.cbrt(np.abs(np.linalg.det(self.ib[:, :3, :3])))[:, None, None]
        turn = np.einsum("fbij,bjk->fbik", r, ib)
        shift = p - np.einsum("fbij,bj->fbi", turn, self.bind[:, :3, 3] * size)
        out = np.zeros((len(f), len(self.v), 3), np.float32)
        v = self.v * size
        for k in range(4):
            w = self.w[:, k]
            use = w > 0
            j = self.j[use, k]
            out[:, use] += (w[use, None] * (np.einsum("fvij,vj->fvi", turn[:, j], v[use]) + shift[:, j])).astype(np.float32)
        return out / size

    def measure(self, record):
        v = self.pose(record).astype(float)
        out = {}
        for k, s in self.slices.items():
            keep = self._section(v, s) / self.full[k]
            i = int(keep.argmin())
            out.setdefault(k, {})["volume"] = [round(float(keep[i]), 3), i * STEP]
            i = int(keep.argmax())
            out[k]["swell"] = [round(float(keep[i]), 3), i * STEP]
        a, b, c = (v[:, self.tri[:, k]] for k in range(3))
        x = np.stack([b - a, c - a], -1) @ self.inv
        g = np.swapaxes(x, -1, -2) @ x
        half, det = (g[..., 0, 0] + g[..., 1, 1]) / 2, g[..., 0, 0] * g[..., 1, 1] - g[..., 0, 1] ** 2
        root = np.sqrt(np.maximum(0, half ** 2 - det))
        big, small = np.sqrt(half + root), np.sqrt(np.maximum(0, half - root))
        bad = ((big > 1.6) | (small < .45)) & self.good
        # A point held by the wrong bone draws a spike: an edge of the skin much longer than at rest (cm more).
        three = (b - a, c - a, c - b)
        rest = [np.linalg.norm(self.v[self.tri[:, k]] - self.v[self.tri[:, m]], axis=1) for m, k in ((0, 1), (0, 2), (1, 2))]
        longer = np.max([np.linalg.norm(e, axis=2) - r for e, r in zip(three, rest)], axis=0) * 100
        fold = self._folds(v) - self.fold
        creased = fold > 75
        edge_region = self.tri_region[self.pairs[:, 0]]
        for label in self.labels:
            here = (self.tri_region == label) & self.good
            if here.any():
                s = (bad[:, here] * self.area[here]).sum(1) / self.area[here].sum()
                i = int(s.argmax())
                out.setdefault(label, {})["stretch"] = [round(float(s[i]), 3), i * STEP]
            here = self.tri_region == label
            if here.any():
                s = longer[:, here].max(1)
                i = int(s.argmax())
                out.setdefault(label, {})["spike"] = [round(float(s[i]), 1), i * STEP]
            here = edge_region == label
            if here.any():
                s = (creased[:, here] * self.long[here]).sum(1) / self.long[here].sum()
                i = int(s.argmax())
                out.setdefault(label, {})["crease"] = [round(float(s[i]), 4), i * STEP]
        return out


def main():
    body = Body(sys.argv[1])
    found = {}
    for path in sys.argv[3:]:
        for case, record in records(json.load(open(path))).items():
            found[case] = body.measure(record)
    json.dump(found, open(sys.argv[2], "w"))
    for what, worst in (("volume", min), ("stretch", max), ("crease", max), ("spike", max)):
        print("==", os.path.basename(sys.argv[1]), what)
        rows = {}
        for case, regions in found.items():
            for label, m in regions.items():
                if what in m:
                    rows.setdefault(label, []).append((m[what][0], case, m[what][1]))
        for label, r in sorted(rows.items(), key=lambda x: worst(x[1])[0], reverse=worst is max)[:14]:
            r.sort(reverse=worst is max)
            print("%-18s" % label, "  ".join("%.2f %s@%d" % x for x in r[:4]))


if __name__ == "__main__":
    main()

"""Joints that bend like flesh: refits the skin weights of a body so that hips, knees and
elbows bend along a curve instead of turning like two parts screwed together (user remark, 2026-12-27).

How: the body is filled with a lattice of flesh (nodes every STEP meters). In poses taken from the game, the nodes near
the bones follow them, all the others settle as flesh does (as rigid as possible). That gives the shape the skin should
have in each pose. Each joint of PARTS gets a helper bone ("LeftUpLegHalf"...): two bones alone can only give a corner.
Then every point of the skin gets the four bone shares that come closest to that shape.
In the game scripts/gameplay/joint_helpers.gd moves the helper bones, with the numbers of data/config/flesh.json.

Three steps (from street-football/, needs scipy; about a minute per body for the first, seconds for the others):
  python3 -B tools/players/flesh.py settle <body.glb> <poses.json> <work.npz>
      poses: tests/move_film.tscn -- dump=... body=<that body> case=<every situation>
  python3 -B tools/players/flesh.py measure data/config/flesh.json <body.glb>=<work.npz> ...
      how the helper bones move: the same for every body, so only when the way of doing it changes
  python3 -B tools/players/flesh.py fit <body.glb> <work.npz> data/config/flesh.json <out.glb>
Always start from a body without helper bones (git: the commit before): the tool stops when it finds one."""
import json
import os
import re
import struct
import sys
from multiprocessing import Pool

for _v in ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS"):
    os.environ.setdefault(_v, "1")

import numpy as np
from scipy.sparse import coo_matrix, csr_matrix, diags
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation

STEP = .026
POSES = 90
## Joints with a helper bone (not the shoulder: the flesh between neck and shoulder sank and he seemed to wear pads): how far around it the skin is looked at (m), the bones that hold it, with the trunk or not.
PARTS = {"UpLeg": (.25, ["Hips", "Spine", "*UpLeg"], True), "Leg": (.16, ["*UpLeg", "*Leg"], False), "ForeArm": (.13, ["*Arm", "*ForeArm"], False)}
HELPERS = {side + part + "Half": side + part for side in ("Left", "Right") for part in PARTS}
MIRROR_TURN, MIRROR_PLACE = np.array([1., -1, -1]), np.array([-1., 1, 1])
LEAST = 3e-6


def short(name):
    return name.split(":")[-1].replace("mixamorig", "").lstrip("_")


class Glb:
    def __init__(self, path):
        raw = open(path, "rb").read()
        size = struct.unpack("<I", raw[12:16])[0]
        self.doc = json.loads(raw[20:20 + size])
        self.bin = raw[28 + size:]

    def read(self, index):
        a = self.doc["accessors"][index]
        v = self.doc["bufferViews"][a["bufferView"]]
        wide = {"MAT4": 16, "VEC4": 4, "VEC3": 3, "VEC2": 2, "SCALAR": 1}[a["type"]]
        kind = np.dtype({5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]])
        start = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(self.bin[start:start + a["count"] * wide * kind.itemsize], kind).reshape(-1, wide)


class Body:
    """The skin of a body and its bones, in the pose it is bound in."""

    def __init__(self, path):
        g = self.glb = Glb(path)
        doc = g.doc
        skin = doc["skins"][0]
        self.names = [short(doc["nodes"][j]["name"]) for j in skin["joints"]]
        self.at = {n: k for k, n in enumerate(self.names)}
        bind = np.linalg.inv(g.read(skin["inverseBindMatrices"]).astype(float).reshape(-1, 4, 4).transpose(0, 2, 1))
        self.place = bind[:, :3, 3]
        self.turn = Rotation.from_matrix(bind[:, :3, :3])
        up = {c: i for i, n in enumerate(doc["nodes"]) for c in n.get("children", [])}
        where = {j: k for k, j in enumerate(skin["joints"])}
        self.parent = [where.get(up.get(j), -1) for j in skin["joints"]]
        part = doc["meshes"][0]["primitives"][0]
        at = part["attributes"]
        self.all_pos = g.read(at["POSITION"]).astype(float)
        self.faces = g.read(part["indices"]).reshape(-1, 3).astype(int)
        joints, share = g.read(at["JOINTS_0"]).astype(int), g.read(at["WEIGHTS_0"]).astype(float)
        self.region = np.round(g.read(at["COLOR_0"])[:, 0] / 255 * 15).astype(int)
        full = np.zeros((len(self.all_pos), len(self.names)))
        for k in range(4):
            np.add.at(full, (np.arange(len(full)), joints[:, k]), share[:, k])
        full /= full.sum(1, keepdims=True)
        # Points of the skin that share a place (seams of the pictures) are one.
        _, first, self.same = np.unique(np.round(self.all_pos, 5), axis=0, return_index=True, return_inverse=True)
        self.same = self.same.ravel()
        self.pos, self.old = self.all_pos[first], full[first]
        self.reg = self.region[first]
        out = np.zeros_like(self.pos)
        np.add.at(out, self.same, g.read(at["NORMAL"]).astype(float))
        self.out = out / np.maximum(1e-9, np.linalg.norm(out, axis=1, keepdims=True))
        edges = np.vstack([self.same[self.faces[:, [0, 1]]], self.same[self.faces[:, [1, 2]]], self.same[self.faces[:, [2, 0]]]])
        edges = np.unique(np.sort(edges, 1), axis=0)
        self.edges = edges[edges[:, 0] != edges[:, 1]]

    def bone(self, name):
        return self.place[self.at[name]]


def inside(body, points):
    """Which points are in the body: behind the skin nearest to them."""
    d, k = cKDTree(body.pos).query(points, 5)
    behind = np.einsum("nki,nki->nk", points[:, None] - body.pos[k], body.out[k]) < 0
    return (behind * (1 / (d + .002))).sum(1) > .5 * (1 / (d + .002)).sum(1)


def along(points, a, b):
    """Share of the way from a to b, and distance to that segment."""
    way = b - a
    t = np.clip((points - a) @ way / (way @ way), 0, 1)
    return t, np.linalg.norm(points - (a + t[:, None] * way), axis=1)


LIMBS = [("LeftUpLeg", "LeftLeg", 1), ("LeftLeg", "LeftFoot", 1), ("LeftFoot", "LeftToeBase", 1),
         ("RightUpLeg", "RightLeg", 2), ("RightLeg", "RightFoot", 2), ("RightFoot", "RightToeBase", 2),
         ("LeftArm", "LeftForeArm", 3), ("LeftForeArm", "LeftHand", 3), ("LeftHand", "", 3),
         ("RightArm", "RightForeArm", 4), ("RightForeArm", "RightHand", 4), ("RightHand", "", 4)]


def limb_of(body, points, weights=None):
    """0 trunk, 1 left leg, 2 right leg, 3 left arm, 4 right arm. By the skin's own bones when known."""
    group = np.zeros(len(body.names), int)
    for i, n in enumerate(body.names):
        side = 0 if n.startswith("Left") else 1
        if any(p in n for p in ("UpLeg", "Leg", "Foot", "Toe")):
            group[i] = 1 + side
        elif any(p in n for p in ("Arm", "Hand")):
            group[i] = 3 + side
    per = np.stack([body.old[:, group == g].sum(1) for g in range(5)], 1)
    if weights is None:
        near = cKDTree(body.pos).query(points, 6)[1]
        per = per[near].mean(1)
    return per.argmax(1)


class Flesh:
    def __init__(self, body):
        self.body = body
        low, high = body.pos.min(0) - STEP, body.pos.max(0) + STEP
        grid = np.stack(np.meshgrid(*[np.arange(a, b, STEP) for a, b in zip(low, high)], indexing="ij"), -1).reshape(-1, 3)
        near = cKDTree(body.pos).query(grid)[0]
        grid = grid[near < .16]
        close = cKDTree(body.pos).query(grid)[0] < STEP * .55
        grid = grid[close | inside(body, grid)]
        self.at = grid
        self.limb = self._limbs(grid)
        self._hold()
        self._link()

    def _limbs(self, points):
        """Each node belongs to the bone it is nearest to; the skin's own shares say it near the skin."""
        b = self.body
        best, limb = np.full(len(points), 9.), np.zeros(len(points), int)
        for start, end, which in LIMBS:
            a = b.bone(start)
            stop = b.bone(end) if end else a + (a - b.bone(start.replace("Hand", "ForeArm"))) * .7
            d = along(points, a, stop)[1]
            limb = np.where(d < best, which, limb)
            best = np.minimum(best, d)
        for start, end in (("Hips", "Spine2"), ("Spine2", "Neck"), ("Neck", "HeadTop_End")):
            d = along(points, b.bone(start), b.bone(end))[1] - (.06 if start != "Neck" else .03)
            limb = np.where(d < best, 0, limb)
            best = np.minimum(best, d)
        skin = limb_of(b, points)
        d = cKDTree(b.pos).query(points)[0]
        return np.where(d < STEP * 1.5, skin, limb)

    def _hold(self):
        """The nodes that the bones hold: {node: bone, share of the bone's own twist}."""
        b, x = self.body, self.at
        held = np.full(len(x), -1)
        twist = np.ones(len(x))
        s2 = b.at["Spine2"]
        hips = b.bone("Hips")
        mid = (b.bone("LeftUpLeg") + b.bone("RightUpLeg")) / 2
        half = abs(b.bone("LeftUpLeg")[0] - b.bone("RightUpLeg")[0]) / 2
        pelvis = (np.abs(x[:, 0] - mid[0]) < half * .8) & (x[:, 1] > mid[1] - .01) & (x[:, 1] < hips[1] + .05) & (np.abs(x[:, 2] - hips[2]) < .065)
        held[pelvis] = b.at["Hips"]
        for name, end, wide in (("Spine", "Spine1", .075), ("Spine1", "Spine2", .085)):
            t, d = along(x, b.bone(name), b.bone(end))
            held[(d < wide) & (self.limb == 0) & (held < 0) & (t > .1) & (t < .95)] = b.at[name]
        t, d = along(x, b.bone("Spine2"), b.bone("Neck"))
        chest = (d < .095) & (self.limb == 0) & (x[:, 1] < b.bone("Neck")[1] - .03) & (t > .02)
        held[chest] = s2
        for name, end in (("Neck", "Head"), ("Head", "HeadTop_End")):
            t, d = along(x, b.bone(name), b.bone(end))
            held[(d < (.045 if name == "Neck" else .3)) & (x[:, 1] > b.bone(name)[1] + .01) & (self.limb == 0) & (np.abs(x[:, 0]) < .13)] = b.at[name]
        # wide: how thick the bone is; from, to: meters left free at its two ends; firm: under what share of it the skin turns less with it.
        for side in ("Left", "Right"):
            which = 1 if side == "Left" else 2
            for name, end, wide, start, stop, firm in (("UpLeg", "Leg", .042, .035, .05, .45), ("Leg", "Foot", .032, .045, .05, 0), ("Foot", "ToeBase", .06, .03, -.2, 0)):
                self._along(held, twist, side + name, side + end, which, wide, start, stop, firm)
            for name, end, wide, start, stop, firm in (("Shoulder", "Arm", .032, .03, .035, 0), ("Arm", "ForeArm", .028, .03, .035, .6), ("ForeArm", "Hand", .022, .035, .03, 0)):
                self._along(held, twist, side + name, side + end, 0 if name == "Shoulder" else which + 2, wide, start, stop, firm)
            hand = b.bone(side + "Hand")
            way = hand - b.bone(side + "ForeArm")
            way /= np.linalg.norm(way)
            held[(self.limb == which + 2) & ((x - hand) @ way > .02)] = b.at[side + "Hand"]
        self.held, self.firm = held, twist

    def _along(self, held, twist, name, end, limb, wide, start, stop, firm):
        b, x = self.body, self.at
        a, c = b.bone(name), b.bone(end)
        length = np.linalg.norm(c - a)
        t, d = along(x, a, c)
        here = (d < wide) & (self.limb == limb) & (t * length > start) & (t * length < length - stop)
        if name.endswith("Foot"):
            way = (c - a) / length
            here = (self.limb == limb) & ((x - a) @ way > start) & (x[:, 1] < a[1] + .02) | (self.limb == limb) & (x[:, 1] < a[1] - .03)
        held[here] = b.at[name]
        if firm > 0:
            twist[here] = np.clip(.35 + .65 * t[here] / firm, 0, 1)

    def _link(self):
        b, x = self.body, self.at
        pairs = cKDTree(x).query_pairs(STEP * 1.75, output_type="ndarray")
        i, j = pairs.T
        a, c = self.limb[i], self.limb[j]
        same = a == c
        trunk = (a == 0) | (c == 0)
        other = np.maximum(a, c)
        joint = np.stack([b.bone("Hips"), b.bone("LeftUpLeg"), b.bone("RightUpLeg"), b.bone("LeftArm"), b.bone("RightArm")])[other]
        middle = (x[i] + x[j]) / 2
        far = np.linalg.norm(middle - joint, axis=1)
        reach = np.where(other <= 2, .17, .115)
        ok = same | trunk & (far < reach)
        # The two thighs do not hold each other.
        self.links = pairs[ok]
        n = len(x)
        i, j = self.links.T
        w = np.ones(len(i))
        lap = coo_matrix((np.r_[-w, -w], (np.r_[i, j], np.r_[j, i])), (n, n)).tocsr()
        lap = lap - diags(np.asarray(lap.sum(1)).ravel())
        self.pull = np.where(self.held >= 0, 60., 0) + 1e-6
        self.lap = splu((lap + diags(self.pull)).tocsc())
        self.gap = x[i] - x[j]
        row = np.arange(len(i))
        self.plus = csr_matrix((np.ones(len(i)), (i, row)), (n, len(i)))
        self.minus = csr_matrix((np.ones(len(i)), (j, row)), (n, len(i)))
        self.both = self.plus + self.minus
        lone = np.bincount(np.r_[i, j], minlength=n) == 0
        self.lone = lone

    def settle(self, turn, place, rounds=36):
        """Where the flesh is when bone k is turned by turn[k] (from the bound pose) and stands at place[k]."""
        b, x = self.body, self.at
        n = len(x)
        guess = np.zeros_like(x)
        near = cKDTree(b.pos).query(x, 4)[1]
        share = b.old[near].mean(1)
        for k in range(len(b.names)):
            use = share[:, k] > 1e-4
            guess[use] += share[use, k, None] * (turn[k].apply(x[use] - b.place[k]) + place[k])
        fixed = guess.copy()
        for k in np.unique(self.held[self.held >= 0]):
            here = self.held == k
            whole = here & (self.firm >= 1)
            fixed[whole] = turn[k].apply(x[whole] - b.place[k]) + place[k]
            part = here & (self.firm < 1)
            if part.any():
                # Near the top of a limb the flesh turns less around it than its bone.
                up = b.parent[k]
                child = [c for c in range(len(b.names)) if b.parent[c] == k and not b.names[c].endswith("Half")][0]
                axis = b.place[child] - b.place[k]
                own = turn[up].inv() * turn[k]
                swing, around = parts(own, axis / np.linalg.norm(axis))
                turned = turn[up] * swing * Rotation.from_rotvec(np.outer(self.firm[part], around))
                fixed[part] = turned.apply(x[part] - b.place[k]) + place[k]
        p = np.where((self.held >= 0)[:, None], fixed, guess)
        i, j = self.links.T
        for step in range(rounds):
            now = p[i] - p[j]
            cov = np.einsum("ni,nj->nij", self.gap, now)
            total = (self.both @ cov.reshape(-1, 9)).reshape(n, 3, 3)
            u, _, vt = np.linalg.svd(total + np.eye(3) * 1e-12)
            r = np.einsum("nji,nkj->nik", vt, u)
            wrong = np.linalg.det(r) < 0
            vt[wrong, 2] *= -1
            r = np.einsum("nji,nkj->nik", vt, u)
            rhs = np.einsum("nij,nj->ni", (r[i] + r[j]) / 2, self.gap)
            force = self.pull[:, None] * np.where((self.held >= 0)[:, None], fixed, guess) + self.plus @ rhs - self.minus @ rhs
            p = self.lap.solve(force)
        return p, r

    def skin(self):
        """Which nodes carry each point of the skin, and how much."""
        b = self.body
        limb = limb_of(b, b.pos, True)
        tree = {g: (np.nonzero((self.limb == g) & ~self.lone)[0]) for g in range(5)}
        who = np.zeros((len(b.pos), 8), int)
        share = np.zeros((len(b.pos), 8))
        x = self.at
        joints = {1: "LeftUpLeg", 2: "RightUpLeg", 3: "LeftArm", 4: "RightArm"}
        for g in range(5):
            here = np.nonzero(limb == g)[0]
            if len(here) == 0:
                continue
            allowed = tree[g]
            if g > 0:
                near = np.linalg.norm(x - b.bone(joints[g]), axis=1) < (.2 if g <= 2 else .13)
                allowed = np.union1d(allowed, np.nonzero(near & (self.limb == 0) & ~self.lone)[0])
            else:
                for other in range(1, 5):
                    near = np.linalg.norm(x - b.bone(joints[other]), axis=1) < (.2 if other <= 2 else .13)
                    allowed = np.union1d(allowed, np.nonzero(near & (self.limb == other) & ~self.lone)[0])
            d, k = cKDTree(x[allowed]).query(b.pos[here], 8)
            w = np.exp(-(d / (STEP * .9)) ** 2) + 1e-9 / (d + 1e-3)
            who[here], share[here] = allowed[k], w / w.sum(1, keepdims=True)
        return who, share


def parts(turn, axis):
    """A turn as (the swing of the limb, its twist around `axis` in radians)."""
    q = turn.as_quat()
    along_axis = q[:3] @ axis
    angle = 2 * np.arctan2(along_axis, q[3])
    angle = (angle + np.pi) % (2 * np.pi) - np.pi
    return turn * Rotation.from_rotvec(-angle * axis), angle * axis


def poses_of(body, files):
    """Turn of every bone against its parent (from the bound pose, in the body's own axes), one row per frame."""
    rows = []
    for path in files:
        for case in json.load(open(path)).values():
            names = {n: k for k, n in enumerate(case["bones"])}
            f = np.array(case["frames"]).reshape(len(case["frames"]), -1, 7)[::3]
            world = [Rotation.from_quat(f[:, names[n], 3:]) * body.turn[k].inv() for k, n in enumerate(body.names)]
            rows.append(np.stack([(world[body.parent[k]].inv() * world[k] if body.parent[k] >= 0 else Rotation.identity(len(f))).as_rotvec()
                                  for k in range(len(body.names))], 1))
    return np.concatenate(rows)


def pick(poses, count, names):
    """Poses as different as possible from each other; impossible ones (a glitch of one picture) are left out."""
    main = [names.index(s + n) for s in ("Left", "Right") for n in ("UpLeg", "Leg", "Foot", "Arm", "ForeArm", "Hand")]
    angle = np.degrees(np.linalg.norm(poses, axis=2))
    most = {"UpLeg": 112, "Leg": 148, "Foot": 55, "Arm": 135, "ForeArm": 145, "Hand": 75}
    ok = np.ones(len(poses), bool)
    for k in main:
        ok &= angle[:, k] < most[names[k].replace("Left", "").replace("Right", "")]
        if names[k].endswith("UpLeg"):
            ok &= np.abs(np.degrees(poses[:, k, 1])) < 38
    poses = poses[ok]
    flat = poses[:, main].reshape(len(poses), -1)
    chosen = [0]
    far = np.linalg.norm(flat - flat[0], axis=1)
    while len(chosen) < min(count, len(poses)):
        k = far.argmax()
        chosen.append(k)
        far = np.minimum(far, np.linalg.norm(flat - flat[k], axis=1))
    return poses[chosen]


def chain(body, pose):
    """Turn and place of every bone in this pose."""
    turn, place = [None] * len(body.names), np.zeros((len(body.names), 3))
    left = list(range(len(body.names)))
    while left:
        for k in list(left):
            up = body.parent[k]
            if up >= 0 and turn[up] is None:
                continue
            own = Rotation.from_rotvec(pose[k])
            turn[k] = own if up < 0 else turn[up] * own
            place[k] = body.place[k] if up < 0 else turn[up].apply(body.place[k] - body.place[up]) + place[up]
            left.remove(k)
    return turn, place


def settle_all(source, files, out):
    global _FLESH
    body = Body(source)
    if any(n.endswith("Half") for n in body.names):
        raise SystemExit("this body already has helper bones: start from the one before (git)")
    flesh = _FLESH = Flesh(body)
    poses = pick(poses_of(body, files.split(",")), POSES, body.names)
    poses[:, body.at["Hips"]] = 0
    who, share = flesh.skin()
    with Pool() as pool:
        settled = pool.map(_settled, poses, chunksize=2)
    goal = []
    for p, r in settled:
        moved = np.einsum("nkij,nkj->nki", r[who], body.pos[:, None] - flesh.at[who]) + p[who]
        goal.append((moved * share[..., None]).sum(1))
    np.savez(out, P=poses, goal=np.stack(goal).astype("f4"))
    print(source, "%d nodes of flesh, %d held by the bones, %d poses" % (len(flesh.at), (flesh.held >= 0).sum(), len(poses)))


_FLESH = None


def _settled(pose):
    turn, place = chain(_FLESH.body, pose)
    return _FLESH.settle(turn, place)


def least(gram, wish=None, free=None, rounds=250):
    """Shares >= 0 (sum 1) that leave the least of what is away: gram[n] of the bones' own distances to the goal.
    wish: shares to stay near (LEAST: how much)."""
    n, k, _ = gram.shape
    g = gram + np.eye(k) * LEAST
    c = np.full((n, k), LEAST) if wish is None else LEAST * wish + 1e-12
    if free is not None:
        g[:, np.arange(k), np.arange(k)] += np.where(free, 0, 1e6)
    w = np.full((n, k), 1. / k) if wish is None else wish.copy()
    size = np.einsum("nii->ni", g).copy()
    for _ in range(rounds):
        for j in range(k):
            w[:, j] = np.maximum(0, (c[:, j] - np.einsum("nk,nk->n", g[:, j], w) + size[:, j] * w[:, j]) / size[:, j])
    return w / w.sum(1, keepdims=True)


def four(w):
    """At most four bones: what the fifth has is taken from all, so that nothing jumps from one point to the next."""
    if w.shape[1] > 4:
        w = np.maximum(0, w - np.sort(w, 1)[:, ::-1][:, 4:5])
    return w / w.sum(1, keepdims=True)


def cause(v):
    """What a helper bone's motion is made of: the joint's turn (3) and its square."""
    return np.c_[v, (v ** 2).sum(1)]


class Joint:
    """One joint of several bodies, both sides together, seen from the bone above it."""

    def __init__(self, part, sources):
        reach, real, trunk = PARTS[part]
        self.sets, self.real = [], len(real)
        for source, work in sources:
            b, d = Body(source), np.load(work)
            poses, goal = d["P"], d["goal"].astype(float)
            limb = limb_of(b, b.pos, True)
            bones = [chain(b, p) for p in poses]
            for side in ("Right", "Left"):
                k = b.at[side + part]
                o, up = b.place[k], b.parent[k]
                here = (1 if side == "Left" else 2) + (2 if "Arm" in part else 0)
                z = np.nonzero((np.linalg.norm(b.pos - o, axis=1) < reach) & ((limb == here) | trunk & (limb == 0) & (np.sign(b.pos[:, 0]) == np.sign(o[0]))))[0]
                flip = MIRROR_PLACE if side == "Left" else np.ones(3)

                def seen(places):
                    return np.stack([t[up].inv().apply(q - p[k]) for (t, p), q in zip(bones, places)]) * flip
                own = [b.at[n.replace("*", side)] for n in real]
                each = np.stack([seen([t[i].apply(b.pos[z] - b.place[i]) + p[i] for t, p in bones]) for i in own])
                v = poses[:, k] * (MIRROR_TURN if side == "Left" else 1)
                self.sets.append({"at": (b.pos[z] - o) * flip, "goal": seen(goal[:, z]), "each": each, "cause": cause(v)})

    def shares(self, motion):
        away = []
        for s in self.sets:
            e = s["each"]
            if motion is not None:
                y = s["cause"] @ motion
                e = np.concatenate([e, (np.einsum("pij,nj->pni", Rotation.from_rotvec(y[:, :3]).as_matrix(), s["at"]) + y[:, None, 3:])[None]])
            off = e - s["goal"][None]
            s["w"] = four(least(np.einsum("apni,bpni->nab", off, off) / off.shape[1]))
            s["all"], s["left"] = e, np.einsum("apni,na->pni", off, s["w"])
            away.append(np.linalg.norm(s["left"], axis=2).ravel() * 1000)
        away = np.concatenate(away)
        return "%.1f / %.0f" % (away.mean(), np.quantile(away, .99))

    def measure(self, rounds=10, calm=.4, long=6.):
        """4 x 6: turn and shift of the helper bone for each cause. Starts from half the joint's turn."""
        start = np.zeros((4, 6))
        start[:3, :3] = np.eye(3) * .5
        motion = start.copy()
        told = [self.shares(None), self.shares(motion)]
        for _ in range(rounds):
            f, y = [], []
            for s in self.sets:
                w, x = s["w"][:, self.real], s["at"]
                want = s["all"][self.real] * w[None, :, None] - s["left"]
                size = (w ** 2).sum() + 1e-9
                mid, to = (x * (w ** 2)[:, None]).sum(0) / size, np.einsum("n,pni->pi", w, want) / size
                u, _, vt = np.linalg.svd(np.einsum("ni,pnj->pij", w[:, None] * (x - mid), want - w[None, :, None] * to[:, None]))
                vt[:, 2] *= np.sign(np.linalg.det(np.einsum("pji,pkj->pik", vt, u)))[:, None]
                r = np.einsum("pji,pkj->pik", vt, u)
                f.append(s["cause"])
                y.append(np.c_[Rotation.from_matrix(r).as_rotvec(), (to - np.einsum("pij,j->pi", r, mid)) * long])
            f, y = np.concatenate(f), np.concatenate(y)
            weak = calm * np.sqrt(len(f) / 90)
            new = np.linalg.lstsq(np.r_[f, np.eye(4) * weak], np.r_[y, start * weak], rcond=None)[0]
            new[:, 3:] /= long
            motion = .3 * motion + .7 * new
            now = self.shares(motion)
        print("  away from the flesh (mm, mean / worst 1 %%): two bones %s, a half turn %s, measured %s" % (*told, now), flush=True)
        return motion


def measure_all(out, pairs):
    found = {"_note": "How the helper bones of the joints move (JointHelpers), written by tools/players/flesh.py measure. v: the turn of the joint (radians, right side; X his left, Y up, Z ahead): turn = turn x v + turn_square x |v|^2, shift (m) the same way."}
    for part in PARTS:
        print(part)
        m = Joint(part, [p.split("=") for p in pairs]).measure()
        r = lambda rows: np.round(rows, 4).tolist()
        found[part] = {"turn": r(m[:3, :3].T), "turn_square": r(m[3, :3]), "shift": r(m[:3, 3:].T), "shift_square": r(m[3, 3:])}
    text = json.dumps(found, indent="\t")
    open(out, "w").write(re.sub(r"\[\s+([^\[\]]*?)\s+\]", lambda k: "[" + re.sub(r"\s+", " ", k.group(1)) + "]", text) + "\n")


def helper(body, motion, pose, turn, place, name):
    """Turn and place of a helper bone, as the game does it."""
    k = body.at[HELPERS[name]]
    left = name.startswith("Left")
    m = motion[name.replace("Left", "").replace("Right", "").replace("Half", "")]
    v = pose[k] * (MIRROR_TURN if left else 1)
    t = np.array(m["turn"]) @ v + np.array(m["turn_square"]) * (v @ v)
    s = np.array(m["shift"]) @ v + np.array(m["shift_square"]) * (v @ v)
    up = turn[body.parent[k]]
    return up * Rotation.from_rotvec(t * (MIRROR_TURN if left else 1)), place[k] + up.apply(s * (MIRROR_PLACE if left else 1))


def bent(body, motion, pose, w, bones):
    """The skin in a pose."""
    turn, place = chain(body, pose)
    out = np.zeros_like(body.pos)
    for i, n in enumerate(bones):
        t, p = helper(body, motion, pose, turn, place, n) if n in HELPERS else (turn[body.at[n]], place[body.at[n]])
        o = body.bone(HELPERS.get(n, n))
        out += w[:, i, None] * (t.apply(body.pos - o) + p)
    return out


def fit(source, work, numbers, out):
    body, d, motion = Body(source), np.load(work), json.load(open(numbers))
    poses, goal = d["P"], d["goal"].astype("f4")
    bones = body.names + list(HELPERS)
    off = np.empty((len(bones), len(poses), len(body.pos), 3), "f4")
    for p, pose in enumerate(poses):
        turn, place = chain(body, pose)
        for i, n in enumerate(bones):
            t, at = helper(body, motion, pose, turn, place, n) if n in HELPERS else (turn[i], place[i])
            off[i, p] = t.apply(body.pos - body.bone(HELPERS.get(n, n))) + at - goal[p]
    near = candidates(body, bones)
    gram = np.zeros((len(body.pos), len(bones), len(bones)))
    for i in range(len(bones)):
        for j in range(i, len(bones)):
            z = near[:, i] & near[:, j]
            if z.any():
                gram[z, i, j] = gram[z, j, i] = np.einsum("pni,pni->n", off[i][:, z], off[j][:, z]) / len(poses)
    w = least(gram, free=near)
    # Neighbours on the skin share the same way of bending.
    size = len(w)
    i, j = body.edges.T
    net = coo_matrix((np.ones(2 * len(i)), (np.r_[i, j], np.r_[j, i])), (size, size)).tocsr()
    lonely = np.asarray(net.sum(1)).ravel() == 0
    net = diags(1 / np.maximum(1, np.asarray(net.sum(1)).ravel())) @ net
    for _ in range(4):
        wish = w
        for _ in range(3):
            wish = np.where(lonely[:, None], wish, .4 * wish + .6 * (net @ wish))
        w = least(gram, wish, near, 60)
    for _ in range(2):
        w = np.where(lonely[:, None], w, .5 * w + .5 * (net @ w))
    w = four(w)

    def away(s):
        e = np.linalg.norm(np.einsum("apni,na->pni", off, s), axis=2)
        return "%.1f / %.0f" % (1000 * e.mean(), 1000 * np.quantile(e, .99))
    old = np.c_[body.old, np.zeros((size, len(HELPERS)))]
    w = keep_old(body, bones, w)
    print(source, "away from the flesh (mm, mean / worst 1 %%): before %s, now %s" % (away(old), away(w)))
    write(body, bones, w, out)


def candidates(body, bones):
    """Near which joints and bones each point is."""
    out = np.zeros((len(body.pos), len(bones)), bool)
    limb = limb_of(body, body.pos, True)
    leg = {1: "Left", 2: "Right"}
    x = body.pos
    index = {n: k for k, n in enumerate(bones)}

    def allow(where, names):
        for n in names:
            out[where, index[n]] = True
    trunk = ["Hips", "Spine", "Spine1", "Spine2"]
    hips, spine2 = body.bone("Hips")[1], body.bone("Spine2")[1]
    allow((limb == 0) & (x[:, 1] < spine2), trunk[:3])
    allow((limb == 0) & (x[:, 1] > body.bone("Spine")[1]), trunk[1:])
    allow((limb == 0) & (x[:, 1] > body.bone("Neck")[1] - .12), ["Spine2", "Neck"])
    allow((limb == 0) & (x[:, 1] > body.bone("Neck")[1]), ["Neck", "Head"])
    for g in (1, 2):
        s = leg[g]
        a, k, f = body.bone(s + "UpLeg"), body.bone(s + "Leg"), body.bone(s + "Foot")
        around = np.linalg.norm(x - a, axis=1) < .27
        allow(around & (limb == g) | around & (limb == 0) & (np.sign(x[:, 0]) == np.sign(a[0])) & (x[:, 1] < hips + .16), ["Hips", s + "UpLeg", s + "UpLegHalf"])
        allow(around & (limb == 0) & (np.abs(x[:, 0]) < .05), ["Hips", "LeftUpLegHalf", "RightUpLegHalf"])
        allow((limb == g) & (x[:, 1] < a[1] + .1) & (x[:, 1] > f[1] + .1), [s + "UpLeg"])
        allow((limb == g) & (np.abs(x[:, 1] - k[1]) < .17), [s + "UpLeg", s + "LegHalf", s + "Leg"])
        allow((limb == g) & (x[:, 1] < k[1] + .05), [s + "Leg"])
        allow((limb == g) & (x[:, 1] < f[1] + .13), [s + "Leg", s + "Foot"])
        allow((limb == g) & (x[:, 1] < f[1] + .02), [s + "Foot", s + "ToeBase"])
    for g in (3, 4):
        s = leg[g - 2]
        a, k, f = body.bone(s + "Arm"), body.bone(s + "ForeArm"), body.bone(s + "Hand")
        around = np.linalg.norm(x - a, axis=1) < .19
        allow(around & ((limb == g) | (limb == 0) & (np.sign(x[:, 0]) == np.sign(a[0]))), ["Spine2", s + "Shoulder", s + "Arm"])
        t1, d1 = along(x, a, k)
        t2, d2 = along(x, k, f)
        allow((limb == g) & (d1 <= d2 + .06), [s + "Arm"])
        allow((limb == g) & (np.linalg.norm(x - k, axis=1) < .13), [s + "Arm", s + "ForeArmHalf", s + "ForeArm"])
        allow((limb == g) & (d2 <= d1 + .06), [s + "ForeArm"])
        allow((limb == g) & (t2 > .45) & (d2 < d1), [s + "ForeArm", s + "Hand"])
    allow(~out.any(1), trunk)
    return out


def keep_old(body, bones, w):
    """The head, the shoulders, the hands and the feet stay as they were made."""
    old = np.c_[body.old, np.zeros((len(w), len(bones) - len(body.names)))]
    head = np.clip((body.pos[:, 1] - body.bone("Neck")[1] - .005) / .04, 0, 1)[:, None]
    chest = np.clip((body.pos[:, 1] - body.bone("Spine1")[1] - .03) / .1, 0, 1)[:, None]
    keep = np.where(limb_of(body, body.pos, True)[:, None] == 0, np.maximum(head, chest), 0)
    for s in ("Left", "Right"):
        hand, elbow = body.bone(s + "Hand"), body.bone(s + "ForeArm")
        way = (hand - elbow) / np.linalg.norm(hand - elbow)
        limb = limb_of(body, body.pos, True) == (3 if s == "Left" else 4)
        t = along(body.pos, body.bone(s + "Arm"), elbow)[0]
        keep = np.maximum(keep, np.where(limb, np.clip((.7 - t) / .3, 0, 1), 0)[:, None])
        keep = np.maximum(keep, np.where(limb, np.clip(((body.pos - hand) @ way - .01) / .03, 0, 1), 0)[:, None])
        foot = limb_of(body, body.pos, True) == (1 if s == "Left" else 2)
        keep = np.maximum(keep, np.where(foot, np.clip((body.bone(s + "Foot")[1] - .015 - body.pos[:, 1]) / .03, 0, 1), 0)[:, None])
    w = w * (1 - keep) + old * keep
    return four(w)


def write(body, bones, w, out):
    """The same file with the helper bones and the new shares of the body (the hair keeps its own)."""
    g = body.glb
    doc = json.loads(json.dumps(g.doc))
    blob = bytearray(g.bin)
    skin = doc["skins"][0]

    def add(array, kind, comp, target=None):
        while len(blob) % 4:
            blob.append(0)
        view = {"buffer": 0, "byteOffset": len(blob), "byteLength": array.nbytes}
        if target:
            view["target"] = target
        doc["bufferViews"].append(view)
        blob.extend(array.tobytes())
        doc["accessors"].append({"bufferView": len(doc["bufferViews"]) - 1, "componentType": comp, "count": len(array), "type": kind})
        return len(doc["accessors"]) - 1
    inverse = list(g.read(skin["inverseBindMatrices"]).reshape(-1, 16))
    for name in bones[len(body.names):]:
        source = body.at[HELPERS[name]]
        node = skin["joints"][source]
        copy = {k: v for k, v in doc["nodes"][node].items() if k in ("rotation", "translation", "scale")}
        copy["name"] = doc["nodes"][node]["name"] + "Half"
        doc["nodes"].append(copy)
        up = [i for i, n in enumerate(doc["nodes"]) if node in n.get("children", [])][0]
        doc["nodes"][up]["children"].append(len(doc["nodes"]) - 1)
        skin["joints"].append(len(doc["nodes"]) - 1)
        inverse.append(inverse[source])
    skin["inverseBindMatrices"] = add(np.stack(inverse).astype("<f4"), "MAT4", 5126)
    full = w[body.same]
    best = np.argsort(-full, 1, kind="stable")[:, :4]
    top = np.take_along_axis(full, best, 1)
    top /= top.sum(1, keepdims=True)
    best = np.where(top > 0, best, 0)
    at = doc["meshes"][0]["primitives"][0]["attributes"]
    at["JOINTS_0"] = add(best.astype("u1"), "VEC4", 5121, 34962)
    at["WEIGHTS_0"] = add(top.astype("<f4"), "VEC4", 5126, 34962)
    doc, blob = tidy(doc, bytes(blob))
    doc["buffers"][0]["byteLength"] = len(blob)
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    blob += b"\0" * (-len(blob) % 4)
    with open(out, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(blob)))
        f.write(struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(blob), b"BIN\0") + blob)


def tidy(doc, blob):
    """Without the parts of the file nothing uses any more."""
    used = set()
    for mesh in doc["meshes"]:
        for part in mesh["primitives"]:
            used |= set(part["attributes"].values()) | {part["indices"]}
    used |= {s["inverseBindMatrices"] for s in doc["skins"]}
    fresh, views, accessors, number = bytearray(), [], [], {}
    for i in sorted(used):
        a = dict(doc["accessors"][i])
        v = dict(doc["bufferViews"][a["bufferView"]])
        while len(fresh) % 4:
            fresh.append(0)
        start = v.get("byteOffset", 0)
        v["byteOffset"] = len(fresh)
        fresh.extend(blob[start:start + v["byteLength"]])
        views.append(v)
        a["bufferView"] = len(views) - 1
        number[i] = len(accessors)
        accessors.append(a)
    for mesh in doc["meshes"]:
        for part in mesh["primitives"]:
            part["attributes"] = {k: number[v] for k, v in part["attributes"].items()}
            part["indices"] = number[part["indices"]]
    for s in doc["skins"]:
        s["inverseBindMatrices"] = number[s["inverseBindMatrices"]]
    doc["bufferViews"], doc["accessors"] = views, accessors
    return doc, bytes(fresh)


if __name__ == "__main__":
    step, rest = sys.argv[1], sys.argv[2:]
    if step == "settle":
        settle_all(*rest)
    elif step == "measure":
        measure_all(rest[0], rest[1:])
    elif step == "fit":
        fit(*rest)

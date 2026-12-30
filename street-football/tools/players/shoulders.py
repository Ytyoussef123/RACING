"""Shoulders that move like shoulders when he lifts or opens his arms (look only; user, 2026-12-30).

Before: the skin of a shoulder had the chest, the collarbone and the arm to follow, so the whole shoulder folded in one
point and the sleeve turned round it like the arm of a doll. Now three helper bones a side carry the top, the front and the
back of the shoulder ("mixamorig_LeftShoulderTopHalf"...), moved by scripts/gameplay/shoulder_joints.gd with the numbers of
data/config/shoulders.json. The bones of the movements are not touched.

From street-football/, needs numpy and scipy; for a man with a full and a light model, settle and measure once:
  python3 -B tools/players/shoulders.py settle <full body.glb> <poses.json,poses.json...> <work.npz>       3 minutes
      poses: tests/move_film.tscn -- dump=... body=<that man> case=<movements where the arms go everywhere>
      or tests/close_film.tscn -- dump=... who=<that man>: the goal celebrations
  python3 -B tools/players/shoulders.py measure <light body.glb> <work.npz> data/config/shoulders.json <name>       half a minute
  python3 -B tools/players/shoulders.py fit <body.glb> <work.npz> data/config/shoulders.json <name> <out.glb>       each body
The last step of a body, after back_joints.py; always from a body without these helper bones (the tool stops when it finds
one). A copy made with fewer triangles takes the shares of the body it is made from, or `fit` with the same numbers and <work.npz>."""
import json
import os
import re
import sys
from multiprocessing import Pool

for _v in ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS"):
    os.environ.setdefault(_v, "1" if len(sys.argv) > 1 and sys.argv[1] == "settle" else "4")

import numpy as np
from scipy.spatial.transform import Rotation

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from flesh import Body, chain  # noqa: E402
from shoulder_file import write  # noqa: E402
from shoulder_flesh import SIDES, Shoulders  # noqa: E402
from shoulder_shares import COLLAR, HOLD, Fit, around, evener, few, ramp  # noqa: E402

POSES = 80
# The helper bones, and where the flesh that they stand for is (from the joint of the arm: out, up, ahead; m).
HELPERS = {"ShoulderTopHalf": (0., .04, 0.), "ShoulderFrontHalf": (-.03, -.08, .06), "ShoulderBackHalf": (-.03, -.08, -.06)}
TRUNK = ("Hips", "Spine", "Spine1", "Spine2", "Back1Half", "Back2Half", "Back3Half", "Back4Half", "Neck", "Head")
# Over how many meters of skin neighbours choose the same bones, and their shares are evened at the end.
NEAR, LAST = .02, .004
# Over how many meters in space they are evened: both sides of a fold go together. On the side of the shirt, under the
# armpit, more, below these heights: nothing folds there.
FOLD, SIDE = .004, (.02, 1.36, 1.43)
# Over how many meters what is left is spread, and how many times.
SOFT, ROUNDS = .1, 4
# From where on up the chest is one bone where an arm holds the skin too (m).
TOP = (1.41, 1.48)
LITTLE = (.6, .3)
# The ring round the neck: over how much it is evened, and where it begins and ends (up, over the neck's joint, to the side; m).
RING = (.012, (1.38, 1.44), (.04, .08), (.11, .15))
# From which share of the head on a point of the neck follows it.
SKULL = (.2, .5)
# From which share of the neck on the shoulder lets the skin go: the collar of a shirt stays round.
ROUND = (.15, .5)


def poses_of(body, path):
    """Turn of every bone against its parent, from the pose of the file, for each third picture of each movement."""
    d = json.load(open(path))
    takes = [(c["bones"], c["frames"]) for c in d.values()] if "cast" not in d else [(d["bones"][0], [f[0] for f in d["frames"]])]
    out = []
    for names, frames in takes:
        f = np.array(frames).reshape(len(frames), -1, 7)[::3]
        world = [Rotation.from_quat(f[:, names.index(n), 3:]) * body.turn[k].inv() if n in names else None for k, n in enumerate(body.names)]
        row = np.zeros((len(f), len(body.names), 3))
        for side, _ in SIDES:
            for part in ("Shoulder", "Arm", "ForeArm"):
                k = body.at[side + part]
                row[:, k] = (world[body.parent[k]].inv() * world[k]).as_rotvec()
        out.append(row)
    return np.concatenate(out)


def pick(body, poses, count):
    """Poses of the two arms as different as possible from each other, the one of the file first."""
    flat = []
    for side, _ in SIDES:
        collar = Rotation.from_rotvec(poses[:, body.at[side + "Shoulder"]])
        flat += [collar.as_rotvec(), .8 * (collar * Rotation.from_rotvec(poses[:, body.at[side + "Arm"]])).as_matrix().reshape(-1, 9)]
    flat = np.concatenate(flat, 1)
    chosen, far = [0], np.linalg.norm(flat - flat[0], axis=1)
    while len(chosen) < count - 1:
        chosen.append(int(far.argmax()))
        far = np.minimum(far, np.linalg.norm(flat - flat[chosen[-1]], axis=1))
    return np.concatenate([np.zeros_like(poses[:1]), poses[chosen]])


_FLESH = None


def _settled(pose):
    p, r = _FLESH.settle(*chain(_FLESH.body, pose), 34)
    return p.astype("f4"), r.astype("f4")


def settle(source, files, out):
    global _FLESH
    body = Body(source)
    poses = pick(body, np.concatenate([poses_of(body, f) for f in files.split(",")]), POSES)
    f = _FLESH = Shoulders(body)
    with Pool() as pool:
        done = pool.map(_settled, poses, chunksize=2)
    np.savez(out, P=poses, at=f.at, limb=f.limb, lone=f.lone, pit=f.pit, p=np.stack([d[0] for d in done]), r=np.stack([d[1] for d in done]))
    print(source, "%d nodes of flesh, %d held by the bones, %d poses" % (len(f.at), (f.held >= 0).sum(), len(poses)))


def measure(source, work, numbers, name):
    f = Fit(source, work)
    before = f.shares([])
    motions = [f.beginning(np.array(where)) for where in HELPERS.values()]
    f.shares(motions)
    for _ in range(6):
        for k in range(len(motions)):
            motions[k] = f.best(k)
            f.shares(motions, rounds=20)
    made = [f.explained(m) for m in motions]
    for _ in range(10):
        f.shares(f.played(made), rounds=20)
        made = [.4 * m + .6 * f.explained(f.best(k)) for k, m in enumerate(made)]
    print("%s away from the flesh (mm, mean / worst 1 %%): chest and arm alone %s, with the helper bones %s" % (name, before, f.shares(f.played(made))))
    found = json.load(open(numbers)) if os.path.exists(numbers) else {}
    found["_note"] = ("How the helper bones of the shoulders move (ShoulderJoints), one entry a man (a full model takes the one of the light body), written by "
                      "tools/players/shoulders.py measure, do not edit. Seen from the chest, left side: turn (radians) and shift (m) = rows x what the arm does.")
    found[name] = {h: {"turn": np.round(m[:, :3].T, 4).tolist(), "shift": np.round(m[:, 3:].T, 5).tolist()} for h, m in zip(HELPERS, made)}
    text = json.dumps(found, indent="\t")
    open(numbers, "w").write(re.sub(r"\[\s+([^\[\]]*?)\s+\]", lambda k: "[" + re.sub(r"\s+", " ", k.group(1)) + "]", text) + "\n")


def collar(b, limb):
    """The shares of before, without what would crease the collar of the shirt: there the chest takes the share of the
    collarbones (the helper bones do their work) and the neck the one of the head, so that few bones are left for a point."""
    w, high = b.old.copy(), b.pos[:, 1]
    arms = [b.at[side + part] for side, _ in SIDES for part in ("Shoulder", "Arm")]
    for given, to, much in ((arms, "Spine2", ramp(*TOP, high)), ([b.at["Head"]], "Neck", 1 - ramp(*SKULL, w[:, b.at["Head"]]))):
        part = w[:, given] * (much * (limb == 0) * (high > TOP[0]))[:, None]
        w[:, given] -= part
        w[:, b.at[to]] += part.sum(1)
    return w


def fit(source, work, numbers, name, out):
    f, read = Fit(source, work), json.load(open(numbers))[name]
    b, n = f.body, len(f.body.names)
    size, skin = len(b.pos), b.same[b.faces]
    skin = skin[(skin[:, 0] != skin[:, 1]) & (skin[:, 1] != skin[:, 2]) & (skin[:, 0] != skin[:, 2])]
    evens = []
    for s in f.sides:
        inner = np.full(size, -1)
        inner[s["z"]] = np.arange(len(s["z"]))
        evens.append(evener(b.pos[s["z"]], inner[skin][(inner[skin] >= 0).all(1)]))
    motions = f.played([np.c_[np.array(read[h]["turn"]).T, np.array(read[h]["shift"]).T] for h in HELPERS])
    near, wide = [e(NEAR) for e in evens], [e(SOFT) for e in evens]
    for again in range(ROUNDS):
        # On top of the shoulder the chest is one bone and leaves room for one more.
        f.shares(motions, near, hold=HOLD + 1)
        more = [s["w"] for s in f.sides]
        f.shares(motions, near)
        for s, w in zip(f.sides, more):
            top = ramp(*TOP, b.pos[s["z"], 1])[:, None]
            s["w"] = (1 - top) * s["w"] + top * w
        # What is left is spread over the skin around it: a small step that all take together is not seen, a ridge is.
        for s, along_skin in zip(f.sides, wide):
            left = np.einsum("apni,na->pni", s["all"], s["w"]) - s["goal"]
            flat = left.transpose(1, 0, 2).reshape(len(s["z"]), -1).astype(float)
            s["toward"] = (s["goal"] + along_skin(flat).reshape(len(s["z"]), -1, 3).transpose(1, 0, 2)).astype("f4")
    names = b.names + [side + h for side, _ in SIDES for h in HELPERS]
    trunk, base = [b.at[t] for t in TRUNK if t in b.at], collar(b, f.limb)
    new = np.c_[base, np.zeros((len(b.pos), 2 * len(HELPERS)))]
    for which, (s, (side, _)) in enumerate(zip(f.sides, SIDES)):
        z = s["z"]
        low = (~s["arm"] * (1 - ramp(*SIDE[1:], b.pos[z, 1])))[:, None]
        w = (1 - low) * around(b.pos[z], s["arm"], s["w"], FOLD) + low * around(b.pos[z], s["arm"], s["w"], SIDE[0])
        w = np.maximum(0, evens[which](LAST)(w))
        w /= w.sum(1, keepdims=True)
        # Four bones hold a point: two of the back and two of the shoulder; higher up, and where the chest holds little, one
        # and three.
        level = b.pos[z, 1]
        top = np.maximum(ramp(*TOP, level), ramp(*LITTLE, w[:, 0]))[:, None]
        w[:, 1:] = (1 - top) * few(w[:, 1:], 2) + top * few(w[:, 1:], 3)
        # Where the shoulder's part ends, the shares of before: down the arm, down the back, at the neck, across the middle.
        old = base[z]
        ends = ramp(1.0, 1.06, level) * ramp(.0, .05, (b.pos[z] * s["mirror"])[:, 0]) * (1 - ramp(*COLLAR, level - b.bone("Neck")[1]))
        ends = ends * (1 - ramp(*ROUND, old[:, [b.at["Neck"], b.at["Head"]]].sum(1)))
        mine = np.where(s["arm"], 1 - ramp(.6, .82, s["down"]), ends)[:, None]
        parts = [trunk, [b.at[side + p] for p in ("Arm", "ForeArmHalf", "ForeArm", "Hand") if side + p in b.at]]
        row = np.zeros((len(z), len(names)))
        for k, bones in enumerate(parts):
            has = old[:, bones].sum(1, keepdims=True)
            first = np.zeros((1, len(bones)))
            first[0, bones.index(b.at["Spine2"]) if k == 0 else 0] = 1
            how = np.where(has > .02, old[:, bones] / np.maximum(has, 1e-9), first)
            if k == 0:
                # The neck keeps its share. On top of the shoulder the rest of the trunk is one bone, or there would be too many.
                at = [bones.index(b.at[t]) for t in ("Neck", "Head")]
                neck, rest = old[:, bones][:, at], old[:, bones].copy()
                rest[:, at] = 0
                full = rest.sum(1, keepdims=True)
                rest = np.where(full > .02, rest / np.maximum(full, 1e-9), first)
                held = 1 - w[:, :1]
                rest = (1 - ramp(0, .1, held)) * rest + ramp(0, .1, held) * few(rest, 2)
                alone = top * ramp(.1, .3, held)
                how = ((1 - alone) * rest + alone * first) * (1 - neck.sum(1, keepdims=True))
                how[:, at] = neck
            row[:, bones] = w[:, k:k + 1] * how
        row[:, n + which * len(HELPERS):n + (which + 1) * len(HELPERS)] = w[:, 2:]
        new[z] = mine * row + (1 - mine) * np.c_[old, np.zeros((len(z), 2 * len(HELPERS)))]
    # What lies on each other round the neck goes together: skin, collar, chain.
    families = [trunk, [k for k in range(n) if k not in trunk], range(n, len(names))]
    high = ramp(*RING[1], b.pos[:, 1]) * (1 - ramp(*RING[2], b.pos[:, 1] - b.bone("Neck")[1])) * (1 - ramp(*RING[3], abs(b.pos[:, 0]))) * (f.limb == 0)
    new = few(new + high[:, None] * (around(b.pos, f.limb == 0, new, RING[0]) - new), 4, families)
    new /= new.sum(1, keepdims=True)
    told = []
    for which, (s, (side, _)) in enumerate(zip(f.sides, SIDES)):
        w = new[s["z"]]
        k = np.stack([w[:, trunk].sum(1), w[:, [b.at[side + p] for p in ("Arm", "ForeArmHalf", "ForeArm", "Hand")]].sum(1)] + [w[:, n + which * len(HELPERS) + h] for h in range(len(HELPERS))], 1)
        mine = k.sum(1) > .999
        told.append(np.linalg.norm(np.einsum("apni,na->pni", s["all"][:, :, mine], k[mine]) - s["goal"][:, mine], axis=2).ravel() * 1000)
    told = np.concatenate(told)
    write(b, names, new, out)
    print("%s: %d points, away from the flesh %.1f / %.0f mm" % (out, size, told.mean(), np.quantile(told, .99)))


if __name__ == "__main__":
    {"settle": settle, "measure": measure, "fit": fit}[sys.argv[1]](*sys.argv[2:])

"""What holds the skin of a shoulder: the chest, the arm and three helper bones a side (part of shoulders.py)."""
import itertools

import numpy as np
from scipy.ndimage import gaussian_filter
from scipy.sparse import coo_matrix, diags
from scipy.sparse.linalg import splu
from scipy.spatial.transform import Rotation

from flesh import MIRROR_PLACE, MIRROR_TURN, Body, along, chain, least, limb_of
from shoulder_flesh import SIDES, carried

# The arm out to the side and ahead: the middle of all an arm does. Turns are counted from there, or an arm straight up
# would be the one place where they have no name.
MIDDLE = np.array([.72, -.25, .65]) / np.linalg.norm([.72, -.25, .65])
LONG = 6.
# How many of the chest, the arm and the three helper bones hold a point: the back needs a place of its own among four.
HOLD = 3
# Between which heights over the joint of the neck the shoulder's part ends (m).
COLLAR = (0., .05)
# Up to between which heights (m) the arm itself holds nothing of the shirt, only the helper bones do: so many bones in one
# place would tear the armpit.
PIT = (1.32, 1.47)
# How much more a lifted arm counts.
LIFTED = 3.


def arc(a, b):
    """The shortest turn from a to each b."""
    b = np.atleast_2d(b)
    a = np.broadcast_to(a, b.shape)
    q = np.c_[np.cross(a, b), 1 + (a * b).sum(1)]
    return Rotation.from_quat(q / np.linalg.norm(q, axis=1, keepdims=True))


def cause(arm, collar, hangs):
    """What the helper bones' motion is made of (left side, seen from the chest; ShoulderJoints does the same): the way the
    arm points, how it is turned around itself, their squares, and the turn of the collarbone. All 0 in the pose of the file."""
    way = arm.apply(hangs)
    own = ((arc(MIDDLE, way) * arc(hangs, MIDDLE)[0]).inv() * arm).as_quat()
    own *= np.where(own[:, 3:] < 0, -1, 1)
    x, y, z = way.T
    a, b, c = hangs
    return np.c_[way - hangs, 2 * np.arctan2(own[:, :3] @ hangs, own[:, 3]), x * x - a * a, y * y - b * b, x * y - a * b, y * z - b * c, x * z - a * c, collar.as_rotvec()]


def ramp(low, high, v):
    t = np.clip((v - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


class Fit:
    """Both shoulders of a body, seen from the chest, the right one in a mirror."""

    def __init__(self, source, work):
        b = self.body = Body(source)
        if any("ShoulderTop" in n for n in b.names):
            raise SystemExit("this body already has these helper bones: start from the one before (git)")
        self.work = {k: v for k, v in np.load(work).items()}
        goal, limb = carried(b, self.work), limb_of(b, b.pos, True)
        self.limb = limb
        bones = [chain(b, p) for p in self.work["P"]]
        self.sides = []
        for side, which in SIDES:
            place, turn = (np.ones(3), np.ones(3)) if side == "Left" else (MIRROR_PLACE, MIRROR_TURN)
            seen = lambda k: Rotation.from_rotvec(np.stack([t[k].as_rotvec() for t, _ in bones]) * turn)
            arm, collar = b.at[side + "Arm"], b.at[side + "Shoulder"]
            joint, elbow = b.place[arm] * place, b.bone(side + "ForeArm") * place
            x = b.pos * place
            down = along(x, joint, elbow)[0]
            mine = (limb == which) & (down < .85) | (limb == 0) & (x[:, 0] > -.01) & (x[:, 1] > 1.0) & (x[:, 1] < b.bone("Neck")[1] + COLLAR[1])
            z = np.nonzero(mine)[0]
            each = [np.broadcast_to(x[z], (len(bones), len(z), 3))]
            r, at = seen(arm), np.stack([p[arm] for _, p in bones]) * place
            each.append(np.einsum("pij,nj->pni", r.as_matrix(), x[z] - joint) + at[:, None])
            hangs = (elbow - joint) / np.linalg.norm(elbow - joint)
            # A lifted arm is what everybody looks at, from near (goal celebrations): it counts LIFTED times as much.
            much = 1 + (LIFTED - 1) * ramp(-.3, .5, seen(arm).apply(hangs)[:, 1])
            self.sides.append({"z": z, "x": x[z] - joint, "goal": (goal[:, z] * place - joint).astype("f4"), "each": (np.stack(each) - joint).astype("f4"),
                               "joint": joint, "mirror": place, "much": much / much.mean(), "alone": (limb[z] != which) * (1 - ramp(*PIT, x[z][:, 1])), "down": down[z], "arm": limb[z] == which, "cause": cause(seen(arm), seen(collar), hangs)})

    def beginning(self, where):
        """How the flesh around a place moves in each pose, as one piece."""
        out = []
        for s in self.sides:
            nodes = self.work["at"] * s["mirror"] - s["joint"]
            k = np.nonzero(np.linalg.norm(nodes - where, axis=1) < .04)[0]
            to = self.work["p"][:, k] * s["mirror"] - s["joint"]
            out.append(piece(nodes[k], to, np.ones(len(k))))
        return out

    def moved(self, s, y):
        return np.einsum("pij,nj->pni", Rotation.from_rotvec(y[:, :3]).as_matrix(), s["x"]) + y[:, None, 3:]

    def shares(self, motions, even=None, rounds=40, hold=HOLD):
        """The chest, the arm and the helper bones that hold each point best, `hold` of them at most. even: neighbours choose
        the same ones."""
        away = []
        for i, s in enumerate(self.sides):
            s["all"] = np.concatenate([s["each"]] + [self.moved(s, y[i])[None] for y in motions])
            off = s["all"] - s.get("toward", s["goal"])[None]
            gram = np.einsum("p,apni,bpni->nab", s["much"].astype("f4"), off, off, optimize=True).astype(float) / off.shape[1]
            along_skin = None if even is None else even[i]
            free = chosen(gram, hold, rounds, along_skin)
            gram[:, 1, 1] += .01
            s["w"] = free + s["alone"][:, None] * (chosen(gram, hold, rounds, along_skin) - free)
            s["left"] = np.einsum("apni,na->pni", off, s["w"])
            away.append(np.linalg.norm(s["left"], axis=2).ravel() * 1000)
        away = np.concatenate(away)
        return "%.1f / %.0f" % (away.mean(), np.quantile(away, .99))

    def best(self, k):
        """The motion of helper k that leaves the least."""
        out = []
        for s in self.sides:
            w = s["w"][:, 2 + k]
            out.append(piece(s["x"], s["all"][2 + k] * w[None, :, None] - s["left"], w))
        return out

    def explained(self, motion, calm=.02):
        f, size = np.concatenate([s["cause"] for s in self.sides]), np.array([1, 1, 1, LONG, LONG, LONG])
        few, much = np.eye(f.shape[1]) * calm * np.sqrt(len(f)), np.sqrt(np.concatenate([s["much"] for s in self.sides]))[:, None]
        return np.linalg.lstsq(np.r_[f * much, few], np.r_[np.concatenate(motion) * size * much, np.zeros((f.shape[1], 6))], rcond=None)[0] / size

    def played(self, made):
        return [[s["cause"] @ m for s in self.sides] for m in made]


def chosen(gram, hold, rounds, along_skin):
    """The shares of the `hold` bones that leave the least at each point."""
    n, k, _ = gram.shape
    least_left, out = np.full(n, np.inf), np.zeros((n, k))
    for some in map(list, itertools.combinations(range(k), min(k, hold))):
        part = gram[:, some][:, :, some]
        w = least(part, rounds=rounds)
        left = np.einsum("na,nab,nb->n", w, part, w)
        left = left if along_skin is None else along_skin(left[:, None])[:, 0]
        z = left < least_left
        least_left[z], out[z] = left[z], 0
        out[np.ix_(z, some)] = w[z]
    return out


def piece(x, want, w):
    """The turn and the shift that bring points x (times their shares w) nearest to `want`, in each pose."""
    size = (w ** 2).sum() + 1e-9
    middle, to = (x * (w ** 2)[:, None]).sum(0) / size, np.einsum("n,pni->pi", w, want) / size
    u, _, vt = np.linalg.svd(np.einsum("ni,pnj->pij", w[:, None] * (x - middle), want - w[None, :, None] * to[:, None]))
    vt[:, 2] *= np.sign(np.linalg.det(np.einsum("pji,pkj->pik", vt, u)))[:, None]
    r = np.einsum("pji,pkj->pik", vt, u)
    return np.c_[Rotation.from_matrix(r).as_rotvec(), to - np.einsum("pij,j->pi", r, middle)]


def few(w, keep, families=None):
    """Shares of `keep` bones at most: what the next one has is taken from each of them, so that nothing jumps from one point
    of the skin to the next. Each family of bones keeps what it had together: the chest gives nothing to the arm."""
    if w.shape[1] <= keep:
        return w
    left, out = np.maximum(0, w - np.sort(w, 1)[:, ::-1][:, keep:keep + 1]), np.zeros_like(w)
    for family in families or [range(w.shape[1])]:
        family = list(family)
        has = left[:, family].sum(1, keepdims=True)
        out[:, family] = left[:, family] * w[:, family].sum(1, keepdims=True) / (has + .01)
    return out * w.sum(1, keepdims=True) / np.maximum(out.sum(1, keepdims=True), 1e-9)


def evener(x, faces):
    """Evens shares along the skin over `reach` meters, whatever the size of the triangles."""
    n, q = len(x), x[faces]
    area = np.linalg.norm(np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), axis=1) / 2
    mass = np.bincount(faces.ravel(), np.repeat(area / 3, 3), n) + 1e-9
    i, j, c = [], [], []
    for k in range(3):
        a, b = q[:, (k + 1) % 3] - q[:, k], q[:, (k + 2) % 3] - q[:, k]
        cot = np.clip((a * b).sum(1) / np.maximum(1e-12, np.linalg.norm(np.cross(a, b), axis=1)), .02, 20) / 2
        i += [faces[:, (k + 1) % 3], faces[:, (k + 2) % 3]]
        j += [faces[:, (k + 2) % 3], faces[:, (k + 1) % 3]]
        c += [cot, cot]
    net = coo_matrix((np.concatenate(c), (np.concatenate(i), np.concatenate(j))), (n, n)).tocsr()
    lap = diags(np.asarray(net.sum(1)).ravel()) - net

    def even(reach):
        solve = splu((diags(mass) + reach ** 2 / 4 * lap).tocsc()).solve
        return lambda w: solve(mass[:, None] * w)
    return even


def around(x, part, w, reach):
    """Shares evened over `reach` meters in space, on the same part: both sides of a fold of the shirt go together, though
    along the skin they are far from each other."""
    out, step = w.copy(), reach / 1.5
    for some in (part, ~part):
        at = (x[some] - x[some].min(0)) / step + 4
        shape = tuple(np.ceil(at.max(0)).astype(int) + 5)
        base = np.floor(at).astype(int)
        cells, much = [], []
        for corner in map(np.array, itertools.product((0, 1), repeat=3)):
            cells.append(np.ravel_multi_index(tuple((base + corner).T), shape))
            much.append(np.abs(1 - corner - (at - base)).prod(1))
        put = lambda v: gaussian_filter(np.bincount(np.concatenate(cells), np.concatenate([m * v for m in much]), int(np.prod(shape))).reshape(shape), 1.5).ravel()
        read = lambda g: sum(m * g[c] for c, m in zip(cells, much))
        mass = read(put(np.ones(len(at))))
        out[some] = np.stack([read(put(v)) / mass for v in w[some].T], 1)
    return out

"""The flesh and the cloth around the shoulders of a body, as they settle when he lifts, opens or crosses his arms
(user, 2026-12-30: "quand le joueur leve la main ... cette zone des epaules ... ca sent que c'est pas reel").
The lattice of flesh.py, finer and only for the upper body: chest, collarbones and arms are held by their bones, all the
rest finds its place by itself, as little stretched and folded as it can. Sleeve and shirt hold together only where they are
one skin in his file (`pits`): below, the arm leaves the side of the shirt. Used by shoulders.py."""
import numpy as np
from scipy.sparse import coo_matrix, csr_matrix, diags
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree

import flesh
from flesh import along, inside, limb_of

STEP = .018
SIDES = (("Left", 3), ("Right", 4))
# How far from the joint the arm and the trunk still hold together (m), the pillar of the chest (share of its width), how
# thick the held middle of a collarbone and of an arm is, and how far from the joint the arm begins to be held (m).
REACH, CORE, COLLAR, ARM, FREE = .19, .62, .030, .027, .045
LOWEST = 1.02


class Shoulders(flesh.Flesh):
    def __init__(self, body):
        self.body = body
        low, high = body.pos.min(0) - STEP, body.pos.max(0) + STEP
        low[1], high[1] = LOWEST, body.bone("Neck")[1] + .1
        grid = np.stack(np.meshgrid(*[np.arange(a, b, STEP) for a, b in zip(low, high)], indexing="ij"), -1).reshape(-1, 3)
        skin = cKDTree(body.pos)
        grid = grid[skin.query(grid)[0] < .17]
        grid = grid[(skin.query(grid)[0] < STEP * .6) | inside(body, grid)]
        was, flesh.STEP = flesh.STEP, STEP
        self.limb = self._limbs(grid)
        flesh.STEP = was
        self.at, self.pit = grid, self.pits(body)
        keep = ~np.isin(self.limb, (1, 2))
        for side, which in SIDES:
            # Past the elbow nothing is asked.
            t = along(grid, body.bone(side + "Arm"), body.bone(side + "ForeArm"))
            way = body.bone(side + "ForeArm") - body.bone(side + "Arm")
            past = (grid - body.bone(side + "ForeArm")) @ (way / np.linalg.norm(way))
            keep &= ~((self.limb == which) & (past > .05) & (t[0] >= 1))
        self.at, self.limb = self.at[keep], self.limb[keep]
        self._hold()
        self._link()

    @staticmethod
    def pits(body):
        """The deepest places where sleeve and shirt are one skin: [from the joint, seen along the hanging arm]."""
        limb, e, out = limb_of(body, body.pos, True), body.edges, []
        for side, which in SIDES:
            m = ((limb[e[:, 0]] == which) ^ (limb[e[:, 1]] == which)) & (limb[e] == 0).any(1)
            out.append(float(np.sort(body.pos[e[m]].mean(1)[:, 1])[:5].mean()))
        return out

    def _hold(self):
        b, x = self.body, self.at
        held, firm = np.full(len(x), -1), np.ones(len(x))
        chest, neck = b.at["Spine2"], b.bone("Neck")
        ring = np.hypot(x[:, 0] / .135, (x[:, 2] - b.bone("Spine2")[2] - .035) / .095)
        held[(self.limb == 0) & (ring < CORE) & (x[:, 1] < neck[1] - .045)] = chest
        held[(self.limb == 0) & (x[:, 1] < LOWEST + .03)] = chest
        held[(along(x, neck, b.bone("Head"))[1] < .05) & (x[:, 1] > neck[1] - .03) & (self.limb == 0)] = chest
        for side, which in SIDES:
            self._along(held, firm, side + "Shoulder", side + "Arm", 0, COLLAR, .02, .02, 0)
            self._along(held, firm, side + "Arm", side + "ForeArm", which, ARM, FREE, -.1, .6)
        self.held, self.firm = held, firm

    def _link(self):
        b, x = self.body, self.at
        pairs = cKDTree(x).query_pairs(STEP * 1.75, output_type="ndarray")
        i, j = pairs.T
        a, c = self.limb[i], self.limb[j]
        other = np.maximum(a, c)
        joint = np.stack([b.bone("Hips")] * 3 + [b.bone("LeftArm"), b.bone("RightArm")])[other]
        middle = (x[i] + x[j]) / 2
        one = ((a == 0) | (c == 0)) & (middle[:, 1] > np.where(other == 3, *self.pit)) & (np.linalg.norm(middle - joint, axis=1) < REACH)
        self.links = pairs[(a == c) | one]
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
        self.lone = np.bincount(np.r_[i, j], minlength=n) == 0


def carried(body, work):
    """Where each point of a skin goes in every settled pose. `work`: what shoulders.py settle wrote; `body`: that body, or
    a lighter or fuller one of the same man."""
    limb, x = limb_of(body, body.pos, True), work["at"]
    who, share = np.zeros((len(body.pos), 8), int), np.zeros((len(body.pos), 8))
    near = lambda side, which: (np.linalg.norm(x - body.bone(side + "Arm"), axis=1) < REACH + .01) & (x[:, 1] > work["pit"][which - 3] - .004)
    for g in (0, 3, 4):
        here = np.nonzero(limb == g)[0]
        allowed = work["limb"] == g
        for side, which in SIDES:
            if g == 0 or g == which:
                allowed |= near(side, which) & (work["limb"] == (which if g == 0 else 0))
        allowed = np.nonzero(allowed & ~work["lone"])[0]
        d, k = cKDTree(x[allowed]).query(body.pos[here], 8)
        w = np.exp(-(d / (STEP * 1.1)) ** 2) + 1e-9 / (d + 1e-3)
        who[here], share[here] = allowed[k], w / w.sum(1, keepdims=True)
    out = np.empty((len(work["p"]), len(body.pos), 3), "f4")
    for k, (p, r) in enumerate(zip(work["p"], work["r"])):
        moved = np.einsum("nkij,nkj->nki", r[who], body.pos[:, None] - x[who]) + p[who]
        out[k] = (moved * share[..., None]).sum(1)
    return out

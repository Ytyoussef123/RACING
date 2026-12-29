"""The bones' shares evened along the cut (3 cm), then hardly softened everywhere.  ->  weights.npz"""

import numpy as np
from scipy.sparse import coo_matrix, diags
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree
from men import WHO

s = np.load("step1r.npz")
t = np.load("step2.npz")
p, tri = s["pos"], s["tri"]
W = t["W"].copy()
cls = t["cls"]
wall = s["wall"]
names = list(t["names"])
E = np.unique(np.sort(np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]]), 1), axis=0)
w = 1 / np.maximum(5e-4, np.linalg.norm(p[E[:, 0]] - p[E[:, 1]], axis=1))
n = len(p)
A = coo_matrix((np.r_[w, w], (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), shape=(n, n)).tocsr()
deg = np.asarray(A.sum(1)).ravel()


def fill(W, free):
    i = np.nonzero(free)[0]
    k = np.nonzero(~free)[0]
    L = diags(deg) - A
    W[i] = splu(L[i][:, i].tocsc()).solve(-(L[i][:, k] @ W[k]))
    return W


way = cKDTree(p[wall > 0])  # the walls themselves
d = way.query(p)[0]
arm = np.isin(cls, (3, 4))
REACH = 0.03
free = (wall > 0) | ((d < REACH) & (p[:, 1] < 1.37) & (p[:, 1] > 1.2) & (np.abs(p[:, 0]) > 0.1))
W = fill(W, free)
print("evened", free.sum())


def soft(W, rounds):
    for _ in range(rounds):
        W = 0.5 * W + 0.5 * (A @ W) / deg[:, None]
    return W


W = soft(W, 8)


def melt(W, reach):
    """evened along the skin over about `reach` meters, whatever the size of his triangles"""
    q = p[tri]
    area = np.linalg.norm(np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), axis=1) / 2
    mass = np.bincount(tri.ravel(), np.repeat(area / 3, 3), n) + 1e-9
    r, c, v = [], [], []
    for k in range(3):
        a, b = q[:, (k + 1) % 3] - q[:, k], q[:, (k + 2) % 3] - q[:, k]
        cot = np.clip((a * b).sum(1) / np.maximum(1e-12, np.linalg.norm(np.cross(a, b), axis=1)), 0.02, 20) / 2
        i, j = tri[:, (k + 1) % 3], tri[:, (k + 2) % 3]
        r += [i, j]
        c += [j, i]
        v += [cot, cot]
    B = coo_matrix((np.concatenate(v), (np.concatenate(r), np.concatenate(c))), shape=(n, n)).tocsr()
    L = diags(np.asarray(B.sum(1)).ravel()) - B
    return splu((diags(mass) + reach**2 / 4 * L).tocsc()).solve(mass[:, None] * W)


if WHO:
    # Two steps in the shares of the light body, hidden by its large triangles, tore the collar of the full one when an arm
    # goes up: beside the neck the arm bone hands over to the shoulder, and everything is evened along the skin.
    at = {x: k for k, x in enumerate(names)}
    beside = np.clip((np.abs(p[:, 0]) - 0.08) / 0.07, 0, 1)
    beside = beside * beside * (3 - 2 * beside)
    keep = np.where(p[:, 1] > 1.5, beside, 1)
    keep = np.where((p[:, 1] > 1.46) & (p[:, 1] <= 1.5), 1 - (1 - beside) * (p[:, 1] - 1.46) / 0.04, keep)
    for side in ("Left", "Right"):
        a = W[:, at[side + "Arm"]] * (1 - keep)
        W[:, at[side + "Arm"]] -= a
        W[:, at[side + "Shoulder"]] += a
    near, far = melt(W, 0.012), melt(W, 0.045)
    h = np.clip((p[:, 1] - 1.47) / 0.04, 0, 1) * np.clip((1.66 - p[:, 1]) / 0.03, 0, 1) * np.clip((0.22 - np.abs(p[:, 0])) / 0.05, 0, 1)
    W = near + (far - near) * h[:, None]
    W = np.maximum(W, 0)
    W /= W.sum(1, keepdims=True)
np.savez("weights.npz", W=W)

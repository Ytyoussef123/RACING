"""The bones' shares evened along the cut (3 cm), then hardly softened everywhere.  ->  weights.npz"""

import numpy as np
from scipy.sparse import coo_matrix, diags
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree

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
np.savez("weights.npz", W=W)

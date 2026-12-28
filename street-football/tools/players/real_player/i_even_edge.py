"""The cut edge without its small teeth (hidden in the fold when the arm hangs).  ->  step1r.npz"""

import numpy as np
from scipy.sparse import coo_matrix, diags
from scipy.spatial import cKDTree

s = dict(np.load("step1c.npz"))
p, tri, wall = s["pos"].copy(), s["tri"], s["wall"]
E = np.unique(np.sort(np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]]), 1), axis=0)
n = len(p)
A = coo_matrix((np.ones(len(E) * 2), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), shape=(n, n)).tocsr()
A = diags(1 / np.asarray(A.sum(1)).ravel()) @ A
iswall = wall > 0
edge = np.zeros(n, bool)
m = iswall[E[:, 0]] != iswall[E[:, 1]]
edge[E[m].ravel()] = True
edge &= ~iswall
# how many steps from the cut line
step = np.where(edge | iswall, 0, 99)
for k in range(1, 5):
    step = np.minimum(step, np.where((A @ (step < k).astype(float)) > 0, k, 99))
far = cKDTree(p[edge]).query(p)[0]
w = np.where(iswall, np.where(far < 0.012, 1, 0.0), np.where(step <= 4, np.clip(1 - far / 0.012, 0, 1), 0))
q = p.copy()
for _ in range(40):
    q += 0.5 * w[:, None] * (A @ q - q)
    q += -0.51 * w[:, None] * (A @ q - q) * (1 if _ < 30 else 0)
d = np.linalg.norm(q - p, axis=1) * 1000
print("moved", (d > 0.05).sum(), "mean %.2f most %.1f mm" % (d[d > 0.05].mean(), d.max()))
f = np.cross(q[tri[:, 1]] - q[tri[:, 0]], q[tri[:, 2]] - q[tri[:, 0]])
g = np.zeros_like(q)
for k in range(3):
    np.add.at(g, tri[:, k], f)
g /= np.maximum(1e-12, np.linalg.norm(g, axis=1, keepdims=True))
m = (d > 0.05) | iswall
nr = s["nrm"].copy()
nr[m] = g[m]
s["pos"] = q
s["nrm"] = nr
np.savez("step1r.npz", **s)

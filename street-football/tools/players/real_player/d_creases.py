"""How much the skin folds at every edge: the crease between sleeve and shirt.  ->  edges.npz"""

import numpy as np

s = np.load("step1.npz")
p, t = s["pos"], s["tri"]


def fn(p, t):
    n = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
    return n / np.maximum(1e-15, np.linalg.norm(n, axis=1, keepdims=True))


F = fn(p, t)
e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
fa = np.tile(np.arange(len(t)), 3)
k = np.sort(e, 1)
o = np.lexsort(k.T)
k, fa = k[o], fa[o]
same = np.nonzero((k[1:] == k[:-1]).all(1))[0]
E = k[same]
a, b = fa[same], fa[same + 1]
print("edges", len(E), "open or odd", len(k) - 2 * len(same))
cen = p[t].mean(1)
bend = np.degrees(np.arccos(np.clip((F[a] * F[b]).sum(1), -1, 1))) * np.sign(((cen[b] - cen[a]) * F[a]).sum(1))  # + concave
np.savez("edges.npz", E=E, a=a, b=b, bend=bend)

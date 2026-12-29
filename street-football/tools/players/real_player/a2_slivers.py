"""Triangles as flat as a needle: the way they face means nothing and turns wildly when he bends, a dark dent on a plain back.
The long side of such a triangle turns over to the other corner of the one behind it: same points, same number.  -> real.npz"""

import numpy as np

d = dict(np.load("real.npz"))
p, t, uv, nr = d["co"].astype(float), d["tri"].copy(), d["uv"].copy(), d["nrm"].copy()


def shape(i, j, k):
    """widest corner (degrees) and way it faces"""
    a, b, c = p[i], p[j], p[k]
    e = [np.linalg.norm(c - b), np.linalg.norm(a - c), np.linalg.norm(b - a)]
    x = [(e[1] ** 2 + e[2] ** 2 - e[0] ** 2) / max(1e-20, 2 * e[1] * e[2]), (e[0] ** 2 + e[2] ** 2 - e[1] ** 2) / max(1e-20, 2 * e[0] * e[2]), (e[0] ** 2 + e[1] ** 2 - e[2] ** 2) / max(1e-20, 2 * e[0] * e[1])]
    n = np.cross(b - a, c - a)
    return np.degrees(np.arccos(np.clip(x, -1, 1))), n / max(1e-20, np.linalg.norm(n))


q = p[t]
e = np.stack([np.linalg.norm(q[:, (i + 1) % 3] - q[:, (i + 2) % 3], axis=1) for i in range(3)], 1)
cos = np.stack([(e[:, (i + 1) % 3] ** 2 + e[:, (i + 2) % 3] ** 2 - e[:, i] ** 2) / np.maximum(1e-20, 2 * e[:, (i + 1) % 3] * e[:, (i + 2) % 3]) for i in range(3)], 1)
wide = np.degrees(np.arccos(np.clip(cos, -1, 1))).max(1)
owner = {}
for f, x in enumerate(t.tolist()):
    for k in range(3):
        owner[(x[k], x[(k + 1) % 3])] = f
turned = 0
for limit in (178, 174, 170, 168, 168):
    for f in np.nonzero(wide > limit)[0]:
        ang, _ = shape(*t[f])
        if ang.max() <= limit:
            continue
        k = int(ang.argmax())
        a, b, c = (int(t[f, (k + s) % 3]) for s in range(3))
        ua, ub, uc = (uv[f, (k + s) % 3].copy() for s in range(3))
        na, nb, nc = (nr[f, (k + s) % 3].copy() for s in range(3))
        g = owner.get((c, b))
        if g is None or (a, a) == (g, g):
            continue
        m = [i for i in range(3) if t[g, i] not in (b, c)]
        if len(m) != 1:
            continue
        m = m[0]
        x, ux, nx = int(t[g, m]), uv[g, m].copy(), nr[g, m].copy()
        gb, gc = [uv[g, i] for i in range(3) if t[g, i] == b][0], [uv[g, i] for i in range(3) if t[g, i] == c][0]
        if x == a or max(abs(gb - ub).max(), abs(gc - uc).max()) > 1e-5 or (a, x) in owner or (x, a) in owner:
            continue
        old, way = shape(*t[g])
        s1, n1 = shape(a, b, x)
        s2, n2 = shape(a, x, c)
        if min(n1 @ way, n2 @ way) < 0.7 or max(s1.max(), s2.max()) >= max(ang.max(), old.max()):
            continue
        for y in ((a, b), (b, c), (c, a), (c, b), (b, x), (x, c)):
            owner.pop(y, None)
        t[f], uv[f], nr[f] = (a, b, x), (ua, ub, ux), (na, nb, nx)
        t[g], uv[g], nr[g] = (a, x, c), (ua, ux, uc), (na, nx, nc)
        for h, y in ((f, (a, b, x)), (g, (a, x, c))):
            for i in range(3):
                owner[(y[i], y[(i + 1) % 3])] = h
        wide[f], wide[g] = s1.max(), s2.max()
        turned += 1
print("sides turned over", turned, "still flatter than 175 degrees", int((wide > 175).sum()), "than 170", int((wide > 170).sum()))
d.update(tri=t, uv=uv, nrm=nr)
np.savez("real.npz", **d)

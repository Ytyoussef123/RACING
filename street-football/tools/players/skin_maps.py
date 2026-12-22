"""Paints the skin maps in the body's uv layout (the same for every body):
skin_detail.png: R shade (pores, folds), G lips, B eyebrows; skin_hair.png: R scalp hair, G beard."""
import os

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter

SIZE = 1024


def paint(h, folder):
    place, cavity, filled = bake(h)
    rng = np.random.default_rng(7)
    noise = lambda s: (lambda a: a / a.std())(gaussian_filter(rng.standard_normal((SIZE, SIZE)), s))
    x, y, z = np.abs(place[..., 0]), place[..., 1], place[..., 2]
    eye = h.eyes[0]
    lips = h.pos[h.groups["lips"] > .5]
    mouth_y, mouth_z = lips[:, 1].mean(), lips[:, 2].mean()
    step = lambda a, b, v: np.clip((v - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((v - a) / (b - a), 0, 1))
    front = step(-.045, -.02, z - eye[2])
    # Eyebrows: an arc over each eye, thinner outside, drawn as short hairs.
    dx = x - eye[0]
    arc = eye[1] + .0215 + .004 * np.cos(dx * 60) - .10 * np.clip(dx - .008, 0, 1)
    thick = np.where(dx > 0, .0046 - .07 * np.clip(dx, 0, .05), .0046)
    brow = np.exp(-((y - arc) / np.maximum(thick, .0015)) ** 2) * step(-.024, -.017, dx) * (1 - step(.022, .03, dx)) * front
    brow *= .8 + .2 * noise(1.0)
    # Scalp: soft edge on the hairline. Beard: jaw, chin and upper lip, around the mouth.
    line = h.hairline(place)
    above = step(-.004, .010, y - line + .0025 * noise(3))
    scalp = above * (y > h.joint["Neck"][1])
    jaw = step(.0, .03, mouth_y + .018 + .55 * np.clip(x - .035, 0, 1) - y) * step(-.095, -.05, z - mouth_z)
    lip_top = np.exp(-((y - mouth_y - .0165) / .006) ** 2) * (1 - step(.022, .03, x)) * front
    beard = np.maximum(jaw, lip_top) * step(-.055, -.035, y - mouth_y + .0) * (.75 + .25 * noise(1.2))
    lip = gaussian_filter(filled_group(h, "lips"), 1.2)
    beard *= 1 - np.clip(lip * 2, 0, 1)
    shade = .84 + cavity * .16 + .012 * noise(1.0) + .014 * noise(5) + .015 * noise(30)
    lash = np.exp(-(((x - eye[0]) / .017) ** 2 + ((y - eye[1]) / .0085) ** 2) ** 2) * front
    shade *= 1 - .22 * lash
    rgb = lambda *c: Image.fromarray((np.clip(np.stack(c, -1), 0, 1) * 255).astype("u1"))
    rgb(shade, lip, brow).save(os.path.join(folder, "skin_detail.png"))
    rgb(scalp, beard, beard * 0).save(os.path.join(folder, "skin_hair.png"))


def texels(h, values):
    """Spreads per-vertex values over the uv layout (body faces only)."""
    out = np.zeros((SIZE, SIZE, values.shape[1]))
    done = np.zeros((SIZE, SIZE), bool)
    body = h.groups["body"] > .5
    for f, uvs in zip(h.faces, h.face_uv):
        if not body[f].all():
            continue
        uv = np.array(uvs) * SIZE
        uv[:, 1] = SIZE - uv[:, 1]
        for tri in ((0, 1, 2), (0, 2, 3)) if len(f) == 4 else ((0, 1, 2),):
            a, b, c = uv[list(tri)]
            v = values[[f[i] for i in tri]]
            lo = np.maximum(np.floor(np.min([a, b, c], 0)).astype(int), 0)
            hi = np.minimum(np.ceil(np.max([a, b, c], 0)).astype(int), SIZE - 1)
            den = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
            if abs(den) < 1e-9:
                continue
            gx, gy = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
            px, py = gx + .5 - a[0], gy + .5 - a[1]
            s = (px * (c[1] - a[1]) - py * (c[0] - a[0])) / den
            t = (py * (b[0] - a[0]) - px * (b[1] - a[1])) / den
            ok = (s > -.02) & (t > -.02) & (s + t < 1.02)
            out[gy[ok], gx[ok]] = v[0] + s[ok, None] * (v[1] - v[0]) + t[ok, None] * (v[2] - v[0])
            done[gy[ok], gx[ok]] = True
    near = distance_transform_edt(~done, return_distances=False, return_indices=True)
    return out[near[0], near[1]], done


def bake(h):
    pairs = np.array([(a, b) for f in h.faces for a, b in zip(f, f[1:] + f[:1])])
    pairs = np.concatenate([pairs, pairs[:, ::-1]])
    total = np.zeros_like(h.pos)
    np.add.at(total, pairs[:, 0], h.pos[pairs[:, 1]])
    count = np.maximum(np.bincount(pairs[:, 0], minlength=len(h.pos)), 1)[:, None]
    n = np.zeros_like(h.pos)
    for f in h.faces:
        n[f] += np.cross(h.pos[f[1]] - h.pos[f[0]], h.pos[f[-1]] - h.pos[f[0]])
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    offset = total / count - h.pos
    size = np.maximum(np.linalg.norm(h.pos[pairs[:, 0]] - h.pos[pairs[:, 1]], axis=1), 1e-6)
    edge = np.bincount(pairs[:, 0], size, len(h.pos))[:, None] / count
    # -1 in a crease, +1 on a ridge.
    cavity = np.clip(-(offset * n).sum(1, keepdims=True) / np.maximum(edge, 1e-6) * 5, -1, .6)
    data, done = texels(h, np.concatenate([h.pos, cavity], 1))
    return data[..., :3], data[..., 3], done


def filled_group(h, name):
    return texels(h, h.groups[name][:, None])[0][..., 0]

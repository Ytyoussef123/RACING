"""Draws assets/art/players/bodies/kit_folds.png: how real shirts and real shorts fall, taken from the clothes of the
user's own men (man_N_real.glb with their relief pictures) and laid flat around the body, for the players in a team kit.
Red and green: slope of the cloth going around him and down (0.5 is flat), blue: height (0 in a fold, 1 on a ridge).
Rows: two shirts from the neck to the hem (across: once around him, his front in the middle), then two pairs of shorts
(across: once around the left leg, then around the right one, the outside of each in the middle of its half).
Read by assets/shaders/footballer.gdshader (on_cloth).

    python3 tools/players/kit_folds.py [out.png]   (from street-football/, needs numpy, scipy and Pillow; 40 seconds)"""
import json
import os
import struct
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
BODIES = os.path.join(HERE, "../../assets/art/players/bodies")
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(BODIES, "kit_folds.png")
WIDE, SHIRT, SHORTS = 1024, 640, 384
# whose clothes: man, regions, from and to (meters below the neck, UV2), how tall in the picture
ROWS = [("man_0", (3, 4), 0.03, 0.665, SHIRT), ("man_1", (3, 4), 0.045, 0.75, SHIRT),
    ("man_1", (6,), 0.72, 1.02, SHORTS), ("man_2", (6,), 0.73, 0.995, SHORTS)]
ROUND = (0.16, 0.1)  # how far the cloth is from the middle of the body, of a leg (m), about
MIDDLE = 0.015  # how far ahead of the middle of the bones the middle of his body is (m), as in the shader
KEEP = 0.045  # what is wider than this (m) is his body, not a fold
STEEP = 0.75  # the steepest slope in the picture (body.json cloth_fold_slope): steeper ones turn black under a floodlight


def read(path):
    data = open(path, "rb").read()
    n = struct.unpack("<I", data[12:16])[0]
    head, body = json.loads(data[20:20 + n]), data[28 + n:]

    def get(i):
        a = head["accessors"][i]
        v = head["bufferViews"][a["bufferView"]]
        kind = {5126: "f4", 5123: "u2", 5121: "u1", 5125: "u4"}[a["componentType"]]
        wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        return np.frombuffer(body, kind, a["count"] * wide, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, wide)

    part = head["meshes"][0]["primitives"][0]
    a = part["attributes"]
    return {k: get(a[k]).astype(np.float64) for k in ("POSITION", "NORMAL", "TEXCOORD_0", "TEXCOORD_1", "COLOR_0")}, get(part["indices"]).reshape(-1, 3).astype(int)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def lay_flat(man, regions, low, high, tall):
    m, tri = read(os.path.join(BODIES, man + "_real.glb"))
    relief = np.asarray(Image.open(os.path.join(BODIES, man + "_real_relief.png")).convert("RGB")).astype(np.float64) / 127.5 - 1
    region = np.round(m["COLOR_0"][:, 0] / 255 * 15)
    tri = tri[np.isin(region[tri], regions).all(1)]
    p, nor, uv, flat = m["POSITION"][tri], m["NORMAL"][tri], m["TEXCOORD_0"][tri], m["TEXCOORD_1"][tri]
    # which way his relief picture goes on each triangle, as footballer_photo.gdshader finds it
    e1, e2, d1, d2 = p[:, 1] - p[:, 0], p[:, 2] - p[:, 0], uv[:, 1] - uv[:, 0], uv[:, 2] - uv[:, 0]
    turn = np.sign(d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0])
    along = (e1 * d2[:, 1:] - e2 * d1[:, 1:]) * turn[:, None]
    # points all over the cloth, a few for each texel
    leg = regions == (6,)
    area = np.linalg.norm(np.cross(e1, e2), axis=1) / 2
    texel = ROUND[leg] * 2 * np.pi / (WIDE >> leg) * (high - low) / tall
    rng = np.random.default_rng(1)
    w = np.repeat(np.arange(len(tri)), np.ceil(area / texel * 6).astype(int) + 1)
    b = rng.random((len(w), 2))
    b = np.where(b.sum(1, keepdims=True) > 1, 1 - b, b)
    b = np.c_[1 - b.sum(1), b][:, :, None]
    q, n, u, at = (p[w] * b).sum(1), unit((nor[w] * b).sum(1)), (uv[w] * b).sum(1), (flat[w] * b).sum(1)
    t = unit(along[w] - n * (along[w] * n).sum(1, keepdims=True))
    h, wd = relief.shape[:2]
    s = ndimage.map_coordinates(relief[..., 0], [u[:, 1] * h - .5, u[:, 0] * wd - .5], order=1, mode="nearest"), \
        ndimage.map_coordinates(relief[..., 1], [u[:, 1] * h - .5, u[:, 0] * wd - .5], order=1, mode="nearest")
    n = unit(t * s[0][:, None] + np.cross(n, t) * s[1][:, None] + n * np.sqrt(np.maximum(0, 1 - s[0] ** 2 - s[1] ** 2))[:, None])
    x, ahead = q[:, 0], q[:, 2] - MIDDLE
    i = ((at[:, 1] - low) / (high - low) * tall).astype(int)
    keep = (i >= 0) & (i < tall)
    if leg:
        # around the middle of each leg, which stands farther out the lower it is
        side = np.where(x < 0, -1.0, 1.0)
        rows = np.arange(tall * 2 // 3, tall - 60, 8)
        mid = [np.mean(np.quantile(np.abs(x[keep & (np.abs(i - r) < 5)]), (0.02, 0.98))) for r in rows]
        x = x - side * np.polyval(np.polyfit(rows, mid, 1), i.clip(0, tall))
        print("   middle of the legs %.3f to %.3f m" % (mid[0], mid[-1]))
        angle = np.arctan2(x * side, ahead) - np.pi / 2  # 0 outside of the leg, + behind it, half a turn inside
        angle = (angle + np.pi) % (2 * np.pi) - np.pi
    else:
        angle = np.arctan2(x, ahead)
    far = np.hypot(x, ahead)
    out_of = np.c_[x, np.zeros(len(q)), ahead] / np.maximum(far, 1e-6)[:, None]
    around = np.c_[out_of[:, 2], np.zeros(len(q)), -out_of[:, 0]]
    face = np.maximum((n * out_of).sum(1), 0.25)
    slope = np.c_[-(n * around).sum(1) / face, n[:, 1] / face]
    keep &= (n * out_of).sum(1) > 0.1
    j = ((angle / (2 * np.pi) + 0.5) * WIDE).astype(int) % WIDE
    if leg:
        # the other leg turns the other way, so that both pictures go around him the same way
        half = angle * side / (2 * np.pi) + 0.5
        j = ((half + (side < 0)) * WIDE / 2).astype(int) % WIDE
    # only the outside of the cloth
    best = np.zeros((tall, WIDE))
    np.maximum.at(best, (i[keep], j[keep]), far[keep])
    keep[keep] = far[keep] > ndimage.maximum_filter(best, 5, mode=("nearest", "wrap"))[i[keep], j[keep]] - 0.02
    total, count = np.zeros((tall, WIDE, 2)), np.zeros((tall, WIDE))
    np.add.at(total, (i[keep], j[keep]), np.clip(slope[keep], -3, 3))
    np.add.at(count, (i[keep], j[keep]), 1)
    print(man, regions, "texels without cloth %.1f %%" % (100 * (count == 0).mean()))
    return total, count


def blur(a, down, across):
    return ndimage.gaussian_filter(a, (down, across), mode=("nearest", "wrap"))


def folds(total, count, low, high, tall, leg):
    step = np.array([(high - low) / tall, ROUND[leg] * 2 * np.pi / (WIDE >> leg)])  # meters in a texel: down, across
    out = np.zeros(total.shape)
    near, wide = blur(count, .7, .7) + 1e-6, None
    size = KEEP / step
    for k in range(2):
        fine = blur(total[..., k], .7, .7) / near
        weight = blur(count, *size) + 1e-6
        wide = blur(total[..., k], *size) / weight
        out[..., k] = fine - wide
    # calm toward the holes (his arms) and at the collar
    cloth = ndimage.binary_opening(ndimage.binary_closing(np.pad(near > 0.1, ((0, 0), (20, 20)), mode="wrap"), iterations=4), iterations=4)
    calm = np.clip(ndimage.distance_transform_edt(cloth)[:, 20:-20] * step[1] / 0.045, 0, 1)
    if not leg:
        calm *= np.clip((np.arange(tall)[:, None] * step[0] - 0.055) / 0.05, 0, 1)
        # under his arms the cloth of these men is made up (real_player/h_wall_cloth.py), its folds with it
        around = np.abs(np.abs(np.arange(WIDE) / WIDE - 0.5) * 360 - 90)
        calm *= np.maximum(np.clip((around - 30) / 25, 0, 1), np.clip((np.arange(tall)[:, None] * step[0] - 0.28) / 0.08, 0, 1))
    out *= (calm * calm * (3 - 2 * calm))[..., None]
    out /= np.sqrt(1 + (np.linalg.norm(out, axis=2, keepdims=True) / STEEP) ** 2)
    # the height that has these slopes (least squares, by its waves), mirrored under itself so that it need not repeat downward
    a = np.concatenate([out[..., 0], out[::-1, :, 0]])
    d = np.concatenate([out[..., 1], -out[::-1, :, 1]])
    fy, fx = np.fft.fftfreq(2 * tall, step[0])[:, None], np.fft.fftfreq(WIDE, step[1])[None]
    k = 2j * np.pi
    under = np.abs(k * fx) ** 2 + np.abs(k * fy) ** 2
    under[0, 0] = 1
    height = np.fft.ifft2((np.conj(k * fx) * np.fft.fft2(a) + np.conj(k * fy) * np.fft.fft2(d)) / under).real[:tall]
    height -= blur(height, *size)
    lo, hi = np.percentile(height, [2, 98])
    return out, np.clip((height - lo) / (hi - lo), 0, 1)


def main():
    parts = []
    for man, regions, low, high, tall in ROWS:
        slope, height = folds(*lay_flat(man, regions, low, high, tall), low, high, tall, regions == (6,))
        print("   slope 50, 90, 99 %%: %s" % np.percentile(np.abs(slope), [50, 90, 99]).round(2))
        parts.append(np.dstack([.5 + .5 * np.clip(slope / STEEP, -1, 1), height]))
    Image.fromarray((np.concatenate(parts) * 255 + .5).astype(np.uint8)).save(OUT)


if __name__ == "__main__":
    main()

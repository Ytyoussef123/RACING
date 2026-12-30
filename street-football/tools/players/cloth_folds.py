"""Folds that come and go with his movements (look only): cloth_folds.png, one tile that repeats, for every shirt and shorts.
  r, g: long soft folds of cloth that is pulled (they run down the picture): slope across them, height;
  b, a: short crossed ones of cloth that is pressed together (they run across the picture): slope down the picture, height.
0.5 is flat. The shader (cloth.gdshaderinc) shows more or less of each where ClothFolds says so.

  python3 -B tools/players/cloth_folds.py [out.png]      (needs numpy, pillow; the same picture each time)
"""
import os
import sys

import numpy as np
from PIL import Image

SIZE = 512
HERE = os.path.dirname(os.path.abspath(__file__))


def waves(rng, low, high, slant=1.0):
    """Noise that repeats, made of waves between `low` and `high` per tile. slant: how much longer it is down than across."""
    f = np.fft.fftfreq(SIZE, 1 / SIZE)
    fx, fy = np.meshgrid(f, f)
    way = np.hypot(fx, fy * slant)
    band = np.exp(-(np.log(np.maximum(way, 1e-3) / np.sqrt(low * high)) / np.log(high / low) * 2) ** 2)
    x = np.fft.ifft2(np.fft.fft2(rng.standard_normal((SIZE, SIZE))) * band).real
    return x / x.std()


def look(x, at_x, at_y):
    """The picture read between its pixels, going round its edges."""
    at_x, at_y = at_x % SIZE, at_y % SIZE
    i, j = at_x.astype(int), at_y.astype(int)
    u, v = at_x - i, at_y - j
    i2, j2 = (i + 1) % SIZE, (j + 1) % SIZE
    return (x[j, i] * (1 - u) + x[j, i2] * u) * (1 - v) + (x[j2, i] * (1 - u) + x[j2, i2] * u) * v


def drawn(x, angle, long):
    """Each point becomes the mean along the way of its fold (LIC): noise turns into folds with soft ends."""
    y0, x0 = np.mgrid[0:SIZE, 0:SIZE].astype(float)
    total, weight = x.copy(), np.ones_like(x)
    for side in (1, -1):
        px, py = x0.copy(), y0.copy()
        for k in range(1, long, 2):
            a = look(angle, px, py)
            px += side * 2 * np.sin(a)
            py += side * 2 * np.cos(a)
            w = np.cos(np.pi / 2 * k / long) ** 2
            total += w * look(x, px, py)
            weight += w
    total /= weight
    return total / total.std()


def crests(x, round_):
    """Round tops and narrow hollows, as cloth has: it can stretch over a fold, not between two."""
    h = -np.sqrt((x - .15) ** 2 + round_ ** 2)
    h -= h.mean()
    return h / h.std()


def slopes(h):
    f = np.fft.fftfreq(SIZE, 1 / SIZE)
    t = np.fft.fft2(h)
    # Too fine for a pixel of the phone: left out.
    t *= np.exp(-(np.hypot(*np.meshgrid(f, f)) / 90) ** 2)
    return (np.fft.ifft2(t).real, np.fft.ifft2(t * 2j * np.pi * f[None, :]).real, np.fft.ifft2(t * 2j * np.pi * f[:, None]).real)


def pack(x, most):
    return np.clip(.5 + x / most / 2, 0, 1)


def main(path):
    rng = np.random.default_rng(7)
    lean = .20 * waves(rng, 1, 3)
    pulled = crests(drawn(waves(rng, 4, 11, .5), lean, 150), .45)
    pulled += .45 * crests(drawn(waves(rng, 9, 20, .5), lean * 1.5, 90), .5)
    # Some places have more than others.
    pulled *= .75 + .3 * np.clip(waves(rng, 1, 3), -1.5, 1.5)
    turned = np.pi / 2
    one = drawn(waves(rng, 4, 11), turned + .30 + .18 * waves(rng, 1, 3), 120)
    two = drawn(waves(rng, 4, 11), turned - .30 + .18 * waves(rng, 1, 3), 120)
    pressed = crests(one + .8 * two, .6) + .3 * crests(drawn(waves(rng, 9, 20), turned + .25 * waves(rng, 1, 4), 70), .6)
    pressed *= .75 + .3 * np.clip(waves(rng, 1, 3), -1.5, 1.5)
    a, ax, _ = slopes(pulled / pulled.std())
    b, _, by = slopes(pressed / pressed.std())
    # The same steepness for all: 99 % of the slopes fit in the picture.
    print("steepest slopes per tile", np.quantile(np.abs(ax), .99).round(1), np.quantile(np.abs(by), .99).round(1))
    out = np.stack([pack(ax, np.quantile(np.abs(ax), .995)), pack(a, 2.6), pack(by, np.quantile(np.abs(by), .995)), pack(b, 2.6)], -1)
    Image.fromarray(np.round(out * 255).astype(np.uint8)).save(path)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "../../assets/art/players/bodies/cloth_folds.png"))

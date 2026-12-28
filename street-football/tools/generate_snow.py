"""Draws the pictures of the snow court (original work, no photos): assets/art/courts/snow_*.png, fir.png, chalet.png, planks.png.
Usage, from street-football/: python3 tools/generate_snow.py [court field fir chalet planks]   (needs numpy, pillow)"""
import math
import sys

import numpy as np
from PIL import Image, ImageDraw

COURTS = "assets/art/courts/"
# The court of data/courts/snow_peak.json (meters).
LENGTH, WIDTH = 42.0, 25.0


def gaussian_filter(a, size, mode="wrap"):
    """Soft blur of an image that repeats (size: one number, or one for each axis)."""
    down, along = size if isinstance(size, tuple) else (size, size)
    y, x = np.fft.fftfreq(a.shape[0])[:, None], np.fft.rfftfreq(a.shape[1])[None, :]
    keep = np.exp(-2 * math.pi ** 2 * ((y * down) ** 2 + (x * along) ** 2))
    return np.fft.irfft2(np.fft.rfft2(a) * keep, a.shape)


def noise(rng, size, shape, wrap=True):
    a = gaussian_filter(rng.standard_normal(shape), size, mode="wrap" if wrap else "reflect")
    return (a - a.mean()) / a.std()


def lit(height, strength):
    """Light from the far left on a height: 0.5 on flat snow, more on the slopes that face it."""
    gx = np.roll(height, -1, 1) - np.roll(height, 1, 1)
    gy = np.roll(height, -1, 0) - np.roll(height, 1, 0)
    return .5 + np.tanh((gx * .8 + gy * .6) * strength) * .5


def save(channels, name):
    a = np.stack(channels, -1)
    Image.fromarray((np.clip(a, 0, 1) * 255).astype("u1")).save(COURTS + name)


def court():
    """One picture over the whole pitch. r: light on the trodden snow (0.5 = flat), g: how hard the snow is
    trodden (it turns to blue ice)."""
    h, w = 1216, 2048
    m = w / LENGTH
    rng = np.random.default_rng(21)
    ground = .9 * noise(rng, 60, (h, w), False) + .5 * noise(rng, 20, (h, w), False) + .10 * noise(rng, 4, (h, w), False)
    dents = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(dents)
    trod = np.zeros((h, w), "f4")

    def place():
        # More play in the middle and before the goals.
        kind = rng.random()
        if kind < .45:
            return rng.normal(0, LENGTH * .2), rng.normal(0, WIDTH * .22)
        if kind < .7:
            return rng.choice([-1, 1]) * rng.normal(LENGTH * .5 - 3.5, 2.0), rng.normal(0, 2.8)
        return rng.uniform(-.5, .5) * LENGTH, rng.uniform(-.5, .5) * WIDTH

    for _ in range(120):
        x, y = place()
        way = rng.uniform(0, 2 * math.pi)
        turn = rng.normal(0, .06)
        for k in range(rng.integers(6, 22)):
            side = .13 if k % 2 else -.13
            px, py = x - math.sin(way) * side, y + math.cos(way) * side
            cx, cy = (px + LENGTH / 2) * m, (py + WIDTH / 2) * m
            deep = int(rng.uniform(50, 170))
            c, s = math.cos(way), math.sin(way)
            sole = [(cx + (c * u - s * v) * m, cy + (s * u + c * v) * m) for u, v in
                    ((-.15, -.045), (-.05, -.035), (.06, -.055), (.14, -.03), (.14, .03), (.06, .055), (-.05, .035), (-.15, .045))]
            d.polygon(sole, fill=deep)
            iy, ix = int(cy), int(cx)
            if 0 <= iy < h and 0 <= ix < w:
                trod[iy, ix] += 1
            step = rng.uniform(.62, 1.15)
            x, y, way = x + math.cos(way) * step, y + math.sin(way) * step, way + turn
    # Long slides.
    for _ in range(12):
        x, y = place()
        way, long = rng.uniform(0, 2 * math.pi), rng.uniform(1.2, 3.2)
        a, b = ((x + LENGTH / 2) * m, (y + WIDTH / 2) * m), ((x + math.cos(way) * long + LENGTH / 2) * m, (y + math.sin(way) * long + WIDTH / 2) * m)
        d.line([a, b], fill=60, width=int(rng.uniform(.16, .34) * m))
    holes = gaussian_filter(np.asarray(dents) / 255., 1.9)
    rims = np.clip(gaussian_filter(holes, 4.0) - holes * .6, 0, 1)
    height = ground * 2.6 + (rims * 1.6 - holes) * 5.0
    # Snow pushed against the walls.
    ex = np.minimum(np.arange(w), w - 1 - np.arange(w))[None, :] / m
    ey = np.minimum(np.arange(h), h - 1 - np.arange(h))[:, None] / m
    edge = np.minimum(np.broadcast_to(ex, (h, w)), np.broadcast_to(ey, (h, w)))
    height = height + 6.0 * np.exp(-(edge + .10 * noise(rng, 18, (h, w), False)) / .30)
    shade = lit(height, .55)
    hard = gaussian_filter(trod, 52)
    hard = np.clip(hard / np.percentile(hard, 97), 0, 1) * .75 + .16 * noise(rng, 26, (h, w), False) + .07 * noise(rng, 7, (h, w), False)
    hard = np.clip(hard, 0, 1) * .8 + holes * .35
    save([shade, hard, np.zeros_like(shade)], "snow_court.png")


def field():
    """Loose snow, repeats. r: light on it (0.5 = flat), g: fine grain, b: big soft patches."""
    rng = np.random.default_rng(5)
    s = (1024, 1024)
    height = 6 * noise(rng, 70, s) + 2.2 * noise(rng, 22, s) + .3 * noise(rng, 5, s)
    save([lit(height, .9), .5 + .17 * noise(rng, .8, s), .5 + .2 * noise(rng, 90, s)], "snow_field.png")


def fir():
    """A fir tree under snow, seen a little from above, on a clear ground."""
    big, w, h = 2, 512, 768
    rng = np.random.default_rng(8)
    im = Image.new("RGBA", (w * big, h * big), (24, 42, 52, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([w - 14, h * big - 130, w + 14, h * big - 10], fill=(46, 34, 32, 255))
    floors = 15
    for i in range(floors):
        part = i / (floors - 1)
        top = (h * big - 150) * (1 - part) + 60 * part
        reach = (w * .90) * (1 - part) ** .85 + 24
        twigs = int(46 * (1 - part) + 12)
        for layer in range(3):
            for k in rng.permutation(twigs):
                a = math.pi * (k + rng.uniform(-.4, .4)) / twigs
                x = math.cos(a) * reach * rng.uniform(.70, 1.04)
                drop = (.20 + .30 * math.sin(a)) * reach * .62 + layer * 10
                cx, cy = w, top - reach * .10
                ex, ey = cx + x, cy + drop + rng.uniform(-9, 9)
                n = 14
                tone = rng.uniform(.65, 1.15) * (.62 + .38 * part)
                green = tuple(int(v * tone) for v in (34, 70, 74))
                for j in range(n):
                    t = (j + 1) / n
                    px, py = cx + (ex - cx) * t, cy + (ey - cy) * t ** 1.4
                    r = (17 + 12 * (1 - part)) * (1 - .55 * t)
                    d.ellipse([px - r, py - r * .42, px + r, py + r * .75], fill=green + (255,))
                # Snow lies on the outer half of the branch.
                for j in range(6, n + 1):
                    t = j / n
                    if rng.random() < .24:
                        continue
                    px, py = cx + (ex - cx) * t, cy + (ey - cy) * t ** 1.4 - 8
                    r = (16 + 11 * (1 - part)) * (1 - .45 * t) * rng.uniform(.7, 1.1)
                    v = rng.uniform(.80, 1.0) * (.86 + .14 * (x < 0))
                    d.ellipse([px - r, py - r * .42, px + r, py + r * .40], fill=(int(226 * v), int(236 * v), int(250 * v), 255))
    d.ellipse([w - 16, 26, w + 16, 76], fill=(236, 242, 252, 255))
    im.resize((w, h), Image.LANCZOS).save(COURTS + "fir.png")


def chalet():
    """One floor of a wooden mountain house, 6 m x 3 m, repeats. Alpha: the glass of the windows."""
    w, h = 1024, 512
    rng = np.random.default_rng(4)
    im = Image.new("RGB", (w, h))
    glass = Image.new("L", (w, h), 0)
    d, g = ImageDraw.Draw(im), ImageDraw.Draw(glass)
    for row in range(12):
        y0, y1 = row * h / 12, (row + 1) * h / 12
        k = rng.uniform(.82, 1.08)
        for y in range(int(y0), int(y1)):
            t = (y - y0) / (y1 - y0)
            v = k * (.45 + .75 * math.sin(math.pi * min(1, t * .92 + .10)))
            d.line([0, y, w, y], fill=(int(84 * v), int(62 * v), int(52 * v)))
    grain = noise(rng, (.7, 26), (h, w))[..., None]
    im = Image.fromarray(np.clip(np.asarray(im) * (1 + .10 * grain), 0, 255).astype("u1"))
    d = ImageDraw.Draw(im)
    for x in (150, 662):
        for side in (x - 92, x + 218):
            d.rectangle([side, 116, side + 84, 372], fill=(40, 78, 120))
            for y in range(128, 366, 20):
                d.line([side + 8, y, side + 76, y], fill=(28, 56, 92), width=5)
        d.rectangle([x - 8, 108, x + 218, 380], fill=(224, 214, 200))
        for px in (x + 6, x + 111):
            for py in (122, 250):
                d.rectangle([px, py, px + 93, py + 116], fill=(236, 178, 96))
                g.rectangle([px, py, px + 93, py + 116], fill=255)
        d.rectangle([x - 22, 380, x + 232, 398], fill=(236, 242, 250))
    save([np.asarray(im)[..., i] / 255. for i in range(3)] + [1 - np.asarray(glass) / 255.], "chalet.png")


def planks():
    """The boards around the mountain pitch: 2 m x 0.9 m, repeats along."""
    w, h = 1024, 512
    rng = np.random.default_rng(14)
    a = np.zeros((h, w, 3))
    for row in range(4):
        y0, y1 = row * h // 4, (row + 1) * h // 4
        cut = rng.integers(200, 820)
        for x0, x1 in ((0, cut), (cut, w)):
            k = rng.uniform(.80, 1.12)
            a[y0:y1, x0:x1] = np.array([.34, .27, .24]) * k
            a[y0:y1, x0:x0 + 5] *= .35
            for x in (x0 + 22, x1 - 22):
                a[(y0 + y1) // 2 - 5:(y0 + y1) // 2 + 5, x - 5:x + 5] *= .4
        a[y0:y0 + 6] *= 1.35
        a[y1 - 8:y1] *= .30
    grain = noise(rng, (1.2, 40), (h, w)) * .10 + noise(rng, (5, 90), (h, w)) * .07
    save([a[..., i] * (1 + grain) for i in range(3)], "planks.png")


for draw in (court, field, fir, chalet, planks):
    if not sys.argv[1:] or draw.__name__ in sys.argv[1:]:
        draw()

"""Draws the game's own textures (original work, no photos): assets/art/courts, kit details, ball.
Usage, from street-football/: python3 tools/generate_textures.py   (needs numpy, scipy, pillow)"""
import math

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter

RNG = np.random.default_rng(3)
N = 1024
COURTS, PLAYERS = "assets/art/courts/", "assets/art/players/bodies/"


def noise(size, shape=(N, N)):
    a = gaussian_filter(RNG.standard_normal(shape), size, mode="wrap")
    return (a - a.mean()) / a.std()


def save(array, path):
    Image.fromarray((np.clip(array, 0, 1) * 255).astype("u1")).save(path)


def normal_map(height, strength):
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.stack([-gx, gy, np.ones_like(gx)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * .5 + .5


def ground():
    """Worn asphalt, nearly white: the court's color tints it."""
    grain = .55 * noise(.8) + .45 * noise(2.0)
    g = .80 + .045 * grain + .016 * noise(9) + .009 * noise(30)
    # A few soft stains.
    g -= .06 * np.clip(noise(16) - 2.0, 0, 1)
    save(np.stack([g, g * .995, g * .98], -1), COURTS + "ground.png")
    save(normal_map(grain, .35), COURTS + "ground_normal.png")


def brick():
    im = Image.new("RGB", (N, N), (150, 143, 134))
    top = Image.new("L", (N, N), 0)
    d, t = ImageDraw.Draw(im), ImageDraw.Draw(top)
    for row in range(16):
        for col in range(-1, 8):
            k = RNG.uniform(.72, 1.12)
            tone = tuple(int(v * k) for v in ((148, 74, 54), (132, 66, 50), (158, 88, 64))[RNG.integers(3)])
            x, y = col * 128 + (row % 2) * 64, row * 64
            for shift in (0, N):
                box = [x + 5 + shift, y + 5, x + 122 + shift, y + 58]
                d.rounded_rectangle(box, 5, fill=tone)
                t.rounded_rectangle(box, 5, fill=255)
    a = np.asarray(im) / 255 * (1 + .05 * noise(1.2) + .05 * noise(40))[..., None]
    save(a, COURTS + "brick.png")
    save(normal_map(gaussian_filter(np.asarray(top) / 255, 2, mode="wrap") * 3 + .12 * noise(1.5), .8), COURTS + "brick_normal.png")


def facade():
    """One floor and two windows of a brick street building, 6 m x 3 m, repeated over the walls."""
    a = np.asarray(Image.open(COURTS + "brick.png").resize((341, 341))) / 255
    wall = np.tile(a, (2, 3, 1))[:512, :1024]
    im = Image.fromarray((wall * 255).astype("u1"))
    d = ImageDraw.Draw(im)
    for x in (130, 640):
        d.rectangle([x - 14, 90, x + 268, 408], fill=(196, 188, 174))
        d.rectangle([x, 104, x + 254, 392], fill=(236, 233, 226))
        for px in (x + 10, x + 132):
            for py in (114, 254):
                for k in range(128):
                    s = k / 128
                    d.line([px, py + k, px + 112, py + k], fill=(int(74 - 34 * s), int(92 - 38 * s), int(112 - 42 * s)))
        d.rectangle([x - 26, 404, x + 280, 426], fill=(208, 200, 186))
    d.rectangle([0, 494, 1024, 511], fill=(176, 166, 150))
    im.save(COURTS + "facade.png")


def fence_and_net():
    im = Image.new("RGBA", (256, 256), (140, 146, 150, 0))
    d = ImageDraw.Draw(im)
    for k in range(-256, 513, 64):
        d.line([(k, 0), (k + 256, 256)], fill=(140, 146, 150, 255), width=7)
        d.line([(k + 256, 0), (k, 256)], fill=(118, 124, 128, 255), width=7)
    im.save(COURTS + "fence.png")
    im = Image.new("RGBA", (128, 128), (245, 245, 245, 0))
    d = ImageDraw.Draw(im)
    for k in (0, 64):
        d.rectangle([k, 0, k + 6, 127], fill=(245, 245, 245, 255))
        d.rectangle([0, k, 127, k + 6], fill=(245, 245, 245, 255))
    im.save(COURTS + "net.png")


def digits():
    """Shirt digits 0-9 in a row, block letters with cut corners."""
    w, h, t = 96, 160, 24
    strokes = {"a": (0, 0, w, t), "g": (0, (h - t) // 2, w, (h + t) // 2), "d": (0, h - t, w, h), "f": (0, 0, t, h // 2 + t // 2),
               "b": (w - t, 0, w, h // 2 + t // 2), "e": (0, h // 2 - t // 2, t, h), "c": (w - t, h // 2 - t // 2, w, h)}
    shapes = ["abcdef", "bc", "abged", "abgcd", "fgbc", "afgcd", "afgcde", "abc", "abcdefg", "abcdfg"]
    sheet = Image.new("L", (1280, 192), 0)
    for i, on in enumerate(shapes):
        one = Image.new("L", (w, h), 0)
        d = ImageDraw.Draw(one)
        for s in on:
            x0, y0, x1, y1 = strokes[s]
            d.rectangle([x0, y0, x1 - 1, y1 - 1], fill=255)
        if i == 1:
            d.polygon([(w - 60, 20), (w - 34, 0), (w - 24, 0), (w - 24, h), (w - 50, h), (w - 50, 40), (w - 60, 40)], fill=255)
            d.rectangle([w - 24, 0, w, h], fill=0)
        for x, y, dx, dy in ((0, 0, 1, 1), (w, 0, -1, 1), (0, h, 1, -1), (w, h, -1, -1)):
            d.polygon([(x, y), (x + dx * 15, y), (x, y + dy * 15)], fill=0)
        sheet.paste(one, (i * 128 + 16 + (12 if i == 1 else 0) - (0 if i != 1 else 5), 16))
    sheet.save(PLAYERS + "digits.png")


def folds():
    a = noise(1, (512, 512)) * 0
    for sx, sy, k in ((9, 34, .5), (22, 12, .4), (40, 40, .35)):
        b = gaussian_filter(RNG.standard_normal((512, 512)), (sy, sx), mode="wrap")
        a += k * b / b.std()
    weave = .012 * noise(.7, (512, 512))
    Image.fromarray((np.clip(.80 + .055 * a + weave, 0, 1) * 255).astype("u1")).save(PLAYERS + "folds.png")


def ball():
    """Classic 32-panel ball: panels of a truncated icosahedron."""
    g = (1 + 5 ** .5) / 2
    five = np.array([v for a in (-1, 1) for b in (-g, g) for v in ((0, a, b), (a, b, 0), (b, 0, a))], float)
    five /= np.linalg.norm(five, axis=1, keepdims=True)
    six = []
    for i in range(12):
        for j in range(i):
            for k in range(j):
                if min(five[i] @ five[j], five[i] @ five[k], five[j] @ five[k]) > .4:
                    c = five[i] + five[j] + five[k]
                    six.append(c / np.linalg.norm(c))
    six = np.array(six)
    h, w = 512, 1024
    lat, lon = np.meshgrid((np.arange(h) + .5) / h * math.pi, (np.arange(w) + .5) / w * 2 * math.pi, indexing="ij")
    d = np.stack([np.sin(lat) * np.sin(lon), np.cos(lat), np.sin(lat) * np.cos(lon)], -1)
    reach = np.concatenate([d @ five.T / .9393, d @ six.T / .9149], -1)
    order = np.sort(reach, -1)
    dark = reach.argmax(-1) < 12
    seam = np.clip((order[..., -1] - order[..., -2]) / .035, 0, 1)
    a = np.where(dark, .10, .93) * (.55 + .45 * seam) + .012 * noise(2, (h, w))
    save(np.stack([a, a, a * 1.01], -1), "assets/art/courts/ball.png")


for draw in (ground, brick, facade, fence_and_net, digits, folds, ball):
    draw()

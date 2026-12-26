"""Draws the game's own textures (original work, no photos): assets/art/courts, kit details, ball.
Usage, from street-football/: python3 tools/generate_textures.py [name...]   (needs numpy, scipy, pillow)"""
import math
import sys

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


def court_wear():
    """What years of play leave on a whole court (one image over all of it, multiplied with the ground):
    concrete slabs, repaired patches, tar, stains, shoe marks, a faded older marking. NEUTRAL leaves the
    ground as it is. A second image wears the painted lines."""
    h, w = 1216, 2048
    per_m = w / 42.0
    neutral = .84
    rng = np.random.default_rng(12)
    big = lambda s: (lambda a: (a - a.mean()) / a.std())(gaussian_filter(rng.standard_normal((h // 4, w // 4)), s / 4))
    up = lambda a: np.asarray(Image.fromarray(a.astype("f4")).resize((w, h), Image.BICUBIC))
    a = neutral + .022 * up(big(150)) + .026 * up(big(45)) + .012 * up(big(14))
    slab = [w / 7, h / 4]
    for i in range(7):
        for j in range(4):
            box = np.s_[int(j * slab[1]):int((j + 1) * slab[1]), int(i * slab[0]):int((i + 1) * slab[0])]
            a[box] += rng.uniform(-.045, .035)
    old = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(old)
    # A basketball key and arc from another time, under the football lines.
    for side in (0, 1):
        x = lambda m: (m if side == 0 else 42 - m) * per_m
        box = lambda cx, r: [x(cx) - r * per_m, h / 2 - r * per_m, x(cx) + r * per_m, h / 2 + r * per_m]
        d.ellipse(box(1.6, 6.7), outline=255, width=4)
        d.ellipse(box(5.8, 1.8), outline=255, width=4)
        d.rectangle(sorted([x(0), x(5.8)])[:1] + [h / 2 - 2.4 * per_m] + sorted([x(0), x(5.8)])[1:] + [h / 2 + 2.4 * per_m], outline=255, width=4)
    fade = np.clip(.5 + .5 * up(big(24)), 0, 1)
    a += .09 * np.asarray(old) / 255 * fade
    marks = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(marks)
    # Joints between the slabs, and tar run into a few long cracks.
    for i in range(1, 7):
        d.line([(i * slab[0], 0), (i * slab[0], h)], fill=120, width=2)
    for j in range(1, 4):
        d.line([(0, j * slab[1]), (w, j * slab[1])], fill=120, width=2)
    for _ in range(5):
        x0, y0, way = rng.uniform(0, w), rng.uniform(0, h), rng.uniform(0, math.pi)
        points = [(x0, y0)]
        for _ in range(int(rng.integers(8, 16))):
            way += rng.normal(0, .35)
            points.append((points[-1][0] + 26 * math.cos(way), points[-1][1] + 26 * math.sin(way)))
        d.line(points, fill=150, width=4, joint="curve")
    a -= .34 * gaussian_filter(np.asarray(marks) / 255, .8)
    # Repaired rectangles of fresher asphalt, sealed at the edge.
    for _ in range(7):
        x0, y0 = rng.uniform(.03, .9) * w, rng.uniform(.03, .85) * h
        bw, bh = rng.uniform(1.0, 3.2) * per_m, rng.uniform(.8, 2.2) * per_m
        patch = Image.new("L", (w, h), 0)
        ImageDraw.Draw(patch).rectangle([x0, y0, x0 + bw, y0 + bh], fill=255)
        soft = gaussian_filter(np.asarray(patch) / 255, 1)
        a -= soft * rng.uniform(.07, .13) + .5 * np.clip(soft * (1 - soft), 0, 1)
    # Stains: a dark heart, a paler ring where the water dried.
    yy, xx = np.mgrid[0:h, 0:w]
    ragged = up(big(12))
    for _ in range(26):
        cx, cy, r = rng.uniform(0, w), rng.uniform(0, h), rng.uniform(.2, 1.1) * per_m
        dist = np.hypot(xx - cx, (yy - cy) * rng.uniform(.8, 1.4)) / r + .16 * ragged
        a -= rng.uniform(.05, .13) * np.clip(1.15 - dist, 0, 1) ** .6
        a += .02 * np.exp(-((dist - 1.15) / .07) ** 2)
    # Shoe marks, most of them where people play: the middle and the goal areas.
    shoes = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(shoes)
    for _ in range(520):
        cx = rng.choice([.06, .5, .94]) * w + rng.normal(0, .09) * w
        cy = h / 2 + rng.normal(0, .19) * h
        r, a0 = rng.uniform(12, 60), rng.uniform(0, 360)
        d.arc([cx - r, cy - r, cx + r, cy + r], a0, a0 + rng.uniform(12, 50), fill=int(rng.uniform(60, 200)), width=int(rng.integers(2, 4)))
    a -= .13 * gaussian_filter(np.asarray(shoes) / 255, .9)
    save(np.stack([a, a * .995, a * .985], -1), COURTS + "court_wear.png")
    # Paint: scraped where people play, chipped everywhere.
    play = np.exp(-(((yy - h / 2) / (h * .3)) ** 2)) * .35
    chips = up(big(5)) + .7 * up(big(28)) + play
    line = 1 - .42 * np.clip((chips - .75) * 1.6, 0, 1)
    save(np.stack([line, line * .99, line * .97], -1), COURTS + "paint_wear.png")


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


def night():
    """Rainy night court: where the water stands (repeats), and the neon signs of the street in a row."""
    a = .6 * noise(22, (256, 256)) + .3 * noise(9, (256, 256)) + .15 * noise(3, (256, 256))
    save(.5 + a * .17, COURTS + "puddles.png")
    turn = lambda k, n, r: (.5 + r * math.sin(k * 2 * math.pi / n), .5 - r * math.cos(k * 2 * math.pi / n))
    signs = [
        [[turn(k, 48, .34) for k in range(49)], [turn(k, 5, .13) for k in range(6)]] + [[turn(k, 5, .13), turn(k, 5, .34)] for k in range(5)],
        [[(.58, .14), (.3, .54), (.48, .54), (.4, .86), (.7, .42), (.52, .42), (.58, .14)]],
        [[(.2, .72), (.16, .32), (.35, .52), (.5, .22), (.65, .52), (.84, .32), (.8, .72), (.2, .72)]],
        [[(.25, .2), (.5, .5), (.25, .8)], [(.5, .2), (.75, .5), (.5, .8)]],
    ]
    side, big = 128, 512
    row = []
    for lines in signs:
        im = Image.new("L", (big, big), 0)
        for line in lines:
            ImageDraw.Draw(im).line([(x * big, y * big) for x, y in line], fill=255, width=22, joint="curve")
        tube = np.asarray(im.resize((side, side), Image.LANCZOS)) / 255
        row.append(np.maximum(tube, gaussian_filter(tube, 5) * .9))
    save(np.concatenate(row, 1), COURTS + "signs.png")


for draw in (ground, court_wear, brick, facade, fence_and_net, digits, ball, night):
    if not sys.argv[1:] or draw.__name__ in sys.argv[1:]:
        draw()

"""Brings the shirt edge of the user's men (man_N.glb, laid by shirt_hem.py) back to where it is on their model files.

shirt_hem.py let it hang 3 cm over the shorts, smooth all around, to hide the line between the two. Seen beside the models
(audit of 2026-12-27) the shirts were 3 cm too long, stood 2 to 3 cm off the hips of the first man, had a plain band where
the model has folds, and showed between the legs of a man who crouches. Here the edge hangs OVERS below the line, and it
and the shorts just under it follow the surface of the model. Once per file.

  python3 -B tools/players/shirt_shorter.py <original.glb> <N>      (from street-football/)
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import body_parts  # noqa: E402
import shirt_hem as hem  # noqa: E402

# Meters: how far it hangs under the line between shirt and shorts, for each man (more on the first,
# whose skin has bright specks there); how far the clothes under it stay behind it.
OVERS, BEHIND = [0.018, 0.010, 0.007], 0.007
# The rows of the strip, from the shirt down to its edge, then its inside.
ROWS = [hem.ABOVE, hem.ABOVE * 0.8, hem.ABOVE * 0.5, hem.ABOVE * 0.25, 0.0, -hem.OVER * 0.5, -hem.OVER, -hem.OVER, 0.0]
EDGE, LOW = 4, 6
# Where the shorts of the model are read, under the line.
DEPTHS = np.array([0.012, 0.02, 0.03, 0.04, 0.05])


def main(original, n):
    over = OVERS[n]
    path = os.path.join(os.environ.get("BODIES", hem.BODIES), "man_%d.glb" % n)
    doc, blob = hem.read(path)
    mesh = doc["meshes"][0]
    if mesh["extras"].get("shorter"):
        raise SystemExit("%s: already done" % path)
    around = mesh["extras"]["hem"]
    slot = mesh["primitives"][0]["attributes"]
    data = {k: hem.array(doc, blob, slot[k]).astype(float) for k in ("POSITION", "COLOR_0", "JOINTS_0", "WEIGHTS_0")}
    pos, color = data["POSITION"], data["COLOR_0"]
    count = len(pos) - 4 * (len(ROWS) - 1) * around
    quad = np.arange(len(pos) - count) // 4
    corner = np.arange(len(pos) - count) % 4
    row = quad // around + (corner >= 2)
    column = (quad % around + ((corner == 1) | (corner == 2))) % around
    # One point for each row and column: the corners of two pieces are the same place.
    grid = np.zeros((len(ROWS), around, 3))
    grid[row, column] = pos[count:]
    body = pos[:count]
    region = np.round(color[:count, 0] / 17.0).astype(int)
    waist = np.isin(region, hem.SHIRT + (hem.SHORTS,)) & (np.abs(body[:, 1] - 0.93) < 0.06)
    middle = body[waist, 2].mean()
    way = grid[EDGE] - [0, 0, middle]
    angles = np.arctan2(way[:, 0], way[:, 2])
    line = grid[EDGE][:, 1]
    old = np.hypot(grid[:, :, 0], grid[:, :, 2] - middle)
    model, tri = body_parts.original(original, body_parts.men()[n]["lift"])
    trunk = hem.Trunk(model, tri, line.min() - 0.15, line.max() + 0.15)

    def skin(height, c):
        """How far out the model is there (not its arm, which hangs beside)."""
        hit = trunk.leave(height, angles[c], middle, old[EDGE, c] + 0.012)
        return hit[0] if hit else np.nan

    def ring_of(values):
        """All around, with no hole and no spike."""
        values = np.array(values)
        lost = np.isnan(values)
        values = np.interp(np.arange(around), np.nonzero(~lost)[0], values[~lost], period=around)
        return hem.smooth(np.median([np.roll(values, k) for k in (-3, -2, -1, 0, 1, 2, 3)], 0), 2)

    new_rows = np.array([h * over / hem.OVER if h < 0 else h for h in ROWS])
    # Under its edge it goes on as just above; the shorts of the model stay behind it.
    far = np.array([ring_of([skin(line[c] + max(h, 0.006), c) for c in range(around)]) for h in new_rows[:LOW + 1]])
    legs = np.array([ring_of([skin(line[c] - below, c) for c in range(around)]) for below in DEPTHS])
    far[EDGE:] = np.maximum(far[EDGE:], legs[0] + 0.002)
    # As it was where it comes out of the shirt, as the model from the next row on.
    blend = np.array([0.0, 0.6, 1, 1, 1, 1, 1])[:, None]
    reach = old.copy()
    reach[:LOW + 1] += (far - old[:LOW + 1]) * blend
    reach[LOW + 1] = reach[LOW] - hem.THICK
    reach[LOW + 2] = reach[EDGE] - hem.THICK
    for k in range(len(ROWS)):
        grid[k] = np.stack([np.sin(angles) * reach[k], line + new_rows[k], middle + np.cos(angles) * reach[k]], 1)
    pos[count:] = grid[row, column]

    # His own clothes: behind the strip where it hangs, on the surface of the model just below it.
    order = np.argsort(angles)
    ring = np.concatenate([angles[order], [angles[order][0] + 2 * np.pi]])
    at = lambda values, a: np.interp(np.where(a < ring[0], a + 2 * np.pi, a), ring, np.append(values[order], values[order][0]))
    here = np.arctan2(body[:, 0], body[:, 2] - middle)
    radius = np.hypot(body[:, 0], body[:, 2] - middle)
    above = body[:, 1] - at(line, here)
    names = [doc["nodes"][j]["name"] for j in doc["skins"][0]["joints"]]
    limb = np.array([any(w in x for w in ("Arm", "Hand", "Shoulder")) for x in names])
    arms = (data["WEIGHTS_0"][:count] * limb[data["JOINTS_0"][:count].astype(int)]).sum(1)
    cloth = (arms < 0.3) & (np.abs(body[:, 0]) < 0.26) & (radius > at(reach[LOW], here) - 0.05)
    out = radius.copy()
    heights = new_rows[:LOW + 1][::-1]
    table = np.stack([at(reach[k], here) for k in range(LOW, -1, -1)], 1)
    k = np.clip(np.searchsorted(heights, above) - 1, 0, LOW - 1)
    t = np.clip((above - heights[k]) / np.maximum(1e-6, heights[k + 1] - heights[k]), 0, 1)
    strip = table[np.arange(count), k] * (1 - t) + table[np.arange(count), k + 1] * t
    deep = BEHIND * np.clip((hem.ABOVE * 0.85 - above) / (hem.ABOVE * 0.4), 0, 1)
    under = cloth & (above > -over) & (above < hem.ABOVE * 0.85)
    out = np.where(under, np.minimum(out, strip - deep), out)
    # Under the old edge they had been laid 7 mm in: out again to the model.
    leg = np.stack([at(v, here) for v in legs], 1)
    j = np.clip(np.searchsorted(DEPTHS, -above) - 1, 0, 3)
    t = np.clip((-above - DEPTHS[j]) / (DEPTHS[j + 1] - DEPTHS[j]), 0, 1)
    there = leg[np.arange(count), j] * (1 - t) + leg[np.arange(count), j + 1] * t
    bare = cloth & (above <= -over) & (above > -0.05) & (np.abs(there - radius) < 0.012)
    step = np.clip((-above - over) / 0.006, 0, 1) * np.clip((above + 0.05) / 0.015, 0, 1)
    out = np.where(bare, radius + (there - radius) * step, out)
    body[:, 0] *= out / np.maximum(radius, 1e-6)
    body[:, 2] = middle + (body[:, 2] - middle) * out / np.maximum(radius, 1e-6)
    pos[:count] = body
    # The shade of the shorts goes up with the edge.
    dark = lambda below: 1 - hem.SHADE * np.clip((above + below + hem.SHADE_LONG) / hem.SHADE_LONG, 0, 1)
    shorts = (region == hem.SHORTS) & (np.abs(body[:, 0]) < 0.26)
    color[:count, 2] *= np.where(shorts, dark(over) / dark(hem.OVER), 1.0)
    mesh["extras"]["shorter"] = 1
    hem.write(path, doc, blob, {slot["POSITION"]: pos.astype(np.float32), slot["COLOR_0"]: np.clip(np.round(color), 0, 255).astype(np.uint8)})
    print("man_%d: edge %.0f mm up, strip %.0f to %.0f mm, clothes under it %.0f to %.0f mm" % (
        n, 1000 * (hem.OVER - over), 1000 * (reach - old).min(), 1000 * (reach - old).max(), 1000 * (out - radius).min(), 1000 * (out - radius).max()))


if __name__ == "__main__":
    main(sys.argv[1], int(sys.argv[2]))

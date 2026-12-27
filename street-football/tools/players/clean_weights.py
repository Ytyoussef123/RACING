"""Takes away the bones that must not pull a part of the body (man_N.glb).

The photographed men were modelled with their arms down and their legs close together, so their hands had taken a few
percent of the hips and a thigh or a shin a few percent of the other leg. Standing, nothing shows. With the arm over the
head, 10 percent of the hips keeps a hand 8 centimeters behind: thin wrists, flat fingers.

  python3 -B tools/players/clean_weights.py <man_N.glb> ...     (after flesh.py, before shirt_hem.py; may run twice)
"""
import sys

import numpy as np

from shirt_hem import array, read, write

ARM = ("ForeArm", "Hand")
NOT_ARM = ("Hips", "Spine", "Neck", "Head", "Leg", "Foot", "Toe")


def group(names, *keys):
    return np.array([any(k in n for k in keys) for n in names])


def clean(path):
    doc, blob = read(path)
    names = [doc["nodes"][j]["name"] for j in doc["skins"][0]["joints"]]
    new, said = {}, []
    for part in doc["meshes"][0]["primitives"]:
        slot = part["attributes"]
        bones, weights = array(doc, blob, slot["JOINTS_0"]), array(doc, blob, slot["WEIGHTS_0"])
        x = array(doc, blob, slot["POSITION"])[:, 0]
        held = weights.astype(float) / np.maximum(1e-6, weights.sum(1, keepdims=True))
        share = lambda g: (held * g[bones]).sum(1)
        hand = share(group(names, *ARM)) > 0.5
        out = hand[:, None] & group(names, *NOT_ARM)[bones]
        for side, other, sign in (("Left", "Right", 1), ("Right", "Left", -1)):
            legs = [group(names, *[s + k for k in ("UpLeg", "Leg", "Foot", "Toe")]) for s in (side, other)]
            # Not between the thighs, where the shorts are one piece.
            own = (share(legs[0]) > 0.75) & (x * sign > 0.035)
            out |= own[:, None] & legs[1][bones]
        lost = (held * out).sum(1)
        held[out] = 0.0
        held /= held.sum(1, keepdims=True)
        new[slot["WEIGHTS_0"]] = held.astype(weights.dtype)
        said.append("%d points, %.1f %% on average, %.0f %% at most" % ((lost > 0.002).sum(), 100 * lost[lost > 0.002].mean() if (lost > 0.002).any() else 0, 100 * lost.max()))
    write(path, doc, blob, new)
    print("%s: pulled by a bone of another part: %s" % (path.split("/")[-1], "; ".join(said)))


if __name__ == "__main__":
    for path in sys.argv[1:]:
        clean(path)

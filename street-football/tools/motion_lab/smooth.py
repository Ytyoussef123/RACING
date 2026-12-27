"""How naturally a filmed kick moves: python3 tools/motion_lab/smooth.py <dump.json> [case] [frames]
The dump comes from tests/kick_film.tscn -- dump=<file>. Per frame (1/60 s, 0: the ball leaves): height of the hips,
how fast the trunk, the head, the thighs and the arms turn (degrees a second), and how fast a foot on the ground slides.
Then the largest jolt (change of speed in one frame) of each part: a person does not go over about 25 m/s2 at the hips."""
import json
import sys

import numpy as np

PARTS = ["Hips", "Spine2", "Head", "LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "LeftArm", "RightArm", "LeftForeArm", "RightForeArm"]


def turned(a, b):
    return np.degrees(2 * np.arccos(np.clip(np.abs((a * b).sum(1)), 0, 1)))


def read(path, case=None):
    rows = json.load(open(path))
    names = list(dict.fromkeys(r["case"] for r in rows))
    case = case or names[0]
    rows = [r for r in rows if r["case"] == case]
    return case, np.array([r["frame"] for r in rows]), {k: np.array([r[k] for r in rows]) for k in rows[0] if k not in ("case", "frame")}


def main(path, case=None, table=""):
    case, f, d = read(path, case)
    here = (f >= -25) & (f <= 55)
    spin = {p: np.r_[0, turned(d[p][1:, 3:], d[p][:-1, 3:])] * 60 for p in PARTS}
    hips = d["Hips"][:, :3]
    lift = np.gradient(np.gradient(hips[:, 1], 1 / 60), 1 / 60)
    slide = np.zeros(len(f))
    for s in ("Left", "Right"):
        toe = d[s + "ToeBase"][:, :3]
        down = toe[:, 1] < toe[:, 1].min() + 0.02
        v = np.r_[0, np.linalg.norm(np.diff(toe[:, [0, 2]], axis=0), axis=1)] * 60
        slide = np.maximum(slide, np.where(down & np.r_[False, down[:-1]], v, 0))
    if table:
        print("frame hips  | " + " ".join("%5s" % p[:5] for p in PARTS) + " | slide")
        for i in np.nonzero(here)[0][::int(table)]:
            print("%4d  %.3f | " % (f[i], hips[i, 1]) + " ".join("%5.0f" % spin[p][i] for p in PARTS) + " | %.1f" % slide[i])
    print("%s: hips %.2f to %.2f m, up/down push most %.0f m/s2 at frame %d; foot on the ground slides %.2f m/s on average, %.1f most" % (
        case, hips[here, 1].min(), hips[here, 1].max(), np.abs(lift[here]).max(), f[here][np.abs(lift[here]).argmax()], slide[here].mean(), slide[here].max()))
    print("  largest jolt (degrees/s gained in a frame): " + ", ".join("%s %.0f@%d" % (p, np.abs(np.diff(spin[p]))[here[1:]].max(), f[1:][here[1:]][np.abs(np.diff(spin[p]))[here[1:]].argmax()]) for p in PARTS))


if __name__ == "__main__":
    main(*sys.argv[1:])

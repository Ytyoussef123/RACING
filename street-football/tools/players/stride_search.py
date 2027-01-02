"""Finds the strides of a recording that can be played again and again: from a landing of the left foot to a later one, he goes at the speed
and in the direction asked for, and the last picture is nearly the first. The numbers go into TAKES of loop_moves.py. From street-football/:

    python -I tools/players/stride_search.py <folder of the files> <file without .bvh> <slowest m/s> <fastest m/s> <way, degrees> [off]   (numpy)

way: degrees he goes from where he looks (0 ahead, 90 to his left, 180 backward), off: how far from it he may be (30). The best come first:
fit counts the limbs that end elsewhere, a turn of his body and a change of speed on the way. Files of 100STYLE are called Neutral_<way>.bvh
and need Neutral_ID.bvh (how he stands) beside them; any other file is taken for one of CMU's."""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import captured_moves  # noqa: E402
import glb_io  # noqa: E402
import mocap  # noqa: E402
import style_moves  # noqa: E402

LIMBS = ("LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "LeftArm", "RightArm", "Spine2", "Head")
STILL = .8       # m/s: a foot that goes slower stands
SHORTEST = .35   # s: of a stride
LONGEST = 1.5


def smooth(values, frames):
    bell = np.hanning((frames | 1) + 2)[1:-1]
    return np.convolve(np.pad(values, (frames | 1) // 2, mode="edge"), bell / bell.sum(), "valid")


def turn(degrees):
    return (degrees + 180) % 360 - 180


def read(folder, name, skeleton):
    """The recording, its turns on our skeleton, which of its joints are the hips."""
    path = os.path.join(folder, name + ".bvh")
    if not name.startswith("Neutral"):
        taken = mocap.Recording(path)
        return taken, taken.onto(skeleton), mocap.BONES["Hips"]
    stands = style_moves.Style(os.path.join(folder, "Neutral_ID.bvh")).standing(6.0, 26.0)
    taken = style_moves.Style(path)
    return taken, taken.onto(skeleton, stands), style_moves.JOINTS["Hips"]


def strides(folder, name, slowest, fastest, way, off):
    skeleton = glb_io.read_skeleton(captured_moves.PACK)
    joint = {bone: of[3] for bone, of in skeleton.items()}
    taken, turns, hips_joint = read(folder, name, skeleton)
    fps = taken.fps
    hips = taken.places[hips_joint]
    hips = hips * joint["Hips"][1] / np.percentile(hips[:, 1], 90)
    half = int(.5 * fps)
    speed = np.stack([smooth(np.gradient(hips[:, axis]) * fps, half) for axis in (0, 2)], 1)
    pace = np.linalg.norm(speed, axis=1)
    looks = (turns["Hips"] @ skeleton["Hips"][2].T)[:, :, 2]
    looks = np.degrees(np.arctan2(smooth(looks[:, 0], half), smooth(looks[:, 2], half)))
    goes = turn(np.degrees(np.arctan2(speed[:, 0], speed[:, 1])) - looks)
    places = mocap.play(turns, hips, skeleton, joint)
    foot = (places["LeftFoot"] + places["LeftToeBase"]) / 2
    still = smooth(np.linalg.norm(np.gradient(foot, axis=0), axis=1) * fps, int(.05 * fps)) < STILL
    lands = [i for i in range(1, len(still)) if still[i] and not still[i - 1]]
    limbs = np.stack([(np.swapaxes(turns["Hips"], 1, 2) @ turns[limb]).reshape(len(hips), 9) for limb in LIMBS if limb in turns], 1)
    last = len(hips) - 3
    found = []
    for a in lands:
        for b in lands:
            if not SHORTEST * fps < b - a < LONGEST * fps or b > last:
                continue
            mean = pace[a:b].mean()
            to = np.degrees(np.angle(np.exp(1j * np.radians(goes[a:b])).mean()))
            if not slowest <= mean <= fastest or abs(turn(to - way)) > off:
                continue
            uneven = pace[a:b].std() / mean
            turned = turn(looks[b] - looks[a])
            ends = np.abs(limbs[a] - limbs[b]).mean() + np.abs((limbs[a + 2] - limbs[a]) - (limbs[b + 2] - limbs[b])).mean()
            long = np.linalg.norm(hips[b, [0, 2]] - hips[a, [0, 2]])
            found.append((ends + abs(turned) / 200 + uneven * .1, a / fps, b / fps, mean, to, turned, uneven, long))
    return sorted(found)


def main():
    folder, name, slowest, fastest, way = sys.argv[1:6]
    off = float(sys.argv[6]) if len(sys.argv) > 6 else 30.0
    found = strides(folder, name, float(slowest), float(fastest), float(way), off)
    print(name, len(found), "strides")
    for stride in found[:8]:
        print("  fit %.3f  from %.2f to %.2f s  %.2f m/s  way %.0f  turned %.1f  uneven %.2f  long %.2f m" % stride)


if __name__ == "__main__":
    main()

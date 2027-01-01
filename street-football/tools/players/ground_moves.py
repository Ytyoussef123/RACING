"""Writes assets/art/players/motions/ground.glb: how a man sets off, stops and turns (Passage), each one a real person,
recorded: CMU Graphics Lab Motion Capture Database (mocap.cs.cmu.edu), free to use, BVH conversion by B. Hahne. From
street-football/, with the BVH files of TAKES in one folder:

    python -I tools/players/ground_moves.py <folder of the .bvh files> [name...]     (numpy)

A file of its own, as warm_up.glb. Unlike in the other files his hips go over the ground (x, z) as the person's did:
the game plays the movement by the meters he goes, not by the seconds, so a foot on the ground stands still at any speed.
from, to: the part of the recording (seconds). way: the seconds between which he goes straight ahead (+Z).
leans: how far his back may lean to the front (degrees), more than when he stands: a person who sets off bows 40 degrees,
our men stand up straight. down: the farthest he looks down (degrees). mirror: seen in a mirror.
soft: seconds over which the turns of the joints are smoothed (the markers tremble)."""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import captured_moves  # noqa: E402
import glb_io  # noqa: E402
import mocap  # noqa: E402
import warm_ups  # noqa: E402

OUT = os.path.join(HERE, "../../assets/art/players/motions/ground.glb")
STEP = 2  # one picture kept out of 2: 60 a second
TAKES = {
    # From standing to a run: the left foot first.
    "depart_course": {"take": "104_54", "from": .50, "to": 2.05, "way": (1.3, 2.0), "leans": 9, "down": 10},
    # From a run to standing: he brakes with three steps and stays upright.
    "arret_droit": {"take": "104_56", "from": .10, "to": 2.5, "way": (.1, .6), "leans": 7, "down": 10},
    "arret_souple": {"take": "104_57", "from": .05, "to": 2.6, "way": (.05, .5), "leans": 7, "down": 10},
    # Fast, and he wants to stand at once: low on his legs.
    "arret_vif": {"take": "127_05", "from": .02, "to": 2.7, "way": (.05, .5), "leans": 7, "down": 10},
}


def movement(folder, setup, skeleton, joint):
    """World turns, hips (m, on the ground from where he starts), pictures a second."""
    rec = mocap.Recording(os.path.join(folder, setup["take"] + ".bvh"))
    turns, fps = rec.onto(skeleton), rec.fps
    hips = rec.places["Hips"] * joint["Hips"][1] / rec.standing_hips()
    if setup.get("mirror"):
        flip = np.diag([-1.0, 1, 1])
        other = lambda b: b.replace("Left", "Right") if "Left" in b else b.replace("Right", "Left")
        rest = {b: skeleton[b][2] for b in turns}
        turns = {b: flip @ (turns[other(b)] @ rest[other(b)].T) @ flip @ rest[b] for b in turns}
        hips = hips @ flip
    a, b = (int(round(t * fps)) for t in setup["way"])
    ahead = hips[min(b, len(hips) - 1)] - hips[a]
    straight = mocap.axis_turn("Y", np.array(-np.degrees(np.arctan2(ahead[0], ahead[2]))))
    i, j = int(round(setup["from"] * fps)), min(len(hips), int(round(setup["to"] * fps)))
    turns = {k: (straight @ m)[i:j] for k, m in turns.items()}
    hips = (hips @ straight.T)[i:j]
    hips[:, [0, 2]] -= hips[0, [0, 2]]
    width = int(round(setup.get("soft", .015) * fps))
    for k, m in turns.items():
        q = captured_moves.smoothed(glb_io.matrix_quat(m), width)
        turns[k] = np.stack([glb_io.quat_matrix(v) for v in q])
    return turns, hips, fps


def landings(turns, hips, skeleton, joint, fps):
    """When each foot stands: (left or right, from, to, where it is ahead of his first place)."""
    places, out = mocap.play(turns, hips, skeleton, joint), []
    for side in ("Left", "Right"):
        foot = (places[side + "Foot"] + places[side + "ToeBase"]) / 2
        goes = np.linalg.norm(np.gradient(foot, axis=0), axis=1) * fps
        still = np.concatenate([[False], goes < 1.1, [False]])
        edges = np.flatnonzero(still[1:] != still[:-1])
        out += [(side, a / fps, b / fps, foot[(a + b) // 2, 2]) for a, b in zip(edges[::2], edges[1::2]) if b - a > .04 * fps]
    return sorted(out, key=lambda s: s[1])


def main(folder, names=()):
    skeleton = glb_io.read_skeleton(captured_moves.PACK)
    joint = {b: v[3] for b, v in skeleton.items()}
    if os.path.exists(OUT):
        os.remove(OUT)
    captured_moves.own_file(OUT)
    nodes = [n["name"].split("_", 1)[-1] for n in glb_io.read_doc(OUT)["nodes"]]
    for name, setup in TAKES.items():
        if names and name not in names:
            continue
        print(name)
        turns, hips, fps = movement(folder, setup, skeleton, joint)
        turns = warm_ups.upright(turns, skeleton, joint, setup["leans"])
        turns = warm_ups.knees_ahead(warm_ups.knees_bend(turns, skeleton), skeleton, fps)
        hips, low = warm_ups.grounded(turns, hips, skeleton, joint, fps)
        turns = warm_ups.head_up(turns, skeleton, setup["down"])
        keep, local = np.arange(0, len(hips), STEP), {}
        for b in turns:
            above = skeleton[b][0]
            local[nodes.index(b)] = glb_io.matrix_quat(((np.swapaxes(turns[above], 1, 2) if above in turns else np.eye(3)) @ turns[b])[keep])
        glb_io.add_movement(OUT, name, np.arange(len(keep)) * STEP / fps, local, hips[keep])
        print("    %.2f s, %.2f m ahead, %.2f m aside, hips %.2f to %.2f m (standing %.2f)" % (
            len(hips) / fps, hips[-1, 2], np.ptp(hips[:, 0]), hips[:, 1].min(), hips[:, 1].max(), joint["Hips"][1]))
        for side, a, b, at in landings(turns, hips, skeleton, joint, fps):
            print("    %-5s stands %.2f to %.2f s at %.2f m, his hips from %.2f to %.2f m" % (
                side, a, b, at, hips[int(a * fps), 2], hips[min(len(hips) - 1, int(b * fps)), 2]))
    print("%s: %d kB" % (os.path.basename(OUT), os.path.getsize(OUT) // 1024))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2:])

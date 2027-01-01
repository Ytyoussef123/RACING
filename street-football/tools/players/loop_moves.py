"""Writes assets/art/players/motions/ways.glb: how a man walks, and goes to the side or backward, one stride each, from recordings of a real
person: "The 100STYLE Dataset - Ian Mason" (ianxmason.com/100style, CC BY 4.0), the files the user sent; and how he runs, from the CMU Graphics
Lab Motion Capture Database (mocap.cs.cmu.edu), as in ground_moves.py ("cmu" in TAKES). From street-football/:

    python -I tools/players/loop_moves.py <folder of the 100STYLE files> <folder of the CMU files> [name...]     (numpy)

from, to: one stride (seconds), from a landing of the left foot to the next one: tools/players/stride_search.py finds the ones that close best.
way: degrees he goes from where he looks (+ to his left), for the numbers printed. What is left between the last picture and the first is
spread over the whole stride. He goes the same way in each part of the time (a person who steps to the side stops a little at each step:
the game does not, and a foot on the ground slid). The left foot lands at LANDS of the stride, as in human_gaits.py."""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import captured_moves  # noqa: E402
import glb_io  # noqa: E402
import ground_moves  # noqa: E402
import mocap  # noqa: E402
import style_moves  # noqa: E402
import warm_ups  # noqa: E402

OUT = os.path.join(HERE, "../../assets/art/players/motions/ways.glb")
LANDS = .255
FRAMES = 64
LEANS = 4.0
TAKES = {
    "marche_vraie": {"take": "FW", "from": 9.57, "to": 10.87, "way": 0},
    "cote_marche_gauche": {"take": "SW", "from": 10.05, "to": 11.22, "way": 90},
    "cote_marche_droite": {"take": "SW", "from": 28.92, "to": 30.08, "way": -90},
    "cote_trot_gauche": {"take": "SR", "from": 9.17, "to": 9.87, "way": 90},
    "cote_trot_droite": {"take": "SR", "from": 44.73, "to": 45.35, "way": -90},
    "arriere_marche": {"take": "BW", "from": 101.97, "to": 103.14, "way": 180},
    "arriere_trot": {"take": "BR", "from": 41.23, "to": 41.90, "way": 180},
    "course_vraie": {"cmu": "09_09", "from": .36, "to": 1.12, "way": 0, "leans": 6, "down": 6},
    "course_legere": {"cmu": "09_11", "from": .09, "to": .87, "way": 0, "leans": 6, "down": 6},
}


def power(q, share):
    """Each quaternion turned only by `share` of its turn."""
    q = np.where(q[:, 3:] < 0, -q, q)
    half = np.arccos(np.clip(q[:, 3], -1, 1))
    axis = q[:, :3] / np.maximum(1e-9, np.sin(half))[:, None]
    return np.concatenate([axis * np.sin(half * share)[:, None], np.cos(half * share)[:, None]], 1)


def times(a, b):
    """a after b, row by row."""
    x, y, z, w = a.T
    i, j, k, r = b.T
    return np.stack([w * i + x * r + y * k - z * j, w * j - x * k + y * r + z * i, w * k + x * j - y * i + z * r, w * r - x * i - y * j - z * k], 1)


def closed(local):
    """The row of turns with its last one brought to its first, the difference spread over all of it."""
    gap = times(local[:1], local[-1:] * [-1, -1, -1, 1])
    share = np.linspace(0, 1, len(local))
    return times(power(np.repeat(gap, len(local), 0), share), local)


def walked(folder, setup, skeleton, joint, recs):
    """World turns and hips of one stride, from the user's files; pictures a second."""
    for take in ("ID", setup["take"]):
        if take not in recs:
            recs[take] = style_moves.Style(os.path.join(folder, "Neutral_%s.bvh" % take))
    rec, stands = recs[setup["take"]], recs["ID"].standing(*style_moves.STANDS[1:])
    start, end = setup["from"], setup["to"] + 1 / rec.fps
    turns, hips, size = style_moves.on_him(rec, start, end, skeleton, joint, stands)
    turns = warm_ups.upright(turns, skeleton, joint, LEANS)
    return style_moves.feet_there(rec, start, end, turns, size, skeleton, joint)


def ran(folder, setup, skeleton, joint):
    """The same from a CMU recording."""
    turns, hips, fps = ground_moves.movement(folder, {"take": setup["cmu"], "from": setup["from"], "to": setup["to"] + .0084, "way": (setup["from"], setup["to"])}, skeleton, joint)
    turns = warm_ups.upright(turns, skeleton, joint, setup["leans"])
    turns = warm_ups.knees_ahead(warm_ups.knees_bend(turns, skeleton), skeleton, fps)
    hips, _ = warm_ups.grounded(turns, hips, skeleton, joint, fps)
    return warm_ups.head_up(turns, skeleton, setup["down"]), hips


def main(folder, cmu, names=()):
    skeleton = glb_io.read_skeleton(captured_moves.PACK)
    joint = {b: v[3] for b, v in skeleton.items()}
    if os.path.exists(OUT):
        os.remove(OUT)
    captured_moves.own_file(OUT)
    nodes = [n["name"].split("_", 1)[-1] for n in glb_io.read_doc(OUT)["nodes"]]
    recs = {}
    for name, setup in TAKES.items():
        if names and name not in names:
            continue
        turns, hips = ran(cmu, setup, skeleton, joint) if "cmu" in setup else walked(folder, setup, skeleton, joint, recs)
        # Straight on: his hips look the same way at both ends, and on the average to +Z.
        look = (turns["Hips"] @ skeleton["Hips"][2].T)[:, :, 2]
        yaw = np.unwrap(np.arctan2(look[:, 0], look[:, 2]))
        spin = -np.degrees(yaw.mean() + np.linspace(-.5, .5, len(yaw)) * (yaw[-1] - yaw[0]))
        turns = {b: mocap.axis_turn("Y", spin) @ m for b, m in turns.items()}
        # Meters first, then seconds: in each part of the stride he goes as far.
        line = hips[-1] - hips[0]
        line[1] = 0
        far = np.linalg.norm(line)
        goes = (hips - hips[0]) @ (line / far)
        goes = np.maximum.accumulate(goes) + np.linspace(0, 1e-4, len(goes))
        even = np.interp(np.linspace(0, goes[-1], FRAMES + 1), goes, np.arange(len(goes)))
        even = .7 * even + .3 * np.linspace(0, len(goes) - 1, FRAMES + 1)
        near, part = np.minimum(even.astype(int), len(goes) - 2), even - np.minimum(even.astype(int), len(goes) - 2)
        height = np.interp(even, np.arange(len(hips)), hips[:, 1])
        height -= np.linspace(0, height[-1] - height[0], FRAMES + 1)
        local = {}
        for b in turns:
            above = skeleton[b][0]
            q = glb_io.matrix_quat((np.swapaxes(turns[above], 1, 2) if above in turns else np.eye(3)) @ turns[b])
            q = warm_ups.mixed(q[near], q[near + 1], part)
            q = closed(q)[:-1]
            q = np.roll(q, int(round(LANDS * FRAMES)), 0)
            q = np.concatenate([q, q[:1]])
            for i in range(1, len(q)):
                if q[i] @ q[i - 1] < 0:
                    q[i] = -q[i]
            local[nodes.index(b)] = q
        height = np.roll(height[:-1], int(round(LANDS * FRAMES)))
        height = np.append(height, height[0])
        seconds = setup["to"] - setup["from"]
        place = np.stack([0 * height, height, 0 * height], 1)
        glb_io.add_movement(OUT, name, np.arange(FRAMES + 1) * seconds / FRAMES, local, place)
        print("%-20s %.2f s, one stride %.2f m at %.2f m/s, hips %.2f to %.2f m (standing %.2f)" % (
            name, seconds, far, far / seconds, height.min(), height.max(), joint["Hips"][1]))
    print("%s: %d kB" % (os.path.basename(OUT), os.path.getsize(OUT) // 1024))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3:])

"""The user's passes to the side (2026-12-28): six Mixamo files "Soccer Pass" made on his detailed player with the Direction
slider, put in assets/art/players/motions/motions.glb as four passes of the right foot, from straight ahead to 55 degrees
across his body, and for each the pose in which he waits while PASS is held:

    python3 tools/players/side_passes.py <straight.fbx> <20.fbx> <40.fbx> <55.fbx>     (needs bpy, see fbx_takes.py)

The files, by the way the foot goes at the ball: Soccer Pass 7 (left foot, straight), 2 (right, 22 degrees; 6 is its mirror
but for 3 degrees), 5 (left, 38), 3 (right, 55; 4 is its mirror). The left ones are mirrored here, and the game mirrors
them all for the left foot. Every picture is as in the file; ModelBody mixes two neighbours for the ways in between.
Prints the numbers of animation.json -> side_pass: where the ball, the standing foot and the hips are at the strike, from where
he started (m, on the skeleton of the movements), + to his left and + ahead."""
import sys

import numpy as np

import captured_moves as cm
import glb_io

WAYS = (0, 20, 40, 55)
# From the middle of the foot to the center of the ball, along its way.
FOOT_TO_BALL = .13
# The pose he waits in: so long before the ball (s), the trunk going there and back between two moments of the file.
WAITS, SWAYS = .142, (.155, .13)
BEHIND = .09
LEGS = ("UpLeg", "Leg", "Foot", "ToeBase")


def skeleton():
    """The bones of the movements, parents first."""
    pack, out = glb_io.read_skeleton(cm.PACK), {}
    while len(out) < len(pack):
        out.update({b: v for b, v in pack.items() if b not in out and (v[0] is None or v[0] in out)})
    return out


def joints(pack, turns, hips, f):
    """Where every bone is and how it is turned (world), at picture f."""
    turn, place = {}, {}
    for b in pack:
        parent = pack[b][0]
        own = glb_io.quat_matrix(turns[b][f]) if b in turns else None
        if parent not in turn:
            turn[b] = own if own is not None else pack[b][2]
            place[b] = np.array(hips[f], float)
        else:
            local = own if own is not None else pack[parent][2].T @ pack[b][2]
            turn[b] = turn[parent] @ local
            place[b] = place[parent] + turn[parent] @ (pack[parent][2].T @ (pack[b][3] - pack[parent][3]))
    return turn, place


def between(a, b):
    """The turn that brings direction a on direction b."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), a @ b
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)


def toe_down(pack, turn, place, way, side="Right"):
    """The leg that waits behind: the same, but its toes are on the ground, a little farther back from the ball (`way`)."""
    hip, knee, foot, toe = (side + b for b in LEGS)
    goal = place[foot] - [way[0] * BEHIND, place[toe][1] - pack[toe][3][1], way[1] * BEHIND]
    a, b = np.linalg.norm(place[knee] - place[hip]), np.linalg.norm(place[foot] - place[knee])
    way = goal - place[hip]
    far = min(np.linalg.norm(way), (a + b) * .998)
    way /= np.linalg.norm(way)
    along = (a * a + far * far - b * b) / (2 * far)
    out = (place[knee] - place[hip]) - way * ((place[knee] - place[hip]) @ way)
    new_knee = place[hip] + way * along + out / np.linalg.norm(out) * np.sqrt(max(0, a * a - along * along))
    turn = dict(turn)
    turn[hip] = between(place[knee] - place[hip], new_knee - place[hip]) @ turn[hip]
    turn[knee] = between(place[foot] - place[knee], place[hip] + way * far - new_knee) @ turn[knee]
    return turn


def main(paths):
    pack = skeleton()
    doc = [n["name"].split("_", 1)[-1] for n in glb_io.read_doc(cm.OUT)["nodes"]]
    for path, way in zip(paths, WAYS):
        name = "passe_cote_%d" % way
        take = cm.TAKES[name]
        times, turns, hips = cm.movement(path, take)
        glb_io.add_movement(cm.OUT, name, times, {doc.index(b): q for b, q in turns.items() if b in doc}, hips)
        f = int(round(take["contact"] * cm.FPS))
        around = [joints(pack, turns, hips, f + k)[1] for k in (-1, 1)]
        goes = sum((around[1]["Right" + b] - around[0]["Right" + b])[[0, 2]] for b in ("Foot", "ToeBase"))
        turn, place = joints(pack, turns, hips, f)
        middle = {s: (place[s + "Foot"] + place[s + "ToeBase"])[[0, 2]] / 2 for s in ("Left", "Right")}
        ball = middle["Right"] + goes / np.linalg.norm(goes) * FOOT_TO_BALL
        stands = (place["LeftToeBase"] - place["LeftFoot"])[[0, 2]]
        print('{"clip": "pass_side_%d", "degrees": %.1f, "speed": %.1f, "ball": [%.3f, %.3f], "stand": [%.3f, %.3f], "stand_degrees": %.0f}' % (
            way, np.degrees(np.arctan2(*goes)), np.linalg.norm(goes) * cm.FPS / 4, *ball, *middle["Left"], np.degrees(np.arctan2(*stands))))
        # The pose he waits in.
        rows, places = [], []
        w = int(round((take["contact"] - WAITS) * cm.FPS))
        base, at = joints(pack, turns, hips, w)
        base = toe_down(pack, base, at, goes / np.linalg.norm(goes))
        for before in SWAYS:
            there, _ = joints(pack, turns, hips, int(round((take["contact"] - before) * cm.FPS)))
            rows.append({b: base[b] if any(part in b for part in LEGS) or b == "Hips" else there[b] for b in turns})
            places.append(hips[w])
        local = {b: glb_io.matrix_quat(np.stack([r[b] if pack[b][0] not in r else r[pack[b][0]].T @ r[b] for r in rows])) for b in turns}
        glb_io.add_movement(cm.OUT, "passe_cote_prete_%d" % way, np.array([0., 1.]), {doc.index(b): q for b, q in local.items() if b in doc}, np.array(places))


if __name__ == "__main__":
    main(sys.argv[1:])

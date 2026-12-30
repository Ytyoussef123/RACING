"""The back-heel of the playmaker (BackHeel), posed moment by moment (right foot) and put in its own file,
assets/art/players/motions/back_heel.glb:

    python3 tools/players/back_heel.py      (needs numpy)

How people do it: the other foot lands beside the ball, a little in front of it; the leg that kicks comes forward over the
ball with a bent knee, its foot goes past it, then the knee closes and the heel strikes the front of the ball. The leg goes
on up behind him, and he steps out of it. The body stays upright over the standing foot the whole time, the arms go
against the legs. 0 is the ball, CONTACT seconds from the start.

A body looks along +Z, his left is +X, the ground is y = 0. Feet and hips are placed on the ground he crosses, from where he
started (as in the files of the user's own passes, SidePass). Meters, degrees, seconds. Prints the numbers of
data/config/animation.json (side_pass.heel) and body.json."""
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import chest_control  # noqa: E402
import glb_io  # noqa: E402
import keyed_moves  # noqa: E402
import mocap  # noqa: E402

PACK = os.path.join(HERE, "../../assets/art/players/motionforge/mouvements.glb")
OUT = os.path.join(HERE, "../../assets/art/players/motions/back_heel.glb")
NAME = "talonnade"
CONTACT, STEP = .4, 4
BALL = [-.05, .48]
KEYS = {
    "time": [-.40, -.30, -.22, -.15, -.09, -.04, 0, .05, .11, .18, .27, .37, .48, .62, .80],
    "hips": [[0, .985, 0], [.01, .965, .05], [.03, .945, .12], [.06, .94, .19], [.08, .94, .25], [.09, .94, .29], [.09, .94, .31], [.09, .945, .32],
             [.09, .955, .32], [.08, .965, .31], [.07, .965, .28], [.04, .96, .23], [.02, .96, .16], [.01, .975, .07], [0, .985, 0]],
    # Turned to his left, leaning ahead, leaning to his left: the hips go with the leg that comes forward, then back with it.
    "pelvis": [[0, 2, 0], [-4, 2, 1], [-2, 1, 3], [6, 0, 4], [11, -1, 4], [10, -1, 4], [5, 0, 4], [-3, 2, 4], [-8, 5, 4], [-9, 6, 3], [-6, 5, 2],
               [-3, 4, 1], [0, 3, 0], [0, 2, 0], [0, 2, 0]],
    "chest": [[0, 4, 0], [3, 4, 0], [2, 4, 1], [-3, 3, 2], [-7, 2, 2], [-7, 2, 2], [-3, 3, 2], [4, 4, 2], [8, 5, 1], [9, 6, 1], [6, 6, 0], [3, 5, 0],
              [0, 5, 0], [0, 4, 0], [0, 4, 0]],
    # The standing foot: a step beside the ball, on its heel first, flat until he takes his weight back.
    "left_foot": [[.11, .10, .02], [.13, .16, .18], [.15, .14, .37], [.15, .095, .42], [.15, .09, .42], [.15, .09, .42], [.15, .09, .42],
                  [.15, .09, .42], [.15, .09, .42], [.15, .09, .42], [.15, .09, .42], [.15, .10, .41], [.14, .15, .30], [.12, .10, .06], [.11, .09, .02]],
    "left_knee": [[.1, 1], [.1, 1], [.1, 1], [.1, 1], [.1, 1], [.1, 1], [.1, 1], [.1, 1], [.1, 1], [.1, 1], [.1, 1], [.1, 1], [.1, 1], [.1, 1], [.1, 1]],
    "left_turn": [[6, 10, 0], [6, 14, 0], [6, -10, 0], [6, -4, 0], [6, 0, 0], [6, 0, 0], [6, 0, 0], [6, 0, 0], [6, 0, 0], [6, 0, 0], [6, 4, 0], [6, 14, 0],
                  [6, 16, 0], [6, 0, 0], [6, 0, 0]],
    # Over the ball with a bent knee and past it, toes up; the heel comes back through it and up behind him.
    "right_foot": [[-.11, .09, -.06], [-.11, .12, -.10], [-.13, .27, -.02], [-.14, .37, .24], [-.12, .36, .56], [-.07, .23, .75], [-.05, .13, .66],
                   [-.06, .15, .38], [-.08, .30, .06], [-.09, .42, -.12], [-.10, .34, -.16], [-.11, .18, -.10], [-.11, .10, -.03], [-.11, .09, 0],
                   [-.11, .09, 0]],
    "right_knee": [[-.1, 1], [-.1, 1], [-.12, 1], [-.12, 1], [-.1, 1], [-.08, 1], [-.08, 1], [-.08, 1], [-.1, 1], [-.1, 1], [-.1, 1], [-.1, 1], [-.1, 1],
                   [-.1, 1], [-.1, 1]],
    "right_turn": [[-8, 8, 0], [-8, 34, 0], [-6, 44, 0], [-2, 22, 0], [0, -4, 0], [0, -20, 0], [0, -18, 0], [-2, 10, 0], [-4, 48, 0], [-6, 70, 0],
                   [-6, 62, 0], [-8, 36, 0], [-8, 10, 0], [-8, 0, 0], [-8, 0, 0]],
    "left_arm": [[.26, -.95, .02], [.34, -.90, -.22], [.40, -.88, -.18], [.48, -.82, .10], [.56, -.74, .32], [.60, -.70, .36], [.62, -.72, .26],
                 [.62, -.76, .02], [.58, -.78, -.18], [.52, -.82, -.24], [.42, -.88, -.20], [.34, -.92, -.10], [.28, -.95, 0], [.25, -.96, .02], [.25, -.96, .02]],
    "left_fore": [[.02, -.7, .7], [.1, -.6, .78], [.12, -.5, .85], [.10, -.36, .92], [.06, -.25, .96], [.06, -.24, .96], [.10, -.32, .93], [.16, -.45, .88],
                  [.18, -.55, .81], [.16, -.6, .78], [.10, -.62, .78], [.06, -.68, .73], [.02, -.75, .66], [.02, -.85, .5], [.02, -.9, .4]],
    "right_arm": [[-.26, -.95, .02], [-.34, -.90, .24], [-.42, -.88, .18], [-.52, -.82, -.12], [-.60, -.74, -.32], [-.64, -.70, -.34], [-.64, -.72, -.22],
                  [-.60, -.76, .06], [-.54, -.78, .28], [-.48, -.80, .34], [-.40, -.86, .26], [-.34, -.91, .12], [-.28, -.95, .04], [-.25, -.96, .02],
                  [-.25, -.96, .02]],
    "right_fore": [[-.02, -.7, .7], [-.04, -.45, .89], [-.08, -.45, .89], [-.18, -.55, .81], [-.24, -.62, .75], [-.24, -.62, .75], [-.20, -.55, .81],
                   [-.12, -.42, .90], [-.04, -.32, .95], [-.02, -.32, .95], [-.02, -.42, .91], [-.02, -.55, .83], [-.02, -.72, .69], [-.02, -.85, .5],
                   [-.02, -.9, .4]],
}


def main():
    skeleton = glb_io.read_skeleton(PACK)
    joint = {b: v[3] for b, v in skeleton.items()}
    keys = {**KEYS, "time": [t + CONTACT for t in KEYS["time"]]}
    at = np.arange(0, keys["time"][-1] + 1e-6, 1 / keyed_moves.FPS)
    turns, hips, fps = keyed_moves._posed({k: keyed_moves._smooth(keys["time"], v, at) for k, v in keys.items() if k != "time"}, skeleton, joint)
    parent = {b: skeleton[b][0] if skeleton[b][0] in mocap.BONES else None for b in mocap.BONES}
    keep = np.arange(0, len(hips), STEP // 2)
    bones = chest_control.bones_only(chest_control.captured_moves.OUT)
    order = [b[0] for b in bones]
    local = {order.index(b): glb_io.matrix_quat(((np.swapaxes(turns[parent[b]], 1, 2) if parent[b] else np.eye(3)) @ turns[b])[keep])
             for b in turns if b in order}
    dot = dict(pos=np.array([[0, 0, 0], [.001, 0, 0], [0, .001, 0]]), nrm=np.tile([0, 0, 1.0], (3, 1)), uv=np.zeros((3, 2)),
               col=np.ones((3, 4)), joints=np.zeros((3, 4)), weights=np.tile([1.0, 0, 0, 0], (3, 1)), idx=np.array([0, 1, 2]))
    glb_io.write_glb(OUT, bones, {"point": dot}, {NAME: dict(times=keep / fps, turns=local, hips=hips[keep])})
    places = mocap.play(turns, hips, skeleton, joint)
    hit = int(round(CONTACT * fps))
    print("heel", json.dumps({"ball": BALL, "stand": [round(float(places["LeftFoot"][hit][k]), 3) for k in (0, 2)], "stand_degrees": 6}))
    for t in (-.3, -.2, -.1, -.04, 0, .05, .1, .2, .3, .5):
        f = int(round((CONTACT + t) * fps))
        line = {b: np.round(places[b][f], 2).tolist() for b in ("Hips", "RightFoot", "LeftFoot", "Neck")}
        print("%+.2f" % t, line)
    print("%s: %d kB" % (os.path.basename(OUT), os.path.getsize(OUT) // 1024))


if __name__ == "__main__":
    main()

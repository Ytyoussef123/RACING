"""Movements posed by hand on the players' skeleton, from still images of real ones (right foot).

The inside-foot ground pass: the left foot stands beside the ball, the heel comes up behind while the
leg turns out, the inside of the foot goes square through the ball, then that foot is set down and
takes the weight.
The roulette: the right foot sends the ball to his left, the left foot lands beside it, the right sole
stops it while he spins to his left, the left sole drags it to his right, and he goes that way.

A body looks along +Z, his left is +X, the ground is y = 0. Meters, degrees, seconds (pass: 0 is the contact)."""
import json
import os

import numpy as np

import mocap

FPS = 120
BEFORE = .36  # the contact comes this long after the movement starts
AFTER = .56
# A foot: ankle place, way the knee points (side, ahead), turned out, heel up.
PASS = {
    "time": [-.36, -.27, -.19, -.12, -.06, 0, .06, .13, .21, .32, .56],
    "hips": [[0, .97, 0], [.01, .96, 0], [.03, .95, 0], [.04, .94, 0], [.045, .93, 0], [.045, .93, 0], [.04, .935, 0], [.02, .94, 0],
             [0, .94, 0], [-.01, .96, 0], [0, .985, 0]],
    # Hips: turned to his left, leaning ahead, leaning to his left.
    "pelvis": [[0, 4, 0], [-8, 5, 1], [-14, 6, 3], [-12, 6, 5], [-2, 5, 6], [8, 4, 6], [13, 4, 5], [12, 5, 3], [8, 6, 1], [4, 5, 0], [0, 3, 0]],
    "chest": [[4, 8, 0], [8, 10, 0], [12, 11, -2], [12, 12, -4], [6, 13, -5], [-3, 13, -5], [-9, 12, -4], [-9, 11, -2], [-5, 10, 0],
              [-2, 8, 0], [0, 4, 0]],
    "left_foot": [[.10, .10, .34], [.12, .09, .24], [.12, .09, .16], [.12, .09, .10], [.12, .09, .05], [.12, .09, 0], [.12, .09, -.06],
                  [.12, .10, -.13], [.11, .13, -.20], [.11, .13, -.17], [.11, .09, -.02]],
    "left_knee": [[.1, 1]] * 11,
    "left_turn": [[5, -8, 0], [6, 0, 0], [6, 0, 0], [6, 0, 0], [6, 0, 0], [6, 0, 0], [6, 4, 0], [6, 14, 0], [6, 32, 0], [6, 28, 0], [8, 0, 0]],
    "right_foot": [[-.10, .15, -.32], [-.11, .26, -.43], [-.15, .42, -.40], [-.20, .42, -.22], [-.20, .24, .10], [-.13, .13, .36],
                   [-.09, .16, .48], [-.10, .15, .46], [-.13, .09, .34], [-.13, .09, .20], [-.13, .09, .02]],
    "right_knee": [[-.1, 1], [-.2, 1], [-.45, 1], [-.75, 1], [-.85, 1], [-.75, 1], [-.6, 1], [-.45, 1], [-.35, 1], [-.25, 1], [-.12, 1]],
    "right_turn": [[-6, 38, 0], [-14, 66, 0], [-34, 72, 0], [-58, 45, 0], [-74, 8, 0], [-76, -4, 0], [-68, -6, 0], [-52, -4, 0],
                   [-38, 0, 0], [-28, 0, 0], [-12, 0, 0]],
    # Arms: the way of the upper arm, then of the forearm.
    "left_arm": [[.30, -.9, -.25], [.42, -.85, .0], [.52, -.8, .12], [.58, -.78, .05], [.60, -.76, -.15], [.58, -.76, -.32], [.52, -.8, -.38],
                 [.46, -.84, -.34], [.40, -.88, -.24], [.32, -.92, -.10], [.22, -.97, 0]],
    "left_fore": [[.05, -.5, .85], [.15, -.45, .85], [.22, -.5, .8], [.22, -.6, .7], [.18, -.7, .55], [.10, -.78, .42], [.05, -.75, .5],
                  [.0, -.68, .62], [.0, -.62, .7], [.0, -.65, .7], [.05, -.85, .5]],
    "right_arm": [[-.35, -.88, .15], [-.48, -.82, -.1], [-.56, -.76, -.25], [-.58, -.76, -.2], [-.56, -.8, -.02], [-.52, -.83, .14],
                  [-.48, -.85, .18], [-.44, -.88, .12], [-.38, -.91, .02], [-.30, -.94, -.05], [-.22, -.97, 0]],
    "right_fore": [[-.1, -.5, .85], [-.3, -.6, .7], [-.42, -.62, .62], [-.44, -.58, .66], [-.42, -.5, .74], [-.36, -.45, .8], [-.3, -.45, .82],
                   [-.22, -.5, .82], [-.15, -.55, .8], [-.1, -.62, .75], [-.05, -.85, .5]],
}


# The roulette is posed on the ground he crosses ([to his right, ahead] from where he starts), along the
# paths of skills.json, then brought back into his body. A foot: ankle place (right, up, ahead), and
# [where it points, turned to his left like the body; heel up].
ROULETTE = {
    "time": [0, .08, .16, .24, .30, .37, .44, .51, .58, .65, .72, .79, .86, .93, 1.05],
    "hips": [.96, .95, .93, .91, .90, .89, .89, .89, .90, .90, .90, .91, .92, .94, .96],
    # Leaning ahead, leaning to his left; then the chest, turned more to his left than the hips.
    "pelvis": [[6, 0], [7, 2], [8, 5], [8, 6], [8, 5], [8, 2], [8, 0], [8, -2], [8, -3], [9, -4], [10, -5], [12, -5], [13, -4], [12, -2], [10, 0]],
    "chest": [[0, 10, 0], [6, 12, 2], [4, 14, 2], [6, 16, 0], [12, 17, 0], [18, 17, 0], [20, 17, 0], [20, 17, 0], [18, 17, 0],
              [16, 17, -2], [12, 18, -3], [8, 18, -3], [4, 16, -2], [0, 13, 0], [0, 11, 0]],
    "left_foot": [[-.12, .09, .10], [-.14, .14, .06], [-.40, .20, .50], [-.66, .13, .94], [-.68, .09, 1.02], [-.68, .09, 1.02],
                  [-.68, .09, 1.02], [-.66, .12, 1.00], [-.40, .24, .88], [.02, .30, .82], [.40, .26, .98], [.72, .16, 1.24],
                  [.98, .09, 1.44], [.98, .09, 1.44], [.96, .20, 1.40]],
    "left_turn": [[0, 5], [0, 30], [4, 25], [10, -4], [14, 0], [50, 6], [90, 14], [135, 26], [180, 14], [225, 0], [262, 5], [290, 0],
                  [306, 0], [306, 4], [309, 40]],
    "right_foot": [[.12, .12, .30], [.02, .12, .52], [.06, .10, .56], [.04, .22, .52], [-.18, .32, .84], [-.30, .31, .92], [-.24, .30, .88],
                   [-.12, .22, .72], [.04, .09, .58], [.05, .09, .58], [.05, .10, .58], [.08, .18, .60], [.38, .34, .82], [.92, .30, 1.36],
                   [1.36, .16, 1.86]],
    "right_turn": [[-20, 0], [10, -4], [10, 10], [8, 45], [26, 10], [70, 0], [115, 4], [155, 10], [195, 0], [225, 6], [252, 24], [275, 50],
                   [295, 60], [306, 25], [309, -5]],
    "left_knee": [[.15, 1]] * 15,
    "right_knee": [[-.2, 1]] * 15,
    "left_arm": [[.35, -.9, -.3], [.5, -.8, -.1], [.62, -.72, .1], [.7, -.66, .1], [.74, -.62, 0], [.76, -.62, -.1], [.76, -.62, -.1],
                 [.74, -.64, 0], [.70, -.68, .1], [.64, -.72, .1], [.56, -.78, 0], [.48, -.84, -.2], [.40, -.86, -.35], [.34, -.88, -.4], [.3, -.9, -.4]],
    "left_fore": [[.05, -.4, .9], [.2, -.35, .85], [.32, -.35, .8], [.4, -.4, .75], [.42, -.4, .7], [.4, -.4, .75], [.36, -.36, .8],
                  [.3, -.34, .85], [.25, -.34, .85], [.2, -.36, .85], [.14, -.4, .85], [.08, -.4, .88], [.04, -.38, .9], [0, -.35, .9], [0, -.35, .9]],
    "right_arm": [[-.35, -.9, .3], [-.48, -.84, .0], [-.6, -.75, -.25], [-.68, -.68, -.3], [-.72, -.66, -.2], [-.72, -.66, -.05], [-.70, -.68, .05],
                  [-.68, -.7, .1], [-.66, -.72, .1], [-.64, -.74, 0], [-.6, -.76, .05], [-.54, -.8, .2], [-.44, -.84, .35], [-.36, -.86, .4], [-.3, -.88, .4]],
    "right_fore": [[-.05, -.3, .95], [-.2, -.35, .88], [-.35, -.42, .8], [-.42, -.45, .72], [-.42, -.42, .75], [-.38, -.38, .8], [-.34, -.35, .82],
                   [-.3, -.34, .85], [-.28, -.35, .85], [-.25, -.35, .85], [-.2, -.3, .9], [-.12, -.2, .95], [-.05, -.1, 1], [0, -.05, 1], [0, -.05, 1]],
}
SKILLS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../data/config/skills.json")
START_SPEED = 3.6  # how fast he usually comes (m/s)


def _smooth(times, values, at, out=0.0):
    """A curve through the keys, leaving the first at the speed `out` (as RouletteMove._curve)."""
    t, v = np.array(times), np.array(values, dtype=float)
    slope = np.empty_like(v)
    for k in range(len(t)):
        a, b = max(0, k - 1), min(len(t) - 1, k + 1)
        slope[k] = (v[b] - v[a]) / (t[b] - t[a])
    slope[0] = out
    at = np.clip(at, t[0], t[-1])
    i = np.clip(np.searchsorted(t, at, side="right") - 1, 0, len(t) - 2)
    shape = (-1,) + (1,) * (v.ndim - 1)
    h = (t[i + 1] - t[i]).reshape(shape)
    u = ((at - t[i]) / (t[i + 1] - t[i])).reshape(shape)
    return ((2 * u**3 - 3 * u**2 + 1) * v[i] + (u**3 - 2 * u**2 + u) * h * slope[i]
            + (-2 * u**3 + 3 * u**2) * v[i + 1] + (u**3 - u**2) * h * slope[i + 1])


def _unit(v):
    return v / np.linalg.norm(v)


def _turned(yaw, pitch, roll):
    return mocap.axis_turn("Y", np.array(yaw)) @ mocap.axis_turn("X", np.array(pitch)) @ mocap.axis_turn("Z", np.array(-roll))


def _leg(hip, ankle, knee_way, upper, lower):
    """World turns of the thigh and the shin that bring the ankle there, the knee pointing that way."""
    way = ankle - hip
    length = min(np.linalg.norm(way), (upper + lower) * .995)
    way = _unit(way)
    along = (upper**2 + length**2 - lower**2) / (2 * length)
    out = np.array([knee_way[0], 0.0, knee_way[1]])
    out = _unit(out - way * (out @ way))
    knee = hip + way * along + out * np.sqrt(max(0.0, upper**2 - along**2))
    hinge = _unit(np.cross(out, way))
    turns = []
    for a, b in ((hip, knee), (knee, hip + way * length)):
        up = _unit(a - b)
        side = hinge if hinge[0] > 0 else -hinge
        turns.append(np.stack([side, up, np.cross(side, up)], 1))
    return turns


def ground_pass(skeleton, joint):
    """{bone: world turns}, hips places, frames per second (as build_motions.movement)."""
    at = np.arange(-BEFORE, AFTER, 1 / FPS)
    return _posed({k: _smooth(PASS["time"], v, at) for k, v in PASS.items() if k != "time"}, skeleton, joint)


def roulette(skeleton, joint):
    at = np.arange(0, ROULETTE["time"][-1], 1 / FPS)
    key = {k: _smooth(ROULETTE["time"], v, at) for k, v in ROULETTE.items() if k != "time"}
    with open(SKILLS, encoding="utf-8") as f:
        skills = json.load(f)
    body = _smooth(skills["roulette_times"], skills["roulette_body"], at, np.array([0.0, START_SPEED]))
    turned = _smooth(skills["roulette_times"], skills["roulette_turn"], at)
    for side in ("left", "right"):
        foot = key[side + "_foot"]
        away = np.stack([-(foot[:, 0] - body[:, 0]), foot[:, 1], foot[:, 2] - body[:, 1]], 1)
        key[side + "_foot"] = (mocap.axis_turn("Y", -turned) @ away[:, :, None])[..., 0]
        points = key[side + "_turn"]
        key[side + "_turn"] = np.stack([points[:, 0] - turned, points[:, 1], 0 * turned], 1)
    key["hips"] = np.stack([0 * turned, key["hips"], 0 * turned], 1)
    key["pelvis"] = np.concatenate([0 * turned[:, None], key["pelvis"]], 1)
    return _posed(key, skeleton, joint)


def _posed(key, skeleton, joint):
    """The whole skeleton for the keyed hips, feet, chest and arms, frame by frame."""
    hips = key["hips"].copy()
    hips[:, 1] += joint["Hips"][1] - 1.022
    turns = {b: [] for b in mocap.BONES}
    for f in range(len(hips)):
        pelvis, chest = _turned(*key["pelvis"][f]), _turned(*key["chest"][f])
        middle = _turned(*(key["pelvis"][f] + key["chest"][f]) / 2)
        world = {"Hips": pelvis, "Spine": middle, "Spine1": middle, "Spine2": chest, "Neck": chest,
                 "Head": _turned(0, 22, 0), "LeftShoulder": chest, "RightShoulder": chest}
        for side in ("Left", "Right"):
            low = side.lower()
            size = [np.linalg.norm(joint[side + a] - joint[side + b]) for a, b in (("UpLeg", "Leg"), ("Leg", "Foot"))]
            hip = hips[f] + pelvis @ (joint[side + "UpLeg"] - joint["Hips"])
            world[side + "UpLeg"], world[side + "Leg"] = _leg(hip, key[low + "_foot"][f], key[low + "_knee"][f], *size)
            world[side + "Foot"] = world[side + "ToeBase"] = _turned(*key[low + "_turn"][f])
            level = _unit(joint[side + "ForeArm"] - joint[side + "Arm"])
            world[side + "Arm"] = mocap.turn(level, chest @ key[low + "_arm"][f])
            fore = mocap.turn(world[side + "Arm"] @ level, chest @ key[low + "_fore"][f]) @ world[side + "Arm"]
            world[side + "ForeArm"] = world[side + "Hand"] = fore
        for b, m in world.items():
            turns[b].append(m @ skeleton[b][2])
    return {b: np.stack(m) for b, m in turns.items()}, hips, FPS


MOVEMENTS = {"passe_interieur": ground_pass, "roulette_complete": roulette}

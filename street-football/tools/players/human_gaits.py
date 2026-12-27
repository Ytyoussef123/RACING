"""Walk, jog, run and sprint, one stride each (left foot, then right foot), rebuilt from how people run.

The recorded ones (`marche`, `footing`, `course`, `sprint`) lost the stretch of the leg on the way to our skeleton: the
knee never came under 25 degrees, the hips and the shoulders hardly turned, so he ran sitting. Here the thigh and the
knee follow the angles measured on people (textbook curves of a stride: the knee gives after the landing, stretches as he
pushes, folds as the leg comes forward, stretches again before the landing), and a foot on the ground goes back exactly
as fast as he goes forward, so it does not slide.

A stride goes from 0 to 1. The left foot is farthest in front at FRONT (`model_left_front_phase` in body.json) and
lands at LANDS. Meters and degrees; thigh: + forward of straight down; body: as keyed_moves."""
import numpy as np
from scipy.interpolate import CubicSpline

import keyed_moves
import mocap

FRONT = 0.22
LANDS = 0.255
FRAMES = 96
# stride: meters; ground: share of the stride a foot is on the ground; ahead: where the ball of the foot lands from
# under the hips; bend: the knee when he passes over the foot; bob: the hips up and down (+ and -; a walker is highest
# over his foot); wide: the foot from the middle.
# heel: the foot at the landing (+ heel up); push: the heel at .55, .78 and the end of its time on the ground. thigh, knee: [share of the way through the air, degrees].
# point: the foot against the shin (+ toes down), over the whole air. pelvis: turn, drop to the free side, lean.
GAITS = {
    "marche_humaine": {
        "stride": 1.35, "ground": .61, "ahead": .42, "bend": 13, "bob": -.017, "wide": .075, "heel": -20, "push": [0, 12, 46],
        "thigh": [[.22, -5], [.45, 14], [.70, 27]], "knee": [[.22, 56], [.45, 60], [.70, 30]], "point": [[.22, 14], [.45, 2], [.70, -2]],
        "pelvis": [5, 3, 4], "chest": [6, 1, 3], "arm": [-22, 16], "elbow": [18, 38], "out": 12, "shift": .018, "seconds": 1.1},
    "marche_vive": {
        "stride": 1.70, "ground": .575, "ahead": .47, "bend": 18, "bob": -.016, "wide": .07, "heel": -24, "push": [2, 20, 54],
        "thigh": [[.20, -9], [.45, 15], [.70, 32]], "knee": [[.20, 52], [.45, 64], [.70, 36]], "point": [[.20, 14], [.45, 2], [.70, -2]],
        "pelvis": [8, 4, 5], "chest": [10, 1, 4], "arm": [-30, 22], "elbow": [26, 54], "out": 13, "shift": .015, "seconds": .9},
    "footing_humain": {
        "stride": 2.09, "ground": .38, "ahead": .37, "bend": 43, "bob": .026, "wide": .065, "heel": -12, "push": [3, 18, 50],
        "thigh": [[.13, -18], [.32, 0], [.54, 23], [.76, 36]], "knee": [[.13, 36], [.32, 72], [.54, 82], [.76, 50]],
        "point": [[.13, 16], [.32, 10], [.54, 3], [.76, 0]],
        "pelvis": [6, 4, 8], "chest": [10, 1.5, 7], "arm": [-46, 10], "elbow": [82, 98], "out": 16, "shift": .008, "seconds": .8},
    "course_humaine": {
        "stride": 3.23, "ground": .275, "ahead": .38, "bend": 43, "bob": .028, "wide": .055, "heel": -9, "push": [4, 22, 54],
        "thigh": [[.10, -28], [.26, -12], [.45, 18], [.64, 43], [.82, 47]], "knee": [[.10, 30], [.26, 76], [.45, 108], [.64, 88], [.82, 46]],
        "point": [[.10, 20], [.26, 14], [.45, 6], [.64, 2], [.82, 0]],
        "pelvis": [8, 4, 12], "chest": [14, 1.5, 11], "arm": [-58, 20], "elbow": [80, 104], "out": 17, "shift": .005, "seconds": .69},
    "sprint": {
        "stride": 3.95, "ground": .21, "ahead": .31, "bend": 36, "bob": .027, "wide": .05, "heel": 4, "push": [6, 26, 60],
        "thigh": [[.09, -36], [.24, -15], [.42, 28], [.60, 64], [.76, 69], [.90, 47]],
        "knee": [[.09, 32], [.24, 78], [.42, 118], [.60, 106], [.76, 72], [.90, 33]],
        "point": [[.09, 22], [.24, 14], [.42, 6], [.60, 0], [.76, 0], [.90, 6]],
        "pelvis": [11, 4, 17], "chest": [18, 1, 16], "arm": [-74, 42], "elbow": [72, 112], "out": 15, "shift": .003, "seconds": .5},
}
GAITS["sprint_humain"] = GAITS.pop("sprint")


def _round(keys, at):
    """A smooth closed curve through [phase, value...]."""
    keys = np.array(sorted([[k[0] % 1.0, *np.atleast_1d(k[1])] for k in keys]))
    keys = np.vstack([keys, keys[:1] + np.array([[1.0] + [0.0] * (keys.shape[1] - 1)])])
    out = CubicSpline(keys[:, 0], keys[:, 1:], bc_type="periodic")((at - keys[0, 0]) % 1.0 + keys[0, 0])
    return out[:, 0] if out.shape[1] == 1 else out


def _foot(g, at, sizes, hips, hip_out):
    """Ankle (up, ahead) and heel-up of a foot that lands at 0, seen from the hips."""
    thigh, shin, foot_far, foot_high = sizes
    keys = []
    # On the ground: the ball of the foot goes back with the ground, the heel lands first and leaves first.
    for s, pitch in ((0, g["heel"]), (.14, g["heel"] * .15), (.32, 0), (.55, g["push"][0]), (.78, g["push"][1]), (1, g["push"][2])):
        a = np.radians(pitch)
        # The heel is on the ground while the toes are up; then it turns over the ball.
        up = foot_high * np.cos(a) + foot_far * np.sin(a) if pitch >= 0 else foot_high * np.cos(a) - .045 * np.sin(a)
        ball = g["ahead"] - s * g["ground"] * g["stride"]
        keys.append([s * g["ground"], [up, ball - foot_far * np.cos(a) + foot_high * np.sin(a), pitch]])
    air = 1.0 - g["ground"]
    for (s, t), (_, k), (_, p) in zip(g["thigh"], g["knee"], g["point"]):
        q = g["ground"] + s * air
        t, k = np.radians(t), np.radians(k)
        high = hips(q) - np.cos(t) * thigh - np.cos(k - t) * shin
        keys.append([q, [high, np.sin(t) * thigh - np.sin(k - t) * shin, np.degrees(k - t) * .92 + p]])
    return _round(keys, at)


def _reachable(hip, foot, length):
    """The leg is never pulled straight: near its length the ankle follows the hip, the knee keeps about 12 degrees."""
    way = foot - hip
    far = np.linalg.norm(way, axis=1, keepdims=True)
    free, most = .970 * length, .995 * length
    held = np.where(far > free, free + (most - free) * (1 - np.exp(-(far - free) / (most - free))), far)
    return hip + way * held / far


def _gait(name):
    g = GAITS[name]

    def movement(skeleton, joint):
        at = np.arange(FRAMES + 1) / FRAMES
        far = lambda a, b: np.linalg.norm(joint["Left" + a] - joint["Left" + b])
        thigh, shin = far("UpLeg", "Leg"), far("Leg", "Foot")
        ankle, ball = joint["LeftFoot"], joint["LeftToeBase"]
        sizes = thigh, shin, ball[2] - ankle[2], ankle[1]
        # Passing over his foot, the knee bent as people do: how high the hip joint is.
        over = np.sqrt(thigh**2 + shin**2 + 2 * thigh * shin * np.cos(np.radians(g["bend"]))) + ankle[1]
        middle = g["ground"] * .45
        wave = lambda q: np.cos((q - middle) * 4 * np.pi)
        hips = lambda q: over + g["bob"] * (1 - wave(q))
        left, right = (at - LANDS) % 1.0, (at - LANDS + .5) % 1.0
        # How far the left foot is in front, -1 to 1; which foot carries him.
        swing = np.cos((at - FRONT) * 2 * np.pi)
        carries = np.cos((left - middle) * 2 * np.pi)
        zero = 0 * at
        turn, drop, lean = g["pelvis"]
        key = {"pelvis": np.stack([-turn * swing, lean + 1.5 * wave(left), drop * carries], 1),
               "head": np.stack([zero, zero + 4, zero], 1)}
        turn, side, lean = g["chest"]
        # The shoulders follow the arms, a little after the hips.
        late = np.cos((at - FRONT - .03) * 2 * np.pi)
        key["chest"] = np.stack([turn * late, lean - 1.5 * wave(left), side * carries], 1)
        offset = joint["Hips"][1] - joint["LeftUpLeg"][1]
        key["hips"] = np.stack([g["shift"] * carries, hips(left) + offset - (joint["Hips"][1] - 1.022), zero], 1)
        for low, q, way in (("left", left, 1), ("right", right, -1)):
            foot = _foot(g, q, sizes, hips, 0)
            # The free foot passes a little farther out than the knee of the other leg.
            path = np.stack([zero + way * g["wide"], foot[:, 0], foot[:, 1]], 1)
            middle_of = key["hips"] + np.array([0, joint["Hips"][1] - 1.022, 0])
            hip = np.stack([middle_of[f] + keyed_moves._turned(*key["pelvis"][f])
                            @ (joint[low.capitalize() + "UpLeg"] - joint["Hips"]) for f in range(FRAMES + 1)])
            key[low + "_foot"] = _reachable(hip, path, thigh + shin)
            key[low + "_knee"] = np.stack([zero + way * .06, zero + 1], 1)
            key[low + "_turn"] = np.stack([zero + way * 5, foot[:, 2], zero], 1)
            # The arm goes with the other leg; it folds more in front, opens as it comes down and back.
            front = -way * np.cos((at - FRONT - .02) * 2 * np.pi)
            back, ahead = g["arm"]
            up = np.radians((ahead + back) / 2 + (ahead - back) / 2 * front)
            opens = -np.sin((at - FRONT - .02) * 2 * np.pi) * way
            bend = np.radians((g["elbow"][0] + g["elbow"][1]) / 2 + (g["elbow"][1] - g["elbow"][0]) / 2 * (.8 * front + .35 * opens))
            out = np.radians(g["out"] - 4 * front)
            key[low + "_arm"] = np.stack([way * np.sin(out), -np.cos(up) * np.cos(out), np.sin(up) * np.cos(out)], 1)
            # The forearm comes a little across in front of him.
            across = np.radians(12 + 10 * front)
            key[low + "_fore"] = np.stack([-way * np.sin(across), -np.cos(up + bend) * np.cos(across), np.sin(up + bend) * np.cos(across)], 1)
        turns, places, _ = keyed_moves._posed(key, skeleton, joint)
        return turns, places, FRAMES / g["seconds"]
    return movement


MOVEMENTS = {name: _gait(name) for name in GAITS}

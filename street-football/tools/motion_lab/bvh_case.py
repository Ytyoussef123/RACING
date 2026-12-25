"""Shows a captured movement (a BVH from DeepMotion or alike, Mixamo bone names) on the star of the motion lab
page, beside the movement of the game it would replace. For looking only: nothing goes in the game.

    python3 tools/motion_lab/bvh_case.py <page folder> <movement.bvh> [captured | captured_control]     (after pack.py)

Adds a situation of CASES to the recordings of the three men: before = the game's own, after = the capture.
A capture has no ball. A kick: it lies where the kicking foot is fastest, and leaves from there. A control: see taken()."""
import base64
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../players"))
import glb_io  # noqa: E402
from captured_moves import TAKES, about, world  # noqa: E402

PACK = os.path.join(HERE, "../../assets/art/players/motionforge/mouvements.glb")
RIGHT = np.array([1., 0., 0.])  # the way he plays on the page
# like: the situation of the game it is shown beside. slowed: how many times slower than life the video is.
# control: he takes a ball that comes to him: touch = when it meets his foot, hold = until when it stays on
# it, push = when he pushes it on while running, run = from when he runs straight (seconds of the video).
# kick: the ball rolls "ahead" meters in front of him when it begins, and leaves "left" degrees to his left.
CASES = {"captured_cross": dict(like="cross_run_right", slowed=2.5, kick=dict(ahead=.75, left=30)),
         "captured": dict(like="pass_long", slowed=TAKES["passe_longue_deepmotion"]["slowed"]),
         "captured_control": dict(like="control_front", slowed=2.5, control=dict(touch=1.5, hold=1.75, push=3.36, run=2.9))}


def quaternion(m):
    """x y z w of rotation matrices, without jumps from one frame to the next."""
    k = np.stack([m[:, 0, 0] - m[:, 1, 1] - m[:, 2, 2], m[:, 1, 1] - m[:, 0, 0] - m[:, 2, 2],
                  m[:, 2, 2] - m[:, 0, 0] - m[:, 1, 1], np.trace(m, axis1=1, axis2=2)], 1)
    a, b, c = m[:, 2, 1] - m[:, 1, 2], m[:, 0, 2] - m[:, 2, 0], m[:, 1, 0] - m[:, 0, 1]
    d, e, f = m[:, 0, 1] + m[:, 1, 0], m[:, 0, 2] + m[:, 2, 0], m[:, 1, 2] + m[:, 2, 1]
    whole = np.stack([k[:, 0], d, e, a, d, k[:, 1], f, b, e, f, k[:, 2], c, a, b, c, k[:, 3]], 1).reshape(-1, 4, 4) / 3
    q = np.linalg.eigh(whole)[1][:, :, -1]
    for i in range(1, len(q)):
        if q[i] @ q[i - 1] < 0:
            q[i] = -q[i]
    return q


def capture(path, page, body, scale, slowed, control=None, kick=None):
    """Rows of numbers as pack.py writes them, and the ball."""
    turn, place, step = world(path)
    step /= slowed
    pack = glb_io.read_skeleton(PACK)
    fps, bones = page["fps"], page["bones"]
    count = len(place["Hips"])
    t = np.arange(0, (count - 1) * step, 1 / fps)
    old = np.arange(count) * step

    def smooth(x):
        return np.stack([np.interp(t, old, x[:, k]) for k in range(x.shape[1])], 1)
    # Turned so that he plays along the page.
    video = np.arange(count) * step * slowed
    ahead = turn["Hips"][video > (control["run"] if control else -1), :, 2].mean(0) * [1, 0, 1]
    angle = np.arctan2(RIGHT[0], RIGHT[2]) - np.arctan2(ahead[0], ahead[2])
    straight = about("Y", np.array([angle]))[0]
    whole = {b: straight @ turn[b] @ pack[b][2] if b in turn else None for b in bones}
    quats = []
    for b in bones:
        parent = pack[b][0]
        if whole[b] is None:
            whole[b] = whole[parent] @ pack[parent][2].T @ pack[b][2]
        local = whole[b] if parent not in whole else whole[parent].transpose(0, 2, 1) @ whole[b]
        quats.append(smooth(quaternion(local)))
    rest = {d["n"]: np.array(d["t"]) for d in body["bones"]}
    up = {d["n"]: d["p"] for d in body["bones"]}
    names = [d["n"] for d in body["bones"]]
    ours = sum(np.linalg.norm(rest["Left" + n]) for n in ("Leg", "Foot"))
    legs = {n: np.linalg.norm(place["Left" + n][0] - place["Left" + p][0]) for n, p in (("Leg", "UpLeg"), ("Foot", "Leg"))}
    size = ours / sum(legs.values())
    hips = smooth(place["Hips"] @ straight.T) * size
    hips -= hips[0] * [1, 0, 1]

    def foot(name, hips):
        """Where a bone of our man is, each frame."""
        chain = [name]
        while up[chain[0]] >= 0:
            chain.insert(0, names[up[chain[0]]])
        at = hips.copy()
        for a, b in zip(chain, chain[1:]):
            m = whole[a] @ rest[b]
            at += smooth(m)
        return at
    toes = {n: foot(n + "ToeBase", hips) for n in ("Left", "Right")}
    # The lower foot on the ground: its toes rest 3 cm high.
    low = np.minimum(*[np.minimum(toes[n][:, 1], foot(n + "Foot", hips)[:, 1] - .062) for n in toes])
    kernel = np.hanning(9) / np.hanning(9).sum()
    hips[:, 1] += np.convolve(np.pad(.03 - low, 4, mode="edge"), kernel, "valid")
    toes = {n: foot(n + "ToeBase", hips) for n in toes}
    # Filmed by a camera that follows him he runs on the spot: the foot on the ground tells how fast he goes.
    down = np.stack([np.clip((.10 - toes[n][:, 1]) / .05, .001, 1) for n in toes], 1)
    back = np.stack([-np.gradient(toes[n][:, 0]) for n in toes], 1)
    pace = (back * down).sum(1) / down.sum(1)
    wide = np.hanning(15) / np.hanning(15).sum()
    pace = np.convolve(np.pad(np.maximum(pace, 0), 7, mode="edge"), wide, "valid")
    hips[:, 0] += np.cumsum(pace) - pace[0]
    print("he goes %.1f m" % pace.sum())
    toes = {n: foot(n + "ToeBase", hips) for n in toes}
    speed = {n: np.gradient(p[:, 0]) * fps for n, p in toes.items()}
    kicking = max(speed, key=lambda n: speed[n].max())
    hit = int(speed[kicking].argmax())
    print("kick:", kicking, "at %.2f s" % (hit / fps), "%.1f m/s" % speed[kicking][hit], "size", round(float(size), 4))
    # The page follows the place of the player, so the way he goes is there and not in his hips.
    place = np.stack([hips[:, 0] * scale, 0 * t, 0 * t], 1)
    rows = np.concatenate([place * 1000, np.tile([0, 0, 0, 32000.], (len(t), 1)), hips * [0, 10000, 10000], np.concatenate(quats, 1) * 32000], 1)
    if control:
        faced = straight @ turn["Hips"][video < control["touch"] - .3, :, 2].mean(0) * [1, 0, 1]
        frames = {k: int(round(control[k] / slowed * fps)) for k in ("touch", "hold", "push")}
        ball = taken(t, toes["Right"] * scale, hips * scale, faced / np.linalg.norm(faced), frames, fps)
        return rows, ball, [[round(frames["touch"] / fps, 2), "control"], [round(frames["push"] / fps, 2), "touch"]]
    # The foot is fastest just before the ball, and lowest at it.
    hit += int(toes[kicking][hit:hit + 4, 1].argmin())
    # The ball: 13 cm radius on the page.
    spot = toes[kicking][hit] * scale + [.17, 0, 0]
    fly = np.maximum(0, np.arange(len(t)) - hit) / fps
    ball = np.stack([spot[0] + 13 * fly, .11 + np.maximum(0, 6.5 * fly - 4.9 * fly ** 2), np.full(len(t), spot[2])], 1)
    if kick:
        left = np.radians(kick["left"])
        ball[:, 0], ball[:, 2] = spot[0] + 14 * np.cos(left) * fly, spot[2] - 14 * np.sin(left) * fly
        way = np.arange(hit) / hit
        first = hips[0][0] * scale + kick["ahead"]
        ball[:hit, 0] = first + (spot[0] - first) * (1.35 * way - .35 * way ** 2)
        print("the ball rolls %.1f m before the kick" % (spot[0] - first))
    spin = np.stack([np.zeros(len(t)), np.zeros(len(t)), np.sin(-6 * fly), np.cos(-6 * fly)], 1)
    return rows, np.concatenate([ball, spin], 1), [[round(hit / fps, 2), "kick"]]


def taken(t, toe, hips, faced, at, fps):
    """The ball of a control, which a capture does not have: it comes along `faced` with a small bounce, sinks
    with his foot, rolls ahead of him and is pushed on."""
    touch, hold, push = at["touch"], at["hold"], at["push"]
    foot = toe + RIGHT * .13
    foot[:, 1] = np.maximum(foot[:, 1], .11)
    ball = foot.copy()
    # It left the ground a quarter of a second before.
    since, high = .25, foot[touch][1] - .11
    up = (high + 4.9 * since ** 2) / since
    before = np.arange(touch, 0, -1) / fps
    ball[:touch] = foot[touch] + faced * 7 * before[:, None]
    fly = (since - before) % (2 * up / 9.8)
    ball[:touch, 1] = .11 + up * fly - 4.9 * fly ** 2
    way = (np.arange(hold, push) - hold) / (push - hold)
    ball[hold:push] = foot[hold] + (foot[push] - foot[hold]) * (1.3 * way - .3 * way ** 2)[:, None]
    ball[hold:push, 1] = np.maximum(.11, foot[hold][1] - 4.9 * ((np.arange(hold, push) - hold) / fps) ** 2)
    after = (np.arange(push, len(t)) - push) / fps
    pace = (hips[-1] - hips[push])[0] / max(after[-1], .1)
    ball[push:] = foot[push] + RIGHT * (pace * 1.25 * after - 1.2 * after ** 2)[:, None]
    ball[push:, 1] = .11
    roll = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(ball[:, [0, 2]], axis=0), axis=1) * np.sign(np.diff(ball[:, 0]) + 1e-9))]) / .11 / 2
    return np.concatenate([ball, np.stack([0 * t, 0 * t, np.sin(-roll), np.cos(-roll)], 1)], 1)


def main(folder, path, case="captured"):
    setup = CASES[case]
    with open(os.path.join(folder, "bodies.json")) as f:
        bodies = json.load(f)["bodies"]
    for name in ("moves.json", "moves_wing.json", "moves_first.json"):
        file = os.path.join(folder, name)
        with open(file) as f:
            page = json.load(f)
        before = page["before"][setup["like"]]
        key, star = next(o for o in before["cast"].items() if o[1]["who"] == "star")
        rows, ball, events = capture(path, page, bodies[page["looks"]["star"]["body"]], star["scale"], setup["slowed"], setup.get("control"), setup.get("kick"))
        pack = lambda a: base64.b64encode(np.round(a).astype("<i2").tobytes()).decode()
        page["before"][case] = before
        page["after"][case] = {"cast": {key: {"who": "star", "scale": star["scale"], "frames": len(rows), "data": pack(rows)}},
                               "ball": pack(ball * 1000), "events": events}
        with open(file, "w") as f:
            json.dump(page, f, separators=(",", ":"))


if __name__ == "__main__":
    main(*sys.argv[1:])

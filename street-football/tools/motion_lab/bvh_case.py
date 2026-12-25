"""Shows a captured movement (a BVH from DeepMotion or alike, Mixamo bone names) on the star of the motion lab
page, beside the movement of the game it would replace. For looking only: nothing goes in the game.

    python3 tools/motion_lab/bvh_case.py <page folder> <movement.bvh> [like=pass_long]     (after pack.py)

Adds the situation "captured" to moves.json and moves_wing.json: before = the game's own, after = the capture.
A capture has no ball: it lies where the kicking foot is fastest, and leaves from there."""
import base64
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../players"))
import glb_io  # noqa: E402

PACK = os.path.join(HERE, "../../assets/art/players/motionforge/mouvements.glb")
RIGHT = np.array([1., 0., 0.])  # the way he plays on the page


def read_bvh(path):
    """Names, parents, offsets, channels, one row of numbers per frame, seconds per frame."""
    names, parents, offsets, channels, open_ones = [], [], [], [], []
    now = -1
    with open(path) as f:
        lines = f.read().split("\n")
    at = 0
    while not lines[at].startswith("MOTION"):
        word = lines[at].split()
        at += 1
        if not word:
            continue
        if word[0] in ("ROOT", "JOINT"):
            names.append(word[1])
            parents.append(open_ones[-1] if open_ones else -1)
            offsets.append([0, 0, 0])
            channels.append([])
            now = len(names) - 1
        elif word[0] == "End":
            now = -2
        elif word[0] == "{":
            open_ones.append(now)
        elif word[0] == "}":
            open_ones.pop()
        elif word[0] == "OFFSET" and now >= 0:
            offsets[now] = [float(v) for v in word[1:]]
        elif word[0] == "CHANNELS":
            channels[now] = word[2:]
    count = int(lines[at + 1].split()[1])
    rows = np.array([[float(v) for v in line.split()] for line in lines[at + 3:at + 3 + count]])
    return names, parents, np.array(offsets), channels, rows, float(lines[at + 2].split()[-1])


def about(axis, angle):
    c, s, one, no = np.cos(angle), np.sin(angle), np.ones_like(angle), np.zeros_like(angle)
    rows = {"X": [one, no, no, no, c, -s, no, s, c], "Y": [c, no, s, no, one, no, -s, no, c], "Z": [c, -s, no, s, c, no, no, no, one]}
    return np.stack(rows[axis], -1).reshape(-1, 3, 3)


def world(path):
    names, parents, offsets, channels, rows, step = read_bvh(path)
    turn, place, k = [], [], 0
    for j, parent in enumerate(parents):
        local, at = np.tile(np.eye(3), (len(rows), 1, 1)), np.tile(offsets[j], (len(rows), 1))
        for name in channels[j]:
            if name.endswith("position"):
                at[:, "XYZ".index(name[0])] = rows[:, k]
            else:
                local = local @ about(name[0], np.radians(rows[:, k]))
            k += 1
        turn.append(local if parent < 0 else turn[parent] @ local)
        place.append(at if parent < 0 else place[parent] + np.einsum("nij,nj->ni", turn[parent], at))
    return dict(zip(names, turn)), dict(zip(names, place)), step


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


def capture(path, page, body, scale):
    """Rows of numbers as pack.py writes them, and the ball."""
    turn, place, step = world(path)
    pack = glb_io.read_skeleton(PACK)
    fps, bones = page["fps"], page["bones"]
    count = len(place["Hips"])
    t = np.arange(0, (count - 1) * step, 1 / fps)
    old = np.arange(count) * step

    def smooth(x):
        return np.stack([np.interp(t, old, x[:, k]) for k in range(x.shape[1])], 1)
    # Turned so that he plays along the page.
    ahead = turn["Hips"][:, :, 2].mean(0) * [1, 0, 1]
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
    # The ball: 13 cm radius on the page.
    spot = toes[kicking][hit] * scale + [.17, 0, 0]
    fly = np.maximum(0, np.arange(len(t)) - hit) / fps
    ball = np.stack([spot[0] + 13 * fly, .11 + np.maximum(0, 6.5 * fly - 4.9 * fly ** 2), np.full(len(t), spot[2])], 1)
    spin = np.stack([np.zeros(len(t)), np.zeros(len(t)), np.sin(-6 * fly), np.cos(-6 * fly)], 1)
    return rows, np.concatenate([ball, spin], 1), hit / fps


def main(folder, path, like="pass_long"):
    with open(os.path.join(folder, "bodies.json")) as f:
        bodies = json.load(f)["bodies"]
    for name in ("moves.json", "moves_wing.json"):
        file = os.path.join(folder, name)
        with open(file) as f:
            page = json.load(f)
        before = page["before"][like]
        star = next(o for o in before["cast"].values() if o["who"] == "star")
        rows, ball, hit = capture(path, page, bodies[page["looks"]["star"]["body"]], star["scale"])
        pack = lambda a: base64.b64encode(np.round(a).astype("<i2").tobytes()).decode()
        page["before"]["captured"] = before
        page["after"]["captured"] = {"cast": {"A": {"who": "star", "scale": star["scale"], "frames": len(rows), "data": pack(rows)}},
                                     "ball": pack(ball * 1000), "events": [[round(hit, 2), "kick"]]}
        with open(file, "w") as f:
            json.dump(page, f, separators=(",", ":"))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], *[a.split("=", 1)[1] for a in sys.argv[3:]])

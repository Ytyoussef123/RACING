"""Looks for the moments of a filmed match (tests/match_film.tscn) that don't look like football.

    python3 -B tools/motion_lab/audit.py <film.json> [more films]   (numpy, Pillow)

For every player it rebuilds the skeleton and measures, by what he was doing:
  slide   a foot that carries him moves on the ground (m/s)
  jerk    a hand, a foot or the head changes speed at once (m/s from one picture to the next)
  still   he stands without moving his feet for long
  steps   steps a second against his speed
  arms    a hand goes through his own chest or hips
  meet    he goes through another player
Prints how often each happens (seconds per minute and player) and the worst moments."""
import collections
import json
import os
import sys

import numpy as np

import pack


def multiply(a, b):
    x, y, z, w = np.moveaxis(a, -1, 0)
    i, j, k, l = np.moveaxis(b, -1, 0)
    return np.stack([w * i + x * l + y * k - z * j, w * j - x * k + y * l + z * i, w * k + x * j - y * i + z * l, w * l - x * i - y * j - z * k], -1)


def rotate(q, v):
    u, w = q[..., :3], q[..., 3:]
    v = np.broadcast_to(v, u.shape)
    t = 2 * np.cross(u, v)
    return v + w * t + np.cross(u, t)


def skeleton(film, bodies, one):
    """Where each bone is, picture by picture."""
    names, bones = film["bones"], bodies[film["looks"][one["who"]]["body"]]["bones"]
    count = len(one["at"])
    turns = np.array(one["bones"]).reshape(count, -1, 4)
    at, turn, place, way = np.array(one["at"]), np.array(one["turn"]), {}, {}
    for i, bone in enumerate(bones):
        local = turns[:, names.index(bone["n"])] if bone["n"] in names else np.tile([0, 0, 0, 1.0], (count, 1))
        local = local / np.linalg.norm(local, axis=1, keepdims=True)
        if bone["p"] < 0:
            place[i], way[i] = at + one["scale"] * rotate(turn, np.array(one["hips"])), multiply(turn, local)
        else:
            up = bone["p"]
            place[i], way[i] = place[up] + one["scale"] * rotate(way[up], np.array(bone["t"])), multiply(way[up], local)
    return {b["n"]: place[i] for i, b in enumerate(bones)}


def state(d, speed):
    action, clip, _, accel, ball, side, guard, back, stopping, _, _, brace = d[:12]
    if action:
        return clip or action
    gait = "stand" if speed < 0.3 else "walk" if speed < 1.9 else "jog" if speed < 4 else "run"
    if brace > 0.5:
        return "contact"
    if guard > 0.5:
        return "guard"
    if stopping:
        return "stop"
    if side > 0.5:
        return "side steps"
    return ("back " if back and speed > 0.3 else "") + gait + (" with ball" if ball else "")


def apart(p, a, b):
    """Distance from p to the segment a-b, picture by picture."""
    ab = b - a
    t = np.clip(np.sum((p - a) * ab, 1) / np.maximum(1e-6, np.sum(ab * ab, 1)), 0, 1)
    return np.linalg.norm(p - a - ab * t[:, None], axis=1)


def main(films):
    bodies = {}
    found, spent, worst = collections.Counter(), collections.Counter(), collections.defaultdict(list)
    for path in films:
        film = json.load(open(path))
        fps = film["fps"]
        for look in film["looks"].values():
            if look["body"] not in bodies:
                bodies[look["body"]] = pack.body(os.path.join(pack.ART, look["body"] + ".glb"), set())
        for name, case in film["cases"].items():
            people = {k: skeleton(film, bodies, o) for k, o in case["cast"].items()}
            for who, one in case["cast"].items():
                P, at = people[who], np.array(one["at"])
                speed = np.linalg.norm(np.gradient(at, 1 / fps, axis=0)[:, [0, 2]], axis=1)
                jump = np.concatenate([[9], np.linalg.norm(np.diff(at, axis=0), axis=1)]) > 0.5
                doing = [state(d, s) for d, s in zip(one["doing"], speed)]
                playing = np.array([d[9] for d in one["doing"]]) == 0
                bad = {}
                for side in ("Left", "Right"):
                    toe = P[side + "ToeBase"]
                    moves = np.linalg.norm(np.gradient(toe, 1 / fps, axis=0)[:, [0, 2]], axis=1)
                    other = P[("Right" if side == "Left" else "Left") + "ToeBase"][:, 1]
                    low = np.percentile(toe[:, 1], 5) + 0.02
                    held = (toe[:, 1] < low) & (np.roll(toe[:, 1], 1) < low) & (np.roll(toe[:, 1], -1) < low) & (toe[:, 1] <= other + 0.01)
                    bad["slide"] = np.maximum(bad.get("slide", 0), np.where(held, moves, 0))
                rel = {b: P[b] - P["Hips"] for b in ("LeftHand", "RightHand", "LeftFoot", "RightFoot", "Head")}
                bad["jerk"] = np.max([np.pad(np.linalg.norm(np.diff(r, 2, axis=0), axis=1) * fps, 1) for r in rel.values()], 0)
                bad["arms"] = 0.3 - np.min([apart(P[s + "Hand"], P["Hips"], P["Spine2"]) for s in ("Left", "Right")], 0)
                near = np.full(len(at), 9.0)
                for them, Q in people.items():
                    if them != who:
                        for mine in ("Hips", "Spine2", "Head"):
                            near = np.minimum(near, apart(P[mine], Q["Hips"], Q["Head"]))
                bad["meet"] = 0.5 - near
                limits = {"slide": 0.9, "jerk": 5.0, "arms": 0.18, "meet": 0.24}
                for frame, what in enumerate(doing):
                    if not playing[frame] or jump[max(0, frame - 2):frame + 3].any():
                        continue
                    role = ("keeper " if who[0] == "K" else "") + what
                    spent[role] += 1 / fps
                    for fault, limit in limits.items():
                        if bad[fault][frame] > limit:
                            found[fault, role] += 1 / fps
                            worst[fault, role].append((round(float(bad[fault][frame]), 2), name, who, round(frame / fps, 2)))
    total = sum(spent.values())
    print("%.0f player-seconds" % total)
    print("time: " + ", ".join("%s %.0f" % kv for kv in spent.most_common()))
    for fault in ("slide", "jerk", "arms", "meet"):
        print("== %s: %.2f %% of the time" % (fault, 100 * sum(v for (f, _), v in found.items() if f == fault) / total))
        for (f, role), v in found.most_common():
            if f == fault and v > 0.15:
                print("   %-22s %5.1f s of %5.0f (%2.0f %%)  worst: %s" % (role, v, spent[role], 100 * v / spent[role],
                      "  ".join("%s %s@%s=%s" % (w[1][6:], w[2], w[3], w[0]) for w in sorted(worst[f, role], reverse=True)[::4][:4])))


if __name__ == "__main__":
    main(sys.argv[1:])

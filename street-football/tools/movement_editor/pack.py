"""Packs the page of the movement editor: the recordings of record.py, his players' bodies and their pictures.

    python3 tools/movement_editor/pack.py <recordings folder> <page folder> [version=0.9.19]     (numpy, Pillow)

Writes in <page folder>: the page (tools/movement_editor/page) and data/: moves.json (the list), moves_<man>.json (the finished poses,
one movement a line), body_<man>.json, <man>_photo.jpg, <man>_relief.jpg. Only finished poses, never the source movement files."""
import base64
import json
import os
import shutil
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../motion_lab"))
import pack as lab  # noqa: E402

GAME = os.path.join(HERE, "../..")
MEN = {"man_2": "Achterbosch", "man_0": "Kanderé", "man_1": "Benzerrak"}


def b64(array):
    return base64.b64encode(array.tobytes()).decode()


def frames_of(path, case):
    """The pictures kept of a recording: [(pose, ball)], and the name of each bone."""
    data = json.load(open(path))
    if isinstance(data, list):
        rows = [(r["frame"], r["pose"], r["ball"]) for r in data]
        names = data[0]["names"]
    else:
        one = next(iter(data.values()))
        rows = [(i, p, b) for i, (p, b) in enumerate(zip(one["poses"], one["ball"]))]
        names = one["names"]
    return names, [(p, b) for f, p, b in rows if case["from"] <= f <= case["to"]]


def touches(rows):
    """When a foot plays the ball: [picture, side (0 left, 1 right)], where the ball changes its way or speed at once."""
    ball = np.array([b for _, b in rows])
    speed = np.diff(ball, axis=0) * 60
    out = []
    for f in range(1, len(speed)):
        if np.linalg.norm(speed[f] - speed[f - 1]) < 0.9:
            continue
        side, weight = max((rows[k][0]["ball_foot"] for k in range(max(0, f - 2), min(len(rows), f + 2))), key=lambda s: s[1])
        if weight > 0.5 and (not out or f - out[-1][0] > 5):
            out.append([f, 1 if side > 0 else 0])
    return out


def move(path, case):
    names, rows = frames_of(path, case)
    base = np.array([p["at"] + p["turn"] + [p["scale"]] + p["hips"] + b for p, b in rows], "<f4")
    turns = np.array([sum(p["bones"], []) for p, _ in rows])
    plays = [[[q[0], round(q[1], 4), round(q[2], 3), int(q[3]), int(q[4])] for q in p["plays"] if q[2] > 0.02] for p, _ in rows]
    down = "".join(str(int(p["down"][0]) + 2 * int(p["down"][1])) for p, _ in rows)
    return names, {"id": case["id"], "frames": len(rows), "touches": touches(rows), "down": down, "base": b64(base),
                   "turns": b64(np.round(turns * 32767).astype("<i2")), "plays": plays}


def body(man, names):
    path = os.path.join(lab.ART, man + ".glb")
    doc, _ = lab.read_glb(path)
    turns = [[round(v, 7) for v in doc["nodes"][j].get("rotation", [0, 0, 0, 1])] for j in doc["skins"][0]["joints"]]
    out = lab.body(path, set())
    for bone, turn in zip(out["bones"], turns):
        bone["q"] = turn
    out.update({"names": names, "flesh": json.load(open(os.path.join(GAME, "data/config/flesh.json")))})
    out["flesh"].pop("_note", None)
    return out


def main(recordings, out, options):
    cases = json.load(open(os.path.join(HERE, "cases.json")))
    data = os.path.join(out, "data")
    os.makedirs(data, exist_ok=True)
    for name in os.listdir(os.path.join(HERE, "page")):
        shutil.copy(os.path.join(HERE, "page", name), out)
    men = [m for m in MEN if os.path.exists(os.path.join(recordings, cases[0]["id"] + "." + m + ".json"))]
    for man in men:
        lines, names = [], None
        for case in cases:
            path = os.path.join(recordings, "%s.%s.json" % (case["id"], man))
            if os.path.exists(path):
                names, line = move(path, case)
                lines.append(json.dumps(line, separators=(",", ":")))
        open(os.path.join(data, "moves_%s.json" % man), "w").write("[\n" + ",\n".join(lines) + "\n]\n")
        json.dump(body(man, names), open(os.path.join(data, "body_%s.json" % man), "w"), separators=(",", ":"))
        for part, size in (("photo", 2048), ("relief", 1024)):
            picture = lab.picture("%s_%s.png" % (man, part), (size, size))
            open(os.path.join(data, "%s_%s.jpg" % (man, part)), "wb").write(base64.b64decode(picture.split(",", 1)[1]))
    listed = {"version": options.get("version", "0.9.19"), "men": [{"id": m, "name": MEN[m]} for m in men],
              "moves": [{k: c[k] for k in ("id", "group", "name", "man")} for c in cases]}
    json.dump(listed, open(os.path.join(data, "moves.json"), "w"), ensure_ascii=False, indent=1)
    for folder, _, files in os.walk(out):
        for f in sorted(files):
            print("%-28s %5d kB" % (os.path.relpath(os.path.join(folder, f), out), os.path.getsize(os.path.join(folder, f)) // 1024))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], dict(a.split("=", 1) for a in sys.argv[3:]))

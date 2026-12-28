"""Plays the movements of cases.json with the game's own code and writes what the page of the movement editor needs.

    python3 tools/movement_editor/record.py <folder> [only=roulette,shot_a] [men=man_0,man_1,man_2] [edits=<file.json>]

<folder>/<movement>.<man>.json: the dumps of the test films (bones=pose). Several at once, one per processor. Godot 4.7.2
must have imported the project (godot --headless --path . --import)."""
import json
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.join(HERE, "../..")
MEN = ["man_0", "man_1", "man_2"]


def cases():
    return json.load(open(os.path.join(HERE, "cases.json")))


def record(out, case, man, more):
    path = os.path.join(out, "%s.%s.json" % (case["id"], man))
    run = subprocess.run(["godot", "--headless", "--path", GAME, "res://tests/%s_film.tscn" % case["film"], "--", "bones=pose", "dump=" + path, "man=" + man]
                         + case["args"] + more, capture_output=True, text=True, timeout=170)
    wrong = [l for l in (run.stdout + run.stderr).splitlines() if "SCRIPT ERROR" in l or "Parse Error" in l]
    return case["id"], man, wrong or ([] if os.path.exists(path) else ["nothing written"])


def main(out, options):
    os.makedirs(out, exist_ok=True)
    only = options.get("only", "").split(",") if options.get("only") else None
    men = options.get("men", ",".join(MEN)).split(",")
    more = ["edits=" + os.path.abspath(options["edits"])] if "edits" in options else []
    jobs = [(c, m) for c in cases() if not only or c["id"] in only for m in men]
    with ThreadPoolExecutor(os.cpu_count()) as pool:
        for name, man, wrong in pool.map(lambda j: record(out, *j, more), jobs):
            if wrong:
                print(name, man, "FAILED:", wrong[0])
    print("%d recordings in %s" % (len(jobs), out))


if __name__ == "__main__":
    main(sys.argv[1], dict(a.split("=", 1) for a in sys.argv[2:]))

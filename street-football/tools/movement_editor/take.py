"""Puts what the user sent from the page into the game: data/config/hand_edits.json (HandEdits).

    python3 tools/movement_editor/take.py <items.json> [only=id,id] [out=<file>]    adds or replaces these changes
    python3 tools/movement_editor/take.py drop=id,id                                takes them out again

items.json: the documents of the page's collection "items" (a list, {"id": document}, or the file of db_list with as_file). Only the numbers of a change are taken:
a note is for a person to read. What is not a known movement or bone, or is out of any body's reach, is refused."""
import json
import math
import os
import re
import sys

GAME = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../..")
EDITS = os.path.join(GAME, "data/config/hand_edits.json")
BONES = {"Spine", "Spine1", "Spine2", "Neck", "Head"} | {s + b for s in ("Left", "Right") for b in ("Shoulder", "Arm", "ForeArm", "Hand", "ToeBase")}
TIMES = ("at", "before", "after", "hold_before", "hold_after", "full")


def number(value, most):
    value = float(value)
    if not math.isfinite(value) or abs(value) > most:
        raise ValueError("%s is out of reach" % value)
    return round(value, 4)


def three(values, most):
    if len(values) != 3:
        raise ValueError("not three numbers")
    return [number(v, most) for v in values]


def taken(item, movements):
    """The change as the game keeps it; ValueError when something is not right."""
    edit = item["edit"]
    if not re.fullmatch(r"[a-z0-9]{1,40}", item["id"]):
        raise ValueError("strange id")
    if not edit["movements"] or any(m not in movements for m in edit["movements"]):
        raise ValueError("unknown movement")
    out = {"id": item["id"], "movements": list(edit["movements"]), **{k: number(edit.get(k, 0.0), 100) for k in TIMES}, "both": bool(edit.get("both"))}
    if "hips" in edit:
        out["hips"] = {"move": three(edit["hips"]["move"], 0.6), "turn": three(edit["hips"]["turn"], 3.2)}
    for bone, turn in edit.get("turns", {}).items():
        if bone not in BONES:
            raise ValueError("unknown bone")
        out.setdefault("turns", {})[bone] = three(turn, 3.2)
    for side, foot in edit.get("feet", {}).items():
        if side not in ("Left", "Right"):
            raise ValueError("unknown foot")
        out.setdefault("feet", {})[side] = {"move": three(foot["move"], 1.5), "turn": three(foot["turn"], 3.2), "swivel": number(foot["swivel"], 3.2)}
    return out


def documents(path):
    """The documents of the page, in any of the forms they are saved in."""
    text = open(path).read()
    try:
        read = json.loads(text)
    except json.JSONDecodeError:
        read = [json.loads(line) for line in text.splitlines() if line.strip()]
    if isinstance(read, dict):
        read = [read] if "data" in read else list(read.values())
    return [i.get("data", i) for i in read if isinstance(i, dict)]


def main(items, options):
    out = options.get("out", EDITS)
    data = json.load(open(EDITS))
    drop = set(filter(None, options.get("drop", "").split(",")))
    data["edits"] = [e for e in data["edits"] if e["id"] not in drop]
    if items:
        read = documents(items)
        only = options.get("only", "").split(",") if options.get("only") else None
        movements = json.load(open(os.path.join(GAME, "data/config/body.json")))["model_clips"]
        for item in sorted((i for i in read if i.get("kind") == "change" and (not only or i["id"] in only)), key=lambda i: i["order"]):
            try:
                edit = taken(item, movements)
            except (KeyError, TypeError, ValueError) as wrong:
                print("refused", str(item.get("id"))[:40], "-", wrong)
                continue
            data["edits"] = [e for e in data["edits"] if e["id"] != edit["id"]] + [edit]
            print("taken", edit["id"], "+".join(edit["movements"]), "at", edit["at"])
    with open(out, "w") as f:
        json.dump(data, f, indent="\t", ensure_ascii=False)
        f.write("\n")
    print("%d changes in %s" % (len(data["edits"]), os.path.relpath(out)))


if __name__ == "__main__":
    args = sys.argv[1:]
    main(args[0] if args and "=" not in args[0] else None, dict(a.split("=", 1) for a in args if "=" in a))

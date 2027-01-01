"""Which bone is which: data/config/bones.json, the same file as the game reads (scripts/gameplay/bone_names.gd)."""
import json
import os

with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../data/config/bones.json"), encoding="utf-8") as _f:
    _MAP = json.load(_f)


def names(skeleton):
    """{our bone: its name in that skeleton} ("ours", "100style", "rokoko", "cmu")"""
    return dict(_MAP["skeletons"][skeleton])


def bare(bone):
    """Without what some programs write before every name."""
    name = bone.split(":")[-1]
    for before in _MAP["prefixes"]:
        if name.startswith(before):
            name = name[len(before):].lstrip("_0123456789")
    return name


def known(there):
    """The first skeleton of the list that has all its bones among `there` (None: none)."""
    there = {bare(b) for b in there}
    return next((kind for kind, bones in _MAP["skeletons"].items() if there.issuperset(bones.values())), None)

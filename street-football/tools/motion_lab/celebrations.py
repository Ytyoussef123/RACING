"""Makes the page of the goal celebrations alone, from the films of tests/celebration_film.tscn.

    python3 tools/motion_lab/celebrations.py <out folder> before=<a.json,b.json...> after=<a.json,b.json...>

The page is index.html with only these situations ("Après un but" in its GROUPS), without the other parts."""
import json
import os
import re
import shutil
import sys
import tempfile

import pack


def joined(paths, out):
    """Several films in one recording."""
    all_of = None
    for path in paths.split(","):
        film = json.load(open(path))
        if all_of is None:
            all_of = film
        else:
            all_of["cases"].update(film["cases"])
            all_of["looks"].update(film["looks"])
    json.dump(all_of, open(out, "w"))
    return out


def main(out, sources):
    with tempfile.TemporaryDirectory() as folder:
        pack.main(out, {k: joined(v, os.path.join(folder, k + ".json")) for k, v in sources.items()})
    for part in ("series.js", "tactics.js"):
        shutil.copy(os.path.join(pack.HERE, part), out)
    path = os.path.join(out, "index.html")
    page = open(path).read()
    page = page.replace("<title>Mouvements des joueurs</title>", "<title>Joies après un but</title>")
    page = re.sub(r'(<meta name="claude:search" content=")[^"]*', r"\1Visionneuse 3D des joies après un but du jeu de football de rue : "
                  "glissade sur les genoux, bras levés, saut tourné. On compare avant et nouveau, au ralenti et de tous les côtés, "
                  "et on peut noter ses remarques.", page)
    page = page.replace('<script src="series.js">', '<script>window.only="celebrate_knees"</script>\n<script src="series.js">')
    open(path, "w").write(page)


if __name__ == "__main__":
    main(sys.argv[1], dict(a.split("=", 1) for a in sys.argv[2:]))

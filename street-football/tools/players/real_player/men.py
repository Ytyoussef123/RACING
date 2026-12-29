"""Which man is made (REAL_MAN, his number: 0 when nothing is said) and what is only his: the heights of his armpits,
the signs of a maker, the stains."""

import os

TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WHO = int(os.environ.get("REAL_MAN", "0"))
BODIES = os.path.join(TOOLS, "../../assets/art/players/bodies")
MAN = os.path.join(BODIES, "man_%d.glb" % WHO)
# how high the cut between sleeve and shirt goes on each side (m)
TOPS = [{"Left": 1.357, "Right": 1.365}, {"Left": 1.36, "Right": 1.36}, {"Left": 1.36, "Right": 1.36}][WHO]
# the walls of cloth under his arms: cut from his shirt where it is no lighter than this (0 to 255; 256: a shirt with a pattern, anywhere)
PLAIN = [30, 30, 256][WHO]
# crumbs of another color on plain dark cloth: between which heights, lighter than this (0 to 255), smaller than this (m)
CRUMBS = [None, (0.66, 1.3, 40, 0.07), None][WHO]


def _white(c):
    return c.min(1) > 120


def _skin(c):
    return (c[:, 0] - c[:, 2] > 25) & (c[:, 0] - c[:, 2] < 110) & (c[:, 0] > 60)


def _purple(c):
    return (c[:, 2] > c[:, 1] + 25) & (c.max(1) < 120)


def _orange(c):
    return (c[:, 0] - c[:, 2] > 0.48 * c[:, 0]) & (c[:, 0] > 70)


def _black(c):
    return c.max(1) < 40


# where two clothes meet in a fold: under this height one, over that height the other, on which side (0: both), then for the
# cloth above and for what is below: which colors do not belong there, which ones give the color to paint, which are never painted
FOLDS = [
    [],
    [(0.585, 0.665, k, (lambda c: _skin(c) & ~_orange(c), _black, _orange), None) for k in (1, -1)],
    [(0.835, 0.90, 0, (_white, _purple, None), (_purple, _white, None))],
][WHO]

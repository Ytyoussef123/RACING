"""Movements rebuilt moment by moment from how people do them (right foot), when a recording is the limit.

The ground pass: the recorded one was a hard kick at a ball that lies still, the chest thrown back and the
leg up to the hip. A person who passes to a teammate steps beside the ball with a bent knee, opens the hips
and the foot, keeps the chest over the ball, and lets the foot follow the ball low. The arm across the kicking leg
opens behind him, then comes forward as the leg goes through; the shoulders turn against the hips.
0 is the contact, `CONTACT` seconds from the start.

A body looks along +Z, his left is +X, the ground is y = 0; everything is measured from his hips, which
the game moves. Meters, degrees, seconds (the keys are those of keyed_moves)."""
import keyed_moves

CONTACT = 0.42
PASS = {
    "time": [-.42, -.30, -.20, -.12, -.05, 0, .06, .13, .22, .32, .44, .58],
    "hips": [[0, y, 0] for y in (.995, .98, .96, .95, .945, .945, .955, .965, .975, .985, .99, .995)],
    # Turned to his left, leaning ahead, leaning to his left (over the standing foot).
    "pelvis": [[0, 3, 0], [-8, 5, 1], [-20, 7, 3], [-28, 9, 5], [-20, 10, 7], [-8, 9, 7], [4, 6, 6], [10, 3, 4], [8, 3, 2], [4, 3, 1],
               [1, 3, 0], [0, 3, 0]],
    "chest": [[0, 4, 0], [4, 7, 1], [10, 10, 2], [14, 13, 3], [10, 15, 4], [2, 16, 4], [-8, 14, 4], [-14, 12, 3], [-12, 9, 2], [-6, 7, 1],
              [-2, 5, 0], [0, 4, 0]],
    # The standing foot steps beside the ball, lands on its heel, and his weight goes over it.
    "left_foot": [[.11, .09, .02], [.11, .16, -.04], [.10, .17, .16], [.09, .11, .20], [.07, .09, .15], [.05, .09, .10], [.04, .09, .06],
                  [.04, .09, .03], [.06, .09, 0], [.10, .09, -.02], [.11, .09, 0], [.11, .09, .02]],
    "left_knee": [[.1, 1], [.1, 1], [.05, 1], [0, 1], [0, 1], [0, 1], [0, 1], [.05, 1], [.1, 1], [.1, 1], [.1, 1], [.1, 1]],
    "left_turn": [[6, 0, 0], [6, 22, 0], [4, -10, 0], [2, -8, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0], [2, 0, 0], [4, 0, 0], [6, 0, 0],
                  [6, 0, 0]],
    # Back with the knee folded, then through the ball with the inside of the foot, and low after it.
    "right_foot": [[-.11, .09, 0], [-.11, .11, -.14], [-.13, .21, -.33], [-.15, .30, -.42], [-.16, .18, -.20], [-.13, .12, .16],
                   [-.13, .17, .42], [-.12, .27, .56], [-.12, .28, .52], [-.12, .18, .36], [-.12, .09, .20], [-.11, .09, .02]],
    "right_knee": [[-.1, 1], [-.15, 1], [-.25, 1], [-.4, 1], [-.55, 1], [-.6, 1], [-.55, 1], [-.45, 1], [-.35, 1], [-.25, 1], [-.15, 1],
                   [-.1, 1]],
    "right_turn": [[-8, 0, 0], [-12, 25, 0], [-25, 42, 0], [-45, 36, 0], [-66, 8, 0], [-74, -8, 0], [-70, -12, 0], [-58, -10, 0], [-40, -5, 0],
                   [-24, 0, 0], [-14, 0, 0], [-8, 0, 0]],
    "left_arm": [[.25, -.95, 0], [.42, -.88, -.15], [.62, -.72, -.28], [.74, -.58, -.32], [.74, -.60, -.10], [.66, -.68, .15],
                 [.52, -.74, .38], [.40, -.78, .48], [.34, -.84, .40], [.30, -.91, .25], [.27, -.95, .10], [.25, -.96, .02]],
    "left_fore": [[.02, -.9, .4], [.2, -.7, .55], [.5, -.55, .55], [.66, -.42, .5], [.55, -.35, .68], [.30, -.25, .88], [-.02, -.15, .98],
                  [-.25, -.12, .95], [-.2, -.3, .92], [-.08, -.55, .82], [0, -.78, .6], [.02, -.9, .4]],
    "right_arm": [[-.25, -.95, 0], [-.30, -.92, .15], [-.34, -.88, .30], [-.36, -.86, .34], [-.40, -.87, .15], [-.46, -.85, -.10],
                  [-.50, -.78, -.34], [-.50, -.74, -.44], [-.42, -.82, -.34], [-.34, -.91, -.18], [-.28, -.95, -.05], [-.25, -.96, .02]],
    "right_fore": [[-.02, -.9, .4], [0, -.6, .78], [.05, -.4, .9], [.05, -.35, .92], [0, -.5, .85], [-.1, -.7, .7], [-.2, -.82, .5],
                   [-.22, -.85, .42], [-.15, -.82, .5], [-.08, -.85, .48], [-.04, -.88, .44], [-.02, -.9, .4]],
}


# Standing with the ball, about to pass: one foot beside it, the other behind on its toes; he shifts his weight a little.
READY = {
    "time": [0, .45, .9],
    "hips": [[0, .955, 0], [0, .945, 0], [0, .955, 0]],
    "pelvis": [[-10, 6, 2], [-12, 7, 3], [-13, 6, 4]],
    "chest": [[3, 9, 1], [4, 11, 2], [6, 10, 2]],
    "left_foot": [[.09, .09, .20], [.09, .09, .20], [.09, .09, .20]],
    "left_knee": [[.05, 1]] * 3,
    "left_turn": [[3, 0, 0]] * 3,
    "right_foot": [[-.13, .15, -.24]] * 3,
    "right_knee": [[-.25, 1]] * 3,
    "right_turn": [[-24, 34, 0], [-24, 35, 0], [-24, 36, 0]],
    "left_arm": [[.42, -.89, -.12], [.44, -.88, -.14], [.47, -.86, -.16]],
    "left_fore": [[.16, -.66, .66], [.18, -.62, .68], [.22, -.6, .68]],
    "right_arm": [[-.36, -.92, .10], [-.37, -.92, .13], [-.38, -.91, .16]],
    "right_fore": [[-.02, -.62, .74], [0, -.58, .78], [0, -.55, .8]],
}


def _from_contact(keys):
    return keyed_moves.played({**keys, "time": [t + CONTACT for t in keys["time"]]})


MOVEMENTS = {"passe_humaine": _from_contact(PASS), "passe_prete": keyed_moves.played(READY)}

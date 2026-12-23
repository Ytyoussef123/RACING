"""Movements posed by hand on the players' skeleton, from still images of real ones (right foot).

The inside-foot ground pass: the left foot stands beside the ball, the heel comes up behind while the
leg turns out, the inside of the foot goes square through the ball, then that foot is set down and
takes the weight.
The roulette: the right foot sends the ball to his left, the left foot lands beside it, the right sole
stops it while he spins to his left, the left sole drags it to his right, and he goes that way.
The sharp turn (to his right): the right foot goes round the ball and brings it back, the left leg stretches
out to brake, chest up, then he pushes off it. The game turns the player, the feet are in his own frame.
The standing tackle (0 is the contact): a long stride, the inside of the right foot goes through the ball,
arms wide, chest up; he lands on that foot and runs on. The one who loses the ball leans back away from him,
on his left leg, the right leg left in front, the right arm out, then steps back into his run.
The control of a falling ball (0 is the contact): on his left leg, knee bent, arms wide, the right foot comes up
to meet it at the height of his knee, goes down with it, lets it drop and is set down behind it.

A body looks along +Z, his left is +X, the ground is y = 0. Meters, degrees, seconds (pass: 0 is the contact)."""
import json
import os

import numpy as np

import mocap

FPS = 120
BEFORE = .36  # the contact comes this long after the movement starts
AFTER = .56
# A foot: ankle place, way the knee points (side, ahead), then [turned to his left, heel up, turned on its sole].
PASS = {
    "time": [-.36, -.28, -.21, -.15, -.10, -.05, 0, .05, .11, .18, .27, .38, .56],
    "hips": [[0, .985, 0], [0, .97, 0], [0, .965, 0], [0, .965, 0], [0, .96, 0], [0, .955, 0], [0, .955, 0], [0, .955, 0], [0, .955, .02],
             [0, .955, .02], [0, .96, .01], [0, .97, 0], [0, .985, 0]],
    # Hips: turned to his left, leaning ahead, leaning to his left.
    "pelvis": [[0, 5, 0], [-8, 5, 1], [-16, 5, 3], [-20, 5, 5], [-16, 4, 6], [-4, 3, 6], [6, 2, 6], [12, 2, 5], [15, 4, 3], [13, 5, 1],
               [9, 4, 0], [5, 4, 0], [0, 3, 0]],
    "chest": [[3, 8, 0], [6, 7, 0], [10, 5, -1], [12, 5, -2], [10, 5, -2], [4, 6, -2], [-2, 6, -2], [-7, 6, -2], [-9, 7, -1], [-7, 7, 0],
              [-5, 8, 0], [-2, 7, 0], [0, 5, 0]],
    "left_foot": [[.10, .12, .20], [.10, .09, .16], [.10, .09, .08], [.10, .09, .04], [.10, .09, .02], [.10, .09, 0], [.10, .09, -.02],
                  [.10, .09, -.05], [.10, .10, -.10], [.10, .14, -.20], [.10, .17, -.26], [.10, .15, -.24], [.11, .09, -.12]],
    "left_knee": [[.1, 1]] * 13,
    "left_turn": [[4, -10, 0], [5, 0, 0], [6, 0, 0], [6, 0, 0], [6, 0, 0], [6, 0, 0], [6, 0, 0], [6, 2, 0], [6, 10, 0], [6, 36, 0], [6, 50, 0],
                  [6, 42, 0], [8, 0, 0]],
    "right_foot": [[-.10, .16, -.34], [-.10, .27, -.42], [-.10, .46, -.42], [-.13, .60, -.33], [-.18, .55, -.18], [-.20, .33, .06], [-.17, .14, .27],
                   [-.14, .17, .42], [-.13, .15, .42], [-.14, .10, .33], [-.14, .09, .24], [-.14, .09, .17], [-.13, .09, .06]],
    "right_knee": [[-.1, 1], [-.12, 1], [-.25, 1], [-.5, 1], [-.75, 1], [-.85, 1], [-.75, 1], [-.6, 1], [-.5, 1], [-.4, 1], [-.35, 1], [-.3, 1],
                   [-.15, 1]],
    "right_turn": [[-5, 40, 0], [-6, 72, -5], [-6, 98, -25], [-10, 96, -52], [-28, 66, -45], [-64, 14, -16], [-82, -6, 0], [-74, -10, 0], [-62, -8, 0],
                   [-52, 0, 0], [-46, 0, 0], [-38, 0, 0], [-16, 0, 0]],
    # Arms: the way of the upper arm, then of the forearm. The elbows stay bent all along.
    "left_arm": [[.45, -.82, -.35], [.55, -.74, -.4], [.62, -.67, -.42], [.65, -.62, -.44], [.66, -.6, -.46], [.66, -.6, -.48], [.65,
                 -.6, -.5], [.63, -.61, -.5], [.61, -.63, -.48], [.57, -.68, -.44], [.51, -.75, -.38], [.43, -.83, -.28], [.28, -.95,
                 -.05]],
    "left_fore": [[-.1, -.35, .9], [-.2, -.34, .88], [-.28, -.36, .84], [-.34, -.4, .8], [-.38, -.42, .78], [-.38, -.44, .76], [-.38,
                  -.45, .76], [-.36, -.43, .78], [-.32, -.4, .82], [-.26, -.36, .86], [-.18, -.34, .9], [-.1, -.38, .9], [0, -.7, .7]],
    "right_arm": [[-.42, -.84, -.28], [-.5, -.76, -.32], [-.56, -.7, -.32], [-.6, -.67, -.3], [-.62, -.66, -.28], [-.62, -.67, -.26],
                  [-.6, -.69, -.24], [-.58, -.71, -.22], [-.56, -.73, -.22], [-.52, -.77, -.22], [-.46, -.82, -.24], [-.4, -.87, -.2],
                  [-.26, -.96, -.04]],
    "right_fore": [[.05, -.3, .94], [-.02, -.28, .95], [-.08, -.28, .95], [-.14, -.28, .94], [-.18, -.27, .94], [-.2, -.25, .94], [-.18,
                   -.22, .95], [-.14, -.2, .96], [-.08, -.2, .97], [-.02, -.24, .96], [.02, -.3, .94], [.02, -.38, .92], [0, -.7, .7]],
}
# The long pass: he comes at an angle, hips open to his right, leans away to his left while the standing foot
# holds beside the ball, and sweeps the foot under it, low; the leg follows through short, and he walks on.
LONG = {
    "time": [-.36, -.27, -.20, -.14, -.08, -.04, 0, .05, .10, .16, .26, .38, .56],
    "hips": [[0, y, 0] for y in (.97, .96, .95, .94, .92, .91, .90, .91, .92, .92, .94, .96, .985)],
    "pelvis": [[-28, 4, 2], [-44, 3, 6], [-52, 2, 10], [-54, 0, 13], [-52, -2, 15], [-46, -3, 16], [-38, -3, 16], [-32, -3, 15], [-26, -1, 13],
               [-18, 1, 10], [-4, 4, 3], [0, 4, 0], [0, 3, 0]],
    "chest": [[-20, 6, 3], [-38, 6, 6], [-46, 6, 8], [-50, 6, 10], [-52, 7, 11], [-50, 8, 12], [-48, 9, 12], [-45, 9, 12], [-40, 9, 11],
              [-32, 9, 9], [-8, 7, 3], [0, 6, 0], [0, 5, 0]],
    "left_foot": [[-.02, .12, .34], [-.10, .09, .28], [-.14, .09, .24], [-.17, .09, .20], [-.20, .09, .17], [-.20, .09, .15], [-.20, .09, .13],
                  [-.20, .09, .10], [-.19, .09, .06], [-.15, .10, 0], [-.02, .16, -.12], [.06, .14, -.10], [.10, .09, 0]],
    "left_knee": [[-.1, 1]] * 13,
    "left_turn": [[-10, -20, 0], [-8, 0, 0], [-6, 0, 0], [-6, 0, 0], [-6, 0, 0], [-6, 0, 0], [-6, 0, 0], [-6, 0, 0], [-6, 3, 0], [-6, 12, 0],
                  [-4, 34, 0], [0, 26, 0], [5, 0, 0]],
    "right_foot": [[.12, .18, -.50], [.30, .32, -.54], [.36, .44, -.50], [.24, .50, -.44], [.0, .38, -.32], [-.22, .22, -.08], [-.42, .11, .30],
                   [-.48, .17, .50], [-.46, .27, .62], [-.40, .33, .64], [-.10, .16, .46], [-.06, .09, .30], [-.10, .09, .08]],
    "right_knee": [[-.3, 1], [-.6, 1], [-.9, .9], [-1, .8], [-1, .8], [-.9, .9], [-.7, 1], [-.6, 1], [-.5, 1], [-.4, 1], [-.2, 1], [-.1, 1], [-.1, 1]],
    "right_turn": [[-25, 45, 0], [-38, 68, 0], [-44, 76, -6], [-42, 72, -24], [-52, 46, -14], [-60, 24, -4], [-58, 14, 0], [-54, 8, 0],
                   [-48, -5, 0], [-40, -12, 0], [-15, -5, 0], [-8, 0, 0], [-6, 0, 0]],
    "left_arm": [[.35, -.90, -.20]] * 5 + [[.36, -.90, -.24]] * 5 + [[.32, -.92, -.2], [.28, -.94, -.12], [.26, -.96, 0]],
    "left_fore": [[.14, -.95, .15]] * 10 + [[.08, -.85, .4], [.04, -.75, .6], [0, -.7, .7]],
    "right_arm": [[-.42, -.86, .15], [-.46, -.82, .26], [-.48, -.78, .34], [-.48, -.78, .36], [-.48, -.78, .36], [-.47, -.79, .36], [-.46, -.80, .35],
                  [-.45, -.81, .34], [-.44, -.83, .30], [-.42, -.85, .25], [-.36, -.91, .12], [-.3, -.95, .02], [-.26, -.96, 0]],
    "right_fore": [[-.3, -.5, .8]] * 3 + [[-.32, -.48, .8]] * 7 + [[-.2, -.6, .76], [-.08, -.66, .72], [0, -.7, .7]],
}

# The roulette is posed on the ground he crosses ([to his right, ahead] from where he starts), along the
# paths of skills.json, then brought back into his body. A foot: ankle place (right, up, ahead), and
# [where it points, turned to his left like the body; heel up].
ROULETTE = {
    "time": [0, .09, .18, .27, .34, .42, .5, .58, .66, .74, .82, .9, .98, 1.06, 1.2],
    "hips": [.95, .93, .9, .86, .85, .86, .87, .87, .87, .87, .87, .87, .88, .91, .95],
    # Leaning ahead, leaning to his left; then the chest, turned more to his left than the hips.
    "pelvis": [[6, 0], [8, 3], [10, 6], [10, 4], [10, 0], [10, -3], [10, -3], [10, -3], [10, -4], [11, -6], [13, -7], [16, -7], [17,
               -5], [14, -2], [10, 0]],
    "chest": [[0, 10, 0], [6, 13, 3], [2, 16, 4], [4, 18, 0], [12, 20, -2], [18, 22, -2], [20, 22, 0], [20, 21, 0], [18, 20, -2], [16,
              20, -4], [12, 22, -5], [8, 23, -4], [4, 20, -2], [0, 16, 0], [0, 11, 0]],
    "left_foot": [[-.12, .09, .1], [-.13, .12, .08], [-.45, .22, .55], [-.9, .15, 1.1], [-1.0, .09, 1.2], [-1.0, .09, 1.2], [-1.0, .09,
                  1.2], [-.99, .11, 1.19], [-.72, .24, 1.08], [-.1, .32, 1.0], [.3, .3, 1.2], [.72, .22, 1.45], [.98, .1, 1.68], [1.0,
                  .09, 1.7], [1.0, .22, 1.66]],
    "left_turn": [[0, 5], [0, 30], [6, 30], [14, -6], [18, 0], [55, 4], [100, 10], [140, 24], [185, 24], [230, 0], [262, 0], [290, 0],
                  [308, 0], [310, 4], [312, 45]],
    "right_foot": [[.12, .12, .35], [.0, .11, .55], [-.02, .1, .56], [-.03, .17, .57], [-.15, .34, .72], [-.5, .33, 1.05], [-.48, .32,
                   1.05], [-.34, .28, .92], [-.24, .1, .84], [-.22, .09, .84], [-.22, .1, .84], [-.18, .17, .88], [-.06, .34, .96], [.55,
                   .38, 1.42], [1.62, .14, 2.3]],
    "right_turn": [[-20, 0], [0, -4], [8, 6], [16, 42], [22, 50], [36, 26], [85, 4], [125, 5], [165, 12], [200, 4], [232, 6], [262, 34],
                   [285, 60], [300, 64], [312, -8]],
    "left_knee": [[.15, 1]] * 15,
    "right_knee": [[-.2, 1]] * 15,
    "left_arm": [[.35, -.9, -.3], [.5, -.8, -.1], [.62, -.72, .1], [.7, -.66, .1], [.74, -.62, 0], [.76, -.62, -.1], [.76, -.62, -.1],
                 [.74, -.64, 0], [.70, -.68, .1], [.64, -.72, .1], [.56, -.78, 0], [.48, -.84, -.2], [.40, -.86, -.35], [.34, -.88, -.4], [.3, -.9, -.4]],
    "left_fore": [[.05, -.4, .9], [.2, -.35, .85], [.32, -.35, .8], [.4, -.4, .75], [.42, -.4, .7], [.4, -.4, .75], [.36, -.36, .8],
                  [.3, -.34, .85], [.25, -.34, .85], [.2, -.36, .85], [.14, -.4, .85], [.08, -.4, .88], [.04, -.38, .9], [0, -.35, .9], [0, -.35, .9]],
    "right_arm": [[-.35, -.9, .3], [-.48, -.84, .0], [-.6, -.75, -.25], [-.68, -.68, -.3], [-.72, -.66, -.2], [-.72, -.66, -.05], [-.70, -.68, .05],
                  [-.68, -.7, .1], [-.66, -.72, .1], [-.64, -.74, 0], [-.6, -.76, .05], [-.54, -.8, .2], [-.44, -.84, .35], [-.36, -.86, .4], [-.3, -.88, .4]],
    "right_fore": [[-.05, -.3, .95], [-.2, -.35, .88], [-.35, -.42, .8], [-.42, -.45, .72], [-.42, -.42, .75], [-.38, -.38, .8], [-.34, -.35, .82],
                   [-.3, -.34, .85], [-.28, -.35, .85], [-.25, -.35, .85], [-.2, -.3, .9], [-.12, -.2, .95], [-.05, -.1, 1], [0, -.05, 1], [0, -.05, 1]],
}
TURN = {
    "time": [0, .07, .14, .20, .27, .34, .43, .55, .70],
    "hips": [[0, y, 0] for y in (.96, .92, .88, .86, .87, .90, .93, .95, .97)],
    "pelvis": [[0, 4, 0], [6, 0, 0], [12, -3, 0], [14, -3, 0], [12, -1, 0], [8, 3, 0], [4, 6, 0], [0, 7, 0], [0, 6, 0]],
    "chest": [[0, 8, 0], [-4, 5, 0], [-10, 5, 0], [-14, 7, 0], [-14, 10, 0], [-10, 13, 0], [-5, 13, 0], [0, 12, 0], [0, 10, 0]],
    "left_foot": [[.10, .12, -.20], [.13, .22, .05], [.24, .20, .36], [.42, .10, .42], [.52, .09, .16], [.48, .09, -.14], [.30, .13, -.38],
                  [.13, .32, -.30], [.10, .24, .14]],
    "left_knee": [[.2, 1], [.2, 1], [.3, 1], [.5, 1], [.6, .9], [.5, 1], [.3, 1], [.1, 1], [.1, 1]],
    "left_turn": [[4, 25, 0], [6, 25, 0], [10, 0, 0], [16, -4, 0], [20, 0, 0], [16, 8, 0], [10, 34, 0], [4, 60, 0], [2, 10, 0]],
    "right_foot": [[-.10, .10, .16], [-.10, .15, .34], [-.08, .13, .34], [-.12, .10, .18], [-.17, .12, .10], [-.16, .20, .22], [-.13, .13, .32],
                   [-.11, .10, .04], [-.10, .20, -.20]],
    "right_knee": [[-.1, 1], [-.2, 1], [-.35, 1], [-.4, 1], [-.35, 1], [-.3, 1], [-.2, 1], [-.1, 1], [-.1, 1]],
    "right_turn": [[-4, 0, 0], [-8, -4, 0], [-14, 0, 0], [-14, 0, 0], [-12, 6, 0], [-10, 10, 0], [-6, -8, 0], [-4, 0, 0], [-4, 35, 0]],
    "left_arm": [[.40, -.88, -.2], [.60, -.76, .0], [.76, -.62, .14], [.82, -.54, .16], [.80, -.58, .1], [.68, -.72, .0], [.50, -.84, -.15],
                 [.36, -.88, -.3], [.32, -.92, -.2]],
    "left_fore": [[.0, -.4, .9], [.3, -.36, .84], [.52, -.30, .76], [.58, -.26, .74], [.5, -.3, .78], [.34, -.36, .84], [.14, -.4, .88], [0, -.4, .9],
                  [0, -.5, .85]],
    "right_arm": [[-.40, -.88, .1], [-.56, -.80, -.1], [-.70, -.66, -.26], [-.74, -.62, -.26], [-.70, -.68, -.2], [-.58, -.78, -.1],
                  [-.44, -.86, .05], [-.34, -.90, .2], [-.32, -.92, .1]],
    "right_fore": [[0, -.4, .9], [-.26, -.44, .8], [-.42, -.5, .7], [-.44, -.5, .7], [-.36, -.46, .8], [-.24, -.4, .88], [-.1, -.32, .94], [0, -.24, .96],
                   [0, -.4, .9]],
}
STAB = {
    "time": [-.20, -.12, -.06, 0, .06, .13, .22, .32, .45],
    "hips": [[0, y, 0] for y in (.96, .92, .88, .86, .87, .89, .92, .95, .97)],
    "pelvis": [[0, 6, 0], [6, 2, 2], [12, -2, 3], [14, -4, 3], [10, -1, 2], [4, 4, 0], [0, 7, 0], [0, 8, 0], [0, 8, 0]],
    "chest": [[0, 10, 0], [-4, 8, 0], [-8, 5, 0], [-10, 4, 0], [-6, 7, 0], [0, 11, 0], [4, 13, 0], [2, 13, 0], [0, 12, 0]],
    "left_foot": [[.10, .10, .06], [.10, .10, -.12], [.11, .13, -.30], [.11, .17, -.42], [.11, .24, -.44], [.11, .34, -.30], [.10, .30, .06],
                  [.10, .16, .36], [.10, .10, .10]],
    "left_knee": [[.15, 1]] * 9,
    "left_turn": [[4, 0, 0], [6, 14, 0], [8, 34, 0], [8, 46, 0], [6, 60, 0], [4, 70, 0], [2, 30, 0], [2, -6, 0], [2, 0, 0]],
    "right_foot": [[-.10, .22, -.30], [-.12, .24, .08], [-.14, .17, .42], [-.12, .13, .58], [-.10, .12, .60], [-.10, .10, .36], [-.10, .10, .02],
                   [-.10, .20, -.36], [-.10, .36, -.34]],
    "right_knee": [[-.1, 1], [-.3, 1], [-.5, 1], [-.6, 1], [-.4, 1], [-.2, 1], [-.1, 1], [-.1, 1], [-.1, 1]],
    "right_turn": [[-4, 50, 0], [-20, 20, 0], [-46, -4, 0], [-58, -8, 0], [-44, -10, 0], [-20, 0, 0], [-6, 4, 0], [-4, 40, 0], [-4, 70, 0]],
    "left_arm": [[.40, -.86, .2], [.62, -.72, .2], [.78, -.56, .2], [.84, -.48, .16], [.78, -.58, .1], [.62, -.76, -.1], [.44, -.84, -.3],
                 [.34, -.88, .0], [.30, -.92, .2]],
    "left_fore": [[0, -.3, .95], [.3, -.3, .85], [.5, -.28, .8], [.56, -.26, .76], [.44, -.3, .82], [.24, -.34, .88], [.06, -.36, .92], [0, -.3, .95],
                  [0, -.3, .95]],
    "right_arm": [[-.40, -.84, -.3], [-.58, -.74, -.3], [-.74, -.58, -.3], [-.80, -.52, -.28], [-.74, -.62, -.2], [-.58, -.78, .1], [-.42, -.84, .3],
                  [-.34, -.90, .1], [-.32, -.90, -.2]],
    "right_fore": [[0, -.3, .95], [-.26, -.36, .86], [-.44, -.4, .78], [-.46, -.4, .76], [-.36, -.38, .82], [-.2, -.32, .9], [-.04, -.26, .96],
                   [0, -.3, .95], [0, -.34, .94]],
}
ROBBED = {
    "time": [0, .07, .15, .25, .35, .47, .62, .80],
    "hips": [[0, y, 0] for y in (.95, .91, .88, .87, .88, .91, .94, .97)],
    # Leaning back and to his left, away from the leg that comes through.
    "pelvis": [[0, 2, 0], [6, -6, 3], [10, -12, 5], [10, -13, 6], [8, -9, 5], [4, -1, 2], [0, 5, 0], [0, 6, 0]],
    "chest": [[0, 8, 0], [4, -2, 4], [8, -9, 7], [8, -10, 7], [6, -5, 5], [2, 5, 2], [0, 11, 0], [0, 11, 0]],
    "left_foot": [[.10, .10, .02], [.13, .09, -.06], [.15, .09, -.12], [.15, .09, -.12], [.14, .09, -.12], [.12, .12, -.20], [.10, .28, -.16],
                  [.10, .12, .26]],
    "left_knee": [[.25, 1]] * 8,
    "left_turn": [[4, 0, 0], [12, 0, 0], [16, 0, 0], [16, 0, 0], [14, 4, 0], [8, 28, 0], [4, 50, 0], [4, 0, 0]],
    "right_foot": [[-.10, .12, .20], [-.13, .15, .36], [-.14, .13, .42], [-.14, .11, .40], [-.13, .10, .34], [-.11, .10, .20], [-.10, .10, .0],
                   [-.10, .18, -.30]],
    "right_knee": [[-.15, 1]] * 8,
    "right_turn": [[-4, 0, 0], [-10, -12, 0], [-12, -14, 0], [-12, -10, 0], [-10, -4, 0], [-6, 0, 0], [-4, 4, 0], [-4, 36, 0]],
    "left_arm": [[.40, -.88, -.1], [.56, -.78, -.2], [.64, -.70, -.28], [.64, -.70, -.28], [.58, -.76, -.2], [.46, -.86, .0], [.36, -.90, .1],
                 [.32, -.92, -.1]],
    "left_fore": [[0, -.4, .9], [.2, -.4, .86], [.3, -.42, .82], [.3, -.42, .82], [.24, -.42, .84], [.1, -.4, .9], [0, -.38, .92], [0, -.4, .9]],
    "right_arm": [[-.42, -.86, .1], [-.70, -.62, .24], [-.86, -.40, .30], [-.88, -.38, .28], [-.80, -.52, .2], [-.58, -.78, .1], [-.38, -.90, .0],
                  [-.32, -.92, .1]],
    "right_fore": [[0, -.4, .9], [-.46, -.3, .82], [-.70, -.2, .68], [-.70, -.2, .68], [-.54, -.28, .78], [-.24, -.38, .88], [-.04, -.4, .9],
                   [0, -.4, .9]],
}
CONTROL = {
    "time": [-.36, -.27, -.18, -.09, 0, .10, .20, .30, .40, .52, .66],
    "hips": [[0, y, 0] for y in (.96, .94, .93, .925, .925, .925, .925, .93, .94, .955, .97)],
    "pelvis": [[0, 4, 0], [2, 1, 2], [4, -4, 3], [6, -8, 4], [8, -10, 4], [7, -8, 4], [6, -5, 4], [4, 0, 3], [2, 4, 1], [0, 6, 0], [0, 6, 0]],
    "chest": [[0, 6, 0], [-2, 3, 0], [-4, 0, 0], [-5, -2, 0], [-6, -2, 0], [-5, 1, 0], [-4, 4, 0], [-2, 8, 0], [0, 10, 0], [0, 10, 0], [0, 9, 0]],
    "left_foot": [[.08, .09, .0]] * 11,
    "left_knee": [[.2, 1]] * 11,
    "left_turn": [[8, 0, 0]] * 11,
    "right_foot": [[-.10, .12, -.10], [-.11, .20, .04], [-.12, .34, .24], [-.12, .50, .44], [-.12, .58, .54], [-.12, .47, .52], [-.12, .33, .48],
                   [-.12, .21, .42], [-.12, .15, .32], [-.12, .10, .20], [-.12, .09, .14]],
    "right_knee": [[-.1, 1], [-.12, 1], [-.15, 1], [-.18, 1], [-.2, 1], [-.2, 1], [-.2, 1], [-.18, 1], [-.15, 1], [-.12, 1], [-.1, 1]],
    "right_turn": [[-4, 34, 0], [-6, 26, 0], [-8, 4, 0], [-8, -18, 0], [-8, -26, 0], [-8, -16, 0], [-8, -6, 0], [-8, 8, 0], [-8, 12, 0], [-8, 4, 0],
                   [-8, 0, 0]],
    "left_arm": [[.36, -.92, .1], [.52, -.80, .3], [.66, -.62, .42], [.74, -.50, .45], [.76, -.46, .46], [.74, -.50, .45], [.68, -.60, .42], [.58, -.72, .36],
                 [.46, -.84, .26], [.36, -.92, .16], [.30, -.95, .08]],
    "left_fore": [[.1, -.7, .7], [.3, -.44, .84], [.44, -.28, .85], [.5, -.2, .84], [.5, -.18, .84], [.48, -.22, .84], [.42, -.32, .84], [.32, -.46, .82],
                  [.2, -.6, .78], [.1, -.68, .72], [0, -.7, .7]],
    "right_arm": [[-.36, -.92, -.05], [-.54, -.82, -.16], [-.70, -.66, -.26], [-.78, -.55, -.3], [-.80, -.52, -.3], [-.78, -.56, -.3], [-.72, -.65, -.26],
                  [-.62, -.76, -.2], [-.48, -.86, -.12], [-.36, -.92, -.04], [-.30, -.95, .02]],
    "right_fore": [[-.1, -.7, .7], [-.34, -.7, .6], [-.56, -.66, .46], [-.66, -.62, .4], [-.68, -.6, .4], [-.66, -.62, .4], [-.58, -.68, .44], [-.44, -.74, .5],
                   [-.26, -.74, .6], [-.1, -.72, .68], [0, -.7, .7]],
}
SKILLS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../data/config/skills.json")
START_SPEED = 3.6  # how fast he usually comes (m/s)


def _smooth(times, values, at, out=0.0):
    """A curve through the keys, leaving the first at the speed `out` (as RouletteMove._curve)."""
    t, v = np.array(times), np.array(values, dtype=float)
    slope = np.empty_like(v)
    for k in range(len(t)):
        a, b = max(0, k - 1), min(len(t) - 1, k + 1)
        slope[k] = (v[b] - v[a]) / (t[b] - t[a])
    slope[0] = out
    at = np.clip(at, t[0], t[-1])
    i = np.clip(np.searchsorted(t, at, side="right") - 1, 0, len(t) - 2)
    shape = (-1,) + (1,) * (v.ndim - 1)
    h = (t[i + 1] - t[i]).reshape(shape)
    u = ((at - t[i]) / (t[i + 1] - t[i])).reshape(shape)
    return ((2 * u**3 - 3 * u**2 + 1) * v[i] + (u**3 - 2 * u**2 + u) * h * slope[i]
            + (-2 * u**3 + 3 * u**2) * v[i + 1] + (u**3 - u**2) * h * slope[i + 1])


def _unit(v):
    return v / np.linalg.norm(v)


def _turned(yaw, pitch, roll):
    return mocap.axis_turn("Y", np.array(yaw)) @ mocap.axis_turn("X", np.array(pitch)) @ mocap.axis_turn("Z", np.array(-roll))


def _leg(hip, ankle, knee_way, upper, lower):
    """World turns of the thigh and the shin that bring the ankle there, the knee pointing that way."""
    way = ankle - hip
    length = min(np.linalg.norm(way), (upper + lower) * .995)
    way = _unit(way)
    along = (upper**2 + length**2 - lower**2) / (2 * length)
    out = np.array([knee_way[0], 0.0, knee_way[1]])
    out = _unit(out - way * (out @ way))
    knee = hip + way * along + out * np.sqrt(max(0.0, upper**2 - along**2))
    hinge = _unit(np.cross(out, way))
    turns = []
    for a, b in ((hip, knee), (knee, hip + way * length)):
        up = _unit(a - b)
        side = hinge if hinge[0] > 0 else -hinge
        turns.append(np.stack([side, up, np.cross(side, up)], 1))
    return turns


def ground_pass(skeleton, joint):
    """{bone: world turns}, hips places, frames per second (as build_motions.movement)."""
    at = np.arange(-BEFORE, AFTER, 1 / FPS)
    return _posed({k: _smooth(PASS["time"], v, at) for k, v in PASS.items() if k != "time"}, skeleton, joint)


def long_pass(skeleton, joint):
    at = np.arange(-BEFORE, AFTER, 1 / FPS)
    return _posed({k: _smooth(LONG["time"], v, at) for k, v in LONG.items() if k != "time"}, skeleton, joint)


def _played(keys):
    def movement(skeleton, joint):
        at = np.arange(keys["time"][0], keys["time"][-1], 1 / FPS)
        return _posed({k: _smooth(keys["time"], v, at) for k, v in keys.items() if k != "time"}, skeleton, joint)
    return movement


def roulette(skeleton, joint):
    at = np.arange(0, ROULETTE["time"][-1], 1 / FPS)
    key = {k: _smooth(ROULETTE["time"], v, at) for k, v in ROULETTE.items() if k != "time"}
    with open(SKILLS, encoding="utf-8") as f:
        skills = json.load(f)
    body = _smooth(skills["roulette_times"], skills["roulette_body"], at, np.array([0.0, START_SPEED]))
    turned = _smooth(skills["roulette_times"], skills["roulette_turn"], at)
    for side in ("left", "right"):
        foot = key[side + "_foot"]
        away = np.stack([-(foot[:, 0] - body[:, 0]), foot[:, 1], foot[:, 2] - body[:, 1]], 1)
        key[side + "_foot"] = (mocap.axis_turn("Y", -turned) @ away[:, :, None])[..., 0]
        points = key[side + "_turn"]
        key[side + "_turn"] = np.stack([points[:, 0] - turned, points[:, 1], 0 * turned], 1)
    key["hips"] = np.stack([0 * turned, key["hips"], 0 * turned], 1)
    key["pelvis"] = np.concatenate([0 * turned[:, None], key["pelvis"]], 1)
    return _posed(key, skeleton, joint)


def _posed(key, skeleton, joint):
    """The whole skeleton for the keyed hips, feet, chest and arms, frame by frame."""
    hips = key["hips"].copy()
    hips[:, 1] += joint["Hips"][1] - 1.022
    turns = {b: [] for b in mocap.BONES}
    for f in range(len(hips)):
        pelvis, chest = _turned(*key["pelvis"][f]), _turned(*key["chest"][f])
        middle = _turned(*(key["pelvis"][f] + key["chest"][f]) / 2)
        world = {"Hips": pelvis, "Spine": middle, "Spine1": middle, "Spine2": chest, "Neck": chest,
                 "Head": _turned(0, 22, 0), "LeftShoulder": chest, "RightShoulder": chest}
        for side in ("Left", "Right"):
            low = side.lower()
            size = [np.linalg.norm(joint[side + a] - joint[side + b]) for a, b in (("UpLeg", "Leg"), ("Leg", "Foot"))]
            hip = hips[f] + pelvis @ (joint[side + "UpLeg"] - joint["Hips"])
            world[side + "UpLeg"], world[side + "Leg"] = _leg(hip, key[low + "_foot"][f], key[low + "_knee"][f], *size)
            yaw, up, own = key[low + "_turn"][f]
            world[side + "Foot"] = world[side + "ToeBase"] = _turned(yaw, up, 0) @ mocap.axis_turn("Y", np.array(own))
            level = _unit(joint[side + "ForeArm"] - joint[side + "Arm"])
            world[side + "Arm"] = mocap.turn(level, chest @ key[low + "_arm"][f])
            fore = mocap.turn(world[side + "Arm"] @ level, chest @ key[low + "_fore"][f]) @ world[side + "Arm"]
            world[side + "ForeArm"] = world[side + "Hand"] = fore
        for b, m in world.items():
            turns[b].append(m @ skeleton[b][2])
    return {b: np.stack(m) for b, m in turns.items()}, hips, FPS


MOVEMENTS = {"passe_interieur": ground_pass, "passe_longue": long_pass, "roulette_complete": roulette, "demi_tour": _played(TURN),
             "tacle_passe": _played(STAB), "ballon_perdu": _played(ROBBED),
             "controle_aerien": _played(CONTROL)}

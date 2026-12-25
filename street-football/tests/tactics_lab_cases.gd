class_name TacticsLabCases
extends RefCounted
## The situations of the tactics lab (tactics_lab.gd): where the ten players stand at the start.
## Ids: A has the ball, B to D are his teammates, G his keeper; 1 to 4 defend, K is their keeper.
## Each entry is [x, z] (home attacks +x; the court is 42 x 25 m), then the speed he starts with.
## "seconds": how long it lasts. "want": what must happen to be shown (TacticsLab.done).
## "play": the tactic (TeamPlays) our side is sure to play when it is on; the others never happen.
## "holder": who has the ball at the start, when it is not A.
## "act": orders of play; the computer players do all the rest with their usual rules.

const HOME := {"G": ["rui_calvanteo", 1], "A": ["yanis_belkaroun", 8], "B": ["dayo_fenwick_ashe", 9],
	"C": ["teo_varmanetti", 7], "D": ["malik_obadunmi", 4]}
const AWAY := {"K": ["idrissa_kambale", 1], "1": ["piotr_wrzesniak", 3], "2": ["emre_kaltakci", 8],
	"3": ["jaylen_marchbanks", 17], "4": ["thiago_ferraduz", 10]}

const ALL: Dictionary = {
	# Two defenders in line, a gap between them, the striker just in front of it.
	"through_middle": {"seconds": 7.0, "want": "through", "at": {
		"G": [-19, 0], "A": [-3, 0.5, 3.0], "B": [6.5, -1.5, 2.0], "C": [-1, 8, 2.0], "D": [-10, -3],
		"K": [20, 0], "1": [9, -3.6], "2": [8.6, 3.4], "3": [2.2, 1.2, -1.0], "4": [1, 7]}},
	# The ball on the side, the striker runs across behind the last defender.
	"through_side": {"seconds": 7.0, "want": "through", "at": {
		"G": [-19, 0], "A": [0, 7.5, 3.0], "B": [8, -2.5, 2.0], "C": [-2, -4, 2.0], "D": [-9, 2],
		"K": [20, 0], "1": [10, 0.5], "2": [6.5, 6], "3": [3.5, 9, -1.0], "4": [1, -4]}},
	# A teammate close by, a defender coming at the carrier, room behind him.
	"one_two": {"seconds": 6.0, "want": "one_two", "at": {
		"G": [-19, 0], "A": [-4, -1, 3.0], "B": [9, 5], "C": [1.5, 3.5], "D": [-12, 1],
		"K": [20, 0], "1": [11, 2], "2": [4.5, 5], "3": [0.8, -0.8, -1.0], "4": [7, -6]}},
	# Everybody on one side, a teammate alone on the other.
	"switch_play": {"seconds": 7.0, "want": "lofted", "at": {
		"G": [-19, 0], "A": [-2, 8.5, 1.5], "B": [5, 6], "C": [4, -9], "D": [-9, 5],
		"K": [20, 0], "1": [7.5, 4], "2": [2.5, 5], "3": [0.6, 8.6, -1.0], "4": [-1.5, 4.8]}},
	# The other side's four defenders: one presses, one covers him, the others mark.
	"defend_block": {"seconds": 7.0, "want": "won", "at": {
		"G": [-19, 0], "A": [-1, 1, 2.5], "B": [9, -4], "C": [3, 8], "D": [-9, -3],
		"K": [20, 0], "1": [12, 0], "2": [7, 5], "3": [4, 0], "4": [6, -6]}},
	# The ball has just been won in our half, most of theirs are up the court.
	"counter": {"seconds": 7.0, "want": "play", "play": "COUNTER", "at": {
		"G": [-19, 0], "A": [-8, 1, 2.0], "B": [-3, 4.5], "C": [-5, -5], "D": [-13, -1],
		"K": [20, 0], "1": [7, 0.5], "2": [2, -3, -2.0], "3": [-10.5, 2.5, -2.0], "4": [-10.5, -3, -2.0]}},
	# The carrier near the end of the side, their defenders running back to their goal.
	"pull_back": {"seconds": 6.0, "want": "play", "play": "CUT_BACK", "at": {
		"G": [-19, 0], "A": [9.5, 7.5, 4.0], "B": [9, -1, 3.0], "C": [5, 1.5, 3.0], "D": [-4, -2],
		"K": [20, 0], "1": [14, 2.5, 1.0], "2": [10.5, 5, 1.0], "3": [11, -2.5, 2.0], "4": [3, 5, 2.0]}},
	# The carrier faces a defender on the side, a teammate comes from behind.
	"overlap": {"seconds": 6.0, "want": "play", "play": "OVERLAP", "at": {
		"G": [-19, 0], "A": [-1, 5.5, 2.5], "B": [9, -3.5], "C": [-6.5, 7.5, 3.0], "D": [-10, -2],
		"K": [20, 0], "1": [11, -2], "2": [4, 5.5], "3": [2, -1], "4": [-3, -4]}},
	# A pass up to a teammate with his back to the goal, a third one runs.
	"third_man": {"seconds": 6.0, "want": "play", "play": "THIRD_MAN", "at": {
		"G": [-19, 0], "A": [-5, 0, 2.0], "B": [4.5, 1], "C": [-2.5, 6, 2.0], "D": [-11, -3],
		"K": [20, 0], "1": [7, 0.5], "2": [11, 5], "3": [-2.6, -2.2, -1.0], "4": [4, -6]}},
	# One of theirs (3) has just taken the ball from A.
	"press_back": {"seconds": 6.0, "want": "won_back", "play": "PRESS_BACK", "holder": "3", "at": {
		"G": [-19, 0], "A": [2.5, 3, 1.0], "B": [8, -3], "C": [1, 8], "D": [-6, -1],
		"K": [20, 0], "1": [11, 1], "2": [6, 7], "3": [4.5, 2, -1.0], "4": [2, -5]}},
}

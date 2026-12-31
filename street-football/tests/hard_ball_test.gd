extends "res://tests/hard_ball_lab.gd"
## Headless checks of a fast ball just received, run by CI:
##   godot --headless --path street-football res://tests/hard_ball_test.tscn
## A pass on the ground of 12 to 18 m/s stays with each man of the user's crew, whatever the thumb does as it comes and
## wherever the ball is between two steps of the game (8 places); and his pass, asked as the ball comes, leaves at once.
## (0.9.23 let one in three roll through him when the stick was let go; no suite let go of it.)
## Prints "TEST PASS" / "TEST FAIL" lines, then "HARD BALL TESTS DONE: N failure(s)".

const KEEPS := {
	"stick let go": 1.0,
	"stick let go, from the side": 1.1,
	"stick let go, from behind": 1.6,
	"stick held to the ball": 2.4,
	"runs, ball from in front": 2.4,
	"runs, lets go as it comes": 2.0,
}
const TEST_SPEEDS := [12.0, 15.0, 18.0]

var _failures := 0


func _ready() -> void:
	_open_crew()
	for name: String in KEEPS:
		_test_keeps(name)
	_test_plays_at_once("stick let go")
	_test_plays_at_once("stick held to a side")
	print("HARD BALL TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("TEST PASS ", test_name, " ", detail)
	else:
		_failures += 1
		print("TEST FAIL ", test_name, " ", detail)


func _test_keeps(name: String) -> void:
	var lost := PackedStringArray()
	var runs := 0
	var far := 0.0
	for who: String in MEN:
		if who == "keeper" and float(BALLS[name]["from"]) > 90.0:
			continue  # Behind him there is only the goal.
		for speed: float in TEST_SPEEDS:
			var sum := tally(name, who, speed)
			runs += sum["runs"]
			far = maxf(far, sum["far"])
			if sum["lost"] > 0:
				lost.append("%s %.0f m/s: %d" % [who, speed, sum["lost"]])
	_check("hard ball, %s: it stays his" % name, lost.is_empty() and runs > 90 and far <= KEEPS[name], "(%d balls, up to %.2f m from him; lost: %s)" % [runs, far, ", ".join(lost)])


## PASS tapped as the ball reaches him: it leaves within a third of a second.
func _test_plays_at_once(name: String) -> void:
	var left := 0
	var runs := 0
	var latest := 0.0
	for who: String in MEN:
		for speed: float in TEST_SPEEDS:
			for i in range(0, PLACES, 2):
				var end := receive(BALLS[name], who, speed, i, 0.0)
				if end.is_empty():
					continue
				runs += 1
				if end["left"] >= 0.0:
					left += 1
					latest = maxf(latest, end["left"])
	_check("hard ball, %s: played at once" % name, left == runs and runs > 50 and latest <= 0.45, "(%d of %d leave, the latest %.2f s after the tap)" % [left, runs, latest])

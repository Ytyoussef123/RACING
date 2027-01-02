extends "res://tests/test_room.gd"
## Plays every movement at every pace and in every direction (SweepCases), with each good foot and on each of the user's men, and lists what
## is not good enough (PoseFaults): how often each fault comes, and the worst of each.
##   godot --headless --path . res://tests/sweep.tscn -- out=/tmp/sweep.json [men=man_0,man_1] [feet=right] [only=turn_,go_] [part=1/4]
## check=1: each kind of fault may come in at most so many situations of a hundred (MOST, for man_0 and his right foot): nothing gets worse
## unseen. When something is made better its number here comes down with it. Then it prints "SWEEP TESTS DONE: N failure(s)".
## part=1/4: a quarter of it, to run four side by side; python3 tools/motion_lab/sweep.py /tmp/sweep_*.json puts them together.

const MY_MEN: Array[String] = ["man_0", "man_1", "man_2"]
## 2027-01-01, after stage 4 of the action plan (before it: slides 25, jolt_hips 71, jolt_foot 25; before stage 1: slides 78, jolt_foot 59).
## 2027-01-02, stage 5, 410 situations with the ball at his feet (BallCases): jolt_foot 20, jolt_head 15.6 (14.1 before), floats 5.4 (4.4 before), tips 75.
## What got a little worse is in kicks out of a sprint, whose last step comes at another moment since his first touch is longer: for the stage of
## the passes and shots.
## 2027-01-02, stage 6: 54 passes more (PassCases), 464 situations, and a pass is harder than a walk. The same 464 with stage 5 and now: jolt_foot 25.8
## and 23.9, jolt_hips 43.4 and 43.8 (the step of a pass at a sprint, PassStep), jolt_head 14.8 and 12.7, jolt_hand 4.1 and 5.6 (his arms swing with
## the hard flat ball), floats 5.4 and 4.7, tips 78.1 and 77.8.
## 2027-01-02, stage 6 and the sprint pass joined: jolt_foot 25.2 (was 23.9), all the others the same. Six situations more, all of them passes at a
## sprint (8.2 to 10.7 m/s, the limit is 8): his foot goes to a ball that nobody guides to it any more (PassStep, StepAhead). To make softer there.
const MOST := {"jolt_foot": 25.5, "jolt_hand": 6.0, "jolt_head": 13.5, "jolt_hips": 44.5, "slides": 11.0, "sinks": 3.0, "folds": 2.5, "forward": 3.0,
	"through": 2.5, "floats": 5.0, "falls": 1.0, "tips": 78.5, "misses": 3.5}


func _ready() -> void:
	_opt["men"] = ",".join(MY_MEN)
	_opt["feet"] = "right,left"
	_opt["only"] = ""
	_opt["part"] = "1/1"
	_opt["check"] = "0"
	_read_options()
	if str(_opt["check"]) == "1":
		_opt["men"] = "man_0"
		_opt["feet"] = "right"
	set_process(false)
	_list = SweepCases.sweep()
	_list.merge(BallCases.balls())
	_list.merge(PassCases.passes())
	var only := str(_opt["only"]).split(",", false)
	var part := int(str(_opt["part"]).get_slice("/", 0)) - 1
	var parts := int(str(_opt["part"]).get_slice("/", 1))
	var found: Array[Dictionary] = []
	var played := 0
	var number := 0
	for man: String in str(_opt["men"]).split(","):
		for foot: String in str(_opt["feet"]).split(","):
			for name: String in _list:
				if not only.is_empty() and not Array(only).any(func(start: String) -> bool: return name.begins_with(start)):
					continue
				number += 1
				if number % parts != part:
					continue
				_opt["body"] = man
				_opt["foot"] = foot
				_opt["who"] = SweepCases.about_sweep(name)
				open(name)
				played += 1
				for fault in PoseFaults.of(tape):
					fault.merge({"case": name, "man": man, "foot": foot, "move": tape.facts[fault["at"]]["move"]})
					found.append(fault)
	if not str(_opt["out"]).is_empty():
		var file := FileAccess.open(str(_opt["out"]), FileAccess.WRITE)
		file.store_string(JSON.stringify({"played": played, "limits": PoseFaults.LIMITS, "faults": found}))
		file.close()
	print("SWEEP DONE: %d played, %d faults" % [played, found.size()])
	get_tree().quit(_check(found, played) if str(_opt["check"]) == "1" else 0)


func _check(found: Array[Dictionary], played: int) -> int:
	var failures := 0
	for kind: String in MOST:
		var share := 100.0 * found.filter(func(f: Dictionary) -> bool: return f["kind"] == kind).size() / maxf(1.0, played)
		var good: bool = share <= MOST[kind]
		failures += 0 if good else 1
		print("TEST %s sweep_%s: %.1f of 100 situations (at most %.1f)" % ["PASS" if good else "FAIL", kind, share, MOST[kind]])
	print("SWEEP TESTS DONE: %d failure(s)" % failures)
	return failures


func _new_cases() -> MoveFilmCases:
	return PassCases.new()

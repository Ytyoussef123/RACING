extends "res://tests/test_room.gd"
## Headless check of how he goes without the ball (stage 4 of the action plan): he sets off in every direction, stops, goes to the side, backward,
## in curves, turns and turns round on himself; no foot slides, no turn is slower than before, his steps in a curve are shorter on the inside.
##   godot --headless --path . res://tests/going_test.tscn [-- part=1/3]
## Prints "GOING TESTS DONE: N failure(s)".

## Seconds from the picture in which he is asked to turn until he goes the new way at 9 tenths of his speed, before stage 4 (claude/stage-3-order).
const TURNS := {"walk": [0.17, 0.32, 0.42, 0.52], "run": [0.23, 0.55, 0.72, 0.75], "sprint": [0.60, 1.22, 1.32, 1.23]}
## Seconds from the picture in which he is asked to go until he runs at 3.6 m/s, for 0, 45, 90, 135 and 180 degrees beside where he looks.
const STARTS := {"run": [0.37, 0.37, 0.48, 0.60, 0.70], "sprint": [0.35, 0.35, 0.43, 0.53, 0.65]}
const ANGLES: Array[int] = [45, 90, 135, 180]
const PACES: Array[String] = ["walk", "run", "sprint"]
## A picture or two more is the same turn.
const AS_FAST := 0.04
## The pictures in which SweepCases asks him to go, to stop, to turn.
const GOES_AT := 41
const STOPS_AT := 100
const TURNS_AT := 70
## In how many of these situations of a hundred each fault may come (PoseFaults). Less than these: they come down with it.
const MOST := {"slides": 2.5, "floats": 4.0, "jolt_hips": 9.0, "jolt_head": 6.0, "jolt_foot": 6.0, "jolt_hand": 2.0, "through": 2.5, "forward": 1.5,
	"folds": 0.0, "sinks": 1.5, "falls": 0.0, "misses": 0.0}

var _failures := 0
var _played := 0
var _faults: Dictionary = {}


func _ready() -> void:
	_list = SweepCases.sweep()
	_opt["body"] = "man_0"
	_opt["foot"] = "right"
	_opt["part"] = "0"
	set_process(false)
	_read_options()
	var only := int(str(_opt["part"]).get_slice("/", 0))
	var all: Array[Callable] = [_sets_off, _stops, _looks_elsewhere, _turns, _goes_round, _steps_in_step]
	for k in range(all.size()):
		if only == 0 or k % int(str(_opt["part"]).get_slice("/", 1)) == only - 1:
			all[k].call()
	_sum_up()
	print("GOING TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test(what: String, good: bool) -> void:
	_failures += 0 if good else 1
	print("TEST %s %s" % ["PASS" if good else "FAIL", what])


## Plays a situation and keeps its faults.
func _take(name: String) -> void:
	_opt["who"] = SweepCases.about_sweep(name)
	open(name)
	_played += 1
	for fault in PoseFaults.of(tape):
		var kind: String = fault["kind"]
		if not _faults.has(kind):
			_faults[kind] = []
		_faults[kind].append("%s@%d %.2f" % [name, fault["at"], fault["much"]])


func _goes_at(i: int) -> Vector3:
	return (tape.facts[clampi(i, 0, tape.size() - 1)]["speed"] as Vector3) * Vector3(1.0, 0.0, 1.0)


## From standing, eight directions: he is at his running speed as soon as before.
func _sets_off() -> void:
	for pace in ["run", "sprint"]:
		for way in [0, 45, 90, 135, 180, -45, -90, -135]:
			_take("go_%s_%d" % [pace, way])
			var skip := int(_list["go_%s_%d" % [pace, way]].get("skip", 0))
			var at := GOES_AT - skip
			while at < tape.size() and _goes_at(at).length() < 3.6:
				at += 1
			var took := (at - GOES_AT + skip) * DT
			_test("sets_off_%s_%d in %.2f s" % [pace, way, took], took < STARTS[pace][absi(way) / 45] + AS_FAST)


## Nothing asks him to go on: from a run he stands within 0.7 s, from a sprint within a second, his hips low over his knees, his back up.
func _stops() -> void:
	for pace in ["run", "sprint"]:
		var name := "go_%s_0" % pace
		_take(name)
		var skip := int(_list[name].get("skip", 0))
		var at := STOPS_AT - skip
		var low := INF
		var lean := 0.0
		while at < tape.size() - 1 and _goes_at(at).length() > 0.3:
			at += 1
			var joints: Array = tape.facts[at]["joints"]
			var back := (joints[RoomTape.JOINTS.find("Neck")] as Vector3) - (joints[0] as Vector3)
			low = minf(low, (joints[0] as Vector3).y - tape.floor_at)
			lean = maxf(lean, rad_to_deg(atan2(back.dot(tape.facts[at]["facing"]), back.y)))
		var took := (at - STOPS_AT + skip) * DT
		print("GOING stop from a %s: %.2f s, his hips down to %.2f m, his back %.0f degrees ahead at most" % [pace, took, low, lean])
		_test("stops_from_a_" + pace, took < (0.7 if pace == "run" else 1.0) and lean < 20.0 and at < tape.size() - 1)


## He goes one way and looks another: his feet never touch, and he goes that way from his first step on.
func _looks_elsewhere() -> void:
	for pace in PACES:
		for way in [45, 90, 135, 180, -90]:
			_take("look_%s_%d" % [pace, way])
		_take("away_%s_180" % pace)
		# From backward to forward he keeps his speed.
		var least := INF
		for i in range(tape.size() - 50, tape.size() - 10):
			least = minf(least, _goes_at(i).length())
		var most := _goes_at(tape.size() - 52).length()
		_test("backward_to_forward_%s keeps %.1f of %.1f m/s" % [pace, least, most], least > most * 0.9)


func _turns() -> void:
	for pace in PACES:
		for k in range(ANGLES.size()):
			for side in [1, -1]:
				var name := "turn_%s_%d" % [pace, ANGLES[k] * side]
				if not _list.has(name):
					continue
				_take(name)
				var skip := int(_list[name].get("skip", 0))
				var way: Vector3 = tape.facts[tape.size() - 5]["asked"]
				var at := 0
				for i in range(tape.size()):
					if _goes_at(i).dot(way.normalized()) < way.length() * 0.9:
						at = i
				var took := (at - TURNS_AT + skip) * DT
				_test("%s in %.2f s" % [name, took], took < TURNS[pace][k] + AS_FAST)


## Curves and full circles; in a curve the steps of the foot on the inside are shorter.
func _goes_round() -> void:
	for pace in PACES:
		for way in [45, 90, -90]:
			_take("curve_%s_%d" % [pace, way])
			# Tighter at a sprint it is not a curve, he cuts.
			if pace == "run" or pace == "sprint" and way == 45:
				var long := _steps_long()
				_test("curve_%s_%d steps %.2f m inside, %.2f outside" % [pace, way, long[0 if way > 0 else 1], long[1 if way > 0 else 0]],
					long[0 if way > 0 else 1] < long[1 if way > 0 else 0])
		for side in [180, -180]:
			_take("circle_%s_%d" % [pace, side])


## How far each foot goes from one place on the ground to the next, on the average (left, right; m), once he is in the curve. A foot that is
## down again within a few pictures has not made a step.
func _steps_long() -> Array[float]:
	var long: Array[float] = [0.0, 0.0]
	for foot in range(2):
		var places: Array[Vector3] = []
		var lately := -99
		for i in range(50, tape.size()):
			if tape.feet[i][foot]["state"] == SoleMarks.AIR:
				continue
			if i - lately > 12:
				places.append(tape.feet[i][foot]["at"])
			lately = i
		for k in range(1, places.size()):
			long[foot] += places[k].distance_to(places[k - 1]) / (places.size() - 1)
	return long


## From one way of running to the next faster one and back: both always at the same place of the stride, and no speed where the steps jump.
func _steps_in_step() -> void:
	for list: String in ["model_gaits", "model_side_gaits", "model_back_gaits"]:
		var gaits := GaitSet.new(list)
		var before := 0.0
		var most := 0.0
		for k in range(0, 700):
			gaits.at_speed(k * 0.01, 1.0)
			if k > 0:
				most = maxf(most, absf(gaits.stride - before))
			before = gaits.stride
		_test("%s: his steps grow without a jump (%.3f m)" % [list, most], most < 0.02)
	var fresh := GaitSet.new("model_gaits")
	var tired := GaitSet.new("model_gaits")
	fresh.at_speed(4.0, 1.0)
	tired.at_speed(4.0, 1.0, 1.0)
	_test("tired_steps_are_shorter %.2f, %.2f" % [tired.stride, fresh.stride], tired.stride < fresh.stride)
	var other := GaitSet.new("model_gaits", 1)
	other.at_speed(3.8, 1.0)
	fresh.at_speed(3.8, 1.0)
	_test("not_everybody_runs_the_same", other.slow != fresh.slow)


func _sum_up() -> void:
	for kind: String in MOST:
		var share := 100.0 * (_faults.get(kind, []) as Array).size() / maxf(1.0, _played)
		if str(_opt["part"]) == "0":
			_test("%s in %.1f of 100 (at most %.1f)" % [kind, share, MOST[kind]], share <= MOST[kind])
	for kind: String in _faults:
		print("GOING %s: %d of %d  %s" % [kind, _faults[kind].size(), _played, ", ".join(PackedStringArray(_faults[kind].slice(0, 8)))])


func _new_cases() -> MoveFilmCases:
	return SweepCases.new()

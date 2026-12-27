extends "res://tests/volley_film.gd"
## Headless check that a volley looks like a person's: the standing foot is down before the strike and stays through it, the
## chest folds over the hips after the ball, he does not swing past his mark and back, nothing jumps. Both feet, running,
## jogging and standing. Prints "VOLLEY FORM TESTS DONE: N failure(s)".

## Degrees the chest comes forward over his hips after the ball, at least; change of a joint's speed in one picture (m/s),
## degrees he turns back after turning too far, at most.
const FOLD_LEAST := 10.0
const JOLT_MOST := 19.0
const TURN_BACK_MOST := 60.0
## Standing, he opens his hips while the ball comes: how fast they turn at most (degrees/s), and how much of the turn is
## left for the last 8 pictures before the ball has gone.
const TURN_FASTEST := 900.0
const TURN_LATE := 70.0
const PARTS: Array[String] = ["Hips", "LeftHand", "RightHand", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot"]

var _failures := 0
var _before := INF


func _ready() -> void:
	_args["dump"] = "none"
	for arg in OS.get_cmdline_user_args():
		# cross_at=N: the cross comes at another moment of his stride.
		_args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	await _open()
	for name: String in CASES:
		var contact := await _play(name, -1)
		for again in range(5):
			# The run before leaves its mark on the cross: played again until the volley leaves at the picture looked at.
			_rows.clear()
			var left_at := await _play(name, contact)
			if left_at == contact:
				break
			contact = left_at
		_check(name)
	print("VOLLEY FORM TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String) -> void:
	_test(name + "_volleys", not _rows.is_empty())
	if _rows.is_empty():
		return
	var stands := "Left" if name.begins_with("right") else "Right"
	var planted := true
	var fold := -90.0
	var jolt := 0.0
	var turned := 0.0
	var most := 0.0
	var back := 0.0
	var facing := INF
	var fastest := 0.0
	var late := 0.0
	var speeds := {}
	for i in range(1, _rows.size()):
		var row: Dictionary = _rows[i]
		var at := int(row["frame"])
		var across := _place(row, "LeftUpLeg") - _place(row, "RightUpLeg")
		var way := atan2(-across.z, across.x)
		if at > -46 and at <= 20 and _before != INF:
			var turn := wrapf(way - _before, -PI, PI)
			fastest = maxf(fastest, absf(turn) * 60.0)
			late += turn if at > -8 and at <= 0 else 0.0
		_before = way
		if at < -20 or at > 36:
			continue
		if at >= -1 and at <= 3 and _place(row, stands + "Foot").y > 0.12 and _place(row, stands + "ToeBase").y > 0.065:
			planted = false
		if at >= 2 and at <= 16:
			var chest := (_place(row, "LeftArm") + _place(row, "RightArm")) * 0.5 - _place(row, "Hips")
			fold = maxf(fold, rad_to_deg(atan2(chest.dot(Vector3(sin(way), 0.0, cos(way))), chest.y)))
		if facing != INF:
			turned += wrapf(way - facing, -PI, PI) * (1.0 if stands == "Left" else -1.0)
			most = maxf(most, turned)
			back = maxf(back, most - turned)
		facing = way
		for part in PARTS:
			var speed := (_place(row, part) - _place(_rows[i - 1], part)) * 60.0
			if speeds.has(part) and at > -12:
				jolt = maxf(jolt, speed.distance_to(speeds[part]))
			speeds[part] = speed
	_before = INF
	print("VOLLEY FORM %s: standing foot down %s, chest over the hips %.0f degrees, turns back %.0f, jolt %.1f m/s, hips turn %.0f degrees/s at most, %.0f in the last 8 pictures" \
		% [name, planted, fold, rad_to_deg(back), jolt, rad_to_deg(fastest), rad_to_deg(late)])
	_test(name + "_stands_before_the_strike", planted)
	_test(name + "_chest_folds", fold > FOLD_LEAST)
	if name.ends_with("stand"):
		# Running, he turns back to where he runs.
		_test(name + "_no_swing_back", rad_to_deg(back) < TURN_BACK_MOST)
		_test(name + "_opens_early", rad_to_deg(fastest) < TURN_FASTEST and absf(rad_to_deg(late)) < TURN_LATE)
	_test(name + "_no_jolt", jolt < JOLT_MOST)


func _place(row: Dictionary, bone: String) -> Vector3:
	return Vector3(row[bone][0], row[bone][1], row[bone][2])


func _test(label: String, good: bool) -> void:
	if not good:
		_failures += 1
		print("TEST FAIL " + label)

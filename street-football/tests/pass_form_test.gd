extends "res://tests/kick_film.gd"
## Headless check that a ground pass looks like a person's: at the ball the chest is over it, not thrown back; the foot stays
## low after it; nothing jumps; and he is never long without a foot on the ground. Standing, walking and running, with each
## foot, from several moments of the stride. A long ball: the standing foot is down before the strike and at it, the leg goes
## on up in front of him but not over his hips. Prints "PASS FORM TESTS DONE: N failure(s)".

const PRESSES: Array[int] = [70, 74, 78, 82, 86, 90]
## Most degrees the chest leans back at the ball, meters the foot goes up after it, change of a joint's speed in one
## picture (m/s), pictures in the air.
const BACK_MOST := 2.0
const HIGH_MOST := 0.5
const JOLT_MOST := 16.0
const FLIGHT_MOST := 21
## The same for a long ball, where the chest does lean back a little.
const LONG_BACK_MOST := 14.0
const LONG_HIGH := [0.4, 0.8]
## At a sprint too: the foot that stops on the ground goes much faster before.
const LONG_JOLT_MOST := 18.0
const PARTS: Array[String] = ["Hips", "LeftHand", "RightHand", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot"]

var _failures := 0


func _ready() -> void:
	_dump = "none"
	# The pass of the game itself; the user's own passes have their test (side_pass_test).
	(Config.get_section("animation")["side_pass"] as Dictionary)["speed_most"] = -1.0
	(Config.get_section("animation")["side_pass"] as Dictionary)["sprint_steps"] = 0.0
	await _open()
	for foot: float in [1.0, -1.0]:
		_foot = foot
		for name: String in ["pass_stand", "pass_held", "pass_walk"]:
			await _check(name)
		for press in PRESSES:
			_press = press
			await _check("pass_run")
		_press = 72
		await _check("pass_sprint")
		await _check("lofted")
		for press in PRESSES:
			_press = press
			await _check("lofted_run")
	print("PASS FORM TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String) -> void:
	_rows.clear()
	await _film(name)
	var kicks := "Right" if float(_rows[0]["side"]) > 0.0 else "Left"
	var stands := "Left" if kicks == "Right" else "Right"
	var long := name.begins_with("lofted")
	var planted := true
	var back := 0.0
	var high := 0.0
	var jolt := 0.0
	var air := 0
	var flight := 0
	var speeds := {}
	for i in range(1, _rows.size()):
		var row: Dictionary = _rows[i]
		var at := int(row["frame"])
		if at < -20 or at > 36:
			continue
		if at == 0:
			var chest := (_place(row, "LeftArm") + _place(row, "RightArm")) * 0.5 - _place(row, "Hips")
			back = -rad_to_deg(atan2(chest.dot(Vector3(1.0, 0.0, -0.3).normalized()), chest.y))
		if at >= -2 and at <= 3 and not _down(row, stands):
			planted = false
		if at > 0 and at < 12:
			high = maxf(high, _place(row, kicks + "Foot").y)
		air = 0 if _down(row, "Left") or _down(row, "Right") else air + 1
		flight = maxi(flight, air)
		for part in PARTS:
			var speed := (_place(row, part) - _place(_rows[i - 1], part)) * 60.0
			if speeds.has(part) and at > -19:
				jolt = maxf(jolt, speed.distance_to(speeds[part]))
			speeds[part] = speed
	var label := "%s_%s_%d" % [name, kicks.to_lower(), _press]
	print("PASS FORM %s: chest back %.0f degrees, foot %.2f m high, jolt %.1f m/s, in the air %d pictures" % [label, back, high, jolt, flight])
	if long:
		_test(label + "_not_thrown_back", back < LONG_BACK_MOST)
		_test(label + "_leg_goes_through", high > LONG_HIGH[0] and high < LONG_HIGH[1])
		_test(label + "_stands_before_the_strike", planted)
	else:
		_test(label + "_chest_over_the_ball", back < BACK_MOST)
		_test(label + "_foot_stays_low", high < HIGH_MOST)
	_test(label + "_no_jolt", jolt < (LONG_JOLT_MOST if long or "sprint" in name else JOLT_MOST))
	_test(label + "_on_his_feet", flight <= FLIGHT_MOST)


func _place(row: Dictionary, bone: String) -> Vector3:
	return Vector3(row[bone][0], row[bone][1], row[bone][2])


func _down(row: Dictionary, side: String) -> bool:
	return _place(row, side + "ToeBase").y < 0.065 or _place(row, side + "Foot").y < 0.12


func _test(label: String, good: bool) -> void:
	if not good:
		_failures += 1
		print("TEST FAIL " + label)

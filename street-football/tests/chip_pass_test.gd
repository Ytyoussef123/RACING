extends "res://tests/jog_shot_test.gd"
## Headless check of the user's little chips on the run (ChipPass): straight on (chip_ahead) and from both wings (chip_wing), with
## either leg, begun at several moments of his stride, at a run and at a sprint: the movement plays, with the right leg; his toes come to
## the ball from behind, not into it; the standing foot does not slide; his legs do not touch; nothing jumps; the ball leaves soon after the finger; his back
## leans no more to the front than in the file; he lands at once on the foot that played it. The ball flies as with the other movement.
## Standing, far away, behind him or with the other leg asked on a wing, the usual movements stay.
## Prints "CHIP PASS TESTS DONE: N failure(s)".

const STRIDES: Array[int] = [62, 70, 78, 86, 94]
## Pictures (60 a second) from the finger to the ball, at most.
const AHEAD_WAIT := 18
const WING_WAIT := 22
## In a sprint the ball may be a meter ahead of him: he catches it first.
const SPRINT_WAIT := 9
## Where his toes are at the strike: meters behind the ball's middle, and to its side.
# The joint of the toes, 7 cm behind the tip of the shoe: the shoe is at the skin of the ball (13 cm), not in it.
const TOES_LEAST := 0.16
const TOES_MOST := 0.27
const TOES_SIDE := 0.145
## Meters the standing foot may slide from 3 pictures before the ball to 3 after it.
const SLIDE_MOST := 0.08
## 13 until 2027-01-02: since each touch has its own foot, a chip may begin just after a touch with the leg he will stand on, which has to step
## again at once (14.5). For the stage of the passes.
const CHIP_JOLT := 15.0
## Meters between the middles of his two shins, at least.
const SHINS_LEAST := 0.055
## Degrees to the front, hips to neck, from 4 pictures before the ball to 24 after it. In his files at most 1 straight on and 24 from
## the wing (7 and 24 until he runs again); -11 and 12 at the strike. Measured in the game: 5 and 17, -12 and 7.
const BACK_AHEAD := 9.0
const BACK_WING := 21.0
const BACK_STRIKE := 10.0


func _ready() -> void:
	_dump = "none"
	await _open()
	for press in STRIDES:
		_press = press
		for name: String in ["chip_ahead", "chip_ahead_sprint"]:
			await _check_chip(name, ChipPass.AHEAD)
		for name: String in ["chip_right", "chip_left", "chip_right_sprint", "chip_left_jog"]:
			await _check_chip(name, ChipPass.WING)
	for foot: float in [1.0, -1.0]:
		_foot = foot
		_press = 74
		await _check_chip("chip_ahead", ChipPass.AHEAD)
	_foot = 0.0
	_press = 74
	for name: String in ["cross_stand", "lofted", "lofted_run", "cross_left", "pass_run"]:
		_test(name + "_keeps_its_movement", not ChipPass.is_one(await _movement(name)))
	# On a wing the outside leg crosses: the other leg asked, the usual cross plays.
	_foot = -1.0
	_test("other_leg_asked_keeps_the_usual_one", not ChipPass.is_one(await _movement("chip_right")))
	_foot = 0.0
	for name: String in ["chip_ahead", "chip_right"]:
		await _check_flight(name)
	print("CHIP PASS TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _movement(name: String) -> String:
	_shown_clip = ""
	await _play(name, -1)
	return _shown_clip.get_slice(",", 0)


func _check_chip(name: String, clip: String) -> void:
	_shown_clip = ""
	var contact := await _play(name, -1)
	var shown := _shown_clip
	_rows.clear()
	await _play(name, contact)
	var rows := _by_frame()
	var label := "%s_%d%s" % [name, _press, "" if _foot == 0.0 else "_right" if _foot > 0.0 else "_left"]
	var hit: Dictionary = rows[-1]
	var strikes := "Right" if float(hit["side"]) > 0.0 else "Left"
	var stands := "Left" if strikes == "Right" else "Right"
	var ball := _ball(hit)
	var way := _ball(rows[1]) - _ball(rows[0])
	way = Vector3(way.x, 0.0, way.z).normalized()
	var toes := ball - _at(hit, strikes + "ToeBase")
	var behind := toes.dot(way)
	var aside := absf(toes.dot(Vector3(-way.z, 0.0, way.x)))
	# As long as it stands: it leaves the ground a picture or two after the ball.
	var last := 3
	while last > 0 and _at(rows[last], stands + "ToeBase").y > 0.06:
		last -= 1
	var slides := _at(rows[last], stands + "ToeBase").distance_to(_at(rows[-3], stands + "ToeBase"))
	var jolt := 0.0
	var where := ""
	var back := 0.0
	var shins := INF
	for f in range(-20, 40):
		for part in PARTS:
			var now := _beside(rows[f], part) - _beside(rows[f - 1], part)
			var jump := now.distance_to(_beside(rows[f - 1], part) - _beside(rows[f - 2], part)) * 60.0
			if jump > jolt:
				jolt = jump
				where = "%s, %d pictures from the ball" % [part, f]
		if f >= -10 and f <= 30:
			var near := Geometry3D.get_closest_points_between_segments(_at(rows[f], "LeftLeg"), _at(rows[f], "LeftFoot"), _at(rows[f], "RightLeg"), _at(rows[f], "RightFoot"))
			shins = minf(shins, near[0].distance_to(near[1]))
		if f >= -4 and f <= 24:
			back = maxf(back, _forward(rows[f], "Hips", "Neck"))
	var strike := _forward(hit, "Hips", "Neck")
	var lands := false
	for f in range(4, 12):
		lands = lands or _at(rows[f], strikes + "ToeBase").y < 0.095 and _at(rows[f], strikes + "Foot").y < 0.15
	var wait := contact - _press - int(CASES[name]["hold"])
	var wing := clip == ChipPass.WING
	print("CHIP PASS %s: %s, toes %.0f cm behind the ball and %.0f beside, %d pictures after the finger, standing foot slides %.0f cm, jolt %.1f m/s (%s), back %.0f degrees to the front at the ball, %.0f at most, shins %.0f cm apart at least" \
		% [label, shown, behind * 100.0, aside * 100.0, wait, slides * 100.0, jolt, where, strike, back, shins * 100.0])
	_test(label + "_is_his_chip", shown.get_slice(",", 0) == clip)
	_test(label + "_with_that_leg", strikes == ("Right" if _foot > 0.0 else "Left") if _foot != 0.0 else not wing or (strikes == "Right") == name.contains("right"))
	_test(label + "_toes_behind_the_ball", behind > TOES_LEAST and behind < TOES_MOST and aside < TOES_SIDE)
	_test(label + "_standing_foot_stays", slides < SLIDE_MOST)
	_test(label + "_legs_do_not_touch", shins > SHINS_LEAST)
	_test(label + "_no_jolt", jolt < CHIP_JOLT)
	_test(label + "_leaves_in_time", wait <= (WING_WAIT if wing else AHEAD_WAIT) + (SPRINT_WAIT if "sprint" in name else 0))
	_test(label + "_back_as_in_the_file", strike < BACK_STRIKE and back < (BACK_WING if wing else BACK_AHEAD))
	_test(label + "_lands_on_that_foot", lands)


## The same pass with the usual movement: as high, and as far.
func _check_flight(name: String) -> void:
	var numbers := Config.get_section("animation")
	var most: float = numbers["chip_distance_most"]
	var flights: Array[Vector2] = []
	for limit: float in [most, 0.0]:
		numbers["chip_distance_most"] = limit
		var contact := await _play(name, -1)
		_rows.clear()
		await _play(name, contact)
		var rows := _by_frame()
		var high := 0.0
		for f: int in rows:
			high = maxf(high, _ball(rows[f]).y)
		var gone := _ball(rows[30]) - _ball(rows[0])
		flights.append(Vector2(Vector2(gone.x, gone.z).length(), high))
	numbers["chip_distance_most"] = most
	print("CHIP PASS flight %s: %.2f m in half a second and %.2f m high, with the usual movement %.2f and %.2f" % [name, flights[0].x, flights[0].y, flights[1].x, flights[1].y])
	_test(name + "_same_flight", flights[0].distance_to(flights[1]) < 0.35)


func _by_frame() -> Dictionary:
	var rows := {}
	for row: Dictionary in _rows:
		rows[int(row["frame"])] = row
	return rows


func _ball(row: Dictionary) -> Vector3:
	return Vector3(row["ball"][0], row["ball"][1], row["ball"][2])

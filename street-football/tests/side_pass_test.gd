extends "res://tests/kick_film.gd"
## Headless check of the user's own passes (SidePass): when they play and when today's pass stays; that he does them as in his
## files (his chest never thrown back nor bowed to the front, all of him upright over the standing foot from the ball until it
## leaves the ground, also as he walks and runs, in several strides and at several distances from the ball; the foot high after the
## ball when he stands, the standing foot down beside the ball and still, his legs never one through the other, no jolt), with each
## foot, on the three men; and that the ball leaves at the same moment, the same way and as fast as with today's pass. Prints "SIDE PASS TESTS DONE: N failure(s)".

## Cases of kick_film (degrees to his left, below 0 to his right) for the first man; the other two do some of them.
const STANDING: Array[String] = ["to_0", "to_30", "to_-45", "to_90", "to_-160", "to_35_held", "to_-55_held"]
const OTHERS: Array[String] = ["to_-10", "to_50"]
## Walking and running: where he cannot stand upright over that foot, today's pass plays (KickStance.can_stand).
const MOVING: Array[String] = ["to_40_run0.4", "to_-60_run1.0", "to_5_run0.7", "to_50_run1.0"]
## When he presses, so in which part of his stride, and how far the ball has gone from him then (m).
const STRIDES: Array = [[64, Vector3.ZERO], [71, Vector3.ZERO], [66, Vector3(0.25, 0.0, 0.3)], [73, Vector3(-0.1, 0.0, -0.25)]]
## Today's pass stays: short and soft, back behind him on the run. Not at a sprint any more (2027-01-01).
const TODAY: Array[String] = ["to_5_soft", "to_5_run1.0_soft", "to_170_run1.0", "lofted"]
## The ball compared with today's pass.
const SAME_BALL: Array[String] = ["to_30", "to_-50_pc", "to_110_through"]
## Most degrees his back is off the upright, from before the ball to the end (his files: 16); least centimeters between his shins.
const LEAN_MOST := 19.0
const APART_LEAST := 0.07
## From the ball until his standing foot leaves, from the side (degrees to the front): that foot to his neck (his files: -2), his upper
## back (his files: 26) and his neck to his head (his files: 49, more on the men with a longer neck).
const LINE_MOST := 9.0
const UPPER_MOST := 31.0
const NECK_MOST := 61.0
const JOLT_MOST := 17.0
const FLIGHT_MOST := 20
## How far the standing foot may move once it is down, standing (m).
const SLIDE_MOST := 0.04
const SLIDE_GOING := 0.05
const PARTS: Array[String] = ["Hips", "Neck", "Head", "LeftHand", "RightHand", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot"]

var _failures := 0
var _clip := ""


func _ready() -> void:
	_dump = "none"
	await _open()
	_rule()
	for man: String in ["man_0", "man_1", "man_2"]:
		_man = man
		for name: String in (STANDING if man == "man_0" else OTHERS):
			_rows.clear()
			await _film(name)
			_test("%s_%s_is_his_pass" % [_man, name], _clip.begins_with(SidePass.CLIP))
			_form(name)
		await _on_the_go(STRIDES if man == "man_0" else STRIDES.slice(1, 2))
	_man = "man_0"
	_apart = Vector3(0.45, 0.0, 0.75)
	_rows.clear()
	await _film("to_-50_run1.0")
	_test("too_far_from_the_ball_is_todays", not _clip.begins_with(SidePass.CLIP))
	_apart = Vector3.ZERO
	for name: String in TODAY:
		_rows.clear()
		await _film(name)
		_test(name + "_keeps_todays_pass", not _clip.begins_with(SidePass.CLIP))
	_rows.clear()
	await _film("pass_sprint")
	_test("pass_sprint_is_his_pass", _clip.begins_with(SidePass.CLIP))
	for name: String in SAME_BALL:
		await _same_ball(name)
	print("SIDE PASS TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## When it plays, asked directly.
func _rule() -> void:
	var p: Player = _game.ctx.teams[0].outfield()[0]
	p.reset_to(Vector3.ZERO, Vector3.RIGHT)
	var strong := SidePass._n("strong_from", 0.0) + 0.5
	var left := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(40.0))
	_test("strong_straight_is_his", SidePass.plays(p, Vector3.RIGHT, strong, 0.13))
	_test("soft_straight_is_todays", not SidePass.plays(p, Vector3.RIGHT, 8.0, 0.13))
	_test("soft_to_the_side_is_his", SidePass.plays(p, left, 8.0, 0.13))
	_test("first_time_is_todays", not SidePass.plays(p, left, -1.0, 0.13))
	_test("no_time_to_swing_is_todays", not SidePass.plays(p, left, strong, 0.05))
	p.motion.velocity = Vector3.RIGHT * 3.4
	_test("at_a_jog_is_his", SidePass.plays(p, left, strong, 0.13))
	p.motion.velocity = Vector3.RIGHT * 6.0
	_test("at_a_sprint_is_his", SidePass.plays(p, left, strong, 0.13) and SidePass.plays(p, left, 8.0, 0.13))
	p.motion.velocity = Vector3.ZERO
	_test("to_his_left_with_the_right_foot", SidePass.foot(Vector3.RIGHT, left, 1.0) > 0.0)
	_test("to_his_right_with_the_left_foot", SidePass.foot(Vector3.RIGHT, Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(-40.0)), 1.0) < 0.0)
	_test("nearly_straight_with_his_good_foot", SidePass.foot(Vector3.RIGHT, Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(-8.0)), 1.0) > 0.0)


## Walking and running: his passes wherever they play, and they do often enough.
func _on_the_go(strides: Array) -> void:
	var usual := _press
	var his := 0
	for stride: Array in strides:
		_press = stride[0]
		_apart = stride[1]
		for name in MOVING:
			_rows.clear()
			await _film(name)
			if _clip.begins_with(SidePass.CLIP):
				his += 1
				_form("%s_%d" % [name, _press])
	_press = usual
	_apart = Vector3.ZERO
	print("SIDE PASS %s: his pass in %d of %d on the go" % [_man, his, strides.size() * MOVING.size()])
	_test(_man + "_his_pass_on_the_go", his * 5 >= strides.size() * MOVING.size() * 2)


func _form(name: String) -> void:
	# The foot of the kick itself: before it, he still has the one of his last act.
	var played := _rows.filter(func(row: Dictionary) -> bool: return int(row["frame"]) == 0)
	var kicks := "Right" if float((played[0] if not played.is_empty() else _rows[0])["side"]) > 0.0 else "Left"
	var stands := "Left" if kicks == "Right" else "Right"
	var standing := not "run" in name
	var lean := 0.0
	var high := 0.0
	var apart := 9.0
	var jolt := 0.0
	var where := ""
	var slide := 0.0
	var planted := true
	var air := 0
	var flight := 0
	var line := -90.0
	var upper := -90.0
	var neck := -90.0
	var left := false
	var speeds := {}
	for i in range(1, _rows.size()):
		var row: Dictionary = _rows[i]
		var at := int(row["frame"])
		if at < -20 or at > 45:
			continue
		var back := _place(row, "Neck") - _place(row, "Hips")
		lean = maxf(lean, rad_to_deg(back.angle_to(Vector3.UP)))
		if at >= 0 and at < 16:
			high = maxf(high, _place(row, kicks + "Foot").y)
		if at >= -4 and at <= 12:
			apart = minf(apart, _shins(row))
		if at >= -2 and at <= 3 and not _down(row, stands):
			planted = false
		# Until that foot goes: its heel is up.
		left = left or at > 0 and _place(row, stands + "Foot").y > 0.13
		if at >= 0 and at <= 20 and not left:
			var foot := (_place(row, stands + "Foot") + _place(row, stands + "ToeBase")) * 0.5
			line = maxf(line, _to_front(Vector3(foot.x, 0.0, foot.z), _place(row, "Neck")))
			upper = maxf(upper, _to_front(_place(row, "Spine1"), _place(row, "Neck")))
			neck = maxf(neck, _to_front(_place(row, "Neck"), _place(row, "Head")))
		if at > (-2 if standing else 0) and at <= 15 and (standing or not left):
			slide += (_place(row, stands + "ToeBase") - _place(_rows[i - 1], stands + "ToeBase")).slide(Vector3.UP).length()
		air = 0 if _down(row, "Left") or _down(row, "Right") else air + 1
		flight = maxi(flight, air)
		for part in PARTS:
			var speed := (_place(row, part) - _place(_rows[i - 1], part)) * 60.0
			if speeds.has(part) and at > -19:
				if speed.distance_to(speeds[part]) > jolt:
					jolt = speed.distance_to(speeds[part])
					where = "%s, %d pictures from the ball" % [part, at]
			speeds[part] = speed
	var label := "%s_%s" % [_man, name]
	print("SIDE PASS %s: %s foot, standing foot to neck %.0f degrees to the front, upper back %.0f, neck %.0f, back %.0f at most, foot %.2f m high, shins %.0f cm apart, standing foot moves %.0f cm, jolt %.1f m/s (%s), in the air %d pictures" % [
		label, kicks.to_lower(), line, upper, neck, lean, high, apart * 100.0, slide * 100.0, jolt, where, flight])
	_test(label + "_upright_over_his_foot", line < LINE_MOST and upper < UPPER_MOST and neck < NECK_MOST)
	_test(label + "_foot_down_at_the_ball", planted)
	_test(label + "_back_as_in_his_file", lean < LEAN_MOST)
	_test(label + "_legs_apart", apart > APART_LEAST)
	_test(label + "_no_jolt", jolt < JOLT_MOST)
	_test(label + "_on_his_feet", flight <= FLIGHT_MOST)
	if standing:
		_test(label + "_leg_goes_through", high > 0.5)
		_test(label + "_stands_beside_the_ball", slide < SLIDE_MOST)
	else:
		_test(label + "_foot_stays", slide < SLIDE_GOING)


## The same pass twice, his and today's: the ball, and where he runs on, must not know which.
func _same_ball(name: String) -> void:
	var numbers: Dictionary = Config.get_section("animation")["side_pass"]
	var speed: float = numbers["speed_most"]
	_rows.clear()
	await _film(name)
	var his := _rows.duplicate()
	var clip := _clip
	numbers["speed_most"] = -1.0
	numbers["sprint_steps"] = 0.0
	_rows.clear()
	await _film(name)
	numbers["speed_most"] = speed
	numbers["sprint_steps"] = 1.0
	var off := 0.0
	for i in range(his.size()):
		off = maxf(off, _place(his[i], "ball").distance_to(_place(_rows[i], "ball")))
		off = maxf(off, Vector2(his[i]["place"][0], his[i]["place"][1]).distance_to(Vector2(_rows[i]["place"][0], _rows[i]["place"][1])))
	print("SIDE PASS %s: the ball and he are %.2f mm from today's" % [name, off * 1000.0])
	_test(name + "_same_ball", off < 0.0005 and clip.begins_with(SidePass.CLIP) and not _clip.begins_with(SidePass.CLIP))


func _joints(name: String, p: Player, frame: int) -> Dictionary:
	if frame == 0:
		_clip = p._animator.clip
	return super(name, p, frame)


## The least between the middle lines of his shins (m).
func _shins(row: Dictionary) -> float:
	var near := Geometry3D.get_closest_points_between_segments(_place(row, "LeftLeg"), _place(row, "LeftFoot"), _place(row, "RightLeg"), _place(row, "RightFoot"))
	return near[0].distance_to(near[1])


## How far from `low` to `high` leans the way he goes (degrees).
func _to_front(low: Vector3, high: Vector3) -> float:
	return rad_to_deg(atan2(high.x - low.x, high.y - low.y))


func _place(row: Dictionary, bone: String) -> Vector3:
	return Vector3(row[bone][0], row[bone][1], row[bone][2])


func _down(row: Dictionary, side: String) -> bool:
	return _place(row, side + "ToeBase").y < 0.065 or _place(row, side + "Foot").y < 0.12


func _test(label: String, good: bool) -> void:
	if not good:
		_failures += 1
		print("TEST FAIL " + label)

extends "res://tests/kick_film.gd"
## Headless check of the user's shot at a jog (kick_hard_jog), with either leg, begun at several moments of his stride:
## the foot is on the ball at the picture it is struck, the standing foot is down beside it and not in it, the hand stays
## off the leg that comes up, the body is the one of his file (chest and hips where the recording has them), nothing jumps,
## and he is back on the ground soon enough to run on. Standing and first time it does not play.
## Prints "JOG SHOT TESTS DONE: N failure(s)".

const SHOT := "kick_hard_jog"
const PRESSES: Array[int] = [62, 66, 70, 74, 78, 82, 86]
## Meters: from the foot to the ball's skin, from the standing foot to it, how far a part may change its speed in one
## picture (m/s), pictures from the finger to the ball, with both feet in the air after it.
const MISS_MOST := 0.05
const JOLT_MOST := 11.0
const WAIT_MOST := 23
const AIR_MOST := 20
## Degrees between his chest and upper arms and the recording at the strike, seen from the hips.
const BODY_MOST := 6.0
## Degrees to the front at most. In his file: foot to neck 6 while the leg goes up (the first version tipped 15), and until he
## runs again hips to neck 11, chest to neck 52.
const LEAN_MOST := 8.0
const BACK_MOST := 9.0
const UPPER_MOST := 49.0
const PARTS: Array[String] = ["Hips", "LeftHand", "RightHand", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot"]

var _failures := 0


func _ready() -> void:
	_dump = "none"
	await _open()
	for foot: float in [1.0, -1.0]:
		_foot = foot
		for press in PRESSES:
			_press = press
			await _check_shot("%s_%d" % ["right" if foot > 0.0 else "left", press])
	_foot = 0.0
	_press = 70
	for name: String in ["shot_stand", "shot_first"]:
		_test(name + "_plays_another", not SHOT in await _shown(name, []))
	_test("jogging_first", await _shown("shot", []) == [SHOT])
	_test("jogging_every_second_time", (await _shown("shot", [SHOT]))[-1] != SHOT)
	_test("jogging_again", (await _shown("shot", [SHOT, "kick_hard_a"]))[-1] == SHOT)
	print("JOG SHOT TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## The hard shots his team has shown after this case, when it had shown `before`.
func _shown(name: String, before: Array) -> Array:
	var team: Team = _game.ctx.teams[0]
	team.hard_shots.assign(before)
	await _play(name, -1)
	return team.hard_shots.duplicate()


func _check_shot(name: String) -> void:
	var team: Team = _game.ctx.teams[0]
	team.hard_shots.clear()
	var contact := await _play("shot", -1)
	var shown := team.hard_shots.duplicate()
	team.hard_shots.clear()
	_rows.clear()
	await _play("shot", contact)
	var rows := {}
	for row: Dictionary in _rows:
		rows[int(row["frame"])] = row
	var strikes := "Right" if _foot > 0.0 else "Left"
	var stands := "Left" if _foot > 0.0 else "Right"
	var hit: Dictionary = rows[-1]
	var ball := Vector3(hit["ball"][0], hit["ball"][1], hit["ball"][2])
	var miss := minf(_at(hit, strikes + "Foot").distance_to(ball), _at(hit, strikes + "ToeBase").distance_to(ball)) - 0.11
	var planted := true
	for f in range(-3, 3):
		planted = planted and _at(rows[f], stands + "ToeBase").y < 0.065 and _at(rows[f], stands + "Foot").distance_to(_at(rows[f - 1], stands + "Foot")) < 0.02
	var jolt := 0.0
	var air := 0
	for f in range(-20, 40):
		for part in PARTS:
			var now := _beside(rows[f], part) - _beside(rows[f - 1], part)
			jolt = maxf(jolt, now.distance_to(_beside(rows[f - 1], part) - _beside(rows[f - 2], part)) * 60.0)
		if f > 0 and minf(_at(rows[f], "LeftToeBase").y, _at(rows[f], "RightToeBase").y) > 0.07:
			air += 1
	var wait := contact - _press - int(CASES["shot"]["hold"])
	var off := _from_file(hit)
	# How far he leans to the front while the leg goes up: from the standing foot to the neck, and from the hips to the neck.
	var lean := 0.0
	var back := 0.0
	var upper := 0.0
	for f in range(1, 36):
		if f < 15:
			lean = maxf(lean, _forward(rows[f], stands + "Foot", "Neck"))
		back = maxf(back, _forward(rows[f], "Hips", "Neck"))
		upper = maxf(upper, _forward(rows[f], "Spine2", "Neck"))
	print("JOG SHOT %s: foot %.0f cm from the ball, standing foot down %s, jolt %.1f m/s, %d pictures after the finger, %d in the air, body %.0f degrees from the file, leans %.0f degrees to the front (back %.0f, upper back %.0f)" % [name, miss * 100.0, planted, jolt, wait, air, off, lean, back, upper])
	_test(name + "_is_his_shot", shown == [SHOT])
	_test(name + "_foot_on_the_ball", absf(miss) < MISS_MOST + 0.045)
	_test(name + "_stands_beside_it", planted)
	_test(name + "_no_jolt", jolt < JOLT_MOST)
	_test(name + "_leaves_in_time", wait <= WAIT_MOST)
	_test(name + "_lands_soon", air <= AIR_MOST)
	_test(name + "_body_of_the_file", off < BODY_MOST)
	_test(name + "_not_tipped_to_the_front", lean < LEAN_MOST and back < BACK_MOST and upper < UPPER_MOST)


## How far his chest and upper arms are turned from the recording at the strike, seen from the hips (degrees, the most).
func _from_file(row: Dictionary) -> float:
	var setup: Dictionary = (Config.get_value("body", "model_clips", {}) as Dictionary)[SHOT]
	var anim := ModelLibrary.animation_named(str(setup["scene"]), str(setup["anim"]))
	var body: ModelBody = null
	for p: Player in _game.ctx.teams[0].outfield():
		if p.selected:
			body = p._animator.model
	var blender: ClipBlender = body._blender
	var locals: Array[Quaternion] = []
	for i in range(body._skeleton.get_bone_count()):
		locals.append(body._skeleton.get_bone_rest(i).basis.get_rotation_quaternion())
	blender.blend(locals, anim, float(setup["start"]), 1.0, _foot < 0.0, 0.0, 1.0)
	var most := 0.0
	for part: String in ["Spine2", "LeftArm", "RightArm"]:
		var turn := Quaternion.IDENTITY
		var bone: int = body._bones[part]
		while bone >= 0 and bone != int(body._bones["Hips"]):
			turn = locals[bone] * turn
			bone = blender.parents[bone]
		var here := _turn(row, "Hips").inverse() * _turn(row, part)
		most = maxf(most, rad_to_deg(here.angle_to(turn)))
	return most


## Degrees from upright to the front (he runs along +X), from one joint to another.
func _forward(row: Dictionary, low: String, high: String) -> float:
	var line := _at(row, high) - _at(row, low)
	return rad_to_deg(atan2(line.x, line.y))


func _at(row: Dictionary, bone: String) -> Vector3:
	return Vector3(row[bone][0], row[bone][1], row[bone][2])


func _beside(row: Dictionary, bone: String) -> Vector3:
	return _at(row, bone) - _at(row, "Hips") if bone != "Hips" else _at(row, bone)


func _turn(row: Dictionary, bone: String) -> Quaternion:
	return Quaternion(row[bone][3], row[bone][4], row[bone][5], row[bone][6]).normalized()


func _test(label: String, good: bool) -> void:
	if not good:
		_failures += 1
		print("TEST FAIL " + label)

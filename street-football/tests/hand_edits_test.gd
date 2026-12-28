extends Node3D
## Headless check of the corrections made by hand (HandEdits, tools/movement_editor): the ones in data/config/hand_edits.json
## belong to movements and bones that exist, and a correction shows at its moment only, on either side alike, leaves the feet
## where they are when the hips change, and is gone when the next picture is worked out. Prints "HAND EDITS TESTS DONE: N failure(s)".

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const STEP := 1.0 / 60.0
const BODIES: Array[String] = ["man_0", "man_1", "man_2", "body_0"]

var _failures := 0
var _model: ModelBody
var _s: Skeleton3D


func _ready() -> void:
	_check_file(Config.get_section("hand_edits"))
	for body in BODIES:
		_check_body(body)
	print("HAND EDITS TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check_file(section: Dictionary) -> void:
	var clips: Dictionary = Config.get_section("body").get("model_clips", {})
	var wrong: Array[String] = []
	for edit: Dictionary in section.get("edits", []):
		if (edit.get("movements", []) as Array).is_empty():
			wrong.append("%s has no movement" % edit.get("id", "?"))
		for movement: String in edit.get("movements", []):
			if not clips.has(movement):
				wrong.append("%s: no movement %s" % [edit.get("id", "?"), movement])
		for side: String in edit.get("feet", {}):
			if not HandEdits.SIDES.has(side):
				wrong.append("%s: no foot %s" % [edit.get("id", "?"), side])
	_test("the %d corrections of the game are for movements it has %s" % [(section.get("edits", []) as Array).size(), wrong], wrong.is_empty())
	for movement in HandEdits.CYCLES:
		_test("the stride %s exists" % movement, clips.has(movement))


func _check_body(body: String) -> void:
	HandEdits.read({"edits": [
		{"movements": ["roulette"], "at": 0.5, "before": 0.15, "after": 0.15, "turns": {"RightArm": [0.0, 0.0, -0.5], "Head": [0.3, 0.1, 0.0]}},
		{"movements": ["pass"], "at": 0.4, "before": 0.1, "after": 0.1, "hips": {"move": [0.02, -0.05, 0.0], "turn": [0.0, 0.2, 0.0]}},
		{"movements": ["shot"], "at": 0.4, "before": 0.1, "after": 0.1, "feet": {"Right": {"move": [0.0, 0.08, 0.05], "turn": [0.0, 0.0, 0.0], "swivel": 0.0}}}]})
	var p: Player = PLAYER_SCENE.instantiate()
	add_child(p)
	p.set_process(false)
	p.use_model_body("res://assets/art/players/bodies/%s.glb" % body)
	_model = p._animator.model
	_s = ModelLibrary.find(p.get_node("Body"), "Skeleton3D") as Skeleton3D
	for i in range(30):
		p.update_look(STEP)
	_model.edits.restore()
	var still := _seen()

	_play("roulette", 0.8, 1.0)
	_test(body + " away from its moment nothing moves", _farthest(still, _seen()) == 0.0)
	_play("roulette", 0.5, 1.0)
	var right := _seen()
	var hand := _far(still, right, "RightHand")
	_test("%s at its moment the arm moves (%.0f cm)" % [body, hand * 100.0], hand > 0.15)
	_test(body + " the other arm and the feet do not", maxf(_far(still, right, "LeftHand"), maxf(_far(still, right, "RightFoot"), _far(still, right, "LeftFoot"))) < 0.0005)
	_model.edits.restore()
	_test(body + " the pose comes back whole", _farthest(still, _seen()) < 0.00001)
	_play("roulette", 0.5, -1.0)
	var left := _seen()
	_test("%s mirrored, the left arm does it (%.0f cm)" % [body, _far(still, left, "LeftHand") * 100.0],
		_far(still, left, "LeftHand") > 0.15 and _far(still, left, "RightHand") < 0.0005)
	_play("roulette", 0.425, 1.0)
	var half := _far(still, _seen(), "RightHand")
	_test("%s it comes in softly (%.0f cm half way)" % [body, half * 100.0], half > hand * 0.3 and half < hand * 0.7)

	_play("pass", 0.4, 1.0)
	var low := _seen()
	_test("%s the hips move (%.1f cm)" % [body, _far(still, low, "Hips") * 100.0], absf(_far(still, low, "Hips") - Vector2(0.02, 0.05).length()) < 0.002)
	_test("%s and the feet stay (%.1f mm)" % [body, maxf(_far(still, low, "RightFoot"), _far(still, low, "LeftFoot")) * 1000.0],
		maxf(_far(still, low, "RightFoot"), _far(still, low, "LeftFoot")) < 0.003)
	_play("shot", 0.4, 1.0)
	var foot := _seen()
	_test("%s the foot goes where it is asked (%.1f cm)" % [body, _far(still, foot, "RightFoot") * 100.0],
		absf(_far(still, foot, "RightFoot") - Vector2(0.08, 0.05).length()) < 0.004 and _far(still, foot, "LeftFoot") < 0.0005)
	_model.edits.restore()
	_test(body + " and the legs come back whole", _farthest(still, _seen()) < 0.00001)
	remove_child(p)
	p.free()
	HandEdits.read(Config.get_section("hand_edits"))


## The movement plays alone at that moment, long enough for the correction to be all there.
func _play(movement: String, at: float, side: float) -> void:
	_model.edits.restore()
	_model.edits.reset()
	for i in range(10):
		_model.edits.restore()
		_model.edits.begin()
		_model.edits.playing.append([movement, at, 1.0, side, 0.0])
		_model.edits.finish(STEP)


## Where every bone is (m).
func _seen() -> Dictionary:
	var out := {}
	for i in range(_s.get_bone_count()):
		out[ModelLibrary.short(_s.get_bone_name(i))] = _s.global_transform * _s.get_bone_global_pose(i).origin
	return out


func _far(a: Dictionary, b: Dictionary, bone: String) -> float:
	return (a[bone] as Vector3).distance_to(b[bone])


func _farthest(a: Dictionary, b: Dictionary) -> float:
	var out := 0.0
	for bone: String in a:
		out = maxf(out, _far(a, b, bone))
	return out


func _test(what: String, passed: bool) -> void:
	print("TEST %s: %s" % ["PASS" if passed else "FAIL", what])
	if not passed:
		_failures += 1

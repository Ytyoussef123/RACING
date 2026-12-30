extends Node3D
## Headless check of the back that bends at five places (BackJoints, tools/players/back_joints.py): standing as in his file the
## skin is where it was with three joints; whatever way the back bends, the helper bones follow a line without a corner that
## ends exactly at the chest, no joint does more than its part, both sides alike, and no bone of the movements is touched.
## A body without the helper bones is left alone. Prints "BACK JOINTS TESTS DONE: N failure(s)".

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const FIVE: Array[String] = ["man_0", "man_0_real", "man_1", "man_1_real", "man_2", "man_2_real", "body_0", "body_1", "body_2", "body_3"]
## Turns of Spine, Spine1 and Spine2 (degrees: to the front, round, to the side).
const POSES := [
	[Vector3(-33, -2, -1), Vector3(-16, -4, 3), Vector3(-7, -2, 4)], [Vector3(8, -25, 6), Vector3(23, -17, -1), Vector3(25, -16, -3)],
	[Vector3(-8, -4, 7), Vector3(-2, -7, 17), Vector3(-1, -5, 17)], [Vector3(20, 5, 6), Vector3(20, 9, 2), Vector3(20, 11, -1)],
	[Vector3(-13, 2, 0), Vector3(-2, 3, 0), Vector3(1, 15, 3)], [Vector3(0, -30, 0), Vector3(0, -30, 0), Vector3(0, -30, 0)],
]

var _failures := 0


func _ready() -> void:
	for body in FIVE:
		_check(body)
	# Every body a player can wear has them: one added later without them would bend otherwise than the others.
	for file in DirAccess.get_files_at("res://assets/art/players/bodies"):
		if file.ends_with(".glb"):
			_test(file + " is in this list, or a lighter copy of one that is, on the same bones", FIVE.has(file.get_basename()) or _copies_bones(file))
	var plain := ModelBody.new()
	var stand := Node3D.new()
	add_child(stand)
	_test("the plain character of the movements keeps its three joints", plain.build(stand, 1.8) and plain._five == null)
	stand.free()
	print("BACK JOINTS TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## LighterCopy: worn on the skeleton of the full model, so each bone of its skin must be the same one there.
func _copies_bones(file: String) -> bool:
	var copies: Dictionary = Config.get_value("body", "lighter_copies", {})
	for full: String in copies:
		if FIVE.has(full) and (copies[full] as Array).any(func(entry: Dictionary) -> bool: return str(entry["scene"]).get_file() == file):
			var a := _binds(full + ".glb")
			return a == _binds(file) and a.size() > 20
	return false


func _binds(file: String) -> Array:
	var scene: Node = (load("res://assets/art/players/bodies/" + file) as PackedScene).instantiate()
	var skin := (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).skin
	var all := []
	for i in range(skin.get_bind_count()):
		all.append([skin.get_bind_name(i), skin.get_bind_bone(i), skin.get_bind_pose(i)])
	scene.free()
	return all


func _player(body: String) -> Player:
	var p: Player = PLAYER_SCENE.instantiate()
	add_child(p)
	p.set_process(false)
	p.use_model_body("res://assets/art/players/bodies/%s.glb" % body)
	return p


func _check(body: String) -> void:
	var p := _player(body)
	var model: ModelBody = p._animator.model
	var s: Skeleton3D = model._skeleton
	var five := model._five
	_test(body + " has its helper bones", five != null)
	if five == null:
		return
	s.reset_bone_poses()
	five.finish()
	var worst := 0.0
	for bone in five._helpers:
		worst = maxf(worst, _apart(s.get_bone_pose(bone), s.get_bone_rest(bone)))
	_test("%s standing as in his file, nothing moves (%.4f mm)" % [body, worst * 1000.0], worst < 0.00005)
	var standing := _line(s, model)
	var corner := 0.0
	var gap := 0.0
	var most := 0.0
	var touched := 0.0
	var uneven := 0.0
	for pose: Array in POSES:
		var sides: Array = []
		for mirror: float in [1.0, -1.0]:
			s.reset_bone_poses()
			var whole := Quaternion.IDENTITY
			for k in range(3):
				var turn: Vector3 = pose[k] * (PI / 180.0) * Vector3(1.0, mirror, mirror)
				var own := Quaternion(turn.normalized(), turn.length())
				var bone: int = model._bones[["Spine", "Spine1", "Spine2"][k]]
				var above := s.get_bone_global_rest(s.get_bone_parent(bone)).basis.get_rotation_quaternion()
				s.set_bone_pose_rotation(bone, above.inverse() * own * above * s.get_bone_rest(bone).basis.get_rotation_quaternion())
				whole = whole * own
			var before: Array[Transform3D] = []
			for bone in range(s.get_bone_count()):
				before.append(s.get_bone_pose(bone))
			five.finish()
			for bone in range(s.get_bone_count()):
				if not five._helpers.has(bone):
					touched = maxf(touched, _apart(before[bone], s.get_bone_pose(bone)))
			var line := _line(s, model)
			var turns: Array[Quaternion] = [Quaternion.IDENTITY]
			for bone in five._helpers:
				turns.append((s.get_bone_global_pose(bone).basis * s.get_bone_global_rest(bone).basis.inverse()).get_rotation_quaternion())
			turns.append(whole)
			for k in range(1, 6):
				most = maxf(most, turns[k - 1].angle_to(turns[k]) / whole.get_angle())
			for k in range(1, 6):
				corner = maxf(corner, rad_to_deg((line[k] - line[k - 1]).angle_to(line[k + 1] - line[k])))
			# The last helper bone and the chest agree on where the fifth joint is, but for what the last joint takes up.
			var fourth := s.get_bone_global_pose(five._helpers[3]) * (s.get_bone_global_rest(five._helpers[3]).affine_inverse() * (s.get_bone_global_rest(model._bones["Spine2"]) * five.fifth()))
			gap = maxf(gap, fourth.distance_to(line[5]))
			sides.append(line)
		# Beside his own joints standing: the hips of the opponents' skeleton are 2 mm off the middle.
		for k in range(7):
			var own: Vector3 = standing[k] * Vector3(-1.0, 1.0, 1.0) - standing[k]
			uneven = maxf(uneven, ((sides[0][k] as Vector3) * Vector3(-1.0, 1.0, 1.0) - own).distance_to(sides[1][k]))
	_test("%s no corner in the line (%.0f degrees at most)" % [body, corner], corner < 35.0)
	_test("%s no joint does it alone (%.0f %% of the turn at most)" % [body, most * 100.0], most < 0.45)
	_test("%s the line ends at the chest (%.1f mm left for the last joint)" % [body, gap * 1000.0], gap < 0.01)
	_test("%s the bones of the movements stay (%.4f mm)" % [body, touched * 1000.0], touched < 0.000001)
	_test("%s both sides alike (%.2f mm)" % [body, uneven * 1000.0], uneven < 0.002)
	if body == "man_0":
		var start := Time.get_ticks_usec()
		for i in range(5000):
			five.finish()
		print("BACK JOINTS %.1f microseconds a player" % ((Time.get_ticks_usec() - start) / 5000.0))
	p.free()


## The joints of his back as he stands now, from the hips to the neck.
static func _line(s: Skeleton3D, model: ModelBody) -> Array[Vector3]:
	var line: Array[Vector3] = [s.get_bone_global_pose(model._bones["Hips"]).origin]
	for bone in model._five._helpers:
		line.append(s.get_bone_global_pose(bone).origin)
	line.append(s.get_bone_global_pose(model._bones["Spine2"]) * model._five.fifth())
	line.append(s.get_bone_global_pose(model._bones["Neck"]).origin)
	return line


## How far a point 20 cm from the bone is moved.
static func _apart(a: Transform3D, b: Transform3D) -> float:
	var far := 0.0
	for way: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		far = maxf(far, (a * (way * 0.2)).distance_to(b * (way * 0.2)))
	return far


func _test(label: String, good: bool) -> void:
	_failures += 0 if good else 1
	print("TEST %s %s" % ["PASS" if good else "FAIL", label])

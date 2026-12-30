extends Node3D
## Headless check of the joints that bend like flesh (JointHelpers, tools/players/flesh.py): every body has its helper
## bones, the skin uses them, they turn between the two bones of their joint and stay where the joint is, in all the
## poses of a run, a shot-like pose and a deep bend, on both sides alike. Prints "JOINTS TESTS DONE: N failure(s)".

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const BODIES: Array[String] = ["man_0", "man_0_real", "man_1", "man_1_real", "man_2", "man_2_real", "body_0", "body_1", "body_2", "body_3"]
const PARTS: Array[String] = ["UpLeg", "Leg", "ForeArm"]

var _failures := 0


func _ready() -> void:
	for body in BODIES:
		_check(body)
	print("JOINTS TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(body: String) -> void:
	var p: Player = PLAYER_SCENE.instantiate()
	add_child(p)
	p.set_process(false)
	p.use_model_body("res://assets/art/players/bodies/%s.glb" % body)
	var model: ModelBody = p._animator.model
	var s := ModelLibrary.find(p.get_node("Body"), "Skeleton3D") as Skeleton3D
	_test(body + " has its helper bones", model._joints != null and model._joints._list.size() == PARTS.size() * 2)
	if model._joints == null:
		return
	_test(body + " skin uses them", _used(model._meshes, s) == PARTS.size() * 2)
	var rest := {}
	for part in PARTS:
		rest[part] = s.get_bone_rest(model._bones["Left" + part])
	var worst_turn := 0.0
	var worst_far := 0.0
	var uneven := 0.0
	for part in PARTS:
		for degrees in [-100.0, -70.0, -35.0, 0.0, 30.0]:
			if part == "Leg":
				degrees = absf(degrees) * 1.3
			for side: String in ["Left", "Right"]:
				var bone: int = model._bones[side + part]
				var above := s.get_bone_global_rest(s.get_bone_parent(bone)).basis.get_rotation_quaternion()
				var own := Quaternion(Vector3.RIGHT, deg_to_rad(degrees))
				s.set_bone_pose_rotation(bone, above.inverse() * own * above * s.get_bone_rest(bone).basis.get_rotation_quaternion())
			model._joints.finish()
			var seen: Array[Transform3D] = []
			for side: String in ["Left", "Right"]:
				var bone: int = model._bones[side + part]
				var half := s.find_bone("mixamorig_%s%sHalf" % [side, part])
				var from_rest := s.get_bone_rest(bone).basis.get_rotation_quaternion().angle_to(s.get_bone_pose_rotation(half))
				# It never turns farther than the joint, nor away from it.
				worst_turn = maxf(worst_turn, rad_to_deg(from_rest) - absf(degrees))
				worst_turn = maxf(worst_turn, rad_to_deg(s.get_bone_pose_rotation(bone).angle_to(s.get_bone_pose_rotation(half))) - absf(degrees))
				worst_far = maxf(worst_far, s.get_bone_pose_position(half).distance_to(s.get_bone_rest(bone).origin))
				seen.append(Transform3D(Basis(s.get_bone_pose_rotation(half)), s.get_bone_pose_position(half) - s.get_bone_rest(bone).origin))
			uneven = maxf(uneven, absf(seen[0].origin.length() - seen[1].origin.length()))
			for side: String in ["Left", "Right"]:
				s.set_bone_pose_rotation(model._bones[side + part], s.get_bone_rest(model._bones[side + part]).basis.get_rotation_quaternion())
	_test("%s helpers stay between the two bones (%.0f degrees beyond)" % [body, worst_turn], worst_turn < 12.0)
	_test("%s helpers stay at the joint (%.0f mm)" % [body, worst_far * 1000.0], worst_far < 0.14)
	_test("%s both sides alike (%.1f mm)" % [body, uneven * 1000.0], uneven < 0.001)
	if body == "man_0":
		var start := Time.get_ticks_usec()
		for i in range(1000):
			model._joints.finish()
		print("JOINTS %.0f microseconds a player" % ((Time.get_ticks_usec() - start) / 1000.0))
	remove_child(p)
	p.free()


## How many helper bones carry skin.
func _used(meshes: Array[MeshInstance3D], s: Skeleton3D) -> int:
	var found := {}
	for one in meshes:
		if one.name != "body":
			continue
		var skin := one.skin
		var arrays := one.mesh.surface_get_arrays(0)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		for i in range(bones.size()):
			if weights[i] > 0.1:
				found[bones[i]] = true
		var count := 0
		for bind: int in found:
			var bone_name := str(skin.get_bind_name(bind))
			if bone_name.is_empty():
				bone_name = s.get_bone_name(skin.get_bind_bone(bind))
			count += 1 if bone_name.ends_with("Half") and not bone_name.contains("Back") and not bone_name.contains("Shoulder") else 0
		return count
	return 0


func _test(label: String, good: bool) -> void:
	_failures += 0 if good else 1
	print("TEST %s %s" % ["PASS" if good else "FAIL", label])

extends Node3D
## Headless check of the shoulders that move like shoulders (ShoulderJoints, tools/players/shoulders.py): every body has its
## three helper bones a side and its skin uses them; standing as in his file nothing moves; with the arms up, open, ahead and
## behind both sides are alike, the skin is not torn and no bone of the movements is touched; nothing jumps while an arm
## goes round. Prints "SHOULDERS TESTS DONE: N failure(s)".

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const FOLDER := "res://assets/art/players/bodies"
## Turns of the left collarbone and the left arm from level arms (degrees round the axes to the left, up and ahead).
const POSES := {
	"down": [Vector3(0, 0, -6), Vector3(0, 0, -72)], "open": [Vector3(0, 0, 0), Vector3(0, 0, 0)], "up": [Vector3(0, 0, 14), Vector3(0, -15, 66)],
	"ahead": [Vector3(0, -8, 0), Vector3(0, -80, 0)], "behind": [Vector3(0, 6, 0), Vector3(20, 35, -50)], "across": [Vector3(0, -12, 4), Vector3(-30, -110, 10)],
}
## Where an arm goes round: from hanging to up, by the side and by the front.
const ROUNDS := [[Vector3(0, 0, -80), Vector3(0, 0, 75)], [Vector3(-10, -60, -70), Vector3(0, -70, 60)]]

var _failures := 0


func _ready() -> void:
	var numbers := {}
	# Lighter copies of a full model (body.json "lighter_copies") are worn on the full model's own bones: nothing to check.
	var copies := str(Config.get_section("body").get("lighter_copies", {}))
	for file in DirAccess.get_files_at(FOLDER):
		if file.ends_with(".glb") and not copies.contains(file):
			_check(file.get_basename(), numbers)
	_test("the bones of the movements have the same numbers on every body", numbers.size() == 1)
	print("SHOULDERS TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(body: String, numbers: Dictionary) -> void:
	var p: Player = PLAYER_SCENE.instantiate()
	add_child(p)
	p.set_process(false)
	p.use_model_body("%s/%s.glb" % [FOLDER, body])
	var model: ModelBody = p._animator.model
	var s: Skeleton3D = model._skeleton
	var shoulders := model._shoulders
	_test(body + " has its helper bones", shoulders != null and shoulders._sides.size() == 2)
	if shoulders == null:
		p.free()
		return
	var helpers: Array[int] = []
	for side in shoulders._sides:
		helpers.append_array(Array(side.bones))
	var own := {}
	for name: String in model._bones:
		if not name.ends_with("Half"):
			own[name] = model._bones[name]
	numbers[str(own)] = true
	var last: int = own.values().max()
	_test(body + " they come after the bones of the movements", helpers.min() > last)

	# As in his file: the helper bones go exactly where the chest goes.
	var mesh := model._meshes[0]
	var skin := mesh.skin
	var file := {}
	for i in range(skin.get_bind_count()):
		file[skin.get_bind_bone(i) if skin.get_bind_bone(i) >= 0 else s.find_bone(skin.get_bind_name(i))] = skin.get_bind_pose(i)
	s.reset_bone_poses()
	for bone in range(s.get_bone_count()):
		if file.has(bone):
			var above := s.get_bone_parent(bone)
			var at: Transform3D = (file[bone] as Transform3D).affine_inverse()
			s.set_bone_pose(bone, ((s.get_bone_global_pose(above).affine_inverse() if above >= 0 else Transform3D.IDENTITY) * at).orthonormalized())
	_finish(model)
	var chest: int = model._bones["Spine2"]
	var moved := 0.0
	for bone in helpers:
		var home: Vector3 = (file[bone] as Transform3D).affine_inverse().origin
		var a := s.get_bone_global_pose(bone) * (file[bone] as Transform3D)
		var b := s.get_bone_global_pose(chest) * (file[chest] as Transform3D)
		for off: Vector3 in [Vector3.ZERO, Vector3(0.1, 0, 0), Vector3(0, 0.1, 0), Vector3(0, 0, 0.1)]:
			moved = maxf(moved, (a * (home + off)).distance_to(b * (home + off)))
	_test("%s standing as in his file, nothing moves (%.3f mm)" % [body, moved * 1000.0], moved < 0.0005)

	var arrays := mesh.mesh.surface_get_arrays(0)
	var used := _used(arrays, skin, s, helpers)
	_test("%s skin uses them (%d of 6)" % [body, used], used == 6)
	var edges := _edges(arrays, skin, s, helpers)
	var touched := 0.0
	var uneven := 0.0
	for name: String in POSES:
		s.reset_bone_poses()
		for side in ["Left", "Right"]:
			_turn(model, side + "Shoulder", side, POSES[name][0])
			_turn(model, side + "Arm", side, POSES[name][1])
		var before: Array[Transform3D] = []
		for bone in range(s.get_bone_count()):
			before.append(s.get_bone_pose(bone))
		_finish(model)
		for bone: int in own.values():
			touched = maxf(touched, before[bone].origin.distance_to(s.get_bone_pose(bone).origin) + before[bone].basis.x.distance_to(s.get_bone_pose(bone).basis.x))
		for k in range(3):
			# The arms of the opponents' skeleton itself are 1 cm apart in height: beside how they are standing.
			var from := s.get_bone_global_pose(chest).origin
			var left := s.get_bone_global_pose(helpers[k])
			var right := s.get_bone_global_pose(helpers[k + 3])
			var own_way := (s.get_bone_global_rest(helpers[k]).origin - s.get_bone_global_rest(chest).origin).length() - (s.get_bone_global_rest(helpers[k + 3]).origin - s.get_bone_global_rest(chest).origin).length()
			uneven = maxf(uneven, absf((left.origin - from).length() - (right.origin - from).length() - own_way))
			uneven = maxf(uneven, (left.basis.y * Vector3(-1, 1, 1)).distance_to(right.basis.y) * 0.1)
		var torn := _stretch(arrays, skin, s, edges)
		_test("%s arms %s: the skin holds (the worst 2 %% stretch %.1f times)" % [body, name, torn], torn < 4.5)
	_test("%s the bones of the movements stay (%.4f mm)" % [body, touched * 1000.0], touched < 0.000001)
	_test("%s both sides alike (%.1f mm)" % [body, uneven * 1000.0], uneven < 0.006)

	var jump := 0.0
	for way: Array in ROUNDS:
		var past := {}
		for k in range(51):
			s.reset_bone_poses()
			_turn(model, "LeftArm", "Left", (way[0] as Vector3).lerp(way[1], k / 50.0))
			_finish(model)
			for i in range(3):
				var at := s.get_bone_global_pose(helpers[i])
				var point := at * Vector3(0.05, 0.05, 0.05)
				if past.has(i):
					jump = maxf(jump, point.distance_to(past[i]))
				past[i] = point
	_test("%s nothing jumps while an arm goes up (%.1f mm each 3 degrees)" % [body, jump * 1000.0], jump < 0.012)
	if body == "man_0":
		var start := Time.get_ticks_usec()
		for i in range(5000):
			shoulders.finish()
		print("SHOULDERS %.1f microseconds a player" % ((Time.get_ticks_usec() - start) / 5000.0))
	p.free()


func _finish(model: ModelBody) -> void:
	model._five.finish()
	model._shoulders.finish()


## Turns a bone from where it rests, round the axes of the body; the right side in a mirror.
func _turn(model: ModelBody, part: String, side: String, degrees: Vector3) -> void:
	var s := model._skeleton
	var bone: int = model._bones[part]
	var by := degrees * (PI / 180.0) * (Vector3(1, -1, -1) if side == "Right" else Vector3.ONE)
	var above := s.get_bone_global_rest(s.get_bone_parent(bone)).basis.get_rotation_quaternion()
	var own := Quaternion(by.normalized(), by.length()) if by.length() > 0.0 else Quaternion.IDENTITY
	s.set_bone_pose_rotation(bone, above.inverse() * own * above * s.get_bone_rest(bone).basis.get_rotation_quaternion())


static func _bind_bone(skin: Skin, s: Skeleton3D, bind: int) -> int:
	return skin.get_bind_bone(bind) if skin.get_bind_bone(bind) >= 0 else s.find_bone(skin.get_bind_name(bind))


## How many of the helper bones hold at least a third of some point.
func _used(arrays: Array, skin: Skin, s: Skeleton3D, helpers: Array[int]) -> int:
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var found := {}
	for i in range(bones.size()):
		if weights[i] > 0.33:
			found[bones[i]] = true
	var count := 0
	for bind: int in found:
		count += 1 if helpers.has(_bind_bone(skin, s, bind)) else 0
	return count


## The edges of the skin that the helper bones hold (their two points), longer than half a centimeter.
func _edges(arrays: Array, skin: Skin, s: Skeleton3D, helpers: Array[int]) -> PackedInt32Array:
	var places: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var each := bones.size() / places.size()
	var ours := {}
	for bind in range(skin.get_bind_count()):
		ours[bind] = helpers.has(_bind_bone(skin, s, bind))
	var held := PackedByteArray()
	held.resize(places.size())
	for i in range(places.size()):
		var much := 0.0
		for k in range(each):
			much += weights[i * each + k] if ours[bones[i * each + k]] else 0.0
		held[i] = 1 if much > 0.1 else 0
	var out: PackedInt32Array = []
	# A full model has ten times the triangles of a light one: every tenth is enough.
	var step := 3 if index.size() < 100000 else 30
	for i in range(0, index.size() - 2, step):
		for k in range(3):
			var a := index[i + k]
			var b := index[i + (k + 1) % 3]
			if held[a] == 1 and held[b] == 1 and places[a].distance_to(places[b]) > (0.005 if step == 3 else 0.002):
				out.append(a)
				out.append(b)
	return out


## How many times longer than in his file the 2 % of these edges that stretch most are.
func _stretch(arrays: Array, skin: Skin, s: Skeleton3D, edges: PackedInt32Array) -> float:
	var places: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var each := bones.size() / places.size()
	var turns: Array[Transform3D] = []
	for bind in range(skin.get_bind_count()):
		turns.append(s.get_bone_global_pose(_bind_bone(skin, s, bind)) * skin.get_bind_pose(bind))
	var now := {}
	for i in edges:
		if not now.has(i):
			var at := Vector3.ZERO
			for k in range(each):
				if weights[i * each + k] > 0.0:
					at += turns[bones[i * each + k]] * places[i] * weights[i * each + k]
			now[i] = at
	var longer: PackedFloat32Array = []
	for i in range(0, edges.size(), 2):
		longer.append((now[edges[i]] as Vector3).distance_to(now[edges[i + 1]]) / places[edges[i]].distance_to(places[edges[i + 1]]))
	longer.sort()
	return longer[int(longer.size() * 0.98)]


func _test(label: String, good: bool) -> void:
	_failures += 0 if good else 1
	print("TEST %s %s" % ["PASS" if good else "FAIL", label])

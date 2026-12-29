extends "res://tests/move_film.gd"
## move_film with two more things, to set a full model (body.json real_men) beside the file it was made from:
## file=<his.fbx>: the user's own file is seen instead of the body, in the same pose, place and light, with its own
## skin weights and material (a file without bones stands there in its own pose, as tall as the body); and the view "orbit" goes around him, from orbit_from to orbit_to degrees (0: his front).
##   xvfb-run -a -s "-screen 0 424x720x24" godot --path . --rendering-driver opengl3 --resolution 424x720 \
##     res://tests/real_film.tscn -- out=/tmp/f case=stand body=man_0_real views=orbit from=0 to=180 every=2 file=/tmp/his.fbx

var _man: Node3D = null
var _bones: Skeleton3D
var _shown := 0


func _aim(view: String) -> void:
	if not str(_opt.get("file", "")).is_empty():
		_pose_file()
	if view != "orbit":
		super._aim(view)
		return
	var count := (int(_opt["to"]) - int(_opt["from"])) / int(_opt["every"])
	var a := deg_to_rad(lerpf(float(_opt.get("orbit_from", 0.0)), float(_opt.get("orbit_to", 360.0)), float(_shown) / maxi(1, count)))
	_shown += 1
	_camera.current = true
	_camera.fov = 26.0 / float(_opt["near"])
	var ahead := Vector3(_way.x, 0.0, _way.z).normalized().rotated(Vector3.UP, a)
	_camera.look_at_from_position(_look + ahead * 5.2 + Vector3(0.0, float(_opt.get("high", 1.15)), 0.0), _look + Vector3(0.0, float(_opt["aim"]), 0.0), Vector3.UP)


func _pose_file() -> void:
	var who := str(_opt["who"]) if not str(_opt["who"]).is_empty() else MotionLabCases.about(str(_opt["case"]))
	var star: Player = _cast[who]
	if _man == null:
		var doc := FBXDocument.new()
		var state := FBXState.new()
		if doc.append_from_file(str(_opt["file"]), state) != OK:
			push_error("cannot read " + str(_opt["file"]))
			return
		_man = doc.generate_scene(state)
		add_child(_man)
		_bones = ModelLibrary.find(_man, "Skeleton3D") as Skeleton3D
		for one in _man.find_children("*", "AnimationPlayer", true, false):
			one.free()
	var game := _skeleton(star)
	for mesh in star._animator.model._meshes:
		mesh.visible = false
	for shade in game.get_children():
		if shade is MeshInstance3D:
			shade.visible = false
	# Each bone turns from its rest as the game's bone of the same name: both rest in the same T, his file may lie on its back.
	if _bones == null:
		_stand_file(game)
		return
	var stood := (_man.get_child(0) as Node3D).basis.orthonormalized()
	var tall := (stood * _bones.get_bone_global_rest(_bones.find_bone("mixamorig_Hips")).origin).y
	var size := game.get_bone_global_rest(game.find_bone("mixamorig_Hips")).origin.y / tall
	_bones.global_transform = game.global_transform * Transform3D(stood.scaled(Vector3.ONE * size), Vector3.ZERO)
	for i in range(_bones.get_bone_count()):
		var j := game.find_bone(_bones.get_bone_name(i))
		if j < 0:
			continue
		var pose := game.get_bone_global_pose(j)
		var turn := Basis(pose.basis.get_rotation_quaternion() * game.get_bone_global_rest(j).basis.get_rotation_quaternion().inverse())
		_bones.set_bone_global_pose(i, Transform3D(stood.inverse() * turn * stood * _bones.get_bone_global_rest(i).basis, stood.inverse() * pose.origin / size))


## A file without bones: on his feet at the player's place, as tall as the body.
func _stand_file(game: Skeleton3D) -> void:
	_man.transform = Transform3D.IDENTITY
	var box := _box(_man)
	var body := _box(game)
	var size := body.size.y * game.global_basis.get_scale().y / box.size.y
	var foot := Vector3(box.get_center().x, box.position.y, box.get_center().z) * size
	var ahead := Basis.looking_at(-Vector3(_way.x, 0.0, _way.z).normalized())
	_man.global_transform = Transform3D(ahead.scaled(Vector3.ONE * size), Vector3(_look.x, game.global_position.y, _look.z) - ahead * foot)


func _box(root: Node3D) -> AABB:
	var all := AABB()
	for one in root.find_children("*", "MeshInstance3D", true, false):
		var part: AABB = root.global_transform.affine_inverse() * (one as Node3D).global_transform * (one as MeshInstance3D).mesh.get_aabb()
		all = part if all.size == Vector3.ZERO else all.merge(part)
	return all

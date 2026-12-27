extends Node3D
## Close pictures of the skin of a body at any moment of a movement, lit from the side (the light that shows a fold or
## a line best). Used by the audit of the bodies, 2026-12-27.
##   godot --path . --resolution 420x520 res://tests/skin_look.tscn -- list=<file> out=<folder> [bodies=<folder>] [plain=1]
## The list has a line for each picture:  <dump.json> <case> <picture> <bone> <from> <near> <name>
##   dump: of move_film (dump=), kick_film or volley_film (bones=all); its name starts with the body (man_1.right.k1.json).
##   from: front, back, left, right, up or two joined with + ; near: the height of the picture in meters.
## plain=1: gray skin, so that only the shape shows.

const VIEWS := {"front": Vector3(0, 0, 1), "back": Vector3(0, 0, -1), "left": Vector3(1, 0, 0), "right": Vector3(-1, 0, 0), "up": Vector3(0, 1, 0), "down": Vector3(0, -0.6, 0)}

var _opt := {"list": "", "out": "", "bodies": "res://assets/art/players/bodies", "plain": "0", "light": "side"}
var _dumps := {}
var _camera := Camera3D.new()
var _sun := DirectionalLight3D.new()


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=", true, 1)
		_opt[parts[0]] = parts[1]
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.55, 0.58, 0.63)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.35
	add_child(world)
	add_child(_camera)
	add_child(_sun)
	_sun.light_energy = 0.9
	DirAccess.make_dir_recursive_absolute(str(_opt["out"]))
	var body := ""
	var man: Node3D = null
	for line in FileAccess.get_file_as_string(str(_opt["list"])).split("\n", false):
		var p := line.split(" ", false)
		var mine := p[0].get_file().split(".")[0]
		if mine != body:
			if man != null:
				man.queue_free()
			body = mine
			man = _body(str(_opt["bodies"]).path_join(body + ".glb"))
			add_child(man)
		var pose := _pose(p[0], p[1], int(p[2]))
		if pose.is_empty():
			print("SKIN LOOK: no picture for ", line)
			continue
		await _take(man, pose, p[3], p[4], float(p[5]), p[6])
	print("SKIN LOOK DONE")
	get_tree().quit()


func _body(path: String) -> Node3D:
	var scene: Node3D
	if path.begins_with("res://"):
		scene = (load(path) as PackedScene).instantiate()
	else:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		doc.append_from_file(path, state)
		scene = doc.generate_scene(state)
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if part.name.begins_with("hair"):
			part.visible = part.name == "hair_short"
		part.extra_cull_margin = 100.0
		var photo := "res://assets/art/players/bodies/%s_photo.png" % path.get_file().get_basename()
		if ResourceLoader.exists(photo) and str(_opt["plain"]) != "1":
			var skin := StandardMaterial3D.new()
			skin.albedo_texture = load(photo)
			skin.roughness = 0.8
			part.material_override = skin
		else:
			var gray := StandardMaterial3D.new()
			gray.albedo_color = Color(0.5, 0.48, 0.46)
			gray.roughness = 0.75
			part.material_override = gray
	return scene


## bone -> where it is in the world, or nothing.
func _pose(path: String, name: String, at: int) -> Dictionary:
	if not _dumps.has(path):
		_dumps.clear()
		_dumps[path] = JSON.parse_string(FileAccess.get_file_as_string(path))
	var all: Variant = _dumps[path]
	var out := {}
	if all is Dictionary:
		var record: Dictionary = (all as Dictionary).get(name, {})
		if record.is_empty() or at >= (record["frames"] as Array).size():
			return {}
		var row: Array = record["frames"][at]
		for i in range((record["bones"] as Array).size()):
			out[record["bones"][i]] = _place(row.slice(i * 7, i * 7 + 7))
		return out
	for row: Dictionary in all:
		if row["case"] == name and int(row["frame"]) == at:
			for bone: String in row:
				if row[bone] is Array and (row[bone] as Array).size() == 7:
					out[bone] = _place(row[bone])
	return out


func _place(a: Array) -> Transform3D:
	return Transform3D(Basis(Quaternion(a[3], a[4], a[5], a[6]).normalized()), Vector3(a[0], a[1], a[2]))


func _take(man: Node3D, pose: Dictionary, bone: String, from: String, near: float, name: String) -> void:
	var skeleton: Skeleton3D = man.find_children("*", "Skeleton3D", true, false)[0]
	# Every bone in its place, in the skeleton's own space (which may be scaled).
	var home := skeleton.global_transform.affine_inverse()
	for i in range(skeleton.get_bone_count()):
		var short := ModelLibrary.short(skeleton.get_bone_name(i))
		if pose.has(short):
			var scale := skeleton.get_bone_global_rest(i).basis.get_scale()
			var there: Transform3D = home * (pose[short] as Transform3D)
			there.basis = there.basis.orthonormalized().scaled_local(scale)
			var up := skeleton.get_bone_parent(i)
			skeleton.set_bone_pose(i, there if up < 0 else skeleton.get_bone_global_pose(up).affine_inverse() * there)
	# His own front, from his hips (level).
	var across: Vector3 = (pose["LeftUpLeg"] as Transform3D).origin - (pose["RightUpLeg"] as Transform3D).origin
	across = Vector3(across.x, 0.0, across.z).normalized()
	var ahead := across.cross(Vector3.UP)
	var way := Vector3.ZERO
	for part in from.split("+"):
		var v: Vector3 = VIEWS[part]
		way += across * v.x + Vector3.UP * v.y + ahead * v.z
	way = way.normalized()
	var look: Vector3 = (pose[bone] as Transform3D).origin
	_camera.fov = 12.0
	var up_way := Vector3.UP if absf(way.y) < 0.9 else ahead
	_camera.look_at_from_position(look + way * (near * 0.5 / tan(deg_to_rad(6.0))), look, up_way)
	_camera.current = true
	var side := way.cross(up_way).normalized()
	var light := side * 1.0 + up_way * 0.55 + way * 0.35 if str(_opt["light"]) == "side" else way + up_way * 0.6 + side * 0.4
	_sun.look_at_from_position(Vector3.ZERO, -light, up_way)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(str(_opt["out"]).path_join(name + ".jpg"), 0.93)

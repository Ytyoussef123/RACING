extends Node
## One map of the bones (BoneNames, data/config/bones.json): every body of the game has the bones it needs; a body and a recording whose
## bones are called as in another program move exactly as with our names.
##   godot --headless --path . res://tests/bones_test.tscn
## Prints TEST PASS / FAIL, then "BONES TESTS DONE: N failure(s)".

const BODIES := "res://assets/art/players/bodies/"

var _failures: int = 0


func _ready() -> void:
	var pack := str(Config.get_value("body", "model_scene"))
	var bodies: Array[String] = [pack]
	for file in DirAccess.get_files_at(BODIES):
		if file.ends_with(".glb.import") and not file.contains("_light"):
			bodies.append(BODIES + file.trim_suffix(".import"))
	for body in bodies:
		_has_all(body)
	var skeletons: Dictionary = Config.get_value("bones", "skeletons")
	for kind: String in skeletons:
		if kind != "ours":
			_moves_the_same(BODIES + "man_0.glb", kind, skeletons[kind])
	_does_not_fit(BODIES + "man_0.glb")
	print("BONES TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _test(what: String, good: bool) -> void:
	_failures += 0 if good else 1
	print("TEST %s %s" % ["PASS" if good else "FAIL", what])


func _has_all(body: String) -> void:
	var scene := ModelLibrary.load_scene(body)
	if scene == null:
		return
	var node := scene.instantiate()
	var skeleton := ModelLibrary.find(node, "Skeleton3D") as Skeleton3D
	if skeleton != null:
		var names := BoneNames.of_skeleton(skeleton)
		var missing := BoneNames.needed().filter(func(bone: String) -> bool: return not names.has(bone))
		_test("all_the_bones_of_%s %s" % [body.get_file().get_basename(), "" if missing.is_empty() else str(missing)], missing.is_empty())
	node.free()


## The same man and the same movement, his bones called as in `kind`, then the recording's tracks too.
func _moves_the_same(body: String, kind: String, names: Dictionary) -> void:
	var anim := _some_movement()
	var ours := _pose(body, {}, anim)
	var called := _pose(body, names, anim)
	_test("a_body_with_the_names_of_%s" % kind, not ours.is_empty() and ours == called)
	var other: Animation = anim.duplicate(true)
	var back := BoneNames.of_tracks(anim)
	for track in range(other.get_track_count()):
		if names.has(back[track]):
			other.track_set_path(track, NodePath("%s:%s" % [str(other.track_get_path(track)).get_slice(":", 0), names[back[track]]]))
	_test("a_recording_with_the_names_of_%s" % kind, other.track_get_path(0) != anim.track_get_path(0) and _pose(body, {}, other) == ours)


## Another being's bones are not taken for his.
func _does_not_fit(body: String) -> void:
	var names: Dictionary = (Config.get_value("bones", "skeletons")["ours"] as Dictionary).duplicate()
	names["LeftLeg"] = "Tail"
	_test("a_body_without_a_leg_is_not_worn", _pose(body, names, _some_movement()).is_empty())


func _some_movement() -> Animation:
	var run: Dictionary = Config.get_value("body", "model_clips")["run"]
	return ModelLibrary.animation_named(run["scene"], run["anim"])


## The turns of all his bones in the middle of the movement, and the height of his hips ([]: the body does not fit).
func _pose(body: String, names: Dictionary, anim: Animation) -> Array:
	var node := ModelLibrary.load_scene(body).instantiate()
	add_child(node)
	var skeleton := ModelLibrary.find(node, "Skeleton3D") as Skeleton3D
	# All of them at once: some names of the other program are ours for another bone.
	var was := BoneNames.of_skeleton(skeleton)
	for turn in range(2):
		for i in range(skeleton.get_bone_count()):
			if names.has(was[i]):
				skeleton.set_bone_name(i, "%d" % i if turn == 0 else str(names[was[i]]))
	var clips := ClipBlender.new()
	var out := []
	if clips.setup(skeleton):
		var turns: Array[Quaternion] = []
		turns.resize(skeleton.get_bone_count())
		turns.fill(Quaternion.IDENTITY)
		var high := clips.blend(turns, anim, anim.length * 0.5, 1.0, true, 1.0, 1.0)
		out = [turns, high]
	node.free()
	return out

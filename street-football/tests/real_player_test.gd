extends Node
## The full models of the user's players (body.json real_men): nothing of their files is taken out, they stand on
## the bones of today's bodies, and their lightest copies throw their shadows (LighterCopy, lighter_copy_test).
##   godot --headless --path street-football res://tests/real_player_test.tscn --quit-after 3000

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const BODIES := "res://assets/art/players/bodies/"
## The files he has for Mixamo ("Midnight Confidence_with_skeleton.fbx", "Defender_with_skeleton.fbx",
## "Winger_with_skeleton.fbx"): points, triangles, and the pixels of their pictures.
const FILES := {"man_0": [104268, 208688, 2048 * 2048], "man_1": [104328, 208701, 2048 * 2048], "man_2": [104337, 208698, 2048 * 2048]}

var _failures := 0


func _ready() -> void:
	for man: String in FILES:
		var real := _dress(man + "_real")
		var light := _dress(man)
		_model(man, real)
		_pictures(man)
		_bones(man, real, light)
		_shadow(man, real, light)
	_chosen()
	print("REAL PLAYER TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test(what: String, ok: bool, detail: String = "") -> void:
	_failures += 0 if ok else 1
	print("TEST %s %s %s" % ["PASS" if ok else "FAIL", what, detail])


func _dress(body: String) -> ModelBody:
	var p: Player = PLAYER_SCENE.instantiate()
	add_child(p)
	p.set_process(false)
	p.use_model_body(BODIES + body + ".glb")
	return p._animator.model


func _model(man: String, real: ModelBody) -> void:
	var mesh := real._meshes[0].mesh as ArrayMesh
	var arrays := mesh.surface_get_arrays(0)
	var points := {}
	for at: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		points[at] = true
	var triangles: int = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	_test(man + ": every point of his file", points.size() >= FILES[man][0], "%d of %d" % [points.size(), FILES[man][0]])
	_test(man + ": every triangle of his file", triangles >= FILES[man][1], "%d of %d" % [triangles, FILES[man][1]])
	# The engine would choose by itself, and from too near; his own copies are chosen by LighterCopy.
	_test(man + ": no copies made by the engine", (mesh.get("_surfaces")[0] as Dictionary).get("lods", []).is_empty())


func _pictures(man: String) -> void:
	for map: String in ["photo", "relief"]:
		var picture := load("%s%s_real_%s.png" % [BODIES, man, map]) as Texture2D
		_test("%s: the %s holds every pixel of his file" % [man, map], picture.get_width() * picture.get_height() >= FILES[man][2], str(picture.get_size()))


## The same bones at the same places: every movement plays on him as on today's body.
func _bones(man: String, real: ModelBody, light: ModelBody) -> void:
	var a := real._skeleton
	var b := light._skeleton
	var worst := 0.0
	var same := a.get_bone_count() == b.get_bone_count()
	for i in range(mini(a.get_bone_count(), b.get_bone_count())):
		same = same and a.get_bone_name(i) == b.get_bone_name(i) and a.get_bone_parent(i) == b.get_bone_parent(i)
		worst = maxf(worst, a.get_bone_global_rest(i).origin.distance_to(b.get_bone_global_rest(i).origin))
	_test(man + ": the bones of today's body", same and worst < 0.0005, "(%.2f mm)" % (worst * 1000.0))


func _shadow(man: String, real: ModelBody, light: ModelBody) -> void:
	var shades: Array[MeshInstance3D] = []
	for one: MeshInstance3D in real._skeleton.find_children("*", "MeshInstance3D", false, false):
		if one.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			shades.append(one)
	var copy: Dictionary = (Config.get_value("body", "lighter_copies", {})[man + "_real"] as Array).back()
	_test(man + ": his lightest copy throws his shadow", shades.size() == 1 and shades[0].mesh.resource_path.begins_with(copy["scene"]), str(shades.map(func(m: MeshInstance3D) -> String: return m.mesh.resource_path)))
	_test(man + ": his inside is not drawn", (real._meshes[0].material_override as ShaderMaterial).shader.code.contains("cull_back"))
	_test(man + ": he throws none himself", real._meshes.all(func(m: MeshInstance3D) -> bool: return m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	_test(man + ": today's body still throws its own", light._meshes.all(func(m: MeshInstance3D) -> bool: return m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON))


## Each of them is worn when his full model is chosen in the settings, and the lighter body when it is not.
func _chosen() -> void:
	var before := Settings.real_bodies
	for id: String in Config.get_value("body", "real_men", {}):
		Settings.real_bodies = true
		var full := BodyDress.crew_man(id).get_file().get_basename()
		Settings.real_bodies = false
		var light := BodyDress.crew_man(id).get_file().get_basename()
		_test("%s: his full model, or the lighter one of the settings" % id, full == light + "_real" and FILES.has(light), "%s, %s" % [full, light])
	Settings.real_bodies = before

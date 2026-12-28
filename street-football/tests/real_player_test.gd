extends Node
## The full model of the user's player (body.json real_men): nothing of his file is taken out, he stands on
## the bones of today's body, and that lighter body throws his shadow (ShadowTwin).
##   godot --headless --path street-football res://tests/real_player_test.tscn --quit-after 3000

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const REAL := "res://assets/art/players/bodies/man_0_real"
const LIGHT := "res://assets/art/players/bodies/man_0"
## His file "Midnight Confidence_with_skeleton.fbx": points, triangles, and the pixels of its picture.
const FILE_POINTS := 104268
const FILE_TRIANGLES := 208688
const FILE_PIXELS := 2048 * 2048

var _failures := 0


func _ready() -> void:
	var real := _dress(REAL)
	var light := _dress(LIGHT)
	_model(real)
	_pictures()
	_bones(real, light)
	_shadow(real, light)
	print("REAL PLAYER TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test(what: String, ok: bool, detail: String = "") -> void:
	_failures += 0 if ok else 1
	print("TEST %s %s %s" % ["PASS" if ok else "FAIL", what, detail])


func _dress(body: String) -> ModelBody:
	var p: Player = PLAYER_SCENE.instantiate()
	add_child(p)
	p.set_process(false)
	p.use_model_body(body + ".glb")
	return p._animator.model


func _model(real: ModelBody) -> void:
	var mesh := real._meshes[0].mesh as ArrayMesh
	var arrays := mesh.surface_get_arrays(0)
	var points := {}
	for at: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		points[at] = true
	var triangles: int = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	_test("every point of his file", points.size() >= FILE_POINTS, "%d of %d" % [points.size(), FILE_POINTS])
	_test("every triangle of his file", triangles >= FILE_TRIANGLES, "%d of %d" % [triangles, FILE_TRIANGLES])
	# The engine would draw a lighter copy of him from a few meters.
	_test("no lighter copies from afar", (mesh.get("_surfaces")[0] as Dictionary).get("lods", []).is_empty())


func _pictures() -> void:
	for map: String in ["photo", "relief"]:
		var picture := load("%s_%s.png" % [REAL, map]) as Texture2D
		_test("the %s holds every pixel of his file" % map, picture.get_width() * picture.get_height() >= FILE_PIXELS, str(picture.get_size()))


## The same bones at the same places: every movement plays on him as on today's body.
func _bones(real: ModelBody, light: ModelBody) -> void:
	var a := real._skeleton
	var b := light._skeleton
	var worst := 0.0
	var same := a.get_bone_count() == b.get_bone_count()
	for i in range(mini(a.get_bone_count(), b.get_bone_count())):
		same = same and a.get_bone_name(i) == b.get_bone_name(i) and a.get_bone_parent(i) == b.get_bone_parent(i)
		worst = maxf(worst, a.get_bone_global_rest(i).origin.distance_to(b.get_bone_global_rest(i).origin))
	_test("the bones of today's body", same and worst < 0.0005, "(%.2f mm)" % (worst * 1000.0))


func _shadow(real: ModelBody, light: ModelBody) -> void:
	var shades: Array[MeshInstance3D] = []
	for one: MeshInstance3D in real._skeleton.find_children("*", "MeshInstance3D", false, false):
		if one.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			shades.append(one)
	_test("the lighter body throws his shadow", shades.size() == light._meshes.size() and shades[0].mesh == light._meshes[0].mesh)
	_test("his inside is not drawn", (real._meshes[0].material_override as ShaderMaterial).shader.code.contains("cull_back"))
	_test("he throws none himself", real._meshes.all(func(m: MeshInstance3D) -> bool: return m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	_test("today's body still throws its own", light._meshes.all(func(m: MeshInstance3D) -> bool: return m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON))

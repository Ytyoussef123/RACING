extends Node
## The clothes of the players (docs/features/player-clothes.md): his pictures say what is cloth and what is not, the edge of
## his shirt is one line all round him, the cloth is held at the top and free at its edge, and it answers what his body does:
## arms up, a bent waist, a lifted thigh, a body that leans (ClothFolds). By night his black clothes get less light.
##   godot --headless --path street-football res://tests/clothes_test.tscn --quit-after 3000
## Prints "TEST PASS/FAIL ..." and "CLOTHES TESTS DONE: N failure(s)".

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const BODIES := "res://assets/art/players/bodies/"
const MEN: Array[String] = ["man_0", "man_0_real", "man_1", "man_1_real", "man_2", "man_2_real"]
const KITS: Array[String] = ["body_0", "body_1", "body_2", "body_3"]
## Regions of a body (tools/players/cloth_look.py): COLOR.r * 15.
const FRONT := 3
const BACK := 4
const SHORTS := 6
const CORDS := 10

var _failures := 0


func _ready() -> void:
	for man in MEN:
		_regions(man)
		_picture(man)
		_material(man)
	for kit in KITS:
		_loose_shirt(kit)
	_movements()
	print("CLOTHES TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test(what: String, ok: bool, detail: String = "") -> void:
	_failures += 0 if ok else 1
	print("TEST %s %s %s" % ["PASS" if ok else "FAIL", what, detail])


func _player(body: String) -> Player:
	var p: Player = PLAYER_SCENE.instantiate()
	add_child(p)
	p.set_process(false)
	p.use_model_body(BODIES + body + ".glb")
	return p


func _arrays(body: String) -> Array:
	var scene := (load(BODIES + body + ".glb") as PackedScene).instantiate()
	var mesh := (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	scene.free()
	return mesh.surface_get_arrays(0)


## The shirt hangs over the shorts with one even edge: ragged, it tears into points when it swings.
func _regions(man: String) -> void:
	var arrays := _arrays(man)
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var lowest: PackedFloat32Array = []
	lowest.resize(36)
	lowest.fill(9.0)
	var cords := 0
	var held := 0.0
	var free := 0.0
	for i in range(at.size()):
		var region := roundi(colors[i].r * 15.0)
		cords += int(region == CORDS)
		if region != FRONT and region != BACK:
			continue
		var side := posmod(int(rad_to_deg(atan2(at[i].x, at[i].z + 0.025)) / 10.0 + 18.0), 36)
		if at[i].y < 1.1:
			lowest[side] = minf(lowest[side], at[i].y)
		if at[i].y > 1.45:
			held = maxf(held, colors[i].g)
		free = maxf(free, colors[i].g)
	var step := 0.0
	for side in range(36):
		step = maxf(step, absf(lowest[side] - lowest[(side + 1) % 36]))
	# (A triangle of the light bodies is 2 to 3 cm wide.)
	_test(man + ": the edge of his shirt is one line", step < (0.015 if man.ends_with("_real") else 0.04), "steps of %.1f cm at most in 10 degrees" % (step * 100.0))
	_test(man + ": the shirt is held at the shoulders and free at its edge", held < 0.05 and free > 0.9, "%.2f %.2f" % [held, free])
	_test(man + ": cords only where his model file has them", (cords > 0) == man.begins_with("man_0"), str(cords))


## Alpha of his picture: cloth or not. Without it his skin would have folds, or his shirt would shine.
func _picture(man: String) -> void:
	var picture := (load(BODIES + man + "_photo.png") as Texture2D).get_image()
	picture.decompress()
	var arrays := _arrays(man)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var size := Vector2(picture.get_size())
	var right := [0, 0]
	var all := [0, 0]
	for i in range(0, uv.size(), 7):
		var region := roundi(colors[i].r * 15.0)
		var cloth := int(region >= FRONT and region <= 7 or region == CORDS)
		var pixel := Vector2i((uv[i] * size).clamp(Vector2.ZERO, size - Vector2.ONE))
		all[cloth] += 1
		right[cloth] += int(int(picture.get_pixelv(pixel).a > 0.5) == cloth)
	_test(man + ": his picture knows cloth from skin", right[0] > 0.93 * all[0] and right[1] > 0.93 * all[1],
		"skin %.1f %%, cloth %.1f %%" % [100.0 * right[0] / all[0], 100.0 * right[1] / all[1]])


func _material(man: String) -> void:
	var p := _player(man)
	var cloth := p._animator.model._meshes[0].material_override as ShaderMaterial
	var names := {}
	for uniform: Dictionary in cloth.shader.get_shader_uniform_list():
		names[uniform["name"]] = true
	var missing: Array = BodyDress.CLOTH.keys().filter(func(key: String) -> bool:
		return key.begins_with("cloth_") and key != "cloth_white" and key != "cloth_light" and not names.has(key))
	_test(man + ": his shader has the cloth of cloth.gdshaderinc", missing.is_empty() and names.has("live_slope"), str(missing))
	p.free()


## Team kits: the shirt hangs down from the chest instead of going in at the waist like a skin.
func _loose_shirt(kit: String) -> void:
	var arrays := _arrays(kit)
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var wide := {"chest": 0.0, "edge": 0.0}
	var low := 9.0
	for i in range(at.size()):
		var region := roundi(colors[i].r * 15.0)
		if region == FRONT or region == BACK:
			low = minf(low, at[i].y)
	for i in range(at.size()):
		var region := roundi(colors[i].r * 15.0)
		if region != FRONT and region != BACK:
			continue
		var part := "edge" if at[i].y < low + 0.06 else "chest" if absf(at[i].y - 1.27) < 0.03 else ""
		if not part.is_empty():
			wide[part] = maxf(wide[part], absf(at[i].x))
	_test(kit + ": his shirt hangs from the chest", wide["edge"] > 0.92 * wide["chest"], "half %.1f cm at the chest, %.1f at the edge" % [wide["chest"] * 100.0, wide["edge"] * 100.0])


func _movements() -> void:
	var p := _player("man_0_real")
	var bones: Skeleton3D = p._animator.model._skeleton
	var folds := ClothFolds.new()
	_test("a body with the usual bones has folds", folds.setup(bones))
	var stand := _after(folds, bones, {})
	# (In his file his arms are held away from him.)
	_test("standing: little pull, both sides alike", stand["arms"].x < 0.45 and absf(stand["arms"].x - stand["arms"].y) < 0.01 and stand["shirt"].length() < 0.03, str(stand["arms"]))
	var up := _after(folds, bones, {"LeftArm": Vector3.UP})
	_test("one arm up pulls the shirt on that side", up["arms"].x > 0.9 and up["arms"].y < 0.45, str(up["arms"]))
	var bent := _after(folds, bones, {"Spine": Vector3(0.0, 0.85, 0.53)})
	_test("a man who leans ahead: the shirt hangs away from his belly", bent["shirt"].z > 0.02 and bent["arms"].w > 0.2, str(bent["shirt"]))
	var thigh := _after(folds, bones, {"RightUpLeg": Vector3(0.0, -0.3, 0.95)})
	_test("a lifted thigh folds the shorts on that side", thigh["legs"].z > 0.7 and absf(thigh["legs"].y) < 0.35, str(thigh["legs"]))
	_test("and its cloth hangs down from it", thigh["right"].y < -0.02 and thigh["left"].length() < 0.02, "%s %s" % [thigh["left"], thigh["right"]])
	var basis: Basis = thigh["thigh"]
	_test("the way off a lifted thigh is up, and still outside", basis.z.y > 0.8 and basis.x.x < -0.9, str(basis))
	p.free()


## What the folds become when the bone of each name points that way (body axes) for a second.
func _after(folds: ClothFolds, bones: Skeleton3D, points: Dictionary) -> Dictionary:
	bones.reset_bone_poses()
	var ends := {"LeftArm": "LeftForeArm", "RightUpLeg": "RightLeg", "Spine": "Neck"}
	for name: String in points:
		var bone := bones.find_bone("mixamorig_" + name)
		var now := bones.get_bone_global_pose(bone)
		var way := bones.get_bone_global_pose(bones.find_bone("mixamorig_" + str(ends[name]))).origin - now.origin
		var turn := Basis(Quaternion(way.normalized(), (points[name] as Vector3).normalized()))
		var above := bones.get_bone_global_pose(bones.get_bone_parent(bone))
		bones.set_bone_pose_rotation(bone, (above.basis.inverse() * turn * now.basis).get_rotation_quaternion())
	for i in range(60):
		folds.update(1.0 / 60.0, 0.0)
	return {"arms": folds.arms, "legs": folds.legs, "shirt": folds.shirt, "left": folds.left, "right": folds.right, "thigh": folds.thigh_right}

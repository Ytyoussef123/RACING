extends Node
## The lighter copies the user's full models wear from afar (LighterCopy, tools/players/lighter_copies.mjs): they are made
## from the models of now, near the camera he is always his full model, one body at a time is seen, his shadow does not
## change, and the wet ground of a night court mirrors only his lightest copy.
##   godot --headless --fixed-fps 60 --path street-football res://tests/lighter_copy_test.tscn --quit-after 3000

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const BODIES := "res://assets/art/players/bodies/"
const MEN: Array[String] = ["man_0", "man_1", "man_2"]

var _failures := 0


func _ready() -> void:
	for man in MEN:
		_made_from(man)
	_choice()
	await _match_on("cage_concrete", false)
	await _match_on("city_night", true)
	print("LIGHTER COPY TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test(what: String, ok: bool, detail: String = "") -> void:
	_failures += 0 if ok else 1
	print("TEST %s %s %s" % ["PASS" if ok else "FAIL", what, detail])


## Every point of a copy is a point of the full model as it is now: same place, light, pictures, cloth and bones. It fails
## when the full model has changed since: run tools/players/lighter_copies.mjs again.
func _made_from(man: String) -> void:
	var full := _points(BODIES + man + "_real.glb")
	var there := {}
	for i in range(full["count"]):
		there[_point(full, i)] = true
	var before: int = full["triangles"]
	for entry: Dictionary in Config.get_value("body", "lighter_copies", {})[man + "_real"]:
		var copy := _points(entry["scene"])
		var strange := 0
		for i in range(copy["count"]):
			strange += 0 if there.has(_point(copy, i)) else 1
		var name_of: String = str(entry["scene"]).get_file()
		_test(name_of + ": made from his full model of now", strange == 0, "%d of %d points are not his" % [strange, copy["count"]])
		_test(name_of + ": lighter than the one before", copy["triangles"] * 2 < before, "%d triangles, %d" % [copy["triangles"], before])
		_test(name_of + ": as tall and as wide", (copy["box"] as AABB).size.distance_to((full["box"] as AABB).size) < 0.012,
			"%.1f mm" % ((copy["box"] as AABB).size.distance_to((full["box"] as AABB).size) * 1000.0))
		before = copy["triangles"]


## The numbers of a GLB as they are in the file: {rows: [bytes, bytes for one point]..., count, triangles, box}.
func _points(path: String) -> Dictionary:
	var raw := FileAccess.get_file_as_bytes(path)
	var size := raw.decode_u32(12)
	var doc: Dictionary = JSON.parse_string(raw.slice(20, 20 + size).get_string_from_utf8())
	var part: Dictionary = doc["meshes"][0]["primitives"][0]
	var out := {"rows": [], "count": int(doc["accessors"][part["attributes"]["POSITION"]]["count"]),
		"triangles": int(doc["accessors"][part["indices"]]["count"]) / 3}
	for what: String in ["POSITION", "NORMAL", "TEXCOORD_0", "TEXCOORD_1", "COLOR_0", "JOINTS_0", "WEIGHTS_0"]:
		var a: Dictionary = doc["accessors"][part["attributes"][what]]
		var wide: int = {"VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]] * (4 if int(a["componentType"]) == 5126 else 1)
		var from := 28 + size + int(doc["bufferViews"][a["bufferView"]].get("byteOffset", 0)) + int(a.get("byteOffset", 0))
		out["rows"].append([raw.slice(from, from + wide * out["count"]), wide])
	var low: Array = doc["accessors"][part["attributes"]["POSITION"]]["min"]
	var high: Array = doc["accessors"][part["attributes"]["POSITION"]]["max"]
	out["box"] = AABB(Vector3(low[0], low[1], low[2]), Vector3(high[0] - low[0], high[1] - low[1], high[2] - low[2]))
	return out


func _point(points: Dictionary, i: int) -> PackedByteArray:
	var all := PackedByteArray()
	for row: Array in points["rows"]:
		all.append_array((row[0] as PackedByteArray).slice(i * row[1], (i + 1) * row[1]))
	return all


func _choice() -> void:
	var under := PackedFloat32Array([300.0, 125.0])
	_test("near: his full model", LighterCopy.choice(0, 430.0, under, 0.08) == 0 and LighterCopy.choice(2, 430.0, under, 0.08) == 0)
	_test("a little further: the fine copy", LighterCopy.choice(0, 200.0, under, 0.08) == 1 and LighterCopy.choice(2, 200.0, under, 0.08) == 1)
	_test("the match camera: the light copy", LighterCopy.choice(0, 70.0, under, 0.08) == 2)
	_test("at the limit he does not go to and fro", LighterCopy.choice(2, 130.0, under, 0.08) == 2 and LighterCopy.choice(1, 130.0, under, 0.08) == 1
		and LighterCopy.choice(1, 310.0, under, 0.08) == 1 and LighterCopy.choice(0, 310.0, under, 0.08) == 0)


func _match_on(court: String, night: bool) -> void:
	Settings.real_bodies = true
	MatchSetup.test_mode = true
	MatchSetup.test_seed = 3
	MatchSetup.home_team_id = SaveGame.MY_CREW_ID
	MatchSetup.court_id = court
	var game := MATCH_SCENE.instantiate()
	add_child(game)
	await _pictures(3)
	var men: Array[Player] = []
	for p: Player in game.ctx.teams[0].players:
		if _chooser(p) != null:
			men.append(p)
	_test(court + ": his three men have their copies", men.size() == 3, str(men.size()))
	var most := (Config.get_value("body", "lighter_copies", {})["man_0_real"] as Array).size()
	game.process_mode = Node.PROCESS_MODE_DISABLED
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 32.0
	eye.make_current()
	var mirror := LighterCopy.MIRROR_ONLY | NightMatch.MIRROR_LAYER
	# On his phone the picture is 1080 points high; a test without a window has another one.
	var high := float(get_viewport().get("size").y) / 1080.0
	for p in men:
		var chooser := _chooser(p)
		var caster := chooser._copies[-1]
		var shadow := caster.mesh
		for far: Array in [[4.0, 0], [12.0, 1], [27.0, most], [4.0, 0], [45.0, most]]:
			var away: float = 1.0 + (far[0] - 1.0) * high
			eye.look_at_from_position(p._body.global_position + Vector3(0.0, 0.5, 0.86).normalized() * away, p._body.global_position)
			await _pictures(2)
			var what := "%s, %s from %.0f m" % [court, p.profile.id, far[0]]
			_test(what + ": the right body", chooser.worn == far[1], "%d" % chooser.worn)
			_test(what + ": one body is seen", _seen(chooser, eye.cull_mask) == 1, "%d" % _seen(chooser, eye.cull_mask))
			_test(what + ": the lightest copy throws his shadow, alone", _throws(caster, night) and caster.mesh == shadow and _others_throw(chooser) == 0)
			if night:
				_test(what + ": the mirror sees the lightest copy, alone", _seen(chooser, mirror) == 1 and (caster.layers & mirror) != 0, "%d" % _seen(chooser, mirror))
		var clothes := chooser._full[0].material_override
		var same := chooser._copies.filter(func(m: MeshInstance3D) -> bool: return m.material_override == clothes).size()
		_test("%s, %s: his copies wear his clothes" % [court, p.profile.id], same == most and clothes != null)
	eye.free()
	game.free()
	await _pictures(1)


## By day it is on a layer the cameras see, or the engine leaves its shadow out.
func _throws(caster: MeshInstance3D, night: bool) -> bool:
	return caster.is_visible_in_tree() and caster.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF \
		and (night or (caster.layers & LighterCopy.SEEN) != 0)


func _others_throw(chooser: LighterCopy) -> int:
	var others: Array = chooser._full + chooser._copies.slice(0, -1)
	return others.filter(func(m: MeshInstance3D) -> bool: return m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF).size()


## How many of his bodies a camera that sees these layers draws.
func _seen(chooser: LighterCopy, layers: int) -> int:
	var count := 0
	for m: MeshInstance3D in chooser._full + chooser._copies:
		if m.is_visible_in_tree() and (m.layers & layers) != 0 and m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			count += 1
	return count


func _chooser(p: Player) -> LighterCopy:
	var found := p.find_children("*", "LighterCopy", true, false)
	return null if found.is_empty() else found[0]


func _pictures(count: int) -> void:
	for i in range(count):
		await get_tree().process_frame
	RenderingServer.force_draw(false)

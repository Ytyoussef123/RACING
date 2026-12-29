extends Node
## Photographs of the user's three men as the match shows them, each beside his own model file in the same light:
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1600x900 \
##     res://tests/player_look.tscn -- out=/tmp/look court=cage_concrete [models=<folder>] [views=face,body] [tries=<file.json>]
## Writes <out>/<try>_<court>_<view>_<man>.png and <try>_<court>_match.png (the camera of a match).
## views=turn: turn_pictures pictures around each man, <name>_<court>_turn_<man>_<n>.jpg.
## views=cost: how long a picture takes (see _time). rivals=1: three men of the other team instead, in its kit (rivals_id=<team>).
## models: folder with first_player_original.glb, defender_original.glb and winger_original.glb (none: the men alone).
## tries: looks to compare without changing the game: {"name": {"shader": "<path>", "all": {uniform: value},
##   "man_0": {uniform: value}, "env": {property: value}, "sun": {property: value}, "lod": 0 (no lighter copy of the bodies from afar)}}.

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const DT := 1.0 / 60.0
const WHO := {"moussa_kandere": "man_0", "ilyes_benzerrak": "man_1", "leon_achterbosch": "man_2"}
const MODELS := {"man_0": "first_player_original.glb", "man_1": "defender_original.glb", "man_2": "winger_original.glb"}
## Where the camera is and what it looks at, from the point between the man and his model: from, to, fov, width of the picture.
const VIEWS := {
	"face": [Vector3(0.0, 0.02, 2.2), Vector3(0.0, 0.0, 0.0), 20.0],
	"close": [Vector3(0.0, -0.02, 0.9), Vector3(0.0, -0.04, 0.0), 22.0],
	"hair": [Vector3(0.0, 1.0, -2.2), Vector3(0.0, 0.03, 0.0), 20.0],
	"body": [Vector3(0.0, -0.4, 5.2), Vector3(0.0, -0.82, 0.0), 24.0],
	"shirt": [Vector3(0.0, -0.2, 2.6), Vector3(0.0, -0.45, 0.0), 24.0],
	"waist": [Vector3(0.0, -0.6, 2.2), Vector3(0.0, -0.8, 0.0), 20.0],
	"legs": [Vector3(0.0, -1.1, 2.8), Vector3(0.0, -1.35, 0.0), 20.0],
	"nape": [Vector3(0.0, -0.1, -2.6), Vector3(0.0, -0.4, 0.0), 24.0],
	"back": [Vector3(0.0, -0.2, -5.2), Vector3(0.0, -0.82, 0.0), 24.0],
	"side": [Vector3(3.6, -0.2, 3.6), Vector3(0.0, -0.82, 0.0), 24.0],
}

var _opt := {"out": "/tmp/look", "court": "cage_concrete", "models": "", "views": "face,hair,body,shirt,back", "tries": "", "men": "", "gap": "0.38", "rivals": "", "rivals_id": "", "turn_pictures": "60"}
var _match: Node
var _camera := Camera3D.new()
var _men := {}
var _files := {}


func _ready() -> void:
	MatchSetup.test_mode = true
	MatchSetup.test_seed = 5
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=", true, 1)
		_opt[parts[0]] = parts[1]
	MatchSetup.home_team_id = SaveGame.MY_CREW_ID
	MatchSetup.court_id = str(_opt["court"])
	if not str(_opt["rivals_id"]).is_empty():
		MatchSetup.away_team_id = str(_opt["rivals_id"])
	DirAccess.make_dir_recursive_absolute(str(_opt["out"]))
	_match = MATCH_SCENE.instantiate()
	add_child(_match)
	for i in range(4):
		await get_tree().process_frame
	_match.process_mode = Node.PROCESS_MODE_DISABLED
	for child in _match.get_children():
		if child is CanvasLayer:
			child.visible = false
	add_child(_camera)
	_place()
	var tries: Dictionary = {"now": {}}
	if not str(_opt["tries"]).is_empty():
		tries = JSON.parse_string(FileAccess.get_file_as_string(str(_opt["tries"])))
	for name: String in tries:
		_wear(tries[name])
		await _photograph(name)
	print("PLAYER LOOK DONE")
	get_tree().quit()


## The three men in a row, each with his model on his left hand; everybody else far away.
func _place() -> void:
	var people: Array[Player] = _match.ctx.all_players
	var spare := 0
	for p in people:
		var man := str(WHO.get(p.profile.id, "")) if p.team.index == 0 and not p.is_keeper else ""
		if not str(_opt["rivals"]).is_empty():
			man = "man_%d" % _men.size() if p.team.index == 1 and _men.size() < MODELS.size() else ""
		if man.is_empty() or _men.has(man):
			p.reset_to(Vector3(-14.0 + spare * 1.2, 0.0, -9.0), Vector3.BACK)
			spare += 1
		else:
			_men[man] = p
	_match.ctx.ball.position = Vector3(0.0, 1.5, 60.0)
	(_match.get_node("Ball") as Node3D).visible = false
	var i := 0
	for man: String in MODELS:
		var x := (i - 1) * 2.6
		i += 1
		if not _men.has(man):
			print("PLAYER LOOK: nobody wears ", man)
			continue
		var gap := float(_opt["gap"]) if not str(_opt["models"]).is_empty() else 0.0
		(_men[man] as Player).reset_to(Vector3(x - gap, 0.0, 0.0), Vector3.BACK)
		if gap > 0.0:
			_files[man] = _model(str(_opt["models"]).path_join(MODELS[man]), (_men[man] as Player)._animator.model.way().get_scale().y)
			(_files[man] as Node3D).position += Vector3(x + gap, 0.0, 0.0)
	for p in people:
		# Everybody stands the same way each time, to compare two versions (ModelBody takes this from the number of the object).
		p._animator.model._phase = 0.2
		p._animator.model._idle = "idle"
		p._animator._clock = 0.0
	for step in range(50):
		for p in people:
			p.intent = PlayerIntent.new()
			p.update_look(DT)


## His model file, as tall as he is in the game.
func _model(path: String, s: float) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(path, state)
	var scene: Node3D = doc.generate_scene(state)
	add_child(scene)
	var box := AABB()
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = m.global_transform * m.get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
		m.layers = 1 | 2
	scene.scale = Vector3.ONE * s
	scene.position = Vector3(-box.get_center().x, -box.position.y, -box.get_center().z) * s
	return scene


func _wear(look: Dictionary) -> void:
	for man: String in _men:
		for part: MeshInstance3D in (_men[man] as Player).find_children("*", "MeshInstance3D", true, false):
			var m := part.material_override as ShaderMaterial
			if m == null:
				continue
			if look.has("shader"):
				var shader := Shader.new()
				shader.code = FileAccess.get_file_as_string(str(look["shader"]))
				m.shader = shader
			for part_of: String in ["all", man]:
				for key: String in look.get(part_of, {}):
					var value: Variant = look[part_of][key]
					if value is String:
						value = load(value) if (value as String).begins_with("res:") else ImageTexture.create_from_image(Image.load_from_file(value))
					elif value is Array:
						value = Vector3(value[0], value[1], value[2])
					m.set_shader_parameter(key, value)
	get_viewport().mesh_lod_threshold = float(look.get("lod", 1.0))
	var env: Environment = _match.get_node("WorldEnvironment").environment
	for key: String in look.get("env", {}):
		env.set(key, look["env"][key])
	for key: String in look.get("sun", {}):
		_match.get_node("Sun").set(key, look["sun"][key])


func _photograph(name: String) -> void:
	var base := "%s_%s" % [name, _opt["court"]]
	_camera.current = true
	for man: String in _men:
		if not str(_opt["men"]).is_empty() and not man in str(_opt["men"]):
			continue
		var middle: Vector3 = (_men[man] as Player).position
		if _files.has(man):
			middle.x += float(_opt["gap"])
		middle.y = 1.72
		for view: String in str(_opt["views"]).split(",", false):
			if view in ["match", "cost"]:
				continue
			if view == "turn":
				await _turn("%s_turn_%s" % [base, man], Vector3((_men[man] as Player).position.x, 0.0, middle.z))
				continue
			var v: Array = VIEWS[view]
			_camera.fov = v[2]
			_camera.look_at_from_position(middle + v[0], middle + v[1], Vector3.UP)
			await _shot("%s_%s_%s" % [base, view, man])
	if "match" in str(_opt["views"]):
		var cam: MatchCamera = _match.get_node("Camera")
		cam.snap_to(Vector3.ZERO, _match.ctx.court)
		cam.current = true
		await _shot("%s_match" % base)


	if "cost" in str(_opt["views"]):
		await _time(name)


func _turn(label: String, feet: Vector3) -> void:
	var count := int(_opt["turn_pictures"])
	# The camera goes around him: nobody else in its way.
	for p: Player in _match.ctx.all_players:
		p.visible = Vector2(p.position.x - feet.x, p.position.z - feet.z).length() < 0.5
	_camera.fov = 24.0
	for i in range(count):
		var ahead := Vector3.BACK.rotated(Vector3.UP, TAU * i / count)
		_camera.look_at_from_position(feet + ahead * 5.2 + Vector3(0.0, 1.35, 0.0), feet + Vector3(0.0, 0.93, 0.0), Vector3.UP)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(str(_opt["out"]).path_join("%s_%03d.jpg" % [label, i]), 0.95)


## How long this computer takes for a picture (milliseconds, the middle of 15): the camera of a match, then a man who
## fills the picture. Only to compare two versions, on the same computer with nothing else running: not a phone.
func _time(name: String) -> void:
	var cam: MatchCamera = _match.get_node("Camera")
	cam.snap_to(Vector3.ZERO, _match.ctx.court)
	for near: String in ["match", "man_0", "man_1", "man_2"]:
		cam.current = near == "match"
		if near != "match":
			_camera.current = true
			_camera.fov = VIEWS["shirt"][2]
			_camera.look_at_from_position((_men[near] as Player).position + Vector3(0.0, 1.5, 1.5),
				(_men[near] as Player).position + Vector3(0.0, 1.25, 0.0), Vector3.UP)
		for i in range(4):
			await RenderingServer.frame_post_draw
		var took: Array[float] = []
		for i in range(15):
			var from := Time.get_ticks_usec()
			RenderingServer.force_draw(false)
			# The picture is asked for, or the drawing is only queued.
			get_viewport().get_texture().get_image()
			took.append((Time.get_ticks_usec() - from) / 1000.0)
		took.sort()
		print("COST %s %s %.1f ms, %d triangles" % [name, near, took[7], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])


func _shot(label: String) -> void:
	for i in range(2):
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(_opt["out"]).path_join(label + ".png"))

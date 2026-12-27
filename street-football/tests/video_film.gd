extends Node3D
## Films one recorded movement on one of our men with the camera of the video it was captured from (its place,
## turn and lens, picture by picture), to set them side by side. Look only: nothing in the game.
##   xvfb-run -a -s "-screen 0 720x1280x24" godot --path . --rendering-driver opengl3 --resolution 720x1280 \
##     res://tests/video_film.tscn -- out=/tmp/film path=/tmp/film.json clips=/tmp/motions_film.glb
## path: a JSON written by the tool that solved the capture: anim (movement name), step (seconds a picture), times,
##   x, z (his place on the ground), cam_at, cam_axes (camera place and axes), fov (degrees, up and down; fovs: one a picture),
##   ball (rows [t, x, y, z]), goal (feet of its two posts), size, wall (color of the cloth behind). The ball goes to +Z.
## cam=side or cam=front: a still camera at his side or before him instead. from=, to=: pictures to save.

var _out := "/tmp/film"
var _setup: Dictionary = {}
var _model := ModelBody.new()
var _anim: Animation
var _ratio := 1.0
## A meter of the video in our court: our man is not as tall as the one of the video.
var _meter := 1.0
var _locals: Array[Quaternion] = []
var _ball: MeshInstance3D
var _cam := Camera3D.new()
var _view := ""
var _shown := 0
var _set := false
var _last := 9999


func _ready() -> void:
	var path := ""
	var clips := "res://assets/art/players/motions/motions.glb"
	var body := "res://assets/art/players/bodies/man_2.glb"
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"out": _out = parts[1]
			"path": path = parts[1]
			"clips": clips = parts[1]
			"body": body = parts[1]
			"cam": _view = parts[1]
			"from": _shown = int(parts[1])
			"to": _last = int(parts[1])
	_setup = JSON.parse_string(FileAccess.get_file_as_string(path))
	DirAccess.make_dir_recursive_absolute(_out)
	RenderingServer.render_loop_enabled = false
	var holder := Node3D.new()
	add_child(holder)
	if not _model.build(holder, float(Config.get_value("body", "reference_height", 1.75)), body):
		push_error("no body")
		get_tree().quit(1)
		return
	_anim = _clip(clips, str(_setup["anim"]))
	_ratio = _model._skeleton.get_bone_rest(_model._bones["Hips"]).origin.y / ModelLibrary.hips_height("res://assets/art/players/motions/motions.glb")
	for i in range(_model._skeleton.get_bone_count()):
		_locals.append(_model._skeleton.get_bone_rest(i).basis.get_rotation_quaternion())
	_meter = _ratio * _model._skeleton.global_transform.basis.get_scale().y
	_scenery()
	add_child(_cam)
	_cam.fov = float(_setup["fov"]) if _view.is_empty() else 34.0
	_cam.near = 0.05
	_cam.far = 200.0
	_cam.current = true
	print("VIDEO FILM %s, %.2f s, ratio %.3f, meter %.3f" % [_setup["anim"], _anim.length, _ratio, _meter])
	_pose(float(_setup["times"][_shown]))


## The movement in a GLB outside the project (the film's clip never goes into the game).
func _clip(path: String, named: String) -> Animation:
	if path.begins_with("res://"):
		return ModelLibrary.animation_named(path, named)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(path, state)
	var scene := doc.generate_scene(state, 60.0)
	var player := ModelLibrary.find(scene, "AnimationPlayer") as AnimationPlayer
	for full_name in player.get_animation_list():
		if str(full_name).ends_with(named):
			return player.get_animation(full_name)
	return null


func _process(_delta: float) -> void:
	if _anim == null:
		return
	# The body shows a pose one picture later: draw what was set the time before, then set the next one.
	var count := (_setup["times"] as Array).size()
	if _set:
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [_out, _shown], 0.93)
		_shown += 1
	if _shown >= count - 1 or _shown > _last:
		print("VIDEO FILM DONE")
		get_tree().quit()
		return
	var t := float(_setup["times"][_shown])
	_pose(t)
	_place_ball(t)
	_look()
	_set = true


func _pose(t: float) -> void:
	var blender: ClipBlender = _model._blender
	var height := blender.blend(_locals, _anim, minf(t, _anim.length), 1.0, false, 1.0, _ratio)
	var s: Skeleton3D = _model._skeleton
	for i in blender.active:
		s.set_bone_pose_rotation(i, _locals[i])
	s.set_bone_pose_position(_model._bones["Hips"], Vector3(float(_setup["x"][_shown]) * _ratio, height, float(_setup["z"][_shown]) * _ratio))


func _look() -> void:
	if not _view.is_empty():
		var hips := Vector3(float(_setup["x"][_shown]) * _meter, 0.85, float(_setup["z"][_shown]) * _meter)
		var from := Vector3.RIGHT if _view == "side" else Vector3.BACK
		_cam.position = hips + from * 4.2 + Vector3.UP * 0.35
		_cam.look_at(hips, Vector3.UP)
		return
	var at: Array = _setup["cam_at"][_shown]
	if _setup.has("fovs"):
		_cam.fov = float(_setup["fovs"][_shown])
	var axes: Array = _setup["cam_axes"][_shown]
	_cam.transform = Transform3D(Basis(_v(axes[0]), _v(axes[1]), _v(axes[2])).orthonormalized(), _v(at) * _meter)


func _place_ball(t: float) -> void:
	var rows: Array = _setup["ball"]
	var i := 0
	while i < rows.size() - 2 and float(rows[i + 1][0]) < t:
		i += 1
	var k := clampf((t - float(rows[i][0])) / maxf(0.0001, float(rows[i + 1][0]) - float(rows[i][0])), 0.0, 1.0)
	_ball.position = _v((rows[i] as Array).slice(1)).lerp(_v((rows[i + 1] as Array).slice(1)), k) * _meter
	_ball.rotation.x = t * 14.0


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## A green pitch, a red cloth behind and the goal, where the video has them.
func _scenery() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.86, 0.85, 0.82)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.9, 0.9, 0.9)
	e.ambient_light_energy = 0.6
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-62.0, 160.0, 0.0)
	sun.light_energy = 0.75
	sun.shadow_enabled = true
	add_child(sun)
	_box(Vector3(0.0, -0.05, 0.0), Vector3(120.0, 0.1, 120.0), Color(0.27, 0.36, 0.2), 0.0)
	var a := _v(_setup["goal"][0]) * _meter
	var b := _v(_setup["goal"][1]) * _meter
	var along := (b - a).normalized()
	var way := along.cross(Vector3.UP)
	if way.z < 0.0:
		way = -way
	var turn := atan2(-along.z, along.x)
	var mid := (a + b) * 0.5
	var high := 2.44 * float(_setup["size"]) * _meter
	var wall: Array = _setup.get("wall", [0.72, 0.13, 0.22])
	_box(mid + way * 3.0 + Vector3.UP * 2.6, Vector3(90.0, 5.2, 0.2), Color(wall[0], wall[1], wall[2]), turn)
	_box(mid + Vector3.UP * 0.005, Vector3(60.0, 0.012, 0.12), Color.WHITE, turn)
	_box(mid - way * 5.5 + Vector3.UP * 0.005, Vector3(22.0, 0.012, 0.12), Color.WHITE, turn)
	_box(mid + Vector3.UP * high, Vector3(a.distance_to(b), 0.12, 0.12), Color.WHITE, turn)
	for post: Vector3 in [a, b]:
		_box(post + Vector3.UP * high * 0.5, Vector3(0.12, high, 0.12), Color.WHITE, turn)
	_ball = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.115
	sphere.height = 0.23
	_ball.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/art/courts/ball.png")
	_ball.material_override = mat
	add_child(_ball)


func _box(at: Vector3, size: Vector3, color: Color, turn: float) -> void:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	m.mesh = mesh
	m.position = at
	m.rotation.y = turn
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	m.material_override = mat
	add_child(m)

extends Node3D
## Films one recorded movement of motions.glb on one of our men, from a fixed camera, to set it beside
## the video it was captured from (a Google Flow video read by DeepMotion). Look only: nothing in the game.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##     res://tests/clip_film.tscn -- out=/tmp/clip path=/tmp/film.json
## path: a JSON written by the tool that made the clip, with
##   anim (movement name), fps (pictures a second to save), seconds, body (GLB of the man),
##   x, z (his place on the ground each 1/60 s, in the movement's units: the game never takes it),
##   camera_way (from him toward the camera), camera_distance, camera_height, look_height, fov,
##   camera_side (meters to the right of him on the picture), contact (seconds: his right foot meets the ball),
##   ball (optional: rows [t, right, height, toward the camera] in meters, from his right toes at contact, as the
##   camera sees it), goal (optional: [right, toward the camera, turn in degrees], from the same point).
## Pictures: <out>/0000.jpg...

const MOTIONS := "res://assets/art/players/motions/motions.glb"

var _out := "/tmp/clip"
var _setup: Dictionary = {}
var _model := ModelBody.new()
var _anim: Animation
var _ratio := 1.0
var _locals: Array[Quaternion] = []
var _ball: MeshInstance3D
var _frame := 0
var _shown := 0
var _start := Vector3.ZERO
var _contact := Vector3.ZERO
var _way := Vector3.BACK
var _right := Vector3.RIGHT
var _wall: MeshInstance3D


func _ready() -> void:
	var path := ""
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"out": _out = parts[1]
			"path": path = parts[1]
	_setup = JSON.parse_string(FileAccess.get_file_as_string(path))
	DirAccess.make_dir_recursive_absolute(_out)
	RenderingServer.render_loop_enabled = false
	_scenery()
	var holder := Node3D.new()
	add_child(holder)
	if not _model.build(holder, float(_setup.get("height", Config.get_value("body", "reference_height", 1.75))), str(_setup["body"])):
		push_error("no body")
		get_tree().quit(1)
		return
	_anim = ModelLibrary.animation_named(MOTIONS, str(_setup["anim"]))
	_ratio = _model._skeleton.get_bone_rest(_model._bones["Hips"]).origin.y / ModelLibrary.hips_height(MOTIONS)
	for i in range(_model._skeleton.get_bone_count()):
		_locals.append(_model._skeleton.get_bone_rest(i).basis.get_rotation_quaternion())
	_camera()
	_pose(float(_setup.get("contact", 0.0)))
	var s: Skeleton3D = _model._skeleton
	var toe := s.global_transform * s.get_bone_global_pose(_model._bones["RightToeBase"]).origin
	_contact = Vector3(toe.x, 0.0, toe.z)
	var goal: Array = _setup.get("goal", [])
	if goal.size() >= 3:
		_goal(_contact + _right * float(goal[0]) + _way * float(goal[1]), atan2(_way.x, _way.z) + deg_to_rad(float(goal[2])))
	print("CLIP FILM %s, %.2f s" % [_setup["anim"], _anim.length])


func _process(_delta: float) -> void:
	if _anim == null:
		return
	var t := _shown / float(_setup["fps"])
	if t > minf(float(_setup.get("seconds", _anim.length)), _anim.length):
		print("CLIP FILM DONE: %d pictures" % _shown)
		get_tree().quit()
		return
	_pose(t)
	_place_ball(t)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [_out, _shown], 0.92)
	_shown += 1


## The movement's pose at `t`, with his place on the ground (the game itself takes only the height).
func _pose(t: float) -> void:
	var blender: ClipBlender = _model._blender
	var height := blender.blend(_locals, _anim, t, 1.0, false, 1.0, _ratio)
	var s: Skeleton3D = _model._skeleton
	for i in blender.active:
		s.set_bone_pose_rotation(i, _locals[i])
	var xs: Array = _setup["x"]
	var zs: Array = _setup["z"]
	var k := clampi(int(round(t * 60.0)), 0, xs.size() - 1)
	s.set_bone_pose_position(_model._bones["Hips"], Vector3(float(xs[k]) * _ratio, height, float(zs[k]) * _ratio))


func _place_ball(t: float) -> void:
	var rows: Array = _setup.get("ball", [])
	if rows.is_empty():
		_ball.visible = false
		return
	var i := 0
	while i < rows.size() - 2 and float(rows[i + 1][0]) < t:
		i += 1
	var a: Array = rows[i]
	var b: Array = rows[i + 1]
	var k := clampf((t - float(a[0])) / maxf(0.0001, float(b[0]) - float(a[0])), 0.0, 1.0)
	var r := lerpf(float(a[1]), float(b[1]), k)
	var h := lerpf(float(a[2]), float(b[2]), k)
	var c := lerpf(float(a[3]), float(b[3]), k)
	_ball.position = _contact + _right * r + _way * c + Vector3.UP * h
	_ball.rotation.x = t * 9.0


func _camera() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	_way = Vector3(_setup["camera_way"][0], 0.0, _setup["camera_way"][2]).normalized()
	_right = (-_way).cross(Vector3.UP).normalized()
	var way := _way
	var right := _right
	var side := float(_setup.get("camera_side", 0.0))
	var at := _start + right * side + Vector3.UP * float(_setup.get("look_height", 0.95))
	cam.position = _start + right * side + way * float(_setup.get("camera_distance", 4.4)) + Vector3.UP * float(_setup.get("camera_height", 1.3))
	cam.fov = float(_setup.get("fov", 30.0))
	cam.look_at_from_position(cam.position, at, Vector3.UP)
	cam.current = true
	# The wall behind him, across the picture.
	_wall.position = _start - way * float(_setup.get("wall_distance", 9.0)) + Vector3.UP * 4.0
	_wall.rotation.y = atan2(way.x, way.z)


## A plain grey court like the video's, its wall, one small goal and a ball.
func _scenery() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.7, 0.71, 0.72)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.86, 0.88)
	e.ambient_light_energy = 0.55
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 30.0, 0.0)
	sun.light_energy = 0.7
	sun.shadow_enabled = true
	add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60.0, 60.0)
	floor_mesh.mesh = plane
	floor_mesh.material_override = _flat(Color(0.42, 0.43, 0.44))
	var wall := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(60.0, 8.0, 0.3)
	wall.mesh = box
	wall.material_override = _flat(Color(0.6, 0.61, 0.62))
	wall.position = Vector3(0.0, 4.0, 0.0)
	_wall = wall
	add_child(wall)
	add_child(floor_mesh)
	_ball = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.11
	sphere.height = 0.22
	_ball.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/art/courts/ball.png")
	_ball.material_override = mat
	add_child(_ball)


## A goal 2 m wide and 1.3 m high, its mouth facing `angle` (radians around up).
func _goal(middle: Vector3, angle: float) -> void:
	var g := Node3D.new()
	g.position = middle
	g.rotation.y = angle
	add_child(g)
	var white := _flat(Color(0.92, 0.92, 0.92))
	for part: Array in [[Vector3(-1.0, 0.65, 0.0), Vector3(0.08, 1.3, 0.08)], [Vector3(1.0, 0.65, 0.0), Vector3(0.08, 1.3, 0.08)],
			[Vector3(0.0, 1.3, 0.0), Vector3(2.08, 0.08, 0.08)], [Vector3(-1.0, 0.04, -0.8), Vector3(0.05, 0.05, 1.6)],
			[Vector3(1.0, 0.04, -0.8), Vector3(0.05, 0.05, 1.6)], [Vector3(0.0, 0.04, -1.6), Vector3(2.0, 0.05, 0.05)]]:
		var bar := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[1]
		bar.mesh = box
		bar.position = part[0]
		bar.material_override = white
		g.add_child(bar)
	var net := StandardMaterial3D.new()
	net.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net.albedo_color = Color(0.15, 0.15, 0.15, 0.16)
	net.cull_mode = BaseMaterial3D.CULL_DISABLED
	for side: Array in [[Vector3(-1.0, 0.65, -0.8), Vector3(0.0, 1.3, 1.6)], [Vector3(1.0, 0.65, -0.8), Vector3(0.0, 1.3, 1.6)],
			[Vector3(0.0, 0.65, -1.6), Vector3(2.0, 1.3, 0.0)], [Vector3(0.0, 1.3, -0.8), Vector3(2.0, 0.0, 1.6)]]:
		var cloth := MeshInstance3D.new()
		var plane := BoxMesh.new()
		plane.size = (side[1] as Vector3) + Vector3.ONE * 0.005
		cloth.mesh = plane
		cloth.position = side[0]
		cloth.material_override = net
		g.add_child(cloth)


func _flat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	return m

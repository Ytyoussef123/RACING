class_name NightLook
extends Node3D
## Trial, not in the game: turns the court of a running match into a night in the rain. What costs a
## phone most today (the sun, its shadows, light on every point of the ground) is switched off, and
## small pictures take its place. Numbers: tests/night/looks.json.

const HERE := "res://tests/night/"
const COURT := "res://assets/art/courts/"
## Seen by the mirror camera: everything but the ground, the rain and the marks.
const MIRROR_LAYER := 2
const LIGHT_AREA := Vector2(100.0, 80.0)
const LIGHT_PIXELS := Vector2i(200, 160)

var _look: Dictionary = {}
var _match: Node
var _mirror: SubViewport
var _eye: Camera3D
var _shades: MultiMesh
var _lamps: Array[Vector3] = []


static func put_on(match_node: Node, look: String) -> NightLook:
	var night := NightLook.new()
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HERE + "looks.json"))
	night._look = all["common"]
	night._look.merge(all[look], true)
	night._match = match_node
	match_node.add_child(night)
	night._build()
	return night


func _build() -> void:
	for place: Array in _look["lamp_places"]:
		_lamps.append(Vector3(place[0], _num("lamp_height"), place[1]))
	_build_mirror()
	_build_light()
	_dress_court()
	_build_lamps()
	_build_signs()
	_build_rain()
	_build_shades()
	# Black clothes keep more light than by day, or those players are lost on the dark ground.
	for p: Player in _match.ctx.all_players:
		for body: Node in p.find_children("*", "MeshInstance3D", true, false):
			var cloth := (body as MeshInstance3D).material_override as ShaderMaterial
			if cloth != null and cloth.get_shader_parameter("black_fill") != null:
				cloth.set_shader_parameter("black_fill", _num("black_fill"))
	for node: Node in _match.find_children("*", "VisualInstance3D", true, false):
		if _is_mirrored(node):
			(node as VisualInstance3D).layers |= MIRROR_LAYER
	update()


## The players, the ball and what stands on or around the court.
func _is_mirrored(node: Node) -> bool:
	if node is Light3D or node.has_meta("flat"):
		return false
	var court: Node = _match.get_node("Court")
	if court.is_ancestor_of(node) or node.has_meta("mirrored"):
		return true
	var visual: Node = _match.get_node("Ball/Visual")
	return visual.is_ancestor_of(node) or (_match.get_node("Players").is_ancestor_of(node) and node is MeshInstance3D and (node as MeshInstance3D).skin != null)


## After the camera of the match has moved: the mirror camera is the same one under the ground.
func update() -> void:
	var from: Camera3D = _match.get_viewport().get_camera_3d()
	var t := from.global_transform
	var flip := func(v: Vector3) -> Vector3: return Vector3(v.x, -v.y, v.z)
	# Turned upside down, so that right stays right: the ground reads the picture from bottom to top.
	_eye.global_transform = Transform3D(Basis(flip.call(t.basis.x), -flip.call(t.basis.y), flip.call(t.basis.z)), flip.call(t.origin))
	_eye.fov = from.fov
	var size := Vector2(_match.get_window().size) * _num("reflection_size")
	_mirror.size = Vector2i(size)
	_place_shades()


func _process(_delta: float) -> void:
	update()


func _build_mirror() -> void:
	_mirror = SubViewport.new()
	_mirror.world_3d = _match.get_viewport().world_3d
	_mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_mirror.positional_shadow_atlas_size = 0
	_mirror.msaa_3d = Viewport.MSAA_DISABLED
	add_child(_mirror)
	_eye = Camera3D.new()
	_eye.cull_mask = MIRROR_LAYER
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = _tint("sky")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _tint("night_color").lerp(Color.WHITE, 0.4)
	env.ambient_light_energy = 0.9
	_eye.environment = env
	_mirror.add_child(_eye)
	_eye.make_current()


## The players keep real light, but few and without shadows; the court has none.
func _build_light() -> void:
	var sun: DirectionalLight3D = _match.get_node("Sun")
	sun.shadow_enabled = false
	sun.light_color = _tint("lamp_color")
	# From the far lamps: a wet edge of light on hair and shoulders.
	sun.rotation_degrees = Vector3(-38.0, 160.0, 0.0)
	sun.light_energy = 3.4 * _num("lamp_energy")
	sun.light_specular = 1.6
	var near := DirectionalLight3D.new()
	near.light_color = _tint("lamp_color")
	near.light_energy = 2.0 * _num("lamp_energy")
	near.rotation_degrees = Vector3(-42.0, -28.0, 0.0)
	add_child(near)
	# Lights too are only seen by a camera that sees their layer.
	sun.layers |= MIRROR_LAYER
	near.layers |= MIRROR_LAYER
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = _tint("sky")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _tint("night_color").lerp(Color.WHITE, 0.35)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.9
	(_match.get_node("WorldEnvironment") as WorldEnvironment).environment = env


## The light of all the lamps on the ground, computed once.
func _light_map() -> ImageTexture:
	var image := Image.create(LIGHT_PIXELS.x, LIGHT_PIXELS.y, false, Image.FORMAT_RGBH)
	var lamp := _tint("lamp_color").srgb_to_linear() * _num("lamp_energy")
	var night := _tint("night_color").srgb_to_linear() * _num("night_energy")
	var lantern := _tint("lantern_color").srgb_to_linear()
	var reach := _num("lamp_reach")
	var court: CourtData = _match.ctx.court
	var wall_z := -court.half_width - 7.0
	for y in range(LIGHT_PIXELS.y):
		for x in range(LIGHT_PIXELS.x):
			var at := (Vector2(x + 0.5, y + 0.5) / Vector2(LIGHT_PIXELS) - Vector2.ONE * 0.5) * LIGHT_AREA
			var sum := 0.0
			for place in _lamps:
				# They are turned a little toward the court.
				var d2 := at.distance_squared_to(Vector2(place.x, place.z * 0.62)) / (reach * reach)
				sum += 1.0 / (1.0 + d2 * d2 * 0.6 + d2)
			var street := exp(-absf(at.y - wall_z) * 0.45) * (0.4 + 0.6 * pow(absf(sin(PI * at.x / _num("lantern_spacing"))), 2.0))
			var c := lamp * sum * 1.65 + night + lantern * street * 0.7
			image.set_pixel(x, y, c)
	return ImageTexture.create_from_image(image)


func _puddle_map() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 8
	noise.frequency = 0.016
	noise.fractal_octaves = 4
	var image := noise.get_seamless_image(256, 256)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _dress_court() -> void:
	var light := _light_map()
	var puddles := _puddle_map()
	var slopes: Texture2D = load(COURT + "ground_normal.png")
	var windows: Array = _look["window_colors"]
	for node: MeshInstance3D in _match.get_node("Court").get_children():
		var was := node.material_override as StandardMaterial3D
		var mat := ShaderMaterial.new()
		var picture := was.albedo_texture
		var name_of := picture.resource_path.get_file() if picture != null else ""
		var box := node.get_aabb()
		if box.end.y < 0.05:
			node.set_meta("flat", true)
			mat.shader = load(HERE + "ground.gdshader")
			mat.set_shader_parameter("slope_map", slopes)
			mat.set_shader_parameter("light_map", light)
			mat.set_shader_parameter("light_size", LIGHT_AREA)
			mat.set_shader_parameter("mirror", _mirror.get_texture())
			mat.set_shader_parameter("puddles", puddles)
			mat.set_shader_parameter("wet", _num("wet"))
			mat.set_shader_parameter("worn", was.detail_enabled)
			mat.set_shader_parameter("wear_map", was.detail_albedo)
		else:
			mat.shader = load(HERE + "wall.gdshader")
			mat.set_shader_parameter("facade", name_of == "facade.png")
			mat.set_shader_parameter("night", _tint("night_color"))
			mat.set_shader_parameter("night_energy", _num("night_energy"))
			mat.set_shader_parameter("lamp", _tint("lamp_color"))
			mat.set_shader_parameter("flood", 0.18 if name_of == "facade.png" else 0.62 * _num("lamp_energy"))
			mat.set_shader_parameter("lantern", _tint("lantern_color"))
			mat.set_shader_parameter("lantern_spacing", _num("lantern_spacing"))
			mat.set_shader_parameter("lantern_height", _num("lantern_height"))
			for i in range(3):
				mat.set_shader_parameter("window_" + "abc"[i], Color.html(windows[i]))
			mat.set_shader_parameter("windows_lit", _num("windows_lit"))
		mat.set_shader_parameter("tint", was.albedo_color)
		if picture != null:
			mat.set_shader_parameter("albedo_map", picture)
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_lamps() -> void:
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.05, 0.06, 0.08)
	var bright := StandardMaterial3D.new()
	bright.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bright.albedo_color = _tint("lamp_color") * 2.5
	for place in _lamps:
		if place.z > 0.0:
			# Behind the camera: only their light is seen.
			continue
		_solid(BoxMesh.new(), Vector3(0.14, place.y, 0.14), Vector3(place.x, place.y * 0.5, place.z), steel)
		for i in range(3):
			_solid(BoxMesh.new(), Vector3(0.5, 0.34, 0.12), place + Vector3((i - 1) * 0.6, 0.0, 0.1), bright)
		_glow(place + Vector3(0.0, 0.0, 0.3), Vector2.ONE * 6.5, 0, _tint("lamp_color"), 0.75)
	# The small lamps on the houses, with their light in the wet air.
	var court: CourtData = _match.ctx.court
	var z := -court.half_width - 7.0
	var spacing := _num("lantern_spacing")
	var x := -spacing * 6.5
	while x < spacing * 7.0:
		var at := Vector3(x, _num("lantern_height"), z + 0.25)
		_solid(BoxMesh.new(), Vector3(0.34, 0.14, 0.3), at, bright)
		_glow(at, Vector2.ONE * 2.6, 0, _tint("lantern_color"), 0.55)
		_glow(at + Vector3(0.0, -1.7, 0.35), Vector2(3.6, 3.4), 1, _tint("lantern_color"), 0.42)
		x += spacing


func _build_signs() -> void:
	var court: CourtData = _match.ctx.court
	var colors: Array = _look["sign_colors"]
	var signs: Array = _look["signs"]
	var size := _num("sign_size")
	for i in range(signs.size()):
		var at := Vector3(signs[i][0], signs[i][1], -court.half_width - 6.7)
		var board := StandardMaterial3D.new()
		board.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		board.albedo_color = Color(0.012, 0.016, 0.035)
		_solid(BoxMesh.new(), Vector3(size, size, 0.2), at, board)
		var color := Color.html(colors[i])
		_glow(at + Vector3(0.0, 0.0, 0.14), Vector2.ONE * size, 2, color, 2.4, _sign_picture(str(signs[i][2])))
		_glow(at + Vector3(0.0, 0.0, 0.4), Vector2.ONE * size * 2.6, 0, color, 0.22)


## A neon drawing: the distance to a few lines makes the tube and its glow.
func _sign_picture(what: String) -> ImageTexture:
	var lines: Array[PackedVector2Array] = []
	match what:
		"bolt":
			lines = [PackedVector2Array([Vector2(0.58, 0.14), Vector2(0.3, 0.54), Vector2(0.48, 0.54), Vector2(0.4, 0.86), Vector2(0.7, 0.42), Vector2(0.52, 0.42), Vector2(0.58, 0.14)])]
		"crown":
			lines = [PackedVector2Array([Vector2(0.2, 0.72), Vector2(0.16, 0.32), Vector2(0.35, 0.52), Vector2(0.5, 0.22), Vector2(0.65, 0.52), Vector2(0.84, 0.32), Vector2(0.8, 0.72), Vector2(0.2, 0.72)])]
		"bars":
			lines = [PackedVector2Array([Vector2(0.25, 0.2), Vector2(0.5, 0.5), Vector2(0.25, 0.8)]), PackedVector2Array([Vector2(0.5, 0.2), Vector2(0.75, 0.5), Vector2(0.5, 0.8)])]
		_:
			var ring := PackedVector2Array()
			var inner := PackedVector2Array()
			for i in range(33):
				ring.append(Vector2(0.5, 0.5) + Vector2.UP.rotated(TAU * i / 32.0) * 0.34)
			for i in range(6):
				var corner := Vector2(0.5, 0.5) + Vector2.UP.rotated(TAU * i / 5.0) * 0.13
				inner.append(corner)
				lines.append(PackedVector2Array([corner, Vector2(0.5, 0.5) + Vector2.UP.rotated(TAU * i / 5.0) * 0.34]))
			lines.append(ring)
			lines.append(inner)
	var side := 128
	var image := Image.create(side, side, false, Image.FORMAT_L8)
	for y in range(side):
		for x in range(side):
			var p := Vector2(x + 0.5, y + 0.5) / side
			var far := 1.0
			for line in lines:
				for i in range(line.size() - 1):
					far = minf(far, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])))
			var v := smoothstep(0.03, 0.016, far) + 0.35 * exp(-far * 22.0)
			image.set_pixel(x, y, Color(v, v, v))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _build_rain() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var box: Array = _look["rain_box"]
	var streak := QuadMesh.new()
	streak.size = Vector2(0.035, 1.1)
	var drops := _many(streak, int(_num("rain_drops")), "rain.gdshader")
	for i in range(drops.multimesh.instance_count):
		var at := Vector3(rng.randf_range(-0.5, 0.5) * box[0], rng.randf() * box[1], rng.randf_range(-0.5, 0.5) * box[2])
		drops.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		drops.multimesh.set_instance_custom_data(i, Color(rng.randf_range(0.35, 1.0), 0.0, 0.0))
	var rain := drops.material_override as ShaderMaterial
	rain.set_shader_parameter("alpha", _num("rain_alpha"))
	rain.set_shader_parameter("tall", float(box[1]))
	rain.set_shader_parameter("color", _tint("lamp_color"))
	var ring := PlaneMesh.new()
	ring.size = Vector2.ONE * 0.24
	var hits := _many(ring, int(_num("splashes")), "splash.gdshader")
	for i in range(hits.multimesh.instance_count):
		var at := Vector3(rng.randf_range(-0.5, 0.5) * box[0], 0.014, rng.randf_range(-0.5, 0.5) * 25.0)
		hits.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		hits.multimesh.set_instance_custom_data(i, Color(rng.randf_range(0.4, 1.0), rng.randf(), 0.0))
	(hits.material_override as ShaderMaterial).set_shader_parameter("color", _tint("lamp_color"))


func _build_shades() -> void:
	var patch := PlaneMesh.new()
	patch.size = Vector2(0.62, 1.9)
	var node := _many(patch, _match.ctx.all_players.size() * 4, "shades.gdshader")
	_shades = node.multimesh


## Four faint shadows, away from the four nearest lamps.
func _place_shades() -> void:
	var i := 0
	for p: Player in _match.ctx.all_players:
		var near := _lamps.duplicate()
		near.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(p.position) < b.distance_squared_to(p.position))
		for k in range(4):
			var away := Vector3(p.position.x - near[k].x, 0.0, p.position.z - near[k].z)
			var far := maxf(0.5, away.length())
			var way := away / far
			var long := clampf(far / _num("lamp_height"), 0.35, 1.5)
			var basis := Basis(Vector3(way.z, 0.0, -way.x), Vector3.UP, way * long)
			_shades.set_instance_transform(i, Transform3D(basis, Vector3(p.position.x, 0.011 + 0.0004 * k, p.position.z) + way * long * 0.85))
			_shades.set_instance_custom_data(i, Color(0.5 / (1.0 + far * 0.05), 0.0, 0.0))
			i += 1


func _many(mesh: Mesh, count: int, shader: String) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	var mat := ShaderMaterial.new()
	mat.shader = load(HERE + shader)
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-40.0, -1.0, -30.0), Vector3(80.0, 20.0, 60.0))
	add_child(node)
	return node


func _solid(mesh: BoxMesh, size: Vector3, at: Vector3, mat: Material) -> void:
	mesh.size = size
	_show(mesh, at, mat)


func _glow(at: Vector3, size: Vector2, kind: int, color: Color, power: float, picture: Texture2D = null) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	var mat := ShaderMaterial.new()
	mat.shader = load(HERE + "glow.gdshader")
	mat.set_shader_parameter("kind", kind)
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("power", power)
	mat.set_shader_parameter("sign_map", picture)
	_show(quad, at, mat)


func _show(mesh: Mesh, at: Vector3, mat: Material) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta("mirrored", true)
	add_child(node)


func _num(key: String) -> float:
	return float(_look[key])


func _tint(key: String) -> Color:
	return Color.html(str(_look[key]))

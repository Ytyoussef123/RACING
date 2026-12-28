class_name NightRain
extends Node3D
## The rain, the rings where it hits the ground, and the faint shadows a player has under several
## lamps: one draw call each, moved by their shaders. Numbers: data/config/night.json.

const RAIN := preload("res://assets/shaders/night_rain.gdshader")
const SPLASH := preload("res://assets/shaders/night_splash.gdshader")
const SHADES := preload("res://assets/shaders/night_shades.gdshader")
const SHADES_EACH := 4
## Heights over the ground, so that nothing flickers with it or with the lines.
const SHADE_LIFT := 0.011
const SPLASH_LIFT := 0.014

var _ctx: MatchContext
var _lamps: Array[Vector3]
var _drops: MultiMesh
var _shades: MultiMesh
## A bigger pitch has more drops, so that the rain looks the same.
var _share: float = 1.0


func build(ctx: MatchContext, lamps: Array[Vector3]) -> void:
	_ctx = ctx
	_lamps = lamps
	# Its own random numbers: those of the match must not change with the look.
	var rng := RandomNumberGenerator.new()
	var box: Array = Config.get_value("night", "rain_box", [46.0, 14.0, 36.0])
	var grown := ctx.court.growth
	_share = grown.x * grown.y
	var lamp := NightMatch.tint("lamp_color", "#eef0ff")
	var streak := QuadMesh.new()
	streak.size = Vector2(0.035, 1.1)
	var most := 0
	for step: Dictionary in Config.get_value("night", "steps", []):
		most = maxi(most, roundi(int(step["drops"]) * _share))
	var rain := _many(streak, most, RAIN)
	_drops = rain.multimesh
	for i in range(most):
		var at := Vector3(rng.randf_range(-0.5, 0.5) * float(box[0]) * grown.x, rng.randf() * float(box[1]), rng.randf_range(-0.5, 0.5) * float(box[2]) * grown.y)
		_drops.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		_drops.set_instance_custom_data(i, Color(rng.randf_range(0.35, 1.0), 0.0, 0.0))
	var mat := rain.material_override as ShaderMaterial
	mat.set_shader_parameter("alpha", NightMatch.number("rain_alpha", 0.5))
	mat.set_shader_parameter("tall", float(box[1]))
	mat.set_shader_parameter("color", lamp)
	var ring := PlaneMesh.new()
	ring.size = Vector2.ONE * 0.24
	var hits := _many(ring, roundi(NightMatch.number("splashes", 420) * _share), SPLASH)
	for i in range(hits.multimesh.instance_count):
		var at := Vector3(rng.randf_range(-0.5, 0.5) * float(box[0]) * grown.x, SPLASH_LIFT, rng.randf_range(-1.0, 1.0) * ctx.court.half_width)
		hits.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		hits.multimesh.set_instance_custom_data(i, Color(rng.randf_range(0.4, 1.0), rng.randf(), 0.0))
	(hits.material_override as ShaderMaterial).set_shader_parameter("color", lamp)
	var patch := PlaneMesh.new()
	patch.size = Vector2(0.62, 1.9)
	_shades = _many(patch, ctx.all_players.size() * SHADES_EACH, SHADES).multimesh


func show_drops(count: int) -> void:
	_drops.visible_instance_count = mini(roundi(count * _share), _drops.instance_count)


func _process(_delta: float) -> void:
	var part := Engine.get_physics_interpolation_fraction()
	var i := 0
	for p: Player in _ctx.all_players:
		var at := p.shown_position(part)
		var near := _nearest(at)
		for k in range(near.size()):
			var away := Vector3(at.x - near[k].x, 0.0, at.z - near[k].z)
			var far := maxf(0.5, away.length())
			var way := away / far
			var long := clampf(far / near[k].y, 0.35, 1.5)
			var turned := Basis(Vector3(way.z, 0.0, -way.x), Vector3.UP, way * long)
			_shades.set_instance_transform(i, Transform3D(turned, Vector3(at.x, SHADE_LIFT + 0.0004 * k, at.z) + way * long * 0.85))
			_shades.set_instance_custom_data(i, Color(0.5 / (1.0 + far * 0.05), 0.0, 0.0))
			i += 1
	_shades.visible_instance_count = i


func _nearest(at: Vector3) -> Array[Vector3]:
	var near := _lamps.duplicate()
	near.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(at) < b.distance_squared_to(at))
	return near.slice(0, SHADES_EACH)


func _many(mesh: Mesh, count: int, shader: Shader) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = count
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shaders move the pieces: Godot must not hide them by their first places.
	node.custom_aabb = AABB(Vector3(-40.0, -1.0, -30.0), Vector3(80.0, 20.0, 60.0))
	add_child(node)
	return node

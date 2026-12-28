class_name SnowAir
extends Node3D
## The falling snow and the steps the players leave behind them: one draw call each. Numbers:
## data/config/snow.json.

const FLAKES := preload("res://assets/shaders/snow_flakes.gdshader")
const PRINT := preload("res://assets/shaders/snow_print.gdshader")
## Height over the ground: over the lines, under the circle and the pass line.
const PRINT_LIFT := 0.008
## Further than this in one picture is a restart, not a run.
const JUMP := 2.0

var _ctx: MatchContext
var _flakes: MultiMesh
var _prints: MultiMesh
## A bigger pitch has more flakes, so that the snow falls the same.
var _share: float = 1.0
## Where each player left his last step, and which foot it was.
var _last: Dictionary = {}
var _next: int = 0
var _kept: int = 0


func build(ctx: MatchContext) -> void:
	_ctx = ctx
	# Its own random numbers: those of the match must not change with the look.
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var box: Array = SnowMatch.value("snow_box", [46.0, 12.0, 36.0])
	var grown := ctx.court.growth
	_share = grown.x * grown.y
	var most := 0
	for step: Dictionary in SnowMatch.value("steps", []):
		most = maxi(most, roundi(int(step["flakes"]) * _share))
		_kept = maxi(_kept, int(step["prints"]))
	_flakes = _many(QuadMesh.new(), most, FLAKES)
	for i in range(most):
		var at := Vector3(rng.randf_range(-0.5, 0.5) * float(box[0]) * grown.x, rng.randf() * float(box[1]), rng.randf_range(-0.5, 0.5) * float(box[2]) * grown.y)
		_flakes.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		_flakes.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0.06 + 0.10 * pow(rng.randf(), 2.0)))
	var mat := _material(_flakes)
	mat.set_shader_parameter("alpha", SnowMatch.number("flake_alpha", 0.8))
	mat.set_shader_parameter("tall", float(box[1]))
	mat.set_shader_parameter("speed", SnowMatch.number("flake_speed", 1.5))
	var sole := PlaneMesh.new()
	sole.size = Vector2(0.24, 0.42)
	_prints = _many(sole, _kept, PRINT)
	_prints.visible_instance_count = 0
	_material(_prints).set_shader_parameter("hole", SnowMatch.tint("hole", "#b4bfe2"))


func show_flakes(count: int) -> void:
	_flakes.visible_instance_count = mini(roundi(count * _share), _flakes.instance_count)


func keep_prints(count: int) -> void:
	_kept = mini(count, _prints.instance_count)
	_prints.visible_instance_count = mini(_prints.visible_instance_count, _kept)
	_next = 0 if _next >= _kept else _next


func _process(_delta: float) -> void:
	if _kept <= 0:
		return
	var part := Engine.get_physics_interpolation_fraction()
	for p: Player in _ctx.all_players:
		_walk(p, p.shown_position(part))


func _walk(p: Player, at: Vector3) -> void:
	var before: Array = _last.get(p, [])
	if before.is_empty():
		_last[p] = [at, 1.0]
		return
	var from: Vector3 = before[0]
	var way := Vector3(at.x - from.x, 0.0, at.z - from.z)
	var far := way.length()
	if far < SnowMatch.number("stride", 0.82):
		return
	_last[p] = [at, -before[1]]
	if far > JUMP:
		return
	way /= far
	var side := Vector3(way.z, 0.0, -way.x)
	var spot := Vector3(at.x, PRINT_LIFT, at.z) + side * 0.11 * float(before[1])
	_prints.set_instance_transform(_next, Transform3D(Basis(side, Vector3.UP, way), spot))
	_prints.visible_instance_count = maxi(_prints.visible_instance_count, _next + 1)
	_next = (_next + 1) % _kept


func _material(many: MultiMesh) -> ShaderMaterial:
	for node: MultiMeshInstance3D in get_children():
		if node.multimesh == many:
			return node.material_override as ShaderMaterial
	return null


func _many(mesh: Mesh, count: int, shader: Shader) -> MultiMesh:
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
	return many

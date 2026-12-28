class_name SnowScene
extends Node3D
## What stands around the snow court: snow lying on the walls and goals, wooden houses and a forest of firs.
## A few draw calls: solid parts in a CourtBatch, all the snow in one mesh, all the trees in one MultiMesh.

const FIR := preload("res://assets/shaders/snow_fir.gdshader")

var _court: CourtData
var _batch := CourtBatch.new()
var _ridge := SnowRidge.new()
## [foot, height, light]
var _firs: Array[Array] = []


func build(court: CourtData) -> void:
	_court = court
	_snow_on_court()
	for one: Array in SnowMatch.value("firs", []):
		_firs.append([_behind(one), float(one[2]), 1.0])
	_mountain()
	_batch.commit(self)
	_ridge.commit(self)
	_show_firs()


func _snow_on_court() -> void:
	var hl := _court.half_length
	var hw := _court.half_width
	var t := CourtBuilder.BOARD_THICKNESS
	var top := _court.number("wall_height", 0.9) + CourtBuilder.CAP_HEIGHT * 0.6
	var cap := Vector2(t + 0.16, 0.17)
	for z_sign: float in [-1.0, 1.0]:
		var z := z_sign * (hw + t * 0.5)
		_ridge.lay(Vector3(-hl - t, top, z), Vector3(hl + t, top, z), cap)
	for side: float in [-1.0, 1.0]:
		var x := side * (hl + t * 0.5)
		for z_sign: float in [-1.0, 1.0]:
			var from := z_sign * (_court.half_goal_width + _court.post_radius)
			_ridge.lay(Vector3(x, top, from), Vector3(x, top, z_sign * (hw + t)), cap)
		var gh := _court.goal_height
		_ridge.lay(Vector3(side * hl, gh + _court.post_radius * 0.8, -_court.half_goal_width), Vector3(side * hl, gh + _court.post_radius * 0.8, _court.half_goal_width), Vector2(0.15, 0.08))
		_ridge.lay(Vector3(side * (hl + _court.goal_depth), 0.0, -_court.half_goal_width - 0.3), Vector3(side * (hl + _court.goal_depth), 0.0, _court.half_goal_width + 0.3), Vector2(0.9, 0.28), 0.8)
	# Snow cleared from the pitch, heaped behind the far wall and the ends.
	_ridge.lay(Vector3(-hl - 2.0, 0.0, -hw - 1.1), Vector3(hl + 2.0, 0.0, -hw - 1.1), Vector2(1.7, 0.75), 0.9)


## Where [x, meters behind the far wall, ...] is, whatever the size of the court.
func _behind(one: Array) -> Vector3:
	return Vector3(float(one[0]) * _court.growth.x, 0.0, -_court.half_width - float(one[1]))


func _mountain() -> void:
	var houses: Array = SnowMatch.value("chalets", [])
	for one: Array in houses:
		_chalet(_behind(one), float(one[2]))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(SnowMatch.number("forest_seed", 4))
	var tries := 0
	# As thick on a longer pitch.
	var many := roundi(SnowMatch.number("forest", 90) * _court.growth.x)
	var reach := _court.half_length + 25.0
	while _firs.size() < many and tries < 3000:
		tries += 1
		var at := Vector3(rng.randf_range(-reach, reach), 0.0, rng.randf_range(-_court.half_width - 31.5, 10.0))
		# Not on the pitch, not in front of the camera, not in a house.
		if at.z > -_court.half_width - 3.2 and absf(at.x) < _court.half_length + 4.0 or absf(at.x) < _court.half_length + 9.0 and at.z > -8.0:
			continue
		if houses.any(func(h: Array) -> bool: return absf(at.x - _behind(h).x) < float(h[2]) * 0.5 + 1.8 and at.z < _behind(h).z + 7.0 and at.z > _behind(h).z - 5.0):
			continue
		if _firs.any(func(f: Array) -> bool: return (f[0] as Vector3).distance_to(at) < 2.1):
			continue
		_firs.append([at, rng.randf_range(4.2, 8.5), rng.randf_range(0.72, 1.05)])


## A wooden house whose snowy roof comes down toward the pitch.
func _chalet(at: Vector3, wide: float) -> void:
	var wood := CourtMaterials.solid(Color.WHITE, "chalet.png")
	var deep := 6.0
	var low := 3.0
	_batch.box(Vector3(wide, low, deep), at + Vector3.UP * low * 0.5, wood, true, Vector2(6.0, 3.0))
	var beam := CourtMaterials.solid(Color(0.30, 0.20, 0.16))
	for side: float in [-1.0, 1.0]:
		_batch.box(Vector3(0.16, low, 0.16), at + Vector3(side * (wide * 0.5 + 0.3), low * 0.5, deep * 0.5 + 0.7), beam)
	_batch.box(Vector3(wide + 0.9, 0.18, 0.2), at + Vector3(0.0, low - 0.05, deep * 0.5 + 0.7), beam)
	# The roof: one thick rounded blanket of snow.
	var out := Vector3(wide * 0.5 + 0.6, 0.0, 0.0)
	var top := at + Vector3.UP * (low + 0.02)
	_ridge.lay(top - out, top + out, Vector2(deep + 2.0, 1.9), 0.06)


func _show_firs() -> void:
	if _firs.is_empty():
		return
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	var card := QuadMesh.new()
	card.center_offset = Vector3(0.0, 0.5, 0.0)
	many.mesh = card
	many.instance_count = _firs.size()
	var light := SnowMatch.tint("fir_light", "#93a6dc").srgb_to_linear()
	for i in range(_firs.size()):
		var tall: float = _firs[i][1]
		var turned := -1.0 if i % 2 else 1.0
		many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(tall * 0.62 * turned, tall, 1.0)), _firs[i][0]))
		var own: float = _firs[i][2]
		many.set_instance_color(i, Color(light.r * own, light.g * own, light.b * own, own))
	var mat := ShaderMaterial.new()
	mat.shader = FIR
	mat.set_shader_parameter("fir", load(CourtMaterials.FOLDER + "fir.png"))
	mat.set_shader_parameter("low_light", SnowMatch.tint("fir_low", "#46588f"))
	_add_many(many, mat)


func _add_many(many: MultiMesh, mat: Material) -> void:
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

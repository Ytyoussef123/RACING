class_name SnowRidge
extends RefCounted
## Rounded snow that lies along things (walls, goals, foot of the houses), all in one mesh.

const SHADER := preload("res://assets/shaders/snow_ridge.gdshader")
const SIDES := 6
const PIECE := 0.45

var _tool := SurfaceTool.new()
var _bumps := FastNoiseLite.new()


func _init() -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bumps.seed = 3
	_bumps.frequency = 0.45


## From `a` to `b` (the middle of its foot), `size`: width and height.
func lay(a: Vector3, b: Vector3, size: Vector2, rough: float = 0.45) -> void:
	var count := maxi(1, int(ceil(a.distance_to(b) / PIECE)))
	var way := (b - a).normalized()
	var side := Vector3(-way.z, 0.0, way.x)
	var last: Array = []
	for i in range(count + 1):
		var at := a.lerp(b, float(i) / count)
		var grow := 1.0 + rough * _bumps.get_noise_3d(at.x, at.y * 7.0, at.z) * 2.0
		# Round at both ends.
		var end := clampf(minf(i, count - i) + 0.35, 0.0, 1.0)
		var ring: Array = []
		for k in range(SIDES + 1):
			var angle := PI * k / SIDES
			var out := side * cos(angle)
			ring.append([at + out * size.x * 0.5 * (0.85 + 0.15 * grow) + Vector3.UP * sin(angle) * size.y * grow * end,
				(out / maxf(size.x, 0.01) + Vector3.UP * sin(angle) / maxf(size.y, 0.01) * 0.5).normalized()])
		if i > 0:
			for k in range(SIDES):
				for corner: Array in [last[k], ring[k], ring[k + 1], last[k], ring[k + 1], last[k + 1]]:
					_tool.set_normal(corner[1])
					_tool.add_vertex(corner[0])
		last = ring


func commit(parent: Node3D) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("high", SnowMatch.tint("ridge_high", "#c9d6ff"))
	mat.set_shader_parameter("low", SnowMatch.tint("ridge_low", "#4a5da0"))
	mat.set_shader_parameter("field_map", load(CourtMaterials.FOLDER + "snow_field.png"))
	var node := MeshInstance3D.new()
	node.mesh = _tool.commit()
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

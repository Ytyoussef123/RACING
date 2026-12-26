class_name GroundMarks
extends RefCounted
## Flat marks drawn on the ground (the pass line, the arrow of the player's circle): bands, rings and
## arrow heads added to an ImmediateMesh between surface_begin(PRIMITIVE_TRIANGLES) and surface_end().
## They all share one plain material, so the phone prepares it once, at kick-off, not at the first pass.

static var _material: StandardMaterial3D


static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _material


static func band(mesh: ImmediateMesh, from: Vector3, to: Vector3, width: float, color: Color) -> void:
	var side := _side(to - from) * width * 0.5
	_triangle(mesh, from - side, from + side, to + side, color)
	_triangle(mesh, from - side, to + side, to - side, color)


static func ring(mesh: ImmediateMesh, center: Vector3, radius: float, width: float, color: Color, segments: int = 32) -> void:
	for i in range(segments):
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / segments)
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / segments)
		var near := radius - width * 0.5
		var far := radius + width * 0.5
		_triangle(mesh, center + a * near, center + a * far, center + b * far, color)
		_triangle(mesh, center + a * near, center + b * far, center + b * near, color)


## An arrow head whose tip is at `tip`, pointing along `way`; `notch` (0..1 of its length) is cut out of its back.
static func arrow(mesh: ImmediateMesh, tip: Vector3, way: Vector3, length: float, width: float, notch: float, color: Color) -> void:
	var back := tip - way * length
	var side := _side(way) * width * 0.5
	var middle := back + way * length * notch
	_triangle(mesh, tip, back + side, middle, color)
	_triangle(mesh, tip, middle, back - side, color)


static func _side(way: Vector3) -> Vector3:
	return Vector3(-way.z, 0.0, way.x).normalized()


static func _triangle(mesh: ImmediateMesh, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	for point: Vector3 in [a, b, c]:
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(point)

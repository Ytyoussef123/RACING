class_name RoomInk
extends MeshInstance3D
## Draws the marks of the test room over the picture: lines as thin bands that look at the camera, dots, rings and arrows.
## Everything of a picture goes in one mesh, made again at each picture. Seen through the bodies.

var _mesh: ImmediateMesh = ImmediateMesh.new()
var _eye: Vector3 = Vector3.ZERO
var _any: bool = false


func _ready() -> void:
	mesh = _mesh
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo = true
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.no_depth_test = true
	ink.render_priority = 10
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = ink
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 100.0


func begin(eye: Vector3) -> void:
	_eye = eye
	_mesh.clear_surfaces()
	_any = false


func finish() -> void:
	if _any:
		_mesh.surface_end()


func line(from: Vector3, to: Vector3, color: Color, wide: float = 0.008) -> void:
	var along := to - from
	var aside := along.cross(_eye - (from + to) * 0.5)
	if aside.length() < 0.000001:
		return
	aside = aside.normalized() * wide * 0.5
	_four(from + aside, to + aside, to - aside, from - aside, color)


func dot(at: Vector3, size: float, color: Color) -> void:
	var look := (_eye - at).normalized()
	var right := look.cross(Vector3.UP).normalized()
	_fan(at, right * size, right.cross(look).normalized() * size, color)


## A disc on the ground.
func plate(at: Vector3, size: float, color: Color) -> void:
	_fan(at, Vector3.RIGHT * size, Vector3.BACK * size, color)


func arrow(from: Vector3, way: Vector3, color: Color, wide: float = 0.03) -> void:
	if way.length() < 0.03:
		return
	var to := from + way
	var ahead := way.normalized()
	var aside := ahead.cross(Vector3.UP).normalized() * wide
	var head := minf(wide * 4.0, way.length() * 0.6)
	_four(from + aside * 0.5, to - ahead * head + aside * 0.5, to - ahead * head - aside * 0.5, from - aside * 0.5, color)
	_three(to, to - ahead * head + aside * 1.6, to - ahead * head - aside * 1.6, color)


func _fan(at: Vector3, one: Vector3, two: Vector3, color: Color) -> void:
	const PARTS := 12
	for i in range(PARTS):
		var a := TAU * i / PARTS
		var b := TAU * (i + 1) / PARTS
		_three(at, at + one * cos(a) + two * sin(a), at + one * cos(b) + two * sin(b), color)


func _four(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_three(a, b, c, color)
	_three(a, c, d, color)


func _three(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	if not _any:
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		_any = true
	for at: Vector3 in [a, b, c]:
		_mesh.surface_set_color(color)
		_mesh.surface_add_vertex(at)

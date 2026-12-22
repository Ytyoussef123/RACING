class_name CourtBatch
extends RefCounted
## Collects the boxes of a court and turns them into one mesh per material: a few draw calls for
## the whole court, however many posts and boards it has. Textures repeat in meters.

## Length and width of the court: with it, the second texture (CourtMaterials.worn) covers all of it once.
var court_size: Vector2 = Vector2.ZERO
var _tools: Dictionary = {}
var _shadows: Dictionary = {}


## A box of `size` centered at `pos`. meters: size of one repeat of the texture (width, height).
func box(size: Vector3, pos: Vector3, material: Material, shadow: bool = true, meters: Vector2 = Vector2.ONE) -> void:
	var half := size * 0.5
	for axis in range(3):
		for side: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = side
			# u runs along the ground, v goes down (or along z on the top and bottom).
			var u := Vector3.RIGHT if axis != 0 else Vector3.BACK
			var v := Vector3.DOWN if axis != 1 else Vector3.BACK
			_quad(pos + n * half, u * absf(u.dot(half)), v * absf(v.dot(half)), n, material, shadow, meters)


## A flat ring on the ground.
func ring(radius: float, line_width: float, height: float, material: Material, segments: int = 64) -> void:
	for i in range(segments):
		var a := TAU * float(i) / segments
		var b := TAU * float(i + 1) / segments
		var da := Vector3(cos(a), 0.0, sin(a))
		var db := Vector3(cos(b), 0.0, sin(b))
		var r0 := radius - line_width * 0.5
		var r1 := radius + line_width * 0.5
		var up := Vector3.UP * height
		_corners([da * r0 + up, da * r1 + up, db * r1 + up, db * r0 + up], Vector3.UP, material, false, Vector2.ONE)


## A flat disc on the ground.
func disc(radius: float, height: float, material: Material) -> void:
	ring(radius * 0.5, radius, height, material, 20)


## Creates the meshes under `parent`.
func commit(parent: Node3D) -> void:
	for material: Material in _tools:
		var tool: SurfaceTool = _tools[material]
		tool.generate_tangents()
		var node := MeshInstance3D.new()
		node.mesh = tool.commit()
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _shadows[material] \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
	_tools.clear()


func _quad(center: Vector3, u: Vector3, v: Vector3, n: Vector3, material: Material, shadow: bool, meters: Vector2) -> void:
	_corners([center - u - v, center + u - v, center + u + v, center - u + v], n, material, shadow, meters)


func _corners(points: Array, n: Vector3, material: Material, shadow: bool, meters: Vector2) -> void:
	if not _tools.has(material):
		var fresh := SurfaceTool.new()
		fresh.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[material] = fresh
		_shadows[material] = shadow
	var tool: SurfaceTool = _tools[material]
	# Godot's front faces are clockwise.
	var facing: Vector3 = (points[1] - points[0]).cross(points[2] - points[0])
	var order := [0, 1, 2, 0, 2, 3] if facing.dot(n) < 0.0 else [0, 2, 1, 0, 3, 2]
	for i: int in order:
		var p: Vector3 = points[i]
		tool.set_normal(n)
		var uv := Vector2(p.x, p.z) if absf(n.y) > 0.5 else Vector2(p.z if absf(n.x) > 0.5 else p.x, -p.y)
		tool.set_uv(uv / meters)
		if court_size != Vector2.ZERO:
			tool.set_uv2(Vector2(p.x / court_size.x, p.z / court_size.y) + Vector2.ONE * 0.5)
		tool.add_vertex(p)

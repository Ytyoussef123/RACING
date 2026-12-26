class_name SelectionRing
extends MeshInstance3D
## The circle under the person's player, with an arrow on its edge that shows his direction: where the
## stick points, or where he faces when it is released. It is also the direction of his next kick.
## Circle and arrow turn green while he sprints.
## Look only. Numbers: data/config/ui.json (selection_arrow, colors aim_mark, aim_sprint and aim_edge).

## Drawn once for all players: [normal, sprinting].
static var _arrow_meshes: Array[ImmediateMesh] = []
static var _sprint_material: StandardMaterial3D

var _arrow: MeshInstance3D
var _sprinting: bool = false

## Just shown under this player: the arrow starts in the right direction instead of turning to it.
var _fresh: bool = true


func _ready() -> void:
	if _arrow_meshes.is_empty():
		_arrow_meshes = [_build_arrow("aim_mark"), _build_arrow("aim_sprint")]
		_sprint_material = mesh.surface_get_material(0).duplicate()
		_sprint_material.albedo_color = UiTheme.color("aim_sprint")
	_arrow = MeshInstance3D.new()
	_arrow.mesh = _arrow_meshes[0]
	_arrow.material_override = GroundMarks.material()
	_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_arrow)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_fresh = true


## Green while he sprints, yellow otherwise.
func show_sprint(sprinting: bool) -> void:
	if sprinting == _sprinting:
		return
	_sprinting = sprinting
	material_override = _sprint_material if sprinting else null
	_arrow.mesh = _arrow_meshes[int(sprinting)]


func point(way: Vector3, delta: float) -> void:
	var yaw := atan2(way.x, way.z)
	rotation.y = yaw if _fresh else lerp_angle(rotation.y, yaw, 1.0 - exp(-_n("turn_speed", 18.0) * delta))
	_fresh = false


## Drawn once, pointing along +z, with a dark edge to stay readable on a light ground.
static func _build_arrow(color: String) -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	var length := _n("length", 0.42)
	var width := _n("width", 0.62)
	var edge := _n("edge", 0.07)
	var tip := Vector3.BACK * (_n("start", 0.66) + length)
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	GroundMarks.arrow(mesh, tip + Vector3.BACK * edge * 1.4, Vector3.BACK, length + edge * 2.4, width + edge * 3.0, _n("notch", 0.25), UiTheme.color("aim_edge"))
	GroundMarks.arrow(mesh, tip, Vector3.BACK, length, width, _n("notch", 0.25), UiTheme.color(color))
	mesh.surface_end()
	return mesh


static func _n(key: String, fallback: float) -> float:
	return float((Config.get_value("ui", "selection_arrow", {}) as Dictionary).get(key, fallback))

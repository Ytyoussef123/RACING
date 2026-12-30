class_name LighterCopy
extends Node
## The user's full models (body.json real_men), light from afar: seen from near he is his full model, with every triangle of
## the user's file; from further away he wears a copy of it whose triangles too small to be seen are joined. A copy has the
## same bones, clothes, pictures and movements: every one of its points is a point of the full model.
## Which one is seen is chosen just before each picture is drawn, from how big a meter of him is on the screen (pixels), so a
## larger screen or a nearer camera asks for a finer one by itself.
## The lightest copy also throws his shadow and is the one the wet ground of a night court mirrors (NightMatch).
## Files: tools/players/lighter_copies.mjs. Numbers: body.json lighter_copies (from the finest copy to the lightest; "under":
## worn while a meter of him is smaller than so many pixels), lighter_copy_room.

## Seen by no camera of the game, only by a mirror that asks for it (Camera3D sees the layers 1 to 20 by itself).
const MIRROR_ONLY := 1 << 24
const SEEN := 1

## Tools and tests: -1: chosen from the camera. 0: always the full model, 1, 2...: always this copy.
static var forced: int = -1

## The copy worn now: 0 the full model, 1, 2... the copies, from the finest.
var worn: int = 0

var _full: Array[MeshInstance3D] = []
var _copies: Array[MeshInstance3D] = []
var _under: PackedFloat32Array = []
var _bones: Skeleton3D
## A mirror looks at him too (leave).
var _mirrored: bool = false


## `meshes`: his full model, dressed; `body`: its file; `bones`: his skeleton. Null when it has no copies: nothing changes.
static func wear(meshes: Array[MeshInstance3D], body: String, bones: Skeleton3D) -> LighterCopy:
	var list: Array = (Config.get_value("body", "lighter_copies", {}) as Dictionary).get(body.get_file().get_basename(), [])
	if list.is_empty() or meshes.size() != 1:
		return null
	var chooser := LighterCopy.new()
	for entry: Dictionary in list:
		var scene := ModelLibrary.load_scene(str(entry.get("scene", "")))
		if scene == null:
			chooser.free()
			return null
		var file := scene.instantiate()
		var part := file.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var copy := MeshInstance3D.new()
		copy.name = "copy_%d" % (chooser._copies.size() + 1)
		copy.mesh = part.mesh
		copy.skin = part.skin
		copy.material_override = meshes[0].material_override
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.visible = false
		chooser._copies.append(copy)
		chooser._under.append(float(entry.get("under", 0.0)))
		file.free()
	chooser._full = meshes
	chooser._bones = bones
	for copy in chooser._copies:
		bones.add_child(copy)
		copy.skeleton = NodePath("..")
	# He throws the shadow of his lightest copy whatever he wears: it does not change when he changes.
	chooser._copies[-1].visible = true
	chooser._last(false)
	for mesh in meshes:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bones.add_child(chooser)
	return chooser


func _enter_tree() -> void:
	RenderingServer.frame_pre_draw.connect(_choose)


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_choose)


## A mirror's own layer is not for them: it sees his lightest copy (MIRROR_ONLY), and nothing else of him.
func leave(layer: int) -> void:
	_mirrored = true
	for mesh in _full + _copies:
		mesh.layers &= ~layer
	_last(worn == _copies.size())


## The lightest copy is always there, for his shadow and the mirror; the cameras of the game see it only when he wears it.
## (A mesh on no layer they see throws no shadow, and one that only throws its shadow is in no mirror: a court with a mirror
## has no shadows.)
func _last(seen: bool) -> void:
	var last := _copies[-1]
	last.layers = (SEEN if seen or not _mirrored else 0) | (MIRROR_ONLY if _mirrored else 0)
	last.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if seen or _mirrored else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func _choose() -> void:
	var view := get_viewport()
	var camera := view.get_camera_3d()
	if forced >= 0:
		_show(mini(forced, _copies.size()))
	elif camera != null:
		_show(choice(worn, meter_on_screen(camera, _bones.global_position, float(view.get("size").y) * view.scaling_3d_scale), _under, room()))


## How many pixels high a meter of him is on the screen.
static func meter_on_screen(camera: Camera3D, at: Vector3, high: float) -> float:
	if camera.projection != Camera3D.PROJECTION_PERSPECTIVE:
		return INF
	var far := maxf(camera.global_position.distance_to(at) - 1.0, 0.1)
	return high / (2.0 * far * tan(deg_to_rad(camera.fov) * 0.5))


## Which one to wear: the lightest whose limit he is under. Back to a finer one only when he is `more` over the limit, so that
## he does not go from one to the other and back while he stands at it.
static func choice(now: int, pixels: float, under: PackedFloat32Array, more: float) -> int:
	for i in range(under.size(), 0, -1):
		if pixels < under[i - 1] * (1.0 + more if now >= i else 1.0):
			return i
	return 0


static func room() -> float:
	return float(Config.get_value("body", "lighter_copy_room", 0.08))


func _show(which: int) -> void:
	if which == worn:
		return
	worn = which
	for mesh in _full:
		mesh.visible = which == 0
	for i in range(_copies.size() - 1):
		_copies[i].visible = which == i + 1
	_last(which == _copies.size())

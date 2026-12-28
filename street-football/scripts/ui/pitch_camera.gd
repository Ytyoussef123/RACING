class_name PitchCamera
extends RefCounted
## Where things of the court are on the picture night_pitch.webp, seen from the side: the camera that took
## it (ui.json -> formation_view). Own goal on the left, attacking to the right.

const COURT_ID := "cage_concrete"
## The figures' pictures show this many meters from top to bottom, around this height.
const FIGURE_METERS := 2.08
const FIGURE_MIDDLE := 0.94
## The most advanced place of all the formations, and the nearest the middle of a card may come to the
## right panel.
const FURTHEST := Vector2(0.72, 0.1)
const CARD_CLEAR := 112.0

## The picture on the screen; it can be wider than the screen.
var picture := Rect2()
var _court: CourtData
var _view: Dictionary = {}
var _seen_from := Transform3D.IDENTITY
## The nearest and the farthest line a man can stand on: [y of his feet, how tall, part above the ground].
var _near := Vector3.ZERO
var _far := Vector3.ZERO


func _init() -> void:
	_view = Config.get_value("ui", "formation_view", {})
	# The size in its file, the one of the picture, whatever the pitch size in Settings: a place of a
	# formation is a part of the court, so the page is the same for the three sizes.
	_court = CourtData.load_court(COURT_ID)
	var from := _vector("from", Vector3(-1.0, 17.0, 27.0))
	_seen_from = Transform3D(Basis.IDENTITY, from).looking_at(_vector("to", Vector3(-1.0, 0.0, 1.2)), Vector3.UP).affine_inverse()


## The picture fills the screen; it moves a little to the left when the most advanced man would come too
## near the panel that starts at `panel_left` (INF = no panel).
func fit(screen: Vector2, panel_left: float, texture: Texture2D) -> void:
	picture = UiDraw.cover(texture, Rect2(Vector2.ZERO, screen))
	if panel_left != INF:
		picture.position.x = 0.0
		var man := middle_of(spot(FURTHEST.x, FURTHEST.y))
		picture.position.x = minf((screen.x - picture.size.x) * 0.5, panel_left - CARD_CLEAR - man.x)
	_near = _line(_court.width * 0.5)
	_far = _line(-_court.width * 0.45)


## The point of the court for a place of a formation (x: 0..1, z: -1..1).
func spot(x: float, z: float) -> Vector3:
	return Vector3((x - 0.5) * _court.length * _num("spread_x", 0.92), 0.0,
		z * _court.width * 0.5 * _num("spread_z", 0.95) + _num("shift_z", 1.0))


## A point of the court on the picture: x, y, and z = pixels per meter there.
func on_picture(point: Vector3) -> Vector3:
	var seen := _seen_from * point
	var zoom := picture.size.y * 0.5 / tan(deg_to_rad(_num("fov", 44.2)) * 0.5)
	var per_meter := zoom / maxf(0.1, -seen.z)
	var center := picture.get_center()
	return Vector3(center.x + seen.x * per_meter, center.y - seen.y * per_meter, per_meter)


## The middle of the picture of a man who stands there.
func middle_of(at: Vector3) -> Vector3:
	return on_picture(at + Vector3.UP * FIGURE_MIDDLE * _num("figure_scale", 2.8))


func tall_of(at: Vector3) -> float:
	return FIGURE_METERS * _num("figure_scale", 2.8) * middle_of(at).z


## How tall a man is drawn when his feet are at this height of the screen: smaller when he is far.
func tall_at(y: float) -> float:
	return _between(y).y


## The part of his picture that is above his feet: the camera looks down more on the near ones.
func soles_at(y: float) -> float:
	return _between(y).z


func _between(y: float) -> Vector3:
	return _far.lerp(_near, clampf((y - _far.x) / maxf(1.0, _near.x - _far.x), 0.0, 1.0))


func _line(z: float) -> Vector3:
	var at := Vector3(0.0, 0.0, z)
	var feet := on_picture(at)
	var tall := tall_of(at)
	return Vector3(feet.y, tall, 0.5 + (feet.y - middle_of(at).y) / tall)


func _num(key: String, fallback: float) -> float:
	return float(_view.get(key, fallback))


func _vector(key: String, fallback: Vector3) -> Vector3:
	var values: Array = _view.get(key, [])
	return Vector3(float(values[0]), float(values[1]), float(values[2])) if values.size() == 3 else fallback

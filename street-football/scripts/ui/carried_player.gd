class_name CarriedPlayer
extends Control
## The player in the hand: his whole body, or his card, follows the finger. Above him, his name and what he
## is worth at the place under him.

## His feet stay this far above the finger, so that the thumb never hides him.
const ABOVE := 44.0
const LIFT_SECONDS := 0.15
const PLATE := 56.0

var id := ""
## Where his feet are.
var at := Vector2.ZERO
var _finger := Vector2.ZERO
var _from := Vector2.ZERO
var _up := 0.0
var _camera: PitchCamera
var _figure: Texture2D
var _name := ""
var _card: MiniCard
## What the plate says beside the name, and if it is a place that suits him.
var _worth := ""
var _good := true


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()


## from: his feet when he is picked up. as_card: the five are cards now.
func pick_up(player_id: String, role: String, from: Vector2, as_card: bool, camera: PitchCamera) -> void:
	id = player_id
	_from = from
	_finger = from + Vector2(0.0, ABOVE)
	_up = 0.0
	_camera = camera
	_name = (Roster.player(id) as PlayerProfile).short_name
	_figure = PlayerPictures.figure(id)
	if as_card:
		_card = MiniCard.new(id, role)
		_card.mark = MiniCard.Mark.CHOSEN
		_card.pivot_offset = Vector2(MiniCard.SIZE.x * 0.5, MiniCard.SIZE.y)
		add_child(_card)
	show()
	_follow()


func move_to(finger: Vector2) -> void:
	_finger = finger
	_follow()


## True until he has reached the finger.
func rise(delta: float) -> bool:
	if _up >= 1.0:
		return false
	_up = minf(1.0, _up + delta / LIFT_SECONDS)
	_follow()
	return true


## role: the place under him; "" = among the others (over_bench) or nowhere.
func say_place(role: String, over_bench: bool) -> void:
	var profile: PlayerProfile = Roster.player(id)
	_good = role.is_empty() or profile.positions.has(role)
	_worth = "%s %d" % [UiBuild.position_name(role), Ratings.overall(profile, role)] if not role.is_empty() else (tr("SQUAD_TO_BENCH") if over_bench else "")
	queue_redraw()


func put_down() -> void:
	id = ""
	if _card != null:
		_card.free()
		_card = null
	hide()


func _follow() -> void:
	var k := 1.0 - pow(1.0 - _up, 3.0)
	at = _from.lerp(_finger - Vector2(0.0, ABOVE), k)
	# His head and his name stay on the screen.
	var high := (MiniCard.SIZE.y * 1.08 if _card != null else _camera.tall_at(0.0) * 1.06) + PLATE + 24.0
	at.y = maxf(at.y, minf(high, _from.y))
	if _card != null:
		_card.scale = Vector2.ONE * (1.0 + 0.08 * k)
		_card.position = at - _card.pivot_offset
	queue_redraw()


func _draw() -> void:
	if id.is_empty():
		return
	var k := 1.0 - pow(1.0 - _up, 3.0)
	var top := at.y - MiniCard.SIZE.y * (1.0 + 0.08 * k)
	if _card == null:
		var tall := _camera.tall_at(at.y) * (1.0 + 0.08 * k)
		CrewMen.paint_shadow(self, at + Vector2(0.0, 14.0 * k), tall * 0.9, 0.35)
		CrewMen.paint_man(self, _figure, at - Vector2(0.0, 10.0 * k), tall, _camera.soles_at(at.y))
		top = at.y - 10.0 * k - tall * 0.93
	_paint_plate(top, k)


func _paint_plate(top: float, alpha: float) -> void:
	var name_width := UiTheme.font.get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1, PlatePlaces.LETTERS).x
	var pill := UiTheme.font_strong.get_string_size(_worth, HORIZONTAL_ALIGNMENT_LEFT, -1, PlatePlaces.LETTERS).x + 30.0 if not _worth.is_empty() else 0.0
	var width := name_width + 48.0 + (pill + 10.0 if pill > 0.0 else 0.0)
	var box := Rect2(clampf(at.x - width * 0.5, 12.0, size.x - width - 12.0), maxf(10.0, top - PLATE - 14.0), width, PLATE)
	HudDraw.box(self, box, Color(UiTheme.color("tile_shade"), 0.96 * alpha), PLATE * 0.5, Color(UiTheme.color("selected"), alpha), 4)
	UiDraw.text_left(self, UiTheme.font, _name, Vector2(box.position.x + 24.0, box.get_center().y), PlatePlaces.LETTERS, Color(UiTheme.color("text"), alpha))
	if pill > 0.0:
		var spot := Rect2(box.end.x - pill - 8.0, box.position.y + 8.0, pill, 40.0)
		HudDraw.box(self, spot, Color(UiTheme.color("accent" if _good else "bad"), alpha), 20.0)
		HudDraw.text(self, UiTheme.font_strong, _worth, spot.get_center(), PlatePlaces.LETTERS, Color(UiTheme.color("text" if _good else "go_ink"), alpha))

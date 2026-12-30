class_name TouchControls
extends Control
## On-screen controls: floating joystick on the left, four action buttons on the right
## (eFootball-style diamond; their meaning changes with possession, see HumanInput).
## Handles every finger itself (multi-touch). Each button and the joystick's ring are pictures drawn again only when they
## change (DrawnOnce); the joystick's knob, when the thumb moves it.
## Layout numbers: data/config/controls.json.

const BUTTON_IDS: Array[String] = ["shoot", "pass", "sprint", "through"]
## Labels with the ball (attack) and without it (defense), like eFootball.
const ATTACK_LABELS := {"shoot": "BTN_SHOOT", "pass": "BTN_PASS", "sprint": "BTN_SPRINT", "through": "BTN_THROUGH"}
const DEFENSE_LABELS := {"shoot": "BTN_TACKLE", "pass": "BTN_SWITCH", "sprint": "BTN_PRESS", "through": "BTN_MATCH_UP"}
## With the ball in our own half, SHOOT is a clearance.
const CLEAR_LABELS := {"shoot": "BTN_CLEAR", "pass": "BTN_PASS", "sprint": "BTN_SPRINT", "through": "BTN_THROUGH"}
## Nobody has it in our own half: the ball is there to be sent away.
const LOOSE_LABELS := {"shoot": "BTN_CLEAR", "pass": "BTN_SWITCH", "sprint": "BTN_PRESS", "through": "BTN_MATCH_UP"}
## Our keeper with the ball in his hands: throw, long kick, clear.
const HANDS_LABELS := {"shoot": "BTN_CLEAR", "pass": "BTN_THROW", "sprint": "BTN_SPRINT", "through": "BTN_LONG_KICK"}
## Pictogram of each label (HudIcons).
const ICONS := {
	"BTN_SHOOT": "shoot", "BTN_PASS": "pass", "BTN_SPRINT": "sprint", "BTN_THROUGH": "through",
	"BTN_TACKLE": "tackle", "BTN_SWITCH": "switch", "BTN_PRESS": "press", "BTN_MATCH_UP": "match_up",
	"BTN_CLEAR": "clear", "BTN_THROW": "throw", "BTN_LONG_KICK": "long_kick",
}
## Filled with the accent color: the button that shoots or tackles.
const MAIN_BUTTON := "shoot"

var _joystick := FloatingStick.new()
var _buttons: Dictionary = {}
var _hit_scale: float = 1.45
## A finger has come down anywhere on the screen.
var _tapped: bool = false
## Button id -> its picture.
var _pictures: Dictionary = {}
var _stick_picture := DrawnOnce.new(_joystick.render_base, Rect2())
var _knob := Control.new()
## What each of them looked like when it was last drawn.
var _drawn: Dictionary = {}


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	for id in BUTTON_IDS:
		var button := ActionButton.new()
		_buttons[id] = button
	_show_labels(ATTACK_LABELS)
	add_child(_stick_picture)
	_knob.mouse_filter = MOUSE_FILTER_IGNORE
	_knob.draw.connect(func() -> void: _joystick.render_knob(_knob))
	add_child(_knob)
	for id in BUTTON_IDS:
		_pictures[id] = DrawnOnce.new(_paint_button.bind(id), Rect2())
		add_child(_pictures[id])
	resized.connect(_layout)
	_layout()


func get_move_vector() -> Vector2:
	return _joystick.value()


## Direction of a quick flick on the joystick (screen axes), once; ZERO when there was none.
func consume_stick_flick() -> Vector2:
	return _joystick.consume_flick()


## True once after a double tap on the joystick.
func consume_stick_double_tap() -> bool:
	return _joystick.consume_double_tap()


## Direction of a double pull on the joystick (screen axes), once; ZERO when there was none. `lifted`: the thumb lifted
## between the two pulls counts too.
func consume_stick_double_pull(lifted: bool = false) -> Vector2:
	return _joystick.consume_double_pull(lifted)


## Colors the joystick ring while the knock-on mode is on.
func set_knock_on_active(on: bool) -> void:
	_joystick.knock_on_active = on


func is_held(id: String) -> bool:
	var button: ActionButton = _buttons.get(id)
	return button != null and button.is_held()


func consume_press(id: String) -> bool:
	var button: ActionButton = _buttons.get(id)
	return button != null and button.consume_press()


## True once after a finger has touched the screen, wherever it is.
func consume_tap() -> bool:
	var was := _tapped
	_tapped = false
	return was


## Direction the finger slid on button `id` (held, or at its release; screen axes, length 1), or
## ZERO when it moved less than button_slide_fraction of the button's radius.
func slide_direction(id: String) -> Vector2:
	var button: ActionButton = _buttons.get(id)
	if button == null:
		return Vector2.ZERO
	var slide := button.slide()
	if slide.length() < button.radius * _num("button_slide_fraction", 0.5):
		return Vector2.ZERO
	return slide.normalized()


## Shows the defense labels (TACKLE, SWITCH, PRESS, MATCH-UP) or the attack labels.
## Button labels: defense, attack, both in our own half with no opponent on the ball (SHOOT = CLEAR), or our keeper
## with the ball in his hands (THROW, LONG KICK, CLEAR).
func set_defense_layout(defense: bool, clearing: bool = false, hands: bool = false) -> void:
	var labels: Dictionary = LOOSE_LABELS if clearing else DEFENSE_LABELS
	if not defense:
		labels = HANDS_LABELS if hands else (CLEAR_LABELS if clearing else ATTACK_LABELS)
	_show_labels(labels)


func _show_labels(labels: Dictionary) -> void:
	for id in BUTTON_IDS:
		var button: ActionButton = _buttons[id]
		button.label_key = str(labels[id])
		button.icon = str(ICONS[button.label_key])


func release_all() -> void:
	_joystick.cancel()
	for id in BUTTON_IDS:
		(_buttons[id] as ActionButton).release()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		release_all()


func _process(_delta: float) -> void:
	var ring := [_joystick.place(), _joystick.radius, _joystick.ring_color()]
	if _drawn.get("ring") != ring:
		_drawn["ring"] = ring
		_stick_picture.again(_around(_joystick.place(), _joystick.radius))
	var knob := [_joystick.knob(), _joystick.radius, _joystick.finger >= 0]
	if _drawn.get("knob") != knob:
		_drawn["knob"] = knob
		_knob.queue_redraw()
	for id in BUTTON_IDS:
		var button: ActionButton = _buttons[id]
		var state := [button.label_key, button.is_held(), button.center, button.radius]
		if _drawn.get(id) != state:
			_drawn[id] = state
			(_pictures[id] as DrawnOnce).again(_around(button.center, button.radius))


## The place a round control takes with its shadow and its ring.
static func _around(center: Vector2, radius: float) -> Rect2:
	return Rect2(center, Vector2.ZERO).grow(radius * 1.12 + 6.0)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_finger_down(touch.index, touch.position)
		else:
			_finger_up(touch.index)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _joystick.finger:
			_joystick.drag(drag.position, _now())
		for id in BUTTON_IDS:
			var button: ActionButton = _buttons[id]
			if button.finger == drag.index:
				button.drag(drag.position)


func _finger_down(index: int, pos: Vector2) -> void:
	_tapped = true
	if _joystick.finger < 0 and _joystick.zone.has_point(pos):
		_joystick.begin(index, pos, _now())
		return
	var button := _button_at(pos)
	if button != null:
		button.press(index, pos)


## The free button under the finger; between two of them, the nearest.
func _button_at(pos: Vector2) -> ActionButton:
	var nearest: ActionButton = null
	for id in BUTTON_IDS:
		var button: ActionButton = _buttons[id]
		if button.is_held() or not button.contains(pos, _hit_scale):
			continue
		if nearest == null or button.distance(pos) < nearest.distance(pos):
			nearest = button
	return nearest


func _finger_up(index: int) -> void:
	if index == _joystick.finger:
		_joystick.end(_now())
	for id in BUTTON_IDS:
		var button: ActionButton = _buttons[id]
		if button.finger == index:
			button.release()


func _layout() -> void:
	var s := size
	# The player's button-size setting scales the stick and the buttons.
	var short_side := minf(s.x, s.y) * Settings.controls_scale()
	var zone_top := _num("joystick_zone_top", 0.18)
	_joystick.zone = Rect2(0.0, s.y * zone_top, s.x * _num("joystick_zone_width", 0.45), s.y * (1.0 - zone_top))
	_joystick.radius = short_side * _num("joystick_radius", 0.13)
	_joystick.dead_zone = _num("joystick_dead_zone", 0.12)
	_joystick.rest_position = _screen_point("joystick_rest_position", Vector2(0.15, 0.72), s)
	_joystick.double_tap_seconds = _num("double_tap_seconds", 0.3)
	_joystick.tap_max_seconds = _num("tap_max_seconds", 0.25)
	_joystick.double_tap_distance = short_side * _num("double_tap_distance", 0.15)
	_joystick.flick_max_seconds = _num("flick_max_seconds", 0.22)
	_joystick.flick_min_fraction = _num("flick_min_fraction", 0.55)
	_joystick.walk_threshold = _num("walk_threshold", 0.6)
	_joystick.pull_out = _num("double_pull_out_fraction", 0.9)
	_joystick.pull_in = _num("double_pull_in_fraction", 0.6)
	_joystick.double_pull_seconds = _num("double_pull_seconds", 0.5)
	_joystick.lifted_pull_seconds = _num("lifted_pull_seconds", 0.3)
	_joystick.double_pull_max_degrees = _num("double_pull_max_degrees", 45.0)
	_joystick.run_color = Color.html(str(Config.get_value("controls", "stick_run_color", "#ffd23a")))
	_joystick.knock_on_color = Color.html(str(Config.get_value("controls", "stick_knock_on_color", "#ff7a1a")))
	_hit_scale = _num("button_hit_scale", 1.45)
	for id in BUTTON_IDS:
		var button: ActionButton = _buttons[id]
		# From the bottom-right corner, scaled with the buttons: the group keeps its shape on every
		# phone and with every button size.
		button.center = s - _pair(id + "_corner", Vector2(0.18, 0.19)) * short_side
		button.radius = short_side * _num(id + "_radius", 0.09)


func _paint_button(canvas: CanvasItem, id: String) -> void:
	var button: ActionButton = _buttons[id]
	button.render(canvas, tr(button.label_key), id == MAIN_BUTTON)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _num(key: String, fallback: float) -> float:
	return float(Config.get_value("controls", key, fallback))


func _screen_point(key: String, fallback: Vector2, screen: Vector2) -> Vector2:
	return _pair(key, fallback) * screen


func _pair(key: String, fallback: Vector2) -> Vector2:
	var value: Variant = Config.get_value("controls", key, [fallback.x, fallback.y])
	if value is Array and (value as Array).size() >= 2:
		return Vector2(float(value[0]), float(value[1]))
	return fallback

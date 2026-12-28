class_name TouchControls
extends Control
## On-screen controls: floating joystick on the left, four action buttons on the right
## (eFootball-style diamond; their meaning changes with possession, see HumanInput).
## Handles every finger itself (multi-touch). The buttons are drawn on their own layer, again only when
## one of them changes; the joystick is drawn every frame.
## Layout numbers: data/config/controls.json.

const BUTTON_IDS: Array[String] = ["shoot", "pass", "sprint", "through"]
## Labels with the ball (attack) and without it (defense), like eFootball.
const ATTACK_LABELS := {"shoot": "BTN_SHOOT", "pass": "BTN_PASS", "sprint": "BTN_SPRINT", "through": "BTN_THROUGH"}
const DEFENSE_LABELS := {"shoot": "BTN_TACKLE", "pass": "BTN_SWITCH", "sprint": "BTN_PRESS", "through": "BTN_MATCH_UP"}
## With the ball in our own half, SHOOT is a clearance.
const CLEAR_LABELS := {"shoot": "BTN_CLEAR", "pass": "BTN_PASS", "sprint": "BTN_SPRINT", "through": "BTN_THROUGH"}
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
var _button_layer := Control.new()
## What the buttons looked like when they were last drawn.
var _drawn_state: Array = []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	for id in BUTTON_IDS:
		var button := ActionButton.new()
		_buttons[id] = button
	_show_labels(ATTACK_LABELS)
	_button_layer.mouse_filter = MOUSE_FILTER_IGNORE
	_button_layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_button_layer.draw.connect(_draw_buttons)
	add_child(_button_layer)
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


## Direction of a double pull on the joystick (screen axes), once; ZERO when there was none.
func consume_stick_double_pull() -> Vector2:
	return _joystick.consume_double_pull()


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
## Button labels: defense, attack, attack in our own half (SHOOT = CLEAR), or our keeper with
## the ball in his hands (THROW, LONG KICK, CLEAR).
func set_defense_layout(defense: bool, clearing: bool = false, hands: bool = false) -> void:
	var labels: Dictionary = DEFENSE_LABELS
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
	queue_redraw()
	var state: Array = []
	for id in BUTTON_IDS:
		var button: ActionButton = _buttons[id]
		state.append_array([button.label_key, button.is_held(), button.center, button.radius])
	if state != _drawn_state:
		_drawn_state = state
		_button_layer.queue_redraw()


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


func _draw() -> void:
	_joystick.render(self)


func _draw_buttons() -> void:
	for id in BUTTON_IDS:
		var button: ActionButton = _buttons[id]
		button.render(_button_layer, tr(button.label_key), id == MAIN_BUTTON)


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

class_name SkipTap
extends Label
## A tap anywhere skips what is shown (the goal celebration), and a few words at the bottom of the screen say so. A tap: the
## finger comes and goes within skip_seconds and hardly moves; a finger that was still playing when it began does not count.
## Numbers: data/config/ui.json, match_hud, skip_*.

signal tapped

var _on: bool = false
## Seconds until a tap counts.
var _wait: float = 0.0
var _keep_off: Array[Control] = []
## Finger -> [where, when] it came down.
var _fingers: Dictionary = {}


func _ready() -> void:
	text = "MSG_TAP_TO_SKIP"
	mouse_filter = MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	offset_top = -HudDraw.num("skip_bottom", 74.0)
	add_theme_font_size_override("font_size", int(HudDraw.num("skip_font_size", 26.0)))
	add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.7))
	add_theme_constant_override("outline_size", 8)
	hide()


## `keep_off`: buttons that keep their own taps.
func begin(after: float, keep_off: Array[Control]) -> void:
	_on = true
	_wait = after
	_keep_off = keep_off
	_fingers.clear()
	modulate.a = 0.0
	show()


func end() -> void:
	_on = false
	hide()


func _process(delta: float) -> void:
	if not _on:
		return
	_wait -= delta
	if _wait <= 0.0:
		modulate.a = move_toward(modulate.a, HudDraw.num("skip_alpha", 0.75), delta / HudDraw.num("skip_fade_seconds", 0.4))


func _input(event: InputEvent) -> void:
	if not _on or not event is InputEventScreenTouch:
		return
	var touch := event as InputEventScreenTouch
	if touch.pressed:
		if _wait <= 0.0 and not _keep_off.any(func(c: Control) -> bool: return c.is_visible_in_tree() and c.get_global_rect().has_point(touch.position)):
			_fingers[touch.index] = [touch.position, Time.get_ticks_msec()]
	elif _fingers.has(touch.index):
		var came: Array = _fingers[touch.index]
		_fingers.erase(touch.index)
		if touch.position.distance_to(came[0]) <= HudDraw.num("skip_move", 40.0) and Time.get_ticks_msec() - int(came[1]) <= int(HudDraw.num("skip_seconds", 0.5) * 1000.0):
			end()
			tapped.emit()

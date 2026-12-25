class_name FormationChip
extends Button
## A formation to choose: its five places as dots and its name.

const DOTS_HEIGHT := 72.0

## Smaller on a narrow screen, so that all of them fit.
var _dots_width := 124.0
var _edge := 32.0

var _slots: Array = []


func _init(formation_id: String, group: ButtonGroup, narrow: bool = false) -> void:
	if narrow:
		_dots_width = 88.0
		_edge = 20.0
	name = "Formation_" + formation_id
	text = formation_id
	auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	theme_type_variation = "ChipButton"
	focus_mode = FOCUS_NONE
	toggle_mode = true
	button_group = group
	alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var letters := UiTheme.FONT_STRONG.get_string_size(formation_id, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.font_size("button")).x
	custom_minimum_size = Vector2(_edge * 2.0 + _dots_width + 24.0 + letters, 120.0)
	_slots = FormationData.load_formation(formation_id).slots
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var box: StyleBox = get_theme_stylebox(state, "ChipButton").duplicate()
		box.content_margin_left = _edge
		box.content_margin_right = _edge
		add_theme_stylebox_override(state, box)
	pressed.connect(func() -> void: Sfx.play("ui_click"))


func _draw() -> void:
	var middle := size.y * 0.5
	for place: Dictionary in _slots:
		var at := Vector2(_edge + 7.0 + float(place.get("x", 0.5)) * (_dots_width - 14.0), middle + float(place.get("z", 0.0)) * DOTS_HEIGHT * 0.5)
		HudDraw.disc(self, at, 7.0, UiTheme.color("text"))

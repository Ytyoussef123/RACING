class_name FormationChip
extends Button
## A formation to choose: its five places as dots and its name. The chips share the width of the page.

const HEIGHT := 112.0
const DOTS := Vector2(66.0, 56.0)
const EDGE := 30.0
const LETTERS := 46

var _id := ""
var _slots: Array = []


func _init(formation_id: String, group: ButtonGroup) -> void:
	name = "Formation_" + formation_id
	_id = formation_id
	theme_type_variation = "ChipButton"
	focus_mode = FOCUS_NONE
	toggle_mode = true
	button_group = group
	custom_minimum_size.y = HEIGHT
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_SHRINK_CENTER
	_slots = FormationData.load_formation(formation_id).slots
	pressed.connect(func() -> void: Sfx.play("ui_click"))


func _draw() -> void:
	var middle := size.y * 0.5
	var ink := UiTheme.color("text")
	for place: Dictionary in _slots:
		HudDraw.disc(self, Vector2(EDGE + float(place.get("x", 0.5)) * DOTS.x, middle + float(place.get("z", 0.0)) * DOTS.y * 0.5), 6.0, ink)
	var room := size.x - EDGE * 2.0 - DOTS.x
	var width := minf(room, UiTheme.font_strong.get_string_size(_id, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS).x)
	UiDraw.text_left(self, UiTheme.font_strong, _id, Vector2(size.x - 26.0 - width, middle), LETTERS, ink, room)

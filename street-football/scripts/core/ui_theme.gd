extends Node
## Autoload "UiTheme": builds the "blue night court" theme from data/config/ui.json and applies it
## to every screen. Type variations: "AccentButton" (white, the main action), "ChipButton" (toggle
## chip, blue when selected), "SegmentButton" (choice inside a glass pill), "RoundButton" (icon in
## a circle), "BareButton" (nothing drawn: the button draws itself), "CardPanel" and "PillPanel".
## The theme is merged into Godot's default theme so it also reaches controls that are not under
## another control (the match HUD and pause menu live in CanvasLayers, which stop theme
## inheritance).

# Loaded, not preloaded: the first import of a fresh copy reads this autoload before the fonts are ready.
var font: Font = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
var font_strong: Font = load("res://assets/fonts/BarlowCondensed-ExtraBold.ttf")
const BORDER := 3

var theme: Theme


func _ready() -> void:
	theme = _build()
	var base := ThemeDB.get_default_theme()
	if base != null:
		base.merge_with(theme)
		base.default_font = font
		base.default_font_size = font_size("body")
	get_tree().root.theme = theme


func color(key: String) -> Color:
	var colors: Dictionary = Config.get_value("ui", "colors", {})
	return Color.html(str(colors.get(key, "#ff00ff")))


func font_size(key: String) -> int:
	var sizes: Dictionary = Config.get_value("ui", "font_sizes", {})
	return int(sizes.get(key, 32))


func _build() -> Theme:
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = font_size("body")
	# More than half of any button: the ends are always round.
	var pill := 200
	var clear := Color.TRANSPARENT
	var glass := color("button")
	var line := color("panel_border")
	# Buttons: dark glass pills.
	_buttons(t, "Button", [_box(glass, line, pill), _box(color("button_hover"), line, pill), _box(color("accent"), color("selected"), pill),
		_box(Color(glass, 0.5), line, pill)], color("text"), color("text"))
	t.set_font("font", "Button", font_strong)
	t.set_font_size("font_size", "Button", font_size("button"))
	t.set_constant("h_separation", "Button", 16)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	# The main action of a screen: white.
	t.set_type_variation("AccentButton", "Button")
	var go := color("go")
	_buttons(t, "AccentButton", [_box(go, clear, pill), _box(go, clear, pill), _box(color("go_held"), clear, pill), _box(Color(go, 0.35), clear, pill)],
		color("go_ink"), color("go_ink"))
	# A choice among several (formation...). Pressed = selected.
	t.set_type_variation("ChipButton", "Button")
	var chosen := _box(color("accent"), color("selected"), pill)
	_buttons(t, "ChipButton", [_box(glass, line, pill), _box(color("button_hover"), line, pill), chosen, _box(Color(glass, 0.5), line, pill)],
		color("text"), color("text"))
	t.set_stylebox("hover_pressed", "ChipButton", chosen)
	# A choice inside a glass pill (UiBuild.segments).
	t.set_type_variation("SegmentButton", "Button")
	var picked := _box(color("accent"), clear, pill)
	_buttons(t, "SegmentButton", [_box(clear, clear, pill), _box(clear, clear, pill), picked, _box(clear, clear, pill)], color("text_dim"), color("text"))
	t.set_stylebox("hover_pressed", "SegmentButton", picked)
	t.set_font("font", "SegmentButton", font)
	t.set_font_size("font_size", "SegmentButton", font_size("body"))
	t.set_type_variation("RoundButton", "Button")
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var round_box: StyleBoxFlat = t.get_stylebox(state, "Button").duplicate()
		round_box.set_content_margin_all(24)
		t.set_stylebox(state, "RoundButton", round_box)
	t.set_type_variation("BareButton", "Button")
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		t.set_stylebox(state, "BareButton", StyleBoxEmpty.new())
	# Cards and labels.
	t.set_type_variation("CardPanel", "PanelContainer")
	var card := _box(color("panel"), line, int(Config.get_value("ui", "corner_radius", 40)))
	card.content_margin_left = 40.0
	card.content_margin_right = 40.0
	card.content_margin_top = 28.0
	card.content_margin_bottom = 28.0
	t.set_stylebox("panel", "CardPanel", card)
	t.set_type_variation("PillPanel", "PanelContainer")
	var pill_box := _box(color("panel"), line, pill)
	pill_box.set_content_margin_all(8)
	t.set_stylebox("panel", "PillPanel", pill_box)
	t.set_color("font_color", "Label", color("text"))
	t.set_color("font_outline_color", "Label", Color.BLACK)
	return t


## boxes: normal, hover, pressed, disabled.
func _buttons(t: Theme, type: String, boxes: Array[StyleBoxFlat], ink: Color, held_ink: Color) -> void:
	var states: Array[String] = ["normal", "hover", "pressed", "disabled"]
	for i in range(states.size()):
		t.set_stylebox(states[i], type, boxes[i])
	for key: String in ["font_color", "font_hover_color", "font_focus_color"]:
		t.set_color(key, type, ink)
	for key: String in ["font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(key, type, held_ink)
	t.set_color("font_disabled_color", type, Color(ink, 0.55))


func _box(fill: Color, border: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(radius)
	box.corner_detail = 12
	box.border_color = border
	box.set_border_width_all(BORDER if border.a > 0.0 else 0)
	box.content_margin_left = 44.0
	box.content_margin_right = 44.0
	box.content_margin_top = 12.0
	box.content_margin_bottom = 12.0
	return box

class_name PictureTile
extends Button
## A big button with a picture: a menu door on the home page or a court. The name and a line of
## text at the bottom left; an optional price in the corner; a white frame when it is selected.

const RADIUS := 40.0
const PAD := 44.0

## Fill behind the picture.
var fill := Color.TRANSPARENT
var ink := Color.WHITE
var title_size := 72
## Covers the whole tile (a court) or stands on the right (a ball, a player).
var cover_picture: Texture2D
var side_picture: Texture2D
## Height of the side picture as a part of the tile, and where its middle is (parts of the tile).
var side_height := 1.0
var side_center := Vector2(0.8, 0.5)
## How far from its middle (in parts of its width) the side picture hides a text.
var side_text_edge := 0.5
var sub_text := ""
var price := 0

var _held := false


func _init(title: String, line: String = "") -> void:
	text = title
	sub_text = line
	theme_type_variation = "BareButton"
	focus_mode = FOCUS_NONE
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
		add_theme_color_override(key, Color.TRANSPARENT)
	clip_text = true
	button_down.connect(_hold.bind(true))
	button_up.connect(_hold.bind(false))
	pressed.connect(func() -> void: Sfx.play("ui_click"))
	resized.connect(queue_redraw)
	toggled.connect(func(_on: bool) -> void: queue_redraw())


func _hold(on: bool) -> void:
	_held = on
	self_modulate = Color(0.82, 0.86, 1.0) if on else Color.WHITE


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	if fill.a > 0.0:
		HudDraw.box(self, box, fill, RADIUS)
	if cover_picture != null:
		UiDraw.picture(self, cover_picture, UiDraw.cover(cover_picture, box, Vector2(0.5, 0.6)), box, RADIUS, Color(0.6, 0.6, 0.7) if disabled else Color.WHITE)
		var shade := UiTheme.color("tile_shade")
		UiDraw.fade(self, box, RADIUS, [[0.0, Color(shade, 0.0)], [0.4, Color(shade, 0.0)], [0.92, Color(shade, 0.95)], [1.0, Color(shade, 0.95)]])
	var room := size.x - PAD * 1.5
	if side_picture != null:
		var drawn := side_picture.get_size() * (size.y * side_height / side_picture.get_height())
		room = size.x * side_center.x - drawn.x * side_text_edge - PAD
		UiDraw.picture(self, side_picture, Rect2(size * side_center - drawn * 0.5, drawn), box, RADIUS)
	var line_size := UiTheme.font_size("small")
	var line_y := size.y - PAD - line_size * 0.35
	UiDraw.text_left(self, UiTheme.font, sub_text, Vector2(PAD, line_y), line_size, ink, size.x - PAD * 1.5)
	UiDraw.text_left(self, UiTheme.font_strong, tr(text).to_upper(), Vector2(PAD, line_y - line_size * 0.55 - title_size * 0.62), title_size, ink, room)
	if price > 0:
		_draw_price()
	if button_pressed and toggle_mode:
		UiDraw.outline(self, box.grow(4.0), RADIUS + 4.0, UiTheme.color("selected"), 8.0)
	elif fill.a <= 0.0 or fill.get_luminance() < 0.5:
		UiDraw.outline(self, box, RADIUS, UiTheme.color("panel_border"), 3.0)


func _draw_price() -> void:
	var value := str(price)
	var text_size := UiTheme.font_size("body")
	var width := UiTheme.font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x + 110.0
	var pill := Rect2(size.x - width - 24.0, 24.0, width, 80.0)
	HudDraw.box(self, pill, UiTheme.color("panel"), 40.0, UiTheme.color("panel_border"), 3)
	draw_texture_rect(UiBuild.icon("coin"), Rect2(pill.position + Vector2(20.0, 16.0), Vector2(48.0, 48.0)), false)
	UiDraw.text_left(self, UiTheme.font, value, pill.position + Vector2(82.0, 40.0), text_size, UiTheme.color("text"))

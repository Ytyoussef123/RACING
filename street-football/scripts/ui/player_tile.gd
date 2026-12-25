class_name PlayerTile
extends Button
## A player as a tile: his picture, rating, position and name. A white frame when it is selected.

const RADIUS := 32.0
const NAME_BAND := 96.0

var _id := ""
var _picture: Texture2D
var _rating := ""
var _position := ""
var _name := ""


func _init(profile: PlayerProfile, tile_size: Vector2) -> void:
	name = "Player_" + profile.id
	_id = profile.id
	custom_minimum_size = tile_size
	theme_type_variation = "BareButton"
	focus_mode = FOCUS_NONE
	# Lets a finger that starts on a tile scroll the row.
	mouse_filter = MOUSE_FILTER_PASS
	_picture = PlayerPictures.bust(profile.id)
	_rating = str(Ratings.best_overall(profile))
	_position = UiBuild.position_name(str(profile.positions[0]))
	_name = profile.short_name
	button_down.connect(func() -> void: self_modulate = Color(0.82, 0.86, 1.0))
	button_up.connect(func() -> void: self_modulate = Color.WHITE)
	pressed.connect(func() -> void: Sfx.play("ui_click"))
	resized.connect(queue_redraw)
	toggled.connect(func(_on: bool) -> void: queue_redraw())


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	var shade := UiTheme.color("tile_shade")
	UiDraw.fade(self, box, RADIUS, [[0.0, UiTheme.color("tile_top")], [1.0, UiTheme.color("tile_bottom")]])
	if _picture != null:
		# The men with a large picture of their own are drawn wider in theirs.
		var side := (size.y - NAME_BAND * 0.8) * (0.96 if PlayerPictures.has_hero(_id) else 1.16)
		UiDraw.picture(self, _picture, Rect2(size.x * 0.56 - side * 0.5, size.y - NAME_BAND * 0.8 - side, side, side), box, RADIUS)
	UiDraw.fade(self, box, RADIUS, [[0.0, Color(shade, 0.0)], [0.55, Color(shade, 0.0)], [0.84, shade], [1.0, shade]])
	UiDraw.text_left(self, UiTheme.font_strong, _rating, Vector2(24.0, 50.0), 80, UiTheme.color("text"))
	UiDraw.text_left(self, UiTheme.font_strong, _position, Vector2(24.0, 104.0), 38, UiTheme.color("text"))
	HudDraw.text(self, UiTheme.font, _name, Vector2(size.x * 0.5, size.y - 46.0), 42, UiTheme.color("text"), size.x - 32.0)
	if button_pressed and toggle_mode:
		UiDraw.outline(self, box, RADIUS, UiTheme.color("selected"), 8.0)

class_name ReplacementTile
extends PlayerTile
## A player's tile on the replacements screen: also how fresh he is (bar) and IN or OUT when he is
## part of a change. On the court, his position and rating are those of the place he plays.

const BAR_HEIGHT := 10.0
const TAG_SIZE := 40

var _energy: float = 1.0
## "" or the key of the tag, and its color.
var _tag: String = ""
var _tag_color: String = "good"


func _init(profile: PlayerProfile, tile_size: Vector2, energy: float, role: String = "") -> void:
	super(profile, tile_size)
	toggle_mode = true
	_energy = clampf(energy, 0.0, 1.0)
	if not role.is_empty():
		_position = UiBuild.position_name(role)
		_rating = str(Ratings.overall(profile, role))


func set_tag(key: String, color_key: String) -> void:
	_tag = key
	_tag_color = color_key
	queue_redraw()


func _draw() -> void:
	super()
	var track := Rect2(32.0, size.y - 22.0, size.x - 64.0, BAR_HEIGHT)
	draw_rect(track, UiTheme.color("bar_track"))
	var color := "good" if _energy > 0.5 else ("accent_2" if _energy > 0.25 else "bad")
	draw_rect(Rect2(track.position, Vector2(track.size.x * _energy, BAR_HEIGHT)), UiTheme.color(color))
	if not _tag.is_empty():
		# On a plate: the text alone is lost on a white shirt.
		var words := tr(_tag)
		var width := UiTheme.font_strong.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SIZE).x
		draw_rect(Rect2(16.0, 134.0, width + 20.0, TAG_SIZE + 6.0), UiTheme.color(_tag_color))
		UiDraw.text_left(self, UiTheme.font_strong, words, Vector2(26.0, 157.0), TAG_SIZE, UiTheme.color("go_ink"))

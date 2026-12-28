class_name PitchBackdrop
extends Control
## The court at night behind the My Team page, darker at the top, at the bottom and behind the panel on the
## right, so that the texts read well.

const PITCH: Texture2D = preload("res://assets/art/ui/night_pitch.webp")

var _picture := Rect2()
var _panel_left := INF


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


## picture: where the court goes. panel_left: where the right panel starts (INF = none).
func show_court(picture: Rect2, panel_left: float) -> void:
	_picture = picture
	_panel_left = panel_left
	queue_redraw()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	draw_texture_rect(PITCH, _picture, false)
	var dark := UiTheme.color("background")
	if _picture.end.x < size.x + 1.0:
		# The picture ends here: no edge is seen.
		_fade_right(_picture.end.x - 420.0, [[0.0, 0.0], [1.0, 1.0]], _picture.end.x)
	UiDraw.fade(self, box, 0.0, [[0.0, Color(dark, 0.85)], [0.26, Color(dark, 0.0)], [0.68, Color(dark, 0.0)], [0.97, Color(dark, 0.95)], [1.0, Color(dark, 0.95)]])
	if _panel_left != INF:
		_fade_right(_panel_left - 110.0, [[0.0, 0.0], [0.28, 0.62], [1.0, 0.92]], size.x)


## Darker and darker from x to `end`. stops: [part of the way, how dark].
func _fade_right(x: float, stops: Array, end: float) -> void:
	var dark := UiTheme.color("background")
	for i in range(stops.size() - 1):
		var a := lerpf(x, end, float(stops[i][0]))
		var b := lerpf(x, end, float(stops[i + 1][0]))
		var from := Color(dark, float(stops[i][1]))
		var to := Color(dark, float(stops[i + 1][1]))
		draw_polygon(PackedVector2Array([Vector2(a, 0.0), Vector2(b, 0.0), Vector2(b, size.y), Vector2(a, size.y)]), PackedColorArray([from, to, to, from]))

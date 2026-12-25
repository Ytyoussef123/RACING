class_name StatBar
extends Control
## One value as a thin rounded bar. For a comparison between two crews, `split` fills the rest in
## the other crew's color.

var value: float = 0.0:
	set(v):
		value = v
		queue_redraw()
var top_value := 99.0
var split := false


func _init(height: float = 10.0) -> void:
	custom_minimum_size = Vector2(60.0, height)
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var part := clampf(value / maxf(top_value, 0.001), 0.0, 1.0)
	var radius := size.y * 0.5
	var full := Rect2(Vector2.ZERO, size)
	if not split:
		HudDraw.box(self, full, UiTheme.color("bar_track"), radius)
		HudDraw.box(self, Rect2(Vector2.ZERO, Vector2(maxf(size.y, size.x * part), size.y)), UiTheme.color("bar"), radius)
		return
	const GAP := 6.0
	var middle := size.x * part
	if middle > GAP:
		HudDraw.box(self, Rect2(0.0, 0.0, middle - GAP * 0.5, size.y), UiTheme.color("bar"), radius)
	if size.x - middle > GAP:
		HudDraw.box(self, Rect2(middle + GAP * 0.5, 0.0, size.x - middle - GAP * 0.5, size.y), UiTheme.color("bar_rival"), radius)

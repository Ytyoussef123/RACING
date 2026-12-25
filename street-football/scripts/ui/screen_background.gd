class_name ScreenBackground
extends Control
## Background of the menus: the court at night, darkened so the texts read well.

const COURT: Texture2D = preload("res://assets/art/ui/night_court.webp")

## How dark the picture is: at the top and at the bottom (0 = as it is, 1 = plain dark).
var shade_top := 0.62
var shade_bottom := 0.62


func _init(top: float = 0.62, bottom: float = 0.62) -> void:
	shade_top = top
	shade_bottom = bottom


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	draw_texture_rect(COURT, UiDraw.cover(COURT, box, Vector2(0.5, 0.62)), false)
	var dark := UiTheme.color("background")
	UiDraw.fade(self, box, 0.0, [[0.0, Color(dark, shade_top)], [1.0, Color(dark, shade_bottom)]])

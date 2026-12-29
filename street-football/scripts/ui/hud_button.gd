class_name HudButton
extends Button
## Small glass button at the top of the match: pause (round) or formation (pill with the players as
## dots, one column per line of the team). The touch area is the whole control, bigger than the drawing.

@export_enum("pause", "formation") var look: String = "pause"

## "2-1-1": shown as text and as dots. Only for the formation look.
var formation: String = "":
	set(value):
		formation = value
		_picture.again()

var _picture := DrawnOnce.new(_paint, Rect2())


func _ready() -> void:
	add_child(_picture)
	resized.connect(_fit)
	_fit()
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button_down.connect(_picture.again)
	button_up.connect(_picture.again)


func _fit() -> void:
	_picture.again(Rect2(Vector2.ZERO, size))


func _paint(canvas: CanvasItem) -> void:
	var held := button_pressed or is_pressed()
	var fill := UiTheme.color("hud_glass_held") if held else UiTheme.color("hud_glass")
	var line := UiTheme.color("hud_line_strong")
	var ink := UiTheme.color("hud_paper")
	var middle := size * 0.5
	if look == "pause":
		HudDraw.disc(canvas, middle, 42.0, fill)
		HudDraw.ring(canvas, middle, 40.5, line, 3.0)
		for x: float in [-17.0, 6.0]:
			HudDraw.box(canvas, Rect2(middle + Vector2(x, -17.0), Vector2(11.0, 34.0)), ink, 3.0)
		return
	var pill := Vector2(192.0, 76.0)
	HudDraw.box(canvas, Rect2(middle - pill * 0.5, pill), fill, pill.y * 0.5, line, 3)
	_paint_dots(canvas, middle + Vector2(-46.0, 0.0))
	HudDraw.text(canvas, HudDraw.SEMI_BOLD, formation, middle + Vector2(32.0, 0.0), 42, ink, 98.0)


func _paint_dots(canvas: CanvasItem, center: Vector2) -> void:
	var lines := formation.split("-", false)
	for i in range(lines.size()):
		var count := int(lines[i])
		var x := (i - (lines.size() - 1) * 0.5) * 15.0
		for k in range(count):
			var y := (k - (count - 1) * 0.5) * 24.0
			HudDraw.disc(canvas, center + Vector2(x, y), 5.5, UiTheme.color("accent"))

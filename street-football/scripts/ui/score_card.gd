class_name ScoreCard
extends Control
## Match scoreboard, top-left like on TV: a dark capsule with each crew's badge, short name and
## goals, and the clock on a yellow badge under it. Drawn again only when something changes.
## Colors: ui.json -> colors (hud_*); place: ui.json -> match_hud.

## Drawing size, in pixels of the 1920x1080 base screen.
const CAPSULE := Vector2(600.0, 88.0)
const CLOCK_BADGE := Rect2(242.0, 68.0, 116.0, 44.0)

var _names: Array[String] = ["", ""]
var _marks: Array[String] = ["", ""]
var _colors: Array[Color] = [Color.WHITE, Color.WHITE]
var _scores: Array[int] = [0, 0]
var _clock: String = ""


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(CAPSULE.x, CLOCK_BADGE.end.y)


## side 0 = left (home), 1 = right (away).
func set_crew(side: int, short_name: String, mark: String, color: Color) -> void:
	_names[side] = short_name
	_marks[side] = mark
	_colors[side] = color
	queue_redraw()


func set_score(home: int, away: int) -> void:
	if _scores[0] == home and _scores[1] == away:
		return
	_scores = [home, away]
	queue_redraw()


func set_clock(text: String) -> void:
	if _clock == text:
		return
	_clock = text
	queue_redraw()


func _draw() -> void:
	var dark := UiTheme.color("hud_dark")
	var radius := CAPSULE.y * 0.5
	HudDraw.box(self, Rect2(Vector2(0.0, 7.0), CAPSULE), UiTheme.color("hud_shadow"), radius)
	HudDraw.box(self, Rect2(Vector2.ZERO, CAPSULE), dark, radius, UiTheme.color("hud_line"), 2)
	for side in range(2):
		_draw_side(side)
	HudDraw.box(self, Rect2(270.0, 34.0, 60.0, 5.0), Color(UiTheme.color("hud_paper"), 0.35), 2.0)
	HudDraw.box(self, CLOCK_BADGE, UiTheme.color("accent_2"), CLOCK_BADGE.size.y * 0.5)
	HudDraw.text(self, HudDraw.BOLD, _clock, CLOCK_BADGE.get_center(), 36, dark)


func _draw_side(side: int) -> void:
	var paper := UiTheme.color("hud_paper")
	var inward := 1.0 if side == 0 else -1.0
	var x := 48.0 if side == 0 else CAPSULE.x - 48.0
	# A nearly black shirt would vanish on the dark capsule: its ring and line are drawn lighter.
	var line := _colors[side]
	if line.get_luminance() < HudDraw.num("dark_kit_luminance", 0.16):
		line = line.lerp(paper, HudDraw.num("dark_kit_lighten", 0.45))
	HudDraw.disc(self, Vector2(x, 44.0), 41.0, UiTheme.color("hud_dark_2"))
	HudDraw.ring(self, Vector2(x, 44.0), 39.0, line, 5.0)
	CrewCrest.paint(self, _marks[side], Vector2(x, 45.0), 25.0, _colors[side])
	HudDraw.text(self, HudDraw.BOLD, _names[side], Vector2(x + inward * 88.0, 42.0), 46, paper, 80.0)
	draw_rect(Rect2(x + inward * 88.0 - 30.0, 64.0, 60.0, 5.0), line)
	HudDraw.text(self, HudDraw.EXTRA_BOLD, str(_scores[side]), Vector2(x + inward * 188.0, 40.0), 74, paper, 62.0)

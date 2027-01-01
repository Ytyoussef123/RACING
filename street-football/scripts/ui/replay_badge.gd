class_name ReplayBadge
extends Control
## "REPLAY" at the top of the screen while a goal is shown again (GoalReplay): a dark capsule like the score card's, drawn
## once (DrawnOnce). Numbers: ui.json, match_hud, replay_*.

var _box := Vector2(HudDraw.num("replay_width", 236.0), HudDraw.num("replay_height", 60.0))
var _picture := DrawnOnce.new(_paint, Rect2(Vector2.ZERO, _box).grow(4.0))


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	offset_left = -_box.x * 0.5
	offset_top = HudDraw.num("replay_top", 30.0)
	add_child(_picture)
	hide()


func _paint(canvas: CanvasItem) -> void:
	var round := _box.y * 0.5
	HudDraw.box(canvas, Rect2(Vector2.ZERO, _box), UiTheme.color("hud_dark"), round, UiTheme.color("hud_line"), 2)
	# The two arrows of a tape that goes back.
	for x: float in [30.0, 48.0]:
		HudDraw.shape(canvas, PackedVector2Array([Vector2(x, round), Vector2(x + 17.0, round - 12.0), Vector2(x + 17.0, round + 12.0)]), UiTheme.color("accent_2"))
	HudDraw.text(canvas, HudDraw.BOLD, tr("MSG_REPLAY"), Vector2((_box.x + 62.0) * 0.5, round), 38, UiTheme.color("hud_paper"), _box.x - 96.0)

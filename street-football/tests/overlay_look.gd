extends Control
## Pictures of the match overlay (score card, buttons, joystick) over a colored background, to compare two versions:
##   xvfb-run godot --rendering-driver opengl3 --resolution 2376x1080 --path street-football res://tests/overlay_look.tscn -- out=/tmp/a
## Prints how many drawing orders the overlay costs in a picture.

const HUD := preload("res://scenes/ui/match_hud.tscn")

var _out := "user://overlay"
var _touch := TouchControls.new()
var _hud: MatchHud = HUD.instantiate()


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_out = arg.trim_prefix("out=")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_touch.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_touch)
	add_child(_hud)
	_hud.set_crew(0, "RIO", "star", Color("#e03a3a"))
	_hud.set_crew(1, "CAS", "bolt", Color("#101820"))
	_hud.set_formation_name("2-1-1")
	await _shot("rest")
	_hud.set_score(2, 1)
	_hud.set_clock("1:23")
	_touch.set_defense_layout(true)
	await _shot("defense")
	_finger(0, Vector2(400.3, 700.6), true)
	_finger(1, (_touch._buttons["shoot"] as ActionButton).center, true)
	await _shot("held")
	_drag(0, Vector2(452.8, 661.2))
	await _shot("walk")
	_drag(0, Vector2(560.0, 610.5))
	_touch.set_defense_layout(false, true)
	await _shot("run")
	_touch.set_knock_on_active(true)
	_finger(1, Vector2.ZERO, false)
	_finger(2, (_touch._buttons["through"] as ActionButton).center, true)
	await _shot("knock_on")
	_touch.set_defense_layout(false, false, true)
	_finger(0, Vector2.ZERO, false)
	_finger(2, Vector2.ZERO, false)
	await _shot("hands")
	get_tree().quit()


func _draw() -> void:
	# From dark to light, in every color.
	var steps := 48
	for i in range(steps):
		for k in range(4):
			var c := Color.from_hsv(fposmod(i * 0.13 + k * 0.25, 1.0), 0.5, float(i) / steps)
			draw_rect(Rect2(size.x * i / steps, size.y * k / 4.0, size.x / steps + 1.0, size.y / 4.0 + 1.0), c)


func _shot(what: String) -> void:
	# The very next picture: nothing may come late.
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [_out, what])
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	print("OVERLAY %s: %d drawing orders" % [what, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])


func _finger(index: int, at: Vector2, down: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.position = at
	touch.pressed = down
	_touch._input(touch)


func _drag(index: int, at: Vector2) -> void:
	var drag := InputEventScreenDrag.new()
	drag.index = index
	drag.position = at
	_touch._input(drag)

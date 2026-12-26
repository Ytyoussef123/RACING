extends "res://tests/balance_lab.gd"
## Photographs one instant of a real match on a court, to compare its look with another court's: the
## same seed on a court of the same size gives the same instant (city_night and cage_concrete do).
##   xvfb-run -a -s "-screen 0 2400x1080x24" godot --path . --rendering-driver opengl3 --resolution 2400x1080 \
##     --fixed-fps 60 res://tests/night_lab.tscn -- out=/tmp/night court=city_night seeds=2 frame=600
## scan=1: small pictures every second instead, to choose a frame. step=1: that step of night.json.
## cam=x,y,z,tx,ty,tz,fov: a camera of our own instead of the one of the match (the HUD is hidden).
## Prints "NIGHT COST" (draw calls and triangles).

var _out := "/tmp/night"
var _at := 600
var _court_id := "city_night"
var _step := 0
var _scan := false
var _cam: Array = []
var _frame := 0
var _busy := false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"out": _out = parts[1]
			"frame": _at = int(parts[1])
			"court": _court_id = parts[1]
			"step": _step = int(parts[1])
			"scan": _scan = parts[1] == "1"
			"cam": _cam = Array(parts[1].split(",")).map(func(v: String) -> float: return float(v))
	SaveGame.in_memory = true
	SaveGame.start_new()
	MatchSetup.court_id = _court_id
	NightMatch._step = _step
	MatchSetup.home_team_id = SaveGame.MY_CREW_ID
	process_priority = 100
	DirAccess.make_dir_recursive_absolute(_out)
	RenderingServer.render_loop_enabled = false
	super()


func _start_next() -> void:
	super()
	if _match != null and not _over:
		_match._touch.visible = true
		for p: Player in _match.ctx.all_players:
			if p._animator.model == null:
				p.use_model_body()


func _process(_delta: float) -> void:
	if _match == null or _busy:
		return
	_frame += 1
	if _scan and _frame % 60 == 0:
		_save.call_deferred("scan_%05d" % _frame)
		if _frame >= _at:
			_busy = true
			get_tree().quit.call_deferred()
	elif not _scan and _frame == _at:
		_busy = true
		_shoot.call_deferred()


func _shoot() -> void:
	get_tree().paused = true
	if not _cam.is_empty():
		var own := Camera3D.new()
		add_child(own)
		own.fov = _cam[6]
		own.look_at_from_position(Vector3(_cam[0], _cam[1], _cam[2]), Vector3(_cam[3], _cam[4], _cam[5]))
		own.make_current()
		(_match.get_node("UI") as CanvasLayer).visible = false
	for i in range(3):
		await get_tree().process_frame
		RenderingServer.force_draw(false)
	_save(_court_id)
	print("NIGHT COST %s: %d draw calls, %d triangles" % [_court_id, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	print("NIGHT LAB DONE")
	get_tree().quit()


func _save(shot: String) -> void:
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, shot], 0.94)

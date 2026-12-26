extends "res://tests/balance_lab.gd"
## Trial of a rainy night (tests/night/): stops a real match at the same picture and photographs it as
## it is in the game, then in each night look. Nothing of the game itself is changed.
##   xvfb-run -a -s "-screen 0 2400x1080x24" godot --path . --rendering-driver opengl3 --resolution 2400x1080 \
##     --fixed-fps 60 res://tests/night_lab.tscn -- out=/tmp/night seeds=2 frame=600 looks=day,blue,city
## scan=1: small pictures of the day match every second instead, to choose a frame.
## mirror=1: also the picture of the reflections alone.
## cam=x,y,z,tx,ty,tz,fov: a camera of our own instead of the one of the match (the HUD is hidden).
## Prints "NIGHT COST" (draw calls and triangles of each look).

var _out := "/tmp/night"
var _at := 600
var _looks: PackedStringArray = ["day", "blue", "city"]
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
			"looks": _looks = parts[1].split(",")
			"scan": _scan = parts[1] == "1"
			"cam": _cam = Array(parts[1].split(",")).map(func(v: String) -> float: return float(v))
	SaveGame.in_memory = true
	SaveGame.start_new()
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
	# So that every look shows the very same instant.
	for i in range(3):
		await get_tree().process_frame
	for look in _looks:
		if look != "day":
			var old: Node = _match.get_node_or_null("Night")
			if old != null:
				# A look is put on a day court: build that again first.
				_match.remove_child(old)
				old.free()
				for node in _match.get_node("Court").get_children():
					node.free()
				_match._builder.build(_match.ctx.court)
			var night := NightLook.put_on(_match, look)
			night.name = "Night"
		# New nodes only take their places at the next picture of the tree.
		for i in range(3):
			await get_tree().process_frame
			RenderingServer.force_draw(false)
		_save(look)
		if look != "day" and OS.get_cmdline_user_args().has("mirror=1"):
			(_match.get_node("Night") as NightLook)._mirror.get_texture().get_image().save_jpg("%s/%s_mirror.jpg" % [_out, look], 0.94)
		print("NIGHT COST %s: %d draw calls, %d triangles" % [look, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	print("NIGHT LAB DONE")
	get_tree().quit()


func _save(shot: String) -> void:
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, shot], 0.94)

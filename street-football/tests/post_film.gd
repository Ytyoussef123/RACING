extends "res://tests/hard_ball_lab.gd"
## Hard shots at the post and the bar, in a real match from beside the goal, 60 pictures a second at normal speed. He shoots as
## he does in the game; as the ball leaves his foot it is given the way to a place of the goal's frame (SHOTS), the same in two
## versions of the game: before and after.
##   xvfb-run -a -s "-screen 0 960x540x24" godot --path . --rendering-driver opengl3 --resolution 960x540 --fixed-fps 60 \
##     res://tests/post_film.tscn -- out=/tmp/film
## Headless, without out=: prints what each shot does.

## at: side and height of the place (m, from the middle of the goal), speed (m/s), from: where he stands (m from the goal line, side).
const SHOTS := [
	{"at": Vector2(1.42, 0.5), "speed": 26.0, "from": Vector2(11.0, -1.0)},
	{"at": Vector2(-1.40, 0.9), "speed": 27.0, "from": Vector2(12.0, 2.0)},
	{"at": Vector2(0.5, 1.95), "speed": 26.0, "from": Vector2(11.5, 0.5)},
]
const LASTS := 2.1

var _out := ""
var _camera: Camera3D
var _picture := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		_args[parts[0]] = parts[1] if parts.size() > 1 else ""
	_out = str(_args.get("out", ""))
	_open_crew()
	_game.process_mode = Node.PROCESS_MODE_INHERIT
	for p: Player in _game.ctx.all_players:
		if p._animator.model == null:
			p.use_model_body()
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
		RenderingServer.render_loop_enabled = false
		for child in _game.get_children():
			if child is CanvasLayer:
				child.visible = false
		_camera = Camera3D.new()
		_camera.fov = 34.0
		add_child(_camera)
	_all.call_deferred()


func _all() -> void:
	await get_tree().process_frame
	for shot: Dictionary in SHOTS:
		await _shot(shot)
	print("POST FILM DONE")
	get_tree().quit()


func _shot(shot: Dictionary) -> void:
	var ctx: MatchContext = _game.ctx
	var him := serve({"from": 0.0}, "moussa_kandere", 9.0, 0)
	var sign := him.team.attack_sign
	var line := sign * ctx.court.half_length
	him.reset_to(Vector3(line - sign * (shot["from"].x + float(_args.get("shift", "0"))), 0.0, shot["from"].y), Vector3(sign, 0.0, 0.0))
	ctx.possession.reset(ctx.ball)
	ctx.ball.place(him.position + Vector3(sign * 0.5, ctx.ball.radius, 0.0))
	ctx.possession.take(him, ctx.ball)
	_game._hud.hide_message()
	var kicks := ctx.possession.kick_count
	var left := false
	var told := "nothing"
	for step in range(int(LASTS / DT)):
		_thumbs.next = PlayerIntent.new()
		_thumbs.next.shoot_held = step >= 6 and step < 45
		_thumbs.next.move = Vector3(sign, 0.0, 0.0) if step < 30 else Vector3.ZERO
		await get_tree().process_frame
		for p in ctx.all_players:
			if p != him:
				p.position.z = minf(p.position.z, -ctx.court.half_width + 1.0)
		if not left and ctx.possession.kick_count > kicks:
			left = true
			var to := Vector3(line, float(shot["at"].y), float(shot["at"].x)) - ctx.ball.position
			var flat := Vector2(to.x, to.z).length()
			var seconds := flat / float(shot["speed"])
			# The air takes a little of its speed, gravity brings it down on the way.
			ctx.ball.kick(Vector3(to.x, 0.0, to.z) / flat * float(shot["speed"]) * (1.0 + 0.06 * seconds) + Vector3.UP * (to.y / seconds + 0.5 * 9.81 * seconds), 0.0)
		if ctx.ball.last_hit == "post" or told == "nothing" and _game.ctx.ball.in_net:
			told = "the post" if ctx.ball.last_hit == "post" else "in the goal, without touching the post"
		if not _out.is_empty():
			_camera.current = true
			var middle := Vector3(line, 0.0, 0.0)
			_camera.look_at_from_position(middle + Vector3(-sign * 7.2, 2.6, 6.4), middle + Vector3(-sign * 1.9, 0.85, -0.2))
			RenderingServer.force_draw(false)
			get_viewport().get_texture().get_image().save_jpg(_out.path_join("%04d.jpg" % _picture), 0.92)
			_picture += 1
	print("POST FILM %s at %.0f m/s: %s" % [shot["at"], shot["speed"], told])

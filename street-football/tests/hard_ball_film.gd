extends "res://tests/hard_ball_lab.gd"
## Films hard passes to a man, and passes back to the keeper (SCENES), 30 pictures a second, from beside him (near=1) or from
## the camera of the match. The same balls and the same thumb in two versions of the game: before and after.
##   xvfb-run -a -s "-screen 0 960x540x24" godot --path . --rendering-driver opengl3 --resolution 960x540 --fixed-fps 60 \
##     res://tests/hard_ball_film.tscn -- out=/tmp/film [only=stands] [near=1] [place=3]
## Headless with --fixed-fps 60, without out=: prints for each scene and each place of the ball whether he keeps it (to choose
## the place; look at the chosen one with place= too, what was played before it changes the pass a little).

const SCENES := {
	"stands": {"who": "leon_achterbosch", "ball": {"from": 0.0, "stick": 50.0, "waits": 0.75}, "speed": 15.0, "place": 1, "seconds": 2.6},
	"runs": {"who": "moussa_kandere", "ball": {"from": 0.0, "stick": 0.0, "runs": true, "lets_go": true}, "speed": 15.0, "place": 0, "seconds": 2.2},
	"plays_at_once": {"who": "moussa_kandere", "ball": {"from": 0.0}, "speed": 18.0, "place": 1, "seconds": 1.8, "tap": 0.08},
	"first_time": {"who": "moussa_kandere", "ball": {"from": 0.0}, "speed": 13.0, "place": 2, "seconds": 1.8, "tap": -0.3},
	"first_time_runs": {"who": "leon_achterbosch", "ball": {"from": 40.0, "stick": 0.0, "runs": true}, "speed": 12.0, "place": 3, "seconds": 2.0, "tap": -0.3},
	"keeper_tap": {"back": "tap, stick let go", "d": 11.0, "angle": -60.0, "place": 0, "seconds": 3.2},
	"keeper_full": {"back": "held full, stick let go", "d": 14.0, "angle": 20.0, "seconds": 3.6},
}

var _out := ""
var _camera: Camera3D
var _look := Vector3.ZERO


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
		RenderingServer.render_loop_enabled = false
		for child in _game.get_children():
			if child is CanvasLayer:
				child.visible = false
		_camera = Camera3D.new()
		_camera.fov = 26.0
		add_child(_camera)
	_all.call_deferred()


func _all() -> void:
	await get_tree().process_frame
	for name: String in SCENES:
		if not name.begins_with(str(_args.get("only", ""))):
			continue
		var plan: Dictionary = SCENES[name]
		if _out.is_empty() and not _args.has("place"):
			for place in range(PLACES):
				await _scene(name, plan, place)
		else:
			await _scene(name, plan, int(_args.get("place", plan.get("place", 1))))
	print("HARD BALL FILM DONE")
	get_tree().quit()


func _scene(name: String, plan: Dictionary, place: int) -> void:
	var ctx: MatchContext = _game.ctx
	var back := plan.has("back")
	var passer: Player = null
	var him: Player
	if back:
		passer = set_up(spot_at(plan["d"], plan["angle"]), CASES[plan["back"]], place)
		him = passer.team.keeper
	else:
		him = serve(plan["ball"], plan["who"], plan["speed"], place)
	_game._hud.hide_message()
	_game._camera.snap_to(ctx.ball.position, ctx.court)
	_look = him.position
	var goals: int = _game.flow.scores[1]
	var had := -1
	var pressed := -1
	var picture := 0
	var told := ""
	for step in range(int(float(plan["seconds"]) / DT)):
		var now := since(him, step, had)
		if back:
			_thumbs.next = thumbs_at(step, CASES[plan["back"]], passer)
		else:
			thumb(plan["ball"], him, now, had >= 0)
			if had < 0 and not plan["ball"].has("runs") or had >= 0 and now < float(plan["ball"].get("waits", 0.0)):
				_thumbs.next.move = Vector3.ZERO
			if pressed < 0 and now >= float(plan.get("tap", INF)):
				pressed = step
			_thumbs.next.pass_pressed = pressed == step
		# One step of the game for each turn of the engine (--fixed-fps 60): every order of the thumb is seen once.
		await get_tree().process_frame
		if not back:
			_others_stay(him)
		if had < 0 and ctx.possession.holder == him:
			had = step
		var end := "own goal" if _game.flow.scores[1] > goals else "plays it" if ctx.possession.last_kicker == him else "his" if ctx.possession.holder == him else "loses it" if had >= 0 else ""
		if end != told and not end.is_empty():
			told = end
			print("HARD BALL FILM %s place %d: %.2f s %s (%.2f m from him)" % [name, place, step * DT, end, him.flat_distance_to(ctx.ball.position)])
		if not _out.is_empty() and step % 2 == 0:
			_picture(name, picture, him)
			picture += 1


func _picture(name: String, number: int, him: Player) -> void:
	if _args.has("near"):
		# He stays in the picture when the ball is gone.
		_look = _look.lerp(him.position + (_game.ctx.ball.position - him.position).limit_length(4.0) * 0.25, 0.25)
		_camera.current = true
		_camera.look_at_from_position(_look + Vector3(0.6, 2.2, 8.5), _look + Vector3(0.0, 0.75, 0.0))
	else:
		_game._camera.current = true
	RenderingServer.force_draw(false)
	DirAccess.make_dir_recursive_absolute(_out.path_join(name))
	get_viewport().get_texture().get_image().save_jpg(_out.path_join("%s/%03d.jpg" % [name, number]), 0.92)

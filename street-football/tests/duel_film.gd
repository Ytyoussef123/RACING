extends Node
## Photographs shoulder to shoulder duels in the light of a real court (rendered, not headless):
##   xvfb-run -a -s "-screen 0 960x540x24" godot --path . --rendering-driver opengl3 --resolution 960x540 \
##     res://tests/duel_film.tscn -- out=/tmp/duel case=run every=4
## case: "run" (they lean, he staggers, falls and gets up), "kick" (he falls after a long ball).
## view: "side", "front" or "game". from, frames: which part. every: one picture every N frames. Writes <case>_000.jpg...

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const DT := 1.0 / 60.0

var _out := "/tmp/duel"
var _case := "run"
var _every := 4
var _frames := 270
var _first := 0
## "side", "front" (they run at the camera) or "game" (the camera of a match).
var _view := "side"
var _game_camera: MatchCamera = null
var _ball: Ball


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"out":
				_out = parts[1]
			"case":
				_case = parts[1]
			"every":
				_every = int(parts[1])
			"from":
				_first = int(parts[1])
			"view":
				_view = parts[1]
			"frames":
				_frames = int(parts[1])
	DirAccess.make_dir_recursive_absolute(_out)
	MatchSetup.test_mode = true
	MatchSetup.test_seed = 3
	var game := MATCH_SCENE.instantiate()
	add_child(game)
	for i in range(4):
		await get_tree().process_frame
	game.process_mode = Node.PROCESS_MODE_DISABLED
	for child in game.get_children():
		if child is CanvasLayer:
			child.visible = false
	var camera := Camera3D.new()
	add_child(camera)
	camera.current = true
	camera.fov = 34.0
	if _view == "game":
		_game_camera = game._camera
		_game_camera.current = true
		_game_camera.snap_to(Vector3(-13.0, 0.0, 0.0), game.ctx.court)
	_ball = game._ball
	await _play(game.ctx, camera)
	get_tree().quit()


func _play(ctx: MatchContext, camera: Camera3D) -> void:
	for p in ctx.all_players:
		p.reset_to(Vector3(-18.0 + p.slot_index, 0.0, 11.0 if p.team.index == 0 else -11.0), Vector3.RIGHT)
		p.set_selected(false)
	var a: Player = ctx.teams[0].outfield()[1]
	var d: Player = ctx.teams[1].outfield()[1]
	a.reset_to(Vector3(-13.0, 0.0, 0.0), Vector3.RIGHT)
	d.reset_to(Vector3(-13.3, 0.0, 1.1), Vector3.RIGHT)
	a.motion.velocity = Vector3.RIGHT * 5.0
	d.motion.velocity = Vector3.RIGHT * 5.0
	ctx.ball.place(a.position + Vector3(0.6, 0.11, 0.0))
	ctx.possession.take(a, ctx.ball)
	var duel := BodyDuel.new()
	var look := a.position
	var kicks := ctx.possession.kick_count
	for i in range(_frames):
		for p: Player in [a, d]:
			p.intent = PlayerIntent.new()
			p.intent.sprint = true
		a.intent.move = Vector3.RIGHT
		d.intent.move = Steering.flat(BodyDuel.beside(d, a) - d.position).normalized() if BodyDuel.beside(d, a) != Vector3.ZERO else Vector3.RIGHT * 0.4
		if _case == "kick" and i == 12:
			a.intent.pass_pressed = true
			a.intent.pass_lofted = true
			a.intent.kick_power = 0.7
			a.intent.aim = Vector3(1.0, 0.0, -0.5)
		for p: Player in [a, d]:
			p.move(DT, ctx.court, ctx.possession.holder == p)
		PlayerCollisions.resolve(ctx)
		duel.update(ctx, DT)
		for p: Player in [a, d]:
			p.handling.update(DT, p, ctx)
		_ball.simulate(DT, ctx.court)
		_ball._show()
		if _case == "kick" and ctx.possession.kick_count > kicks:
			kicks = ctx.possession.kick_count
			print("FILM %d kick" % i)
			a.footing.fall_in = 0.3
		for e in ctx.events:
			if str(e["kind"]).begins_with("duel"):
				print("FILM %d %s" % [i, e["kind"]])
		ctx.events.clear()
		for p in ctx.all_players:
			p.update_look(DT)
		look = look.lerp((a.position + d.position) * 0.5, 0.2)
		if _game_camera != null:
			_game_camera.follow(DT, ctx.ball.position, ctx.ball.velocity, ctx.court)
		if i >= _first and i % _every == 0:
			var eye := Vector3(6.2, 1.6, 0.8) if _view == "front" else Vector3(3.2, 1.9, 5.2)
			camera.look_at_from_position(look + eye, look + Vector3(0.0, 0.8, 0.0), Vector3.UP)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(_out.path_join("%s_%03d.jpg" % [_case, i]), 0.85)
	print("DUEL FILM DONE")

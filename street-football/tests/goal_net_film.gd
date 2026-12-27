extends Node
## Films goals in the light of a real court, from the shot to seconds after the ball is in the net, and says
## where the ball ends. The match itself is stopped: one player shoots, the keeper is beaten.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##     res://tests/goal_net_film.tscn -- out=/tmp/goals only=curl view=goal
## Headless, without out=: the numbers only. view: "goal" (beside the goal) or "game" (the camera of a match).
## after: seconds filmed after the goal. Pictures: <case>_<number>.jpg, 30 a second.

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const DT := 1.0 / 60.0
const PRESS := 40
## from: meters before the goal line, and to the side; aim: where in the goal; hold: frames;
## keeper: where he stands along the line, out of the way of the ball.
const CASES := {
	"straight": {"from": Vector2(11.0, 0.5), "aim": 0.5, "hold": 38, "type": ""},
	"side": {"from": Vector2(7.0, 7.5), "aim": 0.3, "hold": 36, "type": ""},
	"curl": {"from": Vector2(11.0, -4.5), "aim": 0.9, "hold": 30, "type": "curl", "keeper": -2.2},
}

var _out := ""
var _view := "goal"
var _after := 4.0
var _game: Node
var _camera: Camera3D


func _ready() -> void:
	var only: PackedStringArray = []
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"out": _out = parts[1]
			"only": only = parts[1].split(",")
			"view": _view = parts[1]
			"after": _after = float(parts[1])
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
	RenderingServer.render_loop_enabled = false
	MatchSetup.test_mode = true
	MatchSetup.test_seed = 3
	_game = MATCH_SCENE.instantiate()
	add_child(_game)
	for i in range(4):
		await get_tree().process_frame
	_game.process_mode = Node.PROCESS_MODE_DISABLED
	for child in _game.get_children():
		if child is CanvasLayer:
			child.visible = false
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.fov = 42.0
	var line: float = _game.ctx.court.half_length
	_camera.look_at_from_position(Vector3(line - 7.0, 3.6, 7.0), Vector3(line - 0.6, 0.7, -0.3), Vector3.UP)
	(_game._camera if _view == "game" else _camera).current = true
	for name: String in CASES:
		if only.is_empty() or only.has(name):
			await _play(name)
	print("GOAL NET FILM DONE")
	get_tree().quit()


func _play(name: String) -> void:
	var setup: Dictionary = CASES[name]
	var ctx: MatchContext = _game.ctx
	var line := ctx.court.half_length
	ctx.rng.seed = 5
	for p in ctx.all_players:
		p.reset_to(Vector3(-4.0 + 2.5 * p.slot_index, 0.0, 9.0 if p.team.index == 0 else -9.0), Vector3.RIGHT)
		p.set_selected(false)
	var a: Player = ctx.teams[0].outfield()[0]
	var from: Vector2 = setup["from"]
	var target := Vector3(line, 0.0, setup["aim"])
	# He runs up to the place he shoots from.
	var spot := Vector3(line - from.x, 0.0, from.y)
	var way := (target - spot).normalized()
	a.reset_to(spot - way * 5.0, way)
	ctx.teams[1].keeper.reset_to(Vector3(line - 0.7, 0.0, setup.get("keeper", -0.8)), Vector3.LEFT)
	ctx.ball.place(a.position + way * 0.48 + Vector3.UP * ctx.ball.radius)
	ctx.possession.take(a, ctx.ball)
	_game._camera.snap_to(ctx.ball.position, ctx.court)
	var goal := -1
	var shot := 0
	var back := false
	for i in range(420):
		a.intent = PlayerIntent.new()
		if goal < 0:
			a.intent.move = (target - a.position).normalized() * (1.0 if i < PRESS + int(setup["hold"]) else 0.2)
		a.intent.shoot_held = i >= PRESS and i < PRESS + int(setup["hold"])
		a.intent.shot_type = setup["type"]
		a.move(DT, ctx.court, ctx.possession.holder == a)
		if goal < 0:
			a.handling.update(DT, a, ctx)
		_game._ball.simulate(DT, ctx.court)
		_game._ball._show()
		ctx.events.clear()
		for p in ctx.all_players:
			p.update_look(DT)
		_game._camera.follow(DT, ctx.ball.position, ctx.ball.velocity, ctx.court)
		if goal < 0 and GoalDetector.check(ctx.ball, ctx.court) != 0:
			goal = i
			print("GOAL NET FILM %s: goal at frame %d, ball at %.1f m/s, %s" % [name, i, ctx.ball.velocity.length(), ctx.ball.position])
		back = back or goal >= 0 and ctx.ball.position.x < line + ctx.ball.radius
		if not _out.is_empty() and i % 2 == 0 and i >= PRESS + 20:
			RenderingServer.force_draw(false)
			get_viewport().get_texture().get_image().save_jpg(_out.path_join("%s_%03d.jpg" % [name, shot]), 0.9)
			shot += 1
			await get_tree().process_frame
		if goal >= 0 and i > goal + _after * 60.0:
			break
	print("GOAL NET FILM %s: %s, the ball ends %.2f m behind the line%s" % [name, "goal" if goal >= 0 else "NO GOAL",
		ctx.ball.position.x - line, " (it came out)" if back else ""])

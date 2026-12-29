extends Node
## Pictures of a whole match as it is played, from the match camera: the match of feel_lab with the same seed (BalanceBot
## plays the person's side), so a moment found in its file can be looked at.
##   xvfb-run -a -s "-screen 0 1200x540x24" godot --path . --rendering-driver opengl3 --resolution 1200x540 \
##     --fixed-fps 60 res://tests/feel_film.tscn -- out=/tmp/film seed=1 from=10 to=20
## from, to: seconds since the start. every=2: one picture every 2 steps (30 a second). hud=0: without the score and buttons.
## follow=1: from close, a camera that goes along with the ball, to see the men themselves.
## warm=1: from the warm-up on (WarmUp), the bot plays after the whistle. tap=2: the person taps 2 s after the match appears.
## formation=, difficulty=, court=50x28, place=<court id>, view=, try=...: as in feel_lab and pitch_film.

const MATCH_SCENE := preload("res://scenes/match/match.tscn")

var _out := "/tmp/film"
var _from := 0.0
var _to := 10.0
var _every := 2
var _seed := 1
var _view := "normal"
var _hud := true
var _follow := false
var _tap := -1.0


func _ready() -> void:
	ConfigTry.apply(OS.get_cmdline_user_args())
	MatchSetup.difficulty = "normal"
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"out": _out = parts[1]
			"seed": _seed = int(parts[1])
			"from": _from = float(parts[1])
			"to": _to = float(parts[1])
			"every": _every = int(parts[1])
			"view": _view = parts[1]
			"hud": _hud = parts[1] == "1"
			"follow": _follow = parts[1] == "1"
			"tap": _tap = float(parts[1])
			"warm": MatchSetup.test_warm_up = parts[1] == "1"
			"place": MatchSetup.court_id = parts[1]
			"formation": MatchSetup.formation_id = parts[1]
			"difficulty": MatchSetup.difficulty = parts[1]
			"court":
				var size := parts[1].split("x")
				ConfigTry.pitch(float(size[0]), float(size[1]))
	SaveGame.in_memory = true
	MatchSetup.test_mode = true
	MatchSetup.test_match_seconds = 180.0
	MatchSetup.test_seed = _seed
	MatchSetup.away_team_id = "rooftop_rebels"
	TranslationServer.set_locale("fr")
	RenderingServer.render_loop_enabled = false
	_film.call_deferred()


func _film() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	var game: Node = MATCH_SCENE.instantiate()
	add_child(game)
	var ctx: MatchContext = game.ctx
	var home: Team = ctx.teams[0]
	for p in home.players:
		p.motion.speed_factor = 1.0
	var human := HumanControl.new(home)
	human.select(RestartPlacer.most_attacking(home))
	var bot := BalanceBot.new(game._touch)
	bot.ctx = ctx
	bot.human = human
	bot.rng.seed = _seed
	game._touch.visible = false
	game.set("_input", bot)
	if game._warm_up == null:
		game._human = human
	game._camera.apply_preset(_view)
	if not _hud:
		game._hud.visible = false
	var shot := 0
	var near := Camera3D.new()
	var at := Vector3.ZERO
	near.fov = 26.0
	add_child(near)
	for f in range(int(_to * 60.0)):
		await get_tree().physics_frame
		at = at.lerp(ctx.ball.position * Vector3(1.0, 0.0, 1.0), 0.06)
		if game._warm_up != null and _tap >= 0.0 and f >= int(_tap * 60.0):
			game._whistle()
		if game._warm_up == null:
			game._human = human
		if f < int(_from * 60.0) or f % _every != 0:
			continue
		await get_tree().process_frame
		if _follow:
			near.current = true
			near.look_at_from_position(at + Vector3(0.0, 2.6, 11.0), at + Vector3(0.0, 0.75, 0.0))
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_jpg("%s/%05d.jpg" % [_out, shot], 0.92)
		shot += 1
	print("FEEL FILM DONE: %d pictures, score %s" % [shot, str(game.flow.scores)])
	get_tree().quit()
